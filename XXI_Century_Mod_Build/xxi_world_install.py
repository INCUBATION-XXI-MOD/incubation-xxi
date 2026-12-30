"""xxi_world_install.py -- install (or take back out) one finished world of the XXI look, by command (sprint 186).

A world = a manifest `xxi_worlds/<WORLD>.json` (schema xxi.world/1): per mission one scenery pack folder (a scratch pack of qa/, the
`_C_<id>` folder inside it) and optionally one props folder (placements.json + kit). `install` writes, under a target root
(default: this game folder), ONLY these places and keeps a full undo record:
  new pack     XXI_Century_Mod_Build/xxi_scenery_pack/<installed pack name><pack_suffix>/  = the installed pack (byte-identical files)
               + the mission folders + its three pack-level files extended (scenery.json, source.json, SOURCES.md)
  look part    XXI_Century_Mod_Build/xxi_look.json: part `scenery`: --xxi-scenery= <installed> -> <new>, note extended (other parts byte-same)
  props        XXI_Century_Mod_Build/godot_hd/props/<props_kit>/*.glb + source.json, rows merged into props/placements.json,
               props/props_record.json updated (the format `godot_hd_sync.py check --hd` tests); kit files of different content
               under one name are told apart (name_v2.glb), rows are rewritten to the installed names
  undo data    XXI_Century_Mod_Build/xxi_world_<WORLD>.json + xxi_world_<WORLD>/ (pre-images). Keep them.
  untouched    the installed pack and every earlier undo record, every game file, the cache, ORIGINAL (sha1 checked before and after).
It REFUSES (exit 3, nothing written) when: the manifest or a pinned source changed, a mission is already in the installed pack or in the
props rows, the props kit exists, the look is not in the json.dumps(indent=1) style, props exist without a props_record.json, a row breaks the
placement rules of its real map or the GLB limits, or the world is installed already. A failure half way rolls everything back.
Presentation only: read only at the XXI (HD ENHANCED) start; `--xxi-off=scenery` / `--xxi-off=props` / preset 0 leave it out.
Undo: `undo` of this world BEFORE the undo of any install made after it; `undo` refuses when the look, the pack, the props files or
props/placements.json are not as the install left them. The `props` command of godot_hd_sync.py would delete this world's kit as stale
(it only knows its own source folder): never run it on a tree that holds a world install.

  python xxi_world_install.py plan    --world A00 [--target DIR]            read only; what would be written, or why refused
  python xxi_world_install.py install --world A00 [--target DIR] [--link] --yes
  python xxi_world_install.py undo    --world A00 [--target DIR] --yes      (without --yes: checks only)
  python xxi_world_install.py status  --world A00 [--target DIR]            installed? files as recorded?
  python xxi_world_install.py pin     --world A00                           (re)writes the source hashes of the manifest
  python xxi_world_install.py scratch --target DIR                          a scratch target: look + the installed pack, no props
  python xxi_world_install.py selftest --world A00 [--target DIR]           scratch + install + status + undo, byte-identical check
Patch worlds (sprint 197): a mission entry with `"replace": true` REPLACES a mission that is already in the installed pack (the new pack holds the new
mission folder instead of the old one; every other mission byte-identical; the installed pack itself is never touched). Such an entry carries no props
(the props rows of the mission stay as they are) and must name a mission that is in the installed pack. Install/undo/status are the same commands,
undo order unchanged (the patch world comes out first).
--link: unchanged files of the installed pack are hard-linked into the new pack (no second 370 MB copy; same drive; the pack is
never edited in place). Exit codes: 0 ok, 2 usage, 3 refused."""
import hashlib
import json
import os
import shutil
import sys
import tempfile
import time
from pathlib import Path

sys.dont_write_bytecode = True                       # plan/status write nothing, not even __pycache__
HERE = Path(__file__).resolve().parent                      # XXI_Century_Mod_Build
XB = "XXI_Century_Mod_Build"
WORLDS = HERE / "xxi_worlds"
LOOK = XB + "/xxi_look.json"
PACKS = XB + "/xxi_scenery_pack"
PROPS = XB + "/godot_hd/props"
ORIGINAL = ["Launcher.exe", "Incubation.exe", XB + "/Play_Original_1997.cmd", XB + "/original_runtime"]
SCHEMA = "xxi.world/1"
RECORD_SCHEMA = "xxi.world_install/1"
PROPS_SCHEMA, PROPS_RECORD_SCHEMA, PROP_SOURCE_SCHEMA = "xxi.hd_props/1", "xxi.hd_props_record/1", "xxi.hd_prop/1"
PACK_LEVEL = ("scenery.json", "source.json", "SOURCES.md")


class Refused(Exception):
    pass


def sha1(p):
    h = hashlib.sha1()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def sha1b(b):
    return hashlib.sha1(b).hexdigest()


def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def listing(d, hasher=sha1):
    out = {}
    for root, _, files in os.walk(d):
        for n in files:
            full = os.path.join(root, n)
            out[os.path.relpath(full, d).replace("\\", "/")] = hasher(full)
    return dict(sorted(out.items()))


def tree_hash(lst):
    return sha1b(json.dumps(lst, sort_keys=True).encode("utf-8"))


def original_sums(root):
    out = {}
    for rel in ORIGINAL:
        p = os.path.join(root, rel)
        if os.path.isdir(p):
            out[rel] = listing(p)
        elif os.path.isfile(p):
            out[rel] = sha1(p)
    return out


def style(raw):
    """(doc, style) of a JSON file in the json.dumps(indent=1) family, or (doc, None) when it cannot be given back byte-identical."""
    text = raw.decode("utf-8")
    doc = json.loads(text)
    nl = "\r\n" if "\r\n" in text else "\n"
    for ascii_ in (True, False):
        body = json.dumps(doc, indent=1, ensure_ascii=ascii_).replace("\n", nl)
        for tail in ("", nl):
            if (body + tail).encode("utf-8") == raw:
                return doc, (nl, tail, ascii_)
    return doc, None


def dump(doc, st):
    nl, tail, ascii_ = st
    return (json.dumps(doc, indent=1, ensure_ascii=ascii_).replace("\n", nl) + tail).encode("utf-8")


def write_atomic(path, data):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp186")
    with open(tmp, "wb") as f:
        f.write(data)
    os.replace(tmp, path)


def rm_tree(path):
    """rmtree that also removes read-only files (hard links share attributes); raises OSError when something is left."""
    def onexc(func, p, exc):
        try:
            os.chmod(p, 0o700)
            func(p)
        except OSError:
            pass
    if Path(path).exists():
        shutil.rmtree(path, onexc=onexc)
    if Path(path).exists():
        raise OSError(f"could not remove {path}")


def props_tools():
    sys.path.insert(0, str(HERE))
    try:
        import xxi_props_place
    finally:
        sys.path.remove(str(HERE))
    return xxi_props_place


def safe_rel(text):
    parts = str(text).split("/")
    return (bool(text) and "\\" not in text and ":" not in text and not text.startswith("/") and ".." not in parts and "" not in parts)


# --------------------------------------------------------------------------- manifest

def manifest_path(world):
    return WORLDS / f"{world}.json"


def load_manifest(world):
    p = manifest_path(world)
    if not p.is_file():
        raise Refused(f"no manifest {p}")
    raw = p.read_bytes()
    doc = json.loads(raw.decode("utf-8"))
    if doc.get("schema") != SCHEMA or doc.get("world") != world:
        raise Refused(f"{p} is not a {SCHEMA} file of world {world}")
    for key in ("pack_suffix", "props_kit", "missions", "note"):
        if key not in doc:
            raise Refused(f"{p}: key {key!r} missing")
    import re
    if not re.fullmatch(r"_[a-z0-9_]+", doc["pack_suffix"]) or not re.fullmatch(r"[a-z0-9][a-z0-9_-]*", doc["props_kit"]):
        raise Refused(f"{p}: pack_suffix / props_kit has illegal characters")
    ids = [m.get("id") for m in doc["missions"]]
    if len(set(ids)) != len(ids) or not all(isinstance(i, str) and re.fullmatch(r"_C_\d+", i) for i in ids):
        raise Refused(f"{p}: mission ids must be unique _C_<n>")
    return doc, sha1b(raw)


def src_dir(rel):
    if not safe_rel(rel):
        raise Refused(f"manifest path {rel!r} is not a relative path of the build folder")
    return HERE / rel


def mission_pins(m):
    """The hashes a manifest pins: tree hash of the pack's mission folder and of the props folder (files as listed)."""
    pack = src_dir(m["pack"]) / m["id"]
    out = {"pack_tree": tree_hash(listing(pack)) if pack.is_dir() else None}
    out["props_tree"] = tree_hash(listing(src_dir(m["props"]))) if m.get("props") and src_dir(m["props"]).is_dir() else None
    return out


def cmd_pin(world):
    doc, _ = load_manifest(world)
    for m in doc["missions"]:
        pins = mission_pins(m)
        if pins["pack_tree"] is None or (m.get("props") and pins["props_tree"] is None):
            raise Refused(f"{m['id']}: source folder missing, cannot pin")
        m["pins"] = pins
    write_atomic(manifest_path(world), (json.dumps(doc, indent=1) + "\n").encode("utf-8"))
    print(f"pin: {len(doc['missions'])} mission(s) pinned in {manifest_path(world)}")


# --------------------------------------------------------------------------- the plan

class World:
    def __init__(self, world, target):
        self.world = world
        self.root = Path(target)
        self.man, self.man_sha = load_manifest(world)
        self.record_path = self.root / XB / f"xxi_world_{world}.json"
        self.backup_path = self.root / XB / f"xxi_world_{world}"
        self.lines = []

    def r(self, rel):
        return self.root / rel

    # -- shared reads
    def read_look(self):
        p = self.r(LOOK)
        if not p.is_file():
            raise Refused(f"{LOOK} missing")
        raw = p.read_bytes()
        doc, st = style(raw)
        if st is None:
            raise Refused("xxi_look.json is not in the json.dumps(indent=1) style: refused")
        part = doc.get("parts", {}).get("scenery")
        if not isinstance(part, dict) or not isinstance(part.get("paths"), dict) or not part["paths"].get("--xxi-scenery="):
            raise Refused("xxi_look.json has no scenery part with a --xxi-scenery= path")
        return raw, doc, st, part

    def plan(self):
        """Everything checked, nothing written. Returns the plan dict; raises Refused."""
        man = self.man
        if self.record_path.exists() or self.backup_path.exists():
            raise Refused(f"{self.record_path.name} or {self.backup_path.name} exists: world {self.world} is installed already (undo first)")
        look_raw, doc, st, part = self.read_look()
        old = XB + "/" + part["paths"]["--xxi-scenery="]
        if not old.startswith(PACKS + "/"):
            raise Refused(f"installed scenery path {old!r} is not under xxi_scenery_pack/")
        if old.endswith(man["pack_suffix"]):
            raise Refused(f"the installed pack {old} already is a {self.world} pack")
        new = old + man["pack_suffix"]
        if not self.r(old).is_dir():
            raise Refused(f"installed pack {old} missing")
        if self.r(new).exists():
            raise Refused(f"{new} exists already")
        old_list = listing(self.r(old))
        for rel in PACK_LEVEL:
            if rel not in old_list:
                raise Refused(f"installed pack has no {rel}")
        scen_raw = (self.r(old) / "scenery.json").read_bytes()
        scen, scen_st = style(scen_raw)
        src_raw = (self.r(old) / "source.json").read_bytes()
        srcj, src_st = style(src_raw)
        if scen_st is None or src_st is None:
            raise Refused("scenery.json / source.json of the installed pack are not in the json.dumps(indent=1) style")
        taken = set(scen.get("missions", {})) | {k.split("/")[0] for k in old_list if k.startswith("_C_")}
        missions, new_files, replaced = [], {}, set()
        for m in man["missions"]:
            mid = m["id"]
            if "replace" in m and not isinstance(m["replace"], bool):
                raise Refused(f"{mid}: \"replace\" must be the JSON value true or false (not {m['replace']!r})")
            repl = m.get("replace") is True
            if mid in taken and not repl:
                raise Refused(f"{mid} is already in the installed pack {old} (a patch world marks such a mission \"replace\": true)")
            if repl and mid not in taken:
                raise Refused(f"{mid} is marked \"replace\" but is not in the installed pack {old}: nothing to replace")
            if repl and mid not in srcj.get("missions", {}):
                raise Refused(f"{mid} is marked \"replace\" but the installed pack {old} has no source.json record for it: "
                              f"a replaced mission must keep its source record (its \"replaces\" link)")
            if repl and m.get("props"):
                raise Refused(f"{mid}: a \"replace\" mission carries no props (its installed props rows stay as they are)")
            pack = src_dir(m["pack"])
            mdir = pack / mid
            if not mdir.is_dir() or not (mdir / "blockout.json").is_file():
                raise Refused(f"{mid}: {m['pack']}/{mid}/blockout.json missing")
            try:
                ps = json.loads((pack / "scenery.json").read_text(encoding="utf-8"))
            except (OSError, ValueError):
                raise Refused(f"{mid}: {m['pack']}/scenery.json unreadable")
            if ps.get("schema") != "xxi.scenery/1" or ps.get("missions", {}).get(mid) != mid:
                raise Refused(f"{mid}: {m['pack']}/scenery.json does not map {mid} to its own folder")
            lst = listing(mdir)
            if "pins" not in m:
                raise Refused(f"{mid}: the manifest has no pins (run `pin --world {self.world}` after review)")
            if True:
                pins = mission_pins(m)
                if pins != m["pins"]:
                    raise Refused(f"{mid}: a source folder changed since the manifest was pinned (`pin` re-pins after review): {pins} != {m['pins']}")
            for k, v in lst.items():
                new_files[f"{mid}/{k}"] = v
            if repl:
                replaced.add(mid)
            missions.append((m, mdir))
        # pack-level files
        mods = {}
        scen_new = json.loads(json.dumps(scen))
        src_new = json.loads(json.dumps(srcj))
        for m, _ in missions:
            scen_new.setdefault("missions", {})[m["id"]] = m["id"]
            entry = {
                "spec_from": f"{m['pack']}/{m['id']}", "props_from": m.get("props"), "evidence": m.get("evidence", ""),
                "generator": f"xxi_worlds/{self.world}.json ({self.man_sha[:12]}), installed by xxi_world_install.py"}
            if m["id"] in replaced:
                entry["replaces"] = src_new.get("missions", {}).get(m["id"])
            src_new.setdefault("missions", {})[m["id"]] = entry
        scen_new["note"] = scen_new.get("note", "") + (
            f" Sprint 186: + world {self.world} ({len(missions)} missions, xxi_worlds/{self.world}.json)." if not replaced else
            f" Sprint 197: patch world {self.world} replaces {', '.join(sorted(replaced))} (xxi_worlds/{self.world}.json).")
        mods["scenery.json"] = dump(scen_new, scen_st)
        mods["source.json"] = dump(src_new, src_st)
        sraw = (self.r(old) / "SOURCES.md").read_bytes()
        nl = b"\r\n" if b"\r\n" in sraw else b"\n"
        add = b"".join((f"- {m['id']}: {m['pack']}/{m['id']}" + (f" + props {m['props']}" if m.get("props") else "") +
                        f" ({'s197 PATCH, replaces the installed folder' if m['id'] in replaced else 's186'}, world {self.world})").encode() + nl
                       for m, _ in missions)
        mods["SOURCES.md"] = sraw + (b"" if sraw.endswith(b"\n") else nl) + add
        final = {k: v for k, v in old_list.items() if k.split("/")[0] not in replaced}
        final.update(new_files)
        for rel, b in mods.items():
            final[rel] = sha1b(b)
        final = dict(sorted(final.items()))
        # look
        look_doc = json.loads(json.dumps(doc))
        lp = look_doc["parts"]["scenery"]
        lp["paths"]["--xxi-scenery="] = new[len(XB) + 1:]
        if replaced:
            lp["note"] = lp.get("note", "") + (f" Sprint 197: patch world {self.world} ({man['note']}): replaces missions {', '.join(sorted(replaced))}; "
                                               f"pack {os.path.basename(new)} = {os.path.basename(old)} (every other mission byte-identical) with those "
                                               f"mission folders replaced; installed by xxi_world_install.py (undo that one first).")
        else:
            lp["note"] = lp.get("note", "") + (f" Sprint 186: + world {self.world} ({man['note']}): missions "
                                               f"{', '.join(m['id'] for m, _ in missions)}; pack {os.path.basename(new)} = {os.path.basename(old)} "
                                               f"(all earlier missions byte-identical) + those missions; installed by xxi_world_install.py "
                                               f"(undo that one first).")
        look_new = dump(look_doc, st)
        props = self.plan_props(missions)
        return {"old": old, "new": new, "old_list": old_list, "final": final, "mods": mods, "missions": missions, "replaced": replaced,
                "look_raw": look_raw, "look_new": look_new, "props": props}

    def plan_props(self, missions):
        """Kit + merged rows, validated against the real maps and the GLB limits (staged in a temp folder). None when no mission has props."""
        man = self.man
        with_props = [(m, d) for m, d in missions if m.get("props")]
        if not with_props:
            return None
        place = props_tools()
        kit = man["props_kit"]
        pdir = self.r(PROPS)
        rec_p, pl_p = pdir / "props_record.json", pdir / "placements.json"
        pre_rec = pre_pl = None
        existing_rows = {}
        existing_files = {}
        if pdir.exists() and any(pdir.iterdir()):
            if not rec_p.is_file():
                raise Refused(f"{PROPS} holds files but no props_record.json (installed by hand?): refused")
            rec = json.loads(rec_p.read_text(encoding="utf-8"))
            if rec.get("schema") != PROPS_RECORD_SCHEMA:
                raise Refused("props_record.json is not an xxi.hd_props_record/1 file")
            existing_files = {f["path"]: f["sha256"] for f in rec["files"]}
            for rel, dg in existing_files.items():
                p = pdir / rel
                if not p.is_file() or sha256(p) != dg:
                    raise Refused(f"props file {rel} is missing or changed since it was recorded (godot_hd_sync.py check --hd lists it)")
            if sha256(pl_p) != rec.get("placements_sha256"):
                raise Refused("props/placements.json changed since it was recorded")
            pre_rec, pre_pl = rec_p.read_bytes(), pl_p.read_bytes()
            existing_rows = json.loads(pre_pl.decode("utf-8"))["missions"]
        if any(rel.split("/")[0] == kit for rel in existing_files) or (pdir / kit).exists():
            raise Refused(f"props kit {kit} exists already")
        names, by_sha, kit_files, sources, rows_by_mission = {}, {}, {}, [], {}
        for m, _ in with_props:
            mid, sd = m["id"], src_dir(m["props"])
            if mid in existing_rows:
                raise Refused(f"{mid} has props rows already ({PROPS}/placements.json)")
            try:
                pdoc = json.loads((sd / "placements.json").read_text(encoding="utf-8"))
                rows = pdoc["missions"][mid]
                assert isinstance(rows, list) and rows and all(isinstance(r, dict) for r in rows)
            except (OSError, ValueError, KeyError, TypeError, AssertionError):
                raise Refused(f"{mid}: {m['props']}/placements.json has no usable rows (a non-empty list of objects) for {mid}")
            if pdoc.get("schema") != PROPS_SCHEMA:
                raise Refused(f"{mid}: {m['props']}/placements.json is not an {PROPS_SCHEMA} file")
            if set(pdoc["missions"]) != {mid}:
                raise Refused(f"{mid}: {m['props']}/placements.json holds other missions {sorted(pdoc['missions'])}")
            newrows = []
            for i, row in enumerate(rows):
                f = row.get("file")
                if not isinstance(f, str) or not safe_rel(f) or not f.endswith(".glb") or not (sd / f).is_file():
                    raise Refused(f"{mid} row {i}: file {f!r} is not a .glb of {m['props']}")
                dg = sha256(sd / f)
                if dg not in by_sha:
                    base = Path(f).name
                    name, k = base, 2
                    while name.lower() in {n.lower() for n in names}:
                        name = f"{Path(base).stem}_v{k}.glb"
                        k += 1
                    names[name] = dg
                    by_sha[dg] = name
                    kit_files[name] = sd / f
                r2 = dict(row)
                r2["file"] = f"{kit}/{by_sha[dg]}"
                newrows.append(r2)
            rows_by_mission[mid] = newrows
            skj = sd / Path(rows[0]["file"]).parts[0] / "source.json"
            if skj.is_file():
                sources.append({"path": f"{m['props']}/{skj.parent.name}/source.json", "sha256": sha256(skj),
                                "record": json.loads(skj.read_text(encoding="utf-8"))})
        if not sources:
            raise Refused("no source.json found beside the prop kits (every generated asset needs a source record)")
        made = []
        for s in sources:
            t = s["record"].get("made", "")
            if t and t not in made:
                made.append(t)
        srcdoc = {"schema": PROP_SOURCE_SCHEMA, "kit": kit,
                  "made": f"world {self.world} kit: " + " | ".join(made),
                  "licence": "original", "inputs": [],
                  "source": f"xxi_worlds/{self.world}.json ({self.man_sha[:12]}): the props folders of the missions",
                  "files": {n: dg for n, dg in sorted(names.items())},
                  "from": [{"path": s["path"], "sha256": s["sha256"]} for s in sources]}
        src_bytes = (json.dumps(srcdoc, indent=1) + "\n").encode("utf-8")
        # validate in a staging folder: the GLB limits and the placement rules of every real map
        stage = Path(tempfile.mkdtemp(prefix="xxi_world_stage_"))
        try:
            (stage / kit).mkdir()
            for n, p in kit_files.items():
                shutil.copyfile(p, stage / kit / n)
            problems = []
            for n in kit_files:
                try:
                    _, why = place.check_prop_glb.inspect(str(stage / kit / n), "hero", 0, ())
                except Exception as e:      # an unreadable GLB is a refusal, not a crash
                    why = [f"unreadable GLB ({e})"]
                problems += [f"{kit}/{n}: refused by the engine rules: {w}" for w in why]
            for mid, rows in rows_by_mission.items():
                try:
                    level = place.load_level(mid, place.CACHE)
                except SystemExit as e:
                    problems.append(f"{mid}: {e}")
                    continue
                problems += place.check_rows(level, rows, stage)
        finally:
            shutil.rmtree(stage, ignore_errors=True)
        if problems:
            raise Refused("props refused:\n    " + "\n    ".join(problems[:20]) + (f"\n    ... {len(problems)} in all" if len(problems) > 20 else ""))
        merged = {m: v for m, v in existing_rows.items()}
        merged.update(rows_by_mission)
        pl_text = place.dumps_placements({"schema": PROPS_SCHEMA, "missions": {m: merged[m] for m in sorted(merged)}})
        files = dict(existing_files)
        for n, p in kit_files.items():
            files[f"{kit}/{n}"] = sha256(p)
        files[f"{kit}/source.json"] = hashlib.sha256(src_bytes).hexdigest()
        rec_doc = {"schema": PROPS_RECORD_SCHEMA,
                   "files": [{"path": rel, "sha256": files[rel],
                              "bytes": (kit_files[rel.split("/", 1)[1]].stat().st_size if rel.split("/", 1)[1] in kit_files and rel.startswith(kit + "/")
                                        else len(src_bytes) if rel == f"{kit}/source.json" else (pdir / rel).stat().st_size)}
                             for rel in sorted(files)],
                   "placements_sha256": hashlib.sha256(pl_text.encode("utf-8")).hexdigest(),
                   "source": f"xxi_worlds/{self.world}.json" if not existing_files else
                   json.loads(pre_rec.decode("utf-8")).get("source", "") + f" + xxi_worlds/{self.world}.json",
                   "installed_by": "xxi_world_install.py"}
        rec_bytes = (json.dumps(rec_doc, indent=1) + "\n").encode("utf-8")
        return {"kit": kit, "kit_files": kit_files, "src_bytes": src_bytes, "pl_bytes": pl_text.encode("utf-8"), "rec_bytes": rec_bytes,
                "pre_rec": pre_rec, "pre_pl": pre_pl, "rows": {m: len(v) for m, v in rows_by_mission.items()},
                "dir_existed": pdir.exists(), "godot_hd_existed": self.r(XB + "/godot_hd").exists(), "files": files,
                "renamed": sorted(n for n in names if "_v" in n and n[: n.rindex("_v")] + ".glb" in names)}

    # -- install
    def install(self, write, link):
        pl = self.plan()
        old, new = pl["old"], pl["new"]
        pr = pl["props"]
        self.lines += [f"new pack  {new}/ ({len(pl['final'])} files = {os.path.basename(old)} {len(pl['old_list'])} files + "
                       f"{len(pl['missions'])} mission folders{' (REPLACED: ' + ', '.join(sorted(pl['replaced'])) + ')' if pl['replaced'] else ''}: "
                       f"{', '.join(m['id'] for m, _ in pl['missions'])}; 3 pack-level files extended"
                       f"{'; unchanged files hard-linked' if link else ''})",
                       f"look      {LOOK}: part scenery --xxi-scenery= {old[len(XB) + 1:]} -> {new[len(XB) + 1:]} (+ note)"]
        if pr:
            self.lines += [f"props     {PROPS}/{pr['kit']}/ {len(pr['kit_files'])} glb + source.json; rows {sum(pr['rows'].values())} on {len(pr['rows'])} mission(s); "
                           f"{'renamed to tell contents apart: ' + ', '.join(pr['renamed']) if pr['renamed'] else 'no name clash'}",
                           f"          merged into {PROPS}/placements.json + props_record.json ({'existing tree kept' if pr['pre_rec'] else 'new props/ tree'})"]
        self.lines += [f"keep      {old}/ and every earlier undo record", f"undo      {self.record_path.relative_to(self.root).as_posix()} + {self.backup_path.relative_to(self.root).as_posix()}/"]
        if not write:
            return
        orig0 = original_sums(self.root)
        old0 = dict(pl["old_list"])
        done = []                       # undo actions of this install, newest last (rolled back on any failure)
        try:
            self.backup_path.mkdir(parents=True)
            done.append(("rmtree", self.backup_path))
            write_atomic(self.backup_path / "xxi_look.json", pl["look_raw"])
            backups = {"xxi_look.json": sha1(self.backup_path / "xxi_look.json")}
            if pr and pr["pre_pl"] is not None:
                write_atomic(self.backup_path / "props_placements.json", pr["pre_pl"])
                write_atomic(self.backup_path / "props_record.json", pr["pre_rec"])
                backups["props_placements.json"] = sha1(self.backup_path / "props_placements.json")
                backups["props_record.json"] = sha1(self.backup_path / "props_record.json")
            rec = {"schema": RECORD_SCHEMA, "world": self.world, "time": time.strftime("%Y-%m-%d %H:%M:%S"), "manifest_sha1": self.man_sha,
                   "pack_path": new, "old_path": old, "pack": pl["final"], "look": {"pre": sha1b(pl["look_raw"]), "post": sha1b(pl["look_new"])},
                   "backup": backups, "props": None}
            if pr:
                rec["props"] = {"kit": pr["kit"], "files": {rel: dg for rel, dg in pr["files"].items() if rel.startswith(pr["kit"] + "/")},
                                "placements": {"pre": sha1b(pr["pre_pl"]) if pr["pre_pl"] is not None else None, "post": sha1b(pr["pl_bytes"])},
                                "record": {"pre": sha1b(pr["pre_rec"]) if pr["pre_rec"] is not None else None, "post": sha1b(pr["rec_bytes"])},
                                "dir_existed": pr["dir_existed"], "godot_hd_existed": pr["godot_hd_existed"]}
            write_atomic(self.record_path, (json.dumps(rec, indent=1) + "\n").encode("utf-8"))
            done.append(("unlink", self.record_path))
            # the pack
            np = self.r(new)
            done.append(("rmtree", np))          # registered before the copy: a half-built pack is rolled back too
            if link:
                def cp(s, d):
                    try:
                        os.link(s, d)
                    except OSError:
                        shutil.copy2(s, d)
                shutil.copytree(self.r(old), np, copy_function=cp)
            else:
                shutil.copytree(self.r(old), np)
            for m, mdir in pl["missions"]:
                if m["id"] in pl["replaced"]:
                    rm_tree(np / m["id"])           # the new pack's copy (links) of the installed folder; the installed pack keeps its own
                shutil.copytree(mdir, np / m["id"])
            for rel, b in pl["mods"].items():
                (np / rel).unlink()         # may be a hard link to the installed pack's file: never write through it
                write_atomic(np / rel, b)
            # the props
            if pr:
                pdir = self.r(PROPS)
                if not pr["godot_hd_existed"]:
                    done.append(("rmdir", self.r(XB + "/godot_hd")))
                if not pr["dir_existed"]:
                    done.append(("rmdir", pdir))
                (pdir / pr["kit"]).mkdir(parents=True)
                done.append(("rmtree", pdir / pr["kit"]))
                for n, p in pr["kit_files"].items():
                    shutil.copyfile(p, pdir / pr["kit"] / n)
                write_atomic(pdir / pr["kit"] / "source.json", pr["src_bytes"])
                done.append(("restore", pdir / "placements.json", pr["pre_pl"]))
                done.append(("restore", pdir / "props_record.json", pr["pre_rec"]))
                write_atomic(pdir / "placements.json", pr["pl_bytes"])
                write_atomic(pdir / "props_record.json", pr["rec_bytes"])
            done.append(("restore", self.r(LOOK), pl["look_raw"]))
            write_atomic(self.r(LOOK), pl["look_new"])
            bad = []
            if listing(np) != pl["final"]:
                bad.append("new pack")
            if sha1(self.r(LOOK)) != rec["look"]["post"]:
                bad.append("look")
            if listing(self.r(old)) != old0:
                bad.append("old pack changed")
            if original_sums(self.root) != orig0:
                bad.append("ORIGINAL files changed")
            if pr:
                bad += self.props_problems(rec["props"])
            if bad:
                raise Refused(f"POST-CHECK FAILED (rolled back): {bad}")
        except BaseException:
            left = self.rollback(done)
            if left:
                raise Refused("FAILED and the rollback could not remove: " + ", ".join(left) + " -- remove them by hand, then retry. Cause: "
                              + (str(sys.exc_info()[1]) or repr(sys.exc_info()[1])))
            raise

    def rollback(self, done):
        """Reverses the install steps, newest first. Returns the paths it could not clean up ([] = nothing left behind)."""
        left = []
        for act in reversed(done):
            try:
                if act[0] == "rmtree":
                    rm_tree(act[1])
                elif act[0] == "unlink":
                    Path(act[1]).unlink(missing_ok=True)
                elif act[0] == "rmdir":
                    try:
                        Path(act[1]).rmdir()
                    except OSError:
                        pass
                elif act[0] == "restore":
                    if act[2] is None:
                        Path(act[1]).unlink(missing_ok=True)
                    else:
                        write_atomic(act[1], act[2])
            except OSError:
                left.append(str(act[1]))
        return left

    def props_problems(self, pr):
        """Checks the props tree against the install record (kit files, placements.json, props_record.json)."""
        bad, pdir = [], self.r(PROPS)
        for rel, dg in pr["files"].items():
            p = pdir / rel
            if not p.is_file() or sha256(p) != dg:
                bad.append(f"props file {rel}")
        kit_dir = pdir / pr["kit"]
        if kit_dir.is_dir():
            extra = [p.relative_to(kit_dir).as_posix() for p in kit_dir.rglob("*") if p.is_file() and f"{pr['kit']}/{p.relative_to(kit_dir).as_posix()}" not in pr["files"]]
            bad += [f"props unknown file {pr['kit']}/{e}" for e in extra]
        for name, key in (("placements.json", "placements"), ("props_record.json", "record")):
            if not (pdir / name).is_file() or sha1(pdir / name) != pr[key]["post"]:
                bad.append(f"props/{name}")
        return bad

    # -- undo
    def undo(self, write):
        if not self.record_path.is_file():
            raise Refused(f"no {self.record_path.name}: world {self.world} is not installed by xxi_world_install")
        rec = json.loads(self.record_path.read_text(encoding="utf-8"))
        new, old, pr = rec["pack_path"], rec["old_path"], rec["props"]
        import re
        if not (isinstance(new, str) and new.startswith(PACKS + "/") and safe_rel(new) and new.count("/") == PACKS.count("/") + 1 and new != old
                and isinstance(old, str) and old.startswith(PACKS + "/") and rec.get("world") == self.world
                and (pr is None or re.fullmatch(r"[a-z0-9][a-z0-9_-]*", str(pr.get("kit", ""))))):
            raise Refused(f"{self.record_path.name} is damaged (pack_path / kit / world): nothing deleted")
        bk, errors = self.backup_path, []
        for rel, s in rec["backup"].items():
            p = bk / rel
            if not p.is_file() or sha1(p) != s:
                errors.append(f"backup {rel} missing or damaged")
        # resumable: an earlier undo that stopped half way leaves the look at its pre-image and/or a pack that is a subset of the install
        look_done = self.r(LOOK).is_file() and sha1(self.r(LOOK)) == rec["look"]["pre"]
        if self.r(new).is_dir():
            now = listing(self.r(new))
            if any(rec["pack"].get(k) != v for k, v in now.items()) or (not look_done and now != rec["pack"]):
                errors.append(f"{new} changed since the install")
        elif not look_done:
            errors.append(f"{new} is missing")
        if not self.r(LOOK).is_file() or (sha1(self.r(LOOK)) != rec["look"]["post"] and not look_done):
            errors.append(f"{LOOK} changed since the install (a later install on top? undo that one first)")
        if pr:
            errors += [f"{e} changed since the install" for e in self.props_problems(pr)]
        if errors:
            raise Refused("\n    ".join(errors))
        self.lines += [f"restore   {LOOK} (pre-image)", f"remove    {new}/ (the installed pack {old}/ stays)"]
        if pr:
            self.lines += [f"remove    {PROPS}/{pr['kit']}/; props/placements.json + props_record.json "
                           f"{'restored (pre-image)' if pr['placements']['pre'] else 'removed (there were none)'}"]
        self.lines += [f"keep      {self.record_path.name}.undone.<time> + {self.backup_path.name}.undone.<time>"]
        if not write:
            return
        orig0 = original_sums(self.root)
        old0 = listing(self.r(old)) if self.r(old).is_dir() else None
        write_atomic(self.r(LOOK), (bk / "xxi_look.json").read_bytes())
        rm_tree(self.r(new))
        if pr:
            pdir = self.r(PROPS)
            rm_tree(pdir / pr["kit"])
            if pr["placements"]["pre"] is None:
                (pdir / "placements.json").unlink()
                (pdir / "props_record.json").unlink()
            else:
                write_atomic(pdir / "placements.json", (bk / "props_placements.json").read_bytes())
                write_atomic(pdir / "props_record.json", (bk / "props_record.json").read_bytes())
            for d, existed in ((pdir, pr["dir_existed"]), (self.r(XB + "/godot_hd"), pr["godot_hd_existed"])):
                if not existed:
                    try:
                        d.rmdir()
                    except OSError:
                        pass
        bad = []
        if sha1(self.r(LOOK)) != rec["look"]["pre"]:
            bad.append("look")
        if self.r(new).exists():
            bad.append("pack still there")
        if (listing(self.r(old)) if self.r(old).is_dir() else None) != old0:
            bad.append("old pack changed")
        if original_sums(self.root) != orig0:
            bad.append("ORIGINAL files changed")
        if pr:
            pdir = self.r(PROPS)
            if pr["placements"]["pre"] and sha1(pdir / "placements.json") != pr["placements"]["pre"]:
                bad.append("props/placements.json")
            if pr["record"]["pre"] and sha1(pdir / "props_record.json") != pr["record"]["pre"]:
                bad.append("props/props_record.json")
            if (pdir / pr["kit"]).exists():
                bad.append("props kit still there")
        if bad:
            raise Refused(f"UNDO POST-CHECK FAILED: {bad}")
        rec["undone"] = {"time": time.strftime("%Y-%m-%d %H:%M:%S")}
        write_atomic(self.record_path, (json.dumps(rec, indent=1) + "\n").encode("utf-8"))
        stamp, k = time.strftime("%Y%m%d_%H%M%S"), 0
        while Path(str(self.record_path) + ".undone." + stamp).exists() or Path(str(bk) + ".undone." + stamp).exists():
            k += 1
            stamp = time.strftime("%Y%m%d_%H%M%S") + f"_{k}"
        os.replace(self.record_path, str(self.record_path) + ".undone." + stamp)
        os.replace(bk, str(bk) + ".undone." + stamp)

    # -- status
    def status(self):
        if not self.record_path.is_file():
            self.lines.append(f"world {self.world}: NOT installed (no {self.record_path.name})")
            return True
        rec = json.loads(self.record_path.read_text(encoding="utf-8"))
        bad = []
        if not self.r(rec["pack_path"]).is_dir() or listing(self.r(rec["pack_path"])) != rec["pack"]:
            bad.append("pack differs from the record")
        if not self.r(LOOK).is_file() or sha1(self.r(LOOK)) != rec["look"]["post"]:
            bad.append("xxi_look.json differs from the record")
        if rec["props"]:
            bad += self.props_problems(rec["props"])
        self.lines.append(f"world {self.world}: installed {rec['time']} (pack {rec['pack_path']}, "
                          f"{sum(1 for k in rec['pack'] if k.startswith('_C_') and k.endswith('/blockout.json'))} mission(s) incl. earlier ones)")
        self.lines += [f"  DRIFT: {b}" for b in bad] or ["  files as recorded: OK"]
        return not bad


# --------------------------------------------------------------------------- scratch target + selftest

def link_or_copy(s, d):
    try:
        os.link(s, d)
    except OSError:
        shutil.copy2(s, d)


def make_scratch(target):
    """A scratch root: the real xxi_look.json + the installed scenery pack (hard-linked), no props, nothing else."""
    t = Path(target)
    if t.exists() and any(t.iterdir()):
        raise Refused(f"{t} exists and is not empty")
    real_look = HERE / "xxi_look.json"
    doc = json.loads(real_look.read_text(encoding="utf-8"))
    old = doc["parts"]["scenery"]["paths"]["--xxi-scenery="]
    (t / XB).mkdir(parents=True, exist_ok=True)
    shutil.copyfile(real_look, t / LOOK)
    shutil.copytree(HERE / old, t / XB / old, copy_function=link_or_copy)
    return t


def snapshot(root, world):
    """Everything an install may touch, as {path: sha1}: the look, the whole scenery pack tree, the whole props tree (undo records excluded)."""
    r = Path(root)
    snap = {}
    for rel in (LOOK,):
        if (r / rel).is_file():
            snap[rel] = sha1(r / rel)
    for base in (PACKS, PROPS):
        if (r / base).is_dir():
            snap.update({f"{base}/{k}": v for k, v in listing(r / base).items()})
    return dict(sorted(snap.items()))


def selftest_replace(world, t, base, check):
    """Replace cases (sprint 198), plan only, on the scratch target: a non-bool `replace` is refused, a replace of a mission that has no
    source.json record is refused, a replace without the flag is refused. Skipped for a world with no replace mission."""
    global WORLDS
    doc, _ = load_manifest(world)
    if not any(m.get("replace") for m in doc["missions"]):
        return
    real_worlds, tmp = WORLDS, Path(tempfile.mkdtemp(prefix="xxi_world_negs_"))
    scen = next(iter((t / PACKS).iterdir()))

    def refused(what, edit, must):
        d = json.loads(json.dumps(doc))
        d["world"] = "ZTST"
        edit(d)
        (tmp / "ZTST.json").write_text(json.dumps(d, indent=1), encoding="utf-8")
        try:
            World("ZTST", t).install(False, True)
            check(False, what)
        except Refused as e:
            check(must in str(e), f"{what}: refused ({str(e)[:60]}...)")
    try:
        WORLDS = tmp
        first = next(m for m in doc["missions"] if m.get("replace"))
        refused("replace = 1 (not a real bool)", lambda d: d["missions"][0].update(replace=1), "JSON value true or false")
        refused("replace = \"true\" (string)", lambda d: d["missions"][0].update(replace="true"), "JSON value true or false")
        refused("replace flag dropped on an installed mission", lambda d: d["missions"][0].pop("replace", None), "already in the installed pack")
        # the installed pack's source.json loses the record of that mission (file replaced, never edited in place: it may be a hard link)
        sj = scen / "source.json"
        orig = sj.read_bytes()
        srcd = json.loads(orig.decode("utf-8"))
        srcd["missions"].pop(first["id"], None)
        sj.unlink()
        sj.write_bytes(json.dumps(srcd, indent=1).encode("utf-8"))
        try:
            refused("replace of a mission with no source.json record", lambda d: None, "no source.json record")
        finally:
            sj.unlink()
            sj.write_bytes(orig)
    finally:
        WORLDS = real_worlds
        shutil.rmtree(tmp, ignore_errors=True)
    check(snapshot(t, world) == base, "replace cases left the scratch byte-identical")


def cmd_selftest(world, target):
    t = Path(target) if target else Path(tempfile.mkdtemp(prefix="xxi_world_selftest_"))
    ok = True

    def check(cond, what):
        nonlocal ok
        print(("  ok    " if cond else "  FAIL  ") + what)
        ok = ok and cond
    make_scratch(t)
    base = snapshot(t, world)
    w = World(world, t)
    w.install(False, True)
    check(snapshot(t, world) == base, "plan writes nothing")
    w.install(True, True)
    after = snapshot(t, world)
    check(after != base and World(world, t).status(), "install changed the tree; status clean")
    try:
        World(world, t).install(False, True)
        check(False, "a second install is refused")
    except Refused:
        check(True, "a second install is refused")
    # tamper: undo refuses when a file of the install was changed
    victim = next(p for p in (t / PROPS).rglob("*.glb")) if (t / PROPS).is_dir() else None
    if victim:
        data = victim.read_bytes()
        victim.write_bytes(data + b"\0")
        try:
            World(world, t).undo(False)
            check(False, "undo refuses a changed props file")
        except Refused:
            check(True, "undo refuses a changed props file")
        victim.write_bytes(data)
    World(world, t).undo(True)
    check(snapshot(t, world) == base, f"undo: look + pack tree + props tree byte-identical ({len(base)} files compared)")
    check(not (t / XB / f"xxi_world_{world}.json").exists(), "install record moved to .undone")
    w2 = World(world, t)
    w2.install(True, False)                       # a full-copy install works too, and undoes cleanly
    check(snapshot(t, world) != base, "second round: install with a full copy")
    World(world, t).undo(True)
    check(snapshot(t, world) == base, "second round: undo byte-identical")
    selftest_replace(world, t, base, check)
    if not target:
        shutil.rmtree(t, ignore_errors=True)
    print("selftest " + ("PASSED" if ok else "FAILED"))
    return ok


# --------------------------------------------------------------------------- main

def main():
    import argparse
    if len(sys.argv) < 2 or sys.argv[1] not in ("plan", "install", "undo", "status", "pin", "scratch", "selftest"):
        print(__doc__)
        return 2
    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument("--world")
    ap.add_argument("--target")
    ap.add_argument("--yes", action="store_true")
    ap.add_argument("--link", action="store_true")
    try:
        ns = ap.parse_args(sys.argv[2:])
    except SystemExit:
        print(__doc__)
        return 2
    cmd, world, yes, link = sys.argv[1], ns.world, ns.yes, ns.link
    target = os.path.abspath(ns.target) if ns.target else str(HERE.parent)
    if cmd != "scratch" and not world:
        print("--world is required")
        return 2
    try:
        if cmd == "pin":
            cmd_pin(world)
            return 0
        if cmd == "scratch":
            t = make_scratch(target)
            print(f"scratch target {t}: {LOOK} + the installed scenery pack (hard-linked); no props")
            return 0
        if cmd == "selftest":
            return 0 if cmd_selftest(world, ns.target and target) else 3
        w = World(world, target)
        if cmd == "status":
            ok = w.status()
            print("\n".join(w.lines))
            return 0 if ok else 3
        write = yes and cmd in ("install", "undo")
        (w.install(write, link) if cmd in ("plan", "install") else w.undo(write))
        print(f"xxi_world_install {cmd} {world}: target {target}" + ("" if write else "  [dry run: pass --yes to write]" if cmd != "plan" else "  [plan]"))
        for line in w.lines:
            print("  " + line)
        print(f"xxi_world_install {cmd}: " + ("done" if write else "checks passed, nothing written"))
        return 0
    except Refused as e:
        print(f"xxi_world_install {cmd}: REFUSED (nothing left behind): {e}")
        return 3


if __name__ == "__main__":
    sys.exit(main())
