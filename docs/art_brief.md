# Art Brief — Workbench: Chain Reaction

**Status:** Milestone A (Greybox) — Procedural Vector Art Only  
**Deferred to Milestone B:** Image-generation concept studies and Blender 5.2.4 production renders. Nothing in the Milestone A build uses generated images or Blender renders.

## Visual Direction (Preserved from PRD §5)
- Look like a close-up photograph of a real workshop: warm bench lighting, brushed metal, scratched clear acrylic, rubber belts, engraved markings, and tangible moving parts.
- Straight-on orthographic camera; gameplay on a single 2D plane.
- Concept studies to generate in Milestone B (same framing and part silhouettes across all three):
  1. Industrial repair bench
  2. Warm hobbyist bench (default candidate unless another reads better at phone size)
  3. High-contrast lab bench

### Starter Prompt (PRD §5)
> *Straight-on orthographic close-up of a real home engineering workbench, amber task light with cool soft fill, brushed aluminium measuring rail, smudged acrylic side panel, scuffed rubber mat, neutral central work area occupying most of the frame, detail concentrated at edges, physically plausible surface wear, no text, no loose parts on the playfield, no logos, no perspective distortion.*

## Milestone A Implementation
- All bench visuals (amber-lit rubber mat, brushed aluminium measuring rail with 20 px / 100 px ticks, scratched acrylic edge strips, brass bell housing/plunger, glass marble, steel ball, ramp, seesaw, spool, and contact shadows) are rendered procedurally via Godot `_draw()` in `game/render/part_drawer.gd`.
- Audio effects (`bell.wav`, `place.wav`, `click.wav`, `fail.wav`) are generated procedurally via `game/tools/gen_sounds.gd`.
