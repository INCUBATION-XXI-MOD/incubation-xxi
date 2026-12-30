"""xxi_props_install.py -- install (or undo) the hall props set b1 in the XXI look's material round.

Sprint 114's round b1 (owner-approved for the first showcase): replacement models for the four A00 hall special
objects L042EA00 / L046EA00 / L047EA00 / L052EA00 (prop_models records, drawn by the scenery prop route of sprint 116,
`Scenery.set_xxi_materials`). The install
  1. copies the pack (qa/sprint114/build/b1: 4 glb, 13 maps, its source record sources.json) to
     godot_hd_mat_proto/props_b1/ and writes props_b1/INSTALL.json (what was installed, sha256 of every file);
  2. keeps a restore copy of the round's index, godot_hd_mat_proto/r11_hall/materials.json.pre_props_b1;
  3. adds the four records under `r11.prop_models` in godot_hd_mat_proto/r11_hall/materials.json (the round
     Podglad_XXI.cmd starts with), paths relative to r11_hall/ (../props_b1/...).
Presentation only: read only with --xxi-light and --xxi-mat (the XXI look); the look off and ORIGINAL never read it.
`--xxi-off=propmdl` turns the replacements off at run time.

Every step is hash-checked: the index must be the known pre-install file (or exactly the installed one), the pack
must match its source record, an installed file is removed by undo only when its hash is the installed one.
Note: r11_hall/mk_r11.py rewrites materials.json without the records. The bytes then match neither the pinned
pre-install file nor INSTALL.json, so `install`, `undo` and `status` all REFUSE and write nothing. To go on: either
restore the index from r11_hall/materials.json.pre_props_b1 by hand (then `install` re-adds the records), or
regenerate with mk_r11.py from the pinned sources (the pinned pre-install hash only matches that exact output) and
run `install`; if the rewrite differs, re-pin INDEX_PRE_SHA256 after review. An interrupted install or undo (index
still the pre-install file, leftover pack files or *.tmp_install) is completed by running either again.
`selftest` checks all of this on a temporary fake copy and never touches the real folders.

usage (from anywhere):
  python XXI_Century_Mod_Build/xxi_props_install.py status
  python XXI_Century_Mod_Build/xxi_props_install.py install [--dry-run]
  python XXI_Century_Mod_Build/xxi_props_install.py undo [--dry-run]
  python XXI_Century_Mod_Build/xxi_props_install.py selftest
"""
import hashlib
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent                      # XXI_Century_Mod_Build
SRC = HERE / "qa" / "sprint114" / "build" / "b1"            # the pack of record
RECORDS = HERE / "qa" / "sprint114" / "tmp" / "models_b1.json"
MAT = HERE / "godot_hd_mat_proto"
INDEX = MAT / "r11_hall" / "materials.json"
RESTORE = MAT / "r11_hall" / "materials.json.pre_props_b1"
DEST = MAT / "props_b1"
MANIFEST = DEST / "INSTALL.json"
ROUND = "r11"
KEY = "prop_models"
REL = "../props_b1/"                                         # DEST as seen from INDEX's folder

# Pinned: the round's index as mk_r11.py wrote it (sprint 23), the pack's source record, the records file.
INDEX_PRE_SHA256 = "32eb50f091f54f0f654e037daccb633169b640c4f7897b20fd8e5d3f5ced205a"
SOURCES_SHA256 = "4955654cf1bca40d441687a3ee08a82e2169a58df08a943212f8cb79788ce0a3"
RECORDS_SHA256 = "e05582277402b34a58bff9538231a44e61d25e6cbc24285e6894080cc1a9c193"
PROTOTYPES = ("L042EA00.3DI", "L046EA00.3DI", "L047EA00.3DI", "L052EA00.3DI")
MAP_KEYS = ("albedo", "normal", "masks", "emissive", "mesh")


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def dump(doc):
    return (json.dumps(doc, indent=1) + "\n").encode("utf-8")   # mk_r11.py's format, byte for byte


def fail(msg):
    sys.exit("REFUSED: " + msg)


def pack(where=None):
    """The pack's files {name: sha256} from its source record, checked against the files in `where`."""
    where = where or SRC
    src_rec = where / "sources.json"
    if not src_rec.is_file() or sha256(src_rec) != SOURCES_SHA256:
        fail(f"{src_rec} is not the pinned source record")
    outputs = json.loads(src_rec.read_text(encoding="utf-8"))["outputs"]
    for name, digest in outputs.items():
        if not (where / name).is_file() or sha256(where / name) != digest:
            fail(f"{where / name} differs from its source record")
    files = dict(outputs)
    files["sources.json"] = SOURCES_SHA256
    return files


def records(files):
    """The four records with their paths re-rooted on DEST (relative to the index's folder)."""
    if not RECORDS.is_file() or sha256(RECORDS) != RECORDS_SHA256:
        fail(f"{RECORDS} is not the pinned records file")
    doc = json.loads(RECORDS.read_text(encoding="utf-8"))
    if tuple(sorted(doc)) != PROTOTYPES:
        fail(f"{RECORDS} holds {sorted(doc)}")
    src = SRC.as_posix()

    def reroot(path):
        name = path[len(src) + 1:] if path.startswith(src + "/") else None
        if name is None or "/" in name or name not in files:
            fail(f"record path {path} is not a file of the pack")
        return REL + name

    out = {}
    for proto in PROTOTYPES:
        rec = json.loads(json.dumps(doc[proto]))
        rec["mesh"] = reroot(rec["mesh"])
        for variant in rec["variants"]:
            for k in list(variant):
                if k not in MAP_KEYS:
                    fail(f"{proto}: unknown variant key {k}")
                variant[k] = reroot(variant[k])
        rec["source"] = rec.get("source", "") + "; installed by xxi_props_install.py (props_b1/INSTALL.json)"
        out[proto] = rec
    return out


def installed_index(pre_bytes, recs):
    doc = json.loads(pre_bytes)
    if dump(doc) != pre_bytes:
        fail("the pre-install index does not round-trip byte for byte")
    entries = doc.get(ROUND)
    if not isinstance(entries, dict) or KEY in entries:
        fail(f"index has no round `{ROUND}` or already carries `{KEY}`")
    entries[KEY] = recs
    return dump(doc)


def known_files():
    """{name: sha256} of the pack from its pinned source record (the qa pack, else the installed copy), or {}."""
    for where in (SRC, DEST):
        rec = where / "sources.json"
        if rec.is_file() and sha256(rec) == SOURCES_SHA256:
            files = dict(json.loads(rec.read_text(encoding="utf-8"))["outputs"])
            files["sources.json"] = SOURCES_SHA256
            return files
    return {}


def read_manifest():
    try:
        doc = json.loads(MANIFEST.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        fail(f"{MANIFEST} cannot be read ({e})")
    return doc if isinstance(doc, dict) else fail(f"{MANIFEST} is not an object")


def state():
    """('none', leftovers) or ('installed', files); a refusal for anything else. Neither needs the records file;
    once installed, status and undo need no qa pack either (they check against INSTALL.json).
    leftovers: pack files already in DEST with their pinned hash (an interrupted install or undo, or the index
    rewritten by mk_r11.py): install completes over them, undo removes them."""
    cur_sha = sha256(INDEX)
    if RESTORE.exists() and sha256(RESTORE) != INDEX_PRE_SHA256:
        fail(f"{RESTORE} exists but is not the pre-install index")
    if cur_sha == INDEX_PRE_SHA256:
        if not DEST.is_dir():
            return "none", []
        known = known_files()
        left, bad = [], []
        for f in sorted(DEST.iterdir()):
            if f.name == MANIFEST.name or is_partial(f) or (f.is_file() and known.get(f.name) == sha256(f)):
                left.append(f.name)
            else:
                bad.append(f.name)
        if bad:
            fail(f"index not installed but {DEST} holds files that are not the pack: {bad}")
        return "none", left
    if not MANIFEST.is_file():
        fail(f"{INDEX} is not the known pre-install index and there is no {MANIFEST}")
    manifest = read_manifest()
    files = pack(DEST)
    if manifest.get("files_sha256") != files or cur_sha != manifest.get("index_post_sha256") or not RESTORE.is_file():
        fail("installed state does not match INSTALL.json (index, files or restore copy changed)")
    return "installed", files


def is_partial(f):
    """A half-written copy left by an interrupted write_atomic (never read by the game)."""
    return f.is_file() and f.name.endswith(".tmp_install")


def write_atomic(path, blob):
    tmp = path.with_name(path.name + ".tmp_install")
    tmp.write_bytes(blob)
    os.replace(tmp, path)


def install(dry):
    st, info = state()
    if st == "installed":
        print("already installed: nothing to do")
        return
    files = pack()
    recs = records(files)
    pre = INDEX.read_bytes()
    post = installed_index(pre, recs)
    steps = [f"copy {len(files)} files {SRC} -> {DEST}" + (f" ({len(info)} already there)" if info else "")]
    if not RESTORE.exists():
        steps.append(f"keep restore copy {RESTORE}")
    steps += [f"write {MANIFEST}", f"add {len(recs)} records under {ROUND}.{KEY} in {INDEX}"]
    for s in steps:
        print(("DRY-RUN " if dry else "") + s)
    if dry:
        return
    DEST.mkdir(exist_ok=True)
    for name, digest in files.items():
        blob = (SRC / name).read_bytes()
        if hashlib.sha256(blob).hexdigest() != digest:
            fail(f"{SRC / name} changed while installing (index untouched; run install again)")
        write_atomic(DEST / name, blob)
    if not RESTORE.exists():
        write_atomic(RESTORE, pre)
    manifest = {
        "schema": "xxi.props_install/1",
        "set": "b1",
        "sprint": 114,
        "approved": "owner, first showcase (hall props set b1)",
        "from": "XXI_Century_Mod_Build/qa/sprint114/build/b1 (source record: sources.json here)",
        "index": "godot_hd_mat_proto/r11_hall/materials.json",
        "index_pre_sha256": INDEX_PRE_SHA256,
        "index_post_sha256": hashlib.sha256(post).hexdigest(),
        "restore_copy": "godot_hd_mat_proto/r11_hall/materials.json.pre_props_b1",
        "prototypes": list(PROTOTYPES),
        "files_sha256": files,
        "undo": "python XXI_Century_Mod_Build/xxi_props_install.py undo",
    }
    write_atomic(MANIFEST, dump(manifest))
    write_atomic(INDEX, post)          # last: until here the index is the 1997-props one
    assert state()[0] == "installed"
    print("installed")


def undo(dry):
    st, info = state()
    if st == "none" and not info and not DEST.is_dir():
        print("not installed: nothing to do")
        return
    steps = ([f"restore {INDEX} from {RESTORE} (the copy is kept)"] if st == "installed" else []) + [
        f"remove the installed files from {DEST} (hash-checked), then the empty folder"]
    for s in steps:
        print(("DRY-RUN " if dry else "") + s)
    if dry:
        return
    if st == "installed":
        write_atomic(INDEX, RESTORE.read_bytes())
    known = known_files()
    for f in sorted(DEST.iterdir()):
        if f.name != MANIFEST.name and (is_partial(f) or (f.is_file() and known.get(f.name) == sha256(f))):
            f.unlink()
    if MANIFEST.is_file():
        MANIFEST.unlink()
    left = sorted(p.name for p in DEST.iterdir())
    if left:
        print(f"kept unexpected files in {DEST}: {left}")
    else:
        DEST.rmdir()
    assert sha256(INDEX) == INDEX_PRE_SHA256
    print("undone")


def selftest():
    """All cases on a temporary fake look folder and fake pack; the module's roots and pins are swapped for the
    run and restored afterwards, the real godot_hd_mat_proto/ is never opened."""
    names = ["SRC", "RECORDS", "MAT", "INDEX", "RESTORE", "DEST", "MANIFEST",
             "INDEX_PRE_SHA256", "SOURCES_SHA256", "RECORDS_SHA256"]
    g = globals()
    saved = {n: g[n] for n in names}
    tmp = Path(tempfile.mkdtemp(prefix="xxi_props_selftest_"))
    n_ok = [0]

    def ok(cond, label):
        if not cond:  # explicit raise: a bare assert is stripped by python -O
            raise AssertionError("selftest FAIL: " + label)
        n_ok[0] += 1
        print("  ok  " + label)

    def snap():
        return {p.relative_to(tmp).as_posix(): p.read_bytes() for p in sorted(tmp.rglob("*")) if p.is_file()}

    def refuses(fn, label):
        before = snap()
        try:
            fn(False)
        except SystemExit as e:
            ok(str(e).startswith("REFUSED") and snap() == before, label + " (refused, nothing written)")
            return
        ok(False, label + " (expected a refusal)")

    try:
        # fake pack: three files + source record
        src = tmp / "pack"
        src.mkdir()
        blobs = {"a.glb": b"glb-a", "b.png": b"png-b", "c.png": b"png-c"}
        for k, v in blobs.items():
            (src / k).write_bytes(v)
        src_rec = json.dumps({"outputs": {k: hashlib.sha256(v).hexdigest() for k, v in blobs.items()}}).encode()
        (src / "sources.json").write_bytes(src_rec)
        # fake records: the four prototypes, paths under the fake pack
        recs = {p: {"mesh": f"{src.as_posix()}/a.glb", "source": "fake",
                    "variants": [{"albedo": f"{src.as_posix()}/b.png", "normal": f"{src.as_posix()}/c.png"}]}
                for p in PROTOTYPES}
        rec_blob = json.dumps(recs).encode()
        (tmp / "models.json").write_bytes(rec_blob)
        # fake look folder with a pre-install index
        mat = tmp / "look"
        (mat / "r11_hall").mkdir(parents=True)
        pre = dump({ROUND: {"other": {"k": 1}}})
        (mat / "r11_hall" / "materials.json").write_bytes(pre)
        g.update(SRC=src, RECORDS=tmp / "models.json", MAT=mat, INDEX=mat / "r11_hall" / "materials.json",
                 RESTORE=mat / "r11_hall" / "materials.json.pre_props_b1", DEST=mat / "props_b1",
                 MANIFEST=mat / "props_b1" / "INSTALL.json", INDEX_PRE_SHA256=hashlib.sha256(pre).hexdigest(),
                 SOURCES_SHA256=hashlib.sha256(src_rec).hexdigest(), RECORDS_SHA256=hashlib.sha256(rec_blob).hexdigest())

        print("case 1: install from clean")
        ok(state() == ("none", []), "clean state is none")
        install(True)
        ok(INDEX.read_bytes() == pre and not DEST.exists(), "dry run writes nothing")
        install(False)
        ok(state()[0] == "installed", "state installed")
        ok(RESTORE.read_bytes() == pre, "restore copy equals the pre-install index")
        post = json.loads(INDEX.read_bytes())[ROUND][KEY]
        ok(sorted(post) == sorted(PROTOTYPES) and post[PROTOTYPES[0]]["mesh"] == REL + "a.glb",
           "four records added, paths re-rooted")
        ok(sorted(p.name for p in DEST.iterdir()) == sorted(list(blobs) + ["sources.json", "INSTALL.json"]),
           "pack and manifest copied, no temp files")

        print("case 2: install again is a no-op, restore copy kept")
        RESTORE.write_bytes(pre)
        os.utime(RESTORE, (1, 1))
        before = snap()
        stamp = RESTORE.stat().st_mtime
        install(False)
        ok(snap() == before and RESTORE.stat().st_mtime == stamp, "second install changes nothing")

        print("case 3: undo restores the pre-install file byte for byte")
        undo(True)
        ok(state()[0] == "installed", "undo dry run changes nothing")
        undo(False)
        ok(INDEX.read_bytes() == pre, "index byte-identical to the pre-install file")
        ok(not DEST.exists() and RESTORE.read_bytes() == pre, "pack removed, restore copy kept")
        ok(state() == ("none", []), "state none after undo")

        print("case 4: unexpected index change is refused, nothing written")
        install(False)
        good = INDEX.read_bytes()
        INDEX.write_bytes(good + b" ")
        refuses(install, "install with a changed index")
        refuses(undo, "undo with a changed index")
        INDEX.write_bytes(good)
        undo(False)
        INDEX.write_bytes(pre + b" ")                      # clean state, index neither pre nor installed
        refuses(install, "install over an unknown index (no manifest)")
        refuses(undo, "undo over an unknown index (no manifest)")
        INDEX.write_bytes(pre)

        print("case 5: undo refuses when the restore copy is missing")
        install(False)
        RESTORE.unlink()
        refuses(undo, "undo without the restore copy")
        RESTORE.write_bytes(pre)
        undo(False)
        ok(INDEX.read_bytes() == pre and not DEST.exists(), "back to clean")

        print("case 6: interrupted install is recoverable")
        DEST.mkdir()
        (DEST / "a.glb").write_bytes(blobs["a.glb"])               # complete file
        (DEST / "b.png.tmp_install").write_bytes(blobs["b.png"][:2])  # half-written
        RESTORE.unlink()
        ok(state() == ("none", ["a.glb", "b.png.tmp_install"]), "leftovers seen as an interrupted install")
        install(False)
        ok(state()[0] == "installed" and INDEX.read_bytes() != pre, "install completed over the leftovers")
        ok(not list(DEST.glob("*.tmp_install")) and (DEST / "b.png").read_bytes() == blobs["b.png"],
           "partial replaced by the full file")
        undo(False)
        ok(INDEX.read_bytes() == pre and not DEST.exists(), "undo after recovery restores the index")
        DEST.mkdir()                                             # interrupted undo-style leftovers too
        (DEST / "c.png").write_bytes(blobs["c.png"])
        (DEST / "x.tmp_install").write_bytes(b"h")
        undo(False)
        ok(not DEST.exists() and INDEX.read_bytes() == pre, "undo clears leftovers of an interrupted run")
    finally:
        g.update(saved)
        shutil.rmtree(tmp, ignore_errors=True)
    ok(not tmp.exists(), "temporary folder removed")
    print(f"selftest: PASS ({n_ok[0]} checks)")


def main(argv):
    args = [a for a in argv if a != "--dry-run"]
    dry = len(args) != len(argv)
    if args == ["selftest"] and not dry:
        selftest()
    elif args == ["status"]:
        st, info = state()
        print(st + (f" (leftover pack files in {DEST}: {len(info)}; install completes, undo removes)"
                    if st == "none" and info else ""))
    elif args == ["install"]:
        install(dry)
    elif args == ["undo"]:
        undo(dry)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
