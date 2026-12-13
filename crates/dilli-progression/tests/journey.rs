use dilli_progression::{
    Access::{Disabled, Locked, Unlocked},
    Area::{BBlock, CentralPark, RajivChowk},
    Command, Content, Error,
    Mission::{LostSketchbook, ParkPrints},
    Outcome::{self, Accepted, Advanced},
    Progress, Stop,
    Stop::{BBlockArcade, BBlockWestWalk, ParkPath},
};

const READY: Content = Content {
    central_park: true,
    rajiv_chowk: true,
    palika_terrace: false,
};
const ROUTE: [(&str, Stop, Outcome); 6] = [
    ("sketchbook.accept", BBlockArcade, Accepted(LostSketchbook)),
    (
        "sketchbook.collect",
        BBlockWestWalk,
        Advanced(LostSketchbook),
    ),
    (
        "sketchbook.return",
        BBlockArcade,
        Outcome::Unlocked(CentralPark),
    ),
    ("prints.accept", BBlockArcade, Accepted(ParkPrints)),
    ("prints.deliver", ParkPath, Advanced(ParkPrints)),
    (
        "prints.receipt",
        BBlockArcade,
        Outcome::Unlocked(RajivChowk),
    ),
];

fn after(count: usize) -> Progress {
    let mut p = Progress::new();
    for &(id, stop, outcome) in &ROUTE[..count] {
        let objective = p.next(READY).unwrap();
        assert_eq!(objective.command.id(), id);
        assert_eq!(objective.stop, stop);
        assert_eq!(p.apply(objective.command, stop, READY), Ok(outcome));
    }
    p
}

#[test]
fn base_game_is_open_and_incomplete_content_is_not_advertised() {
    let p = Progress::new();
    let base = Content::default();
    assert_eq!(p.active(), None);
    assert_eq!(p.next(base), None);
    assert_eq!(p.access(BBlock, base), Unlocked);
    assert_eq!(p.access(CentralPark, base), Disabled);
    assert_eq!(p.access(RajivChowk, base), Disabled);
    assert_eq!(p.access(CentralPark, READY), Locked);
    assert_eq!(p.access(RajivChowk, READY), Locked);
    assert_eq!(p.next(READY).unwrap().mission, LostSketchbook);
    assert_eq!(
        p.next(Content {
            rajiv_chowk: true,
            ..base
        }),
        None
    );
    assert_eq!(
        after(3).next(Content {
            central_park: true,
            ..base
        }),
        None
    );
}

#[test]
fn only_hand_ins_grant_access_and_walking_never_accepts_a_mission() {
    for n in 0..=ROUTE.len() {
        let p = after(n);
        let before = p.snapshot();
        let active = match n {
            1 | 2 => Some(LostSketchbook),
            4 | 5 => Some(ParkPrints),
            _ => None,
        };
        for _ in 0..20 {
            assert!(p.can_enter(None, READY));
            assert!(p.can_enter(Some(BBlock), READY));
            assert_eq!(p.can_enter(Some(CentralPark), READY), n >= 3);
            assert_eq!(p.can_enter(Some(RajivChowk), READY), n >= 6);
            assert_eq!(p.completed(LostSketchbook), n >= 3);
            assert_eq!(p.completed(ParkPrints), n >= 6);
            assert_eq!(p.active(), active);
            assert_eq!(p.next(READY).is_none(), n == ROUTE.len());
        }
        assert_eq!(p.snapshot(), before);
    }
}

#[test]
fn absent_content_suspends_without_erasing_achievements_or_blocking_an_exit() {
    let missing_park = Content {
        central_park: false,
        ..READY
    };
    let mut p = after(4);
    let delivery = p.next(READY).unwrap();
    let record = p.snapshot();
    assert_eq!(p.active(), Some(ParkPrints));
    assert_eq!(p.next(missing_park), None);
    assert_eq!(p.access(CentralPark, missing_park), Disabled);
    assert!(!p.can_enter(Some(CentralPark), missing_park));
    assert!(p.can_enter(None, missing_park));
    assert!(p.can_enter(Some(BBlock), missing_park));
    assert_eq!(
        p.apply(delivery.command, ParkPath, missing_park),
        Err(Error::ContentUnavailable)
    );
    assert_eq!(p.snapshot(), record);

    let mut resumed = Progress::from_snapshot(&record).unwrap();
    assert!(resumed.completed(LostSketchbook));
    assert_eq!(resumed.next(READY), Some(delivery));
    assert_eq!(
        resumed.apply(delivery.command, ParkPath, READY),
        Ok(Advanced(ParkPrints))
    );
    let receipt = resumed.next(READY).unwrap();
    assert_eq!(
        resumed.apply(receipt.command, BBlockArcade, READY),
        Ok(Outcome::Unlocked(RajivChowk))
    );
    assert_eq!(resumed.active(), None);
    assert_eq!(resumed.access(RajivChowk, Content::default()), Disabled);
    assert_eq!(resumed.access(RajivChowk, missing_park), Unlocked);
    assert_eq!(resumed.access(CentralPark, READY), Unlocked);
}

#[test]
fn every_command_at_every_stop_and_readiness_is_checked_before_commit() {
    for n in 0..=ROUTE.len() {
        let original = after(n);
        for (index, &(id, required, outcome)) in ROUTE.iter().enumerate() {
            for actual in [BBlockArcade, BBlockWestWalk, ParkPath] {
                for mask in 0..4 {
                    let mut p = original.clone();
                    let content = Content {
                        central_park: mask & 1 != 0,
                        rajiv_chowk: mask & 2 != 0,
                        palika_terrace: false,
                    };
                    let expected = if n != index {
                        Err(Error::UnexpectedCommand)
                    } else if !content.central_park || (n >= 3 && !content.rajiv_chowk) {
                        Err(Error::ContentUnavailable)
                    } else if actual != required {
                        Err(Error::WrongStop)
                    } else {
                        Ok(outcome)
                    };
                    let result = p.apply(id.parse().unwrap(), actual, content);
                    assert_eq!(
                        result, expected,
                        "n={n} id={id} stop={actual:?} mask={mask}"
                    );
                    if result.is_err() {
                        assert_eq!(p, original);
                    } else {
                        assert_eq!(p, after(n + 1));
                    }
                }
            }
        }
    }
    for invalid in [
        "",
        "walk",
        "prints.accept ",
        "sketchbook.accept\0",
        "SKETCHBOOK.ACCEPT",
    ] {
        assert_eq!(invalid.parse::<Command>(), Err(Error::UnknownCommand));
    }
}

#[test]
fn every_save_point_restores_exactly_and_load_never_replays_a_reward() {
    assert_eq!(after(0).snapshot(), "dilli-progression|1||b7e1eb858aaee4fc");
    assert_eq!(
        after(6).snapshot(),
        concat!(
            "dilli-progression|1|sketchbook.accept,sketchbook.collect,sketchbook.return,",
            "prints.accept,prints.deliver,prints.receipt|021cce8381f6ce60"
        )
    );
    for n in 0..=ROUTE.len() {
        let p = after(n);
        let record = p.snapshot();
        for ending in ["", "\n", "\r\n"] {
            let reloaded = Progress::from_snapshot(&format!("{record}{ending}")).unwrap();
            assert_eq!(reloaded, p);
            assert_eq!(reloaded.snapshot(), record);
        }
        for live in 0..=ROUTE.len() {
            let mut session = after(live);
            if live > n {
                assert_eq!(session.restore(&record), Err(Error::StaleSnapshot));
                assert_eq!(session, after(live));
            } else {
                session.restore(&record).unwrap();
                assert_eq!(session, p);
                if n > 0 {
                    let (id, stop, _) = ROUTE[n - 1];
                    assert_eq!(
                        session.apply(id.parse().unwrap(), stop, READY),
                        Err(Error::UnexpectedCommand)
                    );
                    assert_eq!(session, p);
                }
            }
        }
    }
}

#[test]
fn reset_uses_a_new_ledger_and_corrupt_or_foreign_records_do_not_replace_either() {
    let finished = after(6);
    let mut fresh = Progress::new();
    let original = fresh.snapshot();
    let record = finished.snapshot();
    assert_eq!(fresh.access(CentralPark, READY), Locked);
    assert_eq!(
        fresh.apply("prints.receipt".parse().unwrap(), BBlockArcade, READY),
        Err(Error::UnexpectedCommand)
    );
    assert_eq!(
        fresh.restore(&record.replace("|1|", "|2|")),
        Err(Error::UnsupportedVersion)
    );
    for invalid in [
        String::new(),
        "x".repeat(257),
        format!("{record}\n\n"),
        format!("{record} "),
        format!("{record}é"),
        record.replace("prints.receipt", "prints.accept"),
        record.replace("021cce8381f6ce60", "021cce8381f6ce61"),
        "dilli-sim|1|42".into(),
        "dilli-sim|2|42".into(),
        "dilli-client|3|42".into(),
    ] {
        assert_eq!(fresh.restore(&invalid), Err(Error::InvalidSnapshot));
        assert_eq!(fresh.snapshot(), original);
    }
    for end in 0..record.len() {
        assert_eq!(fresh.restore(&record[..end]), Err(Error::InvalidSnapshot));
        assert_eq!(fresh.snapshot(), original);
    }
    assert_eq!(finished.access(RajivChowk, READY), Unlocked);
    fresh.restore(&record).unwrap();
    assert_eq!(fresh, finished);
}

#[test]
fn the_garden_errand_is_explicit_and_needs_both_old_unlocks() {
    use dilli_progression::{Area::PalikaTerrace, Mission::GardenHandbill, Stop::*};
    let preview = Content {
        palika_terrace: true,
        ..READY
    };
    for done in 0..=6 {
        let old = after(done);
        let original = old.snapshot();
        let mut p = Progress::from_snapshot(&original).unwrap();
        assert_eq!(p.active(), old.active());
        assert_eq!(p.access(PalikaTerrace, READY), Disabled);
        assert_eq!(p.access(PalikaTerrace, preview), Locked);
        assert_eq!(
            p.access(CentralPark, preview),
            old.access(CentralPark, READY)
        );
        assert_eq!(p.access(RajivChowk, preview), old.access(RajivChowk, READY));
        if done < 6 {
            assert_eq!(p.next(preview), old.next(READY));
            assert_eq!(
                p.apply("palika.accept".parse().unwrap(), ParkSouthPath, preview),
                Err(Error::UnexpectedCommand)
            );
            assert_eq!(p.snapshot(), original);
            continue;
        }
        let offer = p.next(preview).unwrap();
        assert_eq!((offer.mission, offer.stop), (GardenHandbill, ParkSouthPath));
        for content in [
            READY,
            Content {
                central_park: false,
                ..preview
            },
            Content {
                rajiv_chowk: false,
                ..preview
            },
        ] {
            assert!(p.next(content).is_none());
            assert_eq!(
                p.apply(offer.command, ParkSouthPath, content),
                Err(Error::ContentUnavailable)
            );
        }
        assert_eq!(
            p.apply(offer.command, GardenSteps, preview),
            Err(Error::WrongStop)
        );
        assert_eq!(p.snapshot(), original);
        assert_eq!(
            p.apply(offer.command, ParkSouthPath, preview),
            Ok(Accepted(GardenHandbill))
        );
        p = Progress::from_snapshot(&p.snapshot()).unwrap();
        assert_eq!(p.active(), Some(GardenHandbill));
        assert!(!p.can_enter(Some(PalikaTerrace), preview));
        assert!(p.next(READY).is_none());
        let delivery = p.next(preview).unwrap();
        assert_eq!(delivery.stop, GardenSteps);
        assert_eq!(
            p.apply(delivery.command, ParkSouthPath, preview),
            Err(Error::WrongStop)
        );
        assert_eq!(
            p.apply(delivery.command, GardenSteps, preview),
            Ok(Outcome::Unlocked(PalikaTerrace))
        );
        let completed = p.snapshot();
        assert!(completed.len() < 256);
        assert_eq!(Progress::from_snapshot(&completed), Ok(p.clone()));
        assert_eq!(p.active(), None);
        assert!(p.next(preview).is_none());
        assert_eq!(
            p.apply(delivery.command, GardenSteps, preview),
            Err(Error::UnexpectedCommand)
        );
        for area in [BBlock, CentralPark, RajivChowk, PalikaTerrace] {
            assert!(p.can_enter(Some(area), preview));
        }
        assert_eq!(p.access(PalikaTerrace, READY), Disabled);
    }
}
