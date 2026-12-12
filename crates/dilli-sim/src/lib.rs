//! Dilli's offline, deterministic first-neighbourhood simulation.
//!
//! The host owns movement, location checks, rendering and disk I/O. In-game time
//! advances only on successful actions. A preview runs the very same transition,
//! so even a shift that earns a promotion or a sleep spanning midnight is safe
//! to inspect before the player commits.
//!
//! ```
//! use dilli_sim::{Action, GameState};
//!
//! let mut game = GameState::new(42);
//! let offer = game.preview(Action::Work)?;
//! assert_eq!(game.clock(), "08:00");
//! assert_eq!(game.perform(Action::Work)?, offer);
//! assert_eq!(game.clock(), "11:00");
//! assert_eq!(GameState::from_snapshot(&game.snapshot())?, game);
//! # Ok::<(), dilli_sim::GameError>(())
//! ```

#![forbid(unsafe_code)]

mod model;
mod save;

pub use model::{Action, Event, Favour, Forecast, GameError, Job, Outcome};

pub const MINUTES_PER_DAY: u32 = 24 * 60;
pub const START_MINUTE: u32 = 8 * 60;
pub const START_CASH_RUPEES: i32 = 500;
pub const NIGHTLY_RENT_RUPEES: i32 = 100;
pub const ARREARS_RUPEES: i32 = 7 * NIGHTLY_RENT_RUPEES;
pub const SHIFT_MINUTES: u32 = 3 * 60;

const LAST_SHIFT_START: u32 = 17 * 60;
const SHIFT_ENERGY: u8 = 25;
const SHIFT_HUNGER: u8 = 20;
const FRIENDSHIP_GAIN: u8 = 15;
const TIFFIN: u8 = 30;
const REFERRAL: u8 = 60;
const SHARED_FARE: u8 = 90;

/// One player's complete simulation state. Keep it private to a session; use
/// [`GameState::perform`] to change it and [`GameState::snapshot`] to persist it.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct GameState {
    /// Absolute minutes from midnight on day 1. The arrival is at 08:00.
    pub minute: u32,
    pub cash_rupees: i32,
    /// 0 = full, 100 = very hungry.
    pub hunger: u8,
    /// 0 = exhausted, 100 = rested.
    pub energy: u8,
    /// Completed shifts. Promotions at 3 and 10 shifts.
    pub career_progress: u32,
    /// Rupees owed for unpaid nights. Rent accrues at midnight, never by cash auto-debit.
    pub rent_due_rupees: i32,
    /// Relationship with neighbour Noor, 0 to 100.
    pub friendship: u8,
    seed: u64,
    last_talk_day: u32,
    last_kitchen_day: u32,
    carrying_stock: bool,
}

impl GameState {
    pub const fn new(seed: u64) -> Self {
        Self {
            minute: START_MINUTE,
            cash_rupees: START_CASH_RUPEES,
            hunger: 30,
            energy: 82,
            career_progress: 0,
            rent_due_rupees: 0,
            friendship: 0,
            seed,
            last_talk_day: 0,
            last_kitchen_day: 0,
            carrying_stock: false,
        }
    }

    /// Day numbering, unlike clock time, begins at 1.
    pub const fn day(&self) -> u32 {
        self.minute / MINUTES_PER_DAY + 1
    }

    pub const fn hour(&self) -> u8 {
        ((self.minute % MINUTES_PER_DAY) / 60) as u8
    }

    pub const fn minute_of_hour(&self) -> u8 {
        (self.minute % 60) as u8
    }

    pub fn clock(&self) -> String {
        format!("{:02}:{:02}", self.hour(), self.minute_of_hour())
    }

    pub const fn age_years(&self) -> u32 {
        18 + (self.day() - 1) / 365
    }

    pub const fn job(&self) -> Job {
        Job::for_shifts(self.career_progress)
    }

    pub fn today(&self) -> Forecast {
        Forecast::for_day(self.seed, self.day())
    }

    pub const fn carrying_stock(&self) -> bool {
        self.carrying_stock
    }

    pub const fn in_arrears(&self) -> bool {
        self.rent_due_rupees >= ARREARS_RUPEES
    }

    /// The posted price before an emergency community meal, if eligible.
    pub fn meal_price_rupees(&self) -> i32 {
        30 - 5 * i32::from(self.today() == Forecast::StallSpecial)
            - 5 * i32::from(self.friendship >= TIFFIN)
    }

    /// A free kitchen meal once per day prevents an empty wallet from locking
    /// the player out of both food and work. Sleeping and waiting are also free.
    pub fn community_meal_available(&self) -> bool {
        self.hunger >= 100 - SHIFT_HUNGER
            && self.cash_rupees < self.meal_price_rupees()
            && self.last_kitchen_day != self.day()
    }

    pub fn ride_price_rupees(&self) -> i32 {
        20 - 5 * i32::from(self.friendship >= SHARED_FARE)
    }

    /// Pay for a shift starting now, even when the shop is not open.
    pub fn wage_rupees(&self) -> i32 {
        self.job().wage_rupees()
            + 20 * i32::from(self.today() == Forecast::MarketRush)
            + 10 * i32::from(self.friendship >= REFERRAL)
            + 40 * i32::from(self.carrying_stock)
    }

    /// Simulate the action without reserving a resource or consuming a daily event.
    pub fn preview(&self, action: Action) -> Result<Outcome, GameError> {
        self.transition(action).map(|(_, outcome)| outcome)
    }

    /// Stage and validate the entire action before replacing the live session.
    pub fn perform(&mut self, action: Action) -> Result<Outcome, GameError> {
        let (next, outcome) = self.transition(action)?;
        *self = next;
        Ok(outcome)
    }

    fn transition(&self, action: Action) -> Result<(Self, Outcome), GameError> {
        self.validate()?;
        let mut next = self.clone();
        let mut events = Vec::new();
        let minutes = next.apply(action, &mut events)?;
        next.minute = self
            .minute
            .checked_add(minutes)
            .ok_or(GameError::ClockOverflow)?;
        // Every action is shorter than one day. Prices, favours and emergency
        // meals use the date of departure; rent is settled at midnight afterwards.
        if self.day() != next.day() {
            next.rent_due_rupees = next
                .rent_due_rupees
                .checked_add(NIGHTLY_RENT_RUPEES)
                .ok_or(GameError::BalanceOverflow)?;
            events.push(Event::NewDay {
                day: next.day(),
                forecast: next.today(),
            });
            events.push(Event::RentAccrued {
                due_rupees: next.rent_due_rupees,
            });
            if !self.in_arrears() && next.in_arrears() {
                events.push(Event::RentWarning);
            }
        }
        next.validate()?;
        let outcome = Outcome {
            action,
            minutes,
            cash_delta: next.cash_rupees - self.cash_rupees,
            hunger_delta: i16::from(next.hunger) - i16::from(self.hunger),
            energy_delta: i16::from(next.energy) - i16::from(self.energy),
            friendship_delta: i16::from(next.friendship) - i16::from(self.friendship),
            career_delta: next.career_progress - self.career_progress,
            rent_delta: next.rent_due_rupees - self.rent_due_rupees,
            events,
        };
        Ok((next, outcome))
    }

    fn spend(&mut self, amount: i32) -> Result<(), GameError> {
        if self.cash_rupees < amount {
            return Err(GameError::InsufficientCash {
                required_rupees: amount,
                available_rupees: self.cash_rupees,
            });
        }
        self.cash_rupees -= amount;
        Ok(())
    }

    fn needs(&mut self, hunger: i16, energy: i16) {
        self.hunger = (i16::from(self.hunger) + hunger).clamp(0, 100) as u8;
        self.energy = (i16::from(self.energy) + energy).clamp(0, 100) as u8;
    }

    fn apply(&mut self, action: Action, events: &mut Vec<Event>) -> Result<u32, GameError> {
        match action {
            Action::Eat => {
                if self.hunger == 0 {
                    return Err(GameError::NotHungry);
                }
                if self.community_meal_available() {
                    self.last_kitchen_day = self.day();
                    events.push(Event::CommunityMeal);
                } else {
                    let price_rupees = self.meal_price_rupees();
                    self.spend(price_rupees)?;
                    events.push(Event::Meal { price_rupees });
                }
                self.needs(-50, 5);
                Ok(15)
            }
            Action::Rest => {
                let in_arrears = self.in_arrears();
                self.needs(16, if in_arrears { 48 } else { 72 });
                events.push(Event::Slept { in_arrears });
                Ok(8 * 60)
            }
            Action::Work => self.work(events),
            Action::Ride => {
                self.spend(self.ride_price_rupees())?;
                events.push(Event::Ride {
                    collected_stock: !self.carrying_stock,
                });
                // Extra round trips never stack the one-off supplier bonus.
                self.carrying_stock = true;
                let showers = self.today() == Forecast::Showers;
                self.needs(if showers { 3 } else { 2 }, -3);
                Ok(if showers { 45 } else { 30 })
            }
            Action::Wait => {
                self.needs(4, -2);
                events.push(Event::Waited);
                Ok(60)
            }
            Action::Talk => {
                if self.last_talk_day == self.day() {
                    return Err(GameError::AlreadyTalked);
                }
                self.last_talk_day = self.day();
                self.needs(2, 4);
                let before = self.friendship;
                self.friendship = (before + FRIENDSHIP_GAIN).min(100);
                events.push(Event::TeaWithNoor);
                for (threshold, favour) in [
                    (TIFFIN, Favour::TiffinDiscount),
                    (REFERRAL, Favour::Referral),
                    (SHARED_FARE, Favour::SharedFare),
                ] {
                    if before < threshold && self.friendship >= threshold {
                        events.push(Event::Favour(favour));
                    }
                }
                Ok(30)
            }
            Action::PayRent => {
                if self.rent_due_rupees == 0 {
                    return Err(GameError::NoRentDue);
                }
                // Partial payments are allowed. Never auto-borrow or spend below zero.
                let paid_rupees = self.rent_due_rupees.min(self.cash_rupees).max(1);
                self.spend(paid_rupees)?;
                self.rent_due_rupees -= paid_rupees;
                self.needs(1, 0);
                events.push(Event::RentPaid {
                    paid_rupees,
                    left_rupees: self.rent_due_rupees,
                });
                Ok(15)
            }
        }
    }

    fn work(&mut self, events: &mut Vec<Event>) -> Result<u32, GameError> {
        if !(START_MINUTE..=LAST_SHIFT_START).contains(&(self.minute % MINUTES_PER_DAY)) {
            return Err(GameError::ShiftClosed);
        }
        if self.hunger > 100 - SHIFT_HUNGER {
            return Err(GameError::TooHungry);
        }
        if self.energy < SHIFT_ENERGY {
            return Err(GameError::TooTired);
        }
        let job = self.job();
        let pay_rupees = self.wage_rupees();
        self.cash_rupees = self
            .cash_rupees
            .checked_add(pay_rupees)
            .ok_or(GameError::BalanceOverflow)?;
        self.carrying_stock = false;
        self.career_progress += 1;
        self.needs(i16::from(SHIFT_HUNGER), -i16::from(SHIFT_ENERGY));
        events.push(Event::Shift { job, pay_rupees });
        if self.job() != job {
            events.push(Event::Promotion(self.job()));
        }
        Ok(SHIFT_MINUTES)
    }

    /// Check meter bounds and cross-field consistency. This is also called on
    /// loading a snapshot and on both sides of every transition.
    pub fn validate(&self) -> Result<(), GameError> {
        let elapsed = self.minute.saturating_sub(START_MINUTE);
        let accrued = (self.day() - 1) as i32 * NIGHTLY_RENT_RUPEES;
        let minimum_chats = u32::from(self.friendship).div_ceil(u32::from(FRIENDSHIP_GAIN));
        // Use widened arithmetic here: even malformed saves must never overflow.
        let minimum_elapsed = u64::from(self.career_progress) * u64::from(SHIFT_MINUTES)
            + u64::from(minimum_chats) * 30
            + u64::from(self.last_kitchen_day != 0) * 15
            + u64::from(self.carrying_stock) * 30;
        let local = self.minute % MINUTES_PER_DAY;
        let shifts_per_day = (LAST_SHIFT_START - START_MINUTE) / SHIFT_MINUTES + 1;
        let possible_shifts = (self.day() - 1) * shifts_per_day
            + (local.saturating_sub(START_MINUTE) / SHIFT_MINUTES).min(shifts_per_day);
        if self.minute < START_MINUTE
            || self.minute % 15 != 0
            || self.cash_rupees < 0
            || self.hunger > 100
            || self.energy > 100
            || self.friendship > 100
            || !(0..=accrued).contains(&self.rent_due_rupees)
            || self.last_talk_day > self.day()
            || self.last_kitchen_day > self.day()
            || self.last_talk_day < minimum_chats
            || (self.last_talk_day == 0) != (self.friendship == 0)
            || (self.friendship != 100 && self.friendship % FRIENDSHIP_GAIN != 0)
            || (self.last_talk_day == self.day() && local < 30)
            || (self.last_kitchen_day == self.day() && local < 15)
            || self.career_progress > possible_shifts
            || u64::from(elapsed) < minimum_elapsed
        {
            return Err(GameError::InvalidState);
        }
        Ok(())
    }
}
