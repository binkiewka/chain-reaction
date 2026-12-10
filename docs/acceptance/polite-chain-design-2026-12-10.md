# Polite Chain Reaction — protected-switch course (2026-12-10)

## What probing found

The previous switch was reachable by cheap direct inputs. Legal target layouts with one marble at (680,570) scored in 14 ticks; steel at the same position scored in 13. Short pre-seated domino layouts near the switch could also trip the goal at tick 1. This let players bypass the belt/spool/ramp interactions.

Revision 2 adds a visible steel roof and right wall around the switch, plus an edit-only hatched keep-clear footprint at the switch pocket. The roof/wall are ordinary static rectangle colliders, drawn from the same authored rectangles; the keep-clear rectangle is enforced by normal layout/import footprint validation. The guarded geometry is required by level configuration validation, so removing the protection cannot silently turn the course back into the direct-drop puzzle. Existing editor controls and goal semantics are unchanged. The spill sensor and 1800-tick cap are unchanged, and spill still takes priority when spill and switch are both contacted in one tick.

The opening remains on the left/below the hood so a moving domino chain can enter. There is no required part type, count, or order.

## Verified routes and stage checks

- `polite_chain_solution_a.json`: belt accelerates the spool, a tuned shallow ramp transfers it into the domino lane, and the dominoes press the switch through the lower-left opening. It succeeds at tick 213; 20 repeated runs at each render rate produce the same result.
- `polite_chain_solution_b.json` removes the last domino. The remaining pair still reaches the switch at tick 210. This demonstrates that the three-piece count is not a scoring rule.
- Removing the motor belt, spool, or transfer ramp separately from the reference makes it fail by tick 1800. Removing the final domino does not; this is an allowed shorter arrangement.
- A marble or steel ball placed directly at the switch pocket is rejected by the guard/keep-clear footprint. A legal overhead drop for either body type hits the hood and fails at tick 1800. A short pre-seated domino attempt is rejected before simulation.
- The existing spill route remains a real failure at tick 136; the empty layout times out at tick 1800. The simultaneous spill/switch rule and prior level outcomes remain unchanged.

These are targeted adversarial cases, not a proof that all shortcuts are impossible. A further bounded probe of the left/below opening found: a single domino at (614,630) is legal but times out at tick 1800; the same at 18° is rejected as out of bounds. Marble+ramp aimed at the opening (marble 475,560; ramp 566,630 at -12°) is rejected by the protected keep-clear footprint. Marble plus one domino at (470,570)/(570,630), marble plus two dominoes at (470,570)/(560,630)/(590,630), and marble+spring at (500,570)/(585,620) all validate but time out at tick 1800 without the belt/spool feed. These probes did not expose a cheap left-entry win. The motorized spool → ramp transfer → moving domino train offers three linked stages and asks players to tune belt direction/support, ramp angle/placement, and domino spacing/entry. Independent design review and human playtesting remain necessary.

## Evidence and verification

Native captures after Godot import are in `docs/media/polite-chain-v2-2026-12-10/`: Build, mid-run, success, and spill failure at 1280×720 and 1920×1080, with adjacent logs. The images were inspected at both sizes; the guard and keep-clear pocket remain visible, the run shows live moving bodies, and the two results display the correct chain success/spill copy.

A source-current local web export (`f338beb6a7`, Godot 4.7.2) was opened in managed Chromium over an ephemeral loopback server. Using the actual Puzzle Select, tray cards, canvas placement, and selected-part rotate controls, I authored a five-part layout and ran it to a real Polite Chain success at tick 211. The draft was read back from that browser's Godot user filesystem (not injected into the game); the exact JSON is `docs/media/polite-chain-v2-2026-12-10/browser-authored-layout.json`, with build and success screenshots alongside it. It uses belt (210,584,0°), spool (259,551), ramp (406,594,8°), and two dominoes (545,629)/(574,629), close to the validated shorter route. The first attempt timed out because coordinate calibration placed the belt at y=578, making the intended spool placement overlap; E pressed while a tray ghost was active also rotated the previously selected belt rather than the ghost. I corrected the belt position and adjusted the placed ramp through the visible selected-part controls; the succeeding draft confirms that normal controls can construct the route. The temporary tab/server were closed. No public deployment, service, or proxy was changed. Direct-drop and stage-removal measurements were from actual layout validation and physics, not scripted goal state.

Polite Chain v1 drafts that no longer validate are preserved as `polite_chain_legacy_v1` before replacement. The old saved layout remains recoverable; this change does not reset other puzzle drafts.

The standalone probe harness `game/tests/probe_polite_chain_shortcuts.gd` provides reproducible direct-drop and stage-removal probes. The regular suite also covers these newly closed shortcuts and the two-domino valid route.

The final local test log is `docs/media/polite-chain-v2-2026-12-10/test-suite.log`: 118 checks passed at each of 60 and 20 render fps (236 PASS lines total), including Doorbell ticks 206/198, Special Delivery 229, Polite Chain 213, spill failure 136, 20-run determinism, guard/drop rejection, and stage-removal near-misses. `godot --headless --path game --import --quit`, `gdlint`, `gdformat --check`, and `git diff --check` passed. The Docker web-export build completed. MCP script validation was not available in this execution context.
