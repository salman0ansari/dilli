use crate::{Error, Progress, STEPS};

const MAGIC: &str = "dilli-progression";
const VERSION: &str = "1";
const MAX_BYTES: usize = 256;

// FNV-1a is a corruption check, not proof of authenticity.
fn checksum(body: &str) -> u64 {
    body.bytes().fold(0xcbf2_9ce4_8422_2325, |hash, byte| {
        (hash ^ u64::from(byte)).wrapping_mul(0x100_0000_01b3)
    })
}

impl Progress {
    /// Canonical independent sidecar record. No positions, readiness flags,
    /// duplicate unlock lists or simulation fields.
    pub fn snapshot(&self) -> String {
        let actions = self
            .ledger()
            .iter()
            .map(|step| step.command.id())
            .collect::<Vec<_>>()
            .join(",");
        let body = format!("{MAGIC}|{VERSION}|{actions}");
        format!("{body}|{:016x}", checksum(&body))
    }

    /// Load a new session. Accept a single optional final LF or CRLF.
    pub fn from_snapshot(text: &str) -> Result<Self, Error> {
        if text.len() > MAX_BYTES || !text.is_ascii() {
            return Err(Error::InvalidSnapshot);
        }
        let line = text
            .strip_suffix("\r\n")
            .or_else(|| text.strip_suffix('\n'))
            .unwrap_or(text);
        let (body, tag) = line.rsplit_once('|').ok_or(Error::InvalidSnapshot)?;
        let mut fields = body.split('|');
        if fields.next() != Some(MAGIC) {
            return Err(Error::InvalidSnapshot);
        }
        let version = fields.next().ok_or(Error::InvalidSnapshot)?;
        if version != VERSION {
            return Err(Error::UnsupportedVersion);
        }
        let actions = fields.next().ok_or(Error::InvalidSnapshot)?;
        if fields.next().is_some() || tag != format!("{:016x}", checksum(body)) {
            return Err(Error::InvalidSnapshot);
        }

        // A valid checksum cannot authorize skipping, duplicating or
        // reordering actions. Loading awards no rewards or side effects.
        let mut progress = Self::new();
        if !actions.is_empty() {
            for id in actions.split(',') {
                if STEPS.get(progress.cursor).map(|step| step.command.id()) != Some(id) {
                    return Err(Error::InvalidSnapshot);
                }
                progress.cursor += 1;
            }
        }
        Ok(progress)
    }

    /// Refresh a live session from its own sidecar. Never roll back a ledger;
    /// use a different Progress instance for an intentional new game.
    pub fn restore(&mut self, text: &str) -> Result<(), Error> {
        let candidate = Self::from_snapshot(text)?;
        if candidate.cursor < self.cursor {
            return Err(Error::StaleSnapshot);
        }
        *self = candidate;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn even_rechecksummed_non_prefix_histories_are_invalid() {
        for actions in [
            "sketchbook",
            "sketchbook.return",
            "prints.accept",
            "sketchbook.accept,",
            "sketchbook.accept,sketchbook.accept",
            "sketchbook.accept,sketchbook.return",
            "sketchbook.accept,sketchbook.collect,prints.deliver",
            "sketchbook.accept|central-park",
            "sketchbook.accept,sketchbook.collect,sketchbook.return,prints.accept,prints.deliver,prints.receipt,prints.receipt",
        ] {
            let body = format!("{MAGIC}|{VERSION}|{actions}");
            let line = format!("{body}|{:016x}", checksum(&body));
            assert_eq!(
                Progress::from_snapshot(&line),
                Err(Error::InvalidSnapshot),
                "{actions}"
            );
        }
    }
}
