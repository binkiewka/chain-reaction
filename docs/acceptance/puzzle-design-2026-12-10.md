# Special Delivery — staged-course revision (2026-12-10)

## Revision 3: connected physical stages

Tom's playtest found that the previous receiver puzzle could be solved by dropping the marked marble into the cup. Revision 3 changes the level layout, not the receiver's scoring rule. The parcel start cradle is now a bounded, visible upper-left zone (60–360 by 180–420). A fixed flight guard at x=865 blocks the direct approach to the raised cup; its drawn rectangle and `StaticBody2D` collider share the same authored rectangle. The guard is required by level configuration validation, and editor/import footprint checks prevent placing parts inside it.

The current reference setup makes three linked transfers: (1) a 15-degree feeder ramp takes the parcel out of the cradle; (2) a second ramp bridges the lower transfer gap; (3) a 15-degree spring launch clears the fixed guard and drops the marked marble into the receiver to settle. Players decide feeder position/angle, transfer-ramp placement/angle, and spring face/launch direction. The objective and hints describe the cradle, transfer lane, guard, spring face and controlled landing. The receiver still only scores the designated marked marble when it is inside the sensor, below the speed limit, for the full dwell. There is no required-part list, minimum build count, ordered checkpoint, or scripted success.

Level data is revision 3. Existing v1 and v2 Special Delivery drafts that fail the new validation are preserved under `special_delivery_legacy_v1` / `_v2` before the current draft slot is replaced; the migration notice explains the retained copy. Doorbell, Polite Chain and Free Build level data and physics were not changed by this revision.

## Physics and adversarial evidence

- `special_delivery_solution_a.json` succeeds at tick 229. The spring activates at tick 141. In the same run, the target is at (648.9, 423.5) at tick 120 during the transfer, then at (1029.2, 470.5) at tick 180 after clearing the guard; success follows after settling.
- Removing feeder ramp `p1`, transfer ramp `p3`, or spring `p4` separately makes the reference fail to reach the goal (each times out at tick 1800). This checks that each of those stages is consequential in this reference, not a scoring requirement.
- A bare parcel, the two-ramp setup with no spring, and parcel plus isolated spring all time out at tick 1800. Direct placement in the receiver and placement outside the cradle are rejected by validation.
- `special_delivery_transfer_nearmiss.json` changes both feeder and transfer settings. It reaches the spring twice but still times out at tick 1800; it is documented as a near miss, not as an alternate solution. No materially different successful topology has been verified yet.
- The existing wrong-marble near miss still fails at tick 1800. Receiver identity, speed and continuous dwell checks remain in place.
- Twenty repeated runs of the reference match at both 60 and 20 render FPS. Doorbell outcomes remain 206/198 ticks; Polite Chain remains 213/136 and Special Delivery v3 is 229.

These are finite adversarial cases, not proof that every possible one- or two-part arrangement fails or that players will find the puzzle enjoyable. Independent review and human playtesting remain open.

## Capture / remaining gates

Native captures from the real v3 reference (1280×720 and 1920×1080 Build, mid-run, success, failure) and logs are in `docs/media/special-delivery-v3-2026-12-10/`; the two-rate test log is alongside them. These show the real reference route, not player-authored browser play. The earlier browser attempt on build `a375234fff` failed at tick 403 and is retained as historical evidence at `browser-manual-attempt-tick403.jpg`; it was superseded by the later successful player-authored run on build `f338beb6a7` below. The public deployed build was not changed.

The separate idle redraw invalidation change remains unbenchmarked; it is not part of this puzzle-design claim. Godot MCP validation is not available in this execution context; CLI import, lint, format, and tests are the available checks.

## Follow-up shortcut probes and remaining web gap

A standalone, temporary `game/tests/probe_delivery_shortcuts.gd` harness uses `LayoutData.validate`, `RunWorld`, and `GoalMonitor` to test legal minimal layouts in the actual physics world; it does not inject goal state. Probe outcomes at this revision:

- Target plus one spring, three placements/angles: cradle-edge (350,205; spring 410,430 at 15°) and lower-edge (350,400; spring 430,520 at −15°) both reached tick 1800 without spring contact; high-launch (350,190; spring 350,420 at 45°) contacted once but still failed at tick 1800.
- Target plus one ramp and one spring: long flat bridge (ramp 560,430 at 0°; spring 790,490 at 15°), rising variant (530,400 at −15°; spring 780,490 at 15°), feeder plus right spring (440,350 at 15°; spring 780,490 at 15°), and high-guard-bypass attempt (580,380 at −15°; spring 810,430 at 45°) all failed by tick 1800. Only the feeder-plus-right-spring attempt logged zero spring contacts; the others likewise failed to deliver.
- These samples supplement, but do not expand, the direct-drop/cradle and part-removal checks above. They do not establish that every economical or edge-case layout fails.



## Browser-authored v3 success follow-up

On 2026-12-10, I used current local web export build `f338beb6a7` (Godot 4.7.2) from the cached Docker web-export toolchain. In managed Chromium, I opened Puzzle Select → Special Delivery, placed parts through the visible tray and canvas, rotated the placed spring once with the selected-part Rotate CW control while Gentle snap was enabled, and started the simulation with Run. No fixture import, layout injection, or goal-state scripting was used.

The authored layout was read back from the browser's Godot user-filesystem save after the run, rather than written into the game. It exactly matches the v3 reference fixture: feeder ramp (440,350,15°), marked parcel (350,250), transfer ramp (610,430,15°), and spring pad (780,490,15°). The game displayed “Parcel delivered” at tick 229, matching the native reference outcome. Evidence: `docs/media/special-delivery-v3-2026-12-10/browser-authored-layout.json`, `browser-authored-layout.png`, and `browser-authored-success.png`.

This also clarifies the earlier input confusion: pressing E with a tray ghost active rotates the previously selected placed part, not the ghost. Placing the spring first and then using the visible selected-part rotation control produced the intended 15° orientation. The browser screenshot viewport was 1280×720; screen-to-board positions were calibrated against the board bounds. The temporary server used ephemeral loopback port 44507 and the owned tab/server were closed after capture. No deployment, source code, physics, or save format was changed. This verifies a player-authored browser success for this reference, not independent human acceptance of puzzle quality.

## Next puzzle design proposal: Polite Chain Reaction

The current Polite Chain fixture solves in 213 ticks with a belt/spool transfer, shallow ramp, and three dominoes; its spill near-miss fails at 136 ticks. Its build area spans nearly the whole board while the switch is low at x≈670 and the spill tray is at the far right. A direct/short route to the switch is therefore a plausible design risk, but has not been established as a passing exploit in this audit.

For a separate reviewed revision, first probe simple direct-to-switch and short domino layouts with real physics. If a shortcut passes, redesign the visible course geometry rather than requiring named parts: separate a clear start cradle from the switch, create a consequential transfer gap or elevation change, and place the switch in a readable guarded receiving pocket with a distinct spill path. Preserve the goal rule that any physically valid solution can trigger the switch and that spill wins on simultaneous contact. The challenge should ask players to tune at least two connected transfers, while hints explain spatial relationships and no hidden part-count/order rule is added. This is a proposal only; Polite Chain source was not changed here.
