# tools

Project tooling: Blender asset generators and the Godot post-import script.

## Contents

- `medieval_post_import.gd` — Godot `EditorScenePostImport` script (`res://tools/medieval_post_import.gd`); rebuilds bump detail with triplanar noise and shares materials in `res://materials/`. Local source copy lives in `godot_tools/medieval_post_import.gd`.
- `blender/` — Blender Python generators for every 3D item and batch GLB export. See [blender/README.md](blender/README.md).

## Conventions

- `tools/blender/` is the single source for 3D assets; reuse existing generators before adding new ones (`medieval-blender-assets` skill).
