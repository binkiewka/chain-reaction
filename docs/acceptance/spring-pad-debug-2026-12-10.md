# Debug overlay and spring-pad playtest follow-up — 2026-12-10

## Changes

- game/ui/hud.gd no longer forces the diagnostic panel visible for every non-Free-Build level. The panel is constructed hidden; the existing F3 handler remains the opt-in that toggles both diagnostic HUD and collider outlines. Creating a new level HUD therefore starts with debug off.
- game/render/part_drawer.gd paints an amber arrow on the actual spring-pad sprite render path, from the striped face along local UP, matching the simulation launch normal Vector2.UP.rotated(angle). This path is used by placed parts, tray icons, and transformed ghosts; the earlier primitive helper alone was not enough. The arrow is visible in the fresh 1920×1080 build capture.
- The spring tray button has localized tooltip text: “Strike the striped face; the arrow shows the launch direction.”
- Added regression assertions for hidden-by-default plus F3 mapping. Added actual RunWorld drop-and-contact probes that verify next-physics-tick outward velocity and separation for rotations -30, -15, 0, +15, +30 degrees, plus eligibility checks through ±45 degrees.

## Evidence and diagnosis

Tom's supplied screenshot is from the running Special Delivery board at tick 97. The marked ball is still on the two-ramp transfer, to the left of the spring; that frame does not show a spring contact or a missed bounce. The known valid Special Delivery reference reaches the spring at tick 141 and succeeds at tick 229. Its logged spring contact has incoming velocity (340.9733, 205.4114), normal (0.258819, -0.965926), and applied impulse (116.4686, -434.6666). Parent's 20-fps run exposed a real high-speed weakness: at incoming normal speed 694 px/s the old fixed 450 impulse still left the body moving into the pad. The spring now preserves the 450 px/s impulse floor but tops it up only when needed to target 220 px/s outward normal speed (`max(450, 220 - incoming.dot(normal))`). Thus impacts whose existing 450 kick already clears the target keep the same impulse; the Special Delivery reference's contact still uses 450 and still solves at tick 229. This is spring-local; no global physics constants changed. Actual RunWorld probes at both render rates verify the velocity on the next physics tick and increasing face separation after three ticks. At 20 fps the fast case (incoming (0,694.8022), tick 10) now has expected outgoing (0,-220.0), measured next-tick velocity (0,-186.9804), and gap grows 4.83→16.75 px. At 60 fps the fast case's incoming was already slowed by the collision to (0,24.4112), so the unchanged 450 kick yielded next-tick (0,-392.2267). A separate native screenshot probe used a high-speed drop: tick 16 incoming (0,789.1292), expected after impulse (0,-220), measured next-tick (0,-186.9804), and signed gap increased from -1.92 at contact to +11.29 after three physics ticks. For 120 px/s approaches at -30/-15/0/+15/+30 degrees, measured next-tick velocities were (-229.05,-88.71), (-121.66,-162.13), (0,-186.98), (121.66,-162.13), and (229.05,-88.71); each moved farther from the face. Speed-20, steel, and marked target marbles also cleared the face. Tangential offset 40 activated, offset 52 did not; underside/back-face and departing-body probes did not activate. Natural repeat contacts were no earlier than the cooldown (20–51 ticks in these probes). Helper-level rotated-face eligibility checks pass through ±45 degrees. These are bounded controlled probes, not exhaustive placement coverage.

New local source captures after import:
- docs/media/spring-feedback-2026-12-10/1280-build.png
- docs/media/spring-feedback-2026-12-10/1280-run.png
- docs/media/spring-feedback-2026-12-10/1920-build.png
- docs/media/spring-feedback-2026-12-10/1920-run.png

The captures were inspected. The default-debug-off build shows no green collider borders. The refreshed 1280×720 and 1920×1080 run captures are the reference-fixture run at approximately tick 170, not a replay of Tom's custom layout. A separate approximate screenshot-layout probe at +15 and -15 degrees produced zero spring contacts: the marble stalled near the initial ramp transfer at (545.74, 360.87) with zero velocity, before reaching the pad. This does not reproduce Tom's exact layout. New actual contact screenshots `bounce-before.png` and `bounce-after.png` show the controlled high-speed front-face impact; `bounce.txt` records tick, incoming/expected/measured velocity, contact point, and gap before/after three physics ticks. No claim is made that Tom's exact custom layout was reproduced. Logs and the native test log are alongside the captures.

## Verification

- Godot 4.7.2 --headless --path game --import --quit: passed.
- gdlint on game/ui/hud.gd, game/render/part_drawer.gd, game/tests/run_tests.gd: passed.
- gdformat --check on the same files: passed.
- `./scripts/test.sh`: 138 checks passed at 60 fps and 138 at 20 fps; see `docs/media/spring-feedback-2026-12-10/tests.log` for full output. Doorbell remains 206/198 ticks; Special Delivery remains 229 ticks with spring activation at 141. Spring probes now fail unless an actual next-tick outward velocity and increased three-tick separation are observed.
- git diff --check: passed.
- Godot MCP validator was not exposed in this session's tool list; no MCP validation is claimed.
- Xvfb emitted XIM/V-sync environment warnings and used Mesa llvmpipe; no project script errors were present in the successful final capture logs. The contact-capture pair was inspected; the ball is visibly displaced away from the pad in the after frame, and the accompanying measured separation confirms the direction. I inspected the 1920×1080 build image: the arrow is clearly visible above the striped spring face and there are no green collider outlines. The 1280×720 before/after contact images and metadata were generated from an actual controlled physics impact; the run image remains a separate reference-fixture capture. This turn did not perform a browser interaction smoke.

This change has not been deployed. The currently live website remains on its previously deployed image/build until separately authorized and reviewed.
