# Milestone A (Greybox) Handoff — Workbench: Chain Reaction

## 1. Scope Delivered
- **Engine & Runtime:** Godot `4.7.2-stable` (`gl_compatibility` renderer, single-threaded WebAssembly export), served behind `nginxinc/nginx-unprivileged:1.27-alpine` in Docker.
- **Puzzle & Modes:** `01 · Ring the Doorbell` playable end-to-end; landing screen & puzzle select show `02 · Special Delivery`, `03 · Polite Chain Reaction`, and `Free Build` as disabled `"In the workshop · Coming soon"` entries.
- **Five Starter Parts:** Glass Marble, Steel Ball, Straight Ramp, Seesaw, and Spool (`game/core/part_defs.gd`), with edit-mode footprints (`game/core/footprint.gd`), validation (`game/core/layout.gd`), procedural `_draw()` visuals (`game/render/part_drawer.gd`), and procedural WAV audio (`game/tools/gen_sounds.gd`).
- **Build & Run Loop:** Snap toggle (`Gentle snap` 10 px / 15° vs `Fine` 1 px / 1°), undo/redo (bounded 100), touch-friendly Move + large action buttons, hint ghost + progressive timeout hints, pause/resume (including focus-out auto-pause), restart run, back to build, local `SaveStore` with `.tmp` verify + `.bak` fallback + `.corrupt.json` preservation, and `F3` debug collider/travel view with `Determinism ×20`.

## 2. Notable Implementation & Tuning Choices
- **Per-run `SubViewport` (`1200×700`) for simulation (`game/ui/main.gd`):** Initially `RunWorld` was attached to a scaled/offset `Node2D` (`_board_root`), which caused `BellButton._integrate_forces` (which operates in world space) to displace the plunger relative to the housing when scaled. Hosting each run in a fresh `1200×700` `SubViewport` displayed via a scaled `TextureRect` keeps physics at exact `1:1` coordinates across desktop and portrait viewports and isolates each run's `World2D`.
- **Snug seesaw pivot bolt (`game/sim/seesaw_plank.gd`):** Added Coulomb pivot friction (`PIVOT_FRICTION_TORQUE = 82000.0`) with `plank.mass = 2.0` and `spool.mass = 0.8` (plus `bell_button.mass = 0.4`) so a `1.0` marble can tip an empty seesaw or a seesaw holding a spool without the plank snapping back in 0.3s before the spool crosses the pivot.
- **Keep `Engine.time_scale = 1.0` in determinism checks:** Testing under Xvfb showed that `Engine.time_scale = 8.0` scales the GodotPhysics2D step `delta` and causes fast marbles to tunnel through ramps/floors. Both `--capture=success` and `Determinism ×20` run at `Engine.time_scale = 1.0` so physics matches the 60 Hz contract.
- **Fixture notes:** `doorbell_solution_a.json` tips the seesaw with the marble (releasing the spool across the plank) and continues down the final ramp (`p5`) to press the bell at tick `206`. `doorbell_solution_b.json` uses the steel ball down three stacked ramps into the bell at tick `198`.

## 3. Verified vs. Unverified

### Verified in this environment
- **GDScript static checks:** `gdlint game` and `gdformat --check game` passed cleanly across all 20 `.gd` files.
- **Headless simulation & validation suite (`./scripts/test.sh`):**
  - Ran at both `--fixed-fps 60` and `--fixed-fps 20`; all 25 test assertions printed `PASS` (`ALL TESTS PASSED`, zero `SCRIPT ERROR` / `Parse Error` / `ERROR:`).
  - Covered: all 4 valid fixtures, 8 `invalid_*.json` rejection fixtures + in-memory `NAN`/`INF`/`-INF` checks, `doorbell_solution_a` (`tick=206`), `doorbell_solution_b` (`tick=198`), both near-misses (`tick=1800`), empty layout (`tick=1800`), `determinism_20x` for Solution A (`tick=206`, `hash=1abc7e20dc6ee547`) and Near-miss A (`tick=1800`, `hash=a1a31b51fa7da3fe`), `cross_run_consistency` (`tick=206`, `hash=1abc7e20dc6ee547`), and `SaveStore` roundtrip + `.bak`/`.corrupt.json` recovery.
- **Visual captures under Xvfb (`llvmpipe` OpenGL 3):**
  - `docs/media/desktop_build.png` (`1280×720`) and `docs/media/desktop_success.png` (`1280×720`, `Bell rung! Rang in 3.43s (206 ticks)`).
  - `docs/media/phone_build.png` (`720×1280`) and `docs/media/phone_success.png` (`720×1280`, `Bell rung! Rang in 3.43s (206 ticks)`).
- **Docker build & static serving:**
  - `docker build -t workbench-chain-reaction:local .` succeeded (verifying SHA-512 sums of Godot `4.7.2-stable` + templates, running `run_tests.gd --fixed-fps 60` inside the build stage, exporting single-threaded Web, pre-compressing with `gzip -9`).
  - `WORKBENCH_PORT=8088 docker compose up -d` (host port `8080` was already occupied) produced a `(healthy)` container.
  - `curl` checks verified `/healthz` (`200 ok`), `/` (`200`, `Cache-Control: no-cache`), `/version.json` (`200`, `Cache-Control: no-cache`), and `/workbench_<BUILD_ID>.wasm` (`Content-Type: application/wasm`, `Content-Encoding: gzip`, `Cache-Control: public, max-age=31536000, immutable`).
  - Clean upgrade check: adding a trivial comment rotated `BUILD_ID` from `ecf2bced97` to `35913f62a4` and updated hashed asset URLs cleanly.

### Compressed Payload & Load Estimate
Measured from `--target web-export` (`BUILD_ID=ecf2bced97`):
- `workbench_ecf2bced97.wasm.gz`: `10,084,312` bytes (`9.62 MiB`)
- `workbench_ecf2bced97.pck.gz`: `129,304` bytes (`0.12 MiB`)
- `workbench_ecf2bced97.js.gz`: `68,415` bytes (`0.07 MiB`)
- `index.html.gz`: `2,233` bytes
- **Total compressed core payload (`wasm + pck + js + html`):** `10,284,264` bytes (**`10.28 MB` / `9.81 MiB`**), under the **12 MB** target.
- **Estimated download time on 20 Mbps (`2.5 MB/s`) reference:** `~4.11 s` transfer (leaves `~0.89 s` for browser Wasm compile/init against the 5 s target; actual end-to-end browser boot timing was not measured).

### Not Verified Yet (Pending Manual / Device Testing)
- Real mobile browser touch & performance pass on **Android Chrome** and **iPhone Safari** (target mobile test devices are still to be defined).
- Desktop **Chrome / Edge / Firefox** live browser smoke tests, manual 20-restart in-browser run, and browser `localStorage` / IndexedDB `SaveStore` persistence & quota handling.
- Usability testing with **3 new players** (unassisted first edit and revision).
- Milestone B **image-generation concept studies** and **Blender 5.2.4** baked/rendered sprite & backdrop art (deferred per Milestone A scope; see `docs/art_brief.md`).

## 4. Proposed Design Change for the Doorbell Slice
*(Based on our own engineering and physics-probe analysis rather than watching external players.)*

**Proposal:** Add a subtle **trajectory / drop-point indicator** (or faint dashed drop plumb-line below the selected ramp's exit end) and slightly widen the seesaw's visual right-side landing target stripe. During physics tuning of Solution A, small changes in ramp height/angle strongly shifted whether a falling marble landed on the raised end of the seesaw or overshot past the pivot, and a fast marble arriving ahead of the spool could ring the bell itself. A non-intrusive plumb-line/exit indicator in Build mode would help new players line up drops without trial-and-error fatigue, while reinforcing the seesaw-to-spool chain.
