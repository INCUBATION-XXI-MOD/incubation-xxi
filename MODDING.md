# Modding

Replacements are loaded as overrides; your game files and the converted cache stay untouched.
Do not share anything made from the 1997 game's files.

The XXI packs themselves are not in this repository, so the parts below describe the hooks the
code has, not finished content.

## The override folder
Start the game with your own pack folder (from `IncubationRemake-master/`):

    godot --path godot --script res://game/launcher.gd -- --hd=C:/path/to/my_pack/godot_hd

The folder has an `hd_manifest.json` (schema `xxi.hd_overrides/1`) listing each file with its
`path`, `layer`, `source`, `sha256` and size. Sub-folders by kind: `art/` (briefing pictures
and screen plates), `textures/`, `ui/`, `audio/`, `props/`, `lights/`.
`XXI_Century_Mod_Build/godot_hd_sync.py` builds and checks such a folder.

## Look settings
`xxi_look.json`, placed beside the pack folder, switches XXI features and points at their
folders (paths relative to that file). Each part has `"on": true/false`.

## Models
Part `squad_armour`, switch `--hd-models=<folder>`. One folder per unit id (e.g. `P0_000/`)
with `model.json`, the body file and DDS textures. Keep the original skeleton and animation
timing. Budgets: 20,000 triangles (LOD0), 8,000 (LOD1), textures up to 2048x2048.

## Textures
World and prop textures: up to 1024x1024. Materials and props are selected by the
`--xxi-mat=` and `--xxi-props=` paths in `xxi_look.json`.

## Sounds
The `audio/` layer of the pack. Keep the file names and lengths of the sounds you replace.

## Cutscenes
The videos are Ogg Theora (`.ogv`) in `XXI_Century_Mod_Build/xxi_runtime/live/xxi_video/`. To
replace one, keep its file name. A sequence uses videos only if every one of its parts is
there; otherwise the game plays its 3D version from your converted data.
