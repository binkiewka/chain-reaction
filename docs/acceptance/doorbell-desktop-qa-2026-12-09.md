# Doorbell first-level desktop web QA — 2026-12-09

## Scope and build

This is a source-current QA build of the existing Doorbell slice, not the live service and not a deployment. Built the repository's pinned toolchain in Docker with:

`docker build --target build -t chain-reaction-qa-build:local .`

The build completed, Godot import completed, the Docker build stage's 31-test suite passed at fixed 60 FPS, and its release Web export succeeded. Extracted `/out` from a non-started container to `/tmp/cr-first-level-export`. Export reports `{"build":"c9e8a5a065","godot":"4.7.2"}`; hashed outputs use `workbench_c9e8a5a065.*`.

The export's gzip sidecars measure:

- WASM: 10,084,312 bytes
- PCK: 789,946 bytes
- JS: 68,415 bytes
- HTML: 2,247 bytes
- Combined core + HTML: 10,944,920 bytes (10.945 MB / 10.438 MiB)

This is below the PRD's 12 MB compressed target on those sidecars. It is an artifact-size measurement, not a production-transfer measurement. The temporary QA server was `python3 -m http.server 8783 --bind 127.0.0.1 --directory /tmp/cr-first-level-export`; it served on loopback only and did not touch the existing port 8088 service. HTTP GET/HEAD returned 200 for the page, version manifest, and all requested hashed engine assets; WASM was served as `application/wasm`. The Python test server did **not** serve gzip sidecars or set Content-Encoding, and Chromium fetched the uncompressed .wasm/.pck/.js. Production Caddy compression/cache behavior and upgrade coherence therefore remain unverified.

## Browser results

Used the managed isolated OpenClaw Chromium session (Headless Chrome 158.0.8127.107) against the temporary HTTP export. Godot logged 4.7.2 and Compatibility / WebGL 2.0. This environment used software WebGL (SwiftShader), so these results do not establish hardware performance. Browser network log had no failed requests; browser error collection had 0 errors. Console warnings were limited to deprecated automatic software-WebGL fallback and GPU ReadPixels stalls.

Actually exercised the game UI by mouse/key input in the browser:

- Landing → Play Doorbell; Menu back to landing; Settings open and Close.
- Selected and placed a ramp, Ctrl+Z undo / Ctrl+Y redo, toggled Gentle snap to Fine, and requested Hint; the toast displayed “Try placing the first ramp here.”
- Space started a run; P paused and resumed it.
- Restart reset the visible run timer from about 22 seconds to 27 seconds and restored the scene to its initial run state. Escape/Back to Build returned to edit mode with the committed layout retained.
- A placed draft survived a full page reload in the isolated browser profile and was present after reopening Doorbell.
- Built a Doorbell contraption interactively in the browser; it rang in 3.28 s (197 ticks). In a separate run, removing the marble produced “No ring this time” at the 30-second limit. These were real browser edits and simulation, not injected fixture data. Existing fixture tests also cover solutions A/B (206/198 ticks) and near-misses.
- No Firefox executable was installed/exposed, so Firefox was not tested.

Browser screenshots are in `docs/media/doorbell-desktop-qa-2026-12-09/`: `browser-landing.png`, `browser-build.png`, `browser-success.png`, `browser-timeout.png`, and `browser-restart-{before,after}.png`.

## Native uncut edit→fail→tweak→success recording — 2026-12-10

Recorded a single native Godot MovieWriter AVI under Xvfb with actual XTest mouse/keyboard events (not stitched screenshots): `docs/media/doorbell-desktop-qa-2026-12-09/native-video/doorbell-edit-fail-tweak-success.avi`. It is 1280×720, MJPEG, 20 fps, 1800 frames/90 seconds, 120,975,252 bytes. `moviewriter.log` records Godot 4.7.2 and the bounded completion. `input-timeline.txt` gives the wall-clock event chronology and method. The first attempt was a lone manually placed marble and shows the “No ring this time” timeout around frame 720; after Back to Build, tray/board placement and rotations built a working mechanism; the same continuous clip shows the success modal at frame 1600 reporting 4.07 s / 244 ticks. The coordinate recipe followed the documented reference geometry, but the running game did not load or receive a fixture JSON and no goal/result was scripted. Selected stills and a contact sheet are beside the AVI. The clip is software-rendered on llvmpipe and is QA evidence, not a polished marketing capture.

## Native success-capture shutdown follow-up — 2026-12-10

Ran the existing `--verbose --capture=success` reproduction. Verbose diagnostics named `AudioStreamWAV` and `AudioStreamPlaybackWAV` instances and `res://audio/bell.wav`; the capture success callback calls `Sfx.play("bell")`, while capture exits shortly after the result image. This isolated the reported warning to an asynchronous success SFX playback still alive at shutdown. The capture-only success mode now sets `Settings.muted = true` before starting the run because a PNG capture has no audio output. A fresh 1280×720 verbose success capture at `native-video/success-capture-after-mute.png` completed with no ObjectDB/resource leak warnings; only the X11 input-method and VSync warnings remain. This does not establish that every historical success log or every normal application shutdown is leak-free.

## Restart/save and shutdown diagnostics

Browser reload and back-to-build were exercised successfully. Restart showed the timer reset and a fresh run instance; the screenshots show the static fixture positions but do not quantify an individual moving body's transform before/after restart. Treat full moving-body reset instrumentation as a remaining QA refinement, not as a failed restart.

Historical 1280×720 and 1920×1080 success-capture logs contain “2 ObjectDB instances were leaked at exit” and “1 resources still in use at exit.” A later verbose reproduction identified the two instances as the bell `AudioStreamWAV` and active `AudioStreamPlaybackWAV`; the capture-only mute fix and clean 1280×720 rerun are recorded under “Native success-capture shutdown follow-up” above. This verifies the capture path at 1280×720 only; it does not claim historical logs were clean or diagnose every normal shutdown.

## Validation and open gates

Fresh Docker source import/Web export and the earlier browser results remain as above. For the capture lifecycle edit, `/home/binia/.local/bin/godot --headless --path game --import --quit`, `gdlint game/ui/main.gd`, `gdformat --check game/ui/main.gd`, `git diff --check`, and `./scripts/test.sh` passed; all 31 tests passed at fixed 60 FPS and 20 FPS, including the six contact-shadow support regressions. The capture-only audio suppression was verified by a new verbose success capture with no ObjectDB/resource leak warning. MCP validation was not available in this worker turn; a prior parent-run `validate_scripts` result for the renderer/contact tests remains separately recorded above.

Still outstanding: production static-server Content-Encoding/cache/upgrade verification; Firefox; multi-person playtest; hardware performance/load-time measurement; human art/photographic acceptance. Restart/save/browser results remain as previously observed. The existing desktop slice is not full PRD v1, and Special Delivery was not started. No physics/collision, assets, UI, saves, or puzzle scope changed in this follow-up; only the existing success capture mode in `game/ui/main.gd` now suppresses SFX during screenshot capture. No container/service was started or restarted, and no commit/push/deployment was made.
