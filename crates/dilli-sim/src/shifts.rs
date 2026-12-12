//! The host chooses an employer from the current venue. Neither shift moves
//! the player or charges transit a second time.

use crate::{
    Action, Event, Forecast, GameError, GameState, Outcome, LAST_SHIFT_START, MINUTES_PER_DAY,
    REFERRAL, SHIFT_ENERGY, SHIFT_HUNGER, SHIFT_MINUTES, START_MINUTE,
};
use std::fmt;

pub const PRINT_TRAINING_SHIFTS: u32 = 2;
pub const PRINT_SHIFT_MINUTES: u32 = 4 * 60;
const PRINT_FIRST_START: u32 = 9 * 60;
const PRINT_LAST_START: u32 = 12 * 60;
const PRINT_ENERGY: u8 = 36;
const PRINT_HUNGER: u8 = 30;

/// A workplace track, distinct from rank within that track.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Shift {
    Kirana,
    PrintShop,
}

impl Shift {
    pub const ALL: [Self; 2] = [Self::Kirana, Self::PrintShop];
}

impl fmt::Display for Shift {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::Kirana => "Kirana",
            Self::PrintShop => "Print shop",
        })
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum PrintRole {
    Apprentice,
    PressHand,
}

impl PrintRole {
    pub const fn label(self) -> &'static str {
        match self {
            Self::Apprentice => "Print apprentice",
            Self::PressHand => "Press hand",
        }
    }

    /// The two training shifts pay the apprentice rate. The raise is earned
    /// when the second ends, so it applies to the next shift, not retroactively.
    pub const fn wage_rupees(self) -> i32 {
        match self {
            Self::Apprentice => 130,
            Self::PressHand => 275,
        }
    }
}

impl fmt::Display for PrintRole {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.label())
    }
}

/// A posted offer for the current game day, available even when the door is
/// closed. Start bounds are inclusive, in minutes from local midnight. The
/// listed pay includes bonuses but excludes separately paid transit.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct ShiftOffer {
    pub shift: Shift,
    pub role: &'static str,
    pub first_start: u32,
    pub last_start: u32,
    pub minutes: u32,
    pub energy_cost: u8,
    pub hunger_gain: u8,
    pub wage_rupees: i32,
}

impl ShiftOffer {
    /// Time until the next legal start, ignoring hunger, energy and location.
    /// Returns zero during the start window. Requote the wage on a new day.
    pub fn opens_in_minutes(self, minute: u32) -> u32 {
        let local = minute % MINUTES_PER_DAY;
        if local > self.last_start {
            (MINUTES_PER_DAY - local).saturating_add(self.first_start)
        } else {
            self.first_start.saturating_sub(local)
        }
    }
}

impl GameState {
    /// Completed shifts at this workplace only. The public `career_progress`
    /// counter is the sum of the two workplace counts.
    pub const fn shift_count(&self, shift: Shift) -> u32 {
        match shift {
            Shift::Kirana => self.career_progress.saturating_sub(self.print_shifts),
            Shift::PrintShop => self.print_shifts,
        }
    }

    pub const fn print_role(&self) -> PrintRole {
        if self.print_shifts < PRINT_TRAINING_SHIFTS {
            PrintRole::Apprentice
        } else {
            PrintRole::PressHand
        }
    }

    pub fn shift_wage_rupees(&self, shift: Shift) -> i32 {
        let base = match shift {
            Shift::Kirana => self.job().wage_rupees() + 40 * i32::from(self.carrying_stock),
            Shift::PrintShop => self.print_role().wage_rupees(),
        };
        base + 20 * i32::from(self.today() == Forecast::MarketRush)
            + 10 * i32::from(self.friendship >= REFERRAL)
    }

    pub fn shift_offer(&self, shift: Shift) -> ShiftOffer {
        let wage_rupees = self.shift_wage_rupees(shift);
        match shift {
            Shift::Kirana => ShiftOffer {
                shift,
                role: self.job().label(),
                first_start: START_MINUTE,
                last_start: LAST_SHIFT_START,
                minutes: SHIFT_MINUTES,
                energy_cost: SHIFT_ENERGY,
                hunger_gain: SHIFT_HUNGER,
                wage_rupees,
            },
            Shift::PrintShop => ShiftOffer {
                shift,
                role: self.print_role().label(),
                first_start: PRINT_FIRST_START,
                last_start: PRINT_LAST_START,
                minutes: PRINT_SHIFT_MINUTES,
                energy_cost: PRINT_ENERGY,
                hunger_gain: PRINT_HUNGER,
                wage_rupees,
            },
        }
    }

    /// Identical to executing the chosen shift, but never changes the session.
    pub fn preview_shift(&self, shift: Shift) -> Result<Outcome, GameError> {
        self.transition(Action::Work, shift).map(|(_, out)| out)
    }

    /// Work at the chosen venue. The client, not the simulation, checks location.
    /// A rejected shift consumes no time, supplies, energy or apprenticeship credit.
    pub fn perform_shift(&mut self, shift: Shift) -> Result<Outcome, GameError> {
        self.commit(Action::Work, shift)
    }

    /// Bound shifts by actual opening hours, not just by total elapsed time.
    /// A full day fits four kirana shifts or one print shift plus two kirana
    /// shifts. Assign a print to today when possible: it can cost at most one
    /// kirana slot, which is always at least as good as using a prior day.
    pub(super) fn work_history_fits(&self) -> bool {
        let local = self.minute % MINUTES_PER_DAY;
        let today_print =
            u32::from(self.print_shifts != 0 && local >= PRINT_FIRST_START + PRINT_SHIFT_MINUTES);
        let prior_prints = self.print_shifts - today_print;
        let prior_days = self.day() - 1;
        if self.print_shifts > self.career_progress || prior_prints > prior_days {
            return false;
        }
        let day_length = LAST_SHIFT_START + SHIFT_MINUTES - START_MINUTE;
        let prior_slots = prior_days * (day_length / SHIFT_MINUTES) - prior_prints;
        let elapsed_today = local.saturating_sub(START_MINUTE).min(day_length);
        let today_slots =
            today_print + (elapsed_today - today_print * PRINT_SHIFT_MINUTES) / SHIFT_MINUTES;
        self.career_progress <= prior_slots + today_slots
    }

    pub(super) fn work(&mut self, shift: Shift, events: &mut Vec<Event>) -> Result<u32, GameError> {
        let offer = self.shift_offer(shift);
        if offer.opens_in_minutes(self.minute) != 0 {
            return Err(match shift {
                Shift::Kirana => GameError::ShiftClosed,
                Shift::PrintShop => GameError::PrintClosed,
            });
        }
        if self.hunger > 100 - offer.hunger_gain {
            return Err(GameError::TooHungry);
        }
        if self.energy < offer.energy_cost {
            return Err(match shift {
                Shift::Kirana => GameError::TooTired,
                Shift::PrintShop => GameError::TooTiredForPrint,
            });
        }
        let pay_rupees = offer.wage_rupees;
        self.cash_rupees = self
            .cash_rupees
            .checked_add(pay_rupees)
            .ok_or(GameError::BalanceOverflow)?;
        self.needs(i16::from(offer.hunger_gain), -i16::from(offer.energy_cost));
        match shift {
            Shift::Kirana => {
                let job = self.job();
                self.carrying_stock = false;
                self.career_progress += 1;
                events.push(Event::Shift { job, pay_rupees });
                if self.job() != job {
                    events.push(Event::Promotion(self.job()));
                }
            }
            Shift::PrintShop => {
                let role = self.print_role();
                self.career_progress += 1;
                self.print_shifts += 1;
                events.push(Event::PrintShift { role, pay_rupees });
                if self.print_role() != role {
                    events.push(Event::ApprenticeshipComplete);
                }
            }
        }
        Ok(offer.minutes)
    }
}
