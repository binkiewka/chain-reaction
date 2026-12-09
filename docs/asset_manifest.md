# Asset & Licence Manifest — Workbench: Chain Reaction (Milestone A)

| Asset / Component | Source | Licence | Notes |
|---|---|---|---|
| Game scripts & scenes (`game/`) | Original, authored in-repo | Project source | GDScript / JSON; no third-party game assets |
| `game/icon.svg` | Original SVG | Project source | Hand-authored workshop icon |
| `game/audio/*.wav` (`bell.wav`, `place.wav`, `click.wav`, `fail.wav`) | Procedural synthesis via `game/tools/gen_sounds.gd` | Project source | Original sine/envelope synthesis |
| Procedural part & bench graphics (`game/render/part_drawer.gd`) | Godot 2D `_draw()` primitives | Project source | No external textures or generated images |
| Godot Engine & Web Export Templates (`4.7.2-stable`) | Godot Engine official release | MIT License | Copyright (c) 2014-present Godot Engine contributors |
| Static Web Server (`nginxinc/nginx-unprivileged:1.27-alpine`) | Official nginx unprivileged Docker image | 2-Clause BSD License | Alpine Linux base packages per image BOM |
