# Polite Chain Reaction — desktop acceptance evidence (2026-12-10)

This is the level-three implementation increment. The desktop-only scope remains in force. Doorbell and Special Delivery sources/fixtures are retained; their reference outcomes remain 206/198 and 188 ticks.

## Implementation

- Added `polite_chain` as puzzle 03 and added Puzzle Select and Special Delivery → Next Puzzle routing, level-specific objective/hints/results, and per-level saved drafts.
- Added starter parts domino and motor belt. The existing marked-marble alias remains a variant, not another distinct starter type. Dominoes are dynamic rigid rectangles and tip through normal collision physics. The motor belt's rendered arrows show direction in Build and Run; flip reverses its tangent. Tick-time force is applied only to bodies whose shapes overlap the belt's top face and finite span, with non-finite/off-face/airborne candidates rejected.
- Added a fixed end switch and open spill tray. Goal sampling checks real body shapes against their configured regions each simulation tick. A moving body can activate the switch; a parked occupant does not. The spill check is evaluated before success in the same tick. The solution fixture is a belt-fed spool, shallow ramp, and three dominoes; goal evaluation does not require that layout or a prescribed part sequence.
- New part artwork is authored in `art/polite-chain/build_parts.py`, rendered with Blender 5.2.4 Cycles to transparent masters, exported to `game/assets/art/polite_chain/`, and referenced with pivots in `art/polite-chain/sprites_meta.json`. The level reuses the accepted neutral workshop backdrop; no prior sprites/backdrops were regenerated.

## Physics and regression tests

`./scripts/test.sh` passed at fixed 60 FPS and fixed 20 FPS: **78 checks per rate (156 PASS lines total)**. Doorbell A/B remain 206/198 ticks; Special Delivery remains 188 ticks. With exact circle-vs-rectangle and oriented-rectangle-vs-rectangle goal contact, Polite Chain solution A now succeeds at tick **213** (was tick 208 with the prior inflated-AABB approximation); the real solution layout is unchanged, and no sensor was inflated to preserve the earlier false-positive tick. Its 20-run fresh-world determinism hash is `1b83d37c0d68142a` at each test rate. Spill near-miss fails at tick 136; empty layout reaches the corrected 30-second cap at tick 1800. New focused tests cover true circle/rotated-box contacts, AABB-corner false-positive rejection, result routing/localized copy keys, and timeout cap. Prior belt reversal/support, switch/spill priority, validation, draft isolation, domino tipping, and determinism checks remain.

## Native capture evidence

Captures were regenerated after import using absolute output paths, existing `main.gd` capture flags, and direct Xvfb. The 1280 run frame is after 195 physics frames, before the tick-213 result.

- `docs/media/polite-chain/native/polite-chain-1280x720-{build,run,success,failure}.png` with same-basename `.log` files.
- `docs/media/polite-chain/native/polite-chain-1440x900-build.png` with `.log`.
- `docs/media/polite-chain/native/polite-chain-1920x1080-{build,success,failure}.png` with `.log`.

These are native desktop captures, not browser evidence or human playtest footage. Success/failure PNGs show the actual reference and spill-near-miss fixtures running in the simulation.

## Web export and browser smoke

A fresh source-current Web export was built with the cached toolchain (no install or live service/container changes): `docker build --target web-export -f Dockerfile --output type=local,dest=/tmp/chain-reaction-level3-final-export .`. Builder image: `chain-reaction-qa-build:local`, digest `sha256:e20617e348b63b3fee02320988da954153ef3474863debd3244dfec5dff631ef`. Godot 4.7.2 build ID is `93ada7422c`; its seven gzip sidecars total **11,577,557 bytes**. Export files remained in `/tmp`.

Chromium (800×513) on isolated loopback port 8893 exercised Puzzle Select → Polite Chain, belt selection/placement/flip, and a real edited contraption success (137 ticks). A marble dropped above the spill tray produced the specific “The chain spilled / A moving piece entered the spill tray.” result; an empty-passing contraption displayed the chain-specific 30-second timeout text in the prior smoke. After page reload, the level’s edited layout reappeared, confirming draft persistence for this browser origin. Evidence screenshots: `docs/media/polite-chain/web/puzzle-select.png`, `back-to-build.png`, `success-result.png`, `spill-result.png`, and `reloaded-draft.png`. Browser error log was empty; temporary server was stopped. This is automated browser QA, not human playtesting. Browser restart timer/body reset and the Special Delivery → Next Puzzle route were not conclusively verified; Firefox was not tested.

## Remaining acceptance gates

This is an implementation increment, not full PRD, photographic-art, or release sign-off. Human playtesting, hardware/browser matrix, full visual-art approval, and remaining browser persistence/navigation/result checks are still outstanding. MCP `validate_scripts` was not exposed in this worker session; no MCP result is claimed. No commit, push, deployment, service restart, or live-container change was made.
