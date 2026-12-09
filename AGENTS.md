# Godot Project Rules
- Engine: Godot 4.7.2 (Standard / GDScript) at `/home/binia/.local/bin/godot`
- Use Godot 4.7 APIs only (check `context7` when unsure). Always use static typing in GDScript.
- Never edit `.godot/` or fabricate `uid://` values; use `godot-mcp` scene tools or run `godot --headless --path . --import --quit`.
- When running headless `SubViewport` bake scripts (`--script res://...`), omit `--quit` from the CLI so `await process_frame` completes and call `quit(0)` inside the script.
- Before finishing any change, run `validate_scripts` (MCP) and `gdlint` + `gdformat --check` on modified `.gd` files, and run project tests (`scripts/test.sh`).
- For visual/UI/gameplay verification, run the project and inspect screenshots + errors.
