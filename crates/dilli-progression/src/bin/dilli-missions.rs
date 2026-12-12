//! Local Godot bridge. No shell, network, or world coordinates cross here.
//! The host only sends a command after verifying physical interaction range.

use std::{
    env,
    ffi::OsString,
    fs::{self, File, OpenOptions},
    io::{self, Read, Write},
    path::{Path, PathBuf},
};

use dilli_progression::{Access, Area, Content, Outcome, Progress, Stop};
use serde_json::{Value, json};

type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;

const MAX_SNAPSHOT: u64 = 256;

fn load(path: &Path) -> Result<Progress> {
    match fs::symlink_metadata(path) {
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(Progress::new()),
        Err(e) => Err(e.into()),
        Ok(m) if m.is_file() && m.len() <= MAX_SNAPSHOT => {
            let mut saved = String::new();
            File::open(path)?
                .take(MAX_SNAPSHOT + 1)
                .read_to_string(&mut saved)?;
            Ok(Progress::from_snapshot(&saved)?)
        }
        Ok(_) => Err("Mission save must be a small regular file".into()),
    }
}

fn sibling(path: &Path, suffix: &str) -> Result<PathBuf> {
    let mut name = path
        .file_name()
        .ok_or("Missing mission filename")?
        .to_owned();
    name.push(suffix);
    Ok(path.with_file_name(name))
}

fn save(path: &Path, progress: &Progress) -> Result<()> {
    // Save to the same filesystem, sync data, then replace in one rename.
    // A failed write or replace cannot remove the previous valid save.
    for attempt in 0..32 {
        let temp = sibling(path, &format!(".tmp.{}.{attempt}", std::process::id()))?;
        let mut file = match OpenOptions::new().write(true).create_new(true).open(&temp) {
            Ok(file) => file,
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => continue,
            Err(e) => return Err(e.into()),
        };
        let staged = (|| -> io::Result<()> {
            writeln!(file, "{}", progress.snapshot())?;
            file.sync_all()?;
            Ok(())
        })();
        drop(file);
        let replaced = staged.and_then(|()| fs::rename(&temp, path));
        if replaced.is_err() {
            let _ = fs::remove_file(&temp);
        }
        return Ok(replaced?);
    }
    Err("Could not create mission save staging file".into())
}

fn word(value: Option<&OsString>) -> Result<&str> {
    value
        .and_then(|v| v.to_str())
        .ok_or_else(|| "Missing or invalid bridge argument".into())
}

fn stop(id: &str) -> Result<Stop> {
    [Stop::BBlockArcade, Stop::BBlockWestWalk, Stop::ParkPath]
        .into_iter()
        .find(|stop| stop.id() == id)
        .ok_or_else(|| "Unknown mapped interaction point".into())
}

fn access_name(access: Access) -> &'static str {
    match access {
        Access::Disabled => "disabled",
        Access::Locked => "locked",
        Access::Unlocked => "unlocked",
    }
}

fn status(progress: &Progress, content: Content, outcome: Option<Outcome>) -> Value {
    let access: serde_json::Map<_, _> = [Area::BBlock, Area::CentralPark, Area::RajivChowk]
        .into_iter()
        .map(|area| {
            (
                area.id().into(),
                json!(access_name(progress.access(area, content))),
            )
        })
        .collect();
    let next = progress.next(content).map(|step| {
        json!({
            "command": step.command.id(),
            "stop": step.stop.id(),
            "mission": step.mission.title(),
            "prompt": step.prompt,
        })
    });
    let active = progress.active().map(|mission| mission.title());
    let unlocked = match outcome {
        Some(Outcome::Unlocked(area)) => Some(area.id()),
        _ => None,
    };
    json!({
        "version": 1,
        "snapshot": progress.snapshot(),
        "access": access,
        "next": next,
        "active": active,
        "unlocked": unlocked,
    })
}

fn command(args: &[OsString]) -> Result<Value> {
    let mode = word(args.first())?;
    let path = Path::new(args.get(1).ok_or("Missing mission save path")?);
    if !path.is_absolute() || path.file_name().is_none() {
        return Err("Mission save path must be absolute".into());
    }
    let content = match word(args.get(2))? {
        "starter" => Content::default(),
        "park" => Content {
            central_park: true,
            rajiv_chowk: false,
        },
        "all" => Content {
            central_park: true,
            rajiv_chowk: true,
        },
        _ => return Err("Unknown mission-area availability".into()),
    };
    if mode == "status" && args.len() == 3 {
        return Ok(status(&load(path)?, content, None));
    }
    if mode != "act" || args.len() != 6 {
        return Err("Expected status or act with a snapshot, action and stop".into());
    }
    let expected = Progress::from_snapshot(word(args.get(3))?)?;
    let action = word(args.get(4))?.parse()?;
    let actual_stop = stop(word(args.get(5))?)?;
    // Lease covers read, compare, apply and replace. Keep the inert lock file
    // in place so another instance cannot acquire a different lock inode.
    let lock = OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(sibling(path, ".lock")?)?;
    lock.try_lock()?;
    let mut progress = load(path)?;
    if progress != expected {
        return Err("Mission progress changed in another window; refresh and try again".into());
    }
    let outcome = progress.apply(action, actual_stop, content)?;
    save(path, &progress)?;
    Ok(status(&progress, content, Some(outcome)))
}

fn main() {
    match command(&env::args_os().skip(1).collect::<Vec<_>>()) {
        Ok(v) => println!("{v}"),
        Err(e) => {
            println!("{}", json!({ "version": 1, "error": e.to_string() }));
            std::process::exit(1);
        }
    }
}
