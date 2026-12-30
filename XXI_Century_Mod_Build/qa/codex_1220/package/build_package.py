"""Build a private tester ZIP. No engine, converter, network or staging tree."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import stat
import runpy
import sys
import zipfile

HERE = Path(__file__).absolute().parent
MOD = HERE.parents[2]
ROOT = MOD.parent
REMAKE = ROOT / "IncubationRemake-master"
LIVE = MOD / "xxi_runtime/live"
OWN_PICTURES = [MOD / "qa/plan_0115/roll2/provenance.md",
                MOD / "qa/plan_0115/uwagi_1223/uwagi_mini/inst/provenance.md",
                MOD / "qa/plan_0115/tor_obrazki/provenance.md",
                MOD / "qa/plan_0115/tor_bratt/provenance.md",
                MOD / "qa/plan_0115/tor_ikony/provenance.md",
                MOD / "qa/plan_0115/tor_plakietki/provenance.md",
                MOD / "qa/plan_0115/tor_gun100/provenance.md",
                MOD / "qa/plan_0115/tor_wilderness/provenance.md"]  # later file wins
OUT = HERE / "out"
ZIP = OUT / "Incubation_XXI.zip"
# Variant C (owner 12-21 14:36): no 1997-derived file in the package. Every file the HD manifest lists
# (layers ui, textures, briefing, plates, effects and the audio wavs) stays out, plus the audio record that
# names the 1997 sources. The game then reads the player's own cache built from their GOG copy.
# 12-21 16:00 (live = liveC_1221, BUILD_MANIFEST 3e524940...04a9): the live HD manifest now lists only the 23 old 1997 page copies
# (godot_hd/textures, never read by the game); all of them are withheld too, the packaged manifest lists no file.
C_LAYERS = {"textures": 23}
C_EXTRA = ("godot_hd/audio/audio_record.json",)  # absent from the new live; withheld only if a live carries it
# c_strict additionally withholds the pixel-derived groups the auditor named (owner 12-21 14:58): group 1 = xxi_mat_i00/maps png,
# group 2 = godot_hd_mat_proto (png + dds), then the 71 briefing stills hero_C_*. The marine weapon strip lives inside the
# marine atlas pages of godot_hd_models_proto_squad_proof/models/P0_*/ (region x 3072-4096, y 3584-4096) and cannot be withheld as a file.
STRICT = (("strict_mat_maps", lambda r: r.startswith("xxi_mat_i00/maps/") and r.endswith(".png")),
          ("strict_mat_proto", lambda r: r.startswith("godot_hd_mat_proto/")),
          ("strict_briefing_stills", lambda r: r.startswith("xxi_hud_pack/briefing_r2/hero_C_")))
C_DIRS = ("godot_hd/ui/", "godot_hd/textures/", "godot_hd/art/", "godot_hd/audio/")
# Own pictures that must not ship (empty since 12-26: br_100_3 was redrawn with our own gun icon, lane tor_gun100).
WITHHELD_OWN = ()
REMOVED = []  # file-level record of what variant C leaves out; written next to this script
EXE = "Godot_v4.7.2-stable_win64.exe"
PREFIX = MOD.name + "/xxi_runtime/live/"
# The game is English only (owner 12-22 21:06): names and texts the tester can see are English in the package.
# The Polish HUD key faces are never loaded (the skin's language is fixed to "en"); the two videos are renamed and
# their constants patched in the packaged scripts; the video provenance notes ship as the translations in en/.
SKIP_PARTS = ("/keys/pl/",)
RENAMED = {"intro_dzwiek": "intro_sound", "menu_tlo_petla": "menu_background_loop"}
RENAMED_IN = {"game/screens/xxi_video.gd": "menu_tlo_petla", "game/sequence/xxi_video_sequence.gd": "intro_dzwiek"}
VIDEOS = """01_intro 02_seq3 03_seq4 04_seq5 05_extro 06_dialog02 07_dialog03
08_dialog07 09_dialog09 10_dialog14 11_dialog15 12_dialog16 intro_dzwiek menu_tlo_petla"""
TOOLS = """remake_convert 3dw_parse blob_tables campaign_tables cha_parse cho_parse
interaction_tables lcl_runtime lev_parse seq_parse"""
BAD = set(""".claude .git .godot pomocnicy qa _stare_do_usuniecia backup_original
original_backup original-backup baseline baseline_root gog_incubation xxi_overlay
xxi_export data generated cache caches work missions_retail chdata worldset worlddesc
libs galaxy __pycache__ .env launcher.exe incubation.exe active.json""".split())
SECRET = re.compile(rb"""(?ix)
    (?<!publickey)(?:api[ _-]?key|access[ _-]?key|client[_-]?secret|password|token|secret)
    ["']?\s*[:=]\s*["']?[a-z0-9_./+~-]{8,}
    |bearer\s+[a-z0-9_.+/=-]{12,}|\d{6,13}:[\w-]{30,}
    |(?<![a-z0-9])(?:sk-|gh[pousr]_|github_pat_|xox[baprs]-|AIza|AKIA|ASIA)[\w-]{16,}
    |-----BEGIN [A-Z ]*PRIVATE KEY-----|eyJ[\w-]{10,}\.eyJ[\w-]{10,}\.
""")
TEXT = set(".py .gd .godot .gdshader .gdshaderinc .tscn .json .md .txt .cmd .svg .import .uid".split())
# Simple installer (owner 12-22): the ZIP root holds one file to click and two texts, everything else is under files/.
TOP = "files/"
ROOT_FILES = {"PLAY.cmd": "PLAY.cmd", "READ ME FIRST.txt": "READ_ME.txt", "Tester guide.txt": "TESTER_GUIDE.md"}
PY_DIR = "python/"  # the builder's own CPython, so the tester installs nothing (PSF licence, LICENSE.txt goes along)
PY_SKIP = set("site-packages test tests tkinter idlelib ensurepip venv turtledemo pydoc_data __pycache__ __phello__".split())
# png, webp, ogv, ogg and jpg are compressed already; the rest shrinks.
DEFLATE = TEXT | set(".exe .wav .dds .glb .res .ttf .dll .pyd .bin".split())
DUPES = "duplicates.json"  # identical files are stored once; first_run.py puts the copies back


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def safe(name):
    scan("member name", name.encode("utf-8"))
    parts = name.casefold().split("/")
    for s in parts:
        require((s != "waves" or "godot_hd/audio/waves/" in name.lower()) and s and s == s.rstrip(" .") and s not in BAD
                and not s.startswith(("tg_", "goggame", "baseline_", "backup_original"))
                and "telegram" not in s and not re.search(r'[\\:<>*?"|\x00-\x1f]', s)
                and not s.endswith((".orig", ".lev", ".lcl", ".lib", ".cha", ".cho",
                                    ".sav", ".3dw", ".pal", ".pck", ".dll", ".zip"))
                and not re.fullmatch(r"(con|prn|aux|nul|com\d|lpt\d)(\..*)?", s),
                f"Forbidden path: {name}")
    require("prototyp.bin" not in parts and "texture.lib" not in parts, name)
    require("/godot/xxi_century_mod_build/" not in "/" + name.lower() + "/"
            and (not name.lower().endswith(".exe") or name in (EXE, TOP + EXE)), name)


def regular(path, directory=False):
    base = ROOT if path.is_relative_to(ROOT) else Path(path.anchor)
    current = base
    for part in path.relative_to(base).parts:
        current /= part
        st = current.lstat()
        require(not stat.S_ISLNK(st.st_mode) and
                not getattr(st, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT,
                f"Linked path: {current}")
    require(stat.S_ISDIR(st.st_mode) if directory else stat.S_ISREG(st.st_mode), path)
    return st.st_size


def walk(folder):
    regular(folder, True)
    for p in sorted(folder.iterdir()):
        if p.is_dir():
            yield from walk(p)
        else:
            yield p


def scan(name, data):
    # Fast path for compressed media. Keep these markers in sync with SECRET.
    lower = data.replace(b"\0", b"").lower()
    if not any(marker in lower for marker in
               (b"api", b"access", b"secret", b"password", b"token", b"bearer", b"sk-",
                b"ghp_", b"gho_", b"ghu_", b"ghs_", b"ghr_", b"github_pat_", b"xox", b"aiza", b"akia", b"asia", b"private key", b"eyj")):
        if not re.search(rb":[\w-]{30}", lower):
            return
    # Never concatenate unrelated NUL-terminated strings in executable tables.
    def check(text):
        for match in SECRET.finditer(text):
            # Godot includes this fixed character table in its executable, and it is also
            # the standard JPEG AC table tail inside embedded JPEG textures (.glb files).
            if match[0] == b"456789:CDEFGHIJSTUVWXYZcdefghijstuvwxyz" and (name in (EXE, TOP + EXE) or name.lower().endswith((".glb", ".jpg", ".jpeg"))):
                continue
            # Binary model/JPEG data contains digit runs followed by a colon and word characters that look like a bot token.
            if name.lower().endswith((".glb", ".jpg", ".jpeg", ".res", ".png", ".webp", ".dds", ".ogg", ".wav", ".mp4", ".ogv", ".webm", ".mp3")) and re.fullmatch(rb"\d{6,13}:[\w-]{30,}", match[0]):
                continue
            raise ValueError(f"Possible secret in {name}")

    for match in re.finditer(rb"[ -~\t\r\n]{12,}", data):
        check(match[0])
    if b"\0" in data:
        for match in re.finditer(rb"(?:[ -~\t\r\n]\0){11,}[ -~\t\r\n]", data):
            check(match[0][::2])


def plan(variant="c"):
    entries = {}
    REMOVED.clear()
    seen = set()

    def add(path, name=None, pin=None, patch=None, rename=None):
        name = name or path.name
        safe(name)
        require(name.casefold() not in seen, f"Duplicate: {name}")
        seen.add(name.casefold())
        size = regular(path)
        require(size > 0 or path.name == "__init__.py", f"Empty: {path}")
        digest = None
        if pin is not None:
            require(size == pin["size"], f"Size mismatch: {name}")
            digest = pin["sha256"]
            require(re.fullmatch("[a-f0-9]{64}", digest), name)
        payload = path
        if path.suffix.lower() in TEXT or not path.suffix:
            data = path.read_bytes()
            scan(name, data)
            if digest:
                require(hashlib.sha256(data).hexdigest() == digest, name)
            if patch:
                old = ("../../" + MOD.name + "/" + patch).encode()
                require(data.count(old) == 1, f"Review media path in {name}")
                payload = data = data.replace(old, ("../../" + PREFIX + patch).encode())
            if rename:
                old = (rename + ".ogv").encode()
                require(data.count(old) == 1, f"Review video name in {name}")
                payload = data = data.replace(old, (RENAMED[rename] + ".ogv").encode())
            digest = hashlib.sha256(data).hexdigest()
            size = len(data)
        entries[name] = payload, size, digest

    add(MOD / "tools/godot/4.7.2-stable" / EXE)
    for file in ("PLAY.cmd", "first_run.py", "TESTER_GUIDE.md", "READ_ME.txt"):
        add(HERE / file)
    for file in ("LICENSE", "godot/project.godot", "godot/icon.svg", "godot/icon.svg.import"):
        add(REMAKE / file, REMAKE.name + "/" + file)
    patches = {"game/audio/xxi_audio.gd": "xxi_audio", "game/screens/xxi_video.gd": "xxi_video"}
    for folder in ("core", "game"):
        for path in walk(REMAKE / "godot" / folder):
            if path.suffix in {".gd", ".uid", ".gdshader", ".gdshaderinc", ".tscn",
                               ".woff2", ".txt", ".import"}:
                inner = path.relative_to(REMAKE / "godot").as_posix()
                add(path, path.relative_to(ROOT).as_posix(), patch=patches.get(inner), rename=RENAMED_IN.get(inner))
    for file in [REMAKE / "tools" / (n + ".py") for n in TOOLS.split()] + sorted(
            (REMAKE / "tools/inclib").glob("*.py")):
        add(file, file.relative_to(ROOT).as_posix())

    manifest = LIVE / "BUILD_MANIFEST.json"
    regular(manifest)
    doc = json.loads(manifest.read_bytes())
    require(doc["schema"] == "xxi.build/1" and len(doc["files"]) == doc["totals"]["files"], manifest)
    hd_path = LIVE / "godot_hd/hd_manifest.json"
    hd_bytes = hd_path.read_bytes()
    hd = json.loads(hd_bytes)
    is_c = variant in ("c", "c_strict")
    # Variant-C live (owner 12-21): the HD manifest itself lists no file ("variant": "no-1997-derived"), so there is nothing to withhold
    # from godot_hd/ and no layer inventory to match. Only variant c may package it; the full variants need a full inventory.
    # Since rolling install 2 (12-23) it may list our own pictures; each one must be in OWN_PICTURES with the same hash.
    empty_variant = hd.get("variant") == "no-1997-derived" and isinstance(hd.get("files"), list)
    own = {}
    if empty_variant:
        table = {k: v for f in OWN_PICTURES for k, v in re.findall(
            r"^\| (?:hd/)?(\S+) \| (?:[^|]*; )?own, [^|]*\| ([0-9a-f]{12}) \|", f.read_text(encoding="utf-8"), re.M)}
        for item in hd["files"]:
            rel = "godot_hd/" + item["path"]
            require(set(item) == {"path"} and item["path"].endswith(".png") and rel in doc["files"], rel)
            require(table.get(item["path"], "-") == doc["files"][rel]["sha256"][:12], f"Not a proven own picture: {rel}")
            own[item["path"]] = item
        require(len(own) == len(hd["files"]), "Duplicate own picture")
        for path in WITHHELD_OWN:
            own.pop(path, None)
    require(hd.get("files") or (empty_variant and is_c), "Missing HD inventory")
    dropped = {}
    if is_c:
        by_layer = {}
        for item in [] if empty_variant else hd["files"]:
            by_layer[item["layer"]] = by_layer.get(item["layer"], 0) + 1
            dropped[item["path"]] = item
        if not empty_variant:
            require(by_layer == C_LAYERS, f"HD layers changed: {by_layer}")
            require(len(dropped) == sum(C_LAYERS.values()), "Duplicate HD path")
    for rel, pin in doc["files"].items():
        safe(rel)
        if any(part in "/" + rel for part in SKIP_PARTS):
            continue
        hd_rel = rel[len("godot_hd/"):] if rel.startswith("godot_hd/") else None
        if is_c and (hd_rel in dropped or rel in C_EXTRA):
            item = dropped.get(hd_rel, {})
            REMOVED.append({"path": rel, "layer": item.get("layer", "audio_record"), "size": pin["size"],
                            "sha256": pin["sha256"], "hd_manifest_sha256": item.get("sha256"),
                            "source": item.get("source"), "native": item.get("native")})
            continue
        if is_c and hd_rel in WITHHELD_OWN:
            REMOVED.append({"path": rel, "layer": "own_with_1997_sprite", "size": pin["size"], "sha256": pin["sha256"],
                            "hd_manifest_sha256": None, "source": None, "native": None})
            continue
        if rel == "godot_hd/hd_manifest.json" and is_c:
            continue
        if variant == "c_strict":
            group = next((g for g, test in STRICT if test(rel)), None)
            if group:
                REMOVED.append({"path": rel, "layer": group, "size": pin["size"], "sha256": pin["sha256"],
                                "hd_manifest_sha256": None, "source": None, "native": None})
                continue
        require(isinstance(pin, dict), rel)
        if rel.endswith(".py") and "/source/" in rel:
            continue  # scenery authoring scripts
        ext = Path(rel).suffix
        require(ext in {".json", ".png", ".wav", ".glb", ".dds", ".md", ".ogg", ".jpg",
                        ".ttf", ".ogv", ".webp", ".res", ".gdshader"} or
                (rel.startswith("godot_hd_models_proto_squad_proof/models/") and
                 rel.endswith("_body.bin")), rel)
        add(LIVE / rel, PREFIX + rel, pin)
    if is_c:
        extras = sum(1 for e in C_EXTRA if e in doc["files"])
        require(sum(1 for r in REMOVED if r["layer"] in C_LAYERS or r["layer"] == "audio_record") == len(dropped) + extras,
                "Not every HD file was found in BUILD_MANIFEST")
        # The packaged manifest lists only our own pictures: the packaged game must not expect the removed ones.
        slim = {"schema": hd["schema"], "variant": "no-1997-derived",
                "note": "Image and sound layers are not shipped. The game reads the player's own cache.",
                "generated": hd.get("generated"), "layers": [], "excluded": [], "files": list(own.values()), "audio_skipped": [],
                "withheld": {} if empty_variant else dict(C_LAYERS), "original_manifest_sha256": hashlib.sha256(hd_bytes).hexdigest()}
        data = (json.dumps(slim, indent=1) + "\n").encode()
        name = PREFIX + "godot_hd/hd_manifest.json"
        safe(name)
        entries[name] = data, len(data), hashlib.sha256(data).hexdigest()
        seen.add(name.casefold())
    for file in [v + ".ogv" for v in VIDEOS.split()] + ["provenance.md", "provenance_menu.md"]:
        stem, ext = file.rsplit(".", 1)
        name = PREFIX + "xxi_video/" + RENAMED.get(stem, stem) + "." + ext
        if name not in entries:
            add((HERE / "en" if ext == "md" else MOD / "xxi_video") / file, name)
    for rel in ("godot_hd/hd_manifest.json", "xxi_look.json", "xxi_audio/manifest.json",
                "xxi_audio/provenance.md"):
        require(PREFIX + rel in entries, rel)
    # Mirror launcher.gd's presence check. BUILD_MANIFEST pins the live bytes.
    for item in hd["files"]:
        require((PREFIX + "godot_hd/" + item["path"] in entries) == (not is_c or item["path"] in own), item["path"])
    if is_c:
        bad = [n for n in entries if n.startswith(tuple(PREFIX + d for d in C_DIRS))
               and n[len(PREFIX + "godot_hd/"):] not in own]
        require(not bad, f"1997-derived layer in the package: {bad[:3]}")
    audio = (LIVE / "xxi_audio/manifest.json").read_text(encoding="utf-8-sig")
    clips = re.findall(r'"([^"]+\.(?:ogg|wav))"', audio, re.I)
    require(clips, "Missing audio inventory")
    for clip in clips:
        require(PREFIX + "xxi_audio/" + clip in entries, clip)
    for rel in ("game/launcher.gd", "game/main.tscn", *patches):
        require(REMAKE.name + "/godot/" + rel in entries, rel)
    for part in json.loads((LIVE / "xxi_look.json").read_bytes())["parts"].values():
        if part.get("on"):
            for rel in part.get("paths", {}).values():
                safe(rel)
                require(PREFIX + rel in entries or
                        any(n.startswith(PREFIX + rel + "/") for n in entries), rel)
    return entries


def python_runtime():
    base = Path(sys.base_prefix)
    files = [base / n for n in ("python.exe", "python3.dll", "python%d%d.dll" % sys.version_info[:2], "LICENSE.txt")]
    files += sorted(base.glob("vcruntime140*.dll"))
    files += sorted(p for p in (base / "DLLs").iterdir()
                    if p.suffix in (".pyd", ".dll") and not p.name.startswith(("tcl", "tk", "_tkinter", "_test", "_ctypes_test")))
    files += sorted(p for p in (base / "Lib").rglob("*.py") if not PY_SKIP & set(p.relative_to(base).parts))
    return {PY_DIR + p.relative_to(base).as_posix(): (p, p.stat().st_size, None) for p in files}


def layout(entries):
    """Adds the portable Python, stores identical live files once and moves all but the three root files to files/."""
    entries = dict(entries)
    stamp = hashlib.sha256((LIVE / "BUILD_MANIFEST.json").read_bytes()).hexdigest()
    require(f"build manifest sha256: {stamp}" in (HERE / "PROVENANCE.txt").read_text(encoding="utf-8"),
            "PROVENANCE.txt is older than the live build: from the mod folder run "
            "python -X utf8 qa/plan_0115/licencje_1223/gen_licences.py --out qa/codex_1220/package")
    docs = MOD / "qa/plan_0115/dokumenty"
    release = {n + ".txt": docs / (n + ".md") for n in
               ("README", "INSTALL", "INSTALACJA_PL", "LICENSE", "CREDITS_AND_LICENSES", "DISCLAIMER", "CHANGELOG", "KNOWN_ISSUES")}
    release.update({n: HERE / n for n in ("THIRD_PARTY.txt", "PROVENANCE.txt")})
    for name, path in release.items():
        safe(name)
        data = path.read_bytes()
        scan(name, data)
        entries[name] = data, len(data), hashlib.sha256(data).hexdigest()
    # The public ZIP gets the public guide, not the private-test one (entries hold bytes or a source path).
    source = entries.get("TESTER_GUIDE.md")
    if source:
        make = runpy.run_path(str(docs / "public_guide.py"))["public"]
        raw = source[0] if isinstance(source[0], bytes) else Path(source[0]).read_bytes()
        data = make(raw.decode("utf-8")).replace("\n", "\r\n").encode()
        scan("TESTER_GUIDE.md", data)
        entries["TESTER_GUIDE.md"] = data, len(data), hashlib.sha256(data).hexdigest()
    entries.update(python_runtime())
    first, dupes = {}, {}
    for name, (_, size, digest) in list(entries.items()):
        if digest and size > 65536 and name.startswith(PREFIX):
            if digest in first:
                dupes[name] = first[digest]
                del entries[name]
            else:
                first[digest] = name
    data = (json.dumps(dupes, indent=0) + "\n").encode()
    entries[DUPES] = data, len(data), hashlib.sha256(data).hexdigest()
    out = {root: entries.pop(source) for root, source in ROOT_FILES.items()}
    out.update((TOP + name, value) for name, value in entries.items())
    return out, len(dupes)


def retail_hashes(entries):
    """Identify renamed retail assets without adding them to the package plan."""
    sizes = {size for _, size, _ in entries.values()}
    hashes = set()
    folders = ("Briefing CHData DATA Graphics Libs Missions music Video Waves "
               "WorldDesc WorldSet Install").split()
    for folder in folders:
        root = ROOT / folder
        if folder == "Install" and not root.exists():
            continue
        for path in walk(root):
            if regular(path) in sizes:
                with path.open("rb") as source:
                    hashes.add(hashlib.file_digest(source, "sha256").hexdigest())
    return hashes


def blocks(source):
    while data := source.read(1024 * 1024):
        yield data


def verify(path, entries):
    regular(path)
    retail = retail_hashes(entries)
    with zipfile.ZipFile(path) as z:
        require(not z.comment, "Unexpected ZIP comment")
        remaining = set(entries)
        for item in z.infolist():
            name = item.orig_filename
            # The bundled interpreter is the official CPython (dll/pyd, outside the repo): no path filter or text scan.
            runtime = name.startswith(TOP + PY_DIR)
            if not runtime:
                safe(name)
            require(name in remaining and not item.comment and
                    not stat.S_ISLNK(item.external_attr >> 16), f"Unexpected member: {name}")
            remaining.remove(name)
            src, size, expected = entries[name]
            require(item.file_size == size and (not item.extra or item.extra.startswith(b"\x01\x00")), name)
            if expected is None:
                if not runtime:
                    regular(src)
                with src.open("rb") as f:
                    expected = hashlib.file_digest(f, "sha256").hexdigest()
            digest = hashlib.sha256()
            tail = b""
            with z.open(item) as f:
                for chunk in blocks(f):
                    digest.update(chunk)
                    if not runtime:
                        scan(name, tail + chunk)
                    tail = chunk[-512:]
            require(digest.hexdigest() not in retail, f"Retail file: {name}")
            require(digest.hexdigest() == expected, f"Changed file: {name}")
        require(not remaining, f"Missing {len(remaining)} files")


def write_record(entries, name, variant):
    """File-level provenance of what variant C leaves out (outside the ZIP, next to this script)."""
    per = {}
    for r in REMOVED:
        per.setdefault(r["layer"], [0, 0])
        per[r["layer"]][0] += 1
        per[r["layer"]][1] += r["size"]
    doc = {"schema": "xxi.package_withheld/1", "variant": variant,
           "reason": "owner decision 2026-12-21 14:36: no 1997-derived image or sound file in the tester package",
           "files_in_package": len(entries), "withheld_total": len(REMOVED),
           "withheld_bytes": sum(r["size"] for r in REMOVED),
           "per_layer": {k: {"files": v[0], "bytes": v[1]} for k, v in sorted(per.items())},
           "files": sorted(REMOVED, key=lambda r: r["path"])}
    (HERE / name).write_text(json.dumps(doc, indent=1) + "\n", encoding="utf-8")


def main():
    global OUT, ZIP
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--build", action="store_true")
    mode.add_argument("--verify", action="store_true")
    mode.add_argument("--dry-run", action="store_true")
    parser.add_argument("--out", default="out", help="output folder name under this folder (default out)")
    parser.add_argument("--dest", default=str(HERE), help="existing folder that gets the output folder (default: this folder)")
    parser.add_argument("--variant", choices=("c", "c_strict", "full"), default="c",
                        help="c = no 1997-derived image/sound layers (default); full = the v3 content")
    args = parser.parse_args()
    require(re.fullmatch(r"[A-Za-z0-9_]+", args.out), "--out is a plain folder name")
    dest = Path(args.dest)
    regular(dest, True)
    OUT = dest / args.out
    ZIP = OUT / "Incubation_XXI.zip"
    regular(HERE, True)
    entries, shared = layout(plan(args.variant))
    print(f"{shared} identical files stored once")
    print(f"variant {args.variant}: {len(entries)} files, {sum(v[1] for v in entries.values()) / 2**30:.3f} GiB, "
          f"{len(REMOVED)} withheld", flush=True)
    if args.variant != "full" and not args.verify:
        write_record(entries, f"withheld_{args.out}_{args.variant}.json", args.variant)
    if args.verify:
        regular(OUT, True)
        require(list(OUT.iterdir()) == [ZIP], "Unexpected or missing files in out")
        verify(ZIP, entries)
    elif args.build:
        regular(HERE, True)
        OUT.mkdir(exist_ok=True)
        regular(OUT, True)
        require(not any(OUT.iterdir()), "Use an empty out folder. Existing files left intact.")
        tmp = ZIP.with_suffix(".partial")
        with tmp.open("xb") as handle:
            try:
                with zipfile.ZipFile(handle, "w", allowZip64=True) as z:
                    for name, (src, size, _) in entries.items():
                        method = zipfile.ZIP_DEFLATED if Path(name).suffix in DEFLATE else zipfile.ZIP_STORED
                        if isinstance(src, bytes):
                            z.writestr(name, src, method)
                        else:
                            require(src.stat().st_size == size, name)
                            z.write(src, name, method, compresslevel=6)
                handle.close()
                verify(tmp, entries)
                require(list(OUT.iterdir()) == [tmp], "Unexpected files in out")
                tmp.rename(ZIP)
            finally:
                handle.close()
                tmp.unlink(missing_ok=True)
    else:
        print("Dry run only. Text checked. Binary scan and ZIP verification run during --build.")
        return
    print("Verified", ZIP)


if __name__ == "__main__":
    main()
