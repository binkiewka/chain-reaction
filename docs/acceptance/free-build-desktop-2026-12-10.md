# Free Build — desktop acceptance evidence (2026-12-10)

This records the Free Build milestone, not full PRD or release sign-off. The project remains PC/desktop-only. Existing Doorbell, Special Delivery, and Polite Chain references remain 206/198, 188, and 213 ticks respectively; Polite Chain spill remains tick 136.

## Scope delivered

- Added `free_build` as a blank bench with only the four normal boundary/floor fixtures, accepted neutral workbench background, no target or completion sensor, no time cap, and all eight regular starter types: marble, steel ball, ramp, seesaw, spool, spring pad, domino, motor belt. The Special Delivery target marble is not offered.
- Enforced one global 64-part cap in the Free Build editor and layout validation/import; IDs and order fields are checked for stable, unique layout data. Import/export transfers layout JSON only (schema version 1), capped at 256 KiB, and validates level, part configuration, quantities, finite transforms, and placement before replacing the active layout.
- Added Menu/Puzzle Select entry routes, per-level local draft autosave through the existing SaveStore, rollback of the in-memory draft when disk write fails, clear confirmation with cancel/undo support, and JSON copy/paste import/export dialogs usable without native file-picker support. Invalid imports do not change the current layout. Free Build has an elapsed timer, no goal or timeout, pause/resume/restart, and Stop returns the saved editable arrangement; transfer/clear tools are hidden and guarded while running.
- Polite Chain completion routes onward to Free Build. No simulation constants, save schema, Doorbell or prior puzzle fixtures, art assets, camera, or physics rules were intentionally changed for this milestone.

## Tests and static checks

`./scripts/test.sh` passed at fixed 60 and 20 FPS: **92 checks per rate (184 PASS lines total)**. Added strict rejection for fractional schema/level versions, fractional order, and IDs/orders above the safe stable-index bound; arbitrary-length numeric ID suffixes are rejected before integer conversion. Free Build transfer and clear dialogs now free their controls after confirm, cancel, or close-request (rather than relying on a nonexistent Window popup-hide signal). The new focused tests include Free Build config and eight starters, 64 mixed parts accepted / 65 rejected, target-marble rejection, showcase layout validation, stable ID/order/rotation/flip JSON roundtrip, malformed/wrong-level/oversized/unknown-config import rejection, failed-save rollback, valid empty clear payload, >1800-tick goal-free run, and elapsed-monitor reset. Existing Doorbell, Special Delivery, Polite Chain, spring, belt, exact-contact, contact-shadow, and save tests remain. Reference outcomes are unchanged: Doorbell A/B 206/198; Delivery 188; Polite Chain success/spill 213/136.

Godot 4.7.2 `--headless --path game --import --quit` and editor filesystem/class scan passed. `gdlint`, `gdformat --check`, and `git diff --check` passed on the changed GDScript set. No Godot MCP validator or Context7 result is claimed for this run.

## Native captures

Captured after the final import with the existing main-scene capture entry point under direct Xvfb. PNGs and same-basename logs:

- 1280×720: `docs/media/free-build/1280-empty.png`, `1280-populated.png`, `1280-import-error.png`, `1280-clear-confirm.png`
- 1440×900: `docs/media/free-build/1440-empty.png`
- 1920×1080: `docs/media/free-build/1920-empty.png`, `1920-run.png`

The populated capture uses the eight-part showcase fixture. The running screenshot is after 1,865 physics frames (over 30 seconds), with the elapsed timer at 31 seconds and simulation still active. Invalid-import screenshot shows the localized rejection toast; clear screenshot shows the confirmation/cancel choices. The 1920 running header hides Free Build build/transfer controls. Captures were inspected for board visibility, part/tray composition, error/confirmation legibility, and run controls. These are local native captures, not hardware performance claims.

## Source-current Web export and browser smoke

Built from current `game/` using cached `chain-reaction-qa-build:local` via `docker build --target web-export -f Dockerfile --output type=local,dest=/tmp/chain-reaction-free-build-export-final4 .` (Godot 4.7.2, latest build ID `cb73d97840`; build log `docs/media/free-build/web-export-build.log`). The seven gzip sidecars with this build ID total **11,586,644 bytes** (HTML, JS, PCK, WASM and both audio worklets, plus index gzip). Older build-ID files remained in the temporary output directory and are excluded from this measurement. No packages/downloads or live service/container changes. The ephemeral loopback QA servers on ports 8897 and 8898 were stopped after testing.

Managed Chromium (800×513), served from an ephemeral loopback QA server, entered Free Build via the landing screen in build `6f9f36df19`; build `2399e92b22` was additionally checked for Free Build routing and import-dialog open/cancel with no script errors; final export `cb73d97840` was built after the last parser guard. In build `6f9f36df19`: placed a marble through the tray/board UI; observed Undo remove it and Redo restore it; started, paused/resumed, and stopped simulation. It continued running past 1,800 ticks (browser timer exceeded 60 seconds); Stop returned the marble to its original build position. Clear-confirm cancel preserved the placed marble, and confirmed Clear returned count to 0/64. After page reload and re-entry, an autosaved Free Build marble draft reappeared. The browser server was terminated and tab closed.

A Chromium run against the final source-current build `cb73d97840` on ephemeral loopback port 8899 exercised the populated transfer UI: placed a marble, opened Export, selected/copied the versioned JSON with Ctrl+A/Ctrl+C, opened Import, pasted with Ctrl+V, and validated it. The UI displayed “Layout imported and saved.” and the marble plus 1/64 count remained visible. Current-build screenshot: `docs/media/free-build/browser/current-cb73-transfer.png`. The same session reached Special Delivery from Puzzle Select and ran its actual placed-parts solution to success (188 ticks), then used Next Puzzle to enter Polite Chain. Restart evidence from the current export is in `docs/media/special-delivery/browser/current-export/restart-before.png` and `restart-reset-paused.png`: before restart the run was at tick 404 with 19 seconds remaining and the steel ball displaced near the receiver; after Restart then Pause it showed the 30-second initial timer and the steel ball returned to its initial position. The restarted paused frame is tick 20, so the brief post-reset motion before Pause is visible. These interactions used real UI and physics, not an injected goal state. The import dialog’s canvas keyboard entry is usable for simple malformed text, but this pass did not conclusively exercise a wrong-level JSON through the UI; rejection and preserve-state behavior remain covered by engine tests. Earlier export `6f9f36df19` browser evidence records malformed-input rejection and draft reload; this does not substitute for all current-build cases. Firefox, production hosting/cache, human playtest, hardware performance, full photographic/art approval, and full PRD acceptance remain outstanding.

No commits, pushes, deployment, live-service restart, or package install were performed.

## Focus and static serving robustness addendum

Native X11 focus QA on a disposable Godot 4.7.2 project copy confirmed: selected-part Move could complete after switching focus away and returning; Free Build Run auto-paused on focus loss and remained paused after return with elapsed time frozen at 1 second. Evidence: `docs/media/free-build/focus-edit-recovered.png`, `focus-out-paused.png`, `focus-return-paused.png`; procedure: `docs/media/free-build/focus-qa.txt`. This does not establish browser focus behavior.

A local cached Nginx 1.27.5 test served build `cb73d97840`; health, current WASM MIME/gzip, JS/worklet gzip, root/version no-cache and hashed-asset immutable headers passed. The test exposed and fixed immutable caching on missing hashed asset 404s in `docker/nginx.conf`; 200 assets remain immutable and 404s no longer carry that cache header. Evidence: `docs/media/free-build/static-packaging-qa.txt`. No live services or production deployment were touched.

Storage denial was covered by the existing simulated writer-failure rollback test, not a real browser quota/permission denial. Wrong-level import remains engine-tested but was not completed through the current browser UI. Firefox/Edge and production hosting/cache behavior remain unverified.
