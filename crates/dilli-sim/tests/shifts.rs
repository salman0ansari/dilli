use dilli_sim::{
    Action::{Eat, PayRent, Rest, Ride, Talk, Wait, Work},
    Event, GameError, GameState, Job, PrintRole,
    Shift::{Kirana, PrintShop},
    MINUTES_PER_DAY,
};

fn reject_print(game: &mut GameState, error: GameError) {
    let before = game.clone();
    assert_eq!(game.preview_shift(PrintShop), Err(error));
    assert_eq!(game.perform_shift(PrintShop), Err(error));
    assert_eq!(game, &before);
}

#[test]
fn offers_quote_the_actual_shift_and_default_work_stays_kirana() {
    let mut g = GameState::new(42);
    let mut other = g.clone();
    let offer = g.shift_offer(Kirana);
    assert_eq!(offer.role, "Stock helper");
    assert_eq!(offer.wage_rupees, g.wage_rupees());
    assert_eq!(g.preview_shift(Kirana), g.preview(Work));
    assert_eq!(g.perform_shift(Kirana), other.perform(Work));
    assert_eq!(g, other);

    let offer = g.shift_offer(PrintShop);
    assert_eq!(offer.role, "Print apprentice");
    assert_eq!((offer.first_start, offer.last_start), (540, 720));
    assert_eq!(offer.opens_in_minutes(525), 15);
    assert_eq!(offer.opens_in_minutes(540), 0);
    assert_eq!(offer.opens_in_minutes(720), 0);
    assert_eq!(offer.opens_in_minutes(735), 1245);
    assert_eq!(offer.opens_in_minutes(MINUTES_PER_DAY + 8 * 60), 60);
    let before = g.clone();
    let preview = g.preview_shift(PrintShop).unwrap();
    assert_eq!(g, before);
    assert_eq!(g.perform_shift(PrintShop).unwrap(), preview);
    assert_eq!(preview.action, Work);
    assert_eq!(preview.minutes, offer.minutes);
    assert_eq!(preview.cash_delta, offer.wage_rupees);
    assert_eq!(preview.energy_delta, -i16::from(offer.energy_cost));
    assert_eq!(preview.hunger_delta, i16::from(offer.hunger_gain));
    assert_eq!(preview.career_delta, 1);
    assert!(preview.to_string().contains(offer.role));
    assert_eq!((g.clock(), g.career_progress), ("15:00".into(), 2));
    reject_print(&mut g, GameError::PrintClosed);
}

#[test]
fn rain_can_cost_the_last_start_but_a_rejected_shift_costs_nothing() {
    let mut clear = GameState::new(42);
    let mut rain = GameState::new(4);
    for g in [&mut clear, &mut rain] {
        g.minute = 11 * 60 + 30;
        g.perform(Ride).unwrap();
        assert_eq!(g.cash_rupees, 480);
        assert!(g.carrying_stock());
    }
    assert_eq!(clear.clock(), "12:00");
    assert_eq!(clear.perform_shift(PrintShop).unwrap().cash_delta, 130);
    assert_eq!(clear.clock(), "16:00");
    assert_eq!(rain.clock(), "12:15");
    reject_print(&mut rain, GameError::PrintClosed);
    assert_eq!(rain.shift_count(PrintShop), 0);
}

#[test]
fn hunger_energy_time_and_payment_guards_are_atomic() {
    let mut g = GameState::new(1);
    reject_print(&mut g, GameError::PrintClosed);
    g.perform(Wait).unwrap();
    g.hunger = 71;
    reject_print(&mut g, GameError::TooHungry);
    g.hunger = 70;
    g.energy = 35;
    reject_print(&mut g, GameError::TooTiredForPrint);
    g.energy = 36;
    g.cash_rupees = i32::MAX;
    reject_print(&mut g, GameError::BalanceOverflow);
    g.cash_rupees = 0;
    let paid = g.perform_shift(PrintShop).unwrap();
    assert_eq!((g.hunger, g.energy), (100, 0));
    assert_eq!(paid.cash_delta, 150); // Market rush affects both workplaces.
    g.career_progress = 0;
    reject_print(&mut g, GameError::InvalidState);
}

#[test]
fn print_training_uses_two_days_and_preserves_kirana_supplies() {
    let mut g = GameState::new(42);
    for day in 1..=3 {
        assert_eq!(g.day(), day);
        if day > 1 {
            assert_eq!(g.rent_due_rupees, 100);
            g.perform(PayRent).unwrap();
            g.perform(Eat).unwrap();
        }
        g.perform(Talk).unwrap();
        let start_cash = g.cash_rupees;
        g.perform(Ride).unwrap();
        let offered = g.shift_wage_rupees(PrintShop);
        let shift = g.perform_shift(PrintShop).unwrap();
        assert_eq!(shift.cash_delta, offered);
        assert_eq!(offered, if day <= 2 { 130 } else { 275 });
        assert_eq!(
            shift.events.contains(&Event::ApprenticeshipComplete),
            day == 2
        );
        assert_eq!(g.shift_count(PrintShop), day);
        assert_eq!(g.shift_count(Kirana), 0);
        assert_eq!(g.job(), Job::StockHelper);
        assert_eq!(
            g.print_role(),
            if day < 2 {
                PrintRole::Apprentice
            } else {
                PrintRole::PressHand
            }
        );
        assert!(g.carrying_stock());
        assert_eq!(g.wage_rupees(), 150);
        g = GameState::from_snapshot(&g.snapshot()).unwrap();
        g.perform(Ride).unwrap();
        assert_eq!(g.cash_rupees - start_cash, offered - 40);
        if day < 3 {
            while g.hour() < 23 {
                g.perform(Wait).unwrap();
            }
            g.perform(Rest).unwrap();
            g.perform(Wait).unwrap();
        }
    }
    g.perform(Eat).unwrap();
    assert_eq!(g.perform(Work).unwrap().cash_delta, 150);
    assert!(!g.carrying_stock());
    assert_eq!(g.wage_rupees(), 110);
    assert_eq!(g.shift_count(Kirana), 1);
    assert_eq!(g.career_progress, 4);
    assert_eq!(g.job(), Job::StockHelper);
}

#[test]
fn real_v1_progress_keeps_rank_seed_and_day_limits_before_migration() {
    // Written by the original simulation after three shifts and a stock pickup.
    let old = "dilli-sim|1|42|2055|780|76|100|3|100|15|2|0|1|bbbf9775b183b620";
    let mut g = GameState::from_snapshot(old).unwrap();
    assert_eq!(g.snapshot(), old);
    assert_eq!(g.seed(), 42);
    assert_eq!(g.job(), Job::CounterAssistant);
    assert_eq!(g.shift_count(PrintShop), 0);
    assert_eq!(g.perform(Talk), Err(GameError::AlreadyTalked));
    reject_print(&mut g, GameError::TooHungry);
    assert_eq!(g.snapshot(), old);
    g.perform(Eat).unwrap();
    g.perform_shift(PrintShop).unwrap();
    assert_eq!(g.job(), Job::CounterAssistant);
    assert_eq!(g.shift_count(Kirana), 3);
    assert_eq!(g.shift_count(PrintShop), 1);
    assert!(g.carrying_stock());
    assert!(g.snapshot().starts_with("dilli-sim|2|"));
    assert_eq!(GameState::from_snapshot(&g.snapshot()).unwrap(), g);
}

#[test]
fn canonical_v2_fixture_resumes_identically() {
    let v1 = "dilli-sim|1|42|540|480|34|83|0|0|15|1|0|1|a0de37802ecc88f1";
    let v2 = "dilli-sim|2|42|780|610|64|47|1|0|15|1|0|1|1|31177b22ce0ccb84";
    let mut g = GameState::from_snapshot(v1).unwrap();
    g.perform_shift(PrintShop).unwrap();
    assert_eq!(g.snapshot(), v2);
    let mut resumed = GameState::from_snapshot(v2).unwrap();
    assert_eq!(g, resumed);
    for action in [Ride, Work, Rest, Rest, PayRent, Eat, Talk, Ride] {
        assert_eq!(g.perform(action).unwrap(), resumed.perform(action).unwrap());
        assert_eq!(g.snapshot(), resumed.snapshot());
    }
    assert_eq!(
        g.perform_shift(PrintShop).unwrap(),
        resumed.perform_shift(PrintShop).unwrap()
    );
    assert_eq!(g.print_role(), PrintRole::PressHand);
    assert_eq!(g, resumed);
}
