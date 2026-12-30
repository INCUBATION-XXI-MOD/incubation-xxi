"""One-click setup and launcher for the extracted Windows tester package (started by PLAY.cmd).

Reads the GOG installation (never writes to it), builds the local cache under
this folder once, then starts the game in HD ENHANCED mode.  No network use.
"""
from pathlib import Path
import json
import os
import re
import shutil
import subprocess
import sys
import time

BASE = Path(__file__).resolve().parent
PROJECT = BASE / "IncubationRemake-master/godot"
TOOLS = PROJECT.parent / "tools"
CACHES = BASE / "tester-cache"
HD = BASE / "XXI_Century_Mod_Build/xxi_runtime/live/godot_hd"
ENGINE = BASE / "Godot_v4.7.2-stable_win64.exe"
READY = CACHES / "setup_done.txt"
GAME_PATH = CACHES / "game_path.txt"   # where setup found the player's GOG copy (read, never written)
SETUP_LOG = CACHES / "setup.log"
REQUIRED = ("Incubation.exe", "Missions", "WorldSet", "CHData", "DATA")
NAMES = ("Battle Isle Incubation", "Incubation", "Battle Isle - Incubation")
ROOTS = ("GOG Galaxy\\Games", "Games\\GOG Galaxy\\Games", "GOG Games", "Games\\GOG Games",
         "Games\\GOG", "GOG", "Program Files (x86)\\GOG Galaxy\\Games",
         "Program Files\\GOG Galaxy\\Games", "Games")


def valid_game(path, say=False):
    """A usable, complete GOG tree outside this package."""
    try:
        game = Path(path).resolve()
        if not all((game / p).exists() for p in REQUIRED):
            if say:
                print(f"{game} does not hold the complete game "
                      "(Incubation.exe, Missions, WorldSet, CHData, DATA).")
            return None
        if BASE.is_relative_to(game) or game.is_relative_to(BASE):
            if say:
                print("This package must be outside the GOG game folder. Move the game folder somewhere else, then double-click PLAY.cmd again.")
            return None
        return game
    except (OSError, ValueError):
        return None


def registry_paths():
    """Read-only look at the GOG registry entries."""
    found = []
    try:
        import winreg
    except ImportError:
        return found
    views = (winreg.KEY_WOW64_32KEY, winreg.KEY_WOW64_64KEY)
    for hive in (winreg.HKEY_LOCAL_MACHINE, winreg.HKEY_CURRENT_USER):
        for view in views:
            try:
                with winreg.OpenKey(hive, r"SOFTWARE\GOG.com\Games", 0,
                                    winreg.KEY_READ | view) as games:
                    for i in range(winreg.QueryInfoKey(games)[0]):
                        try:
                            with winreg.OpenKey(games, winreg.EnumKey(games, i)) as one:
                                found.append(winreg.QueryValueEx(one, "PATH")[0])
                        except OSError:
                            pass
            except OSError:
                pass
            try:
                with winreg.OpenKey(hive, r"SOFTWARE\GOG.com\GalaxyClient\settings", 0,
                                    winreg.KEY_READ | view) as galaxy:
                    library = winreg.QueryValueEx(galaxy, "libraryPath")[0]
                    found.extend(str(Path(library) / n) for n in NAMES)
            except OSError:
                pass
    return found


def local_drives():
    """Fixed and removable drives only (a dead network drive letter can stall)."""
    try:
        import ctypes
        mask = ctypes.windll.kernel32.GetLogicalDrives()
        out = []
        for i in range(2, 26):
            root = f"{chr(65 + i)}:\\"
            if mask >> i & 1 and ctypes.windll.kernel32.GetDriveTypeW(root) in (2, 3):
                out.append(root)
        return out
    except (AttributeError, OSError):
        return [f"{c}:\\" for c in "CDEFGHIJKLMNOPQRSTUVWXYZ" if os.path.exists(f"{c}:\\")]


def candidate_paths():
    env = os.environ.get("XXI_GAME_DIR")
    if env:
        if not valid_game(env, say=True):
            print("XXI_GAME_DIR is set but unusable; searching instead.")
        yield env
    yield from registry_paths()
    drives = local_drives()
    for var in ("ProgramFiles(x86)", "ProgramFiles"):
        if os.environ.get(var):
            drives.append(os.environ[var] + "\\")
    for root in drives:
        for sub in ROOTS:
            for name in NAMES:
                yield str(Path(root) / sub / name)


def find_game():
    seen = set()
    for raw in candidate_paths():
        key = os.path.normcase(os.path.normpath(raw))
        if key in seen:
            continue
        seen.add(key)
        game = valid_game(raw)
        if game:
            return game
    return None


def ask_game():
    print("Could not find your GOG copy of Battle Isle: Incubation automatically.\n"
          "Choose the folder that contains Incubation.exe.")
    picked = pick_folder()
    if picked:
        game = valid_game(picked, say=True)
        if game:
            return game
    while True:
        try:
            raw = input("Paste that folder here (or press Enter to quit): ").strip().strip('"')
        except EOFError:
            raw = ""
        if raw.lower().endswith(".exe"):
            raw = str(Path(raw).parent)
        if not raw:
            raise SystemExit("Setup cancelled.")
        game = valid_game(raw, say=True)
        if game:
            return game
        print("Try again.")


def powershell(script, **env):
    """Runs a fixed script; paths travel in environment variables, never inside the script text."""
    try:
        # Windows PowerShell pipes the console code page unless told otherwise (non-English folder names).
        script = "[Console]::OutputEncoding=New-Object Text.UTF8Encoding $false;" + script
        done = subprocess.run(["powershell.exe", "-NoProfile", "-STA", "-Command", script],
                              env=dict(os.environ, **env), capture_output=True, encoding="utf-8", errors="replace")
        return done.stdout.strip() if done.returncode == 0 else ""
    except OSError:
        return ""


def pick_folder():
    if not sys.stdin or not sys.stdin.isatty():
        return ""
    return powershell("Add-Type -AssemblyName System.Windows.Forms;"
                      "$d=New-Object System.Windows.Forms.FolderBrowserDialog;"
                      "$d.Description='Choose your Battle Isle: Incubation folder (the one with Incubation.exe)';"
                      "if($d.ShowDialog() -eq 'OK'){$d.SelectedPath}")


def make_shortcut():
    """Desktop shortcut to PLAY.cmd, made at setup. Deleting it undoes it."""
    made = powershell(
        "$ErrorActionPreference='Stop';"
        "$d=$env:XXI_SHORTCUT_DIR; if(-not $d){$d=[Environment]::GetFolderPath('Desktop')};"
        "$p=Join-Path $d 'Incubation XXI.lnk';"
        # Shell.Application, not WScript.Shell: the latter garbles letters outside the system code page.
        "[IO.File]::WriteAllBytes($p,[byte[]]@());"      # GetLink only edits an existing .lnk
        "try{$s=(New-Object -ComObject Shell.Application).NameSpace($d).ParseName('Incubation XXI.lnk').GetLink;"
        "$s.Path=$env:XXI_PLAY; $s.WorkingDirectory=Split-Path $env:XXI_PLAY;"
        "$s.SetIconLocation($env:XXI_ICON,0); $s.Save()}"
        "catch{Remove-Item -LiteralPath $p; throw}; $p",
        XXI_PLAY=str(BASE.parent / "PLAY.cmd"), XXI_ICON=str(ENGINE))
    print(f"Desktop shortcut created: {made}" if made else "No desktop shortcut made. Start the game with PLAY.cmd.")


def restore_duplicates():
    """Identical files are in the ZIP once. Put them back as hard links (no extra disk space), else copies."""
    try:
        pairs = json.loads((BASE / "duplicates.json").read_bytes())
    except (OSError, ValueError):
        raise SystemExit("Some game files are missing. Extract the whole ZIP again.")
    for name, source in pairs.items():
        target, origin = BASE / name, BASE / source
        if not all(p.resolve().is_relative_to(BASE) for p in (target, origin)):
            raise SystemExit("Damaged package. Extract the ZIP again.")
        if not origin.is_file():
            raise SystemExit("Some game files are missing. Extract the whole ZIP again.")
        if target.is_file() and target.stat().st_size == origin.stat().st_size:
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        target.unlink(missing_ok=True)
        try:
            os.link(origin, target)
        except OSError:
            shutil.copyfile(origin, target)


def run_logged(cmd, what, log):
    """Run a step with a short progress line; details go to the log file."""
    print(what, flush=True)
    start = time.time()
    with open(log, "ab") as out:
        out.write(("\n=== " + what + "\n").encode())
        out.flush()
        proc = subprocess.Popen(cmd, cwd=BASE, stdout=out, stderr=subprocess.STDOUT)
        shown = 0
        while proc.poll() is None:
            time.sleep(1)
            if time.time() - start >= shown + 20:
                shown += 20
                print(f"  still working ({shown} s)", flush=True)
    if proc.returncode != 0:
        tail = [x for x in Path(log).read_text(errors="replace").splitlines()
                if x.strip() and not x.startswith("WARNING")][-8:]
        print("\n".join(tail))
        raise SystemExit(f"Setup failed. Please send this file to the person who gave you the game: {log}")


def clear_old_data():
    """Removes what an earlier setup left in tester-cache (its folders are all rebuilt)."""
    sys.path.insert(0, str(TOOLS))
    from inclib.cache import publish_lock
    with publish_lock(CACHES):  # waits if a second PLAY.cmd is still preparing the data
        for old in CACHES.iterdir():
            if old.is_dir():
                shutil.rmtree(old, ignore_errors=True)


def convert(game):
    CACHES.mkdir(exist_ok=True)
    clear_old_data()
    cmd = [sys.executable, "-B", "-X", "utf8", str(TOOLS / "remake_convert.py"),
           str(game), "--campaign-maps", "--instant-action-maps", "-o", str(CACHES)]
    if not (game / "Install/Title.bmp").is_file():
        listing = game / "goggame-galaxyFileList.ini"
        # An install without the Galaxy file list may simply have no title picture: go on without it.
        if listing.is_file() and re.search(r"(?im)^F\d+=install\\", listing.read_text(errors="replace")):
            raise SystemExit("Your GOG copy is incomplete (missing Install/Title.bmp). "
                             "In GOG Galaxy choose Verify / Repair for the game, then run PLAY.cmd again.")
        cmd.extend(["--absent-plate", "wilderness_title"])
    print(f"Game found: {game}")
    GAME_PATH.write_text(str(game) + "\n", encoding="utf-8")
    run_logged(cmd, "Step 1 of 2: preparing game data from your copy (2 to 5 minutes, first time only)...", SETUP_LOG)


def hd_problems():
    """Checks the HD folder. This package carries no 1997-derived image or sound layer, so its
    hd_manifest.json lists only our own pictures ("variant": "no-1997-derived"); the game reads the rest from the
    player's cache."""
    try:
        doc = json.loads((HD / "hd_manifest.json").read_bytes())
        files = doc["files"]
        none_by_design = doc.get("variant") == "no-1997-derived" and isinstance(files, list)
        bad = sum(1 for e in files
                  if not (HD / e["path"]).is_file() or (HD / e["path"]).stat().st_size <= 0)
    except (OSError, ValueError, KeyError, TypeError):
        return "HD manifest is missing or unreadable."
    if none_by_design and not bad:
        # ZIP files hold no empty folders, and the game checks that HD/textures exists.
        (HD / "textures").mkdir(exist_ok=True)
        return ""
    if not (HD / "textures").is_dir():
        return "HD files not found in the package."
    return f"HD files incomplete ({bad} of {len(files)} missing)." if bad or not files else ""


def look_args():
    """Same XXI look switches the launcher passes for HD ENHANCED (presentation only)."""
    base = HD.parent
    try:
        data = json.loads((base / "xxi_look.json").read_bytes())
        parts = data.get("parts", {}) if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return []
    out = []
    for part in (parts.values() if isinstance(parts, dict) else []):
        if not (isinstance(part, dict) and part.get("on") is True):
            continue
        flags, paths = part.get("flags", []), part.get("paths", {})
        if not (isinstance(flags, list) and isinstance(paths, dict)):
            continue
        if any(not isinstance(f, str) or not f.startswith("--xxi-") or "/" in f or "\\" in f
               for f in flags):
            continue
        got = list(flags)
        ok = True
        for key, value in paths.items():
            if not (isinstance(value, str) and value.strip() and (base / value).exists()
                    and isinstance(key, str) and key.endswith("=")
                    and (key.startswith("--xxi-") or key.startswith("--hd-models="))):
                ok = False
                break
            got.append(key + os.path.normpath(base / value).replace("\\", "/"))
        if ok:
            out.extend(a for a in got if a not in out)
    return out


def main():
    if sys.version_info < (3, 11):
        raise SystemExit("This package uses its own Python folder. Extract the whole ZIP again.")
    if not ENGINE.is_file() or not (PROJECT / "project.godot").is_file():
        raise SystemExit("Some game files are missing. Extract the whole ZIP again and check that your antivirus "
                         "did not remove Godot_v4.7.2-stable_win64.exe.")
    pointer = CACHES / "active.json"
    try:
        ready = READY.is_file() and (CACHES / json.loads(pointer.read_bytes())["cache_id"] / "manifest.json").is_file()
    except (OSError, ValueError, KeyError, TypeError):
        ready = False  # missing or damaged data: set up again
    setup = "--rebuild" in sys.argv or not ready
    if setup:
        try:
            CACHES.mkdir(exist_ok=True)
        except OSError:
            raise SystemExit("This folder is not writable. Move the game folder, for example to C:\\Games, "
                             "and run PLAY.cmd again.")
        if len(str(BASE.parent)) > 100:  # longest packaged file name is about 150 characters
            raise SystemExit("The folder path is too long. Move the game folder to a short place, "
                             "for example D:\\XXI, then double-click PLAY.cmd again.")
        if shutil.disk_usage(BASE).free < 2 * 2**30:
            raise SystemExit("Not enough disk space: free at least 2 GB on this drive, then run PLAY.cmd again.")
        print("First start: setting up Incubation XXI. Your GOG game is only read, never changed.")
        restore_duplicates()
        explicit = [a for a in sys.argv[1:] if not a.startswith("--")]
        game = valid_game(explicit[0], say=True) if explicit else (find_game() or ask_game())
        if game is None:
            raise SystemExit("Setup stopped: that folder is not a complete GOG copy of the game.")
        convert(game)
    try:
        key = json.loads(pointer.read_bytes())["cache_id"]
    except (OSError, ValueError, KeyError, TypeError):
        raise SystemExit("The game data is damaged. Delete the files\\tester-cache folder and double-click PLAY.cmd again.")
    if not re.fullmatch(r"[A-Za-z0-9_.-]+", key) or key in (".", ".."):
        raise SystemExit("The game data is damaged. Delete the files\\tester-cache folder and double-click PLAY.cmd again.")
    cache = CACHES / key
    if not (cache / "manifest.json").is_file():
        raise SystemExit("The game data is incomplete. Delete the files\\tester-cache folder and double-click PLAY.cmd again.")
    if setup:
        sys.path.insert(0, str(TOOLS))
        from inclib.cache import verify_cache
        problems = verify_cache(cache)
        if problems:
            raise SystemExit(problems[0])
    problem = hd_problems()
    if problem:
        raise SystemExit(problem + " Extract the ZIP again.")
    godot = [str(ENGINE), "--path", str(PROJECT)]
    if setup or not (PROJECT / ".godot/global_script_class_cache.cfg").exists():
        run_logged(godot + ["--headless", "--import"],
                   "Step 2 of 2: importing game files (about 1 minute, first time only)...", SETUP_LOG)
    if setup:
        READY.write_text("ok\n")
        make_shortcut()
    # No menu: one click starts XXI. --mode=2 is the player's own 1997 game, --mode=3 the original-look preset.
    choice = next((a[-1] for a in sys.argv[1:] if a in ("--mode=1", "--mode=2", "--mode=3")), "1")
    if choice == "2":
        launch_retail()
        return
    if choice == "3":
        print("Starting Incubation XXI with the original look preset (no HD layers).")
        args = ["--", "--profile=original", "--cache=" + cache.as_posix()]
    else:
        print("Starting Incubation XXI. The first start can take a minute.")
        args = ["--", "--profile=hd", "--hd=" + HD.as_posix(), "--cache=" + cache.as_posix()] + look_args()
    args.append("--xxi-tester")  # no developer keys or cheat line for testers
    # XXI_ENGINE_ARGS: extra engine switches for automatic start tests; with it the start is waited for.
    extra = os.environ.get("XXI_ENGINE_ARGS", "").split()
    game = subprocess.Popen(godot + extra + args, cwd=BASE)
    if extra:
        raise SystemExit(game.wait())


def launch_retail():
    """Starts GOG's own Launcher.exe in the player's game folder, as GOG's Play button does.
    This code writes nothing there."""
    game = None
    try:
        saved = GAME_PATH.read_text(encoding="utf-8").strip()
        game = valid_game(saved) if saved else None
    except OSError:
        pass
    game = game or find_game() or ask_game()
    exe = game / "Launcher.exe"
    if not exe.is_file():
        raise SystemExit(f"Launcher.exe not found in {game}. Start the game from GOG Galaxy instead.")
    print(f"Starting the 1997 game from {game}.")
    subprocess.Popen([str(exe)], cwd=game)


if __name__ == "__main__":
    try:
        main()
    except OSError as error:  # no write rights, disk full, file held by another program
        raise SystemExit(f"Could not read or write a file: {error}\n"
                         "Check that the drive has free space, move the game folder (for example to D:\\XXI), "
                         "then double-click PLAY.cmd again.")
