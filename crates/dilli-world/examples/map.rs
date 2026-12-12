//! cargo run -p dilli-world --example map -- 4500 rangrez
use dilli_world::{District, World};
use std::{env, process::ExitCode};

fn main() -> ExitCode {
    let mut args = env::args().skip(1);
    let seed = args.next().as_deref().unwrap_or("0").parse::<u64>();
    let district = match args.next().as_deref() {
        None | Some("east") => Some(District::East),
        Some("rangrez") => Some(District::RangrezBagh),
        _ => None,
    };
    let (Ok(seed), Some(district), None) = (seed, district, args.next()) else {
        eprintln!("Usage: map [unsigned-decimal-seed [east|rangrez]]");
        return ExitCode::FAILURE;
    };
    let world = World::for_district(seed, district);
    let place = match district {
        District::East => "DILLI",
        District::RangrezBagh => "DILLI / Rangrez Bagh",
    };
    println!(
        "{place} / seed {seed} / {}x{}",
        world.width(),
        world.height()
    );
    print!("{}", world.ascii());
    println!("H home  F food  J job  M metro  # roof  t tree  = road  + lane  . court");
    ExitCode::SUCCESS
}
