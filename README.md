# voxst

**voxst** is a multiplayer 3D voxel sandbox game running entirely in ANSI terminals (no GPU or GUI required). The client is written in Rust, and the project includes two functionally identical server implementations: a **C server** (recommended for remote deployment and demos) and a **Rust server** (used by default for development and P2P auto-hosting).

## Requirements

- **Rust** (`edition = "2024"`) and **Cargo**
- A terminal supporting **24-bit True Color** and ANSI escape sequences (tested on **Kitty** on Linux, **iTerm2** and **Ghostty** on macOS; Kitty is the most stable)
- **Optional (for the C server):** `gcc`, `pkg-config`, and `lua5.4` development libraries (required only when building with Lua world loading/saving)

## Single-Player

Build the Rust server binary once, then run the client. When connecting to `127.0.0.1` with no server running, the client automatically spawns the local `server` binary in the background:

```bash
cargo build --release --bin server
cargo run --release
```

## P2P (Rust Server)

By default, P2P auto-hosting uses the Rust server implementation.

**Host:**
```bash
cargo build --release --bin server
cargo run --release -- --listen 0.0.0.0
```

**Client:**
```bash
cargo run --release -- --server <SERVER_IP>
```

## Remote Deployment / Demo (C Server)

Both the C and Rust servers share the exact same protocol and features, but the C server is recommended for remote deployment and demos.

**Build:**
```bash
# Without Lua (in-memory default map)
gcc -lm -o server server.c

# With Lua 5.4 (world loading & auto-saving to world.lua)
gcc -lm -DUSE_LUA $(pkg-config --cflags --libs lua5.4) -o server server.c
```

**Run:**
```bash
./server
```

To host multiple rooms at once, use the included helper script:

```bash
./rooms.sh
```

## CLI Options

### Client (`voxst`)
- `--server <IP>`: Server address to connect to (default: `127.0.0.1`)
- `--port <PORT>`: Server port, shared by TCP/UDP (default: `46000`)
- `--name <NAME>`: Player name, up to 24 characters (default: `Player`)
- `--listen <IP>`: Spawn the local server binary on this address and connect to it
- `--world <PATH>`: Lua world script path for the auto-spawned server (default: `world.lua`)

### Server (`server` / C `server`)
- `--listen <IP>`: Listen address (default: `0.0.0.0`)
- `--port <PORT>`: Listen port, shared by TCP/UDP (default: `46000`)
- `--world <PATH>`: Path to the Lua world file (default: `world.lua`)

## Controls

| Category | Key | Action |
| :--- | :--- | :--- |
| Move | `W` / `A` / `S` / `D` | Forward / Left / Backward / Right |
| Elevate | `Space` / `'` | Up / Down |
| Camera | `H` / `J` / `K` / `L` | Look Left / Down / Up / Right |
| Block | `c` / `x` | Place / Break block |
| Material | `-` / `=` | Previous / Next block texture |
| Chat | `T` / `Enter` / `Esc` | Open chat / Send / Cancel |
| Quit | `Q` | Exit game |

## Texture Converter

Convert a 16x16 image into the `.bin` format used under `assets/textures/`:

```bash
cargo run --bin texture -- <input_image> <output.bin>
```
