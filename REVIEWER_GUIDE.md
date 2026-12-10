# Reviewer guide

## What feedback is useful

This is a playable, desktop-first physics prototype. Please review puzzle quality and propose ideas; do not assume current mechanics or art are final. In particular, identify direct or low-effort solutions that defeat intended reasoning, and whether alternate routes feel fair.

The authoring goal is meaningful physical decisions, not a required parts checklist. Contraptions score from actual interactions and goal conditions, not hidden part-count/order rules.

## Build and test

See README.md. The short path is:

```sh
godot --headless --path game --import --quit
./scripts/test.sh
gdlint game
gdformat --check game
```

The test script runs at fixed render rates of 60 and 20 fps. Reference layouts are JSON under game/levels/fixtures/; inspect the matching level and acceptance note for expected outcomes. Tests are regression evidence, not proof that every layout or browser/device has been explored.

## Architecture

- game/core/part_defs.gd defines starter types and allowed properties.
- game/core/layout.gd, level.gd, and footprint.gd parse and validate versioned data.
- game/edit/ handles player-authored placements and transforms.
- game/sim/run_world.gd runs the fixed-tick simulation; goal_monitor.gd evaluates objectives.
- game/autoload/save_store.gd stores isolated per-level drafts/progress and validates transfers.
- game/ui/ routes selection, editing, run controls and results.
- game/levels/*.json define puzzles; sibling fixtures encode references and near misses.

The simulation uses one 1200×700 coordinate plane. Fixture geometry and drawable representations should remain aligned. Layout import is validated before replacing an existing draft. Free Build supports the shared 64-part cap and all eight starter types.

## Puzzle review context

- **Doorbell:** success requires button travel during a run, not a part parked on the button in Build. Visual direction and challenge depth are not signed off; Doorbell polish is parked while puzzle design continues.
- **Special Delivery:** target identity is a marked marble. It must enter the receiver below the configured speed threshold and dwell continuously. The staged v3 course uses a parcel start, transfer/launch guard and cup. Spring is a tool, not a scored requirement; alternate legal solutions should remain acceptable.
- **Polite Chain Reaction:** dominoes are dynamic; belt direction is reversible; end-switch and spill are evaluated by tick, with spill failure taking precedence on the same tick. The reference is not a scoring sequence.
- **Free Build:** no puzzle goal or time cap; it supports experimentation and local layout transfer.

See docs/acceptance/puzzle-design-2026-12-10.md, the level-specific acceptance notes, and docs/acceptance/prd-desktop-coverage.md.

## Please propose (do not implement) new puzzles

Please submit 3–5 concepts using existing parts. For each provide:
1. A physical goal and clear success/failure conditions.
2. Visible fixed fixtures, player placement zone, and starter inventory.
3. At least three connected physical relationships or an equally meaningful structure.
4. Two distinct plausible solution approaches/topologies, not just a small positional tweak.
5. A near miss and likely shortcut/exploit to test (direct drops, pre-seating, boundary tricks).
6. Player decisions, estimated difficulty, and the concept taught.

Use the eight existing types (glass marble, steel ball, ramp, domino, seesaw, spool, spring pad, motor belt) as a palette; do not force every part into every puzzle. Suggest a progression that introduces one relationship at a time before combining them. Aim for clever experimentation and legitimate alternatives, not a prescribed sequence.

## Known limitations

- Warm hobbyist artwork is an implemented direction, not approved photographic-quality final art.
- Acceptance notes distinguish automated regression, native interaction, browser smoke and human playtest; do not treat them as interchangeable.
- Software-renderer checks do not establish ordinary desktop performance. Firefox/Edge, hardware variation, longer human playtests and some release gates remain incomplete; see the coverage matrix.
- No open-source license has been selected. Do not infer license terms.
