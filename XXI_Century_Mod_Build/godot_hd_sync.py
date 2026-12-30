"""XXI Century mod -> Godot remake runtime overrides (roadmap Sprint 1, Step C).

  python godot_hd_sync.py fetch-godot [--version 4.7.2-stable]
        official Godot from github.com/godotengine/godot-builds, SHA-512 checked -> tools/godot/<version>/
  python godot_hd_sync.py baseline
        pristine game root (game data + backup_original/ laid over it)  -> baseline_root/
  python godot_hd_sync.py original-runtime
        GOG's own Incubation.exe + pristine data + its DLLs, each checked against GOG's install record
        -> original_runtime/ (empty Work/) + original_runtime.json (sha256 per file; the launcher verifies it)
  python godot_hd_sync.py convert
        remake cache from baseline_root/ (same arguments as `make data`) -> IncubationRemake-master/godot/data/cache
  python godot_hd_sync.py regen A00/al040000 [B00/...] | regen --all [--force]
        true 1024x1024 UltraSharpV2 textures from the original VISN pages -> temp_textures_ultrasharpv2_1024/
        (a page byte-identical to one already made is copied, not upscaled again)
  python godot_hd_sync.py sprites [buttons/000 ...] [--force]
        interface sprites at 4x from the cache's ui/<lib>/NNN.png -> hd_sprites/ui/ (+ sprites_record.json)
  python godot_hd_sync.py sync [--textures DIR ...] [--art DIR ...] [--only textures,plates,briefing] [--dry-run]
        override folder for the remake's `--hd=DIR` flag -> godot_hd/ + godot_hd/hd_manifest.json
  python godot_hd_sync.py audio [--dry-run]
        the 171 remastered sounds (audio_xxi.py: Waves/ + Briefing/, 44.1 kHz 16-bit) under the cache's own names
        -> godot_hd/audio/{waves,briefing}/ + audio/audio_record.json (the audio layer of `sync`, alone)
  python godot_hd_sync.py check [--hd DIR]
        godot_hd/ against its manifest and the original texture names (+ its props/ against props_record.json, when it has one)
  python godot_hd_sync.py props --out DIR [--src DIR] [--dry-run]
        helper prop kits xxi_props_src/<kit>/ (GLBs + source.json + placements_<kit>.json) -> DIR/props/<kit>/ and ONE merged
        DIR/props/placements.json + props_record.json (sprint 179). Not part of `sync`: hd_manifest.json never lists props.
        Needs --out (the real godot_hd/ is only installed into by the supervisor); with no kit folder it does nothing.
  python godot_hd_sync.py selftest

Never writes into the game folder, the remake cache, its manifest or any existing mod asset: every command
writes only to its own new folder (baseline_root/, godot_hd/, tools/godot/, temp_textures_ultrasharpv2_1024/)
and `convert` refuses when a cache already exists.

Override layout (what the Godot hook reads; the names are the converter's own, tools/inclib/convert.py):
  textures/<SET>/<name>.png     SET = A00..I00 (convert.py:234), name = texture.din entry name
  art/plates/<stem lower>.png   GUI/*.bmp and the five ROOT_PLATES (convert.py:2133, 2146)
  art/briefing/<stem lower>.png Graphics/Briefing/*.bmp (convert.py:2171)
  ui/<lib>/NNN.png              the cache's own sprite paths (art/index.json libraries)
  audio/waves/<name>.wav        the cache's lower-case wave names (audio/waves/), 16-bit PCM
  audio/briefing/_c_NNN.wav     MBnnnAIF.WAV -> the cache's briefing voice; extro.wav keeps its name
  (audio is accepted per file only when it lasts as long as the cache's wave, to one original sample: a sound's
  length must never move lip sync or a sequence that waits for it; a file that fails is skipped and listed)
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import wave
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

BUILD = Path(__file__).resolve().parent
GAME = BUILD.parent
REPO = GAME / "IncubationRemake-master"
BACKUP = BUILD / "backup_original"
BASELINE = BUILD / "baseline_root"
HD = BUILD / "godot_hd"
GODOT_DIR = BUILD / "tools" / "godot"
CACHE = REPO / "godot" / "data" / "cache"
TEXTURES = BUILD / "temp_textures_ultrasharpv2"
TEXTURES_1024 = BUILD / "temp_textures_ultrasharpv2_1024"
ART = [BUILD / "redraw" / "out", BUILD / "temp_png_ultrasharp"]  # first directory holding a file wins
MANIFEST = "hd_manifest.json"
SCHEMA = "xxi.hd_overrides/1"
LAYERS = ("textures", "effects", "plates", "briefing", "ui", "audio")
EFFECTS = BUILD / "hd_effects_1024"  # World_*/anim.png from `effects`; sync's `effects` layer reads only this
SPRITES = BUILD / "hd_sprites"  # ui/<lib>/NNN.png from `sprites`; sync's `ui` layer reads only this
# Sprites this small (digits, dots, map markers) stay the cache's: no material to gain, and the model redraws
# 9 px glyphs (mp1's "13" read as "1B"), which the readability rule forbids.
SPRITE_MIN_SIDE = 13

# The audio layer: audio_xxi.py's output (BUILD/Waves, BUILD/Briefing), renamed to the cache's own paths
# (convert.py writes audio/waves/<lower name> and audio/briefing/_c_NNN.wav, the briefing voice of mission NNN).
AUDIO_SETS = (("Waves", "audio/waves"), ("Briefing", "audio/briefing"))
AUDIO_RECORD = "audio/audio_record.json"
AUDIO_GENERATOR = "XXI_Century_Mod_Build/audio_xxi.py"
AUDIO_SCHEMA = "xxi.hd_audio/1"
AUDIO_RATE, AUDIO_BITS = 44100, 16
BRIEFING_VOICE = re.compile(r"^mb(\d+)aif\.wav$")

# HD prop kits (sprint 179; qa/sprint177/PACK_HOWTO.md): a kit folder per helper package, merged into one props/ tree.
PROPS_SRC = BUILD / "xxi_props_src"
PROPS_DIR, PLACEMENTS, PROPS_RECORD = "props", "placements.json", "props_record.json"
PROPS_SCHEMA, PROP_SOURCE_SCHEMA, PROPS_RECORD_SCHEMA = "xxi.hd_props/1", "xxi.hd_prop/1", "xxi.hd_props_record/1"
KIT_NAME = re.compile(r"^[a-z0-9][a-z0-9_-]*$")

# The `anim` page is the effect sprite atlas (8 x 8 flip-books of 32 px, tables/blobs.json). World-texture
# dirs never supply it (the old 256 sets carry a stray anim.png): only `effects` makes it, frame by frame,
# at a whole multiple, and sync ships it as its own layer (mesh_builder.gd HD_ATLAS).
EXCLUDE_TEXTURES = {"anim"}
ATLAS, ATLAS_TILE, ATLAS_GRID = "anim", 32, 8

# What the converter reads from a game root (tools/inclib/convert.py: _find/locate calls + GAME_EXE).
BASELINE_ITEMS = ("Incubation.exe", "DATA", "Missions", "CHData", "WorldSet", "Video", "Graphics", "Libs",
                  "Waves", "music", "Briefing", "Install")

# The launcher's ORIGINAL mode: GOG's own Incubation.exe in a folder of its own (`original-runtime`).
# Every file is checked against GOG Galaxy's install record (galaxy-2.0.db, read-only) before it is copied.
RUNTIME = BUILD / "original_runtime"
RUNTIME_RECORD = BUILD / "original_runtime.json"
GOG_DB = Path(r"C:\ProgramData\GOG.com\Galaxy\storage\galaxy-2.0.db")
GOG_EXE = Path(r"C:\ProgramData\GOG.com\Galaxy\support\1207661123\1207661123\app\Incubation.exe")
GOG_EXE_SHA256 = "b07aa2478fbfaf252a585cff180d03b468d5141e0fdb5606bd09f0891024fcc9"
# Data the exe reads, relative to its working folder; WorldDesc\ is in its path table but not a converter input.
RUNTIME_DATA = ("DATA", "Missions", "CHData", "WorldSet", "Video", "Graphics", "Libs", "Waves", "music",
                "Briefing", "WorldDesc")
# GOG_EXE's `-directx` closure: static imports and LoadLibrary names that resolve in the game folder (ENG3D.DLL is
# Eng3d.dll). ENG3DFX.DLL is left out: it is the `-3dfx` path and needs a glide2x.dll wrapper.
RUNTIME_DLLS = ("NewToolsR.dll", "Eng3d.dll", "ENGWLIB.DLL", "MSVCRT.DLL", "msvcirt.dll")
# The installed Windows 10/11 patch (stock audio.dll hangs at start-up) and the Ogg libraries it imports.
PATCH_DLLS = {"audio.dll": "88e3333beda14ed61f1ca394c43f7413", "sound.dll": "88e3333beda14ed61f1ca394c43f7413"}
PATCH_DEPS = ("libvorbisfile-3.dll", "libvorbis-0.dll", "libogg-0.dll")
RUNTIME_WORK = ("Work/Options", "Work/Saves/Scenario", "Work/Saves/Pbm", "Work/Saves2")

GODOT_VERSION = "4.7.2-stable"
GODOT_URL = "https://github.com/godotengine/godot-builds/releases/download/{v}/{f}"
GODOT_ASSET = {"win32": "Godot_v{v}_win64.exe.zip", "linux": "Godot_v{v}_linux.x86_64.zip",
               "darwin": "Godot_v{v}_macos.universal.zip"}

sys.path.insert(0, str(REPO / "tools"))  # the remake's own parsers: one source of truth for names
from inclib import visn as rvisn  # noqa: E402
from inclib.convert import ROOT_PLATES  # noqa: E402


# --------------------------------------------------------------------------- helpers

def ci(root, *parts):
    """Case-insensitive path lookup (the shipped tree mixes cases); None when absent."""
    cur = Path(root)
    for part in parts:
        if not cur.is_dir():
            return None
        cur = next((e for e in sorted(cur.iterdir()) if e.name.lower() == part.lower()), None)
        if cur is None:
            return None
    return cur


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    if head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
        raise ValueError(f"not a PNG: {path}")
    return struct.unpack(">II", head[16:24])


def bmp_size(path):
    head = Path(path).read_bytes()[:26]
    if head[:2] != b"BM":
        raise ValueError(f"not a BMP: {path}")
    w, h = struct.unpack("<ii", head[18:26])
    return w, abs(h)


def wav_info(path):
    """(rate, bits, channels, frames) of a PCM wav; the cache's 8-bit waves are one byte over their RIFF size,
    which the `wave` module reads past."""
    with wave.open(str(path)) as w:
        return w.getframerate(), w.getsampwidth() * 8, w.getnchannels(), w.getnframes()


def same_length(new, old):
    """True when both infos last equally long to within one sample of the OLD (coarser) rate, and agree on
    channels. Integer arithmetic: |f_new/r_new - f_old/r_old| <= 1/r_old."""
    (rn, _, cn, fn), (ro, _, co, fo) = new, old
    return cn == co and abs(fn * ro - fo * rn) <= rn


def audio_target(group, name):
    """The cache-relative path a remastered file replaces, or None when the cache names it nothing."""
    low = name.lower()
    if group == "audio/briefing":
        m = BRIEFING_VOICE.match(low)
        if m:
            return f"audio/briefing/_c_{m.group(1)}.wav"
        return f"audio/briefing/{low}" if low == "extro.wav" else None
    return f"{group}/{low}" if low.endswith(".wav") else None


def rel(path):
    return Path(path).resolve().relative_to(GAME).as_posix()


def data_root():
    """Where original names and sizes are read from: the baseline if built, else the game with backups."""
    return BASELINE if BASELINE.is_dir() else GAME


def original(*parts):
    """An original game file: baseline, else backup_original/, else the (possibly modded) game file."""
    if BASELINE.is_dir():
        return ci(BASELINE, *parts)
    return ci(BACKUP, *parts) or ci(GAME, *parts)


def tex_dir(world):
    """The original texture folder of a set: World_X -> WorldSet/World_X/TEXTURES, video_D -> Video/D/Textures."""
    if world.startswith("video_"):
        return original("Video", world[len("video_"):], "Textures")
    return original("WorldSet", world, "TEXTURES")


def texture_names(world):
    """Entry names of the set's texture.din, in index order."""
    tex = tex_dir(world)
    din = tex and ci(tex, "texture.din")
    if din is None:
        raise SystemExit(f"no texture.din for {world}")
    return [e.name for e in rvisn.read_din_index(str(din))]


def world_sets():
    ws = ci(data_root(), "WorldSet")
    return sorted(p.name for p in ws.iterdir() if p.name.startswith("World_") and ci(p, "TEXTURES", "texture.din"))


def video_sets():
    """Cutscene texture sets under the cache's name (textures/video_<dir>, sequence_library.gd)."""
    v = ci(data_root(), "Video")
    return sorted(f"video_{p.name}" for p in v.iterdir() if p.is_dir() and ci(p, "Textures", "texture.din")) if v else []


def set_id(world):
    return world if world.startswith("video_") else world[len("World_"):]  # convert.py:234 -- World_A00 -> A00


KEY_RED_BLUE, KEY_GREEN = 8, 4  # mesh_builder.gd colour_key: RGB565 zero, i.e. r, b <= 8 and g <= 4


def key_mask(rgb):
    """Texels the remake's colour key makes holes (mesh_builder.gd colour_key), for an HxWx3 uint8 array."""
    return (rgb[..., 0] <= KEY_RED_BLUE) & (rgb[..., 1] <= KEY_GREEN) & (rgb[..., 2] <= KEY_RED_BLUE)


def is_pow2(n):
    return n > 0 and n & (n - 1) == 0


# --------------------------------------------------------------------------- fetch-godot

def required_godot_minor():
    text = (REPO / "godot" / "project.godot").read_text(encoding="utf-8")
    m = re.search(r'config/features=PackedStringArray\("(\d+\.\d+)"', text)
    return m.group(1) if m else None


def download(url, dst):
    with urllib.request.urlopen(url, timeout=60) as r, open(dst, "wb") as f:
        shutil.copyfileobj(r, f, 1 << 20)


def fetch_godot(version):
    need = required_godot_minor()
    if need and not version.startswith(need + "."):
        raise SystemExit(f"project.godot wants Godot {need}, refusing {version}")
    asset = GODOT_ASSET.get(sys.platform if sys.platform != "cygwin" else "win32", "").format(v=version)
    if not asset:
        raise SystemExit(f"no official Godot build for platform {sys.platform}")
    out = GODOT_DIR / version
    stamp = out / ".verified"
    if not stamp.exists():
        sums = urllib.request.urlopen(GODOT_URL.format(v=version, f="SHA512-SUMS.txt"), timeout=60).read().decode()
        want = next((line.split()[0] for line in sums.splitlines() if line.strip().endswith(asset)), None)
        if want is None:
            raise SystemExit(f"{asset} is not listed in the release's SHA512-SUMS.txt")
        GODOT_DIR.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=GODOT_DIR) as tmp:
            zpath = Path(tmp) / asset
            print(f"downloading {asset} ...", flush=True)
            download(GODOT_URL.format(v=version, f=asset), zpath)
            h = hashlib.sha512(zpath.read_bytes()).hexdigest()
            if h != want:
                raise SystemExit(f"SHA-512 mismatch for {asset}: got {h}, release says {want}")
            with zipfile.ZipFile(zpath) as z:
                z.extractall(Path(tmp) / "x")
            if out.exists():
                shutil.rmtree(out)
            shutil.move(str(Path(tmp) / "x"), out)
        stamp.write_text(json.dumps({"asset": asset, "sha512": want, "url": GODOT_URL.format(v=version, f=asset)},
                                    indent=1))
    exes = sorted(out.rglob("*console.exe")) or sorted(p for p in out.rglob("Godot*") if p.is_file())
    print(f"Godot {version} verified: {exes[0] if exes else out}")
    return exes[0] if exes else None


# --------------------------------------------------------------------------- baseline

def baseline():
    if BASELINE.exists():
        raise SystemExit(f"{BASELINE} already exists; delete it to rebuild")
    tmp = BASELINE.with_name(BASELINE.name + ".partial")
    if tmp.exists():
        shutil.rmtree(tmp)
    tmp.mkdir()
    for item in BASELINE_ITEMS:
        src = ci(GAME, item)
        if src is None:
            print(f"  (absent in this install: {item})")
            continue
        (shutil.copytree if src.is_dir() else shutil.copy2)(src, tmp / src.name)
    overlaid = []
    items = {i.lower() for i in BASELINE_ITEMS}
    for bak in sorted(p for p in BACKUP.rglob("*") if p.is_file()):
        parts = bak.relative_to(BACKUP).parts
        if parts[0].lower() not in items:  # e.g. goggame-*.info: launcher metadata, not game data
            print(f"  (not a baseline item, skipped: {'/'.join(parts)})")
            continue
        dst = ci(tmp, *parts)
        if dst is None:
            raise SystemExit(f"backup file has no counterpart in the game: {'/'.join(parts)}")
        shutil.copy2(bak, dst)
        if sha256(bak) != sha256(dst):
            raise SystemExit(f"overlay failed: {dst}")
        overlaid.append({"path": "/".join(parts), "sha256": sha256(bak)})
    tmp.rename(BASELINE)
    record = {"schema": "xxi.baseline/1", "built": now(), "game": str(GAME), "items": list(BASELINE_ITEMS),
              "exe_sha256": sha256(ci(BASELINE, "Incubation.exe")), "restored_from_backup": overlaid}
    (BUILD / "baseline_root.json").write_text(json.dumps(record, indent=1))
    print(f"baseline: {len(overlaid)} originals restored from backup_original -> {BASELINE}")


# --------------------------------------------------------------------------- original runtime

def md5(path):
    with open(path, "rb") as f:
        return hashlib.file_digest(f, "md5").hexdigest()


def gog_record():
    """installPath (lower, forward slashes) -> md5, as GOG Galaxy installed it; opened read-only."""
    if not GOG_DB.is_file():
        raise SystemExit(f"GOG Galaxy's install record is missing ({GOG_DB}): provenance cannot be verified")
    import sqlite3
    db = sqlite3.connect(f"file:{GOG_DB.as_posix()}?mode=ro&immutable=1", uri=True)
    try:
        return {p.replace("\\", "/").lower(): h for p, h in db.execute(
            "select installPath, hash from GameFiles where productId = 1207661123")}
    finally:
        db.close()


def runtime_sources(gog):
    """(runtime path, source file, origin) for every runtime file, each source verified; SystemExit otherwise."""
    out, problems = [], []

    def take(root, relpath, origin, want_md5):
        src = ci(root, *relpath.split("/"))
        if src is None or not src.is_file():
            problems.append(f"missing: {relpath} ({origin})")
        elif want_md5 is None:
            problems.append(f"not in GOG's install record: {relpath}")
        elif md5(src) != want_md5:
            problems.append(f"differs from {'the pinned patch' if origin == 'win11-patch' else 'GOG'}: {rel(src)}")
        else:  # the name as spelled on disk (GOG's record mixes cases)
            out.append(("/".join(src.relative_to(root).parts), src, origin))

    if not GOG_EXE.is_file() or sha256(GOG_EXE) != GOG_EXE_SHA256:
        problems.append(f"GOG's Incubation.exe missing or not sha256 {GOG_EXE_SHA256}: {GOG_EXE}")
    else:
        out.append(("Incubation.exe", GOG_EXE, "gog-support"))
    tops = {t.lower() for t in RUNTIME_DATA}
    for path, want in sorted(gog.items()):
        top = path.split("/")[0]
        if "/" not in path or top not in tops:
            continue
        # The converter's inputs come from baseline_root (the mod overwrote some in the game); WorldDesc is not one.
        root, origin = (GAME, "game") if top == "worlddesc" else (BASELINE, "baseline_root")
        take(root, path, origin, want)
    for name in RUNTIME_DLLS + PATCH_DEPS:
        take(GAME, name, "game", gog.get(name.lower()))
    for name, want in PATCH_DLLS.items():
        take(GAME, name, "win11-patch", want)
    if problems:
        raise SystemExit("original runtime NOT built:\n  " + "\n  ".join(problems))
    return out


def original_runtime():
    """GOG's Incubation.exe, the pristine data and its DLLs, copied into RUNTIME with an empty Work/."""
    if RUNTIME.exists():
        raise SystemExit(f"{RUNTIME} already exists; its Work/ holds ORIGINAL's saves -- delete it to rebuild")
    if not BASELINE.is_dir():
        raise SystemExit("run `baseline` first")
    sources = runtime_sources(gog_record())
    patch_before = {n: sha256(ci(GAME, n)) for n in PATCH_DLLS}
    tmp = RUNTIME.with_name(RUNTIME.name + ".partial")
    if tmp.exists():
        shutil.rmtree(tmp)
    files = []
    for relpath, src, origin in sources:
        dst = tmp / relpath
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dst)  # a copy, never a link: nothing written here can reach the source
        digest = sha256(dst)
        if digest != sha256(src):
            raise SystemExit(f"copy differs from its source: {relpath}")
        files.append({"path": relpath, "sha256": digest, "size": dst.stat().st_size, "origin": origin})
    for d in RUNTIME_WORK:
        (tmp / d).mkdir(parents=True, exist_ok=True)
    patch_after = {n: sha256(ci(GAME, n)) for n in PATCH_DLLS}
    if patch_after != patch_before:
        raise SystemExit("the installed patch DLLs changed while copying")
    tmp.rename(RUNTIME)
    record = {"schema": "xxi.original_runtime/1", "built": now(), "runtime": RUNTIME.name,
              "exe": {"source": str(GOG_EXE), "sha256": GOG_EXE_SHA256},
              "launch": ["-english", "-directx"], "compat_layer": "DWM8And16BitMitigation",
              "patch_dlls_installed": patch_before, "files": files}
    RUNTIME_RECORD.write_text(json.dumps(record, indent=1))
    print(f"original runtime: {len(files)} files -> {RUNTIME} (record {RUNTIME_RECORD.name})")


# --------------------------------------------------------------------------- convert

def convert():
    if not BASELINE.is_dir():
        raise SystemExit("run `baseline` first")
    if (CACHE / "manifest.json").exists():
        raise SystemExit(f"a cache already exists at {CACHE}; it is never modified here")
    # The Makefile's DATA_ARGS + `--bundle $(DATA_DIR)` (Makefile:157, 205).
    cmd = [sys.executable, str(REPO / "tools" / "remake_convert.py"), str(BASELINE),
           "--campaign-maps", "--instant-action-maps", "--bundle", str(CACHE.parent)]
    if ci(BASELINE, "Install", "Title.bmp") is None:
        # The Galaxy build ships no Install/ (its own file list says so); the
        # converter records the declaration. Anything else is a damaged install.
        files = ci(GAME, "goggame-galaxyFileList.ini")
        listed = files is not None and re.search(r"(?im)^F\d+=install\\", files.read_text(errors="replace"))
        if files is None or listed:
            raise SystemExit("Install/Title.bmp is missing but GOG's file list does not explain it; "
                             "verify the game files in GOG Galaxy")
        cmd += ["--absent-plate", "wilderness_title"]
    print(" ".join(cmd), flush=True)
    subprocess.run(cmd, cwd=REPO, check=True)


# --------------------------------------------------------------------------- regen (true 1024x1024)

def all_pages():
    """SET/name of every page the remake cache holds (its index, not texture.din: some din names have no page)."""
    out = []
    for world in world_sets() + video_sets():
        sid = set_id(world)
        index = json.loads((CACHE / "textures" / sid / "index.json").read_text())
        out += [f"{sid}/{t['name']}" for t in index["textures"] if t["name"] not in EXCLUDE_TEXTURES]
    return out


def regen(targets, force=False, tile=0):
    """Two passes: pages byte-identical to one already upscaled are copied first (no model needed), then the
    rest are upscaled -- so a failing upscale (e.g. the DAT model out of memory) never holds up the copies."""
    import numpy as np
    from PIL import Image
    record_path = TEXTURES_1024 / "regen_record.json"
    record = json.loads(record_path.read_text()) if record_path.exists() else {}
    upscale, done = None, set()
    for upscaling in (False, True):
        for target in targets:
            if target in done:
                continue
            sid, name = target.replace("World_", "").split("/")
            world = sid if sid.startswith("video_") else f"World_{sid}"
            tex = tex_dir(world)
            entry = next((e for e in rvisn.read_din_index(str(ci(tex, "texture.din"))) if e.name == name), None)
            if entry is None or name in EXCLUDE_TEXTURES:
                raise SystemExit(f"{target}: not a texture of {world}" if entry is None else f"{target}: excluded")
            dst = TEXTURES_1024 / world / f"{name}.png"
            if dst.exists() and not force:
                done.add(target)
                continue
            data = ci(tex, "texture.lib").read_bytes()[entry.offset:entry.offset + entry.size]
            digest = hashlib.sha256(data).hexdigest()
            # the sets share many pages byte for byte (soldiers, weapons, crates): one upscale serves them all
            twin = next((k for k, v in record.items() if v["record_sha256"] == digest and "copied_from" not in v
                         and k != f"{world}/{name}.png" and (TEXTURES_1024 / k).exists()), None)
            if twin:
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(TEXTURES_1024 / twin, dst)
                record[f"{world}/{name}.png"] = {**record[twin], "din_index": entry.index, "copied_from": twin,
                                                 "source": rel(ci(tex, "texture.lib")), "made": now()}
                record_path.write_text(json.dumps(record, indent=1, sort_keys=True))
                print(f"{target}: identical to {twin}, copied", flush=True)
                done.add(target)
                continue
            if not upscaling:
                continue
            if upscale is None:
                sys.path.insert(1, str(BUILD))
                import textures  # the mod's own model loader (safetensors only), same model as the 256 set
                upscale = textures._upscaler("ultrasharpv2")
            img = rvisn.decode_record(data, exact=True)  # the exact page the remake cache holds
            orig = Image.frombytes("RGB", (img.width, img.height), img.exact)
            # tile: overlapping tiles (32 px margin) for low-memory hosts; vs whole-page mean |diff| 0.33/255
            ai = np.asarray(upscale(orig, T=tile) if tile else upscale(orig)).copy()
            k = ai.shape[0] // img.height
            o = np.asarray(orig)
            # colour-key holes keep their exact shape (the original texel repeated k x k) and the upscale opens
            # no new ones. Only the key itself is pinned: pinning dark or most-frequent colours too left up to
            # 76% of a full-bleed hall page as 4x4 blocks.
            big_key = np.repeat(np.repeat(key_mask(o), k, 0), k, 1)
            ai[big_key] = np.repeat(np.repeat(o, k, 0), k, 1)[big_key]
            ai[key_mask(ai) & ~big_key, 1] = KEY_GREEN + 1
            dst.parent.mkdir(parents=True, exist_ok=True)
            Image.fromarray(ai).save(dst)
            record[f"{world}/{name}.png"] = {"source": rel(ci(tex, "texture.lib")), "din_index": entry.index,
                                             "record_sha256": digest,
                                             "model": "4x-UltraSharpV2.safetensors", "scale": k, "made": now(),
                                             **({"tile": tile} if tile else {})}
            record_path.write_text(json.dumps(record, indent=1, sort_keys=True))
            print(f"{target}: {img.width}x{img.height} -> {ai.shape[1]}x{ai.shape[0]}", flush=True)
            done.add(target)


# --------------------------------------------------------------------------- effects (the anim atlas)

def effects(rows, force=False):
    """The anim atlas at 4x, one 32 px frame at a time so no frame bleeds into its neighbour; frames keep their
    exact cells. Rows not in `rows` are the original texels repeated 4x4 (vanilla look). Additive blending makes
    black transparent, so the upscale is clamped to the original's 3x3 local maximum per channel (no new glow
    or haze; black stays black). The page is byte-identical in all nine sets: made once, written to each."""
    import numpy as np
    from PIL import Image
    record_path = EFFECTS / "effects_record.json"
    record = json.loads(record_path.read_text()) if record_path.exists() else {}
    pages = {}
    for world in world_sets():
        tex = original("WorldSet", world, "TEXTURES")
        entry = next(e for e in rvisn.read_din_index(str(ci(tex, "texture.din"))) if e.name == ATLAS)
        pages[world] = (tex, entry, ci(tex, "texture.lib").read_bytes()[entry.offset:entry.offset + entry.size])
    data = {d for _, _, d in pages.values()}
    if len(data) != 1:
        raise SystemExit("anim differs between world sets; effects makes one page for all")
    data = data.pop()
    img = rvisn.decode_record(data, exact=True)
    o = np.asarray(Image.frombytes("RGB", (img.width, img.height), img.exact))
    if o.shape != (ATLAS_TILE * ATLAS_GRID,) * 2 + (3,):
        raise SystemExit(f"anim is {img.width}x{img.height}, expected {ATLAS_TILE * ATLAS_GRID} square")
    k, t, pad = 4, ATLAS_TILE, 8

    def big(a):
        return np.repeat(np.repeat(a, k, 0), k, 1)

    hd = big(o).copy()
    upscale = None
    for r in rows:
        for c in range(ATLAS_GRID):
            cell = o[r * t:(r + 1) * t, c * t:(c + 1) * t]
            if cell.max() == 0:
                continue
            if upscale is None:
                sys.path.insert(1, str(BUILD))
                import textures  # the mod's own model loader, the model the world pages use
                upscale = textures._upscaler("ultrasharpv2")
            ai = np.asarray(upscale(Image.fromarray(np.pad(cell, ((pad, pad), (pad, pad), (0, 0)), "reflect"))))
            # half model, half Lanczos: the model alone outlines a smoke puff with a hard cel rim and a faint
            # crosshatch (toy-like); the blend keeps its detail with the soft edge of the original
            soft = np.asarray(Image.fromarray(cell).resize((t * k, t * k), Image.LANCZOS), np.float32)
            ai = ai[pad * k:(pad + t) * k, pad * k:(pad + t) * k] * 0.5 + soft * 0.5
            ai = np.rint(ai).astype(np.int16)
            p = np.pad(cell, ((1, 1), (1, 1), (0, 0)), "edge")
            ceiling = np.max([p[y:y + t, x:x + t] for y in range(3) for x in range(3)], 0)
            hd[r * t * k:(r + 1) * t * k, c * t * k:(c + 1) * t * k] = np.clip(ai, 0, big(ceiling))
    digest = hashlib.sha256(data).hexdigest()
    for world, (tex, entry, _) in pages.items():
        dst = EFFECTS / world / f"{ATLAS}.png"
        if dst.exists() and not force:
            raise SystemExit(f"{dst} exists; --force to remake")
        dst.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(hd).save(dst)
        record[f"{world}/{ATLAS}.png"] = {"source": rel(ci(tex, "texture.lib")), "din_index": entry.index,
                                          "record_sha256": digest, "model": "4x-UltraSharpV2.safetensors",
                                          "scale": k, "rows_upscaled": sorted(rows), "per_frame_pad": pad,
                                          "blend": "0.5 model + 0.5 Lanczos", "clamp": "3x3 local max of the original", "made": now()}
    record_path.write_text(json.dumps(record, indent=1, sort_keys=True))
    print(f"effects: rows {sorted(rows)} upscaled, {len(pages)} sets -> {EFFECTS}")


# --------------------------------------------------------------------------- sprites (the ui/ libraries)

def ui_sprites():
    """lib/NNN of every interface sprite the remake cache holds (art/index.json libraries, files only)."""
    index = json.loads((CACHE / "art" / "index.json").read_text())
    return [f"{lib['name']}/{s['file'][:-4]}" for lib in index["libraries"] for s in lib["sprites"] if s["file"]]


def sprite_hd(rgba, upscale, k=4, pad=8, model_weight=0.65):
    """One sprite (HxWx4 uint8, alpha 0/255) at k x. Transparent texels take their nearest opaque colour first,
    so no key colour bleeds into the edge; the alpha is the Lanczos-enlarged mask cut at half (still 0/255,
    smoother staircases, same footprint to within one original texel). RGB is model_weight model + the rest
    Lanczos; flat-black areas (3x3 black in the original: item backdrops, panel voids) stay exactly black."""
    import numpy as np
    from PIL import Image
    from scipy import ndimage
    h, w = rgba.shape[:2]
    rgb, alpha = rgba[..., :3].copy(), rgba[..., 3]
    opaque = alpha >= 128
    if not opaque.any():
        return np.repeat(np.repeat(rgba, k, 0), k, 1)
    if not opaque.all():
        _, (iy, ix) = ndimage.distance_transform_edt(~opaque, return_indices=True)
        rgb = rgb[iy, ix]
    mode = "reflect" if min(h, w) > pad else "edge"
    ai = np.asarray(upscale(Image.fromarray(np.pad(rgb, ((pad, pad), (pad, pad), (0, 0)), mode))), np.float32)
    ai = ai[pad * k:(pad + h) * k, pad * k:(pad + w) * k]
    soft = np.asarray(Image.fromarray(rgb).resize((w * k, h * k), Image.LANCZOS), np.float32)
    out = np.clip(np.rint(ai * model_weight + soft * (1 - model_weight)), 0, 255).astype(np.uint8)
    black = ndimage.maximum_filter(rgb.max(2), size=3, mode="nearest") == 0
    out[np.repeat(np.repeat(black, k, 0), k, 1)] = 0
    if opaque.all():
        a = np.full((h * k, w * k), 255, np.uint8)
    else:
        a = np.asarray(Image.fromarray(np.where(opaque, 255, 0).astype(np.uint8)).resize((w * k, h * k),
                                                                                        Image.LANCZOS))
        a = np.where(a >= 128, 255, 0).astype(np.uint8)
    return np.dstack([out, a])


def sprites(targets, force=False):
    """Interface sprites at 4x, one at a time, from the cache's exact decode (ui/<lib>/NNN.png, the palette
    liblib resolved) -> hd_sprites/ui/<lib>/NNN.png + sprites_record.json. Byte-identical sprites share one
    upscale."""
    import numpy as np
    from PIL import Image
    record_path = SPRITES / "sprites_record.json"
    record = json.loads(record_path.read_text()) if record_path.exists() else {}
    upscale, made = None, {}
    for i, target in enumerate(targets):
        lib, stem = target.split("/")
        src = CACHE / "ui" / lib / f"{stem}.png"
        if not src.exists():
            raise SystemExit(f"{target}: no such sprite in the cache")
        key = f"ui/{lib}/{stem}.png"
        dst = SPRITES / key
        if max(png_size(src)) < SPRITE_MIN_SIDE:
            if dst.exists():  # made before the floor existed
                dst.unlink()
                record.pop(key, None)
            continue
        if dst.exists() and not force:
            continue
        digest = sha256(src)
        dst.parent.mkdir(parents=True, exist_ok=True)
        lib_file = ci(data_root(), "Libs", f"{lib}.LIB") or ci(data_root(), "Libs", "Items", f"{lib}.LIB")
        base = {"source": rel(src), "source_sha256": digest, "library": rel(lib_file) if lib_file else None}
        if digest in made:
            shutil.copyfile(SPRITES / made[digest], dst)
            record[key] = {**record[made[digest]], **base, "copied_from": made[digest], "made": now()}
        else:
            if upscale is None:
                sys.path.insert(1, str(BUILD))
                import textures  # the mod's own model loader, the model the world pages use
                upscale = textures._upscaler("ultrasharpv2")
            hd = sprite_hd(np.asarray(Image.open(src).convert("RGBA")), upscale)
            Image.fromarray(hd).save(dst)
            record[key] = {**base, "model": "4x-UltraSharpV2.safetensors", "scale": 4, "per_sprite_pad": 8,
                           "blend": "0.65 model + 0.35 Lanczos", "alpha": "Lanczos mask cut at 128",
                           "pinned": "3x3 black of the original", "made": now()}
            made[digest] = key
        if i % 25 == 0 or i == len(targets) - 1:
            record_path.write_text(json.dumps(record, indent=1, sort_keys=True))
            print(f"sprites: {i + 1}/{len(targets)} {target}", flush=True)
    record_path.write_text(json.dumps(record, indent=1, sort_keys=True))


def plan_ui(errors):
    plan = []
    for png in sorted(SPRITES.glob("ui/*/*.png")):
        path = png.relative_to(SPRITES).as_posix()
        native = CACHE / path
        if not native.exists():
            errors.append(f"ui: {path} matches no cache sprite")
            continue
        (w, h), (nw, nh) = png_size(png), png_size(native)
        if w % nw or h % nh or w // nw != h // nh:
            errors.append(f"ui: {path} is {w}x{h}, not a whole multiple of the cache's {nw}x{nh}")
            continue
        plan.append({"path": path, "layer": "ui", "src": png, "width": w, "height": h, "native": [nw, nh]})
    return plan


def plan_effects(errors):
    plan = []
    n = ATLAS_TILE * ATLAS_GRID
    for world in world_sets():
        png = EFFECTS / world / f"{ATLAS}.png"
        if not png.exists():
            continue
        w, h = png_size(png)
        if w != h or w % n:
            errors.append(f"effects: {world}/{ATLAS}.png is {w}x{h}, need a square whole multiple of {n}")
            continue
        plan.append({"path": f"textures/{set_id(world)}/{ATLAS}.png", "layer": "effects", "src": png,
                     "width": w, "height": h, "native": [n, n]})
    return plan


# --------------------------------------------------------------------------- sync / check

def plan_textures(src_dirs, errors, warnings):
    """src_dirs: World_*/<name>.png trees; per page the first directory holding it wins."""
    plan = []
    for world in world_sets() + video_sets():
        names = texture_names(world)
        pngs = {}
        for d in reversed(src_dirs):
            pngs.update({p.stem: p for p in (d / world).glob("*.png")})
        if not pngs:
            warnings.append(f"textures: {world} missing in {', '.join(d.name for d in src_dirs)}, all vanilla")
            continue
        for extra in sorted(set(pngs) - set(names)):
            errors.append(f"textures: {world}/{extra}.png matches no texture.din entry")
        missing = [n for n in names if n not in pngs and n not in EXCLUDE_TEXTURES]
        if missing:
            warnings.append(f"textures: {world} has no override for {len(missing)} page(s), vanilla used")
        for name in names:
            if name in EXCLUDE_TEXTURES or name not in pngs:
                continue
            w, h = png_size(pngs[name])
            if w != h or not is_pow2(w) or w < 256:
                errors.append(f"textures: {world}/{name}.png is {w}x{h}, need square power of two >= 256")
                continue
            plan.append({"path": f"textures/{set_id(world)}/{name}.png", "layer": "textures", "src": pngs[name],
                         "width": w, "height": h, "native": [256, 256]})
    return plan


def art_sources(art_dirs):
    """{(layer, cache name): (source png, original bmp)} -- first art directory holding a file wins."""
    graphics = ci(data_root(), "Graphics")
    wanted = {}
    for bmp in sorted((ci(graphics, "GUI") or graphics).glob("*")):
        if bmp.suffix.lower() == ".bmp":
            wanted[("plates", bmp.stem.lower())] = f"GUI/{bmp.name}"
    for stem in ROOT_PLATES:
        bmp = ci(graphics, f"{stem}.bmp")
        if bmp:
            wanted[("plates", stem.lower())] = bmp.name
    for bmp in sorted((ci(graphics, "Briefing") or graphics).glob("*")):
        if bmp.suffix.lower() == ".bmp":
            wanted[("briefing", bmp.stem.lower())] = f"Briefing/{bmp.name}"
    found = {}
    for key, bmp_rel in wanted.items():
        for d in art_dirs:
            png = ci(d, *f"{bmp_rel}.png".split("/"))  # mod layout: <Graphics rel path>.png
            if png:
                found[key] = (png, original("Graphics", *bmp_rel.split("/")))
                break
    return found


def plan_art(art_dirs, layers, errors):
    plan = []
    for (layer, name), (png, bmp) in sorted(art_sources(art_dirs).items()):
        if layer not in layers:
            continue
        w, h = png_size(png)
        nw, nh = bmp_size(bmp)
        if w % nw or h % nh or w // nw != h // nh:
            errors.append(f"{layer}: {png.name} is {w}x{h}, not an integer multiple of the original {nw}x{nh}")
            continue
        plan.append({"path": f"art/{layer}/{name}.png", "layer": layer, "src": png, "width": w, "height": h,
                     "native": [nw, nh]})
    return plan


def plan_audio(errors, skipped, cache=None):
    """Remastered sounds -> cache names. A file the cache has no counterpart for, or whose length or channel
    count differs from the cache's wave, is skipped and listed in *skipped* (never shipped)."""
    cache = cache or CACHE
    plan = []
    for folder, group in AUDIO_SETS:
        if not (BUILD / folder).is_dir():  # an empty plan would delete the shipped audio as stale
            errors.append(f"audio: the source folder {BUILD / folder} is missing (run audio_xxi.py first)")
            continue
        for src in sorted((BUILD / folder).glob("*")):
            if src.suffix.lower() != ".wav":
                continue
            target = audio_target(group, src.name)
            if target is None:
                skipped.append({"name": src.name, "reason": "no cache wave of that name pattern"})
                continue
            native = cache / target
            if not native.is_file():
                skipped.append({"name": src.name, "reason": f"the cache has no {target}"})
                continue
            try:
                info, old = wav_info(src), wav_info(native)
            except (wave.Error, EOFError) as e:
                errors.append(f"audio: {src.name} does not open as PCM wav ({e})")
                continue
            if info[:2] != (AUDIO_RATE, AUDIO_BITS):
                skipped.append({"name": src.name, "reason": f"{info[0]} Hz {info[1]}-bit, not {AUDIO_RATE} Hz {AUDIO_BITS}-bit"})
                continue
            if not same_length(info, old):
                skipped.append({"name": src.name, "reason": f"lasts {info[3] / info[0]:.4f} s, the cache's {old[3] / old[0]:.4f} s"})
                continue
            plan.append({"path": target, "layer": "audio", "src": src, "rate": info[0], "bits": info[1],
                         "channels": info[2], "frames": info[3], "native": [old[0], old[3]]})
    return plan


def carry_over(before, layers, hd):
    """(entries, missing): the manifest entries of the layers this run does not cover, all kept (a file that
    is gone from *hd* stays listed so `check` reports it), and the paths of those that are gone."""
    kept = [f for f in before["files"] if f["layer"] not in layers]
    return kept, [f["path"] for f in kept if not (hd / f["path"]).exists()]


def load_manifest(hd=HD):
    p = hd / MANIFEST
    return json.loads(p.read_text()) if p.exists() else {"files": []}


def sync(texture_dirs, art_dirs, layers, dry_run):
    errors, warnings = [], []
    plan = plan_textures(texture_dirs, errors, warnings) if "textures" in layers else []
    plan += plan_effects(errors) if "effects" in layers else []
    plan += plan_art(art_dirs, layers, errors) if layers & {"plates", "briefing"} else []
    plan += plan_ui(errors) if "ui" in layers else []
    skipped = []
    plan += plan_audio(errors, skipped) if "audio" in layers else []
    for w in warnings:
        print("warning:", w)
    if errors:
        print("\n".join("error: " + e for e in errors))
        raise SystemExit(f"{len(errors)} mismatched asset(s); nothing written")
    by_layer = {layer: sum(1 for p in plan if p["layer"] == layer) for layer in LAYERS}
    print(f"plan: {by_layer}")
    for k in skipped:
        print(f"audio skipped: {k['name']}: {k['reason']}")
    if dry_run:
        return
    # Only the layers this run covers are replaced: another layer's files and entries stay as they were.
    before = load_manifest(HD)
    old = {f["path"] for f in before["files"] if f["layer"] in layers}
    kept, missing = carry_over(before, layers, HD)
    for path in missing:
        print(f"warning: {path} is listed for a layer this run leaves alone, but the file is missing (`check` reports it)")
    files, copied = [], 0
    for item in plan:
        dst = HD / item["path"]
        digest = sha256(item["src"])
        if not (dst.exists() and sha256(dst) == digest):
            dst.parent.mkdir(parents=True, exist_ok=True)
            tmp = dst.with_suffix(".tmp")
            shutil.copyfile(item["src"], tmp)
            os.replace(tmp, dst)
            copied += 1
        if item["layer"] == "audio":
            files.append({"path": item["path"], "layer": "audio", "source": rel(item["src"]), "generator": AUDIO_GENERATOR,
                          "sha256": digest, "rate": item["rate"], "bits": item["bits"], "channels": item["channels"],
                          "frames": item["frames"], "native": item["native"]})
            continue
        files.append({"path": item["path"], "layer": item["layer"], "source": rel(item["src"]),
                      "sha256": digest, "width": item["width"], "height": item["height"], "native": item["native"]})
    stale = sorted(old - {f["path"] for f in files})
    for path in stale:  # only files an earlier sync wrote; unknown files are left for `check` to report
        (HD / path).unlink(missing_ok=True)
    manifest = {"schema": SCHEMA, "generated": now(), "layers": sorted(layers | {f["layer"] for f in kept}),
                "excluded": sorted(EXCLUDE_TEXTURES), "files": sorted(files + kept, key=lambda f: f["path"])}
    if "audio" in layers:
        manifest["audio_skipped"] = skipped
        record = {"schema": AUDIO_SCHEMA, "generator": AUDIO_GENERATOR, "files": [
            {k: f[k] for k in ("path", "source", "sha256", "native")} for f in files if f["layer"] == "audio"],
            "skipped": skipped}
        (HD / AUDIO_RECORD).parent.mkdir(parents=True, exist_ok=True)
        (HD / AUDIO_RECORD).write_text(json.dumps(record, indent=1))
    elif "audio_skipped" in before:
        manifest["audio_skipped"] = before["audio_skipped"]
    (HD / MANIFEST).write_text(json.dumps(manifest, indent=1))
    print(f"sync: {copied} copied, {len(files) - copied} unchanged, {len(stale)} stale removed -> {HD}")


def check_audio_file(hd, f, cache):
    """One audio override against its manifest entry and the cache's wave it replaces."""
    problems, p = [], hd / f["path"]
    try:
        info = wav_info(p)
    except (wave.Error, EOFError) as e:
        return [f"not a PCM wav: {f['path']} ({e})"]
    if list(info) != [f["rate"], f["bits"], f["channels"], f["frames"]]:
        problems.append(f"format differs from manifest: {f['path']}")
    if info[:2] != (AUDIO_RATE, AUDIO_BITS):
        problems.append(f"not {AUDIO_RATE} Hz {AUDIO_BITS}-bit: {f['path']}")
    native = Path(cache) / f["path"]
    if not native.is_file():
        problems.append(f"the cache has no wave to replace: {f['path']}")
    else:
        try:
            old = wav_info(native)
        except (wave.Error, EOFError) as e:
            problems.append(f"the cache's wave does not open as PCM wav: {f['path']} ({e})")
        else:
            if not same_length(info, old):
                problems.append(f"lasts differently from the cache's wave: {f['path']}")
    return problems


def check(hd=HD, cache=None):
    manifest = load_manifest(hd)
    problems, listed = [], set()
    names = {set_id(w): set(texture_names(w)) for w in world_sets() + video_sets()}
    for f in manifest["files"]:
        listed.add(f["path"])
        p = hd / f["path"]
        if not p.exists():
            problems.append(f"missing: {f['path']}")
            continue
        if sha256(p) != f["sha256"]:
            problems.append(f"changed since sync: {f['path']}")
        if f["layer"] == "audio":
            problems += check_audio_file(hd, f, cache or CACHE)
            continue
        if list(png_size(p)) != [f["width"], f["height"]]:
            problems.append(f"size differs from manifest: {f['path']}")
        if f["layer"] == "textures":
            _, sid, file = f["path"].split("/")
            stem = file[:-4]
            if stem in EXCLUDE_TEXTURES or stem not in names.get(sid, ()):
                problems.append(f"not an overridable texture: {f['path']}")
        if f["layer"] == "effects" and (not f["path"].endswith(f"/{ATLAS}.png") or f["width"] % f["native"][0]):
            problems.append(f"not the effect atlas at a whole multiple: {f['path']}")
    for p in sorted(hd.rglob("*.png")) if hd.is_dir() else []:
        rp = p.relative_to(hd).as_posix()
        if rp not in listed and not (rp.startswith(PROPS_DIR + "/") and (hd / PROPS_DIR / PROPS_RECORD).exists()):
            # (props/ is checked against its own record, once it has one)
            problems.append(f"unknown file (not in manifest): {rp}")
    for p in sorted((hd / "audio").rglob("*")) if (hd / "audio").is_dir() else []:
        rp = p.relative_to(hd).as_posix()
        if p.is_file() and rp not in listed and rp != AUDIO_RECORD:
            problems.append(f"unknown file (not in manifest): {rp}")
    props = check_props(hd, cache) if hd.is_dir() else None
    if props is not None:
        problems += props[0]
    suffix = f", {props[1]} prop kit(s) with {props[2]} placement row(s)" if props is not None else ""
    print("\n".join(problems) or f"check: {len(listed)} override(s) OK{suffix}")
    return not problems


# --------------------------------------------------------------------------- props (sprint 179)

def _props_tools():
    """The placement rules and the GLB limits (xxi_props_place.py, check_prop_glb.py), loaded on use only."""
    sys.path.insert(0, str(BUILD))
    try:
        import xxi_props_place
    finally:
        sys.path.remove(str(BUILD))
    return xxi_props_place


def _safe_rel(text):
    parts = str(text).split("/")
    return (bool(text) and "\\" not in text and ":" not in text and not text.startswith("/") and ".." not in parts
            and "" not in parts)


def kit_dirs(src):
    return [d for d in sorted(Path(src).iterdir()) if d.is_dir()] if Path(src).is_dir() else []


def plan_props(src, errors, cache=None):
    """Validate every kit under `src` and merge their rows: {"copy": [(abs src, "props/<rel>")], "placements": doc, "kits": n}.
    Nothing when `src` holds no kit folder."""
    place = _props_tools()
    kits = kit_dirs(src)
    if not kits:
        return None
    copy, merged, rows_total = [], {}, 0
    for kd in kits:
        kit = kd.name
        if not KIT_NAME.match(kit):
            errors.append(f"props/{kit}: the kit folder name must be lowercase letters, digits, _ and -")
            continue
        glbs = sorted(p for p in kd.rglob("*") if p.is_file() and p.suffix.lower() == ".glb")
        if not glbs:
            errors.append(f"props/{kit}: no .glb file")
        for g in glbs:
            relname = g.relative_to(kd).as_posix()
            if g.suffix != ".glb" or not _safe_rel(relname):
                errors.append(f"props/{kit}/{relname}: the file must be a relative lowercase-extension .glb path")
                continue
            try:
                _, why = place.check_prop_glb.inspect(str(g), "hero", 0, ())
            except (ValueError, KeyError, IndexError, TypeError, OSError, struct.error) as e:
                why = [f"unreadable GLB ({e})"]
            for w in why:
                errors.append(f"props/{kit}/{relname}: refused by the engine rules: {w}")
            copy.append((g, f"{PROPS_DIR}/{kit}/{relname}"))
        sj = kd / "source.json"
        try:
            rec = json.loads(sj.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            errors.append(f"props/{kit}: source.json is missing or is not JSON")
            rec = None
        if rec is not None:
            if not isinstance(rec, dict) or rec.get("schema") != PROP_SOURCE_SCHEMA or rec.get("kit") != kit:
                errors.append(f"props/{kit}: source.json must be schema {PROP_SOURCE_SCHEMA} with kit \"{kit}\"")
            else:
                for key in ("made", "licence"):
                    if not isinstance(rec.get(key), str) or not rec[key].strip():
                        errors.append(f"props/{kit}: source.json needs a text \"{key}\"")
                if not isinstance(rec.get("inputs"), list):
                    errors.append(f"props/{kit}: source.json needs an \"inputs\" list (empty for original work)")
                if "sha256" in rec and (not isinstance(rec["sha256"], str) or rec["sha256"] not in {sha256(g) for g in glbs}):
                    errors.append(f"props/{kit}: source.json sha256 matches none of the kit's .glb files")
            copy.append((sj, f"{PROPS_DIR}/{kit}/source.json"))
        pf = kd / f"placements_{kit}.json"
        if pf.exists():
            try:
                doc = json.loads(pf.read_text(encoding="utf-8"))
                missions = doc["missions"]
                assert doc["schema"] == PROPS_SCHEMA and isinstance(missions, dict)
            except (OSError, ValueError, KeyError, TypeError, AssertionError):
                errors.append(f"props/{kit}: {pf.name} is not a {PROPS_SCHEMA} file with a missions object")
                continue
            have = {rel for _, rel in copy}
            for mission, rows in sorted(missions.items()):
                if not isinstance(rows, list) or not all(isinstance(r, dict) for r in rows):
                    errors.append(f"props/{kit}: {pf.name} {mission} is not a list of rows")
                    continue
                for i, row in enumerate(rows):
                    f = row.get("file")
                    if not isinstance(f, str) or not _safe_rel(f) or not f.startswith(kit + "/") \
                            or f"{PROPS_DIR}/{f}" not in have:
                        errors.append(f"props/{kit}: {pf.name} {mission} row {i}: file {f!r} is not a .glb of this kit "
                                      f"written as {kit}/<path>")
                        continue
                    merged.setdefault(mission, []).append(row)
                    rows_total += 1
    # the merged rows are held to the placement rules of the real map (never a walkable cell, units, triggers, limits)
    if merged and not errors:
        cache = cache or place.CACHE
        for mission, rows in sorted(merged.items()):
            try:
                level = place.load_level(mission, cache)
            except SystemExit as e:
                errors.append(f"props: {e}")
                continue
            errors.extend(place.check_rows(level, rows, src))
    doc = {"schema": PROPS_SCHEMA, "missions": {m: merged[m] for m in sorted(merged)}}
    return {"copy": copy, "placements": doc, "kits": len(kits), "rows": rows_total}


def guard_props_out(out):
    """`props` writes only into a folder of the build tree (godot_hd/, a scratch folder), never into the game, its
    pristine copies or the remake cache."""
    target = Path(out).resolve()
    for forbidden in (BASELINE, BACKUP, CACHE, REPO, RUNTIME):
        if target == forbidden.resolve() or forbidden.resolve() in target.parents:
            raise SystemExit(f"props: --out {out} is inside {forbidden.name}; refused")
    inside = target == GAME.resolve() or GAME.resolve() in target.parents
    allowed = [HD.resolve(), (BUILD / "qa").resolve()]  # the override folder itself, or a scratch folder under qa/
    if inside and not any(target == r or r in target.parents for r in allowed):
        raise SystemExit(f"props: --out {out} is inside the game folder but not under godot_hd/ or XXI_Century_Mod_Build/qa/; refused")


def sync_props(src, out, dry_run=False, cache=None):
    errors = []
    plan = plan_props(src, errors, cache)
    if plan is None:
        print(f"props: no kit folder under {src}; nothing to do")
        return
    if errors:
        print("\n".join("error: " + e for e in errors))
        raise SystemExit(f"{len(errors)} problem(s) in the prop kits; nothing written")
    print(f"props plan: {plan['kits']} kit(s), {len(plan['copy'])} file(s), {plan['rows']} placement row(s) on "
          f"{len(plan['placements']['missions'])} mission(s)")
    pdir = Path(out) / PROPS_DIR
    guard_props_out(Path(out))
    old = set()
    if (pdir / PROPS_RECORD).exists():
        try:
            old = {f["path"] for f in json.loads((pdir / PROPS_RECORD).read_text(encoding="utf-8"))["files"]
                   if isinstance(f.get("path"), str) and _safe_rel(f["path"]) and "/" in f["path"]}
        except (ValueError, KeyError, TypeError, AttributeError):
            old = set()
    elif pdir.is_dir() and any(pdir.iterdir()):
        raise SystemExit(f"{pdir} holds props but no {PROPS_RECORD} (installed by hand?): refusing to overwrite them")
    if dry_run:
        return
    files, copied = [], 0
    for srcfile, rel_path in sorted(plan["copy"], key=lambda c: c[1]):
        dst = Path(out) / rel_path
        digest = sha256(srcfile)
        if not (dst.exists() and sha256(dst) == digest):
            dst.parent.mkdir(parents=True, exist_ok=True)
            tmp = dst.with_name(dst.name + ".tmp")
            shutil.copyfile(srcfile, tmp)
            os.replace(tmp, dst)
            copied += 1
        files.append({"path": rel_path[len(PROPS_DIR) + 1:], "sha256": digest, "bytes": dst.stat().st_size})
    text = _props_tools().dumps_placements(plan["placements"])
    pdir.mkdir(parents=True, exist_ok=True)
    (pdir / PLACEMENTS).write_text(text, encoding="utf-8", newline="\n")
    try:
        where = rel(Path(src))
    except ValueError:  # a source folder outside the game folder (a scratch run)
        where = Path(src).name
    record = {"schema": PROPS_RECORD_SCHEMA, "files": files,
              "placements_sha256": hashlib.sha256(text.encode("utf-8")).hexdigest(), "source": where}
    (pdir / PROPS_RECORD).write_text(json.dumps(record, indent=1) + "\n", encoding="utf-8", newline="\n")
    stale = sorted(old - {f["path"] for f in files})
    for path in stale:  # only files an earlier props run wrote
        (pdir / path).unlink(missing_ok=True)
        try:
            (pdir / path).parent.rmdir()
        except OSError:
            pass
    print(f"props: {copied} copied, {len(files) - copied} unchanged, {len(stale)} stale removed -> {pdir}")


def check_props(hd, cache=None):
    """(problems, kits, rows) for `hd`/props against its props_record.json; None when the folder holds no props."""
    pdir = Path(hd) / PROPS_DIR
    if not (pdir / PROPS_RECORD).exists():
        return None
    problems = []
    try:
        record = json.loads((pdir / PROPS_RECORD).read_text(encoding="utf-8"))
        assert record["schema"] == PROPS_RECORD_SCHEMA
        listed = {f["path"]: f["sha256"] for f in record["files"]}
    except (ValueError, KeyError, TypeError, AssertionError):
        return [f"props: {PROPS_RECORD} is not a {PROPS_RECORD_SCHEMA} file"], 0, 0
    for path, digest in sorted(listed.items()):
        p = pdir / path
        if not p.exists():
            problems.append(f"props missing: {path}")
        elif sha256(p) != digest:
            problems.append(f"props changed since sync: {path}")
    for p in sorted(pdir.rglob("*.glb")):
        if p.relative_to(pdir).as_posix() not in listed:
            problems.append(f"props unknown file (not in {PROPS_RECORD}): {p.relative_to(pdir).as_posix()}")
    kits = {path.split("/")[0] for path in listed if "/" in path}
    rows = 0
    pl = pdir / PLACEMENTS
    if not pl.exists():
        return problems + [f"props: {PLACEMENTS} is missing"], len(kits), 0
    if hashlib.sha256(pl.read_bytes()).hexdigest() != record.get("placements_sha256"):
        problems.append(f"props changed since sync: {PLACEMENTS} (run `props` again instead of merging by hand)")
    try:
        missions = json.loads(pl.read_text(encoding="utf-8"))["missions"]
        place = _props_tools()
        for mission, mrows in sorted(missions.items()):
            rows += len(mrows)
            for i, row in enumerate(mrows):
                if f"{row.get('file')}" not in listed:
                    problems.append(f"props: {mission} row {i}: {row.get('file')!r} is not a recorded file")
            try:
                problems.extend(place.check_rows(place.load_level(mission, cache or place.CACHE), mrows, pdir))
            except SystemExit as e:
                problems.append(f"props: {e}")
    except (ValueError, KeyError, TypeError, AttributeError):
        problems.append(f"props: {PLACEMENTS} is not a {PROPS_SCHEMA} file")
    return problems, len(kits), rows


def now():
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


# --------------------------------------------------------------------------- selftest

def selftest():
    assert set_id("World_A00") == "A00" and set_id("video_Seq_1") == "video_Seq_1"
    assert is_pow2(1024) and not is_pow2(768)
    import numpy as np
    assert key_mask(np.array([[[8, 4, 8], [9, 4, 8], [8, 5, 8], [0, 0, 0]]], np.uint8)).tolist() == [[1, 0, 0, 1]]
    assert "anim" in EXCLUDE_TEXTURES
    # sprite_hd: binary alpha, same footprint, no key colour bleeding into the edge, flat black kept black
    from PIL import Image
    nearest = lambda im: im.resize((im.width * 4, im.height * 4), Image.NEAREST)  # noqa: E731
    s = np.zeros((6, 6, 4), np.uint8)
    s[1:5, 1:5] = [200, 100, 50, 255]
    hd = sprite_hd(s, nearest)
    assert hd.shape == (24, 24, 4) and set(np.unique(hd[..., 3])) <= {0, 255}
    assert hd[0, 0, 3] == 0 and hd[12, 12, 3] == 255 and hd[hd[..., 3] == 255, :3].min() == 50
    s[..., 3] = 255
    s[:3] = [0, 0, 0, 255]
    assert sprite_hd(s, nearest)[:4, :, :3].max() == 0
    with tempfile.TemporaryDirectory() as t:
        t = Path(t)
        (t / "Sub").mkdir()
        (t / "Sub" / "File.TXT").write_text("x")
        assert ci(t, "sub", "file.txt") == t / "Sub" / "File.TXT" and ci(t, "nope") is None
        png = t / "a.png"
        png.write_bytes(b"\x89PNG\r\n\x1a\n" + struct.pack(">I", 13) + b"IHDR" + struct.pack(">II", 1024, 512))
        assert png_size(png) == (1024, 512)
        bmp = t / "a.bmp"
        bmp.write_bytes(b"BM" + bytes(16) + struct.pack("<ii", 640, -480))
        assert bmp_size(bmp) == (640, 480)
        # check() flags edits, unknown files and the excluded atlas
        hd = t / "hd"
        (hd / "textures" / "A00").mkdir(parents=True)
        page = hd / "textures" / "A00" / "anim.png"
        shutil.copyfile(png, page)
        (hd / "stray.png").write_bytes(png.read_bytes())
        (hd / MANIFEST).write_text(json.dumps({"files": [{"path": "textures/A00/anim.png", "layer": "textures",
                                                          "sha256": "0", "width": 1024, "height": 512}]}))
        assert not check(hd)
        page.write_bytes(png.read_bytes()[:16] + struct.pack(">II", 1024, 1024))
        (hd / "stray.png").unlink()
        (hd / MANIFEST).write_text(json.dumps({"files": [{"path": "textures/A00/anim.png", "layer": "effects",
                                                          "sha256": sha256(page), "width": 1024, "height": 1024,
                                                          "native": [256, 256]}]}))
        assert check(hd), "the effect atlas at 4x is a valid override"
    audio_selftest()
    # every shipped 256 texture maps to exactly one original name (needs the real data)
    errors, warnings = [], []
    if TEXTURES.is_dir():
        plan = plan_textures([TEXTURES], errors, warnings)
        assert not errors, errors
        assert all(p["path"].count("/") == 2 and not p["path"].endswith("/anim.png") for p in plan)
        print(f"selftest: {len(plan)} texture overrides map cleanly")
    props_selftest()
    print("selftest: OK")


def audio_selftest():
    assert audio_target("audio/briefing", "MB100AIF.WAV") == "audio/briefing/_c_100.wav"
    assert audio_target("audio/briefing", "extro.wav") == "audio/briefing/extro.wav"
    assert audio_target("audio/briefing", "notes.wav") is None
    assert audio_target("audio/waves", "Alarm.WAV") == "audio/waves/alarm.wav"
    assert audio_target("audio/waves", "AW_CLAW_0.wav") == "audio/waves/aw_claw_0.wav"
    # 22050 Hz x 100 frames vs 44100 Hz x 200: the same; one frame more at 44.1 kHz is within one old sample, three is not
    old = (22050, 8, 1, 100)
    assert same_length((44100, 16, 1, 200), old) and same_length((44100, 16, 1, 201), old)
    assert not same_length((44100, 16, 1, 203), old) and not same_length((44100, 16, 2, 200), old)
    with tempfile.TemporaryDirectory() as t:
        t = Path(t)

        def make(path, rate, bits, frames, channels=1):
            path.parent.mkdir(parents=True, exist_ok=True)
            with wave.open(str(path), "wb") as w:
                w.setnchannels(channels)
                w.setsampwidth(bits // 8)
                w.setframerate(rate)
                w.writeframes(bytes(frames * channels * bits // 8))

        cache, hd = t / "cache", t / "hd"
        make(cache / "audio/waves/a.wav", 22050, 8, 100)
        make(t / "Waves" / "A.WAV", 44100, 16, 200)
        make(t / "Waves" / "B.WAV", 44100, 16, 200)           # no cache wave
        make(cache / "audio/waves/c.wav", 22050, 8, 100)
        make(t / "Waves" / "C.WAV", 44100, 16, 260)           # too long
        make(cache / "audio/waves/d.wav", 22050, 8, 100)
        make(t / "Waves" / "D.WAV", 22050, 8, 100)            # not remastered
        (t / "Briefing").mkdir()
        global BUILD
        saved = BUILD
        BUILD = t
        try:
            errors, skipped = [], []
            plan = plan_audio(errors, skipped, cache)
        finally:
            BUILD = saved
        assert not errors and [p["path"] for p in plan] == ["audio/waves/a.wav"], (errors, plan)
        assert sorted(k["name"] for k in skipped) == ["B.WAV", "C.WAV", "D.WAV"], skipped
        # check(): a good entry passes; a wav of another length, an unlisted wav and a missing cache wave are flagged
        (hd / "audio/waves").mkdir(parents=True)
        shutil.copyfile(t / "Waves" / "A.WAV", hd / "audio/waves/a.wav")
        entry = {"path": "audio/waves/a.wav", "layer": "audio", "sha256": sha256(hd / "audio/waves/a.wav"),
                 "rate": 44100, "bits": 16, "channels": 1, "frames": 200, "native": [22050, 100]}
        (hd / MANIFEST).write_text(json.dumps({"files": [entry]}))
        assert check(hd, cache)
        make(hd / "audio/waves/stray.wav", 44100, 16, 10)
        assert not check(hd, cache)
        (hd / "audio/waves/stray.wav").unlink()
        make(hd / "audio/waves/a.wav", 44100, 16, 300)
        entry.update(sha256=sha256(hd / "audio/waves/a.wav"), frames=300)
        (hd / MANIFEST).write_text(json.dumps({"files": [entry]}))
        assert not check(hd, cache), "an override of another length must fail check"
        # an odd cache wave is a reported problem, not a traceback
        (cache / "audio/waves/a.wav").write_bytes(b"not a wave")
        assert check_audio_file(hd, entry, cache) and any("cache's wave" in x for x in check_audio_file(hd, entry, cache))
        make(cache / "audio/waves/a.wav", 22050, 8, 100)
        audio_sync_selftest(t, cache, make)


def audio_sync_selftest(t, cache, make):
    """sync() on a scratch tree: --only keeps the other layers, drops this layer's stale files, and a missing
    source folder is an error that deletes nothing."""
    global BUILD, HD, CACHE, GAME
    saved = BUILD, HD, CACHE, GAME
    src, hd = t / "sync_build", t / "sync_hd"
    make(src / "Waves" / "A.WAV", 44100, 16, 200)
    (src / "Briefing").mkdir(parents=True)
    make(hd / "audio/waves/old.wav", 44100, 16, 10)
    (hd / "art/ui").mkdir(parents=True)
    (hd / "art/ui/x.png").write_bytes(b"x")                   # stands in for another layer's file
    other = [{"path": "art/ui/x.png", "layer": "ui", "sha256": "0"},
             {"path": "art/plates/gone.png", "layer": "plates", "sha256": "0"}]   # file missing on disk
    old = {"path": "audio/waves/old.wav", "layer": "audio", "sha256": "0"}
    (hd / MANIFEST).write_text(json.dumps({"files": other + [old]}))
    kept, missing = carry_over({"files": other + [old]}, {"audio"}, hd)
    assert [f["path"] for f in kept] == ["art/ui/x.png", "art/plates/gone.png"] and missing == ["art/plates/gone.png"]
    BUILD, HD, CACHE, GAME = src, hd, cache, t
    try:
        errors, skipped = [], []
        (src / "Briefing").rmdir()
        plan_audio(errors, skipped, cache)
        assert any("Briefing" in e for e in errors), "a missing source folder must be an error"
        try:
            sync([], [], {"audio"}, False)
            raise AssertionError("sync must refuse a missing source folder")
        except SystemExit:
            pass
        assert (hd / "audio/waves/old.wav").exists(), "a refused sync must not delete the shipped audio"
        (src / "Briefing").mkdir()
        sync([], [], {"audio"}, False)
        files = {f["path"]: f for f in json.loads((hd / MANIFEST).read_text())["files"]}
        assert sorted(files) == ["art/plates/gone.png", "art/ui/x.png", "audio/waves/a.wav"], sorted(files)
        assert not (hd / "audio/waves/old.wav").exists() and (hd / "audio/waves/a.wav").is_file()
        assert (hd / "art/ui/x.png").is_file()
    finally:
        BUILD, HD, CACHE, GAME = saved


def props_selftest():
    place = _props_tools()
    with tempfile.TemporaryDirectory() as t:
        t = Path(t)
        cache = t / "cache"
        mission = place.make_test_cache(cache)
        src, out = t / "src", t / "out"
        sync_props(src, out, cache=cache)                        # no source folder: nothing happens
        assert not out.exists()
        for kit, half in (("aa_ruin", 0.3), ("bb_fern", 0.2)):
            (src / kit).mkdir(parents=True)
            place.make_test_glb(src / kit / f"{kit}.glb", half, 1.0)
            (src / kit / "source.json").write_text(json.dumps({
                "schema": PROP_SOURCE_SCHEMA, "kit": kit, "made": "selftest", "licence": "original", "inputs": [],
                "sha256": sha256(src / kit / f"{kit}.glb")}))
        place.make_test_glb(src / "aa_ruin" / "aa_ruin.glb", 0.3, 1.0)
        rows_a = {"schema": PROPS_SCHEMA, "missions": {mission: [{"file": "aa_ruin/aa_ruin.glb", "cell": [10, 4], "yaw": 1024}]}}
        rows_b = {"schema": PROPS_SCHEMA, "missions": {mission: [{"file": "bb_fern/bb_fern.glb", "cell": [12, 6], "kind": "plant"}]}}
        (src / "aa_ruin" / "placements_aa_ruin.json").write_text(json.dumps(rows_a))
        (src / "bb_fern" / "placements_bb_fern.json").write_text(json.dumps(rows_b))
        sync_props(src, out, dry_run=True, cache=cache)
        assert not out.exists(), "a dry run writes nothing"
        sync_props(src, out, cache=cache)
        merged = json.loads((out / PROPS_DIR / PLACEMENTS).read_text())
        assert [r["file"] for r in merged["missions"][mission]] == ["aa_ruin/aa_ruin.glb", "bb_fern/bb_fern.glb"]
        assert (out / PROPS_DIR / "bb_fern" / "source.json").exists()
        first = {p: p.read_bytes() for p in sorted((out / PROPS_DIR).rglob("*")) if p.is_file()}
        assert check(out, cache), "a fresh props tree is valid"
        sync_props(src, out, cache=cache)                        # idempotent: the same bytes again
        assert first == {p: p.read_bytes() for p in sorted((out / PROPS_DIR).rglob("*")) if p.is_file()}
        # a removed kit leaves no stale file
        shutil.rmtree(src / "bb_fern")
        sync_props(src, out, cache=cache)
        assert not (out / PROPS_DIR / "bb_fern").exists()
        assert len(json.loads((out / PROPS_DIR / PLACEMENTS).read_text())["missions"][mission]) == 1
        # check() finds a changed file and an unknown one
        (out / PROPS_DIR / "aa_ruin" / "aa_ruin.glb").write_bytes(b"x")
        (out / PROPS_DIR / "stray.glb").write_bytes(b"x")
        assert not check(out, cache)
        # the plan refuses what the engine or the placement rules refuse, and writes nothing
        def refused(mutate, expect):
            bad = t / "bad"
            shutil.rmtree(bad, ignore_errors=True)
            shutil.copytree(src, bad)
            mutate(bad)
            errs = []
            plan_props(bad, errs, cache)
            assert any(expect in e for e in errs), (expect, errs)
        refused(lambda d: (d / "aa_ruin" / "source.json").write_text("{}"), "source.json must be schema")
        refused(lambda d: (d / "aa_ruin" / "source.json").unlink(), "source.json is missing")
        refused(lambda d: (d / "aa_ruin" / "placements_aa_ruin.json").write_text(
            json.dumps({"schema": PROPS_SCHEMA, "missions": {mission: [{"file": "../x.glb", "cell": [10, 4]}]}})), "is not a .glb of this kit")
        refused(lambda d: (d / "aa_ruin" / "placements_aa_ruin.json").write_text(
            json.dumps({"schema": PROPS_SCHEMA, "missions": {mission: [{"file": "aa_ruin/aa_ruin.glb", "cell": [0, 0]}]}})), "a walkable cell")
        refused(lambda d: (d / "aa_ruin" / "placements_aa_ruin.json").write_text(
            json.dumps({"schema": PROPS_SCHEMA, "missions": {"_T_999": [{"file": "aa_ruin/aa_ruin.glb", "cell": [10, 4]}]}})), "no map for mission")
        refused(lambda d: (d / "Bad Kit").mkdir(), "kit folder name")
        # props/ without a record: check() still reports a stray png, and `props` refuses to overwrite hand-made files
        hand = t / "hand"
        (hand / PROPS_DIR).mkdir(parents=True)
        (hand / PROPS_DIR / "x.png").write_bytes(b"x")
        (hand / PROPS_DIR / PLACEMENTS).write_text("{}")
        assert not check(hand, cache), "an unrecorded png under props/ is an unknown file"
        try:
            sync_props(src, hand, cache=cache)
            raise AssertionError("props must refuse a folder with hand-made props")
        except SystemExit:
            pass
        assert (hand / PROPS_DIR / PLACEMENTS).read_text() == "{}"
        # a record naming a path outside props/ is not followed when it deletes stale files
        victim = t / "victim.txt"
        victim.write_text("keep")
        rec = json.loads((out / PROPS_DIR / PROPS_RECORD).read_text())
        rec["files"].append({"path": "../../victim.txt", "sha256": "0", "bytes": 4})
        (out / PROPS_DIR / PROPS_RECORD).write_text(json.dumps(rec))
        sync_props(src, out, cache=cache)
        assert victim.read_text() == "keep"
        # the game's own folders are never an output
        for bad_out in (CACHE, BASELINE, BACKUP, GAME):
            try:
                sync_props(src, bad_out, dry_run=True, cache=cache)
                raise AssertionError(f"props must refuse --out {bad_out}")
            except SystemExit:
                pass
    print("selftest: props kits OK")


# --------------------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    f = sub.add_parser("fetch-godot")
    f.add_argument("--version", default=GODOT_VERSION)
    sub.add_parser("baseline")
    sub.add_parser("original-runtime", help="GOG's Incubation.exe + pristine data -> original_runtime/")
    sub.add_parser("convert")
    e = sub.add_parser("effects", help="the anim effect atlas at 4x, frame by frame")
    e.add_argument("--rows", default=",".join(map(str, range(ATLAS_GRID))), help="flip-book rows to upscale")
    e.add_argument("--force", action="store_true")
    sp = sub.add_parser("sprites", help="the ui/ interface sprites at 4x, one by one")
    sp.add_argument("targets", nargs="*", help="lib/NNN, e.g. buttons/000 (default: every cache sprite)")
    sp.add_argument("--force", action="store_true")
    r = sub.add_parser("regen")
    r.add_argument("targets", nargs="*", help="SET/name, e.g. A00/al040000")
    r.add_argument("--all", action="store_true", help="every page the remake cache holds, all sets (anim excluded)")
    r.add_argument("--force", action="store_true", help="remake pages that already exist")
    r.add_argument("--tile", type=int, default=0, help="upscale in overlapping tiles of this size (64 when the "
                   "DAT model crashes with an access violation: too little free memory for a whole page)")
    s = sub.add_parser("sync")
    s.add_argument("--textures", type=Path, action="append",
                   help="World_*/<name>.png tree (repeatable, first wins per page; default the 256 set)")
    s.add_argument("--art", type=Path, action="append", help="art tree mirroring Graphics/ (repeatable, first wins)")
    s.add_argument("--only", default=",".join(LAYERS), help="comma list of " + ", ".join(LAYERS))
    s.add_argument("--dry-run", action="store_true")
    au = sub.add_parser("audio", help="the remastered sounds (audio_xxi.py) -> godot_hd/audio/, sync's audio layer alone")
    au.add_argument("--dry-run", action="store_true")
    c = sub.add_parser("check")
    c.add_argument("--hd", type=Path, default=HD, help="override folder to check (default godot_hd/)")
    pr = sub.add_parser("props", help="helper prop kits -> <out>/props/ (merged placements.json), sprint 179")
    pr.add_argument("--out", type=Path, required=True, help="the override folder to write props/ into (never the real "
                    "godot_hd/ unless the supervisor installs)")
    pr.add_argument("--src", type=Path, default=PROPS_SRC, help="folder of kit folders (default xxi_props_src/)")
    pr.add_argument("--dry-run", action="store_true")
    sub.add_parser("selftest")
    a = ap.parse_args()
    if a.cmd == "fetch-godot":
        fetch_godot(a.version)
    elif a.cmd == "baseline":
        baseline()
    elif a.cmd == "original-runtime":
        original_runtime()
    elif a.cmd == "convert":
        convert()
    elif a.cmd == "effects":
        effects([int(x) for x in a.rows.split(",")], a.force)
    elif a.cmd == "sprites":
        sprites(a.targets or ui_sprites(), a.force)
    elif a.cmd == "regen":
        regen(a.targets + (all_pages() if a.all else []), a.force, a.tile)
    elif a.cmd == "sync":
        layers = {x.strip() for x in a.only.split(",") if x.strip()}
        if layers - set(LAYERS):
            raise SystemExit(f"unknown layer(s): {', '.join(sorted(layers - set(LAYERS)))}")
        sync(a.textures or [TEXTURES], a.art or ART, layers, a.dry_run)
    elif a.cmd == "audio":
        sync([TEXTURES], ART, {"audio"}, a.dry_run)
    elif a.cmd == "props":
        sync_props(a.src, a.out, a.dry_run)
    elif a.cmd == "check":
        sys.exit(0 if check(a.hd) else 1)
    elif a.cmd == "selftest":
        selftest()


if __name__ == "__main__":
    main()
