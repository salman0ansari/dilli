use dilli_sim::{Action, Event, Forecast, GameError, GameState, Shift, MINUTES_PER_DAY};

#[test]
fn v1_save_and_forecasts_match_known_fixtures() {
    let mut g = GameState::new(42);
    let v1 = "dilli-sim|1|42|480|500|30|82|0|0|0|0|0|0|afb8b8cb2ae70bc6";
    assert_eq!(g.snapshot(), v1);
    for suffix in ["", "\n", "\r\n"] {
        assert_eq!(
            GameState::from_snapshot(&format!("{v1}{suffix}")).unwrap(),
            g
        );
    }
    assert_eq!(
        GameState::from_snapshot(&v1.replacen("|1|", "|3|", 1)),
        Err(GameError::UnsupportedSnapshotVersion)
    );
    for forecast in [
        Forecast::Clear,
        Forecast::StallSpecial,
        Forecast::Showers,
        Forecast::Clear,
        Forecast::Showers,
    ] {
        assert_eq!(g.today(), forecast);
        g.minute += MINUTES_PER_DAY;
    }
    assert_eq!(GameState::new(u64::MAX).today(), Forecast::MarketRush);
    assert_eq!(GameState::new(1).wage_rupees(), 130);
}

#[test]
fn truncation_extra_content_and_corrupt_bytes_do_not_load() {
    let mut g = GameState::new(u64::MAX);
    g.perform(Action::Talk).unwrap();
    g.perform(Action::Ride).unwrap();
    let save = g.snapshot();
    assert_eq!(g, GameState::from_snapshot(&save).unwrap());
    for i in 0..save.len() {
        assert!(
            GameState::from_snapshot(&save[..i]).is_err(),
            "truncation {i}"
        );
        let mut changed = save.as_bytes().to_vec();
        changed[i] ^= 1;
        let changed = String::from_utf8(changed).unwrap();
        assert!(GameState::from_snapshot(&changed).is_err(), "byte {i}");
    }
    for bad in [
        "",
        "☀",
        "0",
        "dilli-sim|",
        &"0".repeat(257),
        &format!("{save}\n{save}"),
        &format!("{save} "),
    ] {
        assert!(GameState::from_snapshot(bad).is_err());
    }
}

#[test]
fn failed_transitions_do_not_consume_effects_or_modify_corrupt_state() {
    let mut g = GameState::new(1);
    g.perform(Action::Ride).unwrap();
    g.cash_rupees = i32::MAX;
    let before = g.clone();
    assert_eq!(g.perform(Action::Work), Err(GameError::BalanceOverflow));
    assert_eq!(g, before);
    g.minute = u32::MAX;
    let before = g.clone();
    assert_eq!(g.perform(Action::Eat), Err(GameError::ClockOverflow));
    assert_eq!(g, before);
    g.energy = 255;
    let before = g.clone();
    for action in Action::ALL {
        assert_eq!(g.perform(action), Err(GameError::InvalidState));
        assert_eq!(g, before);
    }
    assert_eq!(
        GameState::from_snapshot(&g.snapshot()),
        Err(GameError::InvalidState)
    );
}

#[test]
fn mixed_action_replay_is_identical_across_reload_and_preview() {
    let mut accepted = [false; Action::ALL.len() + 1];
    let mut rejected = 0;
    for seed in 0..64u64 {
        let mut a = GameState::new(seed);
        let mut b = a.clone();
        let mut counter = seed;
        for tick in 0..512 {
            // Independent test input stream, not the simulation's weather generator.
            counter = counter.wrapping_mul(6364136223846793005).wrapping_add(1);
            let index = (counter >> 32) as usize % accepted.len();
            let choice = Action::ALL.get(index).copied();
            let before = a.clone();
            let preview = match choice {
                Some(action) => a.preview(action),
                None => a.preview_shift(Shift::PrintShop),
            };
            assert_eq!(a, before);
            let play = |game: &mut GameState| match choice {
                Some(action) => game.perform(action),
                None => game.perform_shift(Shift::PrintShop),
            };
            let result = play(&mut a);
            assert_eq!(result, preview, "seed={seed}, step={tick}");
            assert_eq!(result, play(&mut b));
            assert_eq!(a, b);
            match result {
                Ok(out) => {
                    accepted[index] = true;
                    assert_eq!(out.action, choice.unwrap_or(Action::Work));
                    assert_eq!(out.minutes, a.minute - before.minute);
                    assert!(out.minutes > 0 && out.minutes < MINUTES_PER_DAY);
                    assert_eq!(out.cash_delta, a.cash_rupees - before.cash_rupees);
                    assert_eq!(
                        out.energy_delta,
                        i16::from(a.energy) - i16::from(before.energy)
                    );
                    assert_eq!(
                        out.hunger_delta,
                        i16::from(a.hunger) - i16::from(before.hunger)
                    );
                    assert_eq!(
                        out.friendship_delta,
                        i16::from(a.friendship) - i16::from(before.friendship)
                    );
                    assert_eq!(out.career_delta, a.career_progress - before.career_progress);
                    assert_eq!(out.rent_delta, a.rent_due_rupees - before.rent_due_rupees);
                    let nights = out
                        .events
                        .iter()
                        .filter(|e| matches!(e, Event::RentAccrued { .. }))
                        .count();
                    assert_eq!(nights as u32, a.day() - before.day());
                    assert!(!out.to_string().is_empty());
                    assert!(out.events.iter().all(|event| !event.to_string().is_empty()));
                }
                Err(e) => {
                    rejected += 1;
                    assert_ne!(e, GameError::InvalidState);
                    assert_eq!(a, before);
                    assert!(!e.to_string().is_empty());
                }
            }
            a.validate().unwrap();
            assert_eq!(
                a.shift_count(Shift::Kirana) + a.shift_count(Shift::PrintShop),
                a.career_progress
            );
            assert!(a.energy <= 100 && a.hunger <= 100 && a.friendship <= 100);
            assert!(a.cash_rupees >= 0 && a.rent_due_rupees >= 0);
            if tick % 7 == 0 {
                b = GameState::from_snapshot(&b.snapshot()).unwrap();
                assert_eq!(a, b);
            }
        }
    }
    assert!(accepted.iter().all(|used| *used));
    assert!(rejected > 0);
}
