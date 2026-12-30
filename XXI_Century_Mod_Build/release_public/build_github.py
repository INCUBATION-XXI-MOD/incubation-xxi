"""Assemble the clean public repository by whitelist (2026-12-30). Never publishes.

    python build_github.py <upstream_tree.json> <package_code_dir> <out_dir>

upstream_tree.json  GitHub API tree of n0madic/IncubationRemake (its file list)
package_code_dir    IncubationRemake-master/ taken from the last tester package
out_dir             new folder; replaced only if this script made it

A file is taken from the package when the package has it (that is the tested
code), otherwise from the working tree. Anything not listed stays out.
"""
import hashlib
import json
import pathlib
import shutil
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
BUILD = "XXI_Century_Mod_Build"
REMAKE = "IncubationRemake-master"

UP = "upstream: n0madic/IncubationRemake (MIT), possibly with XXI changes (MIT)"
XXI = "XXI addition (MIT)"
DOC = "written for this repository (MIT)"
VIDEO = "AI: Higgsfield (Nano Banana 3, Happy Wan) from XXI renders and text only (CC BY 4.0)"
IMAGE = "screenshot of the full test build, contains AI graphics (see LICENSE.md, not MIT)"

SCRIPTS = """godot_hd_sync.py xxi_build_packs.py xxi_chain.py xxi_convert_companions.py
xxi_convert_maps.py xxi_convert_units.py xxi_convert_world.py xxi_convert_maps.gd
xxi_convert_units.gd xxi_lightgen.py xxi_props_install.py xxi_props_place.py
xxi_world_install.py check_prop_glb.py hd_material.py texture_xxi.py textures.py ui_libs.py
upscale_ai.py visn.py audio_xxi.py recon_xxi.py
qa/codex_1220/package/build_package.py qa/codex_1220/package/first_run.py""".split()

# never in the public folder, whatever a list says
BANNED = {"data", "generated", ".godot", "export", "__pycache__", "backup_original",
          "baseline_root", "original_runtime", "_stare_do_usuniecia", "out"}
BAD_SUFFIX = {".orig", ".exe", ".dll", ".sav", ".zip", ".bmp", ".png", ".jpg", ".dds",
              ".glb", ".wav", ".mp3", ".ogg", ".mp4", ".pyc", ".log", ".reg", ".bak"}


def main() -> int:
    tree, package, out = (pathlib.Path(a).resolve() for a in sys.argv[1:4])
    if out.exists():
        if not (out / "MANIFEST.json").is_file() or (out / ".git").exists():
            print("refusing to replace", out)
            return 1
        shutil.rmtree(out)
    remake = ROOT / REMAKE
    upstream = [i["path"] for i in json.loads(tree.read_text("utf-8"))["tree"]
                if i["type"] == "blob"]
    plan = {}

    def add(path, rel, why):
        plan.setdefault(pathlib.PurePosixPath(rel).as_posix(), (path, why))

    missing = []
    for rel in upstream:
        source = package / rel if (package / rel).is_file() else remake / rel
        if source.is_file():
            add(source, f"{REMAKE}/{rel}", UP)
        else:
            missing.append(rel)
    known = set(upstream)
    for path in sorted(package.rglob("*")):
        rel = path.relative_to(package).as_posix()
        if path.is_file() and rel not in known:
            add(path, f"{REMAKE}/{rel}", XXI)
    extra = [p for pat in ("*.gd", "*.gd.uid") for p in (remake / "godot/tests").glob(pat)]
    extra += [remake / "godot" / n for n in ("xxi_lightgen_probe.gd", "xxi_preview.gd")]
    extra += list((remake / "godot/xxi_export").glob("*.gd"))
    for path in sorted(extra):
        rel = path.relative_to(remake).as_posix()
        if path.is_file() and rel not in known:
            add(path, f"{REMAKE}/{rel}", XXI)
    for name in SCRIPTS:
        add(ROOT / BUILD / name, f"{BUILD}/{name}", XXI)
    for path in sorted((ROOT / BUILD / "xxi_worlds").glob("*.json")):
        add(path, f"{BUILD}/xxi_worlds/{path.name}", XXI)
    videos = f"{BUILD}/xxi_runtime/live/xxi_video"
    for path in sorted((HERE / "package/cutscenes").iterdir()):
        if path.suffix == ".ogv":
            add(path, f"{videos}/{path.name}", VIDEO)
    add(HERE / "github/cutscenes/PROVENANCE.md", f"{videos}/PROVENANCE.md", VIDEO)
    for path in sorted((HERE / "github").glob("*.md")):
        add(path, path.name, DOC)
    for path in sorted((HERE / "github/images").glob("*.jpg")):
        add(path, f"docs/images/{path.name}", IMAGE)
    add(pathlib.Path(__file__).resolve(), f"{BUILD}/release_public/build_github.py", XXI)

    gone = [r for r, (p, _) in plan.items() if not p.is_file()]
    bad = [r for r in plan
           if BANNED & set(pathlib.PurePosixPath(r).parts[:-1])
           or (pathlib.PurePosixPath(r).suffix.lower() in BAD_SUFFIX
               and plan[r][1] != IMAGE)]
    count = sum(r.endswith(".ogv") for r in plan)
    print("upstream files not found locally:", missing)
    if gone or bad or count != 12:
        print("FAIL missing:", gone, "forbidden:", bad, "videos:", count)
        return 1
    files = {}
    for rel, (path, why) in sorted(plan.items()):
        target = out / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target)
        files[rel] = {"provenance": why, "size": target.stat().st_size,
                      "sha256": hashlib.sha256(target.read_bytes()).hexdigest()}
    (out / ".gitattributes").write_text("* -text\n", encoding="utf-8")
    (out / ".gitignore").write_text(
        "__pycache__/\n*.pyc\n# converted 1997 data must never be committed\n"
        "caches/\n*.sav\n", encoding="utf-8")
    (out / "MANIFEST.json").write_text(json.dumps({"files": files}, indent=1), encoding="utf-8")
    print(f"OK {len(files)} files, {sum(f['size'] for f in files.values()) / 1e6:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
