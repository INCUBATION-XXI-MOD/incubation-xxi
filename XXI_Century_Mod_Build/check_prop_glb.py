#!/usr/bin/env python
"""Sprint 177 (moved next to the sync tool in sprint 179, qa/sprint177/check_prop_glb.py is a wrapper): stdlib check of a prop GLB against the limits the engine loader (game/xxi_hd_props.gd) enforces.

    python check_prop_glb.py FILE.glb [--kind hero|plant] [--yaw N] [--open x,z ...] [--json]

Prints one line per measurement and `VERDICT legal|REFUSED: reasons`. The numbers are the loader's: drawn triangles (a mesh
used by two nodes counts twice; nodes named "Scale guide" are skipped), embedded images (count, long side), material alpha
modes and extensions, vertex colour, skins, animations, cameras, lights, Draco, external uri. `--open` takes enterable cell
centres (Godot x,z in metres) and the world AABB of the file placed at the origin with `--yaw` (engine units, 4096 a turn)
is tested against their +-0.65 m squares. Presentation tooling only; reads the file, writes nothing.
"""
import json
import math
import struct
import sys

LIMITS = {"hero": 25000, "plant": 4000}
MAX_IMAGES = 8
MAX_SIDE = 1024
CELL_CLEAR = 0.65
CELL_SLACK = 0.001
REFUSED_EXT = {"KHR_draco_mesh_compression", "KHR_materials_transmission", "KHR_materials_volume",
               "KHR_materials_clearcoat", "KHR_materials_sheen", "KHR_materials_iridescence", "KHR_materials_ior",
               "KHR_lights_punctual"}
SKIP_NAME = "Scale guide"


def read_glb(path):
    with open(path, "rb") as f:
        data = f.read()
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2:
        raise ValueError("not a glTF 2 binary")
    off = 12
    js = None
    bins = b""
    while off + 8 <= len(data):
        clen, ctype = struct.unpack_from("<I4s", data, off)
        chunk = data[off + 8: off + 8 + clen]
        if ctype == b"JSON":
            js = json.loads(chunk.decode("utf-8"))
        elif ctype == b"BIN\x00":
            bins = chunk
        off += 8 + clen
    if js is None:
        raise ValueError("no JSON chunk")
    return js, bins


def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def node_matrix(n):
    if "matrix" in n:
        m = n["matrix"]
        return [[m[c * 4 + r] for c in range(4)] for r in range(4)]
    t = n.get("translation", [0, 0, 0])
    q = n.get("rotation", [0, 0, 0, 1])
    s = n.get("scale", [1, 1, 1])
    x, y, z, w = q
    r = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    return [[r[0][0] * s[0], r[0][1] * s[1], r[0][2] * s[2], t[0]],
            [r[1][0] * s[0], r[1][1] * s[1], r[1][2] * s[2], t[1]],
            [r[2][0] * s[0], r[2][1] * s[1], r[2][2] * s[2], t[2]],
            [0, 0, 0, 1]]


def png_size(js, bins, image):
    """(w, h) of an embedded PNG or JPEG, or None when the image is not one of those embedded in the binary chunk."""
    if "bufferView" not in image or "uri" in image:
        return None
    bv = js["bufferViews"][image["bufferView"]]
    start = bv.get("byteOffset", 0)
    blob = bins[start:start + bv["byteLength"]]
    if blob[1:4] == b"PNG":
        return struct.unpack(">II", blob[16:24])
    if blob[:2] == bytes([0xFF, 0xD8]):
        i = 2
        while i + 9 < len(blob):
            if blob[i] != 0xFF:
                i += 1
                continue
            mk = blob[i + 1]
            if mk == 0xFF or mk == 0x01 or 0xD0 <= mk <= 0xD8:
                i += 1 if mk == 0xFF else 2
                continue
            if 0xC0 <= mk <= 0xCF and mk not in (0xC4, 0xC8, 0xCC):
                h, w = struct.unpack(">HH", blob[i + 5:i + 9])
                return (w, h)
            i += 2 + struct.unpack(">H", blob[i + 2:i + 4])[0]
    return None


def inspect(path, kind="hero", yaw=0, open_cells=()):
    js, bins = read_glb(path)
    why = []
    out = {}
    ext = set(js.get("extensionsUsed", [])) | set(js.get("extensionsRequired", []))
    bad_ext = sorted(ext & REFUSED_EXT)
    if bad_ext:
        why.append("extensions " + ",".join(bad_ext))
    for key in ("skins", "animations", "cameras"):
        if js.get(key):
            why.append("%s present (%d)" % (key, len(js[key])))
    for b in js.get("buffers", []):
        if "uri" in b:
            why.append("a buffer with an external uri")
    images = js.get("images", [])
    out["images"] = len(images)
    if len(images) > MAX_IMAGES:
        why.append("%d images (max %d)" % (len(images), MAX_IMAGES))
    longest = 0
    for im in images:
        sz = png_size(js, bins, im)
        if sz is None:
            why.append("an image that is not an embedded PNG or JPEG")
        else:
            longest = max(longest, max(sz))
    out["image_long_side"] = longest
    if longest > MAX_SIDE:
        why.append("image long side %d (max %d)" % (longest, MAX_SIDE))
    alphas = {}
    for m in js.get("materials", []):
        a = m.get("alphaMode", "OPAQUE")
        alphas[a] = alphas.get(a, 0) + 1
        if a == "BLEND":
            why.append("material %s is BLEND" % m.get("name", "?"))
    out["alpha_modes"] = alphas
    accs = js.get("accessors", [])
    meshes = js.get("meshes", [])
    nodes = js.get("nodes", [])
    scene = js.get("scenes", [{"nodes": list(range(len(nodes)))}])[js.get("scene", 0)]
    tris = 0
    lo = [1e9, 1e9, 1e9]
    hi = [-1e9, -1e9, -1e9]
    ident = [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]
    colour = False
    skipped = 0
    stack = [(i, ident) for i in scene.get("nodes", [])]
    while stack:
        i, parent = stack.pop()
        n = nodes[i]
        if SKIP_NAME in n.get("name", ""):
            skipped += 1
            continue
        m = mat_mul(parent, node_matrix(n))
        for c in n.get("children", []):
            stack.append((c, m))
        if "skin" in n:
            why.append("node %s has a skin" % n.get("name", i))
        if "mesh" not in n:
            continue
        for prim in meshes[n["mesh"]]["primitives"]:
            if prim.get("mode", 4) != 4:
                why.append("non-triangle primitive in mesh %s" % meshes[n["mesh"]].get("name", "?"))
                continue
            at = prim["attributes"]
            if "COLOR_0" in at:
                colour = True
            tris += (accs[prim["indices"]]["count"] if "indices" in prim else accs[at["POSITION"]]["count"]) // 3
            pa = accs[at["POSITION"]]
            if "min" in pa and "max" in pa:
                for cx in (pa["min"][0], pa["max"][0]):
                    for cy in (pa["min"][1], pa["max"][1]):
                        for cz in (pa["min"][2], pa["max"][2]):
                            wx = [sum(m[r][k] * v for k, v in enumerate((cx, cy, cz))) + m[r][3] for r in range(3)]
                            for k in range(3):
                                lo[k] = min(lo[k], wx[k])
                                hi[k] = max(hi[k], wx[k])
    out["triangles"] = tris
    out["skipped_scale_guides"] = skipped
    if colour:
        why.append("vertex colour (COLOR_0)")
    if tris > LIMITS[kind]:
        why.append("%d triangles (max %d for %s)" % (tris, LIMITS[kind], kind))
    if hi[0] >= lo[0]:
        a = -yaw / 4096.0 * 2 * math.pi
        c, s = math.cos(a), math.sin(a)
        xs, zs = [], []
        for x in (lo[0], hi[0]):
            for z in (lo[2], hi[2]):
                xs.append(c * x + s * z)
                zs.append(-s * x + c * z)
        box = (min(xs), min(zs), max(xs), max(zs))
        out["aabb_xz_after_yaw"] = [round(v, 3) for v in box]
        out["aabb_y"] = [round(lo[1], 3), round(hi[1], 3)]
        for (cx, cz) in open_cells:
            if (box[0] + CELL_SLACK < cx + CELL_CLEAR and cx - CELL_CLEAR + CELL_SLACK < box[2]
                    and box[1] + CELL_SLACK < cz + CELL_CLEAR and cz - CELL_CLEAR + CELL_SLACK < box[3]):
                why.append("AABB reaches the open cell at (%g, %g)" % (cx, cz))
                break
    return out, why


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    path = argv[1]
    kind, yaw, cells, as_json = "hero", 0, [], False
    i = 2
    while i < len(argv):
        if argv[i] == "--kind":
            kind = argv[i + 1]; i += 2
        elif argv[i] == "--yaw":
            yaw = int(argv[i + 1]); i += 2
        elif argv[i] == "--open":
            x, z = argv[i + 1].split(","); cells.append((float(x), float(z))); i += 2
        elif argv[i] == "--json":
            as_json = True; i += 1
        else:
            print("unknown argument", argv[i]); return 2
    out, why = inspect(path, kind, yaw, cells)
    if as_json:
        print(json.dumps({"measure": out, "refused": why}))
    else:
        for k, v in out.items():
            print("%s: %s" % (k, v))
        print("VERDICT " + ("legal" if not why else "REFUSED: " + "; ".join(why)))
    return 0 if not why else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
