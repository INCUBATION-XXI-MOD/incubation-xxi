"""xxi_build_packs.py -- the single deterministic, idempotent pack builder of the XXI look (engine recovery sprint, 2026-12-14; audit rounds 1 and 2 fixed).

It compiles the runtime mod tree (xxi_look.json + every pack the look points at + godot_hd) from a SOURCES INDEX (xxi_sources.json,
schema xxi.sources/1, versioned next to this tool) into a fresh folder. It replaces the LIFO install/undo chain: a world or a stage is a LAYER in
the index; adding or removing one = editing the layer list and rebuilding. Python stdlib only. Design: qa/audit_recovery/BUILDER_DESIGN.md.

  python xxi_build_packs.py manifest --out FILE              sha256 manifest of the whole live tree (rollback reference). Read only.
  python xxi_build_packs.py index    --out FILE [--index F]  re-derive the sources index from the live tree; waivers, layer switches and lod1
                                                             lists are CARRIED from --index, never reset; never writes the live index
  python xxi_build_packs.py gate     [--report-only] [--index F] [--report F] [--cache DIR]
  python xxi_build_packs.py build    --out DIR [--index F] [--cache DIR] [--report F] [--discard-journal]   gate + compile; refuses on violations
                                                             (--discard-journal = manual recovery from a damaged .xxi_journal.json)
  python xxi_build_packs.py verify   --out DIR [--index F] [--manifest F] [--report F]     DIR against the live manifest
  python xxi_build_packs.py repin    --out INDEXFILE [--index F] [--accept-new]   re-pin every waiver to today's offenders; prints a diff and
                                                             refuses to ADD or RAISE a pin without --accept-new (removing/lowering is free)
  python xxi_build_packs.py freeze   --store DIR --out INDEXFILE [--index F]   copy every frozen_live source into a store, write a repointed index
  python xxi_build_packs.py selftest

Writes only under XXI_Century_Mod_Build/qa/audit_recovery/ or the tool-owned release dir XXI_Century_Mod_Build/xxi_runtime/ (--out, --report,
--cache, --manifest, --store); an existing file is overwritten only when it carries the EXACT schema the command writes (any other kind of
file, even another xxi.* one, is refused); everything under qa/audit_recovery/snapshot/ is write-once; a folder needs the tool's marker file.
Exit codes: 0 ok, 1 gate violations / verify differences, 2 usage or configuration error, 3 build refused (source missing/changed, gate), 4 internal error."""
import argparse
import base64
import contextlib
import copy
import datetime
import fnmatch
import hashlib
import io
import json
import os
import posixpath
import re
import shutil
import stat
import struct
import subprocess
import sys
import tempfile
import traceback
import urllib.parse
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent                      # XXI_Century_Mod_Build ($B)
AUDIT = HERE / "qa" / "audit_recovery"
RUNTIME = HERE / "xxi_runtime"
OUT_ROOTS = [AUDIT, RUNTIME]                                # the only places the tool may write or read its work files (selftest swaps it)
DEFAULT_INDEX = HERE / "xxi_sources.json"                   # versioned home of the index (the single source of truth for waivers)
SNAPSHOT = AUDIT / "snapshot"                               # rollback references: write-once, no command may overwrite anything in here
DEFAULT_MANIFEST = SNAPSHOT / "LIVE_MANIFEST_2026-12-14.json"
SKIP_NAMES = {"__pycache__"}
SKIP_SUFFIX = (".tmp186", ".tmp_install", ".pyc", ".xbp_tmp", ".xbp_new")
TEMP_SUFFIX = (".xbp_tmp", ".xbp_new")
CHUNK = 1 << 20
SCHEMA = "xxi.sources/1"
MANIFEST_SCHEMA = "xxi.live_manifest/1"
GATE_SCHEMA = "xxi.gate_report/1"
BUILD_REPORT_SCHEMA = "xxi.build_report/1"
VERIFY_SCHEMA = "xxi.verify_report/1"
JOURNAL_SCHEMA = "xxi.journal/1"
BUILD_SCHEMA = "xxi.build/1"
MARKER = ".xxi_build"
BUILD_MANIFEST = "BUILD_MANIFEST.json"
JOURNAL = ".xxi_journal.json"
RUNTIME_MARKER = ".xxi_runtime"
CACHE_MARKER = ".xxi_cache"
STORE_MARKER = ".xxi_store"
RESERVED = {MARKER.lower(), BUILD_MANIFEST.lower(), JOURNAL.lower()}
LIMITS = {"unit_tri_lod0": 20000, "unit_tri_lod1": 8000, "unit_tex": 2048, "world_tex": 1024, "ui_tex": 4096, "data_tex": 4096}   # CLAUDE.md s.2, hard
PACK_LEVEL = ("scenery.json", "source.json", "SOURCES.md")
IMG_EXT = (".png", ".jpg", ".jpeg", ".webp", ".dds", ".ktx2")
COMPRESSED_EXT = (".dds", ".ktx2")                              # .ctex is NOT here: it is unsupported (cannot be measured)
MODEL_EXT = (".glb", ".gltf")
UNSUPPORTED_EXT = (".obj", ".fbx", ".tscn", ".tga", ".bmp", ".exr", ".hdr", ".ctex")      # cannot be measured -> not allowed in a gated class
GATED = ("unit", "prop", "world")
CLASSES = ("unit", "prop", "world", "ui", "data")
MODES = ("overlay", "replace")
KNOWN_GENS = ("scenery_json",)
NUMERIC_KINDS = ("tri_lod0", "tri_lod1", "tex_unit_size", "tex_world_size", "tex_ui_size", "tex_data_size")
KINDS = NUMERIC_KINDS + ("raw_png_duplicate", "unit_png_pages", "unsupported_format", "tex_unparsable", "glb_unreadable", "standin_unreadable")
EXIT_OK, EXIT_DIFF, EXIT_CONFIG, EXIT_REFUSED, EXIT_INTERNAL = 0, 1, 2, 3, 4
SKIP_LOG = set()                                            # entries walk_files skipped on purpose (reported, never silent)


class Refused(Exception):
    """A build/verify step refused; nothing was written (exit 3)."""


class ConfigError(Refused):
    """Usage or configuration error: bad path, bad date, bad index (exit 2)."""


# ----------------------------------------------------------------------------------------------------------------- basics
def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(CHUNK), b""):
            h.update(chunk)
    return h.hexdigest()


def sha256_bytes(b):
    return hashlib.sha256(b).hexdigest()


def is_link(p):
    """Symlink (any file or folder) or a folder reparse point (junction)."""
    try:
        st = os.lstat(p)
    except OSError:
        return False
    if stat.S_ISLNK(st.st_mode):
        return True
    return stat.S_ISDIR(st.st_mode) and bool(getattr(st, "st_file_attributes", 0) & 0x400)


def walk_files(root, exclude=(), skipped=None, skip_temp=True):
    """Sorted [(rel posix path, absolute Path)] of every file under root (a file or a folder); `exclude` = rel path prefixes to skip.
    Nothing is dropped silently: skipped temp files / __pycache__ go to SKIP_LOG (or `skipped`); a symlink, a junction, a folder that cannot be
    read or an entry that is not a regular file is REFUSED by name. skip_temp=False (output trees) keeps leftover temp files visible."""
    root = Path(root)
    log = SKIP_LOG if skipped is None else skipped
    if is_link(root):
        raise Refused(f"{root} is a symlink or junction; refused")
    if root.is_file():
        return [(root.name, root)]

    def onerr(e):
        raise Refused(f"cannot read folder {getattr(e, 'filename', root)}: {e}")

    def excluded(rel):
        return any(rel == e.rstrip("/") or rel.startswith(e.rstrip("/") + "/") for e in exclude)

    out = []
    for cur, dirs, files in os.walk(root, onerror=onerr):
        keep = []
        for d in sorted(dirs):
            full = Path(cur) / d
            rel = full.relative_to(root).as_posix()
            if is_link(full):
                raise Refused(f"{full} is a symlink or junction; refused")
            if d in SKIP_NAMES:
                log.add(rel + "/")
            elif not excluded(rel):
                keep.append(d)
        dirs[:] = keep
        for n in sorted(files):
            full = Path(cur) / n
            rel = full.relative_to(root).as_posix()
            st = os.lstat(full)
            if stat.S_ISLNK(st.st_mode):
                raise Refused(f"{full} is a symlink; refused")
            if not stat.S_ISREG(st.st_mode):
                raise Refused(f"{full} is not a regular file (unknown entry); refused")
            if excluded(rel):
                continue
            if skip_temp and n.endswith(SKIP_SUFFIX):
                log.add(rel)
                continue
            out.append((rel, full))
    out.sort(key=lambda t: t[0])
    return out


def skip_summary():
    return {"count": len(SKIP_LOG), "sample": sorted(SKIP_LOG)[:20]}


class Hasher:
    """sha256 with a (device, inode) cache so hard-linked copies (the legacy pack chain) are read once."""

    def __init__(self):
        self.cache = {}
        self.reads = 0

    def __call__(self, path):
        st = os.stat(path)
        key = (st.st_dev, st.st_ino) if st.st_nlink > 1 and st.st_ino else None
        if key and key in self.cache:
            return self.cache[key], st.st_size
        digest = sha256_file(path)
        self.reads += 1
        if key:
            self.cache[key] = digest
        return digest, st.st_size


HASH = Hasher()


def tree_hash(entries):
    """entries = [(rel, sha256, size)] -> sha256 of the sorted 'rel NUL sha256 NUL size LF' lines (same definition as the manifest)."""
    return sha256_bytes("".join(f"{r}\0{d}\0{z}\n" for r, d, z in sorted(entries)).encode("utf-8"))


def dump_json(doc, style=None, sort_keys=False):
    """JSON as BYTES (never through a text-mode file, so newlines are exactly style['nl'], default LF, on every platform)."""
    st = style or {"ascii": True, "nl": "\n", "tail": "\n"}
    body = json.dumps(doc, indent=1, ensure_ascii=st["ascii"], sort_keys=sort_keys)
    return (body.replace("\n", st["nl"]) + st["tail"]).encode("utf-8")


def detect_style(raw):
    """(doc, style) of a JSON file in the json.dumps(indent=1) family; style None if it cannot be given back byte-identical."""
    text = raw.decode("utf-8")
    doc = json.loads(text)
    nl = "\r\n" if "\r\n" in text else "\n"
    for ascii_ in (True, False):
        body = json.dumps(doc, indent=1, ensure_ascii=ascii_).replace("\n", nl)
        for tail in ("", nl):
            if (body + tail).encode("utf-8") == raw:
                return doc, {"ascii": ascii_, "nl": nl, "tail": tail}
    return doc, None


def rmtree(p):
    def fix(func, path, exc):
        os.chmod(path, stat.S_IWRITE)
        func(path)
    try:
        shutil.rmtree(p, onexc=fix)
    except TypeError:                                                     # python < 3.12
        shutil.rmtree(p, onerror=lambda f, pa, ei: fix(f, pa, ei))


def write_atomic(path, data):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".xbp_tmp")
    with open(tmp, "wb") as f:
        f.write(data)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


# ----------------------------------------------------------------------------------------------------- dates, paths, guards
DATE_RE = re.compile(r"[0-9]{4}-[0-9]{2}-[0-9]{2}")


def parse_date(s, what):
    """Strict YYYY-MM-DD -> datetime.date; anything else is a configuration error."""
    if not isinstance(s, str) or not DATE_RE.fullmatch(s):
        raise ConfigError(f"{what}: {s!r} is not a YYYY-MM-DD date")
    try:
        return datetime.date(int(s[:4]), int(s[5:7]), int(s[8:10]))
    except ValueError:
        raise ConfigError(f"{what}: {s!r} is not a real calendar date")


def today_date():
    return datetime.date.today()


BAD_CHARS = set('<>:"|?*\0')


def safe_rel(s, what, allow_empty=False):
    """A relative POSIX path from the index: no '..', no '.', no empty segment, no backslash, no absolute or drive path, no reserved chars."""
    if not isinstance(s, str):
        raise ConfigError(f"{what}: {s!r} is not a string")
    if s == "":
        if allow_empty:
            return s
        raise ConfigError(f"{what}: empty path")
    if "\\" in s or s.startswith("/") or re.match(r"^[A-Za-z]:", s):
        raise ConfigError(f"{what}: {s!r} is absolute, has a drive letter or a backslash")
    for seg in s.split("/"):
        if seg in ("", ".", ".."):
            raise ConfigError(f"{what}: {s!r} has an empty, '.' or '..' segment")
        if seg != seg.strip() or seg.endswith(".") or any(c in BAD_CHARS for c in seg):
            raise ConfigError(f"{what}: {s!r} has a segment that is not portable ({seg!r})")
    return s


def norm(p):
    return os.path.normcase(os.path.normpath(str(p)))


def inside(path, root):
    try:
        Path(path).resolve().relative_to(Path(root).resolve())
        return True
    except ValueError:
        return False


def owned_or_new(path, what, schema):
    """An existing file may be overwritten only when it is a JSON file with EXACTLY `schema` (the one the calling command writes);
    a file of any other kind (another xxi.* schema, no schema, not JSON, a folder) is refused."""
    p = Path(path)
    if not p.exists():
        return
    if p.is_dir():
        raise ConfigError(f"{what} {p} is a folder")
    got = None
    try:
        if p.stat().st_size <= (64 << 20):
            d = json.loads(p.read_bytes().decode("utf-8"))
            got = d.get("schema") if isinstance(d, dict) else None
    except (OSError, ValueError):
        got = None
    if got != schema:
        raise ConfigError(f"{what} {p} exists and is not a {schema} file (its schema: {got!r}); refusing to overwrite a file of another kind")


def in_snapshot(p):
    return norm(p).startswith(norm(SNAPSHOT.resolve()) + os.sep)


def guard_out(path, what, roots=None, schema=None):
    """Every path the tool reads as its own or writes must lie strictly inside qa/audit_recovery/ or xxi_runtime/ (never elsewhere).
    schema: the path is a FILE this command writes: an existing file there must carry exactly that schema, and nothing under
    qa/audit_recovery/snapshot/ is ever overwritten (write-once)."""
    roots = OUT_ROOTS if roots is None else roots
    p = Path(path).resolve()
    if not any(norm(p).startswith(norm(r.resolve()) + os.sep) for r in roots):
        raise ConfigError(f"{what} {p} is outside the allowed folders ({', '.join(str(r) for r in roots)})")
    rt = RUNTIME.resolve()
    if inside(p, rt) and rt in [r.resolve() for r in roots]:
        if rt.exists() and any(rt.iterdir()) and not (rt / RUNTIME_MARKER).is_file():
            raise ConfigError(f"{rt} is not empty and has no {RUNTIME_MARKER} marker; the tool does not own it")
        if not rt.exists():
            rt.mkdir(parents=True)
        if not (rt / RUNTIME_MARKER).is_file():
            write_atomic(rt / RUNTIME_MARKER, dump_json({"schema": "xxi.runtime_root/1"}))
    if schema is not None:
        if in_snapshot(p) and p.exists():
            raise ConfigError(f"{what} {p} is in the snapshot folder, which is write-once; give a new file name")
        owned_or_new(p, what, schema)
    return p


def guard_dir(path, what, marker, roots=None):
    """A work folder (build out, cache, store): guarded; when it exists and is not empty it must carry `marker`."""
    p = guard_out(path, what, roots)
    if in_snapshot(p):
        raise ConfigError(f"{what} {p} is inside the write-once snapshot folder")
    if p.exists():
        if not p.is_dir():
            raise ConfigError(f"{what} {p} is not a folder")
        if any(p.iterdir()) and not (p / marker).is_file():
            raise ConfigError(f"{what} {p} is not empty and was not made by this tool (no {marker}); give a fresh folder")
    return p


def mark_dir(p, marker, doc):
    p.mkdir(parents=True, exist_ok=True)
    if not (p / marker).is_file():
        write_atomic(p / marker, dump_json(doc))


def write_report(path, doc):
    path = guard_out(path, "report", schema=doc["schema"])
    write_atomic(path, dump_json(doc, sort_keys=True))
    return path


# ---------------------------------------------------------------------------------------------------------- inspectors (stdlib)
def sniff_dims(b):
    """(width, height) from the first bytes of a PNG / JPEG / WebP / DDS / KTX2 image, else None. Never raises."""
    try:
        d = _sniff(b)
    except (struct.error, IndexError, ValueError):
        return None
    return d if d and d[0] > 0 and d[1] > 0 else None


def _sniff(b):
    if b[:8] == b"\x89PNG\r\n\x1a\n" and len(b) >= 24 and b[12:16] == b"IHDR":
        return struct.unpack(">II", b[16:24])
    if b[:4] == b"DDS " and len(b) >= 20:
        h, w = struct.unpack("<II", b[12:20])
        return w, h
    if b[:12] == b"\xabKTX 20\xbb\r\n\x1a\n" and len(b) >= 28:
        w, h = struct.unpack("<II", b[20:28])
        return w, h
    if b[:4] == b"RIFF" and b[8:12] == b"WEBP" and len(b) >= 30:
        tag = b[12:16]
        if tag == b"VP8 ":
            return struct.unpack("<HH", b[26:30])[0] & 0x3FFF, struct.unpack("<HH", b[26:30])[1] & 0x3FFF
        if tag == b"VP8L":
            bits = struct.unpack("<I", b[21:25])[0]
            return (bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1
        if tag == b"VP8X":
            return int.from_bytes(b[24:27], "little") + 1, int.from_bytes(b[27:30], "little") + 1
        return None
    if b[:2] == b"\xff\xd8":
        i = 2
        while i + 9 < len(b):
            if b[i] != 0xFF:
                i += 1
                continue
            m = b[i + 1]
            if m in (0xD8, 0x01) or 0xD0 <= m <= 0xD7:
                i += 2
                continue
            seg = struct.unpack(">H", b[i + 2:i + 4])[0]
            if 0xC0 <= m <= 0xCF and m not in (0xC4, 0xC8, 0xCC):
                h, w = struct.unpack(">HH", b[i + 5:i + 9])
                return w, h
            i += 2 + seg
    return None


def image_dims(path):
    try:
        with open(path, "rb") as f:
            head = f.read(65536)
        d = sniff_dims(head)
        if d is None and head[:2] == b"\xff\xd8":
            with open(path, "rb") as f:
                d = sniff_dims(f.read(8 << 20))
        return d
    except OSError:
        return None


GLB_JSON, GLB_BIN = 0x4E4F534A, 0x004E4942
MAX_INSTANCE_VISITS = 1_000_000


def _acc_count(acc, i):
    c = acc[i]["count"]
    if not isinstance(c, int) or c < 0:
        raise ValueError(f"accessor {i} has a bad count {c!r}")
    return c


def _mesh_tris(doc):
    """Triangles per mesh, primitive by primitive (indices count, else POSITION count; modes 4 list, 5 strip, 6 fan; 0-3 none). Raises ValueError by name."""
    acc = doc.get("accessors", [])
    per_mesh = []
    for mi, mesh in enumerate(doc.get("meshes", [])):
        t = 0
        for pi, prim in enumerate(mesh.get("primitives", [])):
            where = f"mesh {mi} primitive {pi}"
            mode = prim.get("mode", 4)
            if "indices" in prim:
                n = _acc_count(acc, prim["indices"])
            elif "POSITION" in (prim.get("attributes") or {}):
                n = _acc_count(acc, prim["attributes"]["POSITION"])
            else:
                raise ValueError(f"{where}: no indices and no POSITION attribute (triangle count unknown)")
            if mode == 4:
                t += n // 3
            elif mode in (5, 6):
                t += max(n - 2, 0)
            elif mode in (0, 1, 2, 3):
                pass
            else:
                raise ValueError(f"{where}: unknown mode {mode!r}")
        per_mesh.append(t)
    return per_mesh


def _mesh_uses(doc):
    """{mesh index: instance count}: nodes reachable from the scene roots, multiplied through the node tree and EXT_mesh_gpu_instancing."""
    nodes = doc.get("nodes", [])
    acc = doc.get("accessors", [])
    children = {c for n in nodes for c in n.get("children", [])}
    scenes = doc.get("scenes")
    if scenes:
        roots = list(scenes[doc.get("scene", 0)].get("nodes", []))
    else:
        roots = [i for i in range(len(nodes)) if i not in children]
    uses, visits = {}, 0
    stack = [(r, 1, 0) for r in roots]
    while stack:
        i, mult, depth = stack.pop()
        visits += 1
        if visits > MAX_INSTANCE_VISITS or depth > 512:
            raise ValueError("node graph too large or cyclic")
        node = nodes[i]
        inst = 1
        ext = (node.get("extensions") or {}).get("EXT_mesh_gpu_instancing")
        if ext:
            counts = [_acc_count(acc, a) for a in (ext.get("attributes") or {}).values()]
            inst = counts[0] if counts else 1
        if "mesh" in node:
            uses[node["mesh"]] = uses.get(node["mesh"], 0) + mult * inst
        for c in node.get("children", []):
            stack.append((c, mult * inst, depth + 1))
    return uses


def gltf_info(path, ext=None):
    """{'tris', 'images': [(label, w, h)], 'unparsable': [(label, why)], 'error': str|None} of a .glb or .gltf. Never raises on a bad file."""
    out = {"tris": 0, "images": [], "unparsable": [], "error": None}
    try:
        path = Path(path)
        ext = (ext or path.suffix).lower()
        size = path.stat().st_size
        bin_start = bin_len = None
        with open(path, "rb") as f:
            if ext == ".glb":
                head = f.read(12)
                if len(head) < 12 or head[:4] != b"glTF":
                    out["error"] = "not a glb"
                    return out
                total = struct.unpack("<I", head[8:12])[0]
                if total > size:
                    out["error"] = f"glb header says {total} bytes, file has {size} (truncated)"
                    return out
                clen, ctype = struct.unpack("<II", f.read(8))
                if ctype != GLB_JSON or clen > size - 20:
                    out["error"] = "first chunk is not a JSON chunk of a sane length"
                    return out
                doc = json.loads(f.read(clen).decode("utf-8"))
                pos = 20 + clen
                while pos + 8 <= size:
                    f.seek(pos)
                    cl, ct = struct.unpack("<II", f.read(8))
                    if ct == GLB_BIN:
                        bin_start, bin_len = pos + 8, min(cl, size - pos - 8)
                        break
                    pos += 8 + cl
            else:
                doc = json.loads(f.read().decode("utf-8"))
        if not isinstance(doc, dict):
            out["error"] = "JSON root is not an object"
            return out
        per_mesh = _mesh_tris(doc)
        uses = _mesh_uses(doc)
        out["tris"] = sum(per_mesh[i] * c for i, c in uses.items() if 0 <= i < len(per_mesh)) if uses else sum(per_mesh)

        def buffer_range(bi, off, length):
            buf = doc["buffers"][bi]
            uri = buf.get("uri")
            if uri is None:
                if bin_start is None:
                    return None, "bufferView image but the glb has no BIN chunk"
                if off + length > bin_len:
                    return None, "bufferView lies outside the BIN chunk"
                with open(path, "rb") as g:
                    g.seek(bin_start + off)
                    return g.read(length), None
            data = _uri_bytes(uri, path.parent, off, length)
            return (data, None) if data is not None else (None, f"buffer uri {uri[:40]!r} cannot be read")

        imgs = doc.get("images", [])
        base_labels = [(i.get("name") if isinstance(i, dict) and isinstance(i.get("name"), str) and i.get("name") else f"image{k}") for k, i in enumerate(imgs)]
        # labels are part of a waiver pin path (file#label): a label shared by several images would let one pin cover all of them -> pin per index
        labels = [f"{b}~{k}" if base_labels.count(b) > 1 else b for k, b in enumerate(base_labels)]
        for k, img in enumerate(imgs):
            label = labels[k]
            d, why = None, None
            if "bufferView" in img:
                bv = doc["bufferViews"][img["bufferView"]]
                blob, why = buffer_range(bv["buffer"], bv.get("byteOffset", 0), min(bv["byteLength"], 8 << 20))
                if blob is not None:
                    d = sniff_dims(blob)
                    why = None if d else "unreadable image header"
            elif isinstance(img.get("uri"), str):
                uri = img["uri"]
                if uri.startswith("data:"):
                    blob = _data_uri(uri)
                    d = sniff_dims(blob) if blob else None
                    why = None if d else "data uri is not base64 image data or has an unreadable header"
                else:
                    p = _local_uri(uri, path.parent)
                    if p is None:
                        why = f"uri {uri[:60]!r} points outside the model folder"
                    elif not p.is_file():
                        why = f"image file {uri[:60]!r} is missing"
                    else:
                        d = image_dims(p)
                        why = None if d else "unreadable image header"
            else:
                why = "image has neither bufferView nor uri"
            if d:
                out["images"].append((label, d[0], d[1]))
            else:
                out["unparsable"].append((label, why or "unreadable"))
    except Exception as e:                                             # a malformed file is a violation, never a crash
        out["error"] = f"{type(e).__name__}: {e}"[:200]
    return out


def glb_info(path):
    return gltf_info(path, ".glb")


def _data_uri(uri):
    head, _, payload = uri.partition(",")
    if not head.endswith(";base64"):
        return None
    try:
        return base64.b64decode(payload, validate=False)
    except ValueError:
        return None


def _local_uri(uri, folder):
    p = (Path(folder) / urllib.parse.unquote(uri)).resolve()
    return p if inside(p, folder) else None


def _uri_bytes(uri, folder, off, length):
    """bytes of [off, off+length) of a buffer uri (data: or file), or None."""
    if uri.startswith("data:"):
        blob = _data_uri(uri)
        return None if blob is None or off + length > len(blob) else blob[off:off + length]
    p = _local_uri(uri, folder)
    if p is None or not p.is_file():
        return None
    with open(p, "rb") as g:
        g.seek(off)
        return g.read(length)


# ------------------------------------------------------------------------------------------------------------------ manifest
def look_paths(look_doc):
    """[(part, flag, rel path)] of every path of every part of a look document, on or off."""
    out = []
    for part, body in sorted(look_doc.get("parts", {}).items()):
        for flag, rel in sorted(body.get("paths", {}).items()):
            out.append((part, flag, rel))
    return out


def live_roots(base=HERE):
    """The top-level things that make up the live tree, relative to base: {rel: why}."""
    look = json.loads((base / "xxi_look.json").read_text(encoding="utf-8"))
    roots = {"xxi_look.json": "the look file"}
    for part, flag, rel in look_paths(look):
        roots[rel.replace("\\", "/")] = f"look part {part} {flag} (on={look['parts'][part].get('on')})"
    fixed = [("godot_hd", "HD override tree (props rows written by the world installer)"),
             ("godot_hd_models_proto_squad_proof", "squad model pack"),
             ("godot_hd_mat_proto", "material round (props_b1 install of xxi_props_install.py)"),
             ("xxi_worlds", "world manifests"), ("xxi_hud_pack", "HUD art packs"),
             ("xxi_scenery_pack", "scenery pack chain written by every stage/world install")]
    for rel, why in fixed:
        if (base / rel).exists():
            roots[rel] = why
    for p in sorted(base.iterdir()):
        n = p.name
        if n.startswith(("xxi_mat", "xxi_lights", "xxi_props", "xxi_world_", "xxi_install", "xxi_look.json.", "xxi_removed")) \
                and not n.endswith(".py") and not n.endswith(".pyc") and n != "__pycache__":
            roots.setdefault(n, "installer record / earlier round / look backup")
        if n == "xxi_camera_views.json":
            roots.setdefault(n, "look file reference")
    return roots


def cmd_manifest(out_path):
    base = HERE
    out_path = guard_out(out_path, "manifest output", schema=MANIFEST_SCHEMA)
    roots = live_roots(base)
    look_doc = json.loads((base / "xxi_look.json").read_text(encoding="utf-8"))
    live_scenery = None
    for part, flag, rel in look_paths(look_doc):
        if flag == "--xxi-scenery=":
            live_scenery = rel.replace("\\", "/")
    files, packs, groups = {}, {}, {}
    for rel in sorted(roots):
        p = base / rel
        if not p.exists():
            groups[rel] = {"why": roots[rel], "missing": True}
            continue
        if rel == "xxi_scenery_pack":
            n_files = n_bytes = 0
            for pack in sorted(x.name for x in p.iterdir() if x.is_dir()):
                full = f"xxi_scenery_pack/{pack}"
                entries = []
                for sub, path in walk_files(p / pack):
                    digest, size = HASH(path)
                    entries.append((sub, digest, size))
                if full == live_scenery:
                    for sub, digest, size in entries:
                        files[f"{full}/{sub}"] = {"sha256": digest, "size": size}
                else:
                    packs[full] = {"files": len(entries), "bytes": sum(e[2] for e in entries), "tree_sha256": tree_hash(entries)}
                n_files += len(entries)
                n_bytes += sum(e[2] for e in entries)
            groups[rel] = {"why": roots[rel], "files": n_files, "bytes": n_bytes, "live_pack": live_scenery}
            continue
        cnt = tot = 0
        for sub, path in walk_files(p):
            digest, size = HASH(path)
            files[rel if p.is_file() else f"{rel}/{sub}"] = {"sha256": digest, "size": size}
            cnt += 1
            tot += size
        groups[rel] = {"why": roots[rel], "files": cnt, "bytes": tot}
    doc = {
        "schema": MANIFEST_SCHEMA,
        "note": ("sha256 of every file of the live XXI tree as of the file name's date. Rollback reference. Paths relative to "
                 "XXI_Century_Mod_Build/. Files of the live scenery pack (the one xxi_look.json points at) are listed one by one; the "
                 "older packs of the install chain are summarised in scenery_packs_history (tree_sha256 = sha256 of the sorted "
                 "'path NUL sha256 NUL size LF' lines)."),
        "live_scenery_pack": live_scenery,
        "totals": {"files": len(files), "bytes": sum(v["size"] for v in files.values()), "history_packs": len(packs)},
        "groups": dict(sorted(groups.items())),
        "scenery_packs_history": dict(sorted(packs.items())),
        "files": dict(sorted(files.items())),
    }
    write_atomic(out_path, dump_json(doc, sort_keys=True))
    print(f"manifest: {len(files)} files, {doc['totals']['bytes']} bytes, {len(packs)} history packs, "
          f"{HASH.reads} distinct file reads -> {out_path}")
    print(f"manifest: skipped on purpose (temp/pyc/__pycache__): {skip_summary()['count']} {skip_summary()['sample'][:5]}")
    return EXIT_OK


# ----------------------------------------------------------------------------------------------------------- the sources index
def validate_index(doc, path=None):
    """Every structural rule of the index; any breach is a ConfigError (exit 2) before anything is planned or written."""
    if not isinstance(doc, dict) or doc.get("schema") != SCHEMA:
        raise ConfigError(f"sources index {path}: schema {doc.get('schema') if isinstance(doc, dict) else None!r}, expected {SCHEMA!r}")
    srcs = doc.get("sources", {})
    ids, dests = {}, []
    for c in doc.get("components", []):
        cid = c.get("id")
        if not isinstance(cid, str) or not cid:
            raise ConfigError("a component has no id")
        if cid in ids:
            raise ConfigError(f"component {cid!r} defined twice")
        ids[cid] = c
        dest = safe_rel(c.get("dest"), f"component {cid} dest")
        if c.get("live") is not None:
            safe_rel(c["live"], f"component {cid} live")
        if c.get("class", "data") not in CLASSES:
            raise ConfigError(f"component {cid}: class {c.get('class')!r} is not one of {CLASSES}")
        if not all(isinstance(g, str) for g in c.get("lod1", [])):
            raise ConfigError(f"component {cid}: lod1 must be a list of globs")
        for r in c.get("rules", []):
            if r.get("class") not in CLASSES or not isinstance(r.get("glob"), str):
                raise ConfigError(f"component {cid}: bad rule {r!r}")
        ag = c.get("asset_gate", False)
        if not (isinstance(ag, bool) or (isinstance(ag, dict) and set(ag) <= {"squads"} and isinstance(ag.get("squads", {}), dict)
                and all(isinstance(k, str) and isinstance(v, list) and v and all(isinstance(x, str) for x in v) for k, v in ag.get("squads", {}).items()))):
            raise ConfigError(f"component {cid}: asset_gate must be true/false or {{\"squads\": {{name: [record, ...]}}}}")
        if ag and c.get("class") != "unit":
            raise ConfigError(f"component {cid}: asset_gate is for unit packs (class 'unit')")
        lids = set()
        for ly in c.get("layers", []):
            lid = ly.get("id")
            if not isinstance(lid, str) or not lid or lid in lids:
                raise ConfigError(f"component {cid}: layer id {lid!r} missing or duplicated")
            lids.add(lid)
            if "enabled" in ly and not isinstance(ly["enabled"], bool):
                raise ConfigError(f"component {cid} layer {lid}: enabled must be true or false")
            for it in ly.get("items", []):
                if not isinstance(it.get("source"), str):
                    raise ConfigError(f"component {cid} layer {lid}: an item has no source")
                if it.get("mode", "overlay") not in MODES:
                    raise ConfigError(f"component {cid} layer {lid}: unknown mode {it.get('mode')!r} (allowed {MODES})")
                safe_rel(it.get("into", ""), f"component {cid} layer {lid} into", allow_empty=True)
                if it.get("mode") == "replace" and not it.get("into"):
                    raise ConfigError(f"component {cid} layer {lid}: mode 'replace' needs a non-empty 'into' (it would replace nothing)")
        for gen in c.get("generated", []):
            if gen.get("gen") not in KNOWN_GENS:
                raise ConfigError(f"component {cid}: unknown generator {gen.get('gen')!r}")
            safe_rel(gen.get("dest"), f"component {cid} generated dest")
        for cv in c.get("convert", []):
            if not (isinstance(cv.get("id"), str) and isinstance(cv.get("cmd"), list) and cv["cmd"] and all(isinstance(a, str) for a in cv["cmd"])
                    and isinstance(cv.get("inputs"), list) and isinstance(cv.get("outputs"), list) and cv["outputs"]
                    and all(isinstance(g, str) for g in cv["inputs"] + cv["outputs"])):
                raise ConfigError(f"component {cid}: malformed convert stage {cv.get('id')!r}")
            tmo = cv.get("timeout", 600)
            if isinstance(tmo, bool) or not isinstance(tmo, (int, float)) or not (0 < tmo <= 86400):
                raise ConfigError(f"component {cid}: convert {cv['id']!r} timeout {tmo!r} must be a number of seconds, above 0 and at most 86400")
            if not isinstance(cv.get("deps", []), list):
                raise ConfigError(f"component {cid}: convert {cv['id']!r} deps must be a list of file paths")
            for dp in cv.get("deps", []):
                safe_rel(dp[len(REPO_DEP):] if isinstance(dp, str) and dp.startswith(REPO_DEP) else dp, f"component {cid} convert {cv['id']} deps")
            if "material_descriptors" in cv:
                other = cv["material_descriptors"]
                if not isinstance(other, str) or other not in ids or other == cid or ids[other].get("file"):
                    raise ConfigError(f"component {cid}: material_descriptors must name an earlier folder component")
            ms = cv.get("min_side")
            if "min_side" in cv and (isinstance(ms, bool) or not isinstance(ms, int) or ms < 1):
                raise ConfigError(f"component {cid}: convert {cv['id']!r}: min_side must be a whole number of pixels, 1 or more")
            if not isinstance(cv.get("exclude", []), list) or not all(isinstance(g, str) for g in cv.get("exclude", [])):
                raise ConfigError(f"component {cid}: convert {cv['id']!r}: exclude must be a list of glob texts")
            if not isinstance(cv.get("version", ""), str) or cv.get("drop_inputs", True) not in (True, False, "replaced") \
                    or isinstance(cv.get("drop_inputs", True), (int, float)) and not isinstance(cv.get("drop_inputs", True), bool):
                raise ConfigError(f"component {cid}: convert {cv['id']!r}: version must be text, drop_inputs true, false or \"replaced\"")
        if dest.lower() in RESERVED:
            raise ConfigError(f"component {cid}: dest {dest!r} is reserved")
        dests.append((cid, dest.lower()))
    for i, (a, da) in enumerate(dests):
        for b, db in dests[i + 1:]:
            if da == db or da.startswith(db + "/") or db.startswith(da + "/"):
                raise ConfigError(f"components {a!r} and {b!r} write the same or nested dest ({da!r} / {db!r})")
    wids = set()
    for w in doc.get("waivers", []):
        wid = w.get("id")
        if not isinstance(wid, str) or not wid or wid in wids:
            raise ConfigError(f"waiver id {wid!r} missing or duplicated")
        wids.add(wid)
        if w.get("component") not in ids:
            raise ConfigError(f"waiver {wid}: component {w.get('component')!r} does not exist")
        if "expires" not in w:
            raise ConfigError(f"waiver {wid}: no 'expires' (a waiver without an end date is a configuration error)")
        parse_date(w["expires"], f"waiver {wid} expires")
        kinds = w.get("kinds")
        if not isinstance(kinds, list) or not kinds or any(k not in KINDS for k in kinds):
            raise ConfigError(f"waiver {wid}: 'kinds' must be a non-empty list of {KINDS}")
        pins = w.get("pins")
        if not isinstance(pins, dict):
            raise ConfigError(f"waiver {wid}: no 'pins' (explicit path -> max value map of today's offenders)")
        for k, m in pins.items():
            if k not in kinds or not isinstance(m, dict):
                raise ConfigError(f"waiver {wid}: pins for {k!r} are not covered by its kinds or not a path map")
            for p, mx in m.items():
                if not isinstance(p, str) or not (mx is None or (isinstance(mx, int) and not isinstance(mx, bool))):
                    raise ConfigError(f"waiver {wid}: pin {k} {p!r} must map to null or an integer maximum")
                if k in NUMERIC_KINDS and mx is None:
                    raise ConfigError(f"waiver {wid}: pin {k} {p!r} needs an integer maximum")


class Index:
    """A loaded sources index + the base folder its relative source roots are resolved against."""

    def __init__(self, doc, base, path=None):
        validate_index(doc, path)
        self.doc, self.base, self.path = doc, Path(base), path
        self._cache = {}
        self.sha256 = "0" * 64

    @classmethod
    def load(cls, path, base=None):
        path = Path(path)
        if not path.is_file():
            raise ConfigError(f"sources index {path} not found (create it with: xxi_build_packs.py index --out FILE)")
        raw = path.read_bytes()
        try:
            doc = json.loads(raw.decode("utf-8"))
        except ValueError as e:
            raise ConfigError(f"sources index {path} is not valid JSON: {e}")
        idx = cls(doc, base or HERE, path)
        idx.sha256 = sha256_bytes(raw)
        return idx

    def source_files(self, sid):
        """Verified [(rel, abs Path, sha256, size)] of a source; Refused BY NAME when missing or changed."""
        if sid in self._cache:
            return self._cache[sid]
        srcs = self.doc.get("sources", {})
        if sid not in srcs:
            raise Refused(f"source {sid!r} is named in the index but not defined under 'sources'")
        s = srcs[sid]
        root = self.base / s["root"]
        if not root.exists():
            raise Refused(f"source {sid!r}: root {s['root']} is missing (status {s.get('status')}, origin {s.get('origin')})")
        rows = []
        for rel, path in walk_files(root, s.get("exclude", ())):
            d, z = HASH(path)
            rows.append((rel, path, d, z))
        got = tree_hash([(r, d, z) for r, _, d, z in rows])
        if got != s["tree_sha256"] or len(rows) != s["files"]:
            raise Refused(f"source {sid!r}: content of {s['root']} changed (pinned {s['tree_sha256'][:16]} / {s['files']} files, "
                          f"found {got[:16]} / {len(rows)} files); re-adopt it deliberately with the index command")
        self._cache[sid] = rows
        return rows

    def components(self):
        return self.doc.get("components", [])


def make_source(base, root, exclude=(), status="frozen_live", origin="", note=None):
    """A sources-index entry for a folder or file under base (pins computed now)."""
    rows = [(r, *HASH(p)) for r, p in walk_files(Path(base) / root, exclude)]
    s = {"root": root.replace("\\", "/")}
    if exclude:
        s["exclude"] = list(exclude)
    s.update({"status": status, "files": len(rows), "bytes": sum(r[2] for r in rows), "tree_sha256": tree_hash(rows), "origin": origin})
    if note:
        s["note"] = note
    return s


# --------------------------------------------------------------------------------------------------------------------- plan
class PlanFile:
    __slots__ = ("rel", "src", "data", "sha", "size", "source", "component")

    def __init__(self, rel, src, data, sha, size, source, component):
        self.rel, self.src, self.data, self.sha, self.size, self.source, self.component = rel, src, data, sha, size, source, component


def plan_add(plan, pf):
    old = plan.get(pf.rel)
    if old is not None:
        raise Refused(f"{pf.rel}: written twice (by component {old.component} from {old.source} and by {pf.component} from {pf.source})")
    plan[pf.rel] = pf


def check_plan_paths(keys):
    """Every output path: portable, not reserved, no case-insensitive twin, never a file and a folder at once."""
    seen = {}
    for k in sorted(keys):
        safe_rel(k, "output path")
        lk = k.lower()
        if lk in RESERVED:
            raise ConfigError(f"output path {k!r} is reserved by the builder")
        if lk in seen:
            raise Refused(f"case-insensitive collision between output paths {seen[lk]!r} and {k!r}")
        seen[lk] = k
    for lk, k in seen.items():
        parts = lk.split("/")
        for i in range(1, len(parts)):
            if "/".join(parts[:i]) in seen:
                raise Refused(f"output path {seen['/'.join(parts[:i])]!r} is a file and a folder at the same time (see {k!r})")


def gen_scenery_json(comp, gen, layers):
    missions = {}
    for ly in layers:
        for mid, folder in ly.get("missions", {}).items():
            missions[mid] = folder
    return dump_json({"schema": "xxi.scenery/1", "missions": missions, "note": gen["note"]}, gen["style"])


def build_plan(idx, cache_dir=None, stats=None):
    """{rel: PlanFile} of the whole output, sources verified, converts run (cached). Reads the sources; writes only into the cache."""
    stats = stats if stats is not None else {}
    plan, comps = {}, {}
    for comp in idx.components():
        cid, dest = comp["id"], comp["dest"]
        comps[cid] = comp
        mine = {}
        enabled = [ly for ly in comp.get("layers", []) if ly.get("enabled", True)]
        for ly in enabled:
            for item in ly.get("items", []):
                rows = idx.source_files(item["source"])
                into = item.get("into", "")
                if item.get("mode", "overlay") == "replace" and into:
                    low = into.lower()
                    for k in [k for k in mine if k.lower() == low or k.lower().startswith(low + "/")]:
                        del mine[k]
                is_file = Path(idx.base / idx.doc["sources"][item["source"]]["root"]).is_file()
                if is_file and not into and not comp.get("file"):
                    raise ConfigError(f"component {cid}: item {item['source']!r} is a single file and needs 'into'")
                for rel, path, d, z in rows:
                    sub = (into if is_file else f"{into}/{rel}" if into else rel)
                    mine[sub] = (path, d, z, item["source"])
        for gen in comp.get("generated", []):
            data = gen_scenery_json(comp, gen, enabled)
            mine[gen["dest"]] = (None, sha256_bytes(data), len(data), f"generated:{gen['gen']}", data)
        for rel, v in mine.items():
            full = dest if comp.get("file") else f"{dest}/{rel}"
            plan_add(plan, PlanFile(full, v[0], v[4] if len(v) > 4 else None, v[1], v[2], v[3], cid))
        for cv in comp.get("convert", []):
            run_convert(idx, comp, cv, plan, cache_dir, stats)
    look = gen_look(idx, comps)
    plan_add(plan, PlanFile("xxi_look.json", None, look, sha256_bytes(look), len(look), "generated:look", "look"))
    check_plan_paths(plan)
    return plan


def gen_look(idx, comps):
    spec = idx.doc["look"]
    parts = {}
    for name, p in spec["parts"].items():
        paths = {}
        for flag, ref in p.get("paths", {}).items():
            cid, _, sub = ref.partition("/")
            if cid not in comps:
                raise ConfigError(f"look part {name}: {flag} names component {cid!r} which does not exist")
            if sub:
                safe_rel(sub, f"look part {name} {flag}")
            paths[flag] = comps[cid]["dest"] + ("/" + sub if sub else "")
        note = p.get("note")
        if isinstance(note, dict):                                  # generated note: the enabled layer ids of a component
            comp = comps[note["component"]]
            note = note["text"] + " Layers: " + ", ".join(ly["id"] for ly in comp["layers"] if ly.get("enabled", True)) + "."
        parts[name] = {"on": p["on"], "note": note, "flags": list(p.get("flags", [])), "paths": paths}
    doc = {"schema": spec["schema"], "note": spec["note"], "parts": parts}
    return dump_json(doc, spec["style"])


def resolve_cmd(cmd, base):
    """[(as written, absolute)] for the executable and every argument that names an existing file (relative ones against `base`). The absolute
    list is what is hashed AND what is run, so the hashed file is the file that runs. Placeholders ({in}/{out}) are left alone."""
    out = []
    for i, a in enumerate(cmd):
        if i == 0 and a == "{python}":                       # the Python that runs the builder (a bare `python` can be the Windows Store stub)
            out.append((a, str(Path(sys.executable).resolve())))
            continue
        if "{" in a:
            out.append((a, a))
            continue
        if i == 0:
            if os.path.isabs(a) or "/" in a or "\\" in a:
                cand = a if os.path.isabs(a) else str(Path(base) / a)
                found = cand if os.path.isfile(cand) else None
            else:
                found = shutil.which(a)
            if not found:
                raise Refused(f"convert: converter {a!r} not found")
            out.append((a, str(Path(found).resolve())))
            continue
        cand = Path(a) if os.path.isabs(a) else Path(base) / a
        out.append((a, str(cand.resolve()) if cand.is_file() else a))
    return out


REPO_DEP = "@repo/"                                          # a convert dep with this prefix is relative to the git repository root (an ancestor of base holding .git)


def dep_path(base, dp):
    """File of a convert `deps` entry. Plain = relative to the index base. `@repo/<rel>` = relative to the nearest ancestor of base that holds
    a `.git` entry (same safe_rel rules, and the resolved file must stay inside that root: no symlink or junction escape)."""
    if not dp.startswith(REPO_DEP):
        return Path(base) / dp
    rel = safe_rel(dp[len(REPO_DEP):], "convert deps @repo path")
    root = next((a for a in [Path(base).resolve(), *Path(base).resolve().parents] if (a / ".git").exists()), None)
    if root is None:
        raise Refused(f"convert: dependency {dp!r} needs a git repository root above {base}, none found")
    f = root / rel
    if not inside(f, root):
        raise Refused(f"convert: dependency {dp!r} resolves outside the repository root")
    return f


def converter_fingerprint(pairs, deps, base):
    """sha256 of the converter executable, of every argument that is a file (the script) and of every declared `deps` file."""
    fp = {}
    for a, ab in pairs:
        if os.path.isfile(ab) and ("{" not in a or a == "{python}"):
            fp[a] = sha256_file(ab)
    for dp in deps:
        f = dep_path(base, dp)
        if not f.is_file():
            raise Refused(f"convert: declared dependency {dp!r} is missing")
        fp["dep:" + dp] = sha256_file(f)
    return fp


def _recheck_fingerprint(pairs, deps, base, fp, when):
    if converter_fingerprint(pairs, deps, base) != fp:
        raise Refused(f"convert: the converter or a declared dependency changed {when}")


def _write_input_copy(pf, dst):
    dst.parent.mkdir(parents=True, exist_ok=True)
    if pf.data is not None:
        dst.write_bytes(pf.data)
    else:
        shutil.copyfile(pf.src, dst)
    if sha256_file(dst) != pf.sha:
        raise Refused(f"convert: input {pf.rel} changed while it was copied for the converter")
    os.chmod(dst, stat.S_IREAD)


def run_convert(idx, comp, cv, plan, cache_dir, stats):
    """External convert stage of one component. The converter gets a PRIVATE READ-ONLY COPY of its inputs ({in} = JSON {rel: copy path}),
    an empty {out} folder and a private cwd; the cache key covers its executable/script hashes, args, input hashes and declared outputs;
    DONE stores the output hashes and a cache hit re-checks them; outputs enter the plan (and so the gate) and may not overwrite plan entries."""
    dest = comp["dest"]
    pref = dest + "/"
    sel = [pf for k, pf in sorted(plan.items()) if k.startswith(pref) and any(fnmatch.fnmatchcase(k[len(pref):], g) for g in cv["inputs"])
           and not any(fnmatch.fnmatchcase(k[len(pref):], g) for g in cv.get("exclude", []))]
    if "min_side" in cv:                                          # only images measured above this many pixels on their longest side; others (and unreadable ones) stay in the plan untouched
        sel = [pf for pf in sel if pf.src is not None and max(image_dims(pf.src) or (0, 0)) > cv["min_side"]]
    if not sel and "min_side" in cv:                              # a size-selected stage with nothing oversize is a no-op (nothing to build, nothing to cache)
        stats["converts_skipped"] = stats.get("converts_skipped", 0) + 1
        return
    # Only this stage uses pack-relative input keys. Preserve the real distance between
    # a mission descriptor and its maps. Only sel can be dropped or replaced.
    inputs = {pf.rel[len(pref):]: pf for pf in sel}
    if "material_descriptors" in cv:
        other = cv["material_descriptors"]
        root = next(c["dest"] for c in idx.components() if c["id"] == other)
        descriptors = [pf for k, pf in sorted(plan.items()) if pf.component == other and
                       (k == f"{root}/materials.json" or re.fullmatch(r"missions/[^/]+/materials\.json", k[len(root) + 1:]))]
        if not descriptors:
            raise Refused(f"component {comp['id']}: no materials.json in {other}")
        inputs = {pf.rel: pf for pf in sel + descriptors}
        check_plan_paths(inputs)
    deps = cv.get("deps", [])
    pairs = resolve_cmd(cv["cmd"], idx.base)
    fp = converter_fingerprint(pairs, deps, idx.base)
    key_doc = {"id": cv["id"], "version": cv.get("version", ""), "cmd": cv["cmd"], "converter": fp, "python": sys.version,
               "inputs": [[name, pf.sha] for name, pf in inputs.items()], "outputs": cv["outputs"], "timeout": cv.get("timeout", 600)}
    if "min_side" in cv or cv.get("exclude"):                      # only in the key when used, so the keys of older stages stay valid
        key_doc["select"] = {"min_side": cv.get("min_side"), "exclude": cv.get("exclude", [])}
    key = sha256_bytes(json.dumps(key_doc, sort_keys=True).encode("utf-8"))
    if cache_dir is None:
        raise ConfigError(f"component {comp['id']}: convert {cv['id']!r} needs --cache DIR")
    cache_dir = Path(cache_dir)
    mark_dir(cache_dir, CACHE_MARKER, {"schema": "xxi.cache/1"})
    cdir = cache_dir / key[:32]
    out, done = cdir / "out", cdir / "DONE"
    reuse = False
    if done.is_file():
        try:
            rec = json.loads(done.read_bytes().decode("utf-8"))
            have = {rel: HASH(p)[0] for rel, p in walk_files(out, skip_temp=False)} if out.is_dir() else None
            reuse = rec.get("key") == key and have == rec.get("outputs")
        except (OSError, ValueError, Refused):
            reuse = False
        if not reuse:
            stats["converts_cache_invalid"] = stats.get("converts_cache_invalid", 0) + 1
    if not reuse:
        if cdir.exists():
            rmtree(cdir)
        inp, work = cdir / "in", cdir / "work"
        out.mkdir(parents=True)
        work.mkdir()
        mapping, ident = {}, {}
        for name, pf in inputs.items():
            _write_input_copy(pf, inp / name)
            mapping[name] = str(inp / name)
            st = os.stat(inp / name)
            ident[pf.rel] = (st.st_ino, st.st_mtime_ns, st.st_size)
        inputs_json = cdir / "inputs.json"
        inputs_json.write_bytes(dump_json(mapping, sort_keys=True))
        cmd = [ab.replace("{in}", str(inputs_json)).replace("{out}", str(out)) for _, ab in pairs]
        try:
            _recheck_fingerprint(pairs, deps, idx.base, fp, "between hashing and running")
        except Refused:
            rmtree(cdir)
            raise
        try:
            r = subprocess.run(cmd, cwd=work, capture_output=True, timeout=cv.get("timeout", 600), stdin=subprocess.DEVNULL)
        except subprocess.TimeoutExpired:
            rmtree(cdir)
            raise Refused(f"component {comp['id']}: convert {cv['id']!r} timed out after {cv.get('timeout', 600)} s")
        except OSError as e:
            rmtree(cdir)
            raise Refused(f"component {comp['id']}: convert {cv['id']!r} could not start: {e}")
        stats["converts_run"] = stats.get("converts_run", 0) + 1
        if r.returncode != 0:
            msg = ((r.stderr or b"") or (r.stdout or b"")).decode("utf-8", "replace").strip()[:300]
            rmtree(cdir)
            raise Refused(f"component {comp['id']}: convert {cv['id']!r} failed (exit {r.returncode}): {msg}")
        try:
            _recheck_fingerprint(pairs, deps, idx.base, fp, "while it ran")
        except Refused:
            rmtree(cdir)
            raise
        for name, pf in inputs.items():
            f = inp / name
            try:
                st = os.stat(f)
                same = ident[pf.rel] == (st.st_ino, st.st_mtime_ns, st.st_size) and sha256_file(f) == pf.sha
            except OSError:
                same = False
            if not same:
                rmtree(cdir)
                raise Refused(f"component {comp['id']}: convert {cv['id']!r} deleted, replaced or modified its input copy {pf.rel}")
        made = walk_files(out, skip_temp=False)
        for m, _ in made:
            safe_rel(m, f"convert {cv['id']} output")
            if not any(fnmatch.fnmatchcase(m, g) for g in cv["outputs"]):
                rmtree(cdir)
                raise Refused(f"component {comp['id']}: convert {cv['id']!r} produced the undeclared output {m!r}")
        for g in cv["outputs"]:
            if not any(fnmatch.fnmatchcase(m, g) for m, _ in made):
                rmtree(cdir)
                raise Refused(f"component {comp['id']}: convert {cv['id']!r} did not produce its declared output {g!r}")
        rmtree(inp)
        write_atomic(done, dump_json({"schema": "xxi.convert_done/1", "key": key, "outputs": {m: HASH(p)[0] for m, p in made}}, sort_keys=True))
    else:
        stats["converts_cached"] = stats.get("converts_cached", 0) + 1
    if cv.get("drop_inputs", True) == "replaced":                  # only an input whose own folder + stem got an output goes (a picture and its prebuilt `.dds`); the rest stays untouched
        made_stems = {posixpath.splitext(m)[0] for m, _ in walk_files(out, skip_temp=False)}
        for pf in sel:
            if posixpath.splitext(pf.rel[len(pref):])[0] in made_stems:
                del plan[pf.rel]
    elif cv.get("drop_inputs", True):
        for pf in sel:
            del plan[pf.rel]
    for rel, path in walk_files(out, skip_temp=False):
        d, z = HASH(path)
        plan_add(plan, PlanFile(f"{pref}{rel}", path, None, d, z, f"convert:{cv['id']}", comp["id"]))


# ---------------------------------------------------------------------------------------------------------------------- stand-in files
# Prebuilt unit bodies ("XXISTD01" files, hd_models.gd STAND_IN_MAGIC): 8 magic bytes, u32 LE uncompressed size, zstd(var_to_bytes(dict)).
# The gate measures triangles from the index arrays inside; it never trusts a name or an extension.
STAND_IN_MAGIC = b"XXISTD01"
STAND_IN_SCHEMAS = ("xxi.stand_ins/1", "xxi.stand_ins/2")
STAND_IN_KINDS = ("light", "shadow", "full")
STAND_IN_MAX_BYTES = 1 << 26                                # hd_models.gd STAND_IN_MAX_BYTES
ARRAY_MAX, ARRAY_VERTEX, ARRAY_INDEX = 13, 0, 12            # Mesh.ARRAY_MAX / ARRAY_VERTEX / ARRAY_INDEX
VAR_MAX_DEPTH = 32
# Godot 4 binary Variant (single-precision build): fixed payload bytes of the plain value types; the packed ones carry u32 count + n*size.
_VAR_FIXED = {5: 8, 6: 8, 7: 16, 8: 16, 9: 12, 10: 12, 11: 24, 12: 16, 13: 16, 14: 16, 15: 16, 16: 24, 17: 36, 18: 48, 19: 64, 20: 16}
_VAR_PACKED = {30: 4, 31: 8, 32: 4, 33: 8, 35: 8, 36: 12, 37: 16, 38: 16}      # PackedInt32/Int64/Float32/Float64/Vector2/Vector3/Color/Vector4


def _zstd():
    try:
        from compression import zstd
        return zstd
    except ImportError:
        return None


class VarError(Exception):
    """A stand-in payload that cannot be decoded exactly (unknown type, truncation, overlong data)."""


class Packed:
    """A packed array seen by the decoder: its type id and element count only (the payload is skipped, never materialised)."""
    __slots__ = ("vtype", "n")

    def __init__(self, vtype, n):
        self.vtype, self.n = vtype, n


class _VarReader:
    def __init__(self, b):
        self.b, self.p = b, 0

    def take(self, n):
        if n < 0 or self.p + n > len(self.b):
            raise VarError("truncated")
        self.p += n
        return self.p - n

    def u32(self):
        return struct.unpack_from("<I", self.b, self.take(4))[0]

    def padded(self, n):
        self.take((n + 3) & ~3)

    def string(self):
        n = self.u32()
        o = self.take((n + 3) & ~3)
        try:
            return bytes(self.b[o:o + n]).decode("utf-8")
        except UnicodeDecodeError:
            raise VarError("string is not utf-8")

    def variant(self, depth=0):
        if depth > VAR_MAX_DEPTH:
            raise VarError("nested too deep")
        h = self.u32()
        t, flags = h & 0xFFFF, h >> 16
        if t == 0:
            return None
        if t == 1:
            return bool(self.u32())
        if t == 2:
            return struct.unpack_from("<q" if flags & 1 else "<i", self.b, self.take(8 if flags & 1 else 4))[0]
        if t == 3:
            return struct.unpack_from("<d" if flags & 1 else "<f", self.b, self.take(8 if flags & 1 else 4))[0]
        if t in (4, 21):
            return self.string()
        if t in _VAR_FIXED:
            self.take(_VAR_FIXED[t])
            return ("fixed", t)
        if t == 29:
            n = self.u32()
            self.padded(n)
            return Packed(29, n)
        if t in _VAR_PACKED:
            n = self.u32()
            self.take(n * _VAR_PACKED[t])
            return Packed(t, n)
        if t == 34:
            n = self.u32()
            if n > len(self.b):
                raise VarError("string count beyond the data")
            for _ in range(n):
                self.string()
            return Packed(34, n)
        if t == 28:                                         # Array; bits 16-17 = typed-array kind (1 builtin: one u32 type id follows)
            self._typed(flags & 3)
            n = self.u32() & 0x7FFFFFFF
            if n > len(self.b):
                raise VarError("array count beyond the data")
            return [self.variant(depth + 1) for _ in range(n)]
        if t == 27:                                         # Dictionary; key kind bits 16-17, value kind bits 18-19
            self._typed(flags & 3)
            self._typed((flags >> 2) & 3)
            n = self.u32() & 0x7FFFFFFF
            if n > len(self.b):
                raise VarError("dictionary count beyond the data")
            out = {}
            for _ in range(n):
                k = self.variant(depth + 1)
                if not isinstance(k, str):
                    raise VarError("dictionary key is not a string")
                out[k] = self.variant(depth + 1)
            return out
        raise VarError(f"unknown variant type {t}")

    def _typed(self, kind):
        if kind == 1:
            self.take(4)
        elif kind != 0:
            raise VarError("typed container with a class or script is not accepted")


def decode_variant(raw):
    """The Godot var_to_bytes() value of *raw* with packed arrays reduced to Packed(type, count). VarError on anything not understood."""
    r = _VarReader(raw)
    v = r.variant()
    if r.p != len(raw):
        raise VarError("bytes after the value")
    return v


def stand_in_tris(data):
    """-> ({kind: triangles}, schema) of a stand-in file's bytes, or raises VarError. Counts index entries / 3 over every part and surface."""
    if len(data) < 12 or data[:8] != STAND_IN_MAGIC:
        raise VarError("not a stand-in file")
    size = struct.unpack_from("<I", data, 8)[0]
    if size <= 0 or size > STAND_IN_MAX_BYTES:
        raise VarError(f"payload size {size} out of range")
    zstd = _zstd()
    if zstd is None:
        raise VarError("compression.zstd is not available: stand-in files are refused, not skipped")
    try:
        d = zstd.ZstdDecompressor()
        raw = d.decompress(data[12:], size + 1)
        if not d.eof:
            raise VarError("zstd stream is not complete")
    except VarError:
        raise
    except Exception as e:
        raise VarError(f"zstd failed: {e}")
    if len(raw) != size:
        raise VarError(f"declared size {size}, decompressed {len(raw)}")
    doc = decode_variant(raw)
    if not isinstance(doc, dict) or doc.get("schema") not in STAND_IN_SCHEMAS or not isinstance(doc.get("meshes_sha256"), str):
        raise VarError("not a stand-in payload (schema / meshes_sha256)")
    if "full" in doc and doc["schema"] != STAND_IN_SCHEMAS[1]:
        raise VarError("a schema 1 file holds no full kind")
    out = {}
    for kind in STAND_IN_KINDS:
        if kind not in doc:
            continue
        parts = doc[kind]
        if not isinstance(parts, dict):
            raise VarError(f"{kind} is not a set of parts")
        tris = 0
        for part, surfaces in parts.items():
            if not isinstance(surfaces, list) or not surfaces:
                raise VarError(f"{kind}/{part} is not a list of surfaces")
            for arrays in surfaces:
                if not isinstance(arrays, list) or len(arrays) != ARRAY_MAX:
                    raise VarError(f"{kind}/{part}: a surface is not a mesh arrays Array of {ARRAY_MAX}")
                vtx, idx = arrays[ARRAY_VERTEX], arrays[ARRAY_INDEX]
                if not isinstance(vtx, Packed) or vtx.vtype != 36 or vtx.n == 0 or not isinstance(idx, Packed) or idx.vtype != 30:
                    raise VarError(f"{kind}/{part}: surface has no vertices or no int32 index array")
                if idx.n == 0 or idx.n % 3:
                    raise VarError(f"{kind}/{part}: index count {idx.n} is not whole triangles")
                tris += idx.n // 3
        out[kind] = tris
    if not out:
        raise VarError("holds no stand-ins")
    return out, doc["schema"]


def read_stand_in(path):
    """-> (tris dict, schema, error); error is None when the file was measured. A file that starts with the magic but fails is an error."""
    try:
        with open(path, "rb") as f:
            data = f.read(STAND_IN_MAX_BYTES + 64)
        t, s = stand_in_tris(data)
        return t, s, None
    except (VarError, OSError) as e:
        return None, None, str(e)


def has_stand_in_magic(path):
    try:
        with open(path, "rb") as f:
            return f.read(len(STAND_IN_MAGIC)) == STAND_IN_MAGIC
    except OSError:
        return False


def gltf_buffer_files(plan, comps):
    """Lower-cased plan paths that a .gltf of the plan names as an external buffer (those .bin files are glTF data, not stand-ins)."""
    refs = set()
    for rel, pf in plan.items():
        if rel.lower().endswith(".gltf") and pf.src is not None:
            try:
                with open(pf.src, "rb") as f:
                    doc = json.loads(f.read().decode("utf-8"))
                folder = rel.rsplit("/", 1)[0] + "/" if "/" in rel else ""
                for b in doc.get("buffers", []) if isinstance(doc, dict) else []:
                    u = b.get("uri") if isinstance(b, dict) else None
                    if isinstance(u, str) and not u.startswith("data:"):
                        refs.add((folder + urllib.parse.unquote(u)).lower())
            except (OSError, ValueError):
                pass
    return refs


# ---------------------------------------------------------------------------------------------------------------------- gate
def sub_of(comp, rel):
    if comp is None or comp.get("file"):
        return ""
    return rel[len(comp["dest"]) + 1:]


def class_of(comp, sub):
    if comp is None:
        return "data"
    for r in comp.get("rules", []):
        if fnmatch.fnmatchcase(sub, r["glob"]):
            return r["class"]
    return comp.get("class", "data")


TEX_RULE = {"unit": ("tex_unit_size", "unit_tex"), "prop": ("tex_world_size", "world_tex"), "world": ("tex_world_size", "world_tex"),
            "ui": ("tex_ui_size", "ui_tex"), "data": ("tex_data_size", "data_tex")}


def gate_found(idx, plan):
    """Every offence of the whole plan, before waivers: {kind, component, path, value, limit[, measure]}."""
    found = []
    info = {"files_checked": 0, "gated_files": 0, "glb": 0, "gltf": 0, "images": 0, "lod1_files": 0, "unit_png_pages": 0,
            "standin_files": 0, "standin_tris": {}}
    lower = {k.lower() for k in plan}
    gltf_bufs = gltf_buffer_files(plan, None)
    comps = {c["id"]: c for c in idx.components()}

    def add(pf, kind, value, limit, measure=None, path=None):
        v = {"kind": kind, "component": pf.component, "path": path or pf.rel, "value": value, "limit": limit}
        if measure is not None:
            v["measure"] = measure
        found.append(v)
    for rel in sorted(plan):
        pf = plan[rel]
        comp = comps.get(pf.component)
        sub = sub_of(comp, rel)
        cls = class_of(comp, sub)
        low = rel.lower()
        ext = os.path.splitext(low)[1]
        info["files_checked"] += 1
        gated = cls in GATED
        info["gated_files"] += 1 if gated else 0
        if cls == "unit" and pf.src is not None and has_stand_in_magic(pf.src):
            info["standin_files"] += 1
            tris, _schema, err = read_stand_in(pf.src)
            if err:
                add(pf, "standin_unreadable", err, "-")
                continue
            for kind, n in tris.items():
                t = info["standin_tris"].setdefault(kind, {"files": 0, "total": 0, "max": 0})
                t["files"] += 1
                t["total"] += n
                t["max"] = max(t["max"], n)
            if "light" in tris:
                info["lod1_files"] += 1
            for kind, bad, lim in (("full", "tri_lod0", LIMITS["unit_tri_lod0"]), ("light", "tri_lod1", LIMITS["unit_tri_lod1"])):
                if kind in tris and tris[kind] > lim:
                    add(pf, bad, tris[kind], lim, measure=tris[kind], path=f"{rel}#{kind}")
            continue
        if cls == "unit" and ext == ".bin" and low not in gltf_bufs:
            add(pf, "unsupported_format", ext, "a stand-in file (XXISTD01) or a .gltf buffer; other .bin cannot be measured")
            continue
        if gated and ext in UNSUPPORTED_EXT:
            add(pf, "unsupported_format", ext, "measurable formats only (png jpg webp dds ktx2 glb gltf)")
            continue
        tex_kind, lim_key = TEX_RULE[cls]
        tex_limit = LIMITS[lim_key]
        if ext in IMG_EXT and pf.src is not None:
            info["images"] += 1
            d = image_dims(pf.src)
            if d is None:
                add(pf, "tex_unparsable", "image size cannot be read (corrupt or unknown header)", "-")
            elif max(d) > tex_limit:
                add(pf, tex_kind, f"{d[0]}x{d[1]}", tex_limit, measure=max(d))
            if gated and ext == ".png":
                stem = low[:-4]
                twin = [stem + e for e in COMPRESSED_EXT if stem + e in lower]
                if twin:
                    add(pf, "raw_png_duplicate", twin[0], "none")
                elif cls == "unit":
                    info["unit_png_pages"] += 1
                    add(pf, "unit_png_pages", "png page without a compressed twin", "prebuilt compressed pages (.dds)")
        elif ext in MODEL_EXT and gated and pf.src is not None:
            info["glb" if ext == ".glb" else "gltf"] += 1
            g = gltf_info(pf.src, ext)
            if g["error"]:
                add(pf, "glb_unreadable", g["error"], "-")
                continue
            if cls == "unit":
                lod1 = any(fnmatch.fnmatchcase(sub, gl) for gl in (comp or {}).get("lod1", []))
                info["lod1_files"] += 1 if lod1 else 0
                lim = LIMITS["unit_tri_lod1"] if lod1 else LIMITS["unit_tri_lod0"]
                if g["tris"] > lim:
                    add(pf, "tri_lod1" if lod1 else "tri_lod0", g["tris"], lim, measure=g["tris"])
            for label, w, h in g["images"]:
                info["images"] += 1
                if max(w, h) > tex_limit:
                    add(pf, tex_kind, f"{w}x{h}", tex_limit, measure=max(w, h), path=f"{rel}#{label}")
            for label, why in g["unparsable"]:
                add(pf, "tex_unparsable", why, "-", path=f"{rel}#{label}")
    if any(class_of(c, "") == "unit" or any(r.get("class") == "unit" for r in c.get("rules", [])) for c in comps.values()) and info["lod1_files"] == 0:
        info["lod1_note"] = ("no LOD1 files declared: no component lists 'lod1' globs, so every unit model is held to the LOD0 limit "
                             f"({LIMITS['unit_tri_lod0']} triangles) and the LOD1 limit ({LIMITS['unit_tri_lod1']}) is checked on nothing")
    return found, info


def apply_waivers(found, waivers, today):
    """A waiver covers a violation only when its pins name the exact path of that component and kind and the value is not above the pinned
    maximum, and the waiver has not expired (today <= expires)."""
    violations, waived = [], []
    for v in found:
        hit, why = None, None
        for w in waivers:
            pin = w.get("pins", {}).get(v["kind"])
            if w["component"] != v["component"] or pin is None or v["path"] not in pin:
                continue
            mx = pin[v["path"]]
            if mx is not None and v.get("measure") is not None and v["measure"] > mx:
                why = f"waiver {w['id']} pins {mx}, found {v['measure']}"
                continue
            if parse_date(w["expires"], f"waiver {w['id']} expires") < today:
                why = f"waiver {w['id']} expired {w['expires']}"
                continue
            hit = w
            break
        if hit:
            waived.append(dict(v, waiver=hit["id"]))
        else:
            violations.append(dict(v, note=why) if why else v)
    return violations, waived


def gate_plan(idx, plan, today):
    """-> {'violations', 'waived', 'found', 'info'}; today = datetime.date."""
    found, info = gate_found(idx, plan)
    violations, waived = apply_waivers(found, idx.doc.get("waivers", []), today)
    return {"violations": violations, "waived": waived, "found": found, "info": info}


def summarise(findings):
    out = {}
    for v in findings:
        k = f"{v['kind']} [{v['component']}]"
        out[k] = out.get(k, 0) + 1
    return dict(sorted(out.items()))


# --------------------------------------------------------------------------------------------------------------------- asset gate hook
ASSET_GATE = HERE / "qa" / "gate_hygiene" / "asset_gate.py"   # qa/gate_hygiene/HOOK_PROPOSAL.md; CLAUDE.md s.4 / s.5 / s.9 gate 5
SQUAD_BYTES = 100_000_000                                   # CLAUDE.md s.4: squad VRAM below 100 MB (decimal, the gate's own limit)


def _asset_gate_run(pack, records=()):
    cmd = [sys.executable, str(ASSET_GATE), "check", "--pack", str(pack), "--json"]
    for r in records:
        cmd += ["--record", r]
    p = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8")
    if p.returncode not in (0, 1):
        raise ConfigError(f"asset_gate.py exited {p.returncode}: {(p.stderr or p.stdout).strip()[:300]}")
    try:
        return json.loads(p.stdout)
    except ValueError:
        raise ConfigError("asset_gate.py --json printed no JSON: " + p.stdout[:200])


def asset_gate_findings(idx):
    """Components with "asset_gate" (true, or {"squads": {name: [record, ...]}}) are also held to qa/gate_hygiene/asset_gate.py, run on their ONE
    source pack, so it happens before anything is written. The gate's own whole-pack squad_vram (all records at once) is not a squad: when
    "squads" are named, each squad is checked on its own (--record set, deduplicated GPU bytes below SQUAD_BYTES) and the whole-pack squad_vram is
    left to them; without "squads" it stays a finding. Returns the list of findings (empty = pass); a missing gate script or a malformed
    setting is a ConfigError. No switch turns it off: remove "asset_gate" from the index (a reviewed, versioned change)."""
    found = []
    for c in idx.components():
        spec = c.get("asset_gate")
        if not spec:
            continue
        if not ASSET_GATE.is_file():
            raise ConfigError(f"component {c['id']}: asset_gate is set but {ASSET_GATE} is missing")
        items = [it for ly in c.get("layers", []) if ly.get("enabled", True) for it in ly.get("items", [])]
        if len(items) != 1 or items[0].get("into") or c.get("generated") or c.get("convert"):
            raise ConfigError(f"component {c['id']}: asset_gate needs exactly one enabled source item without 'into', no generated files and no "
                              "convert stage (the gate reads the source pack as it is built)")
        pack = idx.base / idx.doc["sources"][items[0]["source"]]["root"]
        idx.source_files(items[0]["source"])                 # the pin is verified first (Refused by name when the pack changed)
        squads = spec.get("squads", {}) if isinstance(spec, dict) else {}
        whole = _asset_gate_run(pack)
        for v in whole["violations"]:
            if v["status"] == "FAIL" and not (squads and v["kind"] == "squad_vram" and v["record"] == "(pack)"):
                found.append(f"{c['id']}: {v['kind']} {v['record']}: {v['detail']}")
        for name in sorted(squads):
            r = _asset_gate_run(pack, squads[name])
            for v in r["violations"]:
                if v["status"] == "FAIL":
                    found.append(f"{c['id']} squad {name}: {v['kind']} {v['record']}: {v['detail']}")
            if r["squad_bytes"] >= SQUAD_BYTES:
                found.append(f"{c['id']} squad {name}: squad_vram {r['squad_bytes']} bytes >= {SQUAD_BYTES}")
    return found


def cmd_gate(idx, report_only, report, today, cache=None):
    cache = guard_dir(cache, "--cache", CACHE_MARKER) if cache is not None else None
    report = guard_out(report, "--report", schema=GATE_SCHEMA)
    plan = build_plan(idx, cache_dir=cache)
    res = gate_plan(idx, plan, today)
    doc = {"schema": GATE_SCHEMA, "today": today.isoformat(), "index_sha256": idx.sha256, "limits": LIMITS,
           "violation_counts": summarise(res["violations"]), "waived_counts": summarise(res["waived"]), "info": res["info"],
           "skipped_entries": skip_summary(), "violations": res["violations"], "waived": res["waived"], "waivers": idx.doc.get("waivers", [])}
    ag = asset_gate_findings(idx)
    doc["asset_gate_findings"] = ag
    write_report(report, doc)
    print(f"gate: {res['info']['files_checked']} files checked ({res['info']['glb']} glb, {res['info']['gltf']} gltf, {res['info']['images']} images)")
    if "lod1_note" in res["info"]:
        print(f"gate: NOTE {res['info']['lod1_note']}")
    print(f"gate: violations {len(res['violations'])}: {doc['violation_counts']}")
    print(f"gate: waived     {len(res['waived'])}: {doc['waived_counts']}")
    print(f"gate: skipped on purpose {doc['skipped_entries']['count']}; report -> {report}")
    print(f"gate: asset_gate findings {len(ag)}")
    for f in ag[:8]:
        print(f"   {f}")
    if (res["violations"] or ag) and not report_only:
        return EXIT_DIFF
    return EXIT_OK


def diff_pins(old, new):
    """{'new': [(kind, path, value)], 'raised': [(kind, path, old, new)], 'lowered': [...], 'removed': [(kind, path, old)]} of two pin maps."""
    d = {"new": [], "raised": [], "lowered": [], "removed": []}
    for kind in sorted(set(old) | set(new)):
        o, n = old.get(kind, {}), new.get(kind, {})
        for path in sorted(set(o) | set(n)):
            if path not in o:
                d["new"].append((kind, path, n[path]))
            elif path not in n:
                d["removed"].append((kind, path, o[path]))
            elif isinstance(o[path], int) and isinstance(n[path], int) and n[path] != o[path]:
                d["raised" if n[path] > o[path] else "lowered"].append((kind, path, o[path], n[path]))
    return d


def cmd_repin(idx, out_index, cache=None, accept_new=False):
    """Write a copy of the index whose waivers are re-pinned to the CURRENT offenders (path -> max value) of their component and kinds.
    Prints a diff against the old pins; ADDING a pin (a new offender) or RAISING one is refused unless accept_new; removing/lowering is free."""
    out_index = guard_out(out_index, "--out", schema=SCHEMA)
    cache = guard_dir(cache, "--cache", CACHE_MARKER) if cache is not None else None
    plan = build_plan(idx, cache_dir=cache)
    found, _ = gate_found(idx, plan)
    doc = copy.deepcopy(idx.doc)
    today = today_date().isoformat()
    need = []
    for w in doc.get("waivers", []):
        pins = {}
        for v in found:
            if v["component"] == w["component"] and v["kind"] in w["kinds"]:
                m = pins.setdefault(v["kind"], {})
                mx = v.get("measure")
                m[v["path"]] = mx if mx is None or m.get(v["path"]) is None else max(mx, m[v["path"]])
        new = {k: dict(sorted(m.items())) for k, m in sorted(pins.items())}
        d = diff_pins(w.get("pins", {}), new)
        print(f"repin: waiver {w['id']}: new {len(d['new'])}, raised {len(d['raised'])}, lowered {len(d['lowered'])}, removed {len(d['removed'])}")
        for label in ("new", "raised", "lowered", "removed"):
            for row in d[label]:
                print(f"repin:   {label.upper():8} {row[0]} {row[1]} {row[2:]}")
        need += [f"{w['id']}: {label} {row[0]} {row[1]}" for label in ("new", "raised") for row in d[label]]
        w["pins"] = new
        w["pinned_on"] = today
    if need and not accept_new:
        raise Refused(f"repin would add or raise {len(need)} pin(s) ({'; '.join(need[:5])}{' ...' if len(need) > 5 else ''}); a new or larger offender "
                      f"is a decision: check the diff above, then repeat with --accept-new (nothing written)")
    Index(doc, idx.base)                                              # the result must validate
    write_atomic(out_index, dump_json(doc))
    print(f"repin: -> {out_index}")
    return EXIT_OK


# ---------------------------------------------------------------------------------------------------------------------- build
def prune_empty(out):
    for cur, dirs, files in os.walk(out, topdown=False):
        if Path(cur) != Path(out) and not dirs and not files:
            os.rmdir(cur)


def _commit(out, replace, delete):
    """Second phase of a sync: delete, then swap every staged temp into place; the journal goes last. Safe to run again after a crash."""
    for rel in delete:
        p = out / rel
        if p.is_file():
            p.unlink()
    prune_empty(out)
    for rel in replace:
        tmp, target = out / (rel + ".xbp_new"), out / rel
        if tmp.is_file():
            target.parent.mkdir(parents=True, exist_ok=True)
            os.replace(tmp, target)
        elif not target.is_file():
            raise Refused(f"journal names {rel} but neither its staged copy nor the file exists; {out} needs a fresh build")
    prune_empty(out)
    jp = out / JOURNAL
    if jp.is_file():
        jp.unlink()


def load_journal(out):
    """The journal of an interrupted sync, validated: schema, lists of safe relative paths, none reserved, every target inside `out`.
    A damaged or hostile journal is a ConfigError (exit 2) naming the file and the manual recovery; nothing is deleted."""
    out = Path(out)
    jp = out / JOURNAL
    hint = (f" [damaged journal {jp}; manual recovery: look at it, then run the build again with --discard-journal (removes only this file; the "
            f"build then re-syncs {out} from the plan) or delete the file by hand]")
    try:
        j = json.loads(jp.read_bytes().decode("utf-8"))
    except (OSError, ValueError) as e:
        raise ConfigError(f"journal is not readable JSON ({e})" + hint)
    if not isinstance(j, dict) or j.get("schema") != JOURNAL_SCHEMA:
        raise ConfigError(f"journal schema {j.get('schema') if isinstance(j, dict) else None!r}, expected {JOURNAL_SCHEMA!r}" + hint)
    out_res = out.resolve()
    for key in ("replace", "delete"):
        lst = j.get(key)
        if not isinstance(lst, list):
            raise ConfigError(f"journal field {key!r} is not a list" + hint)
        for rel in lst:
            try:
                safe_rel(rel, f"journal {key} entry")
            except ConfigError as e:
                raise ConfigError(str(e) + hint)
            if rel.lower() in RESERVED or rel.lower().endswith(TEMP_SUFFIX):
                raise ConfigError(f"journal {key} entry {rel!r} names a reserved or temp file" + hint)
            target = Path(os.path.normpath(out_res / rel))
            if not norm(target).startswith(norm(out_res) + os.sep) or not inside(target, out_res):
                raise ConfigError(f"journal {key} entry {rel!r} resolves outside {out}" + hint)
    return j


def sync_tree(out, plan, extra=None, discard_journal=False):
    """Make `out` hold exactly the planned files (+ `extra` {rel: bytes}). Two phases: (1) stage every changed file as <name>.xbp_new (a failure
    here removes the staged files and leaves `out` as it was); (2) write a journal, then delete/swap; a crash in phase 2 is rolled forward by the
    next sync. Returns counts; a second run on an unchanged plan = 0 writes."""
    out = Path(out)
    marker = out / MARKER
    if out.exists() and any(out.iterdir()) and not marker.is_file():
        raise ConfigError(f"{out} is not empty and was not made by this builder (no {MARKER}); give a fresh folder")
    out.mkdir(parents=True, exist_ok=True)
    out_res = out.resolve()
    counts = {"written": 0, "unchanged": 0, "deleted": 0, "bytes_written": 0, "stale_temp_removed": 0, "journal_rolled_forward": 0,
              "journal_discarded": 0}
    if not marker.is_file():
        write_atomic(marker, dump_json({"schema": BUILD_SCHEMA}))
    jp = out / JOURNAL
    if jp.is_file():
        if discard_journal:
            jp.unlink()
            counts["journal_discarded"] = 1
        else:
            j = load_journal(out)
            _commit(out, j["replace"], j["delete"])
            counts["journal_rolled_forward"] = 1
    for rel, p in walk_files(out, skip_temp=False):
        if rel.endswith(TEMP_SUFFIX):
            p.unlink()
            counts["stale_temp_removed"] += 1
    files = dict(plan)
    for rel, data in (extra or {}).items():
        files[rel] = PlanFile(rel, None, data, sha256_bytes(data), len(data), "generated:build", "build")
    existing = {rel for rel, _ in walk_files(out, skip_temp=False)} - {MARKER}
    ex_lower = {e.lower() for e in existing}
    staged = []
    try:
        for rel in sorted(files):
            pf = files[rel]
            target = Path(os.path.normpath(out_res / rel))
            if not norm(target).startswith(norm(out_res) + os.sep):
                raise ConfigError(f"output path {rel!r} resolves outside {out}")
            if rel in existing and target.stat().st_size == pf.size and sha256_file(target) == pf.sha:
                counts["unchanged"] += 1
                continue
            if rel not in existing and rel.lower() in ex_lower:
                pass                                                  # same name in other letter case: rewrite under the planned name
            tmp = target.with_name(target.name + ".xbp_new")
            try:
                target.parent.mkdir(parents=True, exist_ok=True)
            except (FileExistsError, NotADirectoryError):
                raise Refused(f"{rel}: a file blocks its folder in {out}; build into a fresh folder")
            staged.append(rel)
            if pf.data is not None:
                with open(tmp, "wb") as fo:
                    fo.write(pf.data)
            else:
                h = hashlib.sha256()
                with open(pf.src, "rb") as fi, open(tmp, "wb") as fo:
                    for chunk in iter(lambda: fi.read(CHUNK), b""):
                        h.update(chunk)
                        fo.write(chunk)
                if h.hexdigest() != pf.sha:
                    raise Refused(f"source file of {rel} changed while building ({pf.src}); {out} was not touched")
            counts["written"] += 1
            counts["bytes_written"] += pf.size
    except BaseException:
        for rel in staged:
            t = out / (rel + ".xbp_new")
            if t.is_file():
                t.unlink()
        prune_empty(out)
        raise
    delete = sorted(existing - set(files) - {MARKER})
    counts["deleted"] = len(delete)
    if staged or delete:
        write_atomic(jp, dump_json({"schema": JOURNAL_SCHEMA, "replace": staged, "delete": delete}))
        _commit(out, staged, delete)
    return counts


def build_manifest_doc(idx, plan, waived):
    by_status = {}
    for pf in plan.values():
        sid = pf.source
        st = idx.doc.get("sources", {}).get(sid, {}).get("status", sid.split(":")[0])
        b = by_status.setdefault(st, {"files": 0, "bytes": 0})
        b["files"] += 1
        b["bytes"] += pf.size
    return {
        "schema": BUILD_SCHEMA,
        "index_sha256": idx.sha256,
        "path_map": [{"built": c["dest"], "live": c["live"]} for c in idx.components() if c.get("live")],
        "provenance_by_status": dict(sorted(by_status.items())),
        "waived_counts": summarise(waived),
        "totals": {"files": len(plan), "bytes": sum(pf.size for pf in plan.values())},
        "files": {rel: {"sha256": pf.sha, "size": pf.size} for rel, pf in sorted(plan.items())},
    }


def cmd_build(idx, out, cache, report, today, discard_journal=False):
    out = guard_dir(out, "--out", MARKER)
    cache = guard_dir(cache, "--cache", CACHE_MARKER)
    if report:
        report = guard_out(report, "--report", schema=BUILD_REPORT_SCHEMA)
    if inside(out, cache) or inside(cache, out):
        raise ConfigError("--out and --cache must not contain each other")
    stats = {}
    plan = build_plan(idx, cache_dir=cache, stats=stats)
    res = gate_plan(idx, plan, today)
    if res["violations"]:
        print(f"build REFUSED by the gate: {len(res['violations'])} unwaived violation(s): {summarise(res['violations'])}", file=sys.stderr)
        for v in res["violations"][:8]:
            print(f"   {v}", file=sys.stderr)
        raise Refused("gate violations; fix the pack or pin a dated waiver in the index (nothing written)")
    ag = asset_gate_findings(idx)
    if ag:
        print(f"build REFUSED by asset_gate.py: {len(ag)} finding(s)", file=sys.stderr)
        for f in ag[:8]:
            print(f"   {f}", file=sys.stderr)
        raise Refused("asset_gate findings; fix the pack or add a dated, owner-signed waiver to qa/gate_hygiene/waivers.json (nothing written)")
    mdoc = build_manifest_doc(idx, plan, res["waived"])
    mbytes = dump_json(mdoc, sort_keys=True)
    counts = sync_tree(out, plan, {BUILD_MANIFEST: mbytes}, discard_journal=discard_journal)
    doc = {"schema": BUILD_REPORT_SCHEMA, "out": str(out), "index_sha256": idx.sha256, "writes": counts["written"],
           "unchanged": counts["unchanged"], "deleted": counts["deleted"], "bytes_written": counts["bytes_written"],
           "stale_temp_removed": counts["stale_temp_removed"], "journal_rolled_forward": counts["journal_rolled_forward"],
           "journal_discarded": counts["journal_discarded"], "files_in_plan": len(plan), "bytes_in_plan": mdoc["totals"]["bytes"], "converts": stats,
           "provenance_by_status": mdoc["provenance_by_status"], "waived_counts": mdoc["waived_counts"],
           "skipped_entries": skip_summary(), "manifest_sha256": sha256_bytes(mbytes)}
    if report:
        write_report(report, doc)
    print(f"build: {len(plan)} files / {mdoc['totals']['bytes']} bytes in plan; writes {counts['written']}, unchanged {counts['unchanged']}, "
          f"deleted {counts['deleted']}; waived {mdoc['waived_counts']}; manifest {doc['manifest_sha256'][:16]}")
    return EXIT_OK


# --------------------------------------------------------------------------------------------------------------------- verify
def cmd_verify(idx, out, manifest_path, report):
    out = guard_out(out, "--out")
    manifest_path = guard_out(manifest_path, "--manifest")
    if report:
        report = guard_out(report, "--report", schema=VERIFY_SCHEMA)
    bm = out / BUILD_MANIFEST
    if not bm.is_file():
        raise Refused(f"{out} has no {BUILD_MANIFEST}: not a build of this tool")
    built = json.loads(bm.read_bytes().decode("utf-8"))
    live = json.loads(Path(manifest_path).read_bytes().decode("utf-8"))
    problems = []
    if built.get("index_sha256") != idx.sha256:
        problems.append("FAIL_INDEX_MISMATCH")
    if (out / JOURNAL).is_file():
        problems.append("FAIL_JOURNAL_PENDING")
    # the scope comes from the index components (dest -> live), never from the build's own path_map
    pmap = sorted(((c["dest"], c["live"]) for c in idx.components() if c.get("live")), key=lambda t: -len(t[0]))

    def to_live(rel):
        for b, l in pmap:
            if rel == b or rel.startswith(b + "/"):
                return l + rel[len(b):]
        return rel
    live_files = live["files"]
    scope_prefixes = [l for _, l in pmap]
    in_scope = {k for k in live_files if any(k == p or k.startswith(p + "/") for p in scope_prefixes)}
    actual = {}                                                       # independent re-hash of the build (not trusting BUILD_MANIFEST)
    for rel, path in walk_files(out, skip_temp=False):
        if rel not in (MARKER, BUILD_MANIFEST, JOURNAL):
            actual[rel] = HASH(path)
    identical, different, extra = 0, [], []
    seen = set()
    look_rel = "xxi_look.json"
    for rel, (d, z) in sorted(actual.items()):
        if rel == look_rel:
            continue
        lk = to_live(rel)
        seen.add(lk)
        if lk in live_files:
            if live_files[lk]["sha256"] == d and live_files[lk]["size"] == z:
                identical += 1
            else:
                different.append(rel)
        else:
            extra.append(rel)
    missing = sorted(in_scope - seen)
    # the live tree must still be what the manifest says: re-hash EVERY in-scope live file and compare the live file SET (added / removed / modified)
    live_now = {}
    for pr in sorted(set(scope_prefixes)):
        full = idx.base / pr
        if not full.exists():
            continue
        if full.is_file():
            live_now[pr] = HASH(full)
        else:
            for sub, path in walk_files(full):
                live_now[f"{pr}/{sub}"] = HASH(path)
    live_added = sorted(set(live_now) - in_scope)
    live_removed = sorted(in_scope - set(live_now))
    live_modified = sorted(k for k in in_scope & set(live_now)
                           if live_now[k] != (live_files[k]["sha256"], live_files[k]["size"]))
    live_changed = live_added + live_removed + live_modified
    look_diff = {}
    live_look_path = idx.base / look_rel
    if live_look_path.is_file() and sha256_file(live_look_path) != live_files.get(look_rel, {}).get("sha256"):
        live_changed.append(look_rel)
    if (out / look_rel).is_file() and live_look_path.is_file():
        a = json.loads((out / look_rel).read_bytes().decode("utf-8"))
        b = json.loads(live_look_path.read_bytes().decode("utf-8"))
        for name in sorted(set(a["parts"]) | set(b["parts"])):
            pa, pb = a["parts"].get(name), b["parts"].get(name)
            if pa is None or pb is None:
                look_diff[name] = "missing in " + ("build" if pa is None else "live")
                continue
            for k in ("on", "flags"):
                if pa.get(k) != pb.get(k):
                    look_diff[f"{name}.{k}"] = {"build": pa.get(k), "live": pb.get(k)}
            mapped = {f: to_live(v) for f, v in pa["paths"].items()}
            if mapped != pb["paths"]:
                look_diff[f"{name}.paths"] = {"build_mapped": mapped, "live": pb["paths"]}
            if pa.get("note") != pb.get("note"):
                look_diff[f"{name}.note"] = "text differs (generated note; the runtime ignores notes)"
        if a["schema"] != b["schema"]:
            look_diff["schema"] = {"build": a["schema"], "live": b["schema"]}
    else:
        look_diff["not_compared"] = "build or live look missing"
    hard_look = {k: v for k, v in look_diff.items() if not k.endswith(".note")}
    not_rebuilt = {}
    for g, info in live["groups"].items():
        if any(g == p or g.startswith(p + "/") for p in scope_prefixes) or g == look_rel:
            continue
        if g == "xxi_scenery_pack":
            hist = live.get("scenery_packs_history", {})
            not_rebuilt[g + " (history packs of the legacy chain)"] = {"why": info.get("why"), "files": sum(h["files"] for h in hist.values()),
                                                                      "bytes": sum(h["bytes"] for h in hist.values())}
            continue
        if any(p.startswith(g + "/") for p in scope_prefixes):         # a folder that is only partly rebuilt (e.g. xxi_hud_pack: old rounds stay out)
            rest = [k for k in live_files if k.startswith(g + "/") and k not in in_scope]
            not_rebuilt[g + " (the part no component rebuilds)"] = {"why": info.get("why"), "files": len(rest),
                                                                    "bytes": sum(live_files[k]["size"] for k in rest)}
            continue
        not_rebuilt[g] = {"why": info.get("why"), "files": info.get("files", 0), "bytes": info.get("bytes", 0)}
    for v in not_rebuilt.values():
        v["status"] = "NOT_REBUILT"
    if not actual or identical == 0:
        problems.append("FAIL_NO_FILES")
    if live_changed:
        problems.append("FAIL_LIVE_CHANGED")
    if different or missing or extra or hard_look:
        problems.append("DIFFERENCES")
    status = problems[0] if problems else "PASS"
    prov = built.get("provenance_by_status", {})
    doc = {"schema": VERIFY_SCHEMA, "status": status, "problems": problems, "out": str(out), "manifest": str(manifest_path),
           "index_sha256": idx.sha256, "build_index_sha256": built.get("index_sha256"),
           "live_files_in_scope": len(in_scope), "built_files_checked": len(actual), "identical": identical,
           "different": different[:50], "different_count": len(different), "missing_in_build": missing[:50],
           "missing_count": len(missing), "extra_in_build": extra[:50], "extra_count": len(extra),
           "live_changed_since_manifest": live_changed[:50], "live_changed_count": len(live_changed),
           "live_added": live_added[:50], "live_removed": live_removed[:50], "live_modified": live_modified[:50],
           "live_added_count": len(live_added), "live_removed_count": len(live_removed), "live_modified_count": len(live_modified),
           "look_differences": look_diff, "provenance_by_status": prov,
           "not_rebuilt_status": "NOT_REBUILT" if not_rebuilt else "NONE",
           "not_rebuilt_groups": dict(sorted(not_rebuilt.items())), "skipped_entries": skip_summary()}
    if report:
        write_report(report, doc)
    print(f"verify: live files in scope {len(in_scope)}; built {len(actual)} (+look); identical {identical}; "
          f"different {len(different)}; missing in build {len(missing)}; extra in build {len(extra)}; live changed {len(live_changed)}")
    for label, names in (("added in live", live_added), ("removed from live", live_removed), ("modified in live", live_modified)):
        if names:
            print(f"verify: FAIL live files {label} since the manifest ({len(names)}): {names[:10]}")
    print(f"verify: look differences {sorted(look_diff)}")
    print(f"verify: provenance {prov}")
    print(f"verify: NOT_REBUILT live groups {len(not_rebuilt)}: {sorted(not_rebuilt)}")
    print(f"verify: {status}")
    return EXIT_OK if not problems else EXIT_DIFF


# ----------------------------------------------------------------------------------------------------------------------- index
def carry_forward(doc, prior):
    """Waivers, layer on/off switches and lod1 lists are NOT derivable from the live tree: they are copied from the prior index, never reset.
    Returns a list of warnings (prior layers/sources/waived components that the new derivation does not contain)."""
    warns = []
    doc["waivers"] = copy.deepcopy(prior.get("waivers", []))
    old = {c["id"]: c for c in prior.get("components", [])}
    new_ids = {c["id"] for c in doc["components"]}
    for cid in sorted(set(old) - new_ids):
        lost = [k for k in ("convert", "rules", "lod1") if old[cid].get(k)]
        warns.append(f"prior component {cid!r} is not in the derived index" + (f" (its {', '.join(lost)} are lost: add them by hand)" if lost else ""))
    for c in doc["components"]:
        o = old.get(c["id"])
        if o is None:
            continue
        if "lod1" in o:
            c["lod1"] = list(o["lod1"])
        if "convert" in o:                                              # converter stages cannot be derived from the live tree: carried, never dropped
            c["convert"] = copy.deepcopy(o["convert"])
        if "rules" in o:
            if c.get("rules") != o["rules"]:
                warns.append(f"component {c['id']}: custom 'rules' of the prior index differ from the derived ones; the prior rules are kept")
            c["rules"] = copy.deepcopy(o["rules"])
        en = {ly["id"]: ly.get("enabled", True) for ly in o.get("layers", [])}
        for ly in c["layers"]:
            if ly["id"] in en:
                ly["enabled"] = en[ly["id"]]
        for lid in sorted(set(en) - {ly["id"] for ly in c["layers"]}):
            warns.append(f"prior layer {c['id']}/{lid} is not in the derived index (add it by hand)")
    for w in doc["waivers"]:
        if w.get("component") not in new_ids:
            warns.append(f"waiver {w['id']} names a component that is not derived")
    return warns


def cmd_index(out_path, prior_path=None):
    """Adopt the live tree into a NEW sources index file (never the live one). Derived where an independent source still matches, else
    frozen_live (named, pinned). Waivers, layer switches and lod1 lists are carried from the prior index (--index) when it exists."""
    base = HERE
    out_path = guard_out(out_path, "index output", schema=SCHEMA)
    look_raw = (base / "xxi_look.json").read_bytes()
    look, style = detect_style(look_raw)
    if style is None:
        raise Refused("xxi_look.json is not in the json.dumps(indent=1) style")
    sources, comps, notes = {}, [], []

    def add_source(sid, root, **kw):
        sources[sid] = make_source(base, root, **kw)

    # --- scenery chain
    scen_ref = look["parts"]["scenery"]["paths"]["--xxi-scenery="].replace("\\", "/")
    live_pack = scen_ref.split("/")[-1]
    packroot = base / "xxi_scenery_pack"
    names = sorted((p.name for p in packroot.iterdir() if p.is_dir()), key=lambda n: (len(n), n))
    if names[-1] != live_pack:
        raise Refused(f"live pack {live_pack} is not the last of the pack chain ({names[-1]})")
    # qa candidates: world manifests (tree hash -> qa path)
    qa_by_tree = {}
    for wf in sorted((base / "xxi_worlds").glob("*.json")):
        for m in json.loads(wf.read_text(encoding="utf-8")).get("missions", []):
            src = base / m["pack"]
            for cand in (src / m["id"], src):
                if cand.is_dir() and any(cand.iterdir()):
                    rows = [(r, *HASH(p)) for r, p in walk_files(cand)]
                    qa_by_tree.setdefault(tree_hash(rows), m["pack"] + ("/" + m["id"] if cand != src else ""))
                    break
    layers, prev_units, prev_missions, prev_name = [], {}, {}, None
    docs_pack = None
    for n in names:
        files = {}
        for rel, path in walk_files(packroot / n):
            files[rel] = HASH(path)
        units = {}
        for rel, (d, z) in files.items():
            top = rel.split("/")[0]
            if "/" not in rel:
                if rel not in PACK_LEVEL:
                    raise Refused(f"pack {n}: unexpected top-level file {rel}")
                continue
            units.setdefault(top, []).append((rel[len(top) + 1:], d, z))
        scen = json.loads((packroot / n / "scenery.json").read_text(encoding="utf-8"))["missions"]
        changed = [u for u in sorted(units) if tree_hash(units[u]) != prev_units.get(u)]
        gone = [u for u in prev_units if u not in units]
        if gone:
            raise Refused(f"pack {n}: units {gone} vanished; the chain is not append/replace only")
        new_missions = {k: v for k, v in scen.items() if prev_missions.get(k) != v}
        lid = n if prev_name is None or not n.startswith(prev_name) else n[len(prev_name):].lstrip("_")
        if prev_name is not None and not n.startswith(prev_name):
            lid = n
        items = []
        for u in changed:
            th = tree_hash(units[u])
            if th in qa_by_tree:
                sid, root, status, origin = f"scn/{lid}/{u}", qa_by_tree[th], "derived_qa", "qa source of a world manifest, content identical"
            else:
                sid, root, status = f"scn/{lid}/{u}", f"xxi_scenery_pack/{n}/{u}", "frozen_live"
                origin = f"legacy pack chain step {n[-40:]} (no independent source matches this content)"
            sources[sid] = make_source(base, root, status=status, origin=origin)
            items.append({"source": sid, "into": u, "mode": "replace"})
        layers.append({"id": lid, "enabled": True, "label": n, "items": items, "missions": new_missions})
        prev_units = {u: tree_hash(v) for u, v in units.items()}
        prev_missions, prev_name = scen, n
        if n == live_pack:
            docs_pack = n
    final = json.loads((packroot / live_pack / "scenery.json").read_text(encoding="utf-8"))
    _, sc_style = detect_style((packroot / live_pack / "scenery.json").read_bytes())
    if sc_style is None:
        raise Refused("live scenery.json is not in the json.dumps(indent=1) style")
    for doc_name in ("source.json", "SOURCES.md"):
        sources[f"scn_doc/{doc_name}"] = make_source(base, f"xxi_scenery_pack/{docs_pack}/{doc_name}", status="frozen_live",
                                                     origin="hand-grown documentation of the pack (stale: not updated by stage installs); runtime does not read it")
    layers.append({"id": "docs", "enabled": True, "label": "frozen pack documentation", "missions": {},
                   "items": [{"source": "scn_doc/source.json", "into": "source.json"}, {"source": "scn_doc/SOURCES.md", "into": "SOURCES.md"}]})
    comps.append({"id": "scenery", "dest": "xxi_scenery_pack/mokra_noc_xxi", "live": f"xxi_scenery_pack/{live_pack}", "class": "world",
                  "layers": layers,
                  "generated": [{"gen": "scenery_json", "dest": "scenery.json", "note": final["note"], "style": sc_style}]})
    # --- plain components (frozen_live)
    def tree_comp(cid, rel, klass, rules=None, extra_layers=None, file=False, status="frozen_live", origin=""):
        sid = cid
        add_source(sid, rel, origin=origin or "live tree folder (written by earlier stage installers; no independent source found)")
        c = {"id": cid, "dest": rel, "live": rel, "class": klass, "layers": [{"id": "frozen", "enabled": True, "items": [{"source": sid}]}]}
        if file:
            c["file"] = True
        if rules:
            c["rules"] = rules
        comps.append(c)
    P = look["parts"]
    tree_comp("mat_i00", P["mission_look"]["paths"]["--xxi-mat="], "world")
    tree_comp("lights", P["mission_look"]["paths"]["--xxi-lights="], "world")
    tree_comp("camera_views", P["mission_look"]["paths"]["--xxi-camera-views="], "data", file=True)
    tree_comp("props", P["mission_look"]["paths"]["--xxi-props="], "prop")
    tree_comp("xxi_audio", "xxi_audio", "data",
              origin="AI audio pack built by qa/audio_1218/build_pack.py (ElevenLabs; provenance in xxi_audio/provenance.md)")
    tree_comp("squad_models", "godot_hd_models_proto_squad_proof", "unit",
              origin="squad pack built by qa/sprint65/84 build scripts (Blender); only the built pack survives in the live tree")
    for key, pn in (("mission_screen", "--xxi-hud="), ("briefing", "--xxi-briefing="), ("map", "--xxi-map="), ("markers", "--xxi-deck="),
                    ("menu", "--xxi-menu=")):
        tree_comp(f"hud_{key}", P[key]["paths"][pn], "ui", origin="art pack copied from qa/sprint127/144/149 pack folders by earlier installs")
    # godot_hd: base (without props) + props kits written by the world installer
    sid_base, sid_props = "godot_hd_base", "godot_hd_props"
    add_source(sid_base, "godot_hd", exclude=["props"], origin="HD override tree built by godot_hd_sync.py from the cache (not owned by this builder)")
    add_source(sid_props, "godot_hd/props", origin="prop kits + placements/record rows written by xxi_world_install.py (merged by hand-grown tooling; frozen)")
    comps.append({"id": "godot_hd", "dest": "godot_hd", "live": "godot_hd", "class": "world",
                  "rules": [{"glob": "ui/*", "class": "ui"}, {"glob": "art/*", "class": "ui"}, {"glob": "audio/*", "class": "data"}, {"glob": "props/*", "class": "prop"},
                            {"glob": "hd_manifest.json", "class": "data"}, {"glob": "lights/*", "class": "data"}],
                  "layers": [{"id": "base", "enabled": True, "items": [{"source": sid_base}]},
                             {"id": "props", "enabled": True, "items": [{"source": sid_props, "into": "props", "mode": "replace"}]}]})
    # --- look spec
    parts = {}
    refs = {rel.replace("\\", "/"): c for c in comps for rel in [c["live"]]}
    for part, body in look["parts"].items():
        paths = {}
        for flag, rel in body["paths"].items():
            rel = rel.replace("\\", "/")
            hit = None
            for lv, c in refs.items():
                if rel == lv or rel.startswith(lv + "/"):
                    hit = (c["id"], rel[len(lv):].lstrip("/"))
            if hit is None:
                raise Refused(f"look part {part}: {flag} {rel} is covered by no component")
            paths[flag] = hit[0] + ("/" + hit[1] if hit[1] else "")
        note = body.get("note")
        if part == "scenery":
            note = {"component": "scenery", "text": "Mokra noc scenery pack compiled by xxi_build_packs.py from the sources index (the install-by-install "
                    "history of the legacy chain is in xxi_world_*.json / xxi_install*.json and qa/audit_recovery/BUILDER_DESIGN.md)."}
        parts[part] = {"on": body["on"], "note": note, "flags": body.get("flags", []), "paths": paths}
    doc = {"schema": SCHEMA, "note": "XXI sources index: versioned source packs, ordered layers, look spec, dated waivers. Read by xxi_build_packs.py.",
           "base": "XXI_Century_Mod_Build (source roots are relative to the folder of xxi_build_packs.py unless --base is given)",
           "waivers": [],
           "sources": dict(sorted(sources.items())), "components": comps,
           "look": {"schema": look["schema"], "note": look["note"], "style": style, "parts": parts}}
    prior = None
    if prior_path and Path(prior_path).is_file():
        prior = json.loads(Path(prior_path).read_bytes().decode("utf-8"))
        for w in carry_forward(doc, prior):
            print(f"index: WARNING {w}", file=sys.stderr)
    else:
        print("index: no prior index found: waivers = [] (every offender is a violation until a waiver is pinned)", file=sys.stderr)
    Index(doc, base)                                                  # must validate
    write_atomic(out_path, dump_json(doc))
    st = {}
    for s in sources.values():
        b = st.setdefault(s["status"], [0, 0, 0])
        b[0] += 1
        b[1] += s["files"]
        b[2] += s["bytes"]
    print(f"index: {len(sources)} sources, {len(comps)} components, {len(layers)} scenery layers -> {out_path}")
    print(f"index: by status {{status: [sources, files, bytes]}} {st}; waivers carried: {len(doc['waivers'])}")
    return EXIT_OK


def cmd_freeze(idx, store, out_index):
    """Copy every frozen_live source into STORE/<id> (sha checked, file by file through a temp name in the target folder, so it works across drives
    and a crash leaves no half file under a final name) and write a REPOINTED COPY of the index to --out; the loaded index is never modified."""
    store = guard_dir(store, "--store", STORE_MARKER)
    out_index = guard_out(out_index, "--out", schema=SCHEMA)
    mark_dir(store, STORE_MARKER, {"schema": "xxi.store/1"})
    doc = copy.deepcopy(idx.doc)
    n = 0
    for sid, s in doc["sources"].items():
        if s["status"] != "frozen_live":
            continue
        rows = idx.source_files(sid)
        dst = store / sid.replace("/", "__").replace(":", "_")
        single = (idx.base / s["root"]).is_file()
        for rel, path, d, z in rows:
            t = dst / rel
            if t.is_file() and sha256_file(t) == d:
                continue
            t.parent.mkdir(parents=True, exist_ok=True)
            tmp = t.with_name(t.name + ".xbp_tmp")
            shutil.copyfile(path, tmp)
            if sha256_file(tmp) != d:
                tmp.unlink()
                raise Refused(f"freeze: copy of {sid}/{rel} does not match its source")
            os.replace(tmp, t)
        try:
            s["root"] = os.path.relpath(dst / rows[0][0] if single else dst, idx.base).replace("\\", "/")
        except ValueError:                                              # another drive: keep the absolute path
            s["root"] = (dst / rows[0][0] if single else dst).as_posix()
        s.pop("exclude", None)
        s["status"] = "frozen_store"
        n += 1
    Index(doc, idx.base)
    write_atomic(out_index, dump_json(doc))
    print(f"freeze: {n} sources copied into {store}; repointed index -> {out_index}")
    return EXIT_OK


# --------------------------------------------------------------------------------------------------------------------- selftest
def _png(w, h):
    import zlib

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    raw = b"".join(b"\x00" + b"\x7f\x7f\x7f" * w for _ in range(h))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")


def _dds(w, h):
    return b"DDS " + struct.pack("<I", 124) + struct.pack("<II", 0, h) + struct.pack("<I", w) + b"\0" * 100


def _gdoc(tris):
    return {"asset": {"version": "2.0"}, "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}], "nodes": [{"mesh": 0}],
            "accessors": [{"count": 3, "componentType": 5126, "type": "VEC3"}, {"count": tris * 3, "componentType": 5123, "type": "SCALAR"}]}


def _glb_doc(doc, blob=None, raw_json=None):
    js = raw_json if raw_json is not None else json.dumps(doc).encode("utf-8")
    js += b" " * (-len(js) % 4)
    body = struct.pack("<II", len(js), GLB_JSON) + js
    if blob is not None:
        blob += b"\0" * (-len(blob) % 4)
        body += struct.pack("<II", len(blob), GLB_BIN) + blob
    return b"glTF" + struct.pack("<II", 2, 12 + len(body)) + body


def _glb(tris):
    return _glb_doc(_gdoc(tris))


def _gltf(tris):
    return json.dumps(_gdoc(tris)).encode("utf-8")


def _vh(t, flags=0):
    return struct.pack("<I", t | (flags << 16))


def _venc(v):
    """Tiny Godot var_to_bytes encoder for the selftest: None, int, str, dict, list, ('i32', n) / ('v3', n) packed arrays, ('raw', bytes)."""
    if v is None:
        return _vh(0)
    if isinstance(v, int):
        return _vh(2) + struct.pack("<i", v)
    if isinstance(v, str):
        b = v.encode()
        return _vh(4) + struct.pack("<I", len(b)) + b + b"\0" * (-len(b) % 4)
    if isinstance(v, dict):
        return _vh(27) + struct.pack("<I", len(v)) + b"".join(_venc(k) + _venc(x) for k, x in v.items())
    if isinstance(v, list):
        return _vh(28) + struct.pack("<I", len(v)) + b"".join(_venc(x) for x in v)
    if v[0] == "i32":
        return _vh(30) + struct.pack("<I", v[1]) + b"\0" * (4 * v[1])
    if v[0] == "v3":
        return _vh(36) + struct.pack("<I", v[1]) + b"\0" * (12 * v[1])
    return v[1]


def _standin(light=None, shadow=None, full=None, schema=None, size_delta=0, raw_tail=b"", raw_override=None):
    """A stand-in file with the given triangle counts per kind (None = kind absent), as hd_models.stand_in_bytes makes it."""
    def part(tris):
        return {"body": [[("v3", 3)] + [None] * 11 + [("i32", tris * 3)]]}
    doc = {"schema": schema or ("xxi.stand_ins/2" if full is not None else "xxi.stand_ins/1"), "meshes_sha256": "0" * 64}
    for k, t in (("light", light), ("shadow", shadow), ("full", full)):
        if t is not None:
            doc[k] = part(t)
    raw = raw_override if raw_override is not None else _venc(doc) + raw_tail
    from compression import zstd
    return STAND_IN_MAGIC + struct.pack("<I", len(raw) + size_delta) + zstd.compress(raw)


def selftest():
    fails, skipped_tests = [], []

    def check(name, cond, extra=""):
        print(f"  {'ok  ' if cond else 'FAIL'} {name} {extra}")
        if not cond:
            fails.append(name)

    def refused(fn, needle, exc=Refused):
        try:
            fn()
        except exc as e:
            return needle in str(e)
        except Exception:
            return False
        return False

    def run_main(*args):
        with contextlib.redirect_stderr(io.StringIO()), contextlib.redirect_stdout(io.StringIO()):
            try:
                return main(["x"] + [str(a) for a in args])
            except SystemExit as e:
                return e.code

    saved_roots, saved_runtime, saved_snapshot = list(OUT_ROOTS), RUNTIME, SNAPSHOT
    with tempfile.TemporaryDirectory(prefix="xbp_selftest_") as td:
        td = Path(td).resolve()
        try:
            # ---- 0. guards on the REAL roots (before the temp roots are installed)
            check("0a live tree folder refused as --out", refused(lambda: guard_out(HERE / "xxi_mat_i00", "--out"), "outside the allowed", ConfigError))
            check("0b folder outside everything refused", refused(lambda: guard_out(td / "x", "--report"), "outside the allowed", ConfigError))
            check("0c the roots themselves are refused (only strictly inside)", refused(lambda: guard_out(AUDIT, "--out"), "outside the allowed", ConfigError))
            check("0d qa/audit_recovery/<x> is allowed", guard_out(AUDIT / "x", "--out") == (AUDIT / "x").resolve())
            check("0e the default index is the versioned xxi_sources.json next to the tool", DEFAULT_INDEX == HERE / "xxi_sources.json")
            OUT_ROOTS[:] = [td]
            globals()["SNAPSHOT"] = td / "snapshot"
            globals()["RUNTIME"] = td / "rt"
            OUT_ROOTS.append(td / "rt")
            (td / "rt").mkdir()
            (td / "rt" / "stray.txt").write_text("x")
            check("0f xxi_runtime with foreign content and no marker is refused", refused(lambda: guard_out(td / "rt" / "r1", "--out"), "no .xxi_runtime", ConfigError))
            (td / "rt" / "stray.txt").unlink()
            guard_out(td / "rt" / "r1", "--out")
            check("0g empty xxi_runtime gets its marker", (td / "rt" / RUNTIME_MARKER).is_file())
            (td / "own.json").write_text("{}")
            check("0h a file the tool does not own is never overwritten", refused(lambda: guard_out(td / "own.json", "--report", schema=GATE_SCHEMA), "is not a", ConfigError))
            (td / "own.json").write_bytes(dump_json({"schema": "xxi.gate_report/1"}))
            check("0i a file with exactly the written schema may be overwritten", guard_out(td / "own.json", "--report", schema=GATE_SCHEMA) is not None)
            for kind_schema in ("xxi.live_manifest/1", "xxi.sources/1", "xxi.build/1", "xxi.look/2", "xxi.scenery/1", "xxi.verify_report/1"):
                (td / "kind.json").write_bytes(dump_json({"schema": kind_schema}))
                check(f"0j N1 an in-roots {kind_schema} file is refused for a gate report (right folder, wrong kind)",
                      refused(lambda: guard_out(td / "kind.json", "--report", schema=GATE_SCHEMA), "is not a", ConfigError))
            (td / "kind.json").write_bytes(b"[1, 2]")
            check("0k N1 a JSON file without a schema (a list) is refused", refused(lambda: guard_out(td / "kind.json", "--report", schema=GATE_SCHEMA), "is not a", ConfigError))
            (td / "snapshot").mkdir()
            (td / "snapshot" / "LIVE.json").write_bytes(dump_json({"schema": MANIFEST_SCHEMA}))
            check("0l N1 snapshot files are write-once even with the exactly right schema",
                  refused(lambda: guard_out(td / "snapshot" / "LIVE.json", "--out", schema=MANIFEST_SCHEMA), "write-once", ConfigError)
                  and guard_out(td / "snapshot" / "NEW.json", "--out", schema=MANIFEST_SCHEMA) is not None)
            check("0m N1 a work folder inside the snapshot folder is refused", refused(lambda: guard_dir(td / "snapshot" / "o", "--out", MARKER), "snapshot", ConfigError))

            # ---- fixture
            base = td / "base"
            for rel, data in {
                "srcA/units/P0/m.glb": _glb(100), "srcA/units/P0/a.dds": _dds(64, 64),
                "srcA/units/P1/m.glb": _glb(90), "srcA/units/P1/a.dds": _dds(64, 64),
                "props/k.glb": _glb(500), "props/k.png": _png(512, 8), "world/w.png": _png(900, 4), "hud/h.png": _png(64, 4),
                "scn/m1/_C_1/blockout.json": b'{"a": 1}\n', "scn/m1/_C_1/deck.png": _png(32, 32),
                "scn/m2/_C_2/blockout.json": b'{"a": 2}\n', "scn/m2b/_C_2/blockout.json": b'{"a": 22}\n',
                "scn/doc/source.json": b"{}\n", "cam.json": b"{}\n",
            }.items():
                (base / rel).parent.mkdir(parents=True, exist_ok=True)
                (base / rel).write_bytes(data)
            look_style = {"ascii": True, "nl": "\n", "tail": ""}

            def make_doc(scn_enabled=(True, True, False), waivers=()):
                src = {"srcA": make_source(base, "srcA"), "props": make_source(base, "props"), "world": make_source(base, "world"),
                       "hud": make_source(base, "hud"), "cam": make_source(base, "cam.json"), "scn/m1": make_source(base, "scn/m1/_C_1"),
                       "scn/m2": make_source(base, "scn/m2/_C_2"), "scn/m2b": make_source(base, "scn/m2b/_C_2"),
                       "doc": make_source(base, "scn/doc/source.json")}
                comps = [
                    {"id": "units", "dest": "units_pack", "live": "units_pack", "class": "unit", "layers": [{"id": "x", "items": [{"source": "srcA"}]}]},
                    {"id": "props", "dest": "props_pack", "live": "props_pack", "class": "prop", "layers": [{"id": "x", "items": [{"source": "props"}]}]},
                    {"id": "world", "dest": "world_pack", "live": "world_pack", "class": "world", "layers": [{"id": "x", "items": [{"source": "world"}]}]},
                    {"id": "hud", "dest": "hud_pack", "live": "hud_pack", "class": "ui", "layers": [{"id": "x", "items": [{"source": "hud"}]}]},
                    {"id": "cam", "dest": "cam.json", "live": "cam.json", "class": "data", "file": True, "layers": [{"id": "x", "items": [{"source": "cam"}]}]},
                    {"id": "scenery", "dest": "scn_pack", "live": "scn_pack", "class": "world",
                     "layers": [{"id": "l1", "enabled": scn_enabled[0], "missions": {"_C_1": "_C_1"}, "items": [{"source": "scn/m1", "into": "_C_1", "mode": "replace"}]},
                                {"id": "l2", "enabled": scn_enabled[1], "missions": {"_C_2": "_C_2"}, "items": [{"source": "scn/m2", "into": "_C_2", "mode": "replace"}]},
                                {"id": "l3", "enabled": scn_enabled[2], "missions": {"_C_2": "_C_2"}, "items": [{"source": "scn/m2b", "into": "_C_2", "mode": "replace"}]},
                                {"id": "docs", "items": [{"source": "doc", "into": "source.json"}]}],
                     "generated": [{"gen": "scenery_json", "dest": "scenery.json", "note": "n", "style": look_style}]}]
                look = {"schema": "xxi.look/2", "note": "t", "style": look_style, "parts": {
                    "p": {"on": True, "note": None, "flags": ["--f"], "paths": {"--xxi-props=": "props", "--hd-models=": "units/units"}}}}
                return {"schema": SCHEMA, "waivers": list(waivers), "sources": src, "components": comps, "look": look}

            def make_index(sha="z" * 64, **kw):
                ix = Index(make_doc(**kw), base, td / "idx.json")
                ix.sha256 = sha
                return ix

            def waiver(kind, pins, expires="2027-01-31", comp="units", wid="w1"):
                return {"id": wid, "component": comp, "kinds": [kind], "expires": expires, "reason": "test", "pins": {kind: pins}}

            today = datetime.date(2026, 12, 14)
            idx = make_index(sha="x" * 64)
            # ---- 1. build twice, identical; same dir again = 0 writes
            for n in ("o1", "o2"):
                cmd_build(idx, td / n, td / "cache", None, today)
            m1, m2 = (td / "o1" / BUILD_MANIFEST).read_bytes(), (td / "o2" / BUILD_MANIFEST).read_bytes()
            check("1a two fresh builds give identical manifests", m1 == m2)
            t1 = {r: HASH(p)[0] for r, p in walk_files(td / "o1", skip_temp=False)}
            t2 = {r: HASH(p)[0] for r, p in walk_files(td / "o2", skip_temp=False)}
            check("1b two fresh builds give identical file trees", t1 == t2 and len(t1) > 8, f"({len(t1)} files)")
            rep = td / "rep.json"
            cmd_build(idx, td / "o1", td / "cache", rep, today)
            r = json.loads(rep.read_text())
            check("1c second build into the same dir: 0 writes", r["writes"] == 0 and r["deleted"] == 0, f"(writes {r['writes']}, unchanged {r['unchanged']})")
            check("1d all text is written with LF (manifest, report, look, scenery.json)", all(
                b"\r" not in p.read_bytes() for p in (td / "o1" / BUILD_MANIFEST, rep, td / "o1" / "xxi_look.json", td / "o1" / "scn_pack" / "scenery.json")))
            sc = json.loads((td / "o1" / "scn_pack" / "scenery.json").read_text())
            check("1e scenery.json generated from layers (l3 disabled: _C_2 from l2)", list(sc["missions"]) == ["_C_1", "_C_2"]
                  and (td / "o1" / "scn_pack" / "_C_2" / "blockout.json").read_text().strip() == '{"a": 2}')
            idx2 = make_index(sha="y" * 64, scn_enabled=(False, True, True))
            cmd_build(idx2, td / "o1", td / "cache", rep, today)
            r = json.loads(rep.read_text())
            check("1f layer on/off rebuilds the same dir; removed unit deleted, replaced unit rewritten",
                  not (td / "o1" / "scn_pack" / "_C_1").exists() and (td / "o1" / "scn_pack" / "_C_2" / "blockout.json").read_text().strip() == '{"a": 22}'
                  and r["deleted"] >= 2, f"(writes {r['writes']}, deleted {r['deleted']})")

            # ---- 2. verify against a fixture live tree (scope from the index components)
            live_base = td / "live"
            shutil.copytree(td / "o2", live_base)
            for n in (MARKER, BUILD_MANIFEST):
                (live_base / n).unlink()
            live = {"files": {}, "groups": {"xxi_old_rounds": {"why": "retired", "files": 3, "bytes": 30}}}
            for r_, p in walk_files(live_base):
                d, z = HASH(p)
                live["files"][r_] = {"sha256": d, "size": z}
            (td / "snapshot").mkdir(exist_ok=True)
            vrep = td / "vrep.json"
            mpath = td / "snapshot" / "m.json"
            mpath.write_text(json.dumps(live))
            vidx = Index(idx.doc, live_base)
            vidx.sha256 = idx.sha256
            check("2a verify: identical build passes (>0 files, NOT_REBUILT groups reported, still a pass)",
                  run_verify(vidx, td / "o2", mpath, vrep) == 0 and json.loads(vrep.read_text())["identical"] > 5
                  and json.loads(vrep.read_text())["not_rebuilt_status"] == "NOT_REBUILT"
                  and json.loads(vrep.read_text())["not_rebuilt_groups"]["xxi_old_rounds"]["status"] == "NOT_REBUILT")
            shutil.copytree(td / "o2", td / "o2p")
            bmp = json.loads((td / "o2p" / BUILD_MANIFEST).read_bytes())
            bmp["path_map"] = []
            (td / "o2p" / BUILD_MANIFEST).write_bytes(dump_json(bmp))
            check("2b verify: scope comes from the index components, a tampered path_map changes nothing", run_verify(vidx, td / "o2p", mpath, None) == 0)
            other = Index(idx.doc, live_base)
            other.sha256 = "q" * 64
            check("2c verify: build manifest index_sha256 must match the index", run_verify(other, td / "o2", mpath, vrep) == 1
                  and json.loads(vrep.read_text())["status"] == "FAIL_INDEX_MISMATCH")
            (td / "oe").mkdir()
            (td / "oe" / MARKER).write_text("{}")
            (td / "oe" / BUILD_MANIFEST).write_bytes((td / "o2" / BUILD_MANIFEST).read_bytes())
            check("2d verify: 0 files checked fails", run_verify(vidx, td / "oe", mpath, vrep) == 1 and json.loads(vrep.read_text())["status"] == "FAIL_NO_FILES")
            lk = live_base / "xxi_look.json"
            keep = lk.read_bytes()
            lk.write_bytes(keep + b" ")
            check("2e verify: live look changed since the manifest fails", run_verify(vidx, td / "o2", mpath, vrep) == 1
                  and "FAIL_LIVE_CHANGED" in json.loads(vrep.read_text())["problems"])
            lk.write_bytes(keep)
            shutil.copytree(td / "o2", td / "o2x")
            (td / "o2x" / "world_pack" / "w.png").write_bytes(_png(900, 5))
            (td / "o2x" / "extra.txt").write_text("x")
            os.unlink(td / "o2x" / "props_pack" / "k.glb")
            check("2f verify: changed, extra and missing files are found", run_verify(vidx, td / "o2x", mpath, vrep) == 1
                  and (json.loads(vrep.read_text())["different_count"], json.loads(vrep.read_text())["extra_count"],
                       json.loads(vrep.read_text())["missing_count"]) == (1, 1, 1))
            (td / "o2" / "leftover.xbp_new").write_text("x")
            check("2g verify: a leftover temp file in the build is an extra file", run_verify(vidx, td / "o2", mpath, vrep) == 1)
            (td / "o2" / "leftover.xbp_new").unlink()
            wp = live_base / "world_pack" / "w.png"
            orig_png = wp.read_bytes()
            mod_png = bytearray(orig_png)
            mod_png[len(mod_png) // 2] ^= 0xFF                            # same size, different content
            wp.write_bytes(bytes(mod_png))
            r_ = run_verify(vidx, td / "o2", mpath, vrep)
            jr = json.loads(vrep.read_text())
            check("2h N2 a same-size edit of an in-scope live file fails verify and names it", r_ == 1 and jr["status"] == "FAIL_LIVE_CHANGED"
                  and jr["live_modified"] == ["world_pack/w.png"] and len(mod_png) == len(orig_png), f"({jr['live_modified']})")
            wp.write_bytes(orig_png)
            (live_base / "props_pack" / "new_live.txt").write_text("x")
            r_ = run_verify(vidx, td / "o2", mpath, vrep)
            jr = json.loads(vrep.read_text())
            check("2i N2 a NEW live file in scope fails verify and names it", r_ == 1 and jr["live_added"] == ["props_pack/new_live.txt"], f"({jr['live_added']})")
            (live_base / "props_pack" / "new_live.txt").unlink()
            (live_base / "props_pack" / "k.png").rename(live_base / "props_pack" / "k.png.off")
            r_ = run_verify(vidx, td / "o2", mpath, vrep)
            jr = json.loads(vrep.read_text())
            check("2j N2 a live file that vanished fails verify and names it", r_ == 1 and jr["live_removed"] == ["props_pack/k.png"], f"({jr['live_removed']})")
            (live_base / "props_pack" / "k.png.off").rename(live_base / "props_pack" / "k.png")
            check("2k N2 the restored live tree passes again", run_verify(vidx, td / "o2", mpath, vrep) == 0 and json.loads(vrep.read_text())["status"] == "PASS")

            # ---- 3. gate catches each kind
            def gate_kinds(**kw):
                ix = make_index(**kw)
                res = gate_plan(ix, build_plan(ix), today)
                return {v["kind"] for v in res["violations"]}, res

            cases = {
                "tri_lod0": [("srcA/units/P0/big.glb", _glb(20001))],
                "tri_lod0 (.gltf counted too)": [("srcA/units/P0/big2.gltf", _gltf(20001))],
                "tex_unit_size": [("srcA/units/P0/page.png", _png(2049, 2)), ("srcA/units/P0/page.dds", _dds(8, 8))],
                "tex_world_size": [("world/big.png", _png(1025, 2))],
                "tex_ui_size": [("hud/big.png", _png(4097, 2))],
                "raw_png_duplicate": [("srcA/units/P0/c.png", _png(8, 8)), ("srcA/units/P0/c.dds", _dds(8, 8))],
                "raw_png_duplicate (case-insensitive)": [("srcA/units/P0/d.PNG", _png(8, 8)), ("srcA/units/P0/d.DDS", _dds(8, 8))],
                "unit_png_pages": [("srcA/units/P0/e.png", _png(8, 8))],
                "unsupported_format (.obj in units)": [("srcA/units/P0/m.obj", b"o x")],
                "unsupported_format (.tga in world)": [("world/t.tga", b"x" * 20)],
                "unsupported_format (.ctex in props)": [("props/t.ctex", b"x" * 20)],
                "tex_unparsable (png)": [("world/bad.png", b"not a png at all")],
                "glb_unreadable": [("srcA/units/P0/junk.glb", b"glTFgarbage")],
            }
            for name, files in cases.items():
                for rel, data in files:
                    (base / rel).write_bytes(data)
                kind = name.split(" ")[0]
                kinds, _ = gate_kinds()
                check(f"3a gate catches {name}", kind in kinds, f"({sorted(kinds)})")
                for rel, _ in files:
                    (base / rel).unlink()
            (base / "hud/h4096.png").write_bytes(_png(4096, 2))
            check("3b ui cap 4096 is inclusive", not gate_kinds()[0])
            (base / "hud/h4096.png").unlink()
            (base / "srcA/units/P0/big.glb").write_bytes(_glb(20000))
            check("3c exactly 20000 triangles passes (limit is inclusive)", not gate_kinds()[0])
            (base / "srcA/units/P0/big.glb").unlink()
            (base / "srcA/units/P0/body_lod1.glb").write_bytes(_glb(8001))
            k0, _ = gate_kinds()
            ix = make_index()
            ix.doc["components"][0]["lod1"] = ["units/*/*_lod1.glb"]
            res = gate_plan(ix, build_plan(ix), today)
            check("3d LOD1 is declared in the index, not guessed from the name", not k0 and {v["kind"] for v in res["violations"]} == {"tri_lod1"})
            check("3e a declared LOD1 file is counted and no 'no LOD1' note is raised", res["info"]["lod1_files"] == 1 and "lod1_note" not in res["info"])
            (base / "srcA/units/P0/body_lod1.glb").unlink()
            _, r0 = gate_kinds()
            check("3f the gate report says 'no LOD1 files declared' when none are", "no LOD1 files declared" in r0["info"].get("lod1_note", ""))
            check("3g .ctex is unsupported, not a compressed twin; unit_png_pages names .dds only", ".ctex" not in COMPRESSED_EXT and ".ctex" in UNSUPPORTED_EXT)
            (base / "srcA/units/P0/e2.png").write_bytes(_png(8, 8))
            _, r0 = gate_kinds()
            lim = [v["limit"] for v in r0["violations"] if v["kind"] == "unit_png_pages"]
            check("3h the unit_png_pages message does not offer .ctex", lim and ".ctex" not in lim[0] and ".dds" in lim[0], f"({lim})")
            (base / "srcA/units/P0/e2.png").unlink()

            # ---- 3i. stand-in files ("XXISTD01"): measured by content, whatever the extension
            if _zstd() is None:
                skipped_tests.append("3i stand-in files (no compression.zstd here)")
            else:
                sf = base / "srcA/units/P0/body.dat"

                def si(data, name="body.dat"):
                    (base / "srcA/units/P0" / name).write_bytes(data)
                    ix = make_index()
                    r = gate_plan(ix, build_plan(ix), today)
                    (base / "srcA/units/P0" / name).unlink()
                    return {(v["kind"], v["path"], v.get("measure")) for v in r["violations"]}, r
                v, r = si(_standin(light=8000, shadow=50000, full=20000))
                check("3i1 full 20000 / light 8000 pass (inclusive); shadow has no budget", not v and r["info"]["standin_files"] == 1
                      and r["info"]["standin_tris"]["shadow"]["total"] == 50000, f"({v})")
                check("3i2 a measured light kind counts as LOD1: no 'no LOD1' note", r["info"]["lod1_files"] == 1 and "lod1_note" not in r["info"])
                v, _ = si(_standin(light=8000, full=20001))
                check("3i3 full over 20000 -> tri_lod0 at rel#full with the count", v == {("tri_lod0", "units_pack/units/P0/body.dat#full", 20001)}, f"({v})")
                v, _ = si(_standin(light=8001, full=20000))
                check("3i4 light over 8000 -> tri_lod1 at rel#light with the count", v == {("tri_lod1", "units_pack/units/P0/body.dat#light", 8001)}, f"({v})")
                v, r = si(_standin(light=8000, shadow=9))
                check("3i5 schema 1 file with light+shadow only is measured", not v and r["info"]["standin_tris"]["light"]["max"] == 8000, f"({v})")
                v, _ = si(_standin(light=1, full=5, schema="xxi.stand_ins/1"))
                check("3i6 a schema 1 file with a full kind is unreadable", {k[0] for k in v} == {"standin_unreadable"}, f"({v})")
                good = _standin(light=3, full=5)
                for name, data in (("truncated", good[:-5]), ("declared size too small", _standin(light=3, full=5, size_delta=-1)),
                                   ("declared size too big", _standin(light=3, full=5, size_delta=1)), ("bytes after the value", _standin(light=3, raw_tail=b"\0\0\0\0")),
                                   ("unknown variant type", _standin(raw_override=_vh(27) + struct.pack("<I", 1) + _venc("schema") + _vh(99))),
                                   ("magic only", STAND_IN_MAGIC), ("short magic then junk", STAND_IN_MAGIC + b"\1\0")):
                    v, _ = si(data)
                    check(f"3i7 unreadable stand-in file ({name}) is a violation, never a pass", {k[0] for k in v} == {"standin_unreadable"}, f"({v})")
                v, _ = si(b"XXISTD0" + b"\0" * 40)
                check("3i8 a file that does not start with the full 8-byte magic is not a stand-in (.dat is simply not gated)", not v)
                saved = globals()["_zstd"]
                globals()["_zstd"] = lambda: None
                try:
                    v, _ = si(good)
                finally:
                    globals()["_zstd"] = saved
                check("3i9 without compression.zstd a stand-in file is refused, not skipped", {k[0] for k in v} == {"standin_unreadable"}, f"({v})")
                v, _ = si(good, "body.bin")
                check("3i10 a stand-in file with a .bin name is measured, not 'unsupported'", not v, f"({v})")
                v, _ = si(b"just bytes", "mesh.bin")
                check("3i11 a magic-less .bin in a unit class is unsupported_format", {k[0] for k in v} == {"unsupported_format"}, f"({v})")
                (base / "srcA/units/P0/buf.bin").write_bytes(b"\0" * 4)
                (base / "srcA/units/P0/m.gltf").write_bytes(json.dumps({"asset": {"version": "2.0"}, "buffers": [{"uri": "buf.bin", "byteLength": 4}]}).encode())
                ix = make_index()
                r = gate_plan(ix, build_plan(ix), today)
                check("3i12 a .bin that a .gltf of the plan names as its buffer is not 'unsupported'", not any(v["kind"] == "unsupported_format" for v in r["violations"]),
                      f"({[v['kind'] for v in r['violations']]})")
                (base / "srcA/units/P0/buf.bin").unlink()
                (base / "srcA/units/P0/m.gltf").unlink()
                sf.write_bytes(_standin(light=3, full=20001))
                wpin = {"units_pack/units/P0/body.dat#full": 20001}
                ix = make_index(waivers=[waiver("tri_lod0", wpin)])
                r = gate_plan(ix, build_plan(ix), today)
                check("3i13 a waiver pinning rel#full covers it", not r["violations"] and len(r["waived"]) == 1)
                sf.write_bytes(_standin(light=3, full=20002))
                r = gate_plan(ix, build_plan(ix), today)
                check("3i14 a larger full count than the pin is not covered", len(r["violations"]) == 1 and "pins 20001" in r["violations"][0].get("note", ""))
                sf.unlink()

            # ---- 4. glb / gltf inspector
            def gi(doc=None, blob=None, raw=None, name="t.glb"):
                p = base / name
                if name.endswith(".gltf"):
                    p.write_bytes(json.dumps(doc).encode())
                else:
                    p.write_bytes(_glb_doc(doc, blob, raw))
                r_ = gltf_info(p)
                p.unlink()
                return r_
            d = _gdoc(10)
            d["meshes"][0]["primitives"][0]["mode"] = 5
            check("4a strip counts n-2", gi(d)["tris"] == 28)
            d["meshes"][0]["primitives"][0]["mode"] = 6
            check("4b fan counts n-2", gi(d)["tris"] == 28)
            d["meshes"][0]["primitives"][0]["mode"] = 1
            check("4c lines count 0 triangles", gi(d)["tris"] == 0)
            nd = {"meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}], "nodes": [{"mesh": 0}], "accessors": [{"count": 9}]}
            check("4d non-indexed primitive uses the POSITION count", gi(nd)["tris"] == 3)
            nd2 = {"meshes": [{"primitives": [{"attributes": {"POSITION": 0}}, {"attributes": {"NORMAL": 0}}]}], "nodes": [{"mesh": 0}], "accessors": [{"count": 9}]}
            e = gi(nd2)
            check("4e a primitive without POSITION and indices is flagged by name, per primitive", e["error"] and "primitive 1" in e["error"])
            nd3 = {"meshes": [{"primitives": [{"attributes": {"NORMAL": 0}, "indices": 0}]}], "nodes": [{"mesh": 0}], "accessors": [{"count": 9}]}
            check("4f missing POSITION with indices is fine", gi(nd3)["tris"] == 3)
            inst = {"meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}], "accessors": [{"count": 3}, {"count": 3 * 12000}],
                    "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "children": [1]}, {"mesh": 0}]}
            check("4g instancing through the node tree is multiplied", gi(inst)["tris"] == 24000)
            inst2 = {"meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}], "accessors": [{"count": 3}, {"count": 300}, {"count": 5}],
                     "nodes": [{"mesh": 0, "extensions": {"EXT_mesh_gpu_instancing": {"attributes": {"TRANSLATION": 2}}}}]}
            check("4h EXT_mesh_gpu_instancing multiplies", gi(inst2)["tris"] == 500)
            check("4i malformed JSON is glb_unreadable data, not a crash", gi(raw=b"{bad json")["error"] is not None
                  and gltf_info(base / "does_not_exist.glb")["error"] is not None)
            png3k = _png(3000, 4)
            img_doc = {"asset": {"version": "2.0"}, "buffers": [{"byteLength": len(png3k)}], "bufferViews": [{"buffer": 0, "byteLength": len(png3k)}],
                       "images": [{"bufferView": 0, "name": "alb"}]}
            r1 = gi(img_doc, blob=png3k)
            check("4j glb image read from the BIN chunk", r1["images"] == [("alb", 3000, 4)] and not r1["unparsable"])
            r2 = gi(img_doc)
            check("4k glb image without a BIN chunk is unparsable", not r2["images"] and r2["unparsable"] and "BIN" in r2["unparsable"][0][1])
            dup = {"asset": {"version": "2.0"}, "images": [{"name": "alb", "uri": "data:image/png;base64," + base64.b64encode(_png(1500, 3)).decode()},
                                                           {"name": "alb", "uri": "data:image/png;base64," + base64.b64encode(_png(1600, 3)).decode()},
                                                           {"name": "nrm", "uri": "data:image/png;base64," + base64.b64encode(_png(1700, 3)).decode()}]}
            rd = gi(dup, name="dup.gltf")
            check("4n N6 duplicate image names get unique #labels (pin per index), unique ones stay plain",
                  [i[0] for i in rd["images"]] == ["alb~0", "alb~1", "nrm"], f"({[i[0] for i in rd['images']]})")
            (base / "sp ace.png").write_bytes(_png(2000, 2))
            g_doc = {"asset": {"version": "2.0"}, "images": [{"uri": "sp%20ace.png"}, {"uri": "nope.png"}, {"uri": "../x.png"},
                                                              {"uri": "data:image/png;base64," + base64.b64encode(_png(1500, 3)).decode()},
                                                              {"uri": "data:text/plain,hello"}]}
            r3 = gi(g_doc, name="t.gltf")
            check("4l gltf uri: percent-encoded and data uris are read; missing, escaping and non-base64 uris are flagged",
                  [i[1:] for i in r3["images"]] == [(2000, 2), (1500, 3)] and len(r3["unparsable"]) == 3, f"({r3['images']} {r3['unparsable']})")
            (base / "sp ace.png").unlink()
            (base / "world" / "z.gltf").write_bytes(json.dumps(g_doc).encode())
            (base / "sp ace.png").write_bytes(_png(2000, 2))
            (base / "world" / "sp ace.png").write_bytes(_png(2000, 2))
            kinds, res = gate_kinds()
            check("4m gate: gltf images over the cap and unparsable images are violations with #label paths",
                  {"tex_world_size", "tex_unparsable"} <= kinds and any("#image" in v["path"] for v in res["violations"]))
            for p in (base / "world" / "z.gltf", base / "sp ace.png", base / "world" / "sp ace.png"):
                p.unlink()

            # ---- 5. waivers: pinned, dated, strict
            (base / "srcA/units/P0/big.glb").write_bytes(_glb(20001))
            pin = {"units_pack/units/P0/big.glb": 20001}
            ix = make_index(waivers=[waiver("tri_lod0", pin)])
            check("5a a pinned waiver covers exactly its offender", not gate_plan(ix, build_plan(ix), today)["violations"]
                  and cmd_build(ix, td / "o4", td / "cache", rep, today) == 0 and json.loads(rep.read_text())["waived_counts"] != {})
            (base / "srcA/units/P0/big.glb").write_bytes(_glb(20500))
            ix = make_index(waivers=[waiver("tri_lod0", pin)])
            res = gate_plan(ix, build_plan(ix), today)
            check("5b a LARGER offender at a pinned path is not covered", len(res["violations"]) == 1 and "pins 20001" in res["violations"][0].get("note", ""))
            (base / "srcA/units/P0/big.glb").write_bytes(_glb(20001))
            (base / "srcA/units/P1/big.glb").write_bytes(_glb(20001))
            ix = make_index(waivers=[waiver("tri_lod0", pin)])
            res = gate_plan(ix, build_plan(ix), today)
            check("5c a NEW offender in the same component and kind is not covered", [v["path"] for v in res["violations"]] == ["units_pack/units/P1/big.glb"]
                  and refused(lambda: cmd_build(ix, td / "o3", td / "cache", None, today), "gate violations") and not (td / "o3").exists())
            (base / "srcA/units/P1/big.glb").unlink()
            ix = make_index(waivers=[waiver("tri_lod0", pin, expires="2026-12-13")])
            check("5d an expired waiver no longer protects", gate_plan(ix, build_plan(ix), today)["violations"]
                  and not gate_plan(ix, build_plan(ix), datetime.date(2026, 12, 13))["violations"])
            check("5e a waiver of another component does not cover it", gate_plan(make_index(waivers=[waiver("tri_lod0", pin, comp="props")]),
                                                                              build_plan(make_index()), today)["violations"])
            check("5l a pin whose path case differs from the offender does not cover it (fail closed)",
                  [v["path"] for v in gate_plan(make_index(waivers=[waiver("tri_lod0", {"units_pack/units/p0/big.glb": 20001})]), build_plan(make_index()), today)["violations"]]
                  == ["units_pack/units/P0/big.glb"])
            tmpix = make_index(waivers=[{"id": "r", "component": "units", "kinds": ["tri_lod0"], "expires": "2027-01-31", "reason": "t", "pins": {}}])
            check("5m N4 repin refuses to ADD a pin for a new offender without --accept-new and writes nothing",
                  refused(lambda: cmd_repin(tmpix, td / "repinned.json", td / "cache"), "--accept-new") and not (td / "repinned.json").exists())
            cmd_repin(tmpix, td / "repinned.json", td / "cache", accept_new=True)
            rp = Index.load(td / "repinned.json", base)
            check("5f repin pins a waiver to today's offenders (path -> max)", rp.doc["waivers"][0]["pins"] == {"tri_lod0": pin}
                  and not gate_plan(rp, build_plan(rp), today)["violations"])
            ix_lower = make_index(waivers=[waiver("tri_lod0", {"units_pack/units/P0/big.glb": 25000, "units_pack/units/P9/gone.glb": 30000})])
            check("5n N4 repin may LOWER a pin and REMOVE a stale one without --accept-new",
                  cmd_repin(ix_lower, td / "rp_ok.json", td / "cache") == 0
                  and Index.load(td / "rp_ok.json", base).doc["waivers"][0]["pins"] == {"tri_lod0": pin})
            ix_raise = make_index(waivers=[waiver("tri_lod0", {"units_pack/units/P0/big.glb": 20000})])
            check("5o N4 repin refuses to RAISE a pin without --accept-new", refused(lambda: cmd_repin(ix_raise, td / "rp_no.json", td / "cache"), "--accept-new")
                  and not (td / "rp_no.json").exists() and cmd_repin(ix_raise, td / "rp_yes.json", td / "cache", accept_new=True) == 0)
            check("5p N4 the diff is printed (NEW / RAISED / LOWERED / REMOVED rows)", diff_pins({"k": {"a": 1, "b": 5, "c": 2}}, {"k": {"b": 7, "c": 1, "d": 3}})
                  == {"new": [("k", "d", 3)], "raised": [("k", "b", 5, 7)], "lowered": [("k", "c", 2, 1)], "removed": [("k", "a", 1)]})
            (base / "srcA/units/P0/big.glb").unlink()
            for label, bad in (("missing", None), ("2026-1-1", 1), ("2026-12-14T00:00", 1), ("20261214", 1), ("2026-13-40", 1), ("", 1), (20261214, 1)):
                w = waiver("tri_lod0", {})
                if bad is None:
                    del w["expires"]
                else:
                    w["expires"] = label
                check(f"5g expires {label!r} is a configuration error", refused(lambda: make_index(waivers=[w]), "expires", ConfigError))
            check("5h a waiver without pins is a configuration error", refused(
                lambda: make_index(waivers=[{"id": "n", "component": "units", "kinds": ["tri_lod0"], "expires": "2027-01-31"}]), "pins", ConfigError))
            check("5i a numeric pin needs an integer maximum", refused(lambda: make_index(waivers=[waiver("tri_lod0", {"p": None})]), "integer", ConfigError))
            check("5j parse_date accepts YYYY-MM-DD only", parse_date("2026-12-14", "t") == today
                  and refused(lambda: parse_date("14-12-2026", "t"), "YYYY-MM-DD", ConfigError))
            check("5j2 parse_date: a trailing newline and non-ASCII digits are refused", refused(lambda: parse_date("2026-12-14\n", "t"), "YYYY-MM-DD", ConfigError)
                  and refused(lambda: parse_date("\uff12\uff10\uff12\uff16-12-14", "t"), "YYYY-MM-DD", ConfigError))
            check("5k --today does not exist as an option", run_main("gate", "--today", "2020-01-01") == 2)

            # ---- 6. index path validation, collisions, modes
            for label, f in {"..": lambda c: c.update(dest="a/../b"), "absolute": lambda c: c.update(dest="/abs"), "drive": lambda c: c.update(dest="C:/x"),
                             "backslash": lambda c: c.update(dest="a\\b"), "empty segment": lambda c: c.update(dest="a//b"),
                             "into ..": lambda c: c["layers"][0]["items"][0].update(into="../x"),
                             "generated dest": lambda c: c.setdefault("generated", []).append({"gen": "scenery_json", "dest": "../s.json", "note": "n", "style": look_style}),
                             "unknown mode": lambda c: c["layers"][0]["items"][0].update(mode="overwrite"),
                             "unknown generator": lambda c: c.setdefault("generated", []).append({"gen": "magic", "dest": "s.json"})}.items():
                dd = make_doc()
                f(dd["components"][0])
                check(f"6a bad index value refused ({label})", refused(lambda: Index(dd, base), "", ConfigError))
            dd = make_doc()
            dd["components"][0]["layers"][0]["items"][0]["mode"] = "replace"
            check("6g N6 mode 'replace' with an empty 'into' is a configuration error", refused(lambda: Index(dd, base), "non-empty 'into'", ConfigError))
            dd = make_doc()
            dd["components"][1]["dest"] = "units_pack/sub"
            check("6b two components writing the same or nested dest refused", refused(lambda: Index(dd, base), "same or nested dest", ConfigError))
            dd = make_doc()
            dd["components"][1]["dest"] = "UNITS_PACK"
            check("6c ... also case-insensitively", refused(lambda: Index(dd, base), "same or nested dest", ConfigError))
            (base / "caseA").mkdir()
            (base / "caseB").mkdir()
            (base / "caseA/x.png").write_bytes(_png(4, 4))
            (base / "caseB/X.png").write_bytes(_png(4, 4))
            dd = make_doc()
            dd["sources"]["cA"], dd["sources"]["cB"] = make_source(base, "caseA"), make_source(base, "caseB")
            dd["components"][2]["layers"].append({"id": "y", "items": [{"source": "cA"}, {"source": "cB"}]})
            ix = Index(dd, base)
            check("6d case-insensitive output collision refused", refused(lambda: build_plan(ix), "case-insensitive collision"))
            shutil.rmtree(base / "caseA")
            shutil.rmtree(base / "caseB")
            pf0 = PlanFile("../escape.txt", None, b"x", sha256_bytes(b"x"), 1, "t", "t")
            check("6e a target that resolves outside --out is refused and nothing is written",
                  refused(lambda: sync_tree(td / "o9", {"../escape.txt": pf0}), "outside", ConfigError) and not (td / "escape.txt").exists())
            check("6f file/folder conflict in the output refused", refused(lambda: check_plan_paths(["a", "a/b"]), "file and a folder"))

            # ---- 7. missing / changed source refused by name; foreign out dir
            ix = make_index()
            (base / "world" / "w.png").rename(base / "world" / "w.png.off")
            check("7a missing source refused by name", refused(lambda: build_plan(ix), "source 'world'"))
            (base / "world" / "w.png.off").rename(base / "world" / "w.png")
            (base / "scn/m2/_C_2/blockout.json").write_bytes(b'{"a": 3}\n')
            ix = make_index()
            (base / "scn/m2/_C_2/blockout.json").write_bytes(b'{"a": 2}\n')
            check("7b changed source refused by name", refused(lambda: build_plan(ix), "source 'scn/m2'"))
            (td / "foreign").mkdir()
            (td / "foreign" / "x.txt").write_text("hi")
            check("7c non-empty foreign out dir refused", refused(lambda: cmd_build(idx, td / "foreign", td / "cache", None, today), "not empty", ConfigError))
            check("7d out inside the cache refused", refused(lambda: cmd_build(idx, td / "cache" / "o", td / "cache", None, today), "contain each other", ConfigError))

            # ---- 8. convert stage
            (base / "srcA/units/P0/huge.png").write_bytes(_png(4100, 2))
            huge_sha = sha256_file(base / "srcA/units/P0/huge.png")

            def script(name, body):
                p = td / name
                p.write_text("import json,sys,os,time\nins=json.load(open(sys.argv[1]));out=sys.argv[2]\n" + body, encoding="utf-8", newline="\n")
                return p
            ok_body = ("open(os.path.join(sys.argv[3],str(time.time_ns())),'w').write('run')\n"
                       "for rel in ins:\n    os.makedirs(os.path.join(out,os.path.dirname(rel)),exist_ok=True)\n"
                       "    open(os.path.join(out,rel[:-4]+'.dds'),'wb').write(b'DDS '+(124).to_bytes(4,'little')+(0).to_bytes(4,'little')+(2).to_bytes(4,'little')+(2048).to_bytes(4,'little')+bytes(100))\n")
            counter = td / "counts"
            counter.mkdir()

            def conv_index(sc, outputs=("units/*/huge.dds",), **kw):
                ix_ = make_index(sha="c" * 64)
                ix_.doc["components"][0]["convert"] = [dict({"id": "dds", "version": "1", "cmd": [sys.executable, str(sc), "{in}", "{out}", str(counter)],
                                                              "inputs": ["units/*/huge.png"], "outputs": list(outputs), "drop_inputs": True}, **kw)]
                return ix_
            helper = script("conv.py", ok_body)
            c1 = conv_index(helper)
            check("8a convert needs a cache dir", refused(lambda: build_plan(c1, cache_dir=None), "needs --cache", ConfigError))
            cmd_build(c1, td / "o6", td / "cache6", rep, today)
            cmd_build(c1, td / "o7", td / "cache6", rep, today)
            runs = len(os.listdir(counter))
            check("8b convert runs once, the second build hits the cache", runs == 1 and json.loads(rep.read_text())["converts"].get("converts_cached") == 1, f"(runs {runs})")
            check("8c gated output replaces the 4100px input", (td / "o6" / "units_pack/units/P0/huge.dds").is_file()
                  and not (td / "o6" / "units_pack/units/P0/huge.png").exists())
            outs = list((td / "cache6").glob("*/out/units/P0/huge.dds"))
            outs[0].write_bytes(outs[0].read_bytes() + b"x")
            cmd_build(c1, td / "o8", td / "cache6", rep, today)
            check("8d a tampered cached output is detected on a cache hit and rebuilt", json.loads(rep.read_text())["converts"].get("converts_cache_invalid") == 1
                  and len(os.listdir(counter)) == 2 and (td / "o8" / "units_pack/units/P0/huge.dds").read_bytes() == (td / "o6" / "units_pack/units/P0/huge.dds").read_bytes())
            helper.write_text(helper.read_text() + "# changed converter\n", encoding="utf-8", newline="\n")
            cmd_build(conv_index(helper), td / "o8", td / "cache6", rep, today)
            check("8e changing the converter script changes the cache key", len(os.listdir(counter)) == 3)
            evil = script("evil.py", "p=list(ins.values())[0]\nopen(p,'ab').write(b'x')\n")
            check("8f the converter cannot write through to the sources (private read-only copy)",
                  refused(lambda: build_plan(conv_index(evil, outputs=("*",)), cache_dir=td / "cache8"), "failed")
                  and sha256_file(base / "srcA/units/P0/huge.png") == huge_sha)
            coll = script("coll.py", ok_body + "open(os.path.join(out,'units/P0/a.dds'),'wb').write(b'x')\n")
            check("8g converter output may not overwrite an existing plan entry", refused(
                lambda: build_plan(conv_index(coll, outputs=("units/*/*.dds",)), cache_dir=td / "cache9"), "written twice"))
            undecl = script("undecl.py", ok_body + "open(os.path.join(out,'extra.bin'),'wb').write(b'x')\n")
            check("8h an undeclared converter output is refused", refused(lambda: build_plan(conv_index(undecl), cache_dir=td / "cache10"), "undeclared"))
            slow = script("slow.py", "time.sleep(30)\n")
            check("8i a converter that hangs is stopped (timeout)", refused(lambda: build_plan(conv_index(slow, timeout=1), cache_dir=td / "cache11"), "timed out"))
            check("8j a failing converter is refused with its message (bytes-safe)", refused(
                lambda: build_plan(conv_index(script("fail.py", "sys.stderr.buffer.write(b'bad \\xff byte');sys.exit(3)\n")), cache_dir=td / "cache12"), "exit 3"))
            (base / "tools").mkdir()
            (base / "tools" / "dep.txt").write_text("v1")
            (base / "tools" / "rel.py").write_text(helper.read_text(), encoding="utf-8", newline="\n")
            n0 = len(os.listdir(counter))
            build_plan(conv_index("tools/rel.py"), cache_dir=td / "cache13")
            check("8k N5 a relative converter script is resolved to an absolute path, hashed and run (cwd is private)", len(os.listdir(counter)) == n0 + 1)
            n0 = len(os.listdir(counter))
            build_plan(conv_index("tools/rel.py", deps=["tools/dep.txt"]), cache_dir=td / "cache14")
            build_plan(conv_index("tools/rel.py", deps=["tools/dep.txt"]), cache_dir=td / "cache14")
            (base / "tools" / "dep.txt").write_text("v2")
            build_plan(conv_index("tools/rel.py", deps=["tools/dep.txt"]), cache_dir=td / "cache14")
            check("8l N5 a declared dep file is part of the cache key (same dep = cache hit, changed dep = rerun)", len(os.listdir(counter)) == n0 + 2)
            n0 = len(os.listdir(counter))
            build_plan(conv_index("tools/rel.py"), cache_dir=td / "cache20")
            ixp = conv_index("tools/rel.py")
            ixp.doc["components"][0]["convert"][0]["cmd"] = ["{python}", "tools/rel.py", "{in}", "{out}", str(counter)]
            build_plan(ixp, cache_dir=td / "cache20")
            check("8v {python} runs the converter with the builder's own Python", len(os.listdir(counter)) == n0 + 2)
            check("8m N5 a missing declared dep is refused by name", refused(lambda: build_plan(conv_index("tools/rel.py", deps=["tools/none.txt"]), cache_dir=td / "cache14"), "none.txt"))
            n0 = len(os.listdir(counter))
            real_version = sys.version
            try:
                build_plan(conv_index("tools/rel.py", deps=["tools/dep.txt"]), cache_dir=td / "cache14")
                sys.version = real_version + " (pretend other python)"
                build_plan(conv_index("tools/rel.py", deps=["tools/dep.txt"]), cache_dir=td / "cache14")
            finally:
                sys.version = real_version
            check("8n N5 the Python version is part of the cache key", len(os.listdir(counter)) == n0 + 1)
            take = "p=list(ins.values())[0]\nd=open(p,'rb').read()\nos.chmod(p,0o666)\nos.remove(p)\n"
            check("8o N5 a converter that DELETES its input copy is Refused (not FileNotFoundError)",
                  refused(lambda: build_plan(conv_index(script("del.py", take + ok_body)), cache_dir=td / "cache15"), "deleted, replaced or modified"))
            check("8p N5 a converter that deletes and RECREATES its input copy (same bytes) is Refused",
                  refused(lambda: build_plan(conv_index(script("recr.py", take + "open(p,'wb').write(d)\n" + ok_body)), cache_dir=td / "cache16"), "deleted, replaced or modified"))
            for tmo in (0, -1, "5", True, 1e9, None):
                check(f"8q N5 timeout {tmo!r} is a configuration error", refused(lambda: Index(conv_index(helper, timeout=tmo).doc, base), "timeout", ConfigError))
            (td / ".git").mkdir(exist_ok=True)
            (td / "outside_dep.txt").write_text("r1")
            n0 = len(os.listdir(counter))
            for _ in range(2):
                build_plan(conv_index("tools/rel.py", deps=["@repo/outside_dep.txt"]), cache_dir=td / "cache17")
            (td / "outside_dep.txt").write_text("r2")
            build_plan(conv_index("tools/rel.py", deps=["@repo/outside_dep.txt"]), cache_dir=td / "cache17")
            check("8r an @repo dep outside the base is in the cache key (same = hit, changed = rerun)", len(os.listdir(counter)) == n0 + 2)
            check("8s an @repo dep with '..' is a configuration error", refused(lambda: Index(conv_index(helper, deps=["@repo/../x.txt"]).doc, base), "segment", ConfigError))
            check("8t a missing @repo dep is refused by name", refused(lambda: build_plan(conv_index("tools/rel.py", deps=["@repo/nope.txt"]), cache_dir=td / "cache18"), "nope.txt"))
            (td / "outside_dep.txt").unlink()
            (td / ".git").rmdir()
            check("8u an @repo dep without a git root above the base is refused", refused(
                lambda: build_plan(conv_index("tools/rel.py", deps=["@repo/outside_dep.txt"]), cache_dir=td / "cache19"), "git repository root"))
            n0 = len(os.listdir(counter))
            pk = build_plan(conv_index(helper, min_side=4000), cache_dir=td / "cache21")
            check("8w min_side selects only images above it (4100 px converted, the plan holds the .dds, not the .png)",
                  len(os.listdir(counter)) == n0 + 1 and "units_pack/units/P0/huge.dds" in pk and "units_pack/units/P0/huge.png" not in pk)
            n0 = len(os.listdir(counter))
            pk = build_plan(conv_index(helper, min_side=4100), cache_dir=td / "cache22")
            check("8x min_side 4100: a 4100 px image is not above it, the stage is a no-op and the file stays untouched",
                  len(os.listdir(counter)) == n0 and "units_pack/units/P0/huge.png" in pk and "units_pack/units/P0/huge.dds" not in pk)
            pk = build_plan(conv_index(helper, exclude=["units/P0/huge.png"], min_side=1), cache_dir=td / "cache23")
            check("8y exclude keeps a named file out of the stage even when it is oversize", "units_pack/units/P0/huge.png" in pk)
            for bad in (0, -5, "100", True, 1.5):
                check(f"8z min_side {bad!r} is a configuration error", refused(lambda: Index(conv_index(helper, min_side=bad).doc, base), "min_side", ConfigError))
            check("8z exclude must be a list of globs", refused(lambda: Index(conv_index(helper, exclude="x").doc, base), "exclude", ConfigError))
            n0 = len(os.listdir(counter))                        # audit R1: min_side and exclude are part of the cache key (same selection = hit)
            for kw in ({"min_side": 4000}, {"min_side": 4000}, {"min_side": 4050}, {"min_side": 4050, "exclude": ["units/P0/nothing.png"]},
                       {"min_side": 4050, "exclude": ["units/P0/nothing.png"]}):
                build_plan(conv_index(helper, **kw), cache_dir=td / "cache24")
            check("8z2 min_side and exclude are in the cache key: 5 builds, 3 runs (same selection = hit, other min_side or exclude = rerun)",
                  len(os.listdir(counter)) == n0 + 3)
            # phase 3c: drop_inputs "replaced" drops only the input that got an output of its own folder + stem
            (base / "srcA/units/P0/tiny.png").write_bytes(_png(8, 2))
            only_huge = script("only_huge.py", "for rel in ins:\n    if 'huge' in rel:\n        os.makedirs(os.path.join(out,os.path.dirname(rel)),exist_ok=True)\n"
                               "        open(os.path.join(out,rel[:-4]+'.dds'),'wb').write(b'DDS '+bytes(120))\n")
            pk = build_plan(conv_index(only_huge, inputs=["units/*/*.png"], drop_inputs="replaced"), cache_dir=td / "cache25")
            check("8z3 drop_inputs 'replaced': the converted picture is replaced by its .dds, a picture the stage left alone stays",
                  "units_pack/units/P0/huge.dds" in pk and "units_pack/units/P0/huge.png" not in pk and "units_pack/units/P0/tiny.png" in pk
                  and "units_pack/units/P0/tiny.dds" not in pk)
            pk = build_plan(conv_index(only_huge, inputs=["units/*/*.png"], drop_inputs=False), cache_dir=td / "cache25")
            check("8z3 drop_inputs false keeps both the picture and the .dds", "units_pack/units/P0/huge.png" in pk and "units_pack/units/P0/huge.dds" in pk)
            for bad in ("all", 1, None):
                check(f"8z3 drop_inputs {bad!r} is a configuration error", refused(lambda: Index(conv_index(helper, drop_inputs=bad).doc, base), "drop_inputs", ConfigError))
            (base / "srcA/units/P0/tiny.png").unlink()
            (base / "srcA/units/P0/huge.png").unlink()
            shutil.rmtree(base / "tools")

            # Cross-component DDS: exercise the real planner, copies, manifest, gate and sync.
            # Stand in only for the Godot encoder with a DDS header of the input's dimensions.
            desc = base / "set/missions/M/materials.json"
            desc.parent.mkdir(parents=True)
            maps = base / "maps"
            maps.mkdir()
            (maps / "a.png").write_bytes(_png(1024, 4))
            (maps / "b.png").write_bytes(_png(8, 4))
            desc.write_bytes(dump_json({"r15": {"p": {"layers": {"page": {"files": {"normal": "../../../maps/a.png"}}}}}}))
            stub = script("mat.py", """from pathlib import Path
sys.path.insert(0, sys.argv[3])
import xxi_convert_maps as converter
def encode(todo, folder, work):
    import struct
    report = {}
    for rel, item in todo.items():
        assert item['source'] == 'generic'
        w, h = struct.unpack('>II', Path(item['src']).read_bytes()[16:24])
        (folder / Path(rel).with_suffix('.dds')).write_bytes(b'DDS ' + struct.pack('<4I', 124, 0, h, w) + bytes(108))
        report[rel] = {'status': 'dds'}
    return report
converter.run_godot = encode
sys.exit(converter.main(['test', '--inputs-json', sys.argv[1], '--out', out, '--materials-root=maps']))
""")

            def material_index():
                doc = {"schema": SCHEMA, "sources": {s: make_source(base, s) for s in ("set", "maps")},
                       "look": {"schema": "xxi.look/2", "note": "", "style": look_style, "parts": {}},
                       "components": [{"id": s, "dest": s, "class": "world", "layers": [{"id": "x", "items": [{"source": s}]}]}
                                      for s in ("set", "maps")]}
                doc["components"][1]["convert"] = [{"id": "mat_dds", "material_descriptors": "set",
                    "cmd": ["{python}", "-I", "-B", str(stub), "{in}", "{out}", str(HERE)],
                    "inputs": ["*.png"], "outputs": ["*.dds"], "drop_inputs": "replaced"}]
                return Index(doc, base)

            mi = material_index()
            mo, mc = td / "mo", td / "mc"
            cmd_build(mi, mo, mc, rep, today)
            mf = json.loads((mo / BUILD_MANIFEST).read_bytes())["files"]
            check("8m1 cross-component DDS in manifest and on disk, raw replaced, descriptor and unused picture retained",
                  "maps/a.dds" in mf and image_dims(mo / "maps/a.dds") == (1024, 4) and "maps/a.png" not in mf
                  and not (mo / "maps/a.png").exists() and (mo / "maps/b.png").is_file()
                  and (mo / "set/missions/M/materials.json").read_bytes() == desc.read_bytes())
            cmd_build(material_index(), mo, mc, rep, today)
            result = json.loads(rep.read_bytes())
            check("8m2 cross-component cache hit, second build writes 0", result["converts"].get("converts_cached") == 1
                  and result["writes"] == result["deleted"] == 0)
            desc.write_bytes(desc.read_bytes().replace(b"a.png", b"b.png"))
            changed = build_plan(material_index(), mc)
            check("8m3 changing only the descriptor changes the conversion", "maps/b.dds" in changed and "maps/a.png" in changed)
            (maps / "b.png").write_bytes(_png(1025, 4))
            mi = material_index()
            bad_maps = gate_plan(mi, build_plan(mi, mc), today)["violations"]
            check("8m4 over-limit converted DDS fails the world gate", len(bad_maps) == 1 and bad_maps[0]["path"] == "maps/b.dds"
                  and bad_maps[0]["kind"] == "tex_world_size" and bad_maps[0]["measure"] == 1025)
            mi.doc["components"].reverse()
            check("8m5 descriptors must be in an earlier component", refused(lambda: Index(mi.doc, base), "earlier", ConfigError))
            mi.doc["components"].reverse()
            mi.doc["components"][0]["layers"] = []
            check("8m6 absent descriptor input is refused", refused(lambda: build_plan(mi, mc), "no materials.json"))

            # ---- 9. main(): paths, exit codes
            (td / "idx.json").write_bytes(dump_json(make_doc()))
            common = ["--index", td / "idx.json", "--base", base]
            check("9a gate on a clean fixture exits 0", run_main("gate", *common, "--report", td / "g.json", "--cache", td / "cache") == 0)
            check("9b gate --cache outside the allowed folders exits 2", run_main("gate", *common, "--report", td / "g.json", "--cache", HERE / "xxi_mat_i00") == 2)
            check("9c gate --report outside exits 2", run_main("gate", *common, "--report", HERE / "xxi_look.json", "--cache", td / "cache") == 2)
            check("9d --report onto a file the tool does not own exits 2", run_main("gate", *common, "--report", td / "idx_foreign.txt", "--cache", td / "cache") == 0
                  and (td / "foreign.json").write_text("{}") is not None and run_main("gate", *common, "--report", td / "foreign.json", "--cache", td / "cache") == 2)
            check("9e build --out missing exits 2", run_main("build", *common) == 2)
            check("9f build --out inside the live tree exits 2", run_main("build", *common, "--out", HERE / "xxi_mat_i00" / "o") == 2)
            check("9g index without --out exits 2 (never rewrites a default)", run_main("index") == 2)
            check("9h index --out onto the live index exits 2", run_main("index", "--out", DEFAULT_INDEX) == 2)
            check("9i manifest without --out exits 2", run_main("manifest") == 2)
            check("9j verify --manifest outside exits 2", run_main("verify", *common, "--out", td / "o2", "--manifest", HERE / "xxi_look.json") == 2)
            check("9k freeze --store outside exits 2", run_main("freeze", *common, "--store", HERE / "s", "--out", td / "fz.json") == 2)
            check("9l a missing index exits 2", run_main("gate", "--index", td / "nope.json") == 2)
            wrong = td / "wrong_kind.json"
            wrong.write_bytes(dump_json({"schema": "xxi.look/2"}))
            for cmd_, extra_ in (("manifest", []), ("index", []), ("repin", ["--cache", td / "cache"]), ("freeze", ["--store", td / "store_w"])):
                check(f"9q N1 {cmd_} --out onto an xxi.* file of another kind exits 2", run_main(cmd_, *common, "--out", wrong, *extra_) == 2)
            check("9r N1 gate --report onto a live manifest (xxi.live_manifest/1) exits 2 and leaves it alone",
                  (wrong.write_bytes(dump_json({"schema": MANIFEST_SCHEMA})) or True) and run_main("gate", *common, "--report", wrong, "--cache", td / "cache") == 2
                  and json.loads(wrong.read_bytes())["schema"] == MANIFEST_SCHEMA)
            (td / "snapshot" / "LIVE2.json").write_bytes(dump_json({"schema": GATE_SCHEMA}))
            check("9s N1 anything in the snapshot folder is write-once for every command",
                  run_main("gate", *common, "--report", td / "snapshot" / "LIVE2.json", "--cache", td / "cache") == 2
                  and run_main("index", "--out", td / "snapshot" / "LIVE.json") == 2 and run_main("manifest", "--out", td / "snapshot" / "LIVE.json") == 2
                  and run_main("repin", *common, "--out", td / "snapshot" / "LIVE.json") == 2)
            check("9t N1 build --report onto a gate report and verify --report onto a build report exit 2",
                  run_main("build", *common, "--out", td / "o14", "--cache", td / "cache", "--report", td / "g.json") == 2
                  and run_main("verify", *common, "--out", td / "o2", "--manifest", td / "snapshot" / "m.json", "--report", td / "g.json") == 2)
            (base / "srcA/units/P0/big.glb").write_bytes(_glb(20001))
            (td / "idx.json").write_bytes(dump_json(make_doc()))
            check("9m gate with a violation exits 1; --report-only exits 0", run_main("gate", *common, "--report", td / "g.json", "--cache", td / "cache") == 1
                  and run_main("gate", *common, "--report", td / "g.json", "--cache", td / "cache", "--report-only") == 0)
            check("9n build refused by the gate exits 3 and writes nothing", run_main("build", *common, "--out", td / "o12", "--cache", td / "cache") == 3
                  and not (td / "o12").exists())
            (base / "srcA/units/P0/big.glb").unlink()
            (td / "idx.json").write_bytes(dump_json(make_doc()))
            orig_gate = globals()["cmd_gate"]

            def boom(*a, **k):
                raise RuntimeError("boom")
            globals()["cmd_gate"] = boom
            rc = run_main("gate", *common)
            globals()["cmd_gate"] = orig_gate
            check("9o an internal error exits 4", rc == 4)
            check("9p build + verify through main exit 0 on a clean fixture", run_main("build", *common, "--out", td / "o13", "--cache", td / "cache") == 0)

            # ---- 10. freeze, carry-forward, walk_files
            fz = Index.load(td / "idx.json", base)
            check("10a freeze copies into a guarded store and writes a repointed copy, leaving the index file alone",
                  cmd_freeze(fz, td / "store", td / "fz.json") == 0 and fz.doc["sources"]["srcA"]["status"] == "frozen_live"
                  and Index.load(td / "fz.json", base).doc["sources"]["srcA"]["status"] == "frozen_store"
                  and (td / "store" / STORE_MARKER).is_file())
            fi = Index.load(td / "fz.json", base)
            build_plan(fi)
            check("10b the repointed index plans the same tree (same paths and hashes)",
                  {k: v.sha for k, v in build_plan(fi).items()} == {k: v.sha for k, v in build_plan(fz).items()})
            (td / "store2").mkdir()
            (td / "store2" / "x.txt").write_text("x")
            check("10c freeze into a foreign non-empty store refused", refused(lambda: cmd_freeze(fz, td / "store2", td / "fz2.json"), "not empty", ConfigError))
            newdoc = {"components": [{"id": "units", "layers": [{"id": "x", "enabled": True}], "class": "unit"}], "waivers": []}
            prior = {"waivers": [{"id": "keep"}], "components": [{"id": "units", "lod1": ["a/*"], "layers": [{"id": "x", "enabled": False}, {"id": "gone"}]}]}
            warns = carry_forward(newdoc, prior)
            check("10d index re-derivation carries waivers, layer switches and lod1 (never resets them) and warns about lost layers",
                  newdoc["waivers"] == [{"id": "keep"}] and newdoc["components"][0]["layers"][0]["enabled"] is False
                  and newdoc["components"][0]["lod1"] == ["a/*"] and any("gone" in w for w in warns))
            newdoc2 = {"components": [{"id": "units", "layers": [], "class": "unit"}], "waivers": []}
            prior2 = {"components": [{"id": "units", "convert": [{"id": "c"}], "rules": [{"glob": "x/*", "class": "ui"}]},
                                     {"id": "gone", "convert": [{"id": "g"}]}]}
            warns2 = carry_forward(newdoc2, prior2)
            check("10h index re-derivation keeps convert stages and custom rules, names the lost ones",
                  newdoc2["components"][0]["convert"] == [{"id": "c"}] and newdoc2["components"][0]["rules"] == [{"glob": "x/*", "class": "ui"}]
                  and any("'gone'" in w and "convert" in w for w in warns2) and any("rules" in w for w in warns2))
            wf = base / "wf"
            (wf / "__pycache__").mkdir(parents=True)
            (wf / "a.txt").write_text("a")
            (wf / "b.xbp_tmp").write_text("b")
            (wf / "__pycache__" / "c.pyc").write_text("c")
            skipped = set()
            rows = walk_files(wf, skipped=skipped)
            check("10e walk_files: skips are reported, not silent", [r for r, _ in rows] == ["a.txt"] and skipped == {"b.xbp_tmp", "__pycache__/"})
            check("10f walk_files(skip_temp=False) keeps leftover temp files visible", "b.xbp_tmp" in [r for r, _ in walk_files(wf, skip_temp=False, skipped=set())])
            link = base / "wf_link"
            made = False
            try:
                if os.name == "nt":
                    made = subprocess.run(["cmd", "/c", "mklink", "/J", str(link), str(wf)], capture_output=True).returncode == 0
                else:
                    os.symlink(wf, link)
                    made = True
            except OSError:
                made = False
            if made:
                check("10g walk_files refuses a symlink/junction by name", refused(lambda: walk_files(base, skipped=set()), "wf_link"))
                os.rmdir(link) if os.name == "nt" else link.unlink()
            else:
                print("  SKIPPED 10g walk_files refuses a symlink/junction: cannot create a link here, this is NOT proven on this machine")
                skipped_tests.append("10g")
            shutil.rmtree(wf)

            # ---- 11. sync atomicity and journal
            so = td / "so"
            (td / "s1").mkdir()
            (td / "s2").mkdir()
            (td / "s1" / "x").write_bytes(b"new A")
            (td / "s2" / "x").write_bytes(b"new B")

            def pfd(rel, data):
                return PlanFile(rel, None, data, sha256_bytes(data), len(data), "t", "t")
            sync_tree(so, {"a.txt": pfd("a.txt", b"old A"), "b.txt": pfd("b.txt", b"old B"), "gone.txt": pfd("gone.txt", b"old G")})
            bad = {"a.txt": PlanFile("a.txt", td / "s1" / "x", None, sha256_bytes(b"new A"), 5, "t", "t"),
                   "b.txt": PlanFile("b.txt", td / "s2" / "x", None, sha256_bytes(b"WRONG"), 5, "t", "t")}
            check("11a a failed sync leaves --out exactly as it was (no half update, no temp files)",
                  refused(lambda: sync_tree(so, bad), "changed while building")
                  and (so / "a.txt").read_bytes() == b"old A" and (so / "b.txt").read_bytes() == b"old B" and (so / "gone.txt").is_file()
                  and not [r for r, _ in walk_files(so, skip_temp=False) if r.endswith(TEMP_SUFFIX)] and not (so / JOURNAL).exists())
            (so / "a.txt.xbp_new").write_bytes(b"new A")
            (so / JOURNAL).write_bytes(dump_json({"schema": "xxi.journal/1", "replace": ["a.txt"], "delete": ["gone.txt"]}))
            c = sync_tree(so, {"a.txt": pfd("a.txt", b"new A"), "b.txt": pfd("b.txt", b"old B")})
            check("11b a crash after the journal is rolled forward by the next sync", c["journal_rolled_forward"] == 1 and c["written"] == 0 and c["deleted"] == 0
                  and (so / "a.txt").read_bytes() == b"new A" and not (so / "gone.txt").exists() and not (so / JOURNAL).exists())
            (so / "stale.xbp_new").write_bytes(b"x")
            c = sync_tree(so, {"a.txt": pfd("a.txt", b"new A"), "b.txt": pfd("b.txt", b"old B")})
            check("11c leftover temp files are reported and removed", c["stale_temp_removed"] == 1 and not (so / "stale.xbp_new").exists())
            check("11d an unchanged plan writes nothing", c["written"] == 0 and c["unchanged"] == 2)
            jo = td / "jo"
            sync_tree(jo, {"a.txt": pfd("a.txt", b"A")})
            outside = td / "outside.txt"
            outside.write_text("keep me")
            bad_journals = {"path escaping --out": {"schema": JOURNAL_SCHEMA, "replace": [], "delete": ["../outside.txt"]},
                            "absolute path": {"schema": JOURNAL_SCHEMA, "replace": [], "delete": [str(outside)]},
                            "marker file": {"schema": JOURNAL_SCHEMA, "replace": [], "delete": [MARKER]},
                            "wrong schema": {"schema": "xxi.sources/1", "replace": [], "delete": []},
                            "lists missing": {"schema": JOURNAL_SCHEMA},
                            "entry is not a string": {"schema": JOURNAL_SCHEMA, "replace": [7], "delete": []}}
            for label, jdoc in bad_journals.items():
                (jo / JOURNAL).write_bytes(dump_json(jdoc))
                check(f"11e N3 hostile journal ({label}) is refused by name, nothing deleted",
                      refused(lambda: sync_tree(jo, {"a.txt": pfd("a.txt", b"A")}), "damaged journal", ConfigError) and outside.is_file() and (jo / "a.txt").is_file()
                      and (jo / MARKER).is_file())
            (jo / JOURNAL).write_bytes(b"{this is not json")
            check("11f N3 a corrupt journal exits 2 (not 4) and names the recovery", run_main("build", *common, "--out", jo, "--cache", td / "cache") == 2
                  and refused(lambda: sync_tree(jo, {}), "--discard-journal", ConfigError))
            check("11g N3 --discard-journal removes only the journal; the build then re-syncs the folder",
                  run_main("build", *common, "--out", jo, "--cache", td / "cache", "--discard-journal") == 0 and not (jo / JOURNAL).exists()
                  and outside.is_file() and not (jo / "a.txt").exists() and (jo / BUILD_MANIFEST).is_file())

            # ---- 12. the sources are never written; inspectors
            check("12a sources untouched by builds", all(HASH(p)[0] for _, p in walk_files(base)))
            check("12b png/dds/jpeg/webp dims; truncated or odd headers give None, not an exception",
                  sniff_dims(_png(1025, 7)) == (1025, 7) and sniff_dims(_dds(2048, 1024)) == (2048, 1024)
                  and sniff_dims(b"\xff\xd8\xff\xc0\x00\x0b\x08\x01\x00\x02\x00\x03\x01\x11\x00") == (512, 256)
                  and sniff_dims(b"RIFF\0\0\0\0WEBPVP8X" + b"\0" * 8 + (1023).to_bytes(3, "little") + (511).to_bytes(3, "little")) == (1024, 512)
                  and sniff_dims(b"") is None and sniff_dims(b"\x89PNG\r\n\x1a\n\0\0") is None and sniff_dims(b"RIFF....WEBPVP8 ") is None)
        finally:
            OUT_ROOTS[:] = saved_roots
            globals()["RUNTIME"] = saved_runtime
            globals()["SNAPSHOT"] = saved_snapshot
    if skipped_tests:
        print(f"selftest: SKIPPED (could not run here, NOT proven): {skipped_tests}")
    print(f"selftest: {'FAILED ' + str(fails) if fails else 'all checks passed' + (' (but ' + str(len(skipped_tests)) + ' SKIPPED)' if skipped_tests else '')}")
    return 1 if fails else 0


def run_verify(idx, out, manifest, report):
    with contextlib.redirect_stdout(io.StringIO()):
        return cmd_verify(idx, out, manifest, report)


# --------------------------------------------------------------------------------------------------------------------------- cli
def main(argv):
    ap = argparse.ArgumentParser(prog="xxi_build_packs.py", description=__doc__.split("\n")[0])
    ap.add_argument("cmd", choices=["manifest", "index", "gate", "build", "verify", "repin", "freeze", "selftest"])
    ap.add_argument("--out")
    ap.add_argument("--index", default=str(DEFAULT_INDEX))
    ap.add_argument("--base", default=str(HERE))
    ap.add_argument("--cache", default=str(AUDIT / "build_cache"))
    ap.add_argument("--report")
    ap.add_argument("--manifest", default=str(DEFAULT_MANIFEST))
    ap.add_argument("--store")
    ap.add_argument("--report-only", action="store_true")
    ap.add_argument("--accept-new", action="store_true", help="repin: allow new or raised pins (otherwise refused)")
    ap.add_argument("--discard-journal", action="store_true", help="build: manual recovery, delete a damaged .xxi_journal.json inside --out")
    a = ap.parse_args(argv[1:])
    SKIP_LOG.clear()

    def need(*names):
        miss = [n for n in names if not getattr(a, n)]
        if miss:
            raise ConfigError(f"{a.cmd} needs " + ", ".join("--" + n for n in miss))
    try:
        if a.cmd == "selftest":
            return selftest()
        if a.cmd == "manifest":
            need("out")
            return cmd_manifest(a.out)
        if a.cmd == "index":
            need("out")
            return cmd_index(a.out, a.index)
        idx = Index.load(a.index, a.base)
        if a.cmd == "gate":
            return cmd_gate(idx, a.report_only, a.report or AUDIT / "gate_report.json", today_date(), a.cache)
        need("out")
        if a.cmd == "repin":
            return cmd_repin(idx, a.out, a.cache, a.accept_new)
        if a.cmd == "freeze":
            need("store")
            return cmd_freeze(idx, a.store, a.out)
        if a.cmd == "build":
            return cmd_build(idx, a.out, a.cache, a.report, today_date(), a.discard_journal)
        return cmd_verify(idx, a.out, a.manifest, a.report)
    except ConfigError as e:
        print(f"CONFIG ERROR: {e}", file=sys.stderr)
        return EXIT_CONFIG
    except Refused as e:
        print(f"REFUSED: {e}", file=sys.stderr)
        return EXIT_REFUSED
    except Exception:
        traceback.print_exc()
        return EXIT_INTERNAL


if __name__ == "__main__":
    sys.exit(main(sys.argv))
