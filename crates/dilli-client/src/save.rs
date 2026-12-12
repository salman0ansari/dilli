use dilli_sim::GameState;
use dilli_world::{Point, World};
use std::{
    fs::{self, File, OpenOptions},
    io::{self, Read, Write},
    path::{Path, PathBuf},
    time::{SystemTime, UNIX_EPOCH},
};

const HEADER: &str = "DILLI/1";
const MAX_SAVE: u64 = 16_384;
pub const START_SEED: u64 = 4_500;

pub fn default_path() -> Option<PathBuf> {
    std::env::var_os("DILLI_SAVE")
        .filter(|s| !s.is_empty())
        .map(PathBuf::from)
        .or_else(|| {
            let root = std::env::var_os("XDG_DATA_HOME")
                .filter(|s| !s.is_empty())
                .map(PathBuf::from)
                .or_else(|| {
                    std::env::var_os("HOME").map(|p| PathBuf::from(p).join(".local/share"))
                })?;
            Some(root.join("dilli").join("neighbourhood.save"))
        })
}

fn invalid(message: &str) -> io::Error {
    io::Error::new(io::ErrorKind::InvalidData, message)
}

pub fn load(path: &Path) -> io::Result<Option<(World, Point, GameState)>> {
    let file = match File::open(path) {
        Ok(file) => file,
        Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(None),
        Err(e) => return Err(e),
    };
    if !file.metadata()?.is_file() {
        return Err(invalid("not a regular save file"));
    }
    let mut raw = String::new();
    file.take(MAX_SAVE + 1).read_to_string(&mut raw)?;
    if raw.len() as u64 > MAX_SAVE {
        return Err(invalid("save exceeds size limit"));
    }
    decode(&raw).map(Some)
}

fn decode(raw: &str) -> io::Result<(World, Point, GameState)> {
    let (head, payload) = raw
        .split_once('\n')
        .ok_or_else(|| invalid("missing state"))?;
    let mut parts = head.split_ascii_whitespace();
    if parts.next() != Some(HEADER) {
        return Err(invalid("unknown save version"));
    }
    fn number<T: std::str::FromStr>(x: Option<&str>) -> io::Result<T> {
        x.and_then(|s| s.parse().ok())
            .ok_or_else(|| invalid("invalid save position"))
    }
    let seed = number(parts.next())?;
    let point = Point::new(number(parts.next())?, number(parts.next())?);
    if parts.next().is_some() {
        return Err(invalid("unexpected save header"));
    }
    let world = World::generate(seed);
    if !world.is_walkable(point) {
        return Err(invalid("position is not walkable"));
    }
    let game =
        GameState::from_snapshot(payload).map_err(|_| invalid("invalid simulation state"))?;
    Ok((world, point, game))
}

pub fn write(path: &Path, world: &World, pos: Point, game: &GameState) -> io::Result<()> {
    let parent = path
        .parent()
        .filter(|p| !p.as_os_str().is_empty())
        .unwrap_or(Path::new("."));
    fs::create_dir_all(parent)?;
    let nonce = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_nanos();
    let temp = parent.join(format!(".dilli.save.tmp.{}.{nonce}", std::process::id()));
    let result = (|| {
        let mut file = OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(&temp)?;
        let raw = format!(
            "{HEADER} {} {} {}\n{}",
            world.seed(),
            pos.x,
            pos.y,
            game.snapshot()
        );
        if raw.len() as u64 > MAX_SAVE {
            return Err(invalid("save exceeds size limit"));
        }
        file.write_all(raw.as_bytes())?;
        file.sync_all()?;
        // On Linux a same-directory rename keeps the previous save if writing fails.
        fs::rename(&temp, path)
    })();
    if result.is_err() {
        let _ = fs::remove_file(&temp);
    }
    result
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn round_trip_neighbourhood_and_state() {
        let world = World::generate(START_SEED);
        let point = world.spawn();
        let game = GameState::new(START_SEED);
        let enc = format!(
            "{HEADER} {} {} {}\n{}",
            world.seed(),
            point.x,
            point.y,
            game.snapshot()
        );
        let (restored, restored_point, restored_state) = decode(&enc).unwrap();
        assert_eq!(world.seed(), restored.seed());
        assert_eq!(point, restored_point);
        assert_eq!(game.snapshot(), restored_state.snapshot());
    }

    #[test]
    fn refuses_invalid_world_position_or_format() {
        assert!(decode("DILLI/99 7 1 1\ncorrupt").is_err());
        assert!(decode("DILLI/1 8 999 999\ncorrupt").is_err());
        assert!(decode("DILLI/1 8 0 0 EXTRA\ncorrupt").is_err());
        assert!(decode("empty").is_err());
    }
}
