# Workbench — Chain Reaction

A desktop-first physics puzzler about building small workshop contraptions, running them, and revising the layout. The current playable slice contains three puzzles and a local Free Build bench; it is an evolving prototype, not a claim of final PRD or visual acceptance.

## Current puzzles

1. **Ring the Doorbell** — route a moving part to the bell button.
2. **Special Delivery** — move the marked parcel through the transfer/launch course and settle it in the receiver.
3. **Polite Chain Reaction** — transfer motion through the course, tip the dominoes, and hit the end switch without spilling.
4. **Free Build** — experiment with eight part types on a blank bench.

The project is desktop-only (scope correction dated 2026-12-09). Historical mobile requirements in the PRD remain as history, not current acceptance gates.

## Run locally

Requires Godot 4.7.2 Standard and Docker Compose.

```sh
godot --headless --path game --import --quit
godot --path game
./scripts/test.sh
gdlint game
gdformat --check game
```

Build and serve the current static web export:

```sh
WORKBENCH_PORT=8088 docker compose -p chainreaction -f docker-compose.yml up -d --build workbench
curl -fsS http://127.0.0.1:8088/healthz
curl -fsS http://127.0.0.1:8088/version.json
```

Godot Web requires a secure context for browser features; use the approved HTTPS hostname for browser play rather than exposing an insecure LAN URL. Do not modify the external reverse proxy as part of local development.

## Project map

- game/core/: level/layout schemas, part definitions, footprints, validation.
- game/edit/: placement, selection, transforms, board presentation.
- game/sim/: deterministic fixed-tick simulation and goals/mechanisms.
- game/render/, game/ui/: drawing, HUD, navigation and results.
- game/levels/: machine-readable puzzle definitions and fixtures.
- game/tests/: layout, simulation, save, mechanism and regression tests.
- art/blender/, art/masters/, game/assets/art/: editable artwork pipeline, masters and runtime art.
- Workbench-Chain-Reaction-PRD.md: product brief and dated scope corrections.

See REVIEWER_GUIDE.md for architecture, puzzle schemas, fixtures, and design-review questions. See docs/acceptance/prd-desktop-coverage.md and docs/art/art-integration-handoff.md for verified status and known gaps.

## Current verification and caveats

The latest reviewed source suite contains 138 checks and passed at 60 and 20 render fps; consult focused acceptance notes for evidence and ticks by level. The current public playtest deployment is https://chain.binkiewka.org. A deployment is not evidence of complete PRD acceptance.

The warm hobbyist material direction is implemented but has not received photographic/visual sign-off. Browser smoke checks have used software WebGL in at least one environment; do not infer hardware performance from them. Human playtesting, device/browser coverage, and remaining PRD gates are recorded in the acceptance matrix. No license has been selected; do not treat this repository as open-source licensed.
