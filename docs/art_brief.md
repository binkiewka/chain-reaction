# Art Brief — Workbench: Chain Reaction

**Status:** Doorbell visual-slice revision — Blender/Cycles artwork integrated 2026-12-09
Concept studies are look references; the runtime artwork is rendered from the editable Blender scene and exported to WebP. Current product target is desktop only (dated scope correction in `Workbench-Chain-Reaction-PRD.md` and `AGENTS.md`).

## Visual Direction (Preserved from PRD §5)
- Look like a close-up photograph of a real workshop: warm bench lighting, brushed metal, scratched clear acrylic, rubber belts, engraved markings, and tangible moving parts.
- Straight-on orthographic camera; gameplay on a single 2D plane.
- Concept studies to generate in Milestone B (same framing and part silhouettes across all three):
  1. Industrial repair bench
  2. Warm hobbyist bench (default candidate unless another reads better at phone size)
  3. High-contrast lab bench

### Production source

- Editable scene: `art/blender/workbench_scene.blend`; builder: `art/blender/build_workbench_art.py`; runtime conversion: `art/blender/export_webp.py`.
- Blender 5.2.4 scene uses a straight-on orthographic camera matched to a 1200×700 simulation board and Cycles OptiX where available. Current configured Cycles samples: 160.
- Runtime images and pivot dimensions are in `game/assets/art/`; `sprites_meta.json` is the placement source of truth. Preserve collider dimensions and simulation origins when revising pivots.
- Previous scene, script, masters and runtime exports are retained under `art/revisions/pre-desktop-revamp-2026-12-09/`.
- Look references are existing `art/concepts/study_*.jpg`, including `study_hobbyist.jpg`; these are not runtime renders and were not generated during this task. No new image-generation model/prompt/terms are claimed.
- The 2026-12-09 visual revision cools the central rubber mat, removes the repeated 40 px grid geometry, and keeps the baked rail, guards and bell housing in the photographed fixture layer. Godot retains interactive overlays/parts and selection/debug feedback.
- Audio effects (`bell.wav`, `place.wav`, `click.wav`, `fail.wav`) remain procedurally generated via `game/tools/gen_sounds.gd`.
