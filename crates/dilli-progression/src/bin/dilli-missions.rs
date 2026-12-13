//! Local Godot bridge. No shell, network, or world coordinates cross here.
//! The host only sends a command after verifying physical interaction range.

use std::{
    env,
    ffi::OsString,
    fs::{self, File, OpenOptions},
    io::{self, Read, Write},
    path::{Path, PathBuf},
};

use dilli_progression::{Access, Area, Content, Mission, Outcome, Progress, Stop};
use serde_json::{Value, json};

type Result<T> = std::result::Result<T, Box<dyn std::error::Error>>;

const MAX_SNAPSHOT: u64 = 256;

fn load(path: &Path) -> Result<Option<Progress>> {
    match fs::symlink_metadata(path) {
        Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(None),
        Err(e) => Err(e.into()),
        Ok(m) if m.is_file() && m.len() <= MAX_SNAPSHOT => {
            let mut saved = String::new();
            File::open(path)?
                .take(MAX_SNAPSHOT + 1)
                .read_to_string(&mut saved)?;
            Ok(Some(Progress::from_snapshot(&saved)?))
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

// Older binaries require the six-action ledger to stay exactly as it was.
// The optional companion can only extend that terminal prefix; it cannot
// supply or replace the old unlocks, and is never created by a status read.
struct Session {
    progress: Progress,
    target: PathBuf,
    content: Content,
    preview: bool,
}

fn has_handbill(p: &Progress) -> bool {
    p.active() == Some(Mission::GardenHandbill) || p.completed(Mission::GardenHandbill)
}

fn session(path: &Path, content: Content) -> Result<Session> {
    let primary = load(path)?.unwrap_or_default();
    if has_handbill(&primary) {
        return Err("The preview ledger cannot replace the original save".into());
    }
    let mut session = Session {
        progress: primary,
        target: path.to_owned(),
        content,
        preview: content.palika_terrace,
    };
    if session.preview && session.progress.completed(Mission::ParkPrints) {
        session.target = sibling(path, ".palika-v1")?;
        match load(&session.target) {
            Ok(None) => {}
            // from_snapshot already validated each of the six prerequisite
            // actions and both record types use the same canonical prefix.
            Ok(Some(extra)) if has_handbill(&extra) => session.progress = extra,
            // Preserve an invalid companion for recovery. Neither granting
            // entry nor silently replacing it on the next interaction is safe.
            _ => session.content.palika_terrace = false,
        }
    }
    Ok(session)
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
    [
        Stop::BBlockArcade,
        Stop::BBlockWestWalk,
        Stop::ParkPath,
        Stop::ParkSouthPath,
        Stop::GardenSteps,
    ]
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

fn status(session: &Session, outcome: Option<Outcome>) -> Value {
    let progress = &session.progress;
    let content = session.content;
    let mut access: serde_json::Map<_, _> = [Area::BBlock, Area::CentralPark, Area::RajivChowk]
        .into_iter()
        .map(|area| {
            (
                area.id().into(),
                json!(access_name(progress.access(area, content))),
            )
        })
        .collect();
    if session.preview {
        let area = Area::PalikaTerrace;
        access.insert(
            area.id().into(),
            json!(access_name(progress.access(area, content))),
        );
    }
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
            ..Content::default()
        },
        mode @ ("all" | "all+palika") => Content {
            central_park: true,
            rajiv_chowk: true,
            palika_terrace: mode == "all+palika",
        },
        _ => return Err("Unknown mission-area availability".into()),
    };
    if mode == "status" && args.len() == 3 {
        return Ok(status(&session(path, content)?, None));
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
    let mut current = session(path, content)?;
    if current.progress != expected {
        return Err("Mission progress changed in another window; refresh and try again".into());
    }
    let outcome = current
        .progress
        .apply(action, actual_stop, current.content)?;
    save(&current.target, &current.progress)?;
    if current.preview && outcome == Outcome::Unlocked(Area::RajivChowk) {
        current = session(path, content)?;
    }
    Ok(status(&current, Some(outcome)))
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
