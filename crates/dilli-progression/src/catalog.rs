use crate::Error;

/// Optional areas refer to playable public exterior content, not every
/// nearby pavement and never station platforms, tunnels or interiors.
#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub enum Area {
    BBlock,
    CentralPark,
    RajivChowk,
}

impl Area {
    pub const fn id(self) -> &'static str {
        match self {
            Self::BBlock => "b-block",
            Self::CentralPark => "central-park",
            Self::RajivChowk => "rajiv-chowk",
        }
    }
}

#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub enum Stop {
    BBlockArcade,
    BBlockWestWalk,
    ParkPath,
}

impl Stop {
    pub const fn id(self) -> &'static str {
        match self {
            Self::BBlockArcade => "b-block.arcade",
            Self::BBlockWestWalk => "b-block.west-walk",
            Self::ParkPath => "central-park.path",
        }
    }

    pub const fn area(self) -> Area {
        match self {
            Self::BBlockArcade | Self::BBlockWestWalk => Area::BBlock,
            Self::ParkPath => Area::CentralPark,
        }
    }
}

#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub enum Mission {
    LostSketchbook,
    ParkPrints,
}

impl Mission {
    pub const fn title(self) -> &'static str {
        match self {
            Self::LostSketchbook => "Noor's lost sketchbook",
            Self::ParkPrints => "Prints for the park",
        }
    }

    pub const fn unlocks(self) -> Area {
        match self {
            Self::LostSketchbook => Area::CentralPark,
            Self::ParkPrints => Area::RajivChowk,
        }
    }
}

/// A single-use action ID. A UI may retain this between prompt and input.
#[derive(Clone, Copy, Debug, Eq, Hash, PartialEq)]
pub struct Command(&'static str);

impl Command {
    pub const fn id(self) -> &'static str {
        self.0
    }
}

impl std::str::FromStr for Command {
    type Err = Error;

    fn from_str(id: &str) -> Result<Self, Self::Err> {
        STEPS
            .iter()
            .map(|step| step.command)
            .find(|cmd| cmd.id() == id)
            .ok_or(Error::UnknownCommand)
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(super) enum Phase {
    Accept,
    Advance,
    Finish,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Objective {
    pub mission: Mission,
    pub command: Command,
    pub stop: Stop,
    pub prompt: &'static str,
    pub(super) phase: Phase,
}

// Append-only for save format v1. IDs are not display strings or map IDs.
pub(super) const STEPS: [Objective; 6] = [
    Objective {
        mission: Mission::LostSketchbook,
        phase: Phase::Accept,
        command: Command("sketchbook.accept"),
        stop: Stop::BBlockArcade,
        prompt: "Offer to find Noor's sketchbook at B Block",
    },
    Objective {
        mission: Mission::LostSketchbook,
        phase: Phase::Advance,
        command: Command("sketchbook.collect"),
        stop: Stop::BBlockWestWalk,
        prompt: "Pick up the sketchbook on B Block's west walk",
    },
    Objective {
        mission: Mission::LostSketchbook,
        phase: Phase::Finish,
        command: Command("sketchbook.return"),
        stop: Stop::BBlockArcade,
        prompt: "Return the sketchbook to Noor at the arcade",
    },
    Objective {
        mission: Mission::ParkPrints,
        phase: Phase::Accept,
        command: Command("prints.accept"),
        stop: Stop::BBlockArcade,
        prompt: "Take Noor's prints for delivery to Central Park",
    },
    Objective {
        mission: Mission::ParkPrints,
        phase: Phase::Advance,
        command: Command("prints.deliver"),
        stop: Stop::ParkPath,
        prompt: "Hand over the prints on the park path and collect a receipt",
    },
    Objective {
        mission: Mission::ParkPrints,
        phase: Phase::Finish,
        command: Command("prints.receipt"),
        stop: Stop::BBlockArcade,
        prompt: "Give Noor the receipt at the B Block arcade",
    },
];
