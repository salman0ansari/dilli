//! Canonical single-line records. The caller owns the file/container and can
//! store its own map, player location and UI settings separately.

use crate::{GameError, GameState};
use std::fmt::Write;
use std::str::FromStr;

const MAGIC: &str = "dilli-sim";
const V1: &str = "1";
const V2: &str = "2";
const MAX_BYTES: usize = 256;

// FNV-1a detects accidental edits/truncation, not malicious modification.
fn checksum(bytes: &[u8]) -> u64 {
    bytes.iter().fold(0xcbf2_9ce4_8422_2325, |hash, byte| {
        (hash ^ u64::from(*byte)).wrapping_mul(0x100_0000_01b3)
    })
}

fn decimal<T: FromStr>(field: Option<&str>) -> Result<T, GameError> {
    let s = field.ok_or(GameError::InvalidSnapshot)?;
    if s.is_empty() || (s.starts_with('0') && s.len() > 1) || !s.bytes().all(|b| b.is_ascii_digit())
    {
        return Err(GameError::InvalidSnapshot);
    }
    s.parse().map_err(|_| GameError::InvalidSnapshot)
}

impl GameState {
    /// Keep the original v1 bytes until the first print shift. A v2 record
    /// adds a single print count; all earlier field positions are unchanged.
    pub fn snapshot(&self) -> String {
        let version = if self.print_shifts == 0 { V1 } else { V2 };
        let mut line = format!(
            "{MAGIC}|{version}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}|{}",
            self.seed,
            self.minute,
            self.cash_rupees,
            self.hunger,
            self.energy,
            self.career_progress,
            self.rent_due_rupees,
            self.friendship,
            self.last_talk_day,
            self.last_kitchen_day,
            u8::from(self.carrying_stock),
        );
        if version == V2 {
            write!(line, "|{}", self.print_shifts).expect("formatting into a String cannot fail");
        }
        let tag = checksum(line.as_bytes());
        write!(line, "|{tag:016x}").expect("formatting into a String cannot fail");
        line
    }

    /// Parse and validate a new session without touching a running game.
    /// An optional final LF or CRLF is accepted for line-oriented save files.
    pub fn from_snapshot(text: &str) -> Result<Self, GameError> {
        if text.len() > MAX_BYTES || !text.is_ascii() {
            return Err(GameError::InvalidSnapshot);
        }
        let line = text
            .strip_suffix("\r\n")
            .or_else(|| text.strip_suffix('\n'))
            .unwrap_or(text);
        let (body, tag) = line.rsplit_once('|').ok_or(GameError::InvalidSnapshot)?;
        let mut fields = body.split('|');
        if fields.next() != Some(MAGIC) {
            return Err(GameError::InvalidSnapshot);
        }
        let version = fields.next().ok_or(GameError::InvalidSnapshot)?;
        if !matches!(version, V1 | V2) {
            return Err(GameError::UnsupportedSnapshotVersion);
        }
        if tag.len() != 16 || format!("{:016x}", checksum(body.as_bytes())) != tag {
            return Err(GameError::InvalidSnapshot);
        }
        let state = Self {
            seed: decimal(fields.next())?,
            minute: decimal(fields.next())?,
            cash_rupees: decimal(fields.next())?,
            hunger: decimal(fields.next())?,
            energy: decimal(fields.next())?,
            career_progress: decimal(fields.next())?,
            rent_due_rupees: decimal(fields.next())?,
            friendship: decimal(fields.next())?,
            last_talk_day: decimal(fields.next())?,
            last_kitchen_day: decimal(fields.next())?,
            carrying_stock: match fields.next() {
                Some("0") => false,
                Some("1") => true,
                _ => return Err(GameError::InvalidSnapshot),
            },
            print_shifts: if version == V2 {
                let count = decimal(fields.next())?;
                if count == 0 {
                    return Err(GameError::InvalidSnapshot);
                }
                count
            } else {
                0
            },
        };
        if fields.next().is_some() {
            return Err(GameError::InvalidSnapshot);
        }
        state.validate()?;
        Ok(state)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn record(body: &str) -> String {
        format!("{body}|{:016x}", checksum(body.as_bytes()))
    }

    #[test]
    fn correct_checksum_is_not_enough_to_load_impossible_or_ambiguous_fields() {
        // Start with a real, valid record and recompute the checksum after each edit.
        let line = GameState::new(42).snapshot();
        let (body, _) = line.rsplit_once('|').unwrap();
        for (index, value) in [
            (2, "042"),                  // noncanonical seed
            (2, "18446744073709551616"), // wider than u64
            (3, "479"),                  // before arrival
            (3, "481"),                  // not a game tick
            (4, "-1"),                   // debt cannot be stored as cash
            (4, "+500"),                 // sign is not part of the format
            (5, "101"),                  // hunger out of range
            (6, "255"),                  // energy out of range
            (7, "4294967295"),           // impossible number of shifts
            (8, "100"),                  // rent before the first night
            (9, "15"),                   // friendship without a chat
            (10, "2"),                   // future chat
            (11, "2"),                   // future community meal
            (12, "1"),                   // stock at the instant of arrival
            (12, "2"),                   // invalid boolean
        ] {
            let mut fields: Vec<_> = body.split('|').collect();
            fields[index] = value;
            assert!(
                GameState::from_snapshot(&record(&fields.join("|"))).is_err(),
                "accepted field {index}: {value}"
            );
        }
        assert!(GameState::from_snapshot(&record(&format!("{body}|0"))).is_err());
        assert!(GameState::from_snapshot(&record(&body[..body.len() - 2])).is_err());
    }

    #[test]
    fn v2_requires_an_unambiguous_and_attainable_print_history() {
        // Valid checksums do not bypass count, time and workplace constraints.
        for body in [
            "dilli-sim|2|42|780|610|64|47|1|0|15|1|0|1", // missing count
            "dilli-sim|2|42|780|610|64|47|1|0|15|1|0|1|0", // v1 only
            "dilli-sim|2|42|780|610|64|47|1|0|15|1|0|1|01",
            "dilli-sim|2|42|780|610|64|47|1|0|15|1|0|1|4294967295",
            "dilli-sim|2|42|780|610|64|47|0|0|15|1|0|1|1", // prints exceed total
            "dilli-sim|2|42|765|610|64|47|1|0|0|0|0|0|1",  // before 13:00
            "dilli-sim|2|42|1200|610|64|47|2|0|0|0|0|0|2", // two print shifts day 1
            "dilli-sim|2|42|2640|610|64|47|7|0|0|0|0|0|2", // two print days fit six shifts
        ] {
            assert!(GameState::from_snapshot(&record(body)).is_err(), "{body}");
        }
    }
}
