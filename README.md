# Workbench — Chain Reaction (Milestone A Greybox)

Build an absurd contraption out of ordinary workshop parts, press **Run**, and ring the bell.

This repository delivers **Milestone A (Greybox)** of the [Workbench PRD](Workbench-Chain-Reaction-PRD.md):
- **Puzzle:** `01 · Ring the Doorbell` (plus disabled "In the workshop · Coming soon" entries for future puzzles and Free Build).
- **Five starter parts:** Glass Marble, Steel Ball, Straight Ramp, Seesaw, and Spool.
- **Runtime:** Godot 4.7.2 (`gl_compatibility`, single-threaded WebAssembly export), served as static files via `nginxinc/nginx-unprivileged:1.27-alpine` in Docker.

---

## Quick Start (Docker)

### Prerequisites
- Docker Engine & Docker Compose plugin (`docker compose version`)

### Run locally with Docker Compose
```bash
docker compose up --build -d
```
The app listens on `http://localhost:8080` by default. If port `8080` is already in use on your host, override with `WORKBENCH_PORT` (for example `WORKBENCH_PORT=8088 docker compose up --build -d`, serving at `http://localhost:8088`).

Verify health and version (adjust port if overridden):
```bash
curl -fsS http://localhost:8088/healthz
curl -fsS http://localhost:8088/version.json
```

### Extract the static web build without running nginx
```bash
docker build --target web-export --output type=local,dest=build/web .
```

---

## Local Development & Tests

### Prerequisites
- **Godot 4.7.2-stable** (Standard / GDScript)
- Optional: `gdtoolkit` (`gdlint`, `gdformat`) for GDScript linting & formatting

### Run the game in Godot
```bash
godot --path game
```

### Run the automated headless test suite
Tests run at both `--fixed-fps 60` and `--fixed-fps 20` (verifying layout validation, Solution A & B, near-misses, empty bench, 20-run determinism, cross-run consistency, and SaveStore backup/corruption fallback):
```bash
./scripts/test.sh
```

### Lint & format check
```bash
gdlint game
gdformat --check game
```

### Regenerate procedural WAVs
```bash
godot --headless --path game --script res://tools/gen_sounds.gd
godot --headless --path game --import --quit
```

---

## Pinned Toolchain & Hashes

- **Godot Engine:** `4.7.2-stable`
  - `Godot_v4.7.2-stable_linux.x86_64.zip` SHA-512:
    `9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65`
  - `Godot_v4.7.2-stable_export_templates.tpz` SHA-512:
    `ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079`
- **Serving container:** `nginxinc/nginx-unprivileged:1.27-alpine` (non-root, port `8080`)

---

## Caching, Compression & Proxy Notes

- Each Docker build hashes all files in `game/` (excluding `.godot/`) into a 10-character `BUILD_ID`, exports `/out/workbench_<BUILD_ID>.*`, copies the entrypoint to `/out/index.html`, and writes `/out/version.json`.
- `.html`, `.js`, `.wasm`, and `.pck` artifacts are pre-compressed with `gzip -9`; `docker/nginx.conf` enables `gzip_static on` alongside dynamic `gzip on`.
- `/`, `/index.html`, and `/version.json` are served with `Cache-Control: no-cache` so upgrades pick up new hashed assets immediately with no stale asset combinations.
- `/workbench_<BUILD_ID>.*` files are served with `Cache-Control: public, max-age=31536000, immutable`.
- `.wasm` files are explicitly mapped to `application/wasm`.

### Example Caddy Reverse Proxy (Documentation Only)
```caddyfile
workbench.example.com {
    reverse_proxy 127.0.0.1:8080
}
```
