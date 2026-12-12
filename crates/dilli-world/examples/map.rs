//! cargo run -p dilli-world --example map -- 2026
use dilli_world::World;
use std::{env, process::ExitCode};

fn main() -> ExitCode {
    let mut args = env::args().skip(1);
    let seed = args.next().as_deref().unwrap_or("0").parse::<u64>();
    let (Ok(seed), None) = (seed, args.next()) else {
        eprintln!("Usage: map [unsigned-decimal-seed]");
        return ExitCode::FAILURE;
    };
    let world = World::generate(seed);
    println!("DILLI / seed {seed} / {}x{}", world.width(), world.height());
    print!("{}", world.ascii());
    println!("H home  F food  J job  M metro  # roof  t tree  = road  + lane  . court");
    ExitCode::SUCCESS
}
