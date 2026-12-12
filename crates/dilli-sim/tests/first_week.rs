use dilli_sim::{
    Action::{self, *},
    Event, Favour, Forecast, GameError, GameState, Job, ARREARS_RUPEES, MINUTES_PER_DAY,
    NIGHTLY_RENT_RUPEES,
};

fn reject(game: &mut GameState, action: Action, error: GameError) {
    let before = game.clone();
    assert_eq!(game.preview(action), Err(error));
    assert_eq!(game.perform(action), Err(error));
    assert_eq!(game, &before);
}

fn skip_days(game: &mut GameState, days: u32) {
    for _ in 0..days * 3 {
        game.perform(Rest).unwrap();
    }
}

#[test]
fn arrival_first_job_and_promotion_have_real_costs() {
    let mut g = GameState::new(42);
    assert_eq!((g.day(), g.clock(), g.age_years()), (1, "08:00".into(), 18));
    assert_eq!((g.cash_rupees, g.energy, g.hunger), (500, 82, 30));
    assert_eq!(g.today(), Forecast::Clear);
    assert_eq!(g.job(), Job::StockHelper);
    reject(&mut g, PayRent, GameError::NoRentDue);
    let first = g.perform(Work).unwrap();
    assert_eq!(first.minutes, 180);
    assert_eq!(first.cash_delta, 110);
    assert_eq!((g.cash_rupees, g.energy, g.hunger), (610, 57, 50));
    assert_eq!(g.clock(), "11:00");
    let meal = g.perform(Eat).unwrap();
    assert_eq!((meal.cash_delta, meal.hunger_delta), (-30, -50));
    reject(&mut g, Eat, GameError::NotHungry);
    g.perform(Work).unwrap();
    let third = g.perform(Work).unwrap();
    assert_eq!(third.cash_delta, 110);
    assert_eq!(
        third.events.last(),
        Some(&Event::Promotion(Job::CounterAssistant))
    );
    assert_eq!(g.career_progress, 3);
    assert_eq!(g.wage_rupees(), 145);
    assert_eq!(g.cash_rupees, 800);
    assert_eq!(g.clock(), "17:15");
    reject(&mut g, Work, GameError::ShiftClosed);
}

#[test]
fn shift_window_and_needs_accept_exact_boundaries() {
    let mut g = GameState::new(0);
    g.minute = MINUTES_PER_DAY + 7 * 60 + 45;
    reject(&mut g, Work, GameError::ShiftClosed);
    g.minute = MINUTES_PER_DAY + 17 * 60;
    g.energy = 24;
    reject(&mut g, Work, GameError::TooTired);
    g.energy = 25;
    g.hunger = 81;
    reject(&mut g, Work, GameError::TooHungry);
    g.hunger = 80;
    g.perform(Work).unwrap();
    assert_eq!(g.clock(), "20:00");
    assert_eq!((g.energy, g.hunger), (0, 100));
    let wait = g.perform(Wait).unwrap();
    assert_eq!((wait.energy_delta, wait.hunger_delta), (0, 0));
}

#[test]
fn showers_delay_rides_and_only_one_pickup_is_paid() {
    let mut g = GameState::new(4);
    assert_eq!(g.today(), Forecast::Showers);
    let ride = g.perform(Ride).unwrap();
    assert_eq!((ride.minutes, ride.cash_delta), (45, -20));
    assert_eq!(
        ride.events,
        [Event::Ride {
            collected_stock: true
        }]
    );
    assert!(g.carrying_stock());
    let another = g.perform(Ride).unwrap();
    assert_eq!(
        another.events,
        [Event::Ride {
            collected_stock: false
        }]
    );
    assert_eq!(g.wage_rupees(), 150);
    g.energy = 24;
    reject(&mut g, Work, GameError::TooTired);
    assert!(g.carrying_stock());
    g.energy = 80;
    assert_eq!(g.perform(Work).unwrap().cash_delta, 150);
    assert!(!g.carrying_stock());
    assert_eq!(g.perform(Work).unwrap().cash_delta, 110);
}

#[test]
fn day_changes_apply_one_bill_and_use_the_departure_price() {
    let mut g = GameState::new(42);
    g.minute = 23 * 60 + 45;
    let dinner = g.perform(Eat).unwrap();
    assert_eq!(dinner.cash_delta, -30);
    assert_eq!(dinner.rent_delta, NIGHTLY_RENT_RUPEES);
    assert_eq!(g.clock(), "00:00");
    assert_eq!(g.day(), 2);
    assert_eq!(g.today(), Forecast::StallSpecial);
    assert_eq!(g.meal_price_rupees(), 25);
    assert_eq!(
        dinner.events,
        [
            Event::Meal { price_rupees: 30 },
            Event::NewDay {
                day: 2,
                forecast: Forecast::StallSpecial
            },
            Event::RentAccrued { due_rupees: 100 },
        ]
    );
    g.minute = 2 * MINUTES_PER_DAY - 15;
    let payment = g.perform(PayRent).unwrap();
    assert_eq!((payment.cash_delta, payment.rent_delta), (-100, 0));
    assert_eq!(g.rent_due_rupees, 100);
    assert_eq!(g.day(), 3);
    assert_eq!(g.today(), Forecast::Showers);
}

#[test]
fn noor_remembers_each_day_and_favours_unlock_once() {
    let mut g = GameState::new(42);
    g.minute = MINUTES_PER_DAY - 15;
    let first = g.perform(Talk).unwrap();
    assert_eq!((first.friendship_delta, g.friendship), (15, 15));
    assert_eq!((g.day(), g.clock()), (2, "00:15".into()));
    let second = g.perform(Talk).unwrap();
    assert!(second
        .events
        .contains(&Event::Favour(Favour::TiffinDiscount)));
    assert_eq!(g.meal_price_rupees(), 20); // Special and Noor's introduction
    reject(&mut g, Talk, GameError::AlreadyTalked);
    let mut favours = vec![];
    for _ in 3..=10 {
        skip_days(&mut g, 1);
        let talk = g.perform(Talk).unwrap();
        favours.extend(talk.events.into_iter().filter_map(|event| match event {
            Event::Favour(favour) => Some(favour),
            _ => None,
        }));
    }
    assert_eq!(favours, [Favour::Referral, Favour::SharedFare]);
    assert_eq!(g.friendship, 100);
    assert_eq!(g.ride_price_rupees(), 15);
    assert!(g.wage_rupees() >= 120);
}

#[test]
fn rent_can_be_paid_in_part_and_cannot_trap_a_broke_player() {
    let mut g = GameState::new(42);
    // Seven nights with no income take the player into arrears, not game over.
    skip_days(&mut g, 6);
    g.perform(Rest).unwrap();
    let midnight = g.perform(Rest).unwrap();
    assert!(midnight.events.contains(&Event::RentWarning));
    assert_eq!(g.rent_due_rupees, ARREARS_RUPEES);
    assert!(g.in_arrears());
    assert_eq!(g.cash_rupees, 500);
    g.energy = 0;
    assert_eq!(g.perform(Rest).unwrap().energy_delta, 48);
    assert_eq!(g.clock(), "08:00");
    let rent = g.perform(PayRent).unwrap();
    assert_eq!((rent.rent_delta, rent.cash_delta), (-500, -500));
    assert_eq!(g.rent_due_rupees, 200);
    assert!(!g.in_arrears());
    reject(
        &mut g,
        PayRent,
        GameError::InsufficientCash {
            required_rupees: 1,
            available_rupees: 0,
        },
    );
    reject(&mut g, Work, GameError::TooHungry);
    assert!(g.community_meal_available());
    let meal = g.perform(Eat).unwrap();
    assert_eq!(meal.events, [Event::CommunityMeal]);
    assert_eq!((meal.cash_delta, g.hunger), (0, 50));
    assert!(g.perform(Work).unwrap().cash_delta > 0);
    assert!(g.cash_rupees > 0);
}

#[test]
fn a_free_meal_is_once_per_calendar_day_and_not_per_reload() {
    let mut g = GameState::new(1);
    skip_days(&mut g, 5);
    g.perform(PayRent).unwrap();
    g.perform(Eat).unwrap();
    for _ in 0..10 {
        g.perform(Wait).unwrap();
    }
    let mut g = GameState::from_snapshot(&g.snapshot()).unwrap();
    assert!(g.hunger >= 80);
    assert_eq!(g.cash_rupees, 0);
    assert!(!g.community_meal_available());
    let required_rupees = g.meal_price_rupees();
    reject(
        &mut g,
        Eat,
        GameError::InsufficientCash {
            required_rupees,
            available_rupees: 0,
        },
    );
    g.perform(Rest).unwrap();
    assert!(g.community_meal_available());
    assert_eq!(g.perform(Eat).unwrap().events, [Event::CommunityMeal]);
}

#[test]
fn a_month_of_normal_play_is_viable_without_editing_state() {
    for seed in [0, 1, 42, 2027, u64::MAX] {
        let mut g = GameState::new(seed);
        let mut promotions = Vec::new();
        for day in 1..=30 {
            assert_eq!((g.day(), g.hour()), (day, 8));
            if g.rent_due_rupees > 0 {
                g.perform(PayRent).unwrap();
            }
            g.perform(Talk).unwrap();
            g.perform(Ride).unwrap();
            for _ in 0..2 {
                if g.hunger > 45 {
                    g.perform(Eat).unwrap();
                }
                for event in g.perform(Work).unwrap().events {
                    if let Event::Promotion(job) = event {
                        promotions.push(job);
                    }
                }
            }
            while g.hour() < 23 {
                g.perform(Wait).unwrap();
            }
            g.perform(Rest).unwrap();
            g.perform(Wait).unwrap();
            assert_eq!(g.rent_due_rupees, NIGHTLY_RENT_RUPEES);
        }
        g.perform(PayRent).unwrap();
        assert_eq!(promotions, [Job::CounterAssistant, Job::ShiftLead]);
        assert_eq!((g.day(), g.career_progress, g.friendship), (31, 60, 100));
        assert_eq!(g.rent_due_rupees, 0);
        assert!(g.cash_rupees > 500);
    }
}
