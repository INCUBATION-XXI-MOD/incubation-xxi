![Incubation XXI: marines on patrol at night](docs/images/banner.jpg)

# Incubation XXI

**A handful of marines. A few action points. Something moving in the dark.**

*Incubation: Time Is Running Out* (Blue Byte, 1997) is a turn-based squad tactics classic. This
fan project tries to bring it back in Godot 4: the same missions and rules, with a new, darker
look. We got part of the way and stopped. **Maybe you can take it further.**

### [⬇ Download (ZIP)](https://github.com/INCUBATION-XXI-MOD/incubation-xxi/archive/refs/heads/main.zip) · [▶ Run it](#run-it-on-windows) · [🐞 Report a bug](https://github.com/INCUBATION-XXI-MOD/incubation-xxi/issues/new) · [🔧 Pick something to fix](#pick-something-to-fix)

## How far it got

| | |
|:---:|:---:|
| ![Marines among snow-covered barriers](docs/images/snow-squad.jpg)<br>A squad in the snow | ![A marine on a rooftop in the rain](docs/images/rain-roof.jpg)<br>Rooftops in the rain |
| ![A marine inside a bunker](docs/images/bunker.jpg)<br>Inside the bunker | ![Aliens near the squad in the rain](docs/images/aliens-in-rain.jpg)<br>Aliens in the rain |
| ![Marines in a dark hall with red light](docs/images/red-hall.jpg)<br>The red hall | ![Main menu](docs/images/main-menu.jpg)<br>Main menu |

> [!IMPORTANT]
> These screenshots come from our full test build. Its new models, textures and sound are
> **not in this repository**, so the version you download looks essentially like the
> [base remake](https://github.com/n0madic/IncubationRemake) it is built on.
> [The report](REPORT_FOR_CONTINUATOR.md) explains why.

## What is in the box

- the game code for Godot 4.7.2
- a converter that reads your own copy of the 1997 game
- the scripts that built our graphics, and a [modding guide](MODDING.md) for replacing models,
  textures, sounds and videos
- 12 new AI-generated cutscenes
- documentation of the original file formats
- an honest [report](REPORT_FOR_CONTINUATOR.md) for whoever wants to continue

**You need your own legal copy of the game.** We tested with the GOG release. No data file of
the 1997 game is included. The converter reads your copy and does not write into it.

## Run it on Windows

1. Install [Python 3.10+](https://www.python.org/) and [Godot 4.7.2](https://godotengine.org/).
   The commands below expect `python` and `godot` to work in a terminal.
2. [Download the ZIP](https://github.com/INCUBATION-XXI-MOD/incubation-xxi/archive/refs/heads/main.zip)
   and unpack it. Keep its two big folders side by side: the game looks for the XXI parts in
   `XXI_Century_Mod_Build/` next to `IncubationRemake-master/`.
3. Open `cmd` in the unpacked folder and convert your game data. Change `C:\GOG Games\Incubation`
   to the folder where your game is installed:

   ```bat
   cd IncubationRemake-master
   python tools\remake_convert.py "C:\GOG Games\Incubation" --absent-plate wilderness_title --campaign-maps --instant-action-maps -o "%APPDATA%\Godot\app_userdata\Incubation - Remake\caches"
   ```

4. Import the project once, then play:

   ```bat
   godot --headless --path godot --import
   godot --path godot --script res://game/launcher.gd
   ```

<details>
<summary>Using PowerShell, or a copy that is not from GOG?</summary>

- In PowerShell write `$env:APPDATA` in place of `%APPDATA%`.
- `--absent-plate wilderness_title` is for the GOG release, which lacks that one picture. Leave
  it out if your copy has `Install/Title.bmp`.

</details>

## Test it

You do not need to write code to help. Play a mission, and if something breaks or looks wrong,
[open an issue](https://github.com/INCUBATION-XXI-MOD/incubation-xxi/issues/new) with:

- the mission you were in
- what you did and what happened
- a screenshot, if you can

The biggest open question is **whether the campaign can be finished**. Our automatic test player
never won mission C103, and we did not check the later missions or the endings by normal play. If
you get past it, tell us how it went.

## Pick something to fix

| Smaller jobs | Bigger challenges |
|---|---|
| A message can say "1 experience points" | Combat can stall for up to about half a second |
| F9 loads a quick save without asking | The enemy turn cannot be shortened |
| The hit-chance marker can cover its target | Muzzle flash, smoke and tracers are simple |
| Soldiers with the same name look alike in lists | 8 of 18 test fixture files are missing |
| The camera can lose the squad on map 122 | Soldiers and aliens need new, modern models |

More in [KNOWN_ISSUES.md](KNOWN_ISSUES.md). Fork the project, change what you like and send a
pull request, or simply continue it as your own version. The code is under the MIT licence.

## Where it stands

The original work ended on 30 December 2026, because the result did not reach the quality we
wanted. The project is open for anyone to continue. We cannot promise answers to issues or pull
requests, so a fork is the safest way to carry on. Start with
[REPORT_FOR_CONTINUATOR.md](REPORT_FOR_CONTINUATOR.md).

## Po polsku

Nieoficjalna, niedokończona przeróbka gry *Incubation* z 1997 roku na silniku Godot 4. Pobierz,
sprawdź, zgłoś błąd albo zrób to lepiej niż my. Potrzebujesz własnej, legalnej kopii gry. Zrzuty
ekranu pochodzą z pełnej wersji testowej; jej nowych modeli, tekstur i dźwięku nie ma w tym
repozytorium. Zacznij od pliku [RAPORT_DLA_KONTYNUATORA.md](RAPORT_DLA_KONTYNUATORA.md).

## Credits and legal

Built on [Incubation Remake](https://github.com/n0madic/IncubationRemake) by n0madic, which has
its own `IncubationRemake-master/README.md` and `docs/`. Much of the XXI work was done with AI:
[CREDITS_AND_LICENSES.md](CREDITS_AND_LICENSES.md) says what and how. Terms:
[LICENSE.md](LICENSE.md).

This is a free, unofficial fan project. It is not made, endorsed or supported by Blue Byte or
Ubisoft. The names and the 1997 game belong to their owners.
