#!/usr/bin/env python
"""xxi_convert_maps.py: prebuilt block-compressed world maps (audit phase 3c, item 4), for the builder's `convert` stage.

  python xxi_convert_maps.py --inputs-json FILE --out DIR
  python xxi_convert_maps.py --materials-root=godot_hd_mat_proto --inputs-json FILE --out DIR
  python xxi_convert_maps.py --selftest

`--inputs-json` is {relative path: file} (the builder's private read-only copies): the images of the scenery pack and every mission's
`blockout.json`. The game block-compresses (S3TC) the scenery maps its shaders read as colour or as a packed mask when it loads them
(`xxi_scenery.gd` COMPRESS_SRGB / COMPRESS_GENERIC, by the shader uniform's NAME, not by the file). This stage does that work once, at build
time, with the game's own code (xxi_convert_maps.gd through qa/godot_bg.py, which calls `XxiScenery.texture_image`, the function the loader runs),
and writes `<name>.dds` (mipmaps included) for the picture `<name>.png|jpg|webp`. The loader asks for the picture, finds no file of that name
and reads the DDS of the same name: the descriptor keeps naming `<name>.png`.

Which files: only a picture that a `blockout.json` of its folder names under a uniform of the SAME block-compression treatment in every use
(the uniform tables are read from xxi_scenery.gd itself, not copied here). A picture that is named under an uncompressed uniform, under two
treatments, or by no descriptor stays as it is (the builder keeps an input for which this stage wrote no output; it is still compressed or kept
as read by the loader as before). A picture the compressor cannot take (not RGB8/RGBA8) is refused by the Godot half and stays too. Nothing is
dropped silently: the printed summary lists every file with its reason.

In material mode inputs are pack-relative (including the other component's materials.json files).
Only pictures below --materials-root can become outputs, relative to that component as usual.
"""
import argparse
import json
import os
import posixpath
import re
import subprocess
import sys
import tempfile
from pathlib import Path

H = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, H)
R = os.path.dirname(H)
GODOT_PROJECT = os.path.join(R, "IncubationRemake-master", "godot")
SCENERY_GD = os.path.join(GODOT_PROJECT, "game", "xxi_scenery.gd")
MATERIALS_GD = os.path.join(GODOT_PROJECT, "game", "xxi_materials.gd")
BG = os.path.join(H, "qa", "godot_bg.py")
SCRIPT = os.path.join(H, "xxi_convert_maps.gd")
IMAGE_EXT = (".png", ".jpg", ".jpeg", ".webp")
DESCRIPTOR = "blockout.json"


class Refuse(Exception):
    pass


def fwd(path):
    return os.path.abspath(path).replace("\\", "/")


def treatments(gd_source, where="xxi_scenery.gd"):
    """{uniform: 'srgb' | 'generic'} from the loader's COMPRESS_SRGB and COMPRESS_GENERIC."""
    out = {}
    for const, name in (("COMPRESS_SRGB", "srgb"), ("COMPRESS_GENERIC", "generic")):
        m = re.search(r"^const %s: Array\[String\] = \[([^\]]*)\]" % const, gd_source, re.M)
        if not m:
            raise Refuse(f"{where}: the constant {const} was not found (the converter reads the treatment tables from it)")
        for uniform in re.findall(r'"([^"]+)"', m.group(1)):
            if uniform in out:
                raise Refuse(f"{where}: the uniform {uniform} is in two compression tables")
            out[uniform] = name
    return out


def tex_uses(doc, where):
    """[(uniform, file text)] of every "tex:<file>" value of a descriptor. The loader reads them only as a value of a uniform of a material
    (`params`, `_param`), so one anywhere else (a list, a bare value) is a shape this converter does not know: refused by name."""
    out = []

    def walk(x, key, parent_is_dict):
        if isinstance(x, dict):
            for k, v in x.items():
                walk(v, k, True)
        elif isinstance(x, list):
            for v in x:
                walk(v, None, False)
        elif isinstance(x, str) and x.startswith("tex:"):
            if not parent_is_dict or key is None:
                raise Refuse(f"{where}: a tex: value inside a list ({x!r}); the converter knows tex: only as a named uniform")
            out.append((key, x[4:]))
    walk(doc, None, False)
    return out


def material_tables(source):
    """Map key -> treatment for each of the loader's file tables, including its EMISSIVE constant."""
    compress = treatments(source, "xxi_materials.gd")
    tables = {}
    for name in ("PAGE", "DETAIL", "SCENERY", "PROP", "PROP_MODEL"):
        block = re.search(r"^const %s_MAPS: Dictionary = \{(.*?)^\}" % name, source, re.M | re.S)
        if not block:
            raise Refuse(f"xxi_materials.gd: missing {name}_MAPS")
        table = tables[name] = {}
        for line in block.group(1).splitlines():
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            match = re.match(r'\s*(?:"([^"]+)"|(EMISSIVE)):\s*\[?"([^"]+)"', line)
            if not match:
                raise Refuse(f"xxi_materials.gd: unknown {name}_MAPS row {line!r}")
            key, _, uniform = match.groups()
            key = key or "emissive"
            if name == "PROP_MODEL":  # _prop_model_material explicitly selects a source, even for emissive.
                table[key] = "srgb" if key == "albedo" else "generic"
            else:
                table[key] = compress.get(uniform, "as read")
    return tables


def material_uses(doc, where, tables):
    """Mirror pick_round and the four map readers. Paths are resolved only against the supplied plan."""
    def obj(value):
        return value if isinstance(value, dict) else {}

    rounds = [(int(k[1:]), v) for k, v in obj(doc).items() if re.fullmatch(r"r\+?[0-9]+", k)
              and any("layers" in obj(entry) for entry in obj(v).values())]
    if not rounds:
        raise Refuse(f"{where}: no material round with layers")
    entries = max(rounds, key=lambda pair: pair[0])[1]

    def maps(files, table):
        for key, path in obj(files).items():
            if key in tables[table] and isinstance(path, str) and path.lower().endswith(IMAGE_EXT):
                yield posixpath.normpath(posixpath.join(posixpath.dirname(where), path)), tables[table][key]

    def layer(entry, name):
        return obj(obj(obj(entry).get("layers")).get(name)).get("files")

    for key, entry in entries.items():
        if key == "props":
            for prop in obj(entry).values():
                yield from maps(layer(prop, "page"), "PROP")
        elif key == "prop_models":
            for model in obj(entry).values():
                variants = obj(model).get("variants")
                if isinstance(variants, list):
                    for variant in variants:
                        yield from maps(variant, "PROP_MODEL")
        elif obj(entry).get("form") == "scenery":
            yield from maps(layer(entry, "page"), "SCENERY")
        elif obj(entry).get("form") == "page":
            yield from maps({"emissive": obj(layer(entry, "page")).get("emissive")}, "PAGE")
        else:  # implicit form is layered if there is any map besides emissive
            yield from maps(layer(entry, "page"), "PAGE")
            yield from maps(layer(entry, "detail"), "DETAIL")


def plan(mapping, table, materials=False):
    """({image rel: treatment}, [notes]): the pictures to compress and why each other one stays."""
    uses = {}
    for rel in sorted(mapping):
        if posixpath.basename(rel) != ("materials.json" if materials else DESCRIPTOR):
            continue
        folder = posixpath.dirname(rel)
        try:
            doc = json.loads(Path(mapping[rel]).read_bytes().decode("utf-8"))
        except (OSError, ValueError) as e:
            raise Refuse(f"{rel}: {e}")
        if materials:
            for target, kind in material_uses(doc, rel, table):
                uses.setdefault(target, set()).add(kind)
            continue
        for uniform, file in tex_uses(doc, rel):
            target = posixpath.normpath(posixpath.join(folder, file))
            uses.setdefault(target, set()).add(table.get(uniform, "as read"))
    chosen, notes = {}, []
    stems = {}
    for rel in sorted(mapping):
        if not rel.lower().endswith(IMAGE_EXT):
            continue
        got = uses.get(rel)
        if got is None:
            notes.append(f"{rel}: named by no descriptor, kept" if materials else f"{rel}: named by no descriptor of its folder, kept")
        elif got == {"srgb"} or got == {"generic"}:
            stem = posixpath.splitext(rel)[0]
            if stem in stems:
                raise Refuse(f"{rel} and {stems[stem]} would both become {stem}.dds")
            stems[stem] = rel
            chosen[rel] = next(iter(got))
        else:
            notes.append(f"{rel}: used as {sorted(got)}, kept")
    if materials:
        # "replaced" drops by stem. Never lose an unselected sibling of another extension.
        for rel in mapping:
            stem = posixpath.splitext(rel)[0]
            if rel.lower().endswith(IMAGE_EXT) and stem in stems and stems[stem] != rel:
                raise Refuse(f"{rel} shares the output stem of {stems[stem]}")
    return chosen, notes


def run_godot(todo, out, work):
    listing = os.path.join(work, "maps.json")
    report = os.path.join(work, "report.json")
    Path(listing).write_text(json.dumps(todo, indent=1, sort_keys=True) + "\n", encoding="utf-8")
    cmd = [sys.executable, BG, "--path", fwd(GODOT_PROJECT), "--resolution", "640x480", "--script", fwd(SCRIPT), "--",
           "--list=" + fwd(listing), "--out=" + fwd(out), "--report=" + fwd(report)]
    log = os.path.join(work, "godot.log")
    with open(log, "w", encoding="utf-8") as f:
        code = subprocess.call(cmd, stdout=f, stderr=subprocess.STDOUT)
    text = open(log, encoding="utf-8", errors="replace").read()
    bad = [l for l in text.splitlines() if l.startswith("SCRIPT ERROR") or l.startswith("ERROR")]
    fails = [l for l in text.splitlines() if l.startswith("xxi_convert_maps FAIL")]
    if code != 0 or "xxi_convert_maps done, 0 failures" not in text or bad or fails:
        raise Refuse("the Godot half failed (exit %d)\n%s" % (code, "\n".join((fails + bad)[:8])))
    return json.loads(Path(report).read_text(encoding="utf-8"))


def run_stage(inputs_json, out, materials_root=None):
    try:
        mapping = json.loads(Path(inputs_json).read_bytes().decode("utf-8"))
    except (OSError, ValueError) as e:
        raise Refuse(f"--inputs-json {inputs_json}: {e}")
    if not isinstance(mapping, dict) or not mapping:
        raise Refuse("--inputs-json must be a non-empty object {relative path: file}")
    for rel in mapping:
        parts = rel.split("/")
        if rel.startswith("/") or "\\" in rel or ":" in rel or any(p in ("", ".", "..") for p in parts):
            raise Refuse(f"input path {rel!r} is not a plain relative path")
    if materials_root is None:
        table = treatments(Path(SCENERY_GD).read_text(encoding="utf-8"))
        chosen, notes = plan(mapping, table)
    else:
        prefix = materials_root + "/"
        tables = material_tables(Path(MATERIALS_GD).read_text(encoding="utf-8"))
        chosen, notes = plan(mapping, tables, materials=True)
        if any(not rel.startswith(prefix) for rel in chosen):
            raise Refuse(f"material picture outside {materials_root!r}")
        chosen = {rel[len(prefix):]: kind for rel, kind in chosen.items()}
        mapping = {rel[len(prefix):]: path for rel, path in mapping.items() if rel.startswith(prefix)}
    out = Path(out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    made = 0
    if chosen:
        todo = {rel: {"src": mapping[rel], "source": kind} for rel, kind in sorted(chosen.items())}
        work = Path(tempfile.mkdtemp(prefix="xxi_maps_", dir=os.getcwd()))
        try:
            report = run_godot(todo, out, str(work))
        finally:
            for f in work.glob("*"):
                f.unlink()
            work.rmdir()
        for rel in sorted(todo):
            got = report.get(rel)
            dds = out / (posixpath.splitext(rel)[0] + ".dds")
            if got is None:
                raise Refuse(f"{rel}: the Godot half reported nothing")
            if got.get("status") == "kept":
                if dds.exists():
                    raise Refuse(f"{rel}: kept by the Godot half yet {dds.name} exists")
                notes.append(f"{rel}: {got.get('reason')}, kept")
            elif got.get("status") == "dds":
                head = dds.read_bytes()[:128]
                if head[:4] != b"DDS ":
                    raise Refuse(f"{rel}: {dds.name} is not a DDS file")
                made += 1
            else:
                raise Refuse(f"{rel}: unknown status {got.get('status')!r}")
    print("xxi_convert_maps: %d DDS written, %d pictures kept as they are" % (made, len(notes)))
    for n in notes:
        print("  " + n)
    return 0


def selftest():
    n_ok = 0

    def check(name, cond):
        nonlocal n_ok
        if not cond:
            print("FAIL", name)
            raise SystemExit(1)
        n_ok += 1
        print("  ok  ", name)

    def refuses(fn, word):
        try:
            fn()
        except Refuse as e:
            return word in str(e)
        return False
    table = treatments(Path(SCENERY_GD).read_text(encoding="utf-8"))
    check("tables read from xxi_scenery.gd", table.get("t_paint") == "srgb" and table.get("msk") == "generic" and table.get("d_trf") is None)
    check("a gd file without the constant is refused by name", refuses(lambda: treatments("const X := 1\n"), "COMPRESS_SRGB"))
    check("a uniform in both tables is refused", refuses(
        lambda: treatments('const COMPRESS_SRGB: Array[String] = ["a"]\nconst COMPRESS_GENERIC: Array[String] = ["a"]\n'), "two compression tables"))
    with tempfile.TemporaryDirectory() as td:
        td = Path(td)

        def put(rel, data=b"x"):
            p = td / rel
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(data if isinstance(data, bytes) else json.dumps(data).encode())
            return str(p)
        m = {
            "M1/blockout.json": put("M1/blockout.json", {"materials": {"a": {"params": {"t_paint": "tex:p.png", "msk": "tex:m.png", "d_trf": "tex:t.png", "d_msk": "tex:s.png"}},
                                                                       "b": {"params": {"msk": "tex:s.png", "other": "tex:u.png"}}}}),
            "M1/p.png": put("M1/p.png"), "M1/m.png": put("M1/m.png"), "M1/t.png": put("M1/t.png"), "M1/s.png": put("M1/s.png"),
            "M1/u.png": put("M1/u.png"), "M1/lone.jpg": put("M1/lone.jpg"),
        }
        chosen, notes = plan(m, table)
        check("colour and mask maps are chosen with their treatment", chosen == {"M1/p.png": "srgb", "M1/m.png": "generic", "M1/s.png": "generic"})
        check("an uncompressed uniform keeps its picture", any("M1/t.png" in n and "as read" in n for n in notes))
        check("a picture under no descriptor stays", any("M1/lone.jpg" in n and "no descriptor" in n for n in notes))
        m2 = dict(m)
        m2["M2/blockout.json"] = put("M2/blockout.json", {"x": {"params": {"t_paint_n": "tex:../M1/p.png"}}})
        chosen2, notes2 = plan(m2, table)
        check("one file under two treatments (another folder's descriptor, ../) stays", "M1/p.png" not in chosen2 and any("M1/p.png" in n and "srgb" in n for n in notes2))
        m3 = dict(m)
        m3["M3/blockout.json"] = put("M3/blockout.json", {"x": {"params": {"v": ["tex:z.png"]}}})
        check("a tex: value inside a list is refused", refuses(lambda: plan(m3, table), "inside a list"))
        m4 = dict(m)
        m4["M1/blockout.json"] = put("M1/blockout.json", {"params": {"t_paint": "tex:p.png", "msk": "tex:p.jpg"}})
        m4["M1/p.jpg"] = put("M1/p.jpg")
        check("two pictures of one stem are refused", refuses(lambda: plan(m4, table), "would both become"))
        bad = put("bad/blockout.json", b"{ not json")
        check("a descriptor that is not JSON is refused by name", refuses(lambda: plan({"bad/blockout.json": bad}, table), "bad/blockout.json"))

        tables = material_tables(Path(MATERIALS_GD).read_text(encoding="utf-8"))
        check("missing material table is refused", refuses(lambda: material_tables(
            Path(MATERIALS_GD).read_text(encoding="utf-8").replace("const PROP_MAPS:", "const OLD_MAPS:")), "PROP_MAPS"))

        def page(**files):
            return {"layers": {"page": {"files": files}}}

        root = "set/materials.json"
        mission = "set/missions/M/materials.json"
        pictures = ["a.png", "n.jpg", "m.webp", "em.png", "p.png", "pm.jpeg", "pm_em.png", "d.png", "v.png", "mixed.png", "old.png"]
        mm = {"maps/" + name: put("maps/" + name) for name in pictures}
        mm[root] = put(root, {"r9": {"x": page(normal="../maps/old.png")}, "r12": {
            "x": {"layers": {"page": {"files": {"albedo": "../maps/a.png", "roughness_offset": "../maps/v.png",
                                                "normal": "../maps/mixed.png"}},
                             "detail": {"files": {"normal": "../maps/d.png", "albedo": "../maps/em.png"}}}},
            "props": {"steel": page(albedo="../maps/p.png", normal="../maps/n.jpg")},
            "prop_models": {"box": {"variants": [{"albedo": "../maps/pm.jpeg", "emissive": "../maps/pm_em.png"}]}}},
            "r13": {"old": {"maps": {}}}})
        mm[mission] = put(mission, {"r15": {"y": dict(page(albedo="../../../maps/mixed.png", masks="../../../maps/m.webp",
                                                           emissive="../../../maps/em.png", normal="../../../maps/n.jpg"), form="scenery"),
                                          "z": dict(page(normal="../../../maps/old.png"), form="page"),
                                          "local": page(normal="maps/old.png")}})
        picked, kept = plan(mm, tables, materials=True)
        check("root and mission paths, highest layered round, page/detail, scenery, props and model variants",
              picked == {"maps/a.png": "srgb", "maps/n.jpg": "generic", "maps/d.png": "generic",
                         "maps/m.webp": "generic", "maps/pm.jpeg": "srgb", "maps/pm_em.png": "generic"})
        check("mixed treatment, value maps, prop albedo and unused files stay raw", len(kept) == 5 and
              any("mixed.png" in n and "generic" in n and "srgb" in n for n in kept))
        check("a selected and unselected same-stem picture cannot both be dropped",
              refuses(lambda: plan({**mm, "maps/a.jpg": put("maps/a.jpg")}, tables, True), "shares the output stem"))
        check("missing layered round names the descriptor", refuses(
            lambda: plan({root: put(root, {"r1": {}})}, tables, True), root))
    print(f"xxi_convert_maps --selftest: {n_ok} checks passed")
    return 0


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--inputs-json")
    ap.add_argument("--materials-root")
    ap.add_argument("--out")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args(argv[1:])
    try:
        if a.selftest:
            return selftest()
        if not (a.inputs_json and a.out):
            ap.error("needs --inputs-json and --out")
        return run_stage(a.inputs_json, a.out, a.materials_root)
    except Refuse as e:
        print(f"REFUSED: {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
