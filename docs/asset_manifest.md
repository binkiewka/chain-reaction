# Asset & Licence Manifest — Workbench: Chain Reaction (Milestone A)

| Asset / Component | Source | Licence | Notes |
|---|---|---|---|
| Game scripts & scenes (`game/`) | Original, authored in-repo | Project source | GDScript / JSON; no third-party game assets |
| `game/icon.svg` | Original SVG | Project source | Hand-authored workshop icon |
| `game/audio/*.wav` (`bell.wav`, `place.wav`, `click.wav`, `fail.wav`) | Procedural synthesis via `game/tools/gen_sounds.gd` | Project source | Original sine/envelope synthesis |
| Blender source scene/script (`art/blender/workbench_scene.blend`, `build_workbench_art.py`) | Original in-repo Blender 5.2.4 Cycles scene | Project source | Orthographic 1200×700 board; generated locally with Cycles OptiX; no external runtime textures claimed |
| Runtime workshop background and part WebPs (`game/assets/art/`) | Exports from `art/masters/*.png` via `art/blender/export_webp.py` | Project source | Original locally rendered images; pivot/dimension metadata in `sprites_meta.json`; previous revision retained under `art/revisions/` |
| Concept studies (`art/concepts/study_*.jpg`) | Existing look-reference files | Source/terms not independently verified in this pass | Reference only, not runtime artwork; no new concept generation claimed |
| Godot renderer (`game/render/part_drawer.gd`) | Original in-repo code | Project source | Draws the supplied sprites and gameplay/debug overlays |
| Godot Engine & Web Export Templates (`4.7.2-stable`) | Godot Engine official release | MIT License | Copyright (c) 2014-present Godot Engine contributors |
| Static Web Server (`nginxinc/nginx-unprivileged:1.27-alpine`) | Official nginx unprivileged Docker image | 2-Clause BSD License | Alpine Linux base packages per image BOM |
