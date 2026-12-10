# Special Delivery — desktop implementation and QA (2026-12-10)

## Delivered

The Doorbell slice is parked as requested; this implements the next PRD puzzle, **Special Delivery**, without changing Doorbell's authored fixtures or physics constants.

- Added the sixth inventory part, a rotatable, one-way spring pad with a visible activation face; it applies a mass-scaled impulse only to a body approaching the face within its span, and enforces an 18-physics-tick per-body cooldown.
- Added a seventh inventory item, a uniquely marked target marble. Its fixed level mark is retained through layout validation and save/load; an ordinary marble cannot forge the mark.
- Added an elevated receiver cup with solid walls/base and a bounded sensor. Success requires that exact marked target inside the sensor, at or below 70 px/s, continuously for 24 physics ticks. Invalid/fast/wrong bodies and exiting the sensor reset dwell. Receiver config is validated for finite speed, bounds, and dwell.
- Connected Special Delivery to Puzzle Select and Doorbell's Next Puzzle flow, with level-aware objective, hints, inventory, result and per-level saved draft handling.
- Added editable Blender 5.2.4 sources and scene under `art/special-delivery/`, rendered masters in `art/special-delivery/masters/`, and imported runtime assets under `game/assets/art/special_delivery/`. A separate backdrop hides the Doorbell housing without modifying Doorbell art. The spring activation log records the applied impulse vector (not an immediate post-impulse velocity).

## Simulation evidence and tests

`docs/media/special-delivery/tests-final.log` records **53 PASS checks at fixed 60 fps and the same 53 at fixed 20 fps** (106 PASS lines total). Coverage includes spring direction/span/cooldown/non-finite rejection; marker identity and save round-trip; receiver speed, dwell reset, sensor exit, wrong identity and steel/unmarked rejection; level config validation; isolated per-level drafts; actual reference/near-miss simulations; and repeated-run determinism.

- Doorbell A/B remain at 206/198 ticks at both render rates.
- Special Delivery reference layout succeeds through real physics at tick 188. It uses one spring activation at tick 76: body `p2`, incoming velocity `(274.23, 241.92)`, applied impulse `(258.11, -368.62)`.
- Twenty repeated clean runs at each render rate produced tick 188 and hash `ce0db9a1b8e97abf`.
- The wrong-marble near miss times out at tick 1800.

## Native captures

Actual Godot capture-mode runs were rendered under directly launched Xvfb with Mesa llvmpipe. These are native desktop renders, not browser/device QA. PNGs and per-capture logs are in `docs/media/special-delivery/`:

- 1280×720: `1280-build.png`, `1280-run.png`, `1280-success.png`, `1280-failure.png`
- 1440×900: `1440-build.png`
- 1920×1080: `1920-build.png`, `1920-success.png`, `1920-failure.png`

The mid-run image shows the actual simulation capture path; success and failure use the actual validated solution and near-miss respectively. All images have the listed pixel dimensions. Godot import completed before capture. Fresh captures show the accepted charcoal/blue bench and no clipped Doorbell housing/gold remnants; only harmless X11 input-method/VSync warnings remain. The two filled-result-icon `draw_rect` warnings were fixed by omitting the ignored width argument. No parse errors or ObjectDB/resource teardown warnings appear in the refreshed capture logs.

## Validation and remaining gates

- Passed: Godot 4.7.2 `--headless --path game --import --quit`; `--editor --quit` scan; `gdlint`; `gdformat --check`; `git diff --check`; `./scripts/test.sh` at 60 and 20 fps. The Godot MCP validator was not exposed to this worker, so no MCP validation is claimed.
- Source-current Web export succeeded with cached `chain-reaction-qa-build:local` image `sha256:e20617e348b63b3fee02320988da954153ef3474863debd3244dfec5dff631ef`, Godot 4.7.2 and the current mounted `game/` source. Build ID: `c97b705532`; compressed HTML/JS/PCK/WASM/worklet payload: 11,555,061 bytes. Browser smoke used a temporary loopback server on 127.0.0.1:8785 and managed Headless Chrome 158.0.8127.107, not the old Dec 9 bundle.
- Browser interaction verified Puzzle Select → Special Delivery; real tray placement/rotation of ramp, marked marble and spring; an actual failed run, then a corrected layout that succeeded at 156 ticks; pause/resume, restart timer reset, back-to-build, undo/redo, Settings open/close, level switching, and level-2 draft persistence across a full page reload. A real Doorbell layout built through the UI succeeded at 247 ticks; its Next Puzzle button opened Special Delivery. Browser errors: 0; all 8 observed network requests returned 200. Screenshots and method/logs: `docs/media/special-delivery/browser/` and `browser-smoke.txt`.
- Native build/run/result captures are not a substitute for manual player testing. Full PRD/art photographic acceptance and human playtesting remain open.
- No commit, push, deployment, service restart, or live service change was made.
