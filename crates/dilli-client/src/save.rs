use dilli_sim::GameState;
use dilli_world::{District, GroundPos, Point, World};
use std::{
    fs::{self, File, OpenOptions},
    io::{self, Read, Write},
    path::{Path, PathBuf},
    time::{SystemTime, UNIX_EPOCH},
};

const CURRENT: &str = "DILLI/3";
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

pub fn load(path: &Path) -> io::Result<Option<(World, GroundPos, GameState)>> {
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

fn code(district: District) -> &'static str {
    match district {
        District::East => "east",
        District::RangrezBagh => "rangrez",
    }
}

fn parse_code(input: Option<&str>) -> io::Result<District> {
    match input {
        Some("east") => Ok(District::East),
        Some("rangrez") => Ok(District::RangrezBagh),
        _ => Err(invalid("unknown district")),
    }
}

fn number<T: std::str::FromStr>(value: Option<&str>) -> io::Result<T> {
    value
        .and_then(|s| s.parse().ok())
        .ok_or_else(|| invalid("invalid save coordinate"))
}

fn decode(raw: &str) -> io::Result<(World, GroundPos, GameState)> {
    let (head, payload) = raw
        .split_once('\n')
        .ok_or_else(|| invalid("missing state"))?;
    let mut parts = head.split_ascii_whitespace();
    let version = parts.next();
    if !matches!(version, Some("DILLI/1" | "DILLI/2" | CURRENT)) {
        return Err(invalid("unknown save version"));
    }
    let seed: u64 = number(parts.next())?;
    let district = if version == Some("DILLI/1") {
        District::East
    } else {
        parse_code(parts.next())?
    };
    let world = World::for_district(seed, district);
    let pos = if version == Some(CURRENT) {
        GroundPos::new(number(parts.next())?, number(parts.next())?)
    } else {
        let tile = Point::new(number(parts.next())?, number(parts.next())?);
        if !world.is_walkable(tile) {
            return Err(invalid("old save tile is not walkable"));
        }
        world.ground_center(tile)
    };
    if parts.next().is_some() || !pos.x.is_finite() || !pos.z.is_finite() || !world.can_stand(pos) {
        return Err(invalid(
            "saved position is outside a walkable part of the district",
        ));
    }
    let game =
        GameState::from_snapshot(payload).map_err(|_| invalid("invalid simulation state"))?;
    if game.seed() != seed {
        return Err(invalid("simulation and world seeds do not match"));
    }
    Ok((world, pos, game))
}

fn encode(world: &World, pos: GroundPos, game: &GameState) -> io::Result<String> {
    if world.seed() != game.seed()
        || !pos.x.is_finite()
        || !pos.z.is_finite()
        || !world.can_stand(pos)
    {
        return Err(invalid("refusing to write inconsistent position or state"));
    }
    let raw = format!(
        "{CURRENT} {} {} {} {}\n{}",
        world.seed(),
        code(world.district()),
        pos.x,
        pos.z,
        game.snapshot()
    );
    if raw.len() as u64 > MAX_SAVE {
        return Err(invalid("save exceeds size limit"));
    }
    Ok(raw)
}

pub fn write(path: &Path, world: &World, pos: GroundPos, game: &GameState) -> io::Result<()> {
    let raw = encode(world, pos, game)?;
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
    let file = OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&temp)?;
    let result = (|| {
        let mut file = file;
        file.write_all(raw.as_bytes())?;
        file.sync_all()?;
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
    fn round_trip_exact_position_in_both_districts() {
        for district in [District::East, District::RangrezBagh] {
            let world = World::for_district(START_SEED, district);
            let pos = world.move_ground(world.ground_center(world.spawn()), 0.52, 0.28);
            let game = GameState::new(START_SEED);
            let raw = encode(&world, pos, &game).unwrap();
            let (loaded, loaded_pos, loaded_game) = decode(&raw).unwrap();
            assert_eq!(loaded.district(), district);
            assert_eq!(pos.x.to_bits(), loaded_pos.x.to_bits());
            assert_eq!(pos.z.to_bits(), loaded_pos.z.to_bits());
            assert_eq!(loaded_game.snapshot(), game.snapshot());
        }
    }

    #[test]
    fn previous_playable_save_opens_at_center_of_same_tile() {
        let world = World::generate(START_SEED);
        let spawn = world.spawn();
        let game = GameState::new(START_SEED);
        let raw = format!(
            "DILLI/1 {} {} {}\n{}",
            START_SEED,
            spawn.x,
            spawn.y,
            game.snapshot()
        );
        let (loaded, pos, _) = decode(&raw).unwrap();
        assert_eq!(loaded.ground_tile(pos), Some(spawn));
        assert_eq!(loaded.district(), District::East);
    }

    #[test]
    fn invalid_position_and_version_do_not_repair_silently() {
        let game = GameState::new(START_SEED).snapshot();
        for head in [
            "DILLI/3 4500 east NaN 55",
            "DILLI/3 4500 east -10 55",
            "DILLI/2 4500 nowhere 0 0",
            "DILLI/1 4500 999 999",
            "DILLI/999 4500 east 55 55",
        ] {
            assert!(decode(&format!("{head}\n{game}")).is_err());
        }
    }
}
