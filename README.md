# Incubation XXI (unofficial fan mod)

An unfinished attempt at a modern visual remake of *Incubation: Time Is Running Out* (Blue
Byte, 1997). It builds on [Incubation Remake](https://github.com/n0madic/IncubationRemake),
a Godot remake by n0madic. This is a free fan project. It is not made, endorsed or supported
by Blue Byte or Ubisoft.

**Status: work ended on 30 December 2026, and the project is open for anyone to continue.**
The result did not reach the quality we wanted. Start with
[REPORT_FOR_CONTINUATOR.md](REPORT_FOR_CONTINUATOR.md)
(po polsku: [RAPORT_DLA_KONTYNUATORA.md](RAPORT_DLA_KONTYNUATORA.md)).

**You need your own legal copy of the game** (tested with the GOG release). No data file of
the 1997 game is included. The converter reads your copy and does not write into it.

## What you get
The game code, the tools, the format documentation, the scripts that built our graphics, and
12 AI-generated cutscenes. The finished XXI models, textures and sound are **not** included,
so expect the game to look essentially like the base remake. The report explains why.

## How to run (Windows)
1. Install [Python 3.10+](https://www.python.org/) and [Godot 4.7.2](https://godotengine.org/).
2. Convert your game data (adjust the first path to your installation). In `cmd`:

       cd IncubationRemake-master
       python tools\remake_convert.py "C:\GOG Games\Incubation" --absent-plate wilderness_title --campaign-maps --instant-action-maps -o "%APPDATA%\Godot\app_userdata\Incubation - Remake\caches"

   In PowerShell write `$env:APPDATA` in place of `%APPDATA%`.
   `--absent-plate wilderness_title` is for the GOG release, which lacks that one picture;
   leave it out if your copy has `Install/Title.bmp`.
3. Import the project once, then start it:

       godot --headless --path godot --import
       godot --path godot --script res://game/launcher.gd

Keep the two top folders side by side: the game looks for the XXI parts in
`XXI_Century_Mod_Build/` next to `IncubationRemake-master/`.

## Documents
- [KNOWN_ISSUES.md](KNOWN_ISSUES.md): defects seen in the last test build
- [MODDING.md](MODDING.md): how to replace models, textures, sounds and videos
- [LICENSE.md](LICENSE.md): what you may do with this
- [CREDITS_AND_LICENSES.md](CREDITS_AND_LICENSES.md): who and what made it, including AI
- `IncubationRemake-master/README.md` and its `docs/`: the base remake and the file formats
