//! Offline mission progression for DILLI. Walking is never a command.
//!
//! The host resolves physical proximity **at interaction time**, authorizes
//! entry to mapped content, and owns disk I/O. No engine, map or simulation
//! records are stored here.
//!
//! ```
//! use dilli_progression::{Area, Content, Progress, Stop};
//!
//! let mut progress = Progress::new();
//! let content = Content { central_park: true, ..Content::default() };
//! assert!(progress.can_enter(Some(Area::BBlock), content));
//! let offer = progress.next(content).unwrap();
//! // Only on player confirmation at the verified B Block arcade anchor:
//! progress.apply(offer.command, Stop::BBlockArcade, content)?;
//! assert!(!progress.can_enter(Some(Area::CentralPark), content));
//! assert_eq!(Progress::from_snapshot(&progress.snapshot())?, progress);
//! # Ok::<(), dilli_progression::Error>(())
//! ```

#![forbid(unsafe_code)]

mod catalog;
mod save;

pub use catalog::{Area, Command, Mission, Objective, Stop};
use catalog::{Phase, STEPS};

/// Host-verified geometry, interaction anchors and safe access, not achievements.
/// Default: only the starting block is authored.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct Content {
    pub central_park: bool,
    pub rajiv_chowk: bool,
    /// A separately enabled, verified public garden extension.
    pub palika_terrace: bool,
}

impl Content {
    fn ready(self, area: Area) -> bool {
        match area {
            Area::BBlock => true,
            Area::CentralPark => self.central_park,
            Area::RajivChowk => self.rajiv_chowk,
            Area::PalikaTerrace => self.palika_terrace && self.central_park && self.rajiv_chowk,
        }
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Access {
    Disabled,
    Locked,
    Unlocked,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Outcome {
    Accepted(Mission),
    Advanced(Mission),
    Unlocked(Area),
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Error {
    UnknownCommand,
    UnexpectedCommand,
    WrongStop,
    ContentUnavailable,
    InvalidSnapshot,
    UnsupportedVersion,
    StaleSnapshot,
}

impl std::fmt::Display for Error {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str(match self {
            Self::UnknownCommand => "Unknown mission action",
            Self::UnexpectedCommand => "That action is not the current objective",
            Self::WrongStop => "Move to the objective before interacting",
            Self::ContentUnavailable => "The required mapped content is unavailable",
            Self::InvalidSnapshot => "Invalid DILLI progression record",
            Self::UnsupportedVersion => "Unsupported DILLI progression version",
            Self::StaleSnapshot => "This record would roll back mission progress",
        })
    }
}

impl std::error::Error for Error {}

/// The quests form a chain. Each reachable ledger is exactly one prefix of
/// STEPS. Only the in-memory cursor uses an index; the save contains stable IDs.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct Progress {
    cursor: usize,
}

impl Progress {
    pub const fn new() -> Self {
        Self { cursor: 0 }
    }

    fn ledger(&self) -> &[Objective] {
        &STEPS[..self.cursor]
    }

    pub fn completed(&self, mission: Mission) -> bool {
        self.ledger()
            .iter()
            .any(|step| step.mission == mission && step.phase == Phase::Finish)
    }

    /// Readiness overrides access, never erases an earned unlock.
    pub fn access(&self, area: Area, content: Content) -> Access {
        if !content.ready(area) {
            Access::Disabled
        } else if area == Area::BBlock
            || self
                .ledger()
                .iter()
                .any(|step| step.phase == Phase::Finish && step.mission.unlocks() == area)
        {
            Access::Unlocked
        } else {
            Access::Locked
        }
    }

    /// Only gate entry to authored content, never an exit. None is ordinary
    /// public outdoor space; the host still enforces physical walkability.
    pub fn can_enter(&self, destination: Option<Area>, content: Content) -> bool {
        destination.is_none_or(|area| self.access(area, content) == Access::Unlocked)
    }

    /// An offered mission isn't active until explicitly accepted. A suspended
    /// mission remains active, ready to resume when the host restores content.
    pub fn active(&self) -> Option<Mission> {
        let step = STEPS.get(self.cursor)?;
        (step.phase != Phase::Accept).then_some(step.mission)
    }

    /// Offer or pending action. Hide a whole quest if its reward or any of
    /// its stops is missing; never send the player into a locked area.
    pub fn next(&self, content: Content) -> Option<Objective> {
        let step = STEPS.get(self.cursor)?;
        let usable = content.ready(step.mission.unlocks())
            && STEPS
                .iter()
                .filter(|s| s.mission == step.mission)
                .all(|s| self.access(s.stop.area(), content) == Access::Unlocked);
        usable.then_some(*step)
    }

    /// Submit the command shown to the player, not a freshly substituted
    /// command. Unique, single-use IDs reject old input and duplicate finishes.
    pub fn apply(
        &mut self,
        command: Command,
        actual_stop: Stop,
        content: Content,
    ) -> Result<Outcome, Error> {
        if STEPS.get(self.cursor).map(|s| s.command) != Some(command) {
            return Err(Error::UnexpectedCommand);
        }
        let step = self.next(content).ok_or(Error::ContentUnavailable)?;
        if step.stop != actual_stop {
            return Err(Error::WrongStop);
        }
        let outcome = match step.phase {
            Phase::Accept => Outcome::Accepted(step.mission),
            Phase::Advance => Outcome::Advanced(step.mission),
            Phase::Finish => Outcome::Unlocked(step.mission.unlocks()),
        };
        self.cursor += 1;
        Ok(outcome)
    }
}
