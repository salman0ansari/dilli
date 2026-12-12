use crate::PrintRole;
use std::fmt;

/// The client decides which actions are available at a particular spot on the map.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Action {
    Eat,
    Rest,
    Work,
    Ride,
    Wait,
    Talk,
    PayRent,
}

impl Action {
    pub const ALL: [Self; 7] = [
        Self::Eat,
        Self::Rest,
        Self::Work,
        Self::Ride,
        Self::Wait,
        Self::Talk,
        Self::PayRent,
    ];

    pub const fn label(self) -> &'static str {
        match self {
            Self::Eat => "Eat",
            Self::Rest => "Rest",
            Self::Work => "Work",
            Self::Ride => "Ride",
            Self::Wait => "Wait",
            Self::Talk => "Talk",
            Self::PayRent => "Pay rent",
        }
    }
}

impl fmt::Display for Action {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.label())
    }
}

/// Promotions take effect after a completed shift, not at the start of that shift.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Job {
    StockHelper,
    CounterAssistant,
    ShiftLead,
}

impl Job {
    pub const fn for_shifts(shifts: u32) -> Self {
        match shifts {
            0..=2 => Self::StockHelper,
            3..=9 => Self::CounterAssistant,
            _ => Self::ShiftLead,
        }
    }

    pub const fn label(self) -> &'static str {
        match self {
            Self::StockHelper => "Stock helper",
            Self::CounterAssistant => "Counter assistant",
            Self::ShiftLead => "Shift lead",
        }
    }

    /// Base pay before the day's demand, referrals and supplier pickup.
    pub const fn wage_rupees(self) -> i32 {
        match self {
            Self::StockHelper => 110,
            Self::CounterAssistant => 145,
            Self::ShiftLead => 180,
        }
    }
}

impl fmt::Display for Job {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.label())
    }
}

/// One stable city condition per date. No rerolling on preview, reload or rejection.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Forecast {
    Clear,
    MarketRush,
    Showers,
    StallSpecial,
}

impl Forecast {
    pub(crate) fn for_day(seed: u64, day: u32) -> Self {
        // SplitMix64 finalizer with a date-based counter. All operations are
        // explicitly wrapping, so debug/release and 32/64-bit results agree.
        let mut x = seed.wrapping_add(u64::from(day).wrapping_mul(0x9e37_79b9_7f4a_7c15));
        x = (x ^ (x >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        x = (x ^ (x >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        match (x ^ (x >> 31)) & 7 {
            0 | 1 => Self::MarketRush,
            2 => Self::Showers,
            3 => Self::StallSpecial,
            _ => Self::Clear,
        }
    }
}

impl fmt::Display for Forecast {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::Clear => "Clear skies",
            Self::MarketRush => "Market rush: +₹20 per shift",
            Self::Showers => "Showers: rides take 15m longer",
            Self::StallSpecial => "Paratha special: ₹5 off",
        })
    }
}

/// First-time favours earned by spending time with the neighbour, Noor.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Favour {
    TiffinDiscount,
    Referral,
    SharedFare,
}

impl fmt::Display for Favour {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::TiffinDiscount => "Noor introduces you to the cook. Save ₹5 on meals.",
            Self::Referral => "Noor puts in a good word. Earn ₹10 more per shift.",
            Self::SharedFare => "Split the last-mile fare with Noor. Save ₹5 per ride.",
        })
    }
}

/// Narrative records in the order they happened. Amounts in an event are
/// descriptive; `Outcome::cash_delta` already includes every cash movement.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum Event {
    Meal { price_rupees: i32 },
    CommunityMeal,
    Slept { in_arrears: bool },
    Shift { job: Job, pay_rupees: i32 },
    Promotion(Job),
    PrintShift { role: PrintRole, pay_rupees: i32 },
    ApprenticeshipComplete,
    Ride { collected_stock: bool },
    Waited,
    TeaWithNoor,
    Favour(Favour),
    RentPaid { paid_rupees: i32, left_rupees: i32 },
    NewDay { day: u32, forecast: Forecast },
    RentAccrued { due_rupees: i32 },
    RentWarning,
}

impl fmt::Display for Event {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Meal { price_rupees } => write!(f, "Hot paratha for ₹{price_rupees}"),
            Self::CommunityMeal => f.write_str("The community kitchen serves you a free meal."),
            Self::Slept { in_arrears: false } => f.write_str("Eight hours of sleep at home"),
            Self::Slept { in_arrears: true } => {
                f.write_str("Overdue rent kept you up. Less energy regained.")
            }
            Self::Shift { job, pay_rupees } => write!(f, "{job}: earned ₹{pay_rupees}"),
            Self::Promotion(job) => write!(f, "Promoted to {job}!"),
            Self::PrintShift { role, pay_rupees } => write!(f, "{role}: earned ₹{pay_rupees}"),
            Self::ApprenticeshipComplete => {
                f.write_str("Training complete. The next print shift pays the press hand rate.")
            }
            Self::Ride {
                collected_stock: true,
            } => f.write_str("Picked up supplies. +₹40 on the next kirana shift."),
            Self::Ride {
                collected_stock: false,
            } => f.write_str("Metro ride. Supplies already collected."),
            Self::Waited => f.write_str("An hour passes in the lane."),
            Self::TeaWithNoor => f.write_str("You catch up with Noor over chai."),
            Self::Favour(favour) => favour.fmt(f),
            Self::RentPaid {
                paid_rupees,
                left_rupees,
            } => write!(f, "Paid ₹{paid_rupees} rent. ₹{left_rupees} left."),
            Self::NewDay { day, forecast } => write!(f, "Day {day}: {forecast}"),
            Self::RentAccrued { due_rupees } => write!(f, "Rent due: ₹{due_rupees}"),
            Self::RentWarning => f.write_str("A week's rent is due. Pay some to sleep better."),
        }
    }
}

/// A completed action. Signed deltas are measured *after* clipping meters to 0..=100.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct Outcome {
    pub action: Action,
    pub minutes: u32,
    pub cash_delta: i32,
    pub hunger_delta: i16,
    pub energy_delta: i16,
    pub friendship_delta: i16,
    pub career_delta: u32,
    pub rent_delta: i32,
    pub events: Vec<Event>,
}

impl fmt::Display for Outcome {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        if let Some(Event::PrintShift { role, .. }) = self.events.first() {
            write!(f, "{role} · {}m", self.minutes)?;
        } else {
            write!(f, "{} · {}m", self.action, self.minutes)?;
        }
        match self.cash_delta.cmp(&0) {
            std::cmp::Ordering::Less => write!(f, " · -₹{}", self.cash_delta.unsigned_abs())?,
            std::cmp::Ordering::Greater => write!(f, " · +₹{}", self.cash_delta)?,
            std::cmp::Ordering::Equal => {}
        }
        if self.events.contains(&Event::ApprenticeshipComplete) {
            f.write_str(" · Press hand unlocked")?;
        }
        Ok(())
    }
}

/// A rejected action never changes game state, including the clock.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum GameError {
    InsufficientCash {
        required_rupees: i32,
        available_rupees: i32,
    },
    NotHungry,
    ShiftClosed,
    PrintClosed,
    TooHungry,
    TooTired,
    TooTiredForPrint,
    AlreadyTalked,
    NoRentDue,
    ClockOverflow,
    BalanceOverflow,
    InvalidState,
    InvalidSnapshot,
    UnsupportedSnapshotVersion,
}

impl fmt::Display for GameError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::InsufficientCash {
                required_rupees,
                available_rupees,
            } => write!(f, "Need ₹{required_rupees}. You have ₹{available_rupees}."),
            Self::NotHungry => f.write_str("You're full."),
            Self::ShiftClosed => f.write_str("Start a 3h shift between 08:00 and 17:00."),
            Self::PrintClosed => f.write_str("Start a 4h print shift between 09:00 and 12:00."),
            Self::TooHungry => f.write_str("Eat before your shift."),
            Self::TooTired => f.write_str("Rest before your shift. You need 25 energy."),
            Self::TooTiredForPrint => f.write_str("Rest before printing. You need 36 energy."),
            Self::AlreadyTalked => f.write_str("Catch up with Noor again tomorrow."),
            Self::NoRentDue => f.write_str("Rent is paid up."),
            Self::ClockOverflow => f.write_str("This action would exceed the game clock."),
            Self::BalanceOverflow => f.write_str("This action would exceed the cash limit."),
            Self::InvalidState => f.write_str("The game state is inconsistent."),
            Self::InvalidSnapshot => f.write_str("This save is damaged or incomplete."),
            Self::UnsupportedSnapshotVersion => {
                f.write_str("This save uses an unsupported version.")
            }
        }
    }
}

impl std::error::Error for GameError {}
