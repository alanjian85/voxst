use clap::Parser;

#[derive(Parser)]
struct Args {
    #[arg(long, default_value = "127.0.0.1")]
    server: String,

    #[arg(long, default_value_t = 46000)]
    port: u16,

    #[arg(long, default_value = "Player")]
    name: String,

    #[arg(long)]
    listen: Option<String>,

    #[arg(long, default_value = "world.lua")]
    world: String,
}

fn main() {
    let args = Args::parse();
    let (width, height) = crossterm::terminal::size().expect("unable to fetch the terminal size");

    if let Err(e) = voxst::run(
        width as usize,
        height as usize,
        &args.server,
        args.port,
        &args.name,
        args.listen.as_deref(),
        &args.world,
    ) {
        eprintln!("Application error: {e}");
    }
}
