# PRD: Workbench — Chain Reaction

**Status:** Build brief v1 · **Working title:** Workbench · **Platform:** Browser
**Audience:** Tom’s build agent

> **Scope correction — 2026-12-09:** Current target is PC/desktop only, not mobile phones. Mobile layout, touch, phone-size readability, and mobile performance/QA gates below are historical requirements and are not current acceptance criteria. Preserve this note as a dated correction rather than rewriting the original brief.
**Product in one line:** Build an absurd machine out of ordinary parts, press Run, and see whether it can do one simple job.

## 1. Product and scope

Make an original physics puzzler inspired by the build → run → revise loop of *The Incredible Machine*. The game should look like a close-up photograph of a real workshop: warm bench lighting, brushed metal, scratched clear acrylic, rubber belts, engraved markings and tangible moving parts. Keep the camera straight-on and gameplay on one plane so it plays with the precision of a 2D game. Create original art, puzzles, UI, sounds and branding; do not reuse the original game’s content or name.

**v1 ships:** one polished workshop; three hand-authored puzzles; eight placeable part types; a locally saved free-build bench; keyboard/mouse and touch controls; no login or installation. Launch in English; keep player-facing strings separate from game logic. Start with the doorbell puzzle and do not build the other two until the first is fun and looks right.

**Next release candidate:** asynchronous challenge links. Send a mate a half-built machine, let them fork and finish it, then compare the runs. Do not add live multiplayer, accounts, a public gallery, a campaign, or a rotating 3D camera in v1. Do not deploy to Tom’s server without approval.

## 2. Player flow and controls

1. Landing screen offers **Play the Doorbell Puzzle**, **Puzzle Select**, and **Free Build**. Open directly into an interactive bench, not a video or a lengthy tutorial.
2. Show the task on a workshop card, the fixed fixtures on the board, and available part counts in a tray. A ghost preview shows legal placement, anchors and overlap in real time. Default to gentle snap; allow fine positioning through a clearly exposed toggle.
3. **Build:** place, select, move, rotate, flip where supported, and delete. Offer visible Undo/Redo. Desktop: drag or select-and-place; shortcuts for rotate, run, reset and undo. Touch: tap a tray part, tap a destination, then use large rotate/move buttons. No drag-only or multi-touch-only actions. Keep camera and stage geometry fixed; use compact tray/controls in portrait rather than shrinking the whole interface.
4. **Run:** try the edited layout from its exact starting state. Lock edits until **Back to Build**. Show pause/resume and **Restart Run**. Let the player stop at any time. Puzzle trials end at success or after a 30-second simulation cap; free build has no success state and must have a Stop button. Restart restores the current layout, mechanism timing and initial velocities. Back to Build restores the original placement, never the crashed layout. A frame-by-frame replay scrubber is not required in v1.
5. **Result:** confirm the goal with an unmistakable visual response, even muted. Offer **Tinker More**, **Next Puzzle** and **Try Again** as appropriate. No timer pressure in Build, no optimal-parts requirement, no penalty for experimentation. Save local puzzle progress and editable bench drafts; never overwrite the last valid save with a failed load.

**Teaching:** The first edit should be obvious without reading a manual. Show a suggested first placement if the player requests a hint. On repeated failures, make the next optional hint explain a relationship, e.g. “The spool needs a push,” rather than revealing the full layout.

## 3. The eight starter parts

| Part | Behaviour and limits |
|---|---|
| Glass marble | Light dynamic circle. Multiple colours for recognition; colour alone never changes scoring. |
| Steel ball | Same basic rolling behaviour, visibly heavier. Useful for tipping or holding mechanisms; calibrate mass and friction by playtest. |
| Straight ramp | Fixed once placed; reversible, rotatable. Collider follows the visible running surface. |
| Domino block | Unpinned body that tips on contact. Permit useful spacing without requiring pixel-perfect placement. |
| Seesaw | Pivoted plank with visible stops; fixed pivot, moving plank. Use a joint with limited rotation. |
| Spool | Rolling body with a clear contact point and wider profile than a ball. Use a simple convex collider. |
| Spring pad | Marked face gives a predictable impulse when struck from above/along its face. Use a short per-body cooldown to avoid repeat impulses. |
| Motor belt | Anchored roller bed transfers motion to supported bodies. Direction visible in Edit and Run; flip reverses it. |

Goal buttons, catch cups, release gates and hazard trays are fixed puzzle fixtures, not additional inventory types. No ropes, detachable gear trains, fluid simulation or electrical wiring in v1.

## 4. Launch puzzles

1. **Ring the Doorbell** — Ring the fixed bell by pressing its button with a moving part. A reference solution: marble down ramp → seesaw tips → spool rolls into button. Author and test a second materially different solution, e.g. steel ball down stacked ramps into the switch. Build the level geometry to permit both. A part parked on the button in Edit must not count. Success needs button travel in Run; light up the button and ring the bell.
2. **Special Delivery** — Seat the marked marble in an elevated catch cup. The route teaches spring direction and how to catch a moving body. Reference solution: ramp → spring pad → cup. Accept the correct marble inside the receiver below a tuned speed threshold for a short continuous dwell. A fast pass through or a wrong ball is not success.
3. **Polite Chain Reaction** — Tip a three-domino chain into a marked end switch without dropping any part into a fixed spill tray. Reference solution: motor belt feeds a spool across a ramp to start the chain. Evaluate the end switch and failure tray on simulation ticks; if both trigger on the same tick, spill failure wins. The author’s expected sequence is not a scoring rule; allow any valid contraption.
4. **Free Build** — A blank bench with all eight parts and a clear per-layout object cap; local autosave and an explicit confirmed Clear Bench. Experiment with drop heights, moving parts and long chain reactions without goals.

Write a machine-readable fixture for each reference solution. For each, write at least one near-miss fixture and a short player-readable hint. Use the actual object interactions, never a scripted animation that fakes puzzle success.

## 5. Art pipeline: required tools and deliverables

**Image generation → visual direction and supporting art**
- Generate at least three concept studies before locking the scene: industrial repair bench, warm hobbyist bench and high-contrast lab bench. Pick the warm hobbyist direction unless another reads better at phone size. Use the same camera framing and part silhouettes across studies so comparison is useful.
- Starter prompt: *Straight-on orthographic close-up of a real home engineering workbench, amber task light with cool soft fill, brushed aluminium measuring rail, smudged acrylic side panel, scuffed rubber mat, neutral central work area occupying most of the frame, detail concentrated at edges, physically plausible surface wear, no text, no loose parts on the playfield, no logos, no perspective distortion.*
- Use generated art as look references, backdrop candidates or non-interactive decorative material sources. Do not use a generated image as the hit geometry, final UI lettering, or a fake machine run. Check materials for repeated seams, weird geometry and ambiguous signals. Record tool/model, prompts, approved source images and usage terms; keep original outputs separate from production exports. If generation is unavailable, report that as a handoff blocker and preserve the art brief; do not claim hand-authored or stock work was generated.

**Blender → production art**
- Build one editable orthographic workbench scene with actual dimensions and camera locked to the game plane. Use physically based materials and bevels at a consistent scale. Produce clean bench/base, marginal set dressing and a subtle effects layer. Keep shadows and reflections away from the occupied board where possible; no baked shadows for movable parts on the background.
- Model all eight interactive parts in Blender. Render each separately on a transparent background with consistent lighting and scale. Include rest/moving states where relevant. Use readable side silhouettes, not decorative bolt placement, to communicate pivots and contact faces.
- Export original lossless masters, compressed runtime backdrop and a sprite atlas with pivot metadata. Document world-to-pixel scale, sprite pivots and collider dimensions. An optional GPU render on Tom’s 3060 is an offline authoring task, not a server requirement. Keep the editable Blender scene and export scripts or exact repeatable settings.

**Godot → implementation, preview and feel**
- Build the playable slice in Godot 4 with GDScript and 2D physics. Use Godot for editing interaction, joints, stage composition, audio, tests and web export. Use light Godot effects for the spring, switch and dust; ensure they can be disabled. Make a debug view for colliders and signals. Do not ship live 3D just to reproduce Blender’s baked look.
- Export the slice using the Compatibility renderer and a single-threaded web build. Validate the shipped build over HTTP(S), not just the editor preview. [Godot web-export guidance](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html). If real mobile browsers cannot pass the input and performance gates after a focused tuning pass, propose a lightweight TypeScript/Canvas 2D runtime with a pinned 2D physics library; retain Godot as the authoring and physics prototyping tool, and retain the Blender assets and level format. Do not maintain two production engines.
- Final capture must show real gameplay: one uncut edit → run → fail → tweak → success clip, plus desktop and phone screenshots. Concept art does not count as gameplay evidence.

**Visual acceptance:** The first marble looks convincing in motion because its contact and shadow agree with the ramp, not just because the background is detailed. At phone size you can tell steel from glass, see which way the belt moves, and distinguish the bell button from decoration. Keep panel chrome out of the play area and provide reduced motion, mute/volume, high-contrast focus and symbol-plus-text goal states.

## 6. Technical contract

- One fixed-size simulation coordinate space with presentation scaling. One fixed physics tick rate, start at 60 Hz; scene timers and goal dwell use simulation ticks, and render interpolation must not affect outcomes. Enable continuous collision detection or constrain velocities where thin ramps and fast balls can tunnel. Test at both normal and throttled render rates.
- Separate immutable level fixtures, editable layout, live physics state and UI. Run from a clean instance of the saved layout; reset clears velocities, joints, sensors, timers and trigger state. Use stable part IDs and insertion order. Expect repeatable outcomes on the same pinned build, not bit-identical physics across browsers/engine versions. Never depend on the latter for replay validation.
- Versioned level/save data: schema version, level ID/version, part type/ID, position, rotation, flip state and allowed configuration. Validate part IDs, allowed quantities, bounds and finite inputs; unknown or broken data should return a recoverable error. Save only layout and progress, never transient physics state. Save on committed edits; handle storage denial/quota gracefully and offer local JSON import/export for Free Build.
- Cap free build at 64 placed parts initially. Keep a bounded Undo/Redo history and recycle effects. Avoid physics-active decorations. Aim for 60 FPS at 1080p on an ordinary desktop and a usable 30 FPS on tested mobile devices in the 64-part stress case; define the actual test devices in the handoff. Set an initial target of 12 MB compressed to first interactive puzzle, excluding optional art not loaded then, and 5 seconds to interactive on a documented desktop/20 Mbps reference. Measure both; record trade-offs if missed before release.
- Serve the v1 web export as static files; no database, WebSocket service, live inference or GPU server. Provide local run/dev instructions, a pinned build toolchain, a reproducible Docker image for static serving behind Tom’s external Caddy, health endpoint and cache/version notes. Verify correct WebAssembly MIME type, content compression, hashed/versioned assets and a clean upgrade without stale asset combinations. Keep hostnames configurable and don’t alter the live proxy.
- **Later share mode:** store or encode a size-limited validated *layout*, not arbitrary code or a runtime physics state. Opening a link should preview a read-only challenge before making a local copy. Treat links as unlisted, not private; no accounts required by default. Compare recorded runs visually if simulation versions differ; do not present divergent re-simulations as a verified replay.

## 7. Milestones and definition of done

| Milestone | Hand back | Pass criteria |
|---|---|---|
| A · Greybox | Browser export of Doorbell, five required parts, stable run/reset and level test fixtures | Two distinct solutions work. Same layout gives the same outcome over 20 clean restarts in each tested browser. Three new players can start a run and revise one part without assistance. |
| B · Visual slice | Approved generated look board, Blender source and exported layers/sprites, polished Godot Doorbell, screenshot and gameplay clip | Readable at desktop and phone size; pivots and hit geometry line up; no glaring shimmer, opaque cutout halos, or misleading decoration. Touch works on real Android Chrome and iPhone Safari or blockers are recorded and resolved before claiming support. |
| C · v1 | All three puzzles, Free Build, all eight parts, versioned saves/import/export, Docker packaging, QA evidence | Desktop Chrome/Edge and Firefox smoke tests; real mobile pass; pause/resume, restart, undo/redo, lost focus, saved draft reload and invalid import tested. Passing and failing solutions covered. No stuck run controls, unexpected scoring or broken layouts after reset. Record performance and load measurements against targets. |

**Build-agent handoff:** Include source code, image-generation records, editable Blender files, Godot project and export preset, a small asset/licence manifest, reproducible commands, level fixtures, tests, screenshots and video. State exactly what was verified and what wasn’t. Report after the Doorbell slice with one proposed change based on watching people play, before polishing the rest.
