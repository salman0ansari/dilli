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

fn finish_original(path: &Path, mode: &str) -> Value {
    let mut state = status(path, mode);
    for _ in 0..6 {
        let next = &state["next"];
        assert_ne!(next["mission"], "The garden handbill");
        let (ok, changed) = act(
            path,
            mode,
            &state,
            next["command"].as_str().unwrap(),
            next["stop"].as_str().unwrap(),
        );
        assert!(ok, "{changed}");
        state = changed;
    }
    status(path, mode)
}

#[test]
fn old_save_is_preserved_across_opt_in_acceptance_and_delivery() {
    let root = Probe::new();
    let path = root.path();
    let extra = root.0.join("progression.v1.palika-v1");
    let old = finish_original(&path, "all");
    let legacy = fs::read(&path).unwrap();
    let offer = status(&path, "all+palika");
    assert_eq!(offer["snapshot"], old["snapshot"]);
    assert_eq!(offer["access"]["palika-terrace"], "locked");
    assert!(offer["active"].is_null());
    assert_eq!(offer["next"]["command"], "palika.accept");
    assert!(!extra.exists());
    assert!(
        !act(
            &path,
            "all",
            &old,
            "palika.accept",
            "central-park.south-path"
        )
        .0
    );
    assert!(
        !act(
            &path,
            "all+palika",
            &offer,
            "palika.accept",
            "palika.public-steps"
        )
        .0
    );
    assert!(!extra.exists());
    let accepted = act(
        &path,
        "all+palika",
        &offer,
        "palika.accept",
        "central-park.south-path",
    );
    assert!(accepted.0);
    let started = status(&path, "all+palika");
    assert_eq!(started, accepted.1);
    assert_eq!(started["active"], "The garden handbill");
    assert_eq!(started["access"]["palika-terrace"], "locked");
    assert_eq!(status(&path, "all"), old);
    // An earned preview cannot start a mission on an unrelated fresh
    // profile that has never completed the two prerequisite errands.
    let fresh = Probe::new();
    fs::copy(&extra, fresh.0.join("progression.v1.palika-v1")).unwrap();
    let not_earned = status(&fresh.path(), "all+palika");
    assert!(not_earned["active"].is_null() && !fresh.path().exists());
    assert_eq!(not_earned["next"]["command"], "sketchbook.accept");
    assert_eq!(not_earned["access"]["palika-terrace"], "locked");
    let selected = fs::read(&extra).unwrap();
    assert!(
        !act(
            &path,
            "all+palika",
            &offer,
            "palika.accept",
            "central-park.south-path"
        )
        .0
    );
    assert!(
        !act(
            &path,
            "all+palika",
            &started,
            "palika.deliver",
            "central-park.south-path"
        )
        .0
    );
    assert_eq!(fs::read(&extra).unwrap(), selected);
    let (ok, changed) = act(
        &path,
        "all+palika",
        &started,
        "palika.deliver",
        "palika.public-steps",
    );
    assert!(ok && changed["unlocked"] == "palika-terrace");
    let complete = status(&path, "all+palika");
    assert_eq!(complete["access"]["palika-terrace"], "unlocked");
    assert!(complete["next"].is_null() && complete["active"].is_null());
    assert!(
        !act(
            &path,
            "all+palika",
            &started,
            "palika.deliver",
            "palika.public-steps"
        )
        .0
    );
    assert_eq!(fs::read(&path).unwrap(), legacy);
    assert_eq!(status(&path, "all"), old);
}

#[test]
fn invalid_or_unearned_companion_never_overrides_the_original() {
    let root = Probe::new();
    let path = root.path();
    let extra = root.0.join("progression.v1.palika-v1");
    let terminal = finish_original(&path, "all+palika");
    assert!(terminal["active"].is_null());
    assert_eq!(terminal["access"]["palika-terrace"], "locked");
    assert!(!extra.exists());
    let old = fs::read(&path).unwrap();
    for fixture in [
        Vec::new(),
        b"corrupted".to_vec(),
        old.clone(),
        vec![b'x'; 257],
    ] {
        fs::write(&extra, &fixture).unwrap();
        let current = status(&path, "all+palika");
        assert_eq!(current["access"]["b-block"], "unlocked");
        assert_eq!(current["access"]["central-park"], "unlocked");
        assert_eq!(current["access"]["rajiv-chowk"], "unlocked");
        assert_eq!(current["access"]["palika-terrace"], "disabled");
        assert!(current["next"].is_null());
        assert!(
            !act(
                &path,
                "all+palika",
                &terminal,
                "palika.accept",
                "central-park.south-path"
            )
            .0
        );
        assert_eq!(fs::read(&extra).unwrap(), fixture);
        assert_eq!(fs::read(&path).unwrap(), old);
    }
}
