"""xxi_chain.py -- take ONE install out of the MIDDLE of the XXI install chain; every later install stays applied (PLAN_NAPRAWCZY i-13).

A link = one stage install (xxi_install*.json + xxi_look.json.pre_*) or one world install (xxi_world_*.json + folder). The chain is found
by the look hashes of the records, walking back from the current xxi_look.json. `remove` does not re-run installers: what the link changed
(its old folders against its new ones) is taken out of every later folder, look backup and record, so the later installers' own `undo`
still works. A later install that really builds on the removed one is REFUSED by name (remove that one first).

  python xxi_chain.py list     [--root DIR]
  python xxi_chain.py remove   ID [--root DIR] [--yes]      without --yes: checks only
  python xxi_chain.py restore  ID [--root DIR] [--yes]      puts a removed link back byte for byte (only if nothing changed since)
  python xxi_chain.py mirror   --root DIR                   scratch copy of the live chain (hard links)
  python xxi_chain.py selftest
DIR = a build folder (holds xxi_look.json); default this one. Writing to the live folder needs --live. Exit: 0 ok, 2 usage, 3 refused.
Never edit files of a mirror by hand: they are hard links to the live ones (this tool only replaces or renames them)."""
import argparse
import hashlib
import json
import os
import re
import shutil
import sys
import tempfile
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from xxi_world_install import XB, Refused, dump, link_or_copy, sha1, sha1b, style, write_atomic  # noqa: E402

LOOK = "xxi_look.json"
STORE = "xxi_removed"
PROPS = "godot_hd/props"
MERGEABLE = ("scenery.json", "source.json", "placements.json", "SOURCES.md")
MISSING = object()
HASHES = {}
FORBIDDEN = (("backup_original",), ("baseline_root",), ("godot", "data"), ("original_runtime",))
WARNINGS = set()


def warn(msg):
    """Loud, once per message, on stderr."""
    if msg not in WARNINGS:
        WARNINGS.add(msg)
        print(f"!!! WARNING: {msg}", file=sys.stderr, flush=True)


def contain(root, rel, what):
    """rel (a path taken from a record, a look or a journal) as given, when it stays inside root and outside the protected folders."""
    def protected(parts):
        low = [p.lower() for p in parts]
        return any(tuple(low[i:i + len(f)]) == f for f in FORBIDDEN for i in range(len(low)))
    bad = Refused(f"{what}: path {rel!r} is not allowed (must stay inside {root}, outside the protected folders)")
    if not isinstance(rel, str) or not rel or ":" in rel or "\0" in rel:
        raise bad
    parts = rel.replace("\\", "/").split("/")
    if any(not p or p != p.rstrip(". ") for p in parts):        # empty (absolute, //), ".", "..", Windows trailing dot / space
        raise bad
    base, real = root.resolve(), (root / rel).resolve()
    if base not in real.parents or protected(parts) or protected(real.relative_to(base).parts):
        raise bad
    return rel


def plain_name(name, what):
    if not isinstance(name, str) or not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]*", name) or name.endswith("."):
        raise Refused(f"{what}: {name!r} is not a plain name")
    return name


def file_sha1(p):
    """sha1 with a per-run cache: the cumulative packs are hard links of each other, and this tool replaces files, never edits them."""
    s = os.stat(p)
    key = (s.st_dev, s.st_ino, s.st_size, s.st_mtime_ns)
    if key not in HASHES:
        HASHES[key] = sha1(p)
    return HASHES[key]


def listing(d):
    out = {}
    for top, _, files in os.walk(d):
        for n in files:
            full = os.path.join(top, n)
            out[os.path.relpath(full, d).replace("\\", "/")] = file_sha1(full)
    return dict(sorted(out.items()))


def rel_xb(p):
    """Record paths of world installs start with the build folder name; look paths do not."""
    return p[len(XB) + 1:] if isinstance(p, str) and p.startswith(XB + "/") else p


def read(p):
    return Path(p).read_bytes() if Path(p).is_file() else None


def need(p, what):
    """Bytes of a file that must exist: a missing one is a clear refusal, not a TypeError further down."""
    raw = read(p)
    if raw is None:
        raise Refused(f"{what}: required file is missing: {p}")
    return raw


def jbytes(doc, raw, rel):
    """doc in the formatting of raw."""
    st = style(raw)[1]
    if st is not None:
        return dump(doc, st)
    if rel.endswith("placements.json"):
        import xxi_props_place as place
        text = raw.decode("utf-8")
        nl = "\r\n" if "\r\n" in text else "\n"
        if place.dumps_placements(json.loads(text)).replace("\n", nl) == text:
            return place.dumps_placements(doc).replace("\n", nl).encode("utf-8")
    raise Refused(f"{rel}: formatting cannot be reproduced")


# --------------------------------------------------------------------------- three-way merge: take the change a -> b out of c

def unmerge(a, b, c, where):
    if c == b:
        return a
    if a == b or c == a:
        return c
    if where.startswith(LOOK) and ".paths." in where:
        return c                    # a later install's own folder name; that folder's content is rebuilt
    if isinstance(a, dict) and isinstance(b, dict) and isinstance(c, dict):
        out = {}
        for k in list(c) + [k for k in a if k not in c]:
            v = unmerge(a.get(k, MISSING), b.get(k, MISSING), c.get(k, MISSING), f"{where}.{k}")
            if v is not MISSING:
                out[k] = v
        return out
    if where.endswith(".note") and isinstance(a, str) and isinstance(b, str) and isinstance(c, str) and b.startswith(a):
        tail = b[len(a):]
        if c.count(tail) == 1:
            return c.replace(tail, "")
    if isinstance(a, list) and isinstance(b, list) and isinstance(c, list) and c[:len(b)] == b:
        return a + c[len(b):]
    raise Refused(f"{where} was changed again by a later install")


def unmerge_file(rel, a, b, c):
    """Bytes (None = absent) of file c with the change a -> b taken out."""
    if a == b or c == a:
        return c
    if c == b:
        return a
    name = rel.rsplit("/", 1)[-1]
    if name not in MERGEABLE or a is None or b is None or c is None:
        raise Refused(f"{rel} was changed again by a later install")
    if name == "SOURCES.md":
        tail = b[len(a):]
        if not b.startswith(a) or c.count(tail) != 1:
            raise Refused(f"{rel} was changed again by a later install")
        return c.replace(tail, b"")
    doc = unmerge(json.loads(a), json.loads(b), json.loads(c), rel)
    return a if doc == json.loads(a) else jbytes(doc, c, rel)


# --------------------------------------------------------------------------- the chain

class Link:
    def __init__(self, root, path):
        self.path = path
        self.rec_raw = path.read_bytes()
        self.rec = json.loads(self.rec_raw)
        self.world = self.rec.get("world") if path.name.startswith("xxi_world_") else None
        if self.world:
            self.id, self.backup = self.world, path.with_suffix("")
            contain(root, rel_xb(self.rec["pack_path"]), path.name)
            contain(root, rel_xb(self.rec["old_path"]), path.name)
            for name in self.rec["backup"]:
                contain(root, f"{self.backup.name}/{name}", path.name)
            if self.rec.get("props"):
                plain_name(self.rec["props"].get("kit"), path.name)
            self.look_bk = self.backup / LOOK
            self.pre, self.post, self.hasher = self.rec["look"]["pre"], self.rec["look"]["post"], sha1b
            self.new_roots = [rel_xb(self.rec["pack_path"])]
        else:
            tag = path.stem[len("xxi_install"):].lstrip("_")
            self.id = tag if tag.startswith("s") else "s" + tag
            self.backup = self.look_bk = root / contain(root, self.rec["backup"], path.name)
            self.pre, self.post = self.rec["look_sha_before"], self.rec["look_sha_after"]
            self.hasher = lambda b: hashlib.sha256(b).hexdigest()
            self.new_roots = [contain(root, r, path.name) for r in self.rec.get("new_roots", [])]


def chain(root):
    """Oldest first."""
    links = []
    for p in sorted(root.glob("xxi_world_*.json")) + sorted(root.glob("xxi_install*.json")):
        rec = json.loads(p.read_text(encoding="utf-8"))
        if isinstance(rec, dict) and ("look_sha_after" in rec or ("world" in rec and isinstance(rec.get("look"), dict))):
            links.append(Link(root, p))
    out, cur = [], read(root / LOOK)
    if cur is None:
        raise Refused(f"no {LOOK} in {root}")
    while True:
        hit = [x for x in links if x not in out and x.hasher(cur) == x.post]
        if not hit:
            break
        if len(hit) > 1:
            raise Refused(f"two records claim the same look: {[x.id for x in hit]}")
        cur = read(hit[0].look_bk)
        if cur is None or hit[0].hasher(cur) != hit[0].pre:
            raise Refused(f"{hit[0].id}: the look backup is missing or damaged")
        out.append(hit[0])
    rest = [x.id for x in links if x not in out]
    if rest and not out:
        warn(f"the current {LOOK} matches NO record (edited by hand?): the chain is empty, not linked: {' '.join(rest)}")
    elif rest:
        warn(f"the chain stops before {out[-1].id} (no record ends in that look): not linked: {' '.join(rest)}. "
             f"If any of them is newer than {out[-1].id}, a look was edited by hand")
    return out[::-1]


def look_paths(root, raw):
    return {(p, k): contain(root, v, f"{LOOK} {p} {k}") for p, part in json.loads(raw)["parts"].items() for k, v in part.get("paths", {}).items()}


# --------------------------------------------------------------------------- the removal plan (nothing is written here)

def plan_remove(root, lid):
    links = chain(root)
    ids = [x.id for x in links]
    if lid not in ids:
        raise Refused(f"{lid} is not in the chain: {' '.join(ids)}")
    i = ids.index(lid)
    k, later = links[i], links[i + 1:]
    looks = [read(x.look_bk) for x in later] + [read(root / LOOK)]     # looks[n] = pre of later[n]; looks[n+1] = its post
    a_raw, b_raw = read(k.look_bk), looks[0]
    a_paths, b_paths = look_paths(root, a_raw), look_paths(root, b_raw)
    new_looks = [a_raw if c == b_raw else
                 jbytes(unmerge(json.loads(a_raw), json.loads(b_raw), json.loads(c), LOOK), c, LOOK) for c in looks]

    writes, subst, done = {}, {}, set()     # writes: rel -> new bytes | None; subst: folder of the removed link -> folder before it
    for key, bdir in b_paths.items():
        adir = a_paths.get(key)
        if adir == bdir:
            continue
        if adir is not None and (root / adir).is_file():
            continue
        if adir is None or not (root / adir).is_dir() or not (root / bdir).is_dir():
            raise Refused(f"{lid}: {key[1]} {adir} -> {bdir}: not two folders, cannot be taken out")
        subst[bdir] = adir
        al, bl = listing(root / adir), listing(root / bdir)
        changed = [f for f in sorted(set(al) | set(bl)) if al.get(f) != bl.get(f)]
        # mission folders the link added: a later file inside one builds on it (kit folders such as overlay/ are shared containers)
        added_tops = {f.split("/")[0] for f in bl if re.match(r"(_C_|m_)\d+/", f)} - {f.split("/")[0] for f in al}
        for n, x in enumerate(later):
            cdir = look_paths(root, looks[n + 1]).get(key)
            if cdir == bdir or cdir in done:
                continue
            done.add(cdir)
            if cdir is None or not (root / cdir).is_dir():
                warn(f"{x.id}: look path {key[1]} -> {cdir} is missing")
                raise Refused(f"{x.id}: look path {key[1]} -> {cdir} is missing, cannot check that it does not build on {lid}")
            cl = listing(root / cdir)
            extra = [f for f in cl if f.split("/")[0] in added_tops and f not in bl]
            if extra:
                raise Refused(f"{x.id} builds on {lid}: it adds {cdir}/{extra[0]}; remove {x.id} first")
            for f in changed:
                if cl.get(f) == al.get(f):
                    continue
                c = read(root / cdir / f)
                try:
                    new = unmerge_file(f, read(root / adir / f), read(root / bdir / f), c)
                except Refused as e:
                    raise Refused(f"{x.id} builds on {lid}: {e}; remove {x.id} first")
                if new != c:
                    writes[f"{cdir}/{f}"] = new

    def after(rel):
        return writes[rel] if rel in writes else read(root / rel)

    # world props live in one shared tree (godot_hd/props), changed in place
    moves, props_later = [], [x for x in later if x.world and x.rec.get("props")]
    if k.world and k.rec.get("props"):
        kit = k.rec["props"]["kit"]
        names = ("placements.json", "props_record.json")
        bks = ("props_placements.json", "props_record.json")
        a = [read(k.backup / n) for n in bks]
        b = [need(props_later[0].backup / n, f"{lid} props") if props_later else need(root / PROPS / m, f"{lid} props")
             for n, m in zip(bks, names)]
        if a[0] is None:
            if props_later:
                raise Refused(f"{lid} created the props tree and later worlds use it: remove {props_later[0].id} first")
            moves += [f"{PROPS}/{n}" for n in names]
        else:
            ap = [json.loads(x if x is not None else need(k.backup / n, f"{lid} props")) for x, n in zip(a, bks)]
            bp = [json.loads(x) for x in b]
            if props_later and not bp[1]["source"].startswith(ap[1]["source"]):
                raise Refused(f"{lid}: its props record \"source\" does not start with the one before it (edited by hand?)")

            def clean(pl_raw, rec_raw):
                pl = unmerge_file("placements.json", a[0], b[0], pl_raw)
                if rec_raw == b[1]:
                    return pl, a[1]
                rec = json.loads(rec_raw)
                gone = {f["path"] for f in bp[1]["files"]} - {f["path"] for f in ap[1]["files"]}
                rec["files"] = [f for f in rec["files"] if f["path"] not in gone]
                rec["placements_sha256"] = hashlib.sha256(pl).hexdigest()
                added = bp[1]["source"][len(ap[1]["source"]):]
                if added not in rec["source"]:
                    raise Refused(f"{lid}: a later props record no longer names what {lid} added to \"source\"")
                rec["source"] = rec["source"].replace(added, "", 1)
                return pl, jbytes(rec, rec_raw, "props_record.json")
            for x in props_later:
                bkd = x.backup.relative_to(root).as_posix()
                writes[f"{bkd}/{bks[0]}"], writes[f"{bkd}/{bks[1]}"] = clean(need(x.backup / bks[0], f"{x.id} props"), need(x.backup / bks[1], f"{x.id} props"))
            writes[f"{PROPS}/{names[0]}"], writes[f"{PROPS}/{names[1]}"] = clean(need(root / PROPS / names[0], "live props"), need(root / PROPS / names[1], "live props"))
        moves.append(f"{PROPS}/{kit}")

    # later look backups, the current look, later records
    for n, x in enumerate(later):
        writes[x.look_bk.relative_to(root).as_posix()] = new_looks[n]
    writes[LOOK] = new_looks[-1]
    for n, x in enumerate(later):
        rec = json.loads(x.rec_raw)
        pre, post = x.hasher(new_looks[n]), x.hasher(new_looks[n + 1])
        if x.world:
            rec["look"] = {"pre": pre, "post": post}
            bkd = x.backup.relative_to(root).as_posix()
            for name in rec["backup"]:
                rec["backup"][name] = sha1b(after(f"{bkd}/{name}"))
            old = rel_xb(rec["old_path"])
            if old in subst:
                rec["old_path"] = f"{XB}/{subst[old]}"
            pack = rel_xb(rec["pack_path"])
            now = listing(root / pack)
            for f in list(now):
                if f"{pack}/{f}" in writes:
                    if writes[f"{pack}/{f}"] is None:
                        del now[f]
                    else:
                        now[f] = sha1b(writes[f"{pack}/{f}"])
            rec["pack"] = now
            if rec.get("props"):
                at = props_later.index(x)
                nxt = props_later[at + 1] if at + 1 < len(props_later) else None
                for key, name, live in (("placements", "props_placements.json", "placements.json"), ("record", "props_record.json", "props_record.json")):
                    post_raw = after(f"{nxt.backup.relative_to(root).as_posix()}/{name}" if nxt else f"{PROPS}/{live}")
                    pre_raw = after(f"{bkd}/{name}")
                    rec["props"][key] = {"pre": None if pre_raw is None else sha1b(pre_raw), "post": sha1b(post_raw)}
        else:
            rec["look_sha_before"], rec["look_sha_after"] = pre, post
            if "from_roots" in rec:
                rec["from_roots"] = [subst.get(r, r) for r in rec["from_roots"]]
            for f in list(rec.get("files", {})):              # hashes of files relative to one of the new roots
                for r in x.new_roots:
                    if f"{r}/{f}" in writes:
                        if writes[f"{r}/{f}"] is None:
                            del rec["files"][f]
                        else:
                            rec["files"][f] = hashlib.sha256(writes[f"{r}/{f}"]).hexdigest()
        if rec != json.loads(x.rec_raw):
            relp = x.path.relative_to(root).as_posix()
            writes[relp] = jbytes(rec, x.rec_raw, relp)

    # the removed link itself: record, backup and the folders it created
    moves += [k.path.relative_to(root).as_posix(), k.backup.relative_to(root).as_posix()]
    moves += [r for r in k.new_roots if r in subst]
    writes = {r: v for r, v in writes.items() if v != read(root / r)}
    return {"writes": writes, "moves": moves, "later": [x.id for x in later]}


# --------------------------------------------------------------------------- apply / restore (journal)

def sha_or_none(p):
    return sha1(p) if Path(p).is_file() else None


def apply(root, lid, plan):
    for rel in [*plan["writes"], *plan["moves"]]:
        contain(root, rel, "removal plan")
    store = root / STORE / plain_name(lid, "id")
    if store.exists():
        raise Refused(f"{store} exists already")
    # everything that can refuse is checked BEFORE the store is created (a bad look must not leave an orphan xxi_removed entry)
    keep = {root / v for v in look_paths(root, plan["writes"].get(LOOK) or need(root / LOOK, "apply")).values()}
    journal = {"schema": "xxi.chain_removed/1", "id": lid, "later": plan["later"], "moves": plan["moves"], "writes": {}}
    pres = {}
    for n, (rel, new) in enumerate(sorted(plan["writes"].items())):
        pre = pres[n] = read(root / rel)
        journal["writes"][rel] = {"pre": None if pre is None else str(n), "pre_sha": None if pre is None else sha1b(pre),
                                  "post_sha": None if new is None else sha1b(new)}
    try:
        for n, pre in pres.items():
            if pre is not None:
                write_atomic(store / "pre" / str(n), pre)
        write_atomic(store / "journal.json", json.dumps(journal, indent=1).encode("utf-8"))
        for n, rel in enumerate(plan["moves"]):
            os.rename(root / rel, store / f"m{n}")
        for rel, new in plan["writes"].items():
            if new is None:
                (root / rel).unlink()
                d = (root / rel).parent
                # only folders this unlink emptied; never a top folder of root or one the look names (restore makes them again with the file)
                while d.parent != root and d != root and d not in keep and not any(d.iterdir()):
                    d.rmdir()
                    d = d.parent
            else:
                write_atomic(root / rel, new)        # replaces the file, never writes through a hard link
    except BaseException:
        revert(root, store, journal)
        raise


def revert(root, store, journal):
    for rel, w in journal["writes"].items():
        if w["pre"] is None:
            (root / rel).unlink(missing_ok=True)
        elif sha_or_none(root / rel) != w["pre_sha"]:
            write_atomic(root / rel, (store / "pre" / w["pre"]).read_bytes())
    for n, rel in enumerate(journal["moves"]):
        if (store / f"m{n}").exists():
            os.rename(store / f"m{n}", root / rel)
    shutil.rmtree(store)
    try:
        store.parent.rmdir()
    except OSError:
        pass


def restore(root, lid, write):
    store = root / STORE / plain_name(lid, "id")
    if not (store / "journal.json").is_file():
        raise Refused(f"{lid} is not removed (no {store / 'journal.json'})")
    journal = json.loads((store / "journal.json").read_text(encoding="utf-8"))
    for rel in [*journal["writes"], *journal["moves"]]:
        contain(root, rel, "journal.json")
    for w in journal["writes"].values():
        if w["pre"] is not None and not str(w["pre"]).isdigit():
            raise Refused(f"journal.json: pre {w['pre']!r} is not a number")
    bad = [rel for rel, w in journal["writes"].items() if sha_or_none(root / rel) not in (w["pre_sha"], w["post_sha"])]
    bad += [rel for n, rel in enumerate(journal["moves"]) if (store / f"m{n}").exists() and (root / rel).exists()]
    if bad:
        raise Refused("changed since the removal (a newer install? undo that first): " + ", ".join(bad[:5]))
    if write:
        revert(root, store, journal)
    return journal


# --------------------------------------------------------------------------- mirror

def mirror(src, dst):
    if dst.exists() and any(dst.iterdir()):
        raise Refused(f"{dst} is not empty")
    links = chain(src)
    dirs = {PROPS} if (src / PROPS).is_dir() else set()
    files = [LOOK]
    for x in links:
        files.append(x.path.relative_to(src).as_posix())
        bk = x.backup.relative_to(src).as_posix()
        dirs.add(bk) if x.backup.is_dir() else files.append(bk)
    for raw in [read(x.look_bk) for x in links] + [read(src / LOOK)]:
        for v in look_paths(src, raw).values():
            if (src / v).is_dir():
                dirs.add(v)
            elif (src / v).is_file():
                files.append(v)
            else:
                warn(f"mirror: look path {v} is missing in {src}")
    dst.mkdir(parents=True, exist_ok=True)
    for d in sorted(dirs):
        shutil.copytree(src / d, dst / d, copy_function=link_or_copy, dirs_exist_ok=True)
    for f in files:
        (dst / f).parent.mkdir(parents=True, exist_ok=True)
        if not (dst / f).exists():
            shutil.copyfile(src / f, dst / f)
    return links


# --------------------------------------------------------------------------- selftest

def _put(p, obj):
    p.parent.mkdir(parents=True, exist_ok=True)
    data = obj if isinstance(obj, bytes) else json.dumps(obj, indent=1).encode()
    if p.exists():
        p.unlink()                      # hard link: never write through
    p.write_bytes(data)


def _stage(root, tag, mission, extra=None):
    """A stage installer in small: new roots = copy of the current ones + one mission."""
    raw = (root / LOOK).read_bytes()
    doc = json.loads(raw)
    old = [doc["parts"]["scenery"]["paths"]["--xxi-scenery="], doc["parts"]["mission_look"]["paths"]["--xxi-props="]]
    new = [o + "_" + tag for o in old]
    for o, n in zip(old, new):
        shutil.copytree(root / o, root / n, copy_function=link_or_copy)
    for n, rel in ((new[0], "scenery.json"), (new[1], "placements.json")):
        d = json.loads((root / n / rel).read_bytes())
        d["missions"][mission] = "m_" + tag
        _put(root / n / rel, d)
    _put(root / new[0] / ("m_" + tag) / "blockout.json", {"tag": tag})
    _put(root / new[1] / "overlay" / f"{tag}.glb", tag.encode())
    if extra:
        extra(new)
    post = raw
    for o, n in zip(old, new):
        post = post.replace(f'"{o}"'.encode(), f'"{n}"'.encode())
    _put(root / f"xxi_look.json.pre_{tag}", raw)
    _put(root / LOOK, post)
    _put(root / f"xxi_install{tag[1:]}.json", {
        "schema": "t", "look_sha_before": hashlib.sha256(raw).hexdigest(), "look_sha_after": hashlib.sha256(post).hexdigest(),
        "from_roots": old, "new_roots": new, "backup": f"xxi_look.json.pre_{tag}",
        "files": {f"overlay/{tag}.glb": hashlib.sha256(tag.encode()).hexdigest()}})


def _world(root, name, mission, props=False):
    """A world install in small: new pack + the three pack-level files + the look note."""
    raw = (root / LOOK).read_bytes()
    doc = json.loads(raw)
    part = doc["parts"]["scenery"]
    old = part["paths"]["--xxi-scenery="]
    new = old + "_" + name.lower()
    shutil.copytree(root / old, root / new, copy_function=link_or_copy)
    for rel in ("scenery.json", "source.json"):
        d = json.loads((root / new / rel).read_bytes())
        d["missions"][mission] = mission
        d["note"] = d.get("note", "") + f" + {name}."
        _put(root / new / rel, d)
    _put(root / new / "SOURCES.md", (root / old / "SOURCES.md").read_bytes() + f"- {mission} ({name})\n".encode())
    _put(root / new / mission / "blockout.json", {"world": name})
    part["paths"]["--xxi-scenery="] = new
    part["note"] += f" + world {name}."
    post = json.dumps(doc, indent=1).encode()
    _put(root / f"xxi_world_{name}" / LOOK, raw)
    _put(root / LOOK, post)
    backup, pr = {LOOK: sha1b(raw)}, None
    if props:
        pdir, kit = root / PROPS, "kit_" + name.lower()
        pre_pl, pre_rec = (pdir / "placements.json").read_bytes(), (pdir / "props_record.json").read_bytes()
        _put(root / f"xxi_world_{name}" / "props_placements.json", pre_pl)
        _put(root / f"xxi_world_{name}" / "props_record.json", pre_rec)
        backup.update({"props_placements.json": sha1b(pre_pl), "props_record.json": sha1b(pre_rec)})
        _put(pdir / kit / "x.glb", name.encode())
        pl = json.loads(pre_pl)
        pl["missions"][mission] = [kit]
        _put(pdir / "placements.json", pl)
        rec = json.loads(pre_rec)
        rec["files"].append({"path": f"{kit}/x.glb"})
        rec["placements_sha256"] = hashlib.sha256((pdir / "placements.json").read_bytes()).hexdigest()
        rec["source"] += f" + {name}"
        _put(pdir / "props_record.json", rec)
        pr = {"kit": kit, "placements": {"pre": sha1b(pre_pl), "post": sha1(pdir / "placements.json")},
              "record": {"pre": sha1b(pre_rec), "post": sha1(pdir / "props_record.json")}}
    _put(root / f"xxi_world_{name}.json", {
        "schema": "t", "world": name, "pack_path": f"{XB}/{new}", "old_path": f"{XB}/{old}", "pack": listing(root / new),
        "look": {"pre": sha1b(raw), "post": sha1b(post)}, "backup": backup, "props": pr})


def _base(root):
    _put(root / "p/scenery.json", {"missions": {"_C_1": "_C_1"}, "note": "base."})
    _put(root / "p/source.json", {"missions": {}, "note": ""})
    _put(root / "p/SOURCES.md", b"base\n")
    _put(root / "p/_C_1/blockout.json", {})
    _put(root / "pr/placements.json", {"missions": {"_C_1": "x"}})
    _put(root / LOOK, {"parts": {"mission_look": {"paths": {"--xxi-props=": "pr"}}, "scenery": {"note": "base.", "paths": {"--xxi-scenery=": "p"}}}})


def _snap(root):
    return {p.relative_to(root).as_posix(): sha1(p) for p in root.rglob("*") if p.is_file()}


def _shown(root):
    """What the game sees: the content of every folder the look names (folder NAMES keep the suffix of a removed link)."""
    raw = (root / LOOK).read_bytes()
    return {key: _snap(root / v) for key, v in look_paths(root, raw).items()}, json.loads(raw)["parts"]["scenery"]["note"]


def _props_base(root):
    _base(root)
    pl = json.dumps({"missions": {"_C_1": []}}, indent=1).encode()
    _put(root / PROPS / "placements.json", pl)
    _put(root / PROPS / "props_record.json", {"files": [], "placements_sha256": hashlib.sha256(pl).hexdigest(), "source": "base"})


def _refused(fn):
    try:
        fn()
    except Refused as e:
        return str(e)
    return None


def _selftest_paths(t, check):
    """Every path from a record, a look or a journal that leaves root or names a protected folder is refused, nothing written."""
    bad = ["../out", "a/../../out", "/abs", "\\abs", "C:/abs", "backup_original/x", "Baseline_Root/x", "godot/data/x",
           "original_runtime/x", "original_runtime./x", "p//x", ""]
    root = t / "paths"
    _base(root)
    _stage(root, "s1", "_C_11")
    _world(root, "W", "_C_22")
    check(all(_refused(lambda: contain(root, b, "t")) for b in bad), "contain() refuses every bad path")
    check(contain(root, "p/_C_1", "t") == "p/_C_1", "contain() lets a good path through")
    before = _snap(root)

    def tamper(name, edit, what):
        p = root / name
        raw = p.read_bytes()
        doc = json.loads(raw)
        edit(doc)
        _put(p, doc)
        why = _refused(lambda: plan_remove(root, "s1"))
        check(why is not None and ("not allowed" in why or "plain name" in why), "refused: " + what)
        _put(p, raw)
    tamper("xxi_install1.json", lambda d: d.update(backup="../x"), "stage record backup with ..")
    tamper("xxi_install1.json", lambda d: d.update(new_roots=["original_runtime/x"]), "stage record new_roots protected")
    tamper("xxi_world_W.json", lambda d: d.update(pack_path=f"{XB}/../../x"), "world record pack_path with ..")
    tamper("xxi_world_W.json", lambda d: d.update(old_path=str(t / "x")), "world record old_path absolute")
    tamper("xxi_world_W.json", lambda d: d.update(backup={"../../x": "0"}), "world record backup name with ..")
    tamper("xxi_world_W.json", lambda d: d.update(props={"kit": ".."}), "world record props kit ..")
    raw = (root / LOOK).read_bytes()
    check(_refused(lambda: look_paths(root, raw.replace(b'"pr_s1"', b'"../pr_s1"'))) is not None, "refused: look path with ..")
    for plan in ({"writes": {"../x": b"1"}, "moves": [], "later": []}, {"writes": {}, "moves": ["backup_original"], "later": []},
                 {"writes": {}, "moves": ["godot/data/x"], "later": []}):
        check(_refused(lambda: apply(root, "s1", plan)) is not None and not (root / STORE).exists(), "refused: apply() of a bad plan")
    check(_snap(root) == before, "path refusals wrote nothing")
    apply(root, "s1", plan_remove(root, "s1"))
    jp = root / STORE / "s1" / "journal.json"
    j = json.loads(jp.read_bytes())
    j["moves"][0] = "../x"
    _put(jp, j)
    check(_refused(lambda: restore(root, "s1", True)) is not None, "refused: journal move with ..")
    check(_refused(lambda: restore(root, "../s1", True)) is not None, "refused: id with ..")


def _selftest_props(t, check):
    full, ref = t / "props", t / "props_ref"
    steps = [("P", lambda r: _world(r, "P", "_C_22", True)), ("Q", lambda r: _world(r, "Q", "_C_44", True))]
    _props_base(full)
    for _, f in steps:
        f(full)
    _props_base(ref)
    steps[1][1](ref)
    before = _snap(full)
    apply(full, "P", plan_remove(full, "P"))
    check(_shown(full) == _shown(ref) and _snap(full / PROPS) == _snap(ref / PROPS), "two props worlds: remove the first = never installed")
    q = json.loads((full / "xxi_world_Q.json").read_bytes())
    check(q["props"]["placements"] == json.loads((ref / "xxi_world_Q.json").read_bytes())["props"]["placements"]
          and q["props"]["record"]["post"] == sha1(full / PROPS / "props_record.json")
          and q["backup"]["props_record.json"] == sha1(full / "xxi_world_Q" / "props_record.json"), "two props worlds: later record true")
    restore(full, "P", True)
    check(_snap(full) == before, "two props worlds: restore byte-identical")
    bk = full / "xxi_world_Q" / "props_record.json"          # the record after P = the backup of Q
    d = json.loads(bk.read_bytes())
    d["source"] = "hand edit " + d["source"]
    _put(bk, d)
    why = _refused(lambda: plan_remove(full, "P"))
    check(why is not None and "does not start" in why, "props source not starting with the earlier one is refused")


def _selftest_chainfix(t, check):
    """Bad look leaves no xxi_removed orphan; a missing props file is a clear Refused, never a TypeError."""
    root = t / "orphan"
    _base(root)
    _stage(root, "s1", "_C_11")
    plan = plan_remove(root, "s1")
    plan["writes"][LOOK] = b'{"parts": {"x": {"paths": {"--x=": "../evil"}}}}'
    before = _snap(root)
    check(_refused(lambda: apply(root, "s1", plan)) is not None and not (root / STORE).exists() and _snap(root) == before,
          "bad look: refused, no xxi_removed orphan, nothing changed")
    plan = plan_remove(root, "s1")
    orig = write_atomic

    def boom(p, data):
        if p.name == "journal.json":
            raise OSError("disk")
        return orig(p, data)
    globals()["write_atomic"] = boom
    try:
        try:
            apply(root, "s1", plan)
        except OSError:
            pass
    finally:
        globals()["write_atomic"] = orig
    check(not (root / STORE).exists() and _snap(root) == before, "failed journal write: store cleaned up")
    pr = t / "noprops"
    _props_base(pr)
    _world(pr, "P", "_C_22", True)
    _world(pr, "Q", "_C_44", True)
    for victim, rel in (("later backup", pr / "xxi_world_Q" / "props_record.json"), ("live props", pr / PROPS / "props_record.json")):
        raw = rel.read_bytes()
        rel.unlink()
        try:
            why = _refused(lambda: plan_remove(pr, "P"))
        except Exception as e:
            why = None
            print("   raised", type(e).__name__, e)
        check(why is not None and "missing" in why and "props_record.json" in why, f"missing props file ({victim}): clear refusal naming the file")
        _put(rel, raw)


def _selftest_warnings(t, check):
    root = t / "warn"
    _base(root)
    _stage(root, "s1", "_C_11")
    _stage(root, "s2", "_C_22")
    WARNINGS.clear()
    chain(root)
    check(not WARNINGS, "whole chain: no warning")
    raw = (root / LOOK).read_bytes()
    _put(root / LOOK, raw + b" ")
    check(chain(root) == [] and any("matches NO record" in w for w in WARNINGS), "hand-edited current look: warned")
    _put(root / LOOK, raw)
    pre = (root / "xxi_look.json.pre_s2").read_bytes()
    _put(root / "xxi_look.json.pre_s2", pre + b" ")
    d = json.loads((root / "xxi_install2.json").read_bytes())
    d["look_sha_before"] = hashlib.sha256(pre + b" ").hexdigest()
    _put(root / "xxi_install2.json", d)
    WARNINGS.clear()
    check([x.id for x in chain(root)] == ["s2"] and any("stops before s2" in w for w in WARNINGS), "hand edit between two links: warned")
    doc = json.loads(raw)
    doc["parts"]["gone"] = {"paths": {"--x=": "no_such_folder"}}
    _put(root / LOOK, doc)
    _put(root / "xxi_install2.json", dict(d, look_sha_after=hashlib.sha256((root / LOOK).read_bytes()).hexdigest()))
    WARNINGS.clear()
    mirror(root, t / "warn_mirror")
    check(any("no_such_folder" in w for w in WARNINGS), "mirror: missing look path warned")
    WARNINGS.clear()


def _selftest_folders(t, check):
    root = t / "folders"
    for rel in ("top/a/b/f", "top/a/keep", "p/q/f", "look/only/f"):
        _put(root / rel, b"1")
    (root / "p/empty").mkdir()
    _put(root / LOOK, {"parts": {"x": {"paths": {"--x=": "look/only"}}}})
    apply(root, "x", {"writes": {"top/a/b/f": None, "p/q/f": None, "look/only/f": None}, "moves": [], "later": []})
    check(not (root / "top/a/b").exists() and (root / "top/a").is_dir() and not (root / "p/q").exists() and (root / "p/empty").is_dir()
          and (root / "look/only").is_dir(), "apply() removes only folders it emptied (not the look's, not a top folder)")
    restore(root, "x", True)
    check(all((root / r).is_file() for r in ("top/a/b/f", "p/q/f", "look/only/f")), "restore brings the files back")


def selftest():
    ok = True

    def check(cond, what):
        nonlocal ok
        print(("  ok    " if cond else "  FAIL  ") + what)
        ok = ok and cond
    t = Path(tempfile.mkdtemp(prefix="xxi_chain_"))
    try:
        steps = [("s1", lambda r: _stage(r, "s1", "_C_11")), ("W", lambda r: _world(r, "W", "_C_22")),
                 ("s3", lambda r: _stage(r, "s3", "_C_33")), ("V", lambda r: _world(r, "V", "_C_44"))]
        full = t / "full"
        _base(full)
        for _, f in steps:
            f(full)
        before = _snap(full)
        check([x.id for x in chain(full)] == ["s1", "W", "s3", "V"], "chain found, oldest first")
        for gone, _ in steps:
            apply(full, gone, plan_remove(full, gone))
            ref = t / ("ref_" + gone)
            _base(ref)
            for lid, f in steps:
                if lid != gone:
                    f(ref)
            check(_shown(full) == _shown(ref), f"remove {gone}: the game sees the same as a chain installed without it")
            check([x.id for x in chain(full)] == [lid for lid, _ in steps if lid != gone], f"remove {gone}: chain still linked")
            for x in chain(full):              # every record still describes its own folders
                if x.world:
                    check(x.rec["pack"] == listing(full / x.new_roots[0]) and x.rec["backup"][LOOK] == sha1(x.look_bk), f"remove {gone}: record of {x.id} true")
            restore(full, gone, True)
            check(_snap(full) == before, f"restore {gone}: byte-identical")
        _stage(full, "s5", "_C_55", lambda new: _put(full / new[0] / "m_s1" / "blockout.json", {"patched": 1}))
        try:
            plan_remove(full, "s1")
            check(False, "a dependent later stage is refused")
        except Refused as e:
            check("s5 builds on s1" in str(e), "a dependent later stage is refused by name")
        apply(full, "W", plan_remove(full, "W"))
        _stage(full, "s6", "_C_66")
        try:
            restore(full, "W", True)
            check(False, "restore after a newer install is refused")
        except Refused:
            check(True, "restore after a newer install is refused")
        for part in (_selftest_paths, _selftest_props, _selftest_chainfix, _selftest_warnings, _selftest_folders):
            part(t, check)
    finally:
        shutil.rmtree(t, ignore_errors=True)
    print("selftest " + ("PASSED" if ok else "FAILED"))
    return ok


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("cmd", choices=["list", "remove", "restore", "mirror", "selftest"])
    ap.add_argument("id", nargs="?")
    ap.add_argument("--root")
    ap.add_argument("--yes", action="store_true")
    ap.add_argument("--live", action="store_true")
    ns = ap.parse_args()
    if ns.cmd == "selftest":
        return 0 if selftest() else 3
    root = Path(ns.root).resolve() if ns.root else HERE
    if ns.cmd in ("remove", "restore") and not ns.id:
        ap.error("ID is required")
    try:
        if ns.cmd == "list":
            print("chain (oldest first): " + " ".join(x.id for x in chain(root)))
            if (root / STORE).is_dir():
                print("removed: " + " ".join(sorted(os.listdir(root / STORE))))
        elif ns.cmd == "mirror":
            if not ns.root:
                ap.error("--root DIR is required")
            print(f"mirror of {len(mirror(HERE, root))} links in {root}")
        else:
            write = ns.yes
            if write and root == HERE and not ns.live:
                raise Refused("this is the live build folder: pass --live if you mean it")
            if ns.cmd == "remove":
                plan = plan_remove(root, ns.id)
                print(f"remove {ns.id}: {len(plan['writes'])} files rewritten or deleted, {len(plan['moves'])} moved to {STORE}/{ns.id}; "
                      f"kept applied: {' '.join(plan['later']) or '(none later)'}")
                if write:
                    apply(root, ns.id, plan)
            else:
                j = restore(root, ns.id, write)
                print(f"restore {ns.id}: {len(j['writes'])} files, {len(j['moves'])} moves")
            print("done" if write else "checks passed, nothing written (add --yes)")
        return 0
    except Refused as e:
        print(f"REFUSED (nothing changed): {e}")
        return 3


if __name__ == "__main__":
    sys.exit(main())
