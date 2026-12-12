use std::{
    fs,
    path::{Path, PathBuf},
    process::Command,
    sync::atomic::{AtomicU32, Ordering},
};

use serde_json::Value;

struct Probe(PathBuf);

impl Probe {
    fn new() -> Self {
        static NEXT: AtomicU32 = AtomicU32::new(0);
        let dir = std::env::temp_dir().join(format!(
            "dilli-bridge-{}-{}",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::Relaxed),
        ));
        fs::create_dir(&dir).unwrap();
        Self(dir)
    }

    fn path(&self) -> PathBuf {
        self.0.join("progression.v1")
    }
}

impl Drop for Probe {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

fn request(mode: &str, path: &Path, content: &str, args: &[&str]) -> (bool, Value) {
    let out = Command::new(env!("CARGO_BIN_EXE_dilli-missions"))
        .arg(mode)
        .arg(path)
        .arg(content)
        .args(args)
        .output()
        .unwrap();
    let json: Value = serde_json::from_slice(&out.stdout).unwrap();
    assert_eq!(json["version"], 1);
    (out.status.success(), json)
}

fn status(path: &Path, mode: &str) -> Value {
    let (ok, value) = request("status", path, mode, &[]);
    assert!(ok, "{value}");
    value
}

fn act(path: &Path, mode: &str, state: &Value, command: &str, stop: &str) -> (bool, Value) {
    request(
        "act",
        path,
        mode,
        &[state["snapshot"].as_str().unwrap(), command, stop],
    )
}

#[test]
fn six_acknowledged_steps_unlock_the_two_areas_across_restarts() {
    let root = Probe::new();
    let path = root.path();
    let original = status(&path, "all");
    assert!(!path.exists()); // Merely exploring never writes a save.
    assert!(original["active"].is_null());
    assert_eq!(original["access"]["b-block"], "unlocked");
    assert_eq!(original["access"]["central-park"], "locked");
    assert_eq!(original["access"]["rajiv-chowk"], "locked");
    let (ok, _) = act(
        &path,
        "all",
        &original,
        "sketchbook.accept",
        "b-block.west-walk",
    );
    assert!(!ok);
    assert!(!path.exists());
    let mut state = original;
    for (command, stop, unlocked) in [
        ("sketchbook.accept", "b-block.arcade", None),
        ("sketchbook.collect", "b-block.west-walk", None),
        ("sketchbook.return", "b-block.arcade", Some("central-park")),
        ("prints.accept", "b-block.arcade", None),
        ("prints.deliver", "central-park.path", None),
        ("prints.receipt", "b-block.arcade", Some("rajiv-chowk")),
    ] {
        assert_eq!(state["next"]["command"], command);
        assert_eq!(state["next"]["stop"], stop);
        let (ok, changed) = act(&path, "all", &state, command, stop);
        assert!(ok, "{changed}");
        assert_eq!(changed["unlocked"].as_str(), unlocked);
        let (ok, _) = act(&path, "all", &state, command, stop);
        assert!(!ok, "concurrent or stale submissions cannot commit twice");
        state = status(&path, "all");
        assert_eq!(state["snapshot"], changed["snapshot"]);
    }
    assert!(state["active"].is_null());
    assert!(state["next"].is_null());
    assert_eq!(state["access"]["central-park"], "unlocked");
    assert_eq!(state["access"]["rajiv-chowk"], "unlocked");

    let unavailable = status(&path, "starter");
    assert_eq!(unavailable["snapshot"], state["snapshot"]);
    assert_eq!(unavailable["access"]["central-park"], "disabled");
    assert_eq!(status(&path, "all"), state);
}

#[test]
fn blocked_geometry_and_invalid_save_never_advance_or_overwrite() {
    let root = Probe::new();
    let path = root.path();
    let initial = status(&path, "starter");
    assert!(initial["next"].is_null());
    assert_eq!(initial["access"]["central-park"], "disabled");
    assert!(
        !act(
            &path,
            "starter",
            &initial,
            "sketchbook.accept",
            "b-block.arcade"
        )
        .0
    );
    assert!(!path.exists());
    let bad = b"unreadable older or corrupted progress";
    fs::write(&path, bad).unwrap();
    assert!(!request("status", &path, "park", &[]).0);
    assert!(
        !act(
            &path,
            "park",
            &initial,
            "sketchbook.accept",
            "b-block.arcade"
        )
        .0
    );
    assert_eq!(fs::read(&path).unwrap(), bad);
}
