#!/usr/bin/env python
"""Sprint 179: propose (and check) HD prop placements for a mission, only on safe cells.

    python xxi_props_place.py _C_168 --use ruin_proof/ruin_assembled.glb:1 --use plants_proof/fern.glb:6:plant \
        --props-root XXI_Century_Mod_Build/xxi_props_src --out placements_kit.json
    python xxi_props_place.py --check placements_kit.json --props-root XXI_Century_Mod_Build/xxi_props_src
    python xxi_props_place.py --selftest

A row is `{"file", "cell", "yaw", "casts", "kind"}` of schema `xxi.hd_props/1` (qa/sprint177/PACK_HOWTO.md A3). The
level comes from the remake cache (`godot/data/cache/missions/<m>/map.json`, `script.json`, `tables/balance.json`, which the
parsers in IncubationRemake-master/tools wrote), the same field types and `ctrlmap` delay (255 = blocked) the game reads.

A cell may hold a prop only when ALL of these hold:
  * it is blocked (ctrlmap delay 255) and of an allowed field type (default Wall 2, Enormous Obs 7);
  * its height is 0..MAX_HEIGHT engine units (1600 = 1 m): a floor cell, not a wall top that would hide the prop;
  * it is not a unit start (`units`, `start_index`), a trigger (`action_point`), an object cell (`special_objects`), nor a cell any script command names (doors, bridges, elevators, barriers, unit inserts, height or field
    changes, areas), and none of those but an object cell lies within --keep-clear cells (Chebyshev) of it;
  * every walkable cell is at least --gap cells away (Chebyshev) and one is at most --near away (props are seen from play);
  * the GLB's footprint at the row's yaw stays out of the +-0.65 m square of every walkable cell and of every marked cell
    (the engine's own test, game/xxi_props.gd rect_blocks) and clear of the props placed before it;
  * drawn triangles stay within the kind's limit and the mission's 40 000.
The choice is deterministic: a seeded shuffle of the candidates per mission. Reads files only; writes the --out file.
"""
import argparse
import json
import math
import random
import re
import struct
import sys
import tempfile
from pathlib import Path

BUILD = Path(__file__).resolve().parent
REPO = BUILD.parent / "IncubationRemake-master"
CACHE = REPO / "godot" / "data" / "cache"
PROPS_SRC = BUILD / "xxi_props_src"
sys.path.insert(0, str(BUILD))
import check_prop_glb  # noqa: E402  the engine's limits (XXI_Century_Mod_Build/check_prop_glb.py), one source of truth

SCHEMA = "xxi.hd_props/1"
IMPASSABLE = 255
MAX_HEIGHT = 1600            # engine units; 1600 = 1 m
ALLOWED_TYPES = (2, 7)       # Wall, Enormous Obs
MAX_TRIS_MISSION = 40000
CELL_UNITS = 3200            # engine units per map cell (WorldSpace.WORLD_UNITS_PER_FIELD)
MAX_ON_OBJECT_Y = 10.0       # metres: an on_object row lifts or sinks its prop by y; a typo must not put it in the sky (the loader uses the same bound)
CELL_CLEAR = 0.65
CELL_SLACK = 0.001
MARGIN = 0.5                 # metres kept between two placed props' footprints
YAWS = (0, 1024, 2048, 3072)
KINDS = ("hero", "plant")
ROW_KEYS = ("file", "cell", "pos", "y", "overhead", "yaw", "casts", "kind", "on_object", "hide_original")
BORDER_REACH = 60.0          # metres a free (pos) prop's body may stand from the grid rectangle (game/xxi_hd_props.gd MAX_BORDER_REACH)
OVERHEAD_FLOOR = 3.5         # an overhead row is tested only where the body starts below this world height (xxi_hd_props.gd OVERHEAD_FLOOR)
OVERHANG = 2.5               # policy: how far into the hall (metres, from the outermost cells' inner squares) a wall piece may reach
# Script commands and conditions whose literal numbers name map cells (an over-marked cell only costs a candidate).
CELL_COMMANDS = {
    "Barrier", "Bridge", "CrushWall", "Elevator", "FireCircle", "FixedStatue", "FootBridge", "FootBridge2", "GetActPt",
    "GetCtrlMapType", "GetHeight", "GetUnitsInArea", "GroundUnit", "InsertUnit", "InsertUnitWithGroup", "MovePosition",
    "MoveTarget", "OpenDoor", "OpenFrontDoor", "OpenPlantTube", "OpenTube", "Platform", "RoofUnit", "SetActPt",
    "SetCtrlMapType", "SetGroundFire", "SetHeight", "Statue2", "FallingSpores", "ParaBombs", "RotatingCamera", "Spores",
    "GrowingLand", "GroupOnField", "NoUnitOnField", "UnitOnField"}
# the commands of CELL_COMMANDS that move, turn, free or add a special object, or change a cell's height or type: a variable
# among their arguments may name a cell at run time, so a mission that does it has no object that is surely static
OBJECT_COMMANDS = {"Barrier", "Bridge", "CrushWall", "Elevator", "FixedStatue", "FootBridge", "FootBridge2", "OpenDoor",
                   "OpenFrontDoor", "OpenPlantTube", "OpenTube", "Platform", "Statue2", "SetHeight", "SetCtrlMapType",
                   "GrowingLand", "RotatingCamera", "SetActPt", "SetGroundFire"}


class Level:
    """One mission's grid: what a prop must keep clear of."""

    def __init__(self, mission, width, height, field_type, heights, delay_of, marked, world_set="", refs=None, objects=None,
                 dynamic=False):
        self.mission, self.width, self.height = mission, width, height
        self.field_type, self.heights = field_type, heights
        self.world_set = world_set
        self.delay_of = delay_of            # field type -> delay (255 blocked)
        self.marked = marked                # (x, y) -> why
        # sprint 188: what `marked` hides. `refs` = every unit, start, trigger and script reference (an "object" mark never
        # masks one); `objects` = origin cell -> [{"proto", "cells": [(x, y)], "animated": bool}] of the special objects
        # the engine keys by that cell (Scenery._cell_of); `dynamic` = a script command names cells through a variable.
        self.refs = refs if refs is not None else {}
        self.objects = objects if objects is not None else {}
        self.dynamic = dynamic
        self.walkable = {(i % width, i // width) for i in range(width * height) if self.delay(field_type[i]) != IMPASSABLE}

    def delay(self, ft):
        return self.delay_of.get(ft, 0)     # an unknown type counts as walkable: the safe side

    def idx(self, x, y):
        return y * self.width + x

    def inside(self, x, y):
        return 0 <= x < self.width and 0 <= y < self.height

    def blocked_centres(self, own=()):
        """Godot (x, z) metres of every cell a prop's body must stay clear of (`own` cells, an on_object row's, excepted)."""
        pts = {(2.0 * x, -2.0 * y) for (x, y) in self.walkable | set(self.marked)}
        pts -= {(2.0 * x, -2.0 * y) for (x, y) in own}
        return sorted(pts)


MISSION_NAME = re.compile(r"^[A-Za-z0-9_]{1,32}$")


def load_level(mission, cache=CACHE):
    if not isinstance(mission, str) or not MISSION_NAME.match(mission):
        raise SystemExit(f"{mission!r} is not a mission name")
    cache = Path(cache)
    mp = cache / "missions" / mission / "map.json"
    if not mp.is_file():
        raise SystemExit(f"no map for mission {mission} under {cache / 'missions'}")
    m = json.loads(mp.read_text(encoding="utf-8"))
    bal = json.loads((cache / "tables" / "balance.json").read_text(encoding="utf-8"))
    delay_of = {int(r["type"]): int(r["delay"]) for r in bal["ctrlmap"]}
    w, h = int(m["width"]), int(m["height"])
    cells = m["cells"]
    marked, refs = {}, {}
    dynamic = False

    def mark(x, y, why, ref=True):
        if 0 <= x < w and 0 <= y < h:
            marked.setdefault((x, y), why)
            if ref:
                refs.setdefault((x, y), why)

    for u in m.get("units", []):
        mark(int(u["x"]), int(u["y"]), "unit")
    for i in range(w * h):
        if cells["start_index"][i] != -1:
            mark(i % w, i // w, "start")
        if cells["unit"][i] != -1:
            mark(i % w, i // w, "unit")
        if cells["action_point"][i] != 0:
            mark(i % w, i // w, "trigger")
    objects = {}
    world_set = (m.get("header") or {}).get("world_set", "")
    protos = {}
    gp = cache / "geometry" / ("%s.json" % world_set)
    if world_set and MISSION_NAME.match(world_set) and gp.is_file():
        protos = (json.loads(gp.read_text(encoding="utf-8")).get("prototypes") or {})
    for o in m.get("special_objects", []):
        for i in o.get("cells", []):
            mark(int(i) % w, int(i) // w, "object", ref=False)
        if isinstance(o.get("x"), int) and isinstance(o.get("y"), int) and o["x"] >= 0 and o["y"] >= 0:
            # the engine keys a special object by the cell its origin falls in (scenery.gd _cell_of: integer division)
            ox, oy = o["x"] // CELL_UNITS, o["y"] // CELL_UNITS
            proto = protos.get(o.get("prototype", ""))
            # an object whose prototype is unknown, or that has parts (a door leaf, a lever, a hatch), is treated as moving
            animated = proto is None or bool(proto.get("parts")) or bool(o.get("joints") and any(any(t) for t in o["joints"]))
            objects.setdefault((ox, oy), []).append({
                "proto": o.get("prototype", ""), "animated": animated, "yaw": o.get("yaw", 0),
                "cells": [(int(i) % w, int(i) // w) for i in o.get("cells", [])]})
    sp = cache / "missions" / mission / "script.json"
    if sp.is_file():
        for ins in json.loads(sp.read_text(encoding="utf-8")).get("instructions", []):
            if ins.get("name") not in CELL_COMMANDS:
                continue
            run = []                        # runs of literal numbers; a variable or a string ends one
            for a in list(ins.get("args", [])) + [{"kind": "end"}]:
                if a.get("kind") == "number":
                    run.append(int(a["value"]))
                    continue
                if a.get("kind") not in ("end", "string") and ins["name"] in OBJECT_COMMANDS:
                    dynamic = True          # a cell may be named at run time: no static object is safe to replace
                for j in range(len(run) - 1):
                    mark(run[j], run[j + 1], "script")
                if ins["name"] == "Platform" and len(run) >= 2:     # the deck carries the 3x3 block round its cell (setpiece_driver.platform_block)
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            mark(run[0] + dx, run[1] + dy, "script platform")
                if ins["name"] == "GetUnitsInArea" and len(run) >= 4:
                    x1, y1, x2, y2 = run[-4:]
                    for yy in range(max(0, min(y1, y2)), min(h - 1, max(y1, y2)) + 1):
                        for xx in range(max(0, min(x1, x2)), min(w - 1, max(x1, x2)) + 1):
                            mark(xx, yy, "script area")
                run = []
    return Level(mission, w, h, cells["field_type"], cells["height"], delay_of, marked, world_set, refs, objects, dynamic)


# --------------------------------------------------------------------------- the GLB footprint

_GLB = {}


def glb_facts(path, kind):
    """(triangles, (x0, z0, x1, z1) footprint at yaw 0, problems) of a prop file for its kind; cached."""
    key = (str(path), kind)
    if key not in _GLB:
        try:
            out, why = check_prop_glb.inspect(str(path), kind, 0, ())
        except (ValueError, KeyError, IndexError, TypeError, OSError, struct.error) as e:
            _GLB[key] = (0, None, ["unreadable GLB (%s)" % e])
            return _GLB[key]
        box = out.get("aabb_xz_after_yaw")
        _GLB[key] = (int(out.get("triangles", 0)), tuple(box) if box else None, [w for w in why])
    return _GLB[key]


def footprint(box, yaw):
    """The footprint turned by the engine yaw (4096 = a turn), as check_prop_glb does it."""
    a = -(yaw % 4096) / 4096.0 * 2 * math.pi
    c, s = math.cos(a), math.sin(a)
    xs, zs = [], []
    for x in (box[0], box[2]):
        for z in (box[1], box[3]):
            xs.append(c * x + s * z)
            zs.append(-s * x + c * z)
    return (min(xs), min(zs), max(xs), max(zs))


def world_box(box, yaw, cell):
    f = footprint(box, yaw)
    ox, oz = 2.0 * cell[0], -2.0 * cell[1]
    return (f[0] + ox, f[1] + oz, f[2] + ox, f[3] + oz)


def world_box_at(box, yaw, x, z):
    """The footprint turned by `yaw` and put at Godot (x, z) metres (a border row's `pos`)."""
    f = footprint(box, yaw)
    return (f[0] + x, f[1] + z, f[2] + x, f[3] + z)


def grid_rect(level):
    """(x0, z0, x1, z1): the outer edges of the map's cells in Godot metres (game/xxi_hd_props.gd grid_rect)."""
    return (-1.0, -(2.0 * (level.height - 1) + 1.0), 2.0 * (level.width - 1) + 1.0, 1.0)


def inner_rect(level):
    """The rectangle spanned by the outermost cells' inner squares (+-CELL_CLEAR around their centres)."""
    return (-CELL_CLEAR, -(2.0 * (level.height - 1) + CELL_CLEAR), 2.0 * (level.width - 1) + CELL_CLEAR, CELL_CLEAR)


def reach_problem(level, body):
    """Why a free body (x0, z0, x1, z1) may not stand there, or "": within BORDER_REACH of the grid rectangle."""
    g = grid_rect(level)
    gap = math.hypot(max(g[0] - body[2], body[0] - g[2], 0.0), max(g[1] - body[3], body[1] - g[3], 0.0))
    if gap > BORDER_REACH:
        return "its body stands %.0f m from the grid (at most %.0f)" % (gap, BORDER_REACH)
    return ""


def policy_problem(level, low, full):
    """The dressing policy of a pos row (not the engine's rule): the part below OVERHEAD_FLOOR (`low`, None when nothing starts
    that low) stays outside the rectangle of the outermost cells' inner squares, i.e. in the wall strip or beyond; the whole body
    (`full`) reaches at most OVERHANG metres into the hall."""
    r = inner_rect(level)

    def meets(b, rect):
        return b[0] + CELL_SLACK < rect[2] and rect[0] + CELL_SLACK < b[2] and b[1] + CELL_SLACK < rect[3] and rect[1] + CELL_SLACK < b[3]

    if low is not None and meets(low, r):
        return "its low part (below %g m) reaches into the playfield" % OVERHEAD_FLOOR
    deep = (r[0] + OVERHANG, r[1] + OVERHANG, r[2] - OVERHANG, r[3] - OVERHANG)
    if deep[0] < deep[2] and deep[1] < deep[3] and meets(full, deep):
        return "it reaches more than %g m into the hall" % OVERHANG
    return ""


_TRIS = {}


def glb_triangles(path):
    """Every triangle of the file as three (x, y, z) in template space (node matrices applied); cached. stdlib only."""
    key = str(path)
    if key in _TRIS:
        return _TRIS[key]
    js, bins = check_prop_glb.read_glb(str(path))
    accs, views = js.get("accessors", []), js.get("bufferViews", [])
    meshes, nodes = js.get("meshes", []), js.get("nodes", [])
    scene = js.get("scenes", [{"nodes": list(range(len(nodes)))}])[js.get("scene", 0)]
    ident = [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]
    sizes = {5121: ("B", 1), 5123: ("H", 2), 5125: ("I", 4)}

    def read(acc, comp, n):
        a = accs[acc]
        v = views[a["bufferView"]]
        off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = v.get("byteStride", 0)
        if comp == 5126:
            step = stride or 12
            return [struct.unpack_from("<3f", bins, off + i * step) for i in range(a["count"])]
        f, size = sizes[a["componentType"]]
        return list(struct.unpack_from("<%d%s" % (a["count"], f), bins, off))

    out = []
    stack = [(i, ident) for i in scene.get("nodes", [])]
    while stack:
        i, parent = stack.pop()
        n = nodes[i]
        if check_prop_glb.SKIP_NAME in n.get("name", ""):
            continue
        m = check_prop_glb.mat_mul(parent, check_prop_glb.node_matrix(n))
        for c in n.get("children", []):
            stack.append((c, m))
        if "mesh" not in n:
            continue
        for prim in meshes[n["mesh"]]["primitives"]:
            if prim.get("mode", 4) != 4:
                continue
            at = prim["attributes"]
            pts = [tuple(sum(m[r][k] * v[k] for k in range(3)) + m[r][3] for r in range(3)) for v in read(at["POSITION"], 5126, 0)]
            idx = read(prim["indices"], accs[prim["indices"]]["componentType"], 0) if "indices" in prim else list(range(len(pts)))
            for t in range(0, len(idx) - 2, 3):
                out.append((pts[idx[t]], pts[idx[t + 1]], pts[idx[t + 2]]))
    _TRIS[key] = out
    return out


def low_box(path, yaw, x, y, z, floor=OVERHEAD_FLOOR):
    """(x0, z0, x1, z1) of the triangles that start below world height `floor` when the file stands at (x, y, z) turned by `yaw`
    (as the engine does it: xxi_hd_props.gd _low_corners), or None when none does."""
    a = -(yaw % 4096) / 4096.0 * 2 * math.pi
    c, s = math.cos(a), math.sin(a)
    xs, zs = [], []
    for tri in glb_triangles(path):
        if min(p[1] for p in tri) + y >= floor:
            continue
        for p in tri:
            xs.append(c * p[0] + s * p[2] + x)
            zs.append(-s * p[0] + c * p[2] + z)
    return (min(xs), min(zs), max(xs), max(zs)) if xs else None


def is_number(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) and abs(v) < 1e9


def reaches(box, centre):
    cx, cz = centre
    return (box[0] + CELL_SLACK < cx + CELL_CLEAR and cx - CELL_CLEAR + CELL_SLACK < box[2]
            and box[1] + CELL_SLACK < cz + CELL_CLEAR and cz - CELL_CLEAR + CELL_SLACK < box[3])


def overlap(a, b, margin=0.0):
    return a[0] < b[2] + margin and b[0] < a[2] + margin and a[1] < b[3] + margin and b[1] < a[3] + margin


# --------------------------------------------------------------------------- rules

def cell_problem(level, cell, max_height=MAX_HEIGHT, types=ALLOWED_TYPES, keep_clear=1):
    """Why a prop may not stand on `cell` (an empty string when it may), from the cell alone."""
    x, y = cell
    if not level.inside(x, y):
        return "outside the map"
    if (x, y) in level.walkable:
        return "a walkable cell"
    if (x, y) in level.marked:
        return "a %s cell" % level.marked[(x, y)]
    ft = level.field_type[level.idx(x, y)]
    if types and ft not in types:
        return "field type %d is not one of %s" % (ft, ",".join(map(str, types)))
    h = level.heights[level.idx(x, y)]
    if h < 0 or h > max_height:
        return "height %d is not a floor cell (0..%d)" % (h, max_height)
    for dy in range(-keep_clear, keep_clear + 1):
        for dx in range(-keep_clear, keep_clear + 1):
            why = level.marked.get((x + dx, y + dy))
            if why and why != "object":      # a wall piece is only the cell it stands on: a prop may stand beside it
                return "within %d of a %s cell" % (keep_clear, why)
    return ""


def hidden_cells(level, cell):
    """The footprint cells of the special objects the engine keys by `cell` (what hide_original takes off the picture)."""
    return sorted({c for o in level.objects.get(tuple(cell), []) for c in o["cells"]} | {tuple(cell)})


def object_problem(level, cell, hide=False, types=ALLOWED_TYPES):
    """Sprint 188, route C: why an `on_object` row may not stand on `cell` (the cell of a 1997 special object), "" when it may.
    With `hide` (hide_original) the objects the engine keys by this cell (their origin falls in it) are taken off the picture
    in XXI mode only, so each must be STATIC decor: not a prototype with parts (door leaf, lever, hatch, ...), and no cell of its
    footprint may be walkable, hold a unit, a start, a trigger or be named by a script command. Gameplay data stays untouched;
    when unsure, refuse. A mission whose script names cells through variables for an object-acting command is refused whole."""
    x, y = cell
    if not level.inside(x, y):
        return "outside the map"
    if level.dynamic:
        return "in a mission whose script names cells through variables (an object may move or vanish at run time)"
    if (x, y) in level.walkable:
        return "a walkable cell"
    if (x, y) in level.refs:
        return "a %s cell (it is played on or scripted)" % level.refs[(x, y)]
    if level.marked.get((x, y)) != "object":
        return "not a 1997 object cell (use a plain row)"
    ft = level.field_type[level.idx(x, y)]
    if types and ft not in types:
        return "field type %d is not one of %s" % (ft, ",".join(map(str, types)))
    if not hide:
        return ""
    objs = level.objects.get((x, y), [])
    if not objs:
        return "not the origin cell of any 1997 object (hide_original names the cell the object stands on)"
    for o in objs:
        if o["animated"]:
            return "the origin of %s, which has moving parts or an unknown model" % (o["proto"] or "an object")
        for c in o["cells"]:
            if c in level.walkable:
                return "the origin of %s, whose footprint holds the walkable cell %s" % (o["proto"], list(c))
            if c in level.refs:
                return "the origin of %s, whose footprint holds a %s cell %s" % (o["proto"], level.refs[c], list(c))
    return ""


def walk_distance(level, cell, limit):
    """Chebyshev distance to the nearest walkable cell, searched out to `limit` (limit + 1 when none)."""
    x, y = cell
    for d in range(1, limit + 1):
        for yy in range(y - d, y + d + 1):
            for xx in range(x - d, x + d + 1):
                if max(abs(xx - x), abs(yy - y)) == d and (xx, yy) in level.walkable:
                    return d
    return limit + 1


def check_rows(level, rows, props_root, max_height=MAX_HEIGHT, types=None, keep_clear=1, gap=1):
    """Problems of a mission's rows (each names its row), the way the proposer would refuse them. [] = all safe."""
    problems = []
    centres = level.blocked_centres()
    placed, tris_total, seen = [], 0, set()
    for i, row in enumerate(rows):
        label = "%s row %d (%s)" % (level.mission, i, row.get("file"))
        extra = sorted(set(row) - set(ROW_KEYS))
        if extra:
            problems.append("%s: unknown key(s) %s" % (label, ",".join(extra)))
        cell, yaw, kind = row.get("cell"), row.get("yaw", 0), row.get("kind", "hero")
        pos = row.get("pos")
        if pos is not None:                 # sprint 181: a border row stands outside the grid, at Godot (x, z) metres
            if "cell" in row:
                problems.append("%s: a row names a cell or a pos, not both" % label)
                continue
            if not isinstance(pos, list) or len(pos) != 2 or not all(is_number(v) for v in pos):
                problems.append("%s: pos is not [x, z] of numbers" % label)
                continue
            if "y" in row and not is_number(row["y"]):
                problems.append("%s: y is not a number" % label)
                continue
            if type(row.get("overhead", False)) is not bool:
                problems.append("%s: overhead must be true or false" % label)
                continue
            if "on_object" in row or "hide_original" in row:
                problems.append("%s: on_object and hide_original belong to a cell row" % label)
                continue
        elif "overhead" in row or ("y" in row and row.get("on_object") is not True):
            problems.append("%s: y and overhead belong to a pos row (y also to an on_object row)" % label)
            continue
        elif "y" in row and (not is_number(row["y"]) or abs(float(row["y"])) > MAX_ON_OBJECT_Y):
            problems.append("%s: y is not a number within +-%g m" % (label, MAX_ON_OBJECT_Y))
            continue
        elif (not isinstance(cell, list) or len(cell) != 2 or not all(type(v) is int for v in cell)):
            problems.append("%s: cell is not [x, y] of integers" % label)
            continue
        if type(yaw) is not int or kind not in KINDS or type(row.get("casts", False)) is not bool:
            problems.append("%s: yaw must be an integer, casts true/false, kind hero or plant" % label)
            continue
        on_object, hide = row.get("on_object", False), row.get("hide_original", False)
        if type(on_object) is not bool or type(hide) is not bool or (hide and not on_object):
            problems.append("%s: on_object and hide_original must be true or false, hide_original only with on_object" % label)
            continue
        own = ()
        if pos is None:
            cell = tuple(cell)
            if cell in seen:
                problems.append("%s: cell %s already holds a prop" % (label, list(cell)))
            seen.add(cell)
            if on_object:                   # sprint 188: stands on (or replaces) a 1997 object; only static decor is allowed
                why = object_problem(level, cell, hide, types if types is not None else ALLOWED_TYPES)
                own = tuple(hidden_cells(level, cell)) if hide else (cell,)
            else:
                why = cell_problem(level, cell, max_height, types if types is not None else ALLOWED_TYPES, keep_clear)
            if why:
                problems.append("%s: cell %s is %s" % (label, list(cell), why))
                continue
            if gap > 1 and walk_distance(level, cell, gap - 1) < gap:
                problems.append("%s: cell %s is closer than %d to a walkable cell" % (label, list(cell), gap))
                continue
        name = row.get("file")
        parts = name.split("/") if isinstance(name, str) else [""]
        if (not isinstance(name, str) or not name.lower().endswith(".glb") or "\\" in name or ":" in name
                or name.startswith("/") or ".." in parts or "" in parts):
            problems.append("%s: file must be a relative .glb path inside the props folder" % label)
            continue
        path = Path(props_root) / name
        if not path.is_file():
            problems.append("%s: file not found under %s" % (label, props_root))
            continue
        tris, box, bad = glb_facts(path, kind)
        if bad:
            problems.append("%s: refused by the engine rules: %s" % (label, "; ".join(bad)))
            continue
        if box is None:
            problems.append("%s: the file has no measurable footprint" % label)
            continue
        if pos is None:
            wb = world_box(box, yaw, cell)
        else:
            px, pz, py = float(pos[0]), float(pos[1]), float(row.get("y", 0.0))
            wb = world_box_at(box, yaw, px, pz)
            lb = low_box(path, yaw, px, py, pz) if row.get("overhead", False) else wb
            for why in (reach_problem(level, wb), policy_problem(level, lb if lb is not None else None, wb)):
                if why:
                    problems.append("%s: %s" % (label, why))
        row_centres = level.blocked_centres(own) if own else centres
        hit = next((c for c in row_centres if reaches(wb if pos is None else (lb if lb is not None else (1e9, 1e9, 1e9 + 1, 1e9 + 1)), c)), None)
        if hit:
            problems.append("%s: its body reaches the cell at (%g, %g) m" % (label, hit[0], hit[1]))
        ys = (-1e9, 1e9)                    # a prop only touches what shares its heights (a cell prop stands at 0, on its cell's floor)
        try:
            tr = glb_triangles(path)
        except (ValueError, KeyError, IndexError, TypeError, OSError, struct.error):
            tr = []                         # an unreadable layout: the file's own facts above already judged it; heights stay unbounded
        if tr:
            base = py if pos is not None else 0.0
            if pos is None and on_object:   # an on_object row stands at its cell's height plus its own y offset
                base = level.heights[level.idx(cell[0], cell[1])] / 1600.0 + float(row.get("y", 0.0))
            ys = (min(p[1] for t in tr for p in t) + base, max(p[1] for t in tr for p in t) + base)
        for oi, (other, oy, opos) in enumerate(placed):
            # two border rows, or two on_object rows (a wall run and its end pieces stand edge to edge), may touch
            if overlap(wb, other, 0.0 if (pos is not None and opos is True) or (on_object and opos == 'obj') else MARGIN) and ys[0] < oy[1] and oy[0] < ys[1]:
                problems.append("%s: its footprint touches another prop (row %d)" % (label, oi))
                break
        placed.append((wb, ys, True if pos is not None else ('obj' if on_object else False)))
        tris_total += tris
    if tris_total > MAX_TRIS_MISSION:
        problems.append("%s: %d triangles for all props (max %d)" % (level.mission, tris_total, MAX_TRIS_MISSION))
    return problems


def propose(level, uses, props_root, seed=1, gap=1, near=8, spacing=3, max_height=MAX_HEIGHT, types=ALLOWED_TYPES,
            keep_clear=1):
    """Rows for `uses` = [(file, count, kind)]; never more than fit. Deterministic for (mission, seed, arguments)."""
    centres = level.blocked_centres()
    cands = []
    for y in range(level.height):
        for x in range(level.width):
            if cell_problem(level, (x, y), max_height, types, keep_clear):
                continue
            d = walk_distance(level, (x, y), near)
            if gap <= d <= near:
                cands.append((x, y))
    rng = random.Random("%s|%s|%d" % ("xxi_props_place", level.mission, seed))
    rows, boxes, taken, tris_total = [], [], [], 0
    for file, count, kind in uses:
        path = Path(props_root) / file
        tris, box, bad = glb_facts(path, kind)
        if bad or box is None:
            raise SystemExit("%s is not a legal %s prop: %s" % (file, kind, "; ".join(bad) or "no footprint"))
        order = list(cands)
        rng.shuffle(order)
        made = 0
        for cell in order:
            if made >= count or tris_total + tris > MAX_TRIS_MISSION:
                break
            if any(max(abs(cell[0] - t[0]), abs(cell[1] - t[1])) < spacing for t in taken):
                continue
            yaws = list(YAWS)
            rng.shuffle(yaws)
            for yaw in yaws:
                wb = world_box(box, yaw, cell)
                if any(reaches(wb, c) for c in centres) or any(overlap(wb, o, MARGIN) for o in boxes):
                    continue
                rows.append({"file": file, "cell": [cell[0], cell[1]], "yaw": yaw, "casts": False, "kind": kind})
                boxes.append(wb)
                taken.append(cell)
                tris_total += tris
                made += 1
                break
    rows.sort(key=lambda r: (r["cell"][1], r["cell"][0]))
    return rows


def dumps_placements(doc):
    """The xxi.hd_props/1 text, one row per line, missions in name order: stable bytes for a diff."""
    out = []
    for mission in sorted(doc["missions"]):
        rows = ",\n".join("  " + json.dumps(r, separators=(",", ":")) for r in doc["missions"][mission])
        out.append(" %s:[\n%s\n ]" % (json.dumps(mission), rows))
    return '{"schema":%s,"missions":{\n%s\n}}\n' % (json.dumps(doc["schema"]), ",\n".join(out))


# --------------------------------------------------------------------------- selftest

def make_test_glb(path, half=0.3, top=1.0):
    """A one-triangle legal GLB whose footprint is +-`half` m and top `top` m (selftest and the sync selftest)."""
    import struct
    pos = struct.pack("<9f", -half, 0, -half, half, 0, -half, 0, top, half)
    js = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "t"}],
          "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}],
          "accessors": [{"bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3",
                         "min": [-half, 0, -half], "max": [half, top, half]}],
          "bufferViews": [{"buffer": 0, "byteLength": len(pos)}], "buffers": [{"byteLength": len(pos)}]}
    j = json.dumps(js).encode()
    j += b" " * (-len(j) % 4)
    b = pos + b"\0" * (-len(pos) % 4)
    Path(path).write_bytes(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(j) + 8 + len(b))
                           + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(b), b"BIN\0") + b)


def make_test_glb2(path):
    """A legal GLB of a post (x, z +-0.1, y 0..3) and a slab 5.9..6.1 m up reaching x -0.1..2.4 (an overhead piece)."""
    pos = [(-0.1, 0, -0.1), (0.1, 0, -0.1), (0.1, 3, -0.1), (-0.1, 3, -0.1), (-0.1, 5.9, -0.1), (2.4, 5.9, -0.1), (2.4, 6.1, -0.1), (-0.1, 6.1, -0.1)]
    idx = [0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7]
    b = b"".join(struct.pack("<3f", *p) for p in pos) + b"".join(struct.pack("<H", i) for i in idx)
    js = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0}],
          "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}],
          "accessors": [{"bufferView": 0, "componentType": 5126, "count": 8, "type": "VEC3", "min": [-0.1, 0, -0.1], "max": [2.4, 6.1, -0.1]},
                        {"bufferView": 1, "componentType": 5123, "count": 12, "type": "SCALAR"}],
          "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": 96}, {"buffer": 0, "byteOffset": 96, "byteLength": 24}],
          "buffers": [{"byteLength": len(b)}]}
    jb = json.dumps(js).encode()
    jb += b" " * (-len(jb) % 4)
    b += b"\0" * (-len(b) % 4)
    Path(path).write_bytes(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(jb) + 8 + len(b)) + struct.pack("<I4s", len(jb), b"JSON") + jb
                           + struct.pack("<I4s", len(b), b"BIN\0") + b)


def make_test_cache(root, mission="_T_001"):
    """A 14 x 14 map: walkable floor in the south west, a wall block in the north east with a door cell, a unit and a trigger."""
    w = h = 14
    ft, ht = [0] * (w * h), [0] * (w * h)
    for y in range(h):
        for x in range(w):
            if x + y >= 14:
                ft[y * w + x] = 2                # wall
    ht[13 * w + 13] = 40000                      # a wall top
    unit = [-1] * (w * h)
    start = [-1] * (w * h)
    ap = [0] * (w * h)
    ap[9 * w + 9] = 7                            # a trigger on a wall cell
    m = {"width": w, "height": h, "cells": {"field_type": ft, "height": ht, "unit": unit, "start_index": start,
                                            "action_point": ap},
         "units": [{"x": 2, "y": 2}],
         "special_objects": [{"cells": [10 * w + 10], "x": 10 * CELL_UNITS, "y": 10 * CELL_UNITS, "yaw": 1024, "prototype": "P1", "joints": [[0, 0, 0]]},
                             {"cells": [9 * w + 9], "x": 9 * CELL_UNITS, "y": 9 * CELL_UNITS, "yaw": 0, "prototype": "P1"},
                             {"cells": [12 * w + 10], "x": 10 * CELL_UNITS, "y": 12 * CELL_UNITS, "yaw": 0, "prototype": "P2"},
                             {"cells": [7 * w + 8, 7 * w + 6], "x": 8 * CELL_UNITS, "y": 7 * CELL_UNITS, "yaw": 0, "prototype": "P1"},
                             {"cells": [13 * w + 11], "x": 11 * CELL_UNITS, "y": 13 * CELL_UNITS, "yaw": 0, "prototype": "P1"}],
         "header": {"world_set": "T00"}}
    ins = [{"kind": "command", "name": "OpenDoor", "args": [{"kind": "number", "value": 11}, {"kind": "number", "value": 11}]},
           {"kind": "command", "name": "OpenDoor", "args": [{"kind": "var", "raw": "_A"}, {"kind": "number", "value": 12}]}]
    d = Path(root) / "missions" / mission
    d.mkdir(parents=True)
    (d / "map.json").write_text(json.dumps(m))
    (d / "script.json").write_text(json.dumps({"instructions": ins}))
    (Path(root) / "geometry").mkdir()
    (Path(root) / "geometry" / "T00.json").write_text(json.dumps({"prototypes": {"P1": {"bbox": {}}, "P2": {"parts": [{"anim": 6}]}}}))
    (Path(root) / "tables").mkdir()
    (Path(root) / "tables" / "balance.json").write_text(json.dumps({"ctrlmap": [
        {"type": 0, "delay": 0}, {"type": 1, "delay": 0}, {"type": 2, "delay": 255}]}))
    return mission


def selftest():
    with tempfile.TemporaryDirectory() as t:
        t = Path(t)
        cache = t / "cache"
        mission = make_test_cache(cache)
        root = t / "props"
        (root / "k").mkdir(parents=True)
        make_test_glb(root / "k" / "small.glb", 0.3, 1.0)
        make_test_glb(root / "k" / "wide.glb", 1.5, 2.0)
        lv = load_level(mission, cache)
        assert (3, 3) in lv.walkable and (13, 13) not in lv.walkable and (7, 7) not in lv.walkable
        assert lv.marked[(2, 2)] == "unit" and lv.marked[(9, 9)] == "trigger" and lv.marked[(10, 10)] == "object"
        assert lv.marked[(11, 11)] == "script" and (12, 12) not in lv.marked   # a variable ends the number run
        assert cell_problem(lv, (13, 13)).startswith("height")
        assert cell_problem(lv, (0, 0)) == "a walkable cell"
        assert cell_problem(lv, (9, 9)) == "a trigger cell" and cell_problem(lv, (8, 8)) == "within 1 of a trigger cell"
        uses = [("k/small.glb", 6, "plant"), ("k/wide.glb", 2, "hero")]
        a = propose(lv, uses, root, seed=5, gap=2, near=6)
        assert a == propose(lv, uses, root, seed=5, gap=2, near=6), "deterministic"
        assert a != propose(lv, uses, root, seed=6, gap=2, near=6), "the seed matters"
        assert a, "the test map holds safe cells"
        for r in a:
            c = tuple(r["cell"])
            assert not cell_problem(lv, c) and walk_distance(lv, c, 6) >= 2 and r["yaw"] in YAWS and not r["casts"]
        assert check_rows(lv, a, root) == [], check_rows(lv, a, root)
        doc = {"schema": SCHEMA, "missions": {mission: a}}
        assert json.loads(dumps_placements(doc)) == doc and dumps_placements(doc).count("\n") == len(a) + 4
        # the rules refuse: a walkable cell, a marked cell, a wall top, a wide prop beside a walkable cell, a double
        bad = [{"file": "k/small.glb", "cell": [0, 0], "yaw": 0},
               {"file": "k/small.glb", "cell": [9, 9], "yaw": 0},
               {"file": "k/small.glb", "cell": [13, 13], "yaw": 0},
               {"file": "k/wide.glb", "cell": [7, 7], "yaw": 0},
               {"file": "k/small.glb", "cell": [7, 7], "yaw": 0},
               {"file": "k/small.glb", "cell": [99, 1], "yaw": 0},
               {"file": "k/small.glb", "cell": [10, 4], "yaw": 0, "kind": "tree"},
               {"file": "k/small.glb", "cell": [10, 4], "yaw": 0, "wat": 1}]
        pr = check_rows(lv, bad, root)
        assert any("a walkable cell" in p for p in pr) and any("trigger" in p for p in pr), pr
        assert any("not a floor cell" in p for p in pr) and any("reaches" in p for p in pr), pr
        assert any("outside the map" in p for p in pr) and any("kind must" in p or "kind hero or plant" in p for p in pr), pr
        assert any("unknown key" in p for p in pr) and any("already holds" in p for p in pr), pr
        # rows with a hostile file name or a bool for a number are refused, never read
        pr2 = check_rows(lv, [{"file": "../x.glb", "cell": [10, 4]}, {"file": "k/source.json", "cell": [10, 4]},
                              {"file": "k/small.glb", "cell": [True, 4]}, {"file": "k/small.glb", "cell": [10, 4], "yaw": True}], root)
        assert len([p for p in pr2 if "relative .glb path" in p]) == 2 and len(pr2) == 5, pr2
        # sprint 188, route C: on_object / hide_original rows stand on a 1997 object cell; only static decor may be hidden
        assert lv.dynamic, "the test script moves an object through a variable: no object is surely static"
        assert any("through variables" in p for p in check_rows(lv, [{"file": "k/small.glb", "cell": [10, 10], "on_object": True, "hide_original": True}], root))
        lv.dynamic = False                           # the same map as a mission whose script is all literals
        assert lv.objects[(10, 10)][0]["yaw"] == 1024 and not lv.objects[(10, 10)][0]["animated"] and lv.objects[(10, 12)][0]["animated"]
        assert object_problem(lv, (10, 10), True) == "" and object_problem(lv, (10, 10)) == ""
        assert hidden_cells(lv, (10, 10)) == [(10, 10)] and hidden_cells(lv, (8, 7)) == [(6, 7), (8, 7)]
        assert "trigger" in object_problem(lv, (9, 9), True) and "moving parts" in object_problem(lv, (10, 12), True)
        assert "walkable cell" in object_problem(lv, (8, 7), True) and "script" in object_problem(lv, (11, 11), True)
        assert "not a 1997 object" in object_problem(lv, (12, 12)) and "walkable" in object_problem(lv, (0, 0))
        assert "origin" in object_problem(lv, (10, 11), True) or "not a 1997 object" in object_problem(lv, (10, 11), True)
        good = [{"file": "k/small.glb", "cell": [10, 10], "on_object": True, "hide_original": True, "y": -9.0, "yaw": 1024},
                {"file": "k/small.glb", "cell": [11, 13], "on_object": True}]
        assert check_rows(lv, good, root) == [], check_rows(lv, good, root)
        # the own cell may be reached, a neighbouring walkable one may not; flags must be booleans, hide needs on_object
        obj_bad = check_rows(lv, [{"file": "k/wide.glb", "cell": [10, 12], "on_object": True},
                                  {"file": "k/small.glb", "cell": [10, 10], "hide_original": True},
                                  {"file": "k/small.glb", "cell": [9, 9], "on_object": True, "hide_original": True},
                                  {"file": "k/small.glb", "cell": [10, 12], "on_object": True, "hide_original": True},
                                  {"file": "k/small.glb", "cell": [10, 4], "on_object": 1},
                                  {"file": "k/small.glb", "pos": [-3.0, -4.0], "on_object": True}], root)
        assert any("row 1" in p and "hide_original only with on_object" in p for p in obj_bad), obj_bad
        assert any("within +-10" in p for p in check_rows(lv, [{"file": "k/small.glb", "cell": [11, 13], "on_object": True, "y": 1e9}], root))
        assert any("row 2" in p and "trigger" in p for p in obj_bad) and any("row 3" in p and "moving parts" in p for p in obj_bad), obj_bad
        assert any("row 4" in p for p in obj_bad) and any("row 5" in p and "cell row" in p for p in obj_bad), obj_bad
        # two on_object pieces may stand edge to edge (a wall run and its end piece); two plain rows keep their margin
        assert not any("touches" in p for p in check_rows(lv, [{"file": "k/small.glb", "cell": [10, 10], "on_object": True}, {"file": "k/small.glb", "cell": [11, 13], "on_object": True}], root))
        # sprint 181, border rows: a pos outside the grid rectangle (touching allowed), at the row's own y
        gx0, gz0, gx1, gz1 = grid_rect(lv)
        assert (gx0, gx1, gz1) == (-1.0, 2.0 * lv.width - 1.0, 1.0) and gz0 == -(2.0 * lv.height - 1.0), (gx0, gz0, gx1, gz1)
        assert inner_rect(lv) == (-0.65, -(2.0 * lv.height - 2.0 + 0.65), 2.0 * lv.width - 2.0 + 0.65, 0.65)
        fine = [{"file": "k/small.glb", "pos": [-1.0, -4.0], "y": 0.4}, {"file": "k/small.glb", "pos": [gx1 + 3, -4.0]},
                {"file": "k/small.glb", "pos": [-1.3, -9.0]}, {"file": "k/wide.glb", "pos": [5.0, 3.0], "yaw": 1024},
                {"file": "k/small.glb", "pos": [5.0, gz0 - 2.0]}]
        assert check_rows(lv, fine, root) == [], check_rows(lv, fine, root)
        worse = [{"file": "k/small.glb", "pos": [-0.2, -4.0]}, {"file": "k/small.glb", "pos": [5.0, -4.0]},
                 {"file": "k/small.glb", "pos": [500.0, 0.0]}, {"file": "k/small.glb", "pos": [1.0], "yaw": 0},
                 {"file": "k/small.glb", "pos": [True, 1.0]}, {"file": "k/small.glb", "pos": [-3, -4], "cell": [1, 1]},
                 {"file": "k/small.glb", "pos": [-3, -4], "y": "up"}, {"file": "k/small.glb", "cell": [10, 4], "y": 1.0},
                 {"file": "k/small.glb", "pos": [-3.0, -4.0], "overhead": "yes"}, {"file": "k/small.glb", "pos": [-3.0, -7.0]}]
        pw = check_rows(lv, worse, root)
        assert len([p for p in pw if "playfield" in p]) == 2 and any("m from the grid" in p for p in pw), pw
        assert len([p for p in pw if "pos is not" in p]) == 2 and any("not both" in p for p in pw), pw
        assert any("y is not a number" in p for p in pw) and any("belong to a pos row" in p for p in pw), pw
        assert any("overhead must be" in p for p in pw), pw
        # an overhead row: the post (below 3.5 m) in the wall strip, the slab above it reaching 1.6 m into the hall
        make_test_glb2(root / "k" / "gantry.glb")
        g_ok = [{"file": "k/gantry.glb", "pos": [-1.0, -9.0], "overhead": True}]
        assert check_rows(lv, g_ok, root) == [], check_rows(lv, g_ok, root)
        g_bad = check_rows(lv, [{"file": "k/gantry.glb", "pos": [-1.0, -9.0]}, {"file": "k/gantry.glb", "pos": [3.0, -9.0], "overhead": True},
                                {"file": "k/gantry.glb", "pos": [-1.0, -14.0], "y": 4.0, "overhead": True}], root)
        assert any("row 0" in p for p in g_bad) and any("row 1" in p for p in g_bad) and not any("row 2" in p for p in g_bad), g_bad
        (root / "k" / "broken.glb").write_bytes(b"glTF\x02\x00\x00\x00")
        assert "unreadable" in "".join(check_rows(lv, [{"file": "k/broken.glb", "cell": [10, 4]}], root))
        # two rows may not share a cell; a mission name is not a path
        assert any("already holds" in p for p in check_rows(lv, [{"file": "k/small.glb", "cell": [10, 4]}] * 2, root))
        try:
            load_level("../x", cache)
            raise AssertionError("a path as mission name must refuse")
        except SystemExit:
            pass
        # a prop that fits no cell is simply left out; an unknown mission is a plain refusal
        assert propose(lv, [("k/wide.glb", 3, "hero")], root, seed=1, gap=2, near=2, spacing=9) is not None
        try:
            load_level("_T_999", cache)
            raise AssertionError("an unknown mission must refuse")
        except SystemExit:
            pass
    print("selftest: xxi_props_place OK")


# --------------------------------------------------------------------------- main

def parse_use(text):
    parts = text.split(":")
    if len(parts[0]) == 1:      # a drive letter: the path is not relative to --props-root
        raise SystemExit("--use takes a path relative to --props-root: %s" % text)
    file, count, kind = parts[0], int(parts[1]) if len(parts) > 1 else 1, parts[2] if len(parts) > 2 else "hero"
    if kind not in KINDS or count < 1:
        raise SystemExit("--use FILE[:COUNT[:hero|plant]]: %s" % text)
    return file, count, kind


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("missions", nargs="*", help="missions to place props on, e.g. _C_168")
    ap.add_argument("--use", action="append", default=[], help="FILE[:COUNT[:hero|plant]] relative to --props-root (repeatable)")
    ap.add_argument("--props-root", type=Path, default=PROPS_SRC)
    ap.add_argument("--cache", type=Path, default=CACHE)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--gap", type=int, default=1, help="least Chebyshev distance to a walkable cell (cells; 1 = the cell itself is blocked)")
    ap.add_argument("--near", type=int, default=8, help="a walkable cell lies within this many cells")
    ap.add_argument("--spacing", type=int, default=3, help="least Chebyshev distance between two props (cells)")
    ap.add_argument("--keep-clear", type=int, default=1, help="cells kept free around units, triggers, objects, script cells")
    ap.add_argument("--max-height", type=int, default=MAX_HEIGHT)
    ap.add_argument("--types", default=",".join(map(str, ALLOWED_TYPES)), help="allowed field types, comma list")
    ap.add_argument("--out", type=Path, help="write the rows here as an xxi.hd_props/1 file (default: print)")
    ap.add_argument("--check", type=Path, help="check the rows of this xxi.hd_props/1 file instead of proposing")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        selftest()
        return 0
    types = tuple(int(v) for v in a.types.split(",") if v)
    if a.check:
        doc = json.loads(a.check.read_text(encoding="utf-8"))
        bad = []
        for mission, rows in sorted(doc.get("missions", {}).items()):
            bad += check_rows(load_level(mission, a.cache), rows, a.props_root, a.max_height, types, a.keep_clear, a.gap)
        print("\n".join(bad) or "check: all rows safe")
        return 1 if bad else 0
    if not a.missions or not a.use:
        ap.error("give at least one mission and one --use (or --check / --selftest)")
    uses = [parse_use(u) for u in a.use]
    doc = {"schema": SCHEMA, "missions": {}}
    for mission in a.missions:
        lv = load_level(mission, a.cache)
        rows = propose(lv, uses, a.props_root, a.seed, a.gap, a.near, a.spacing, a.max_height, types, a.keep_clear)
        problems = check_rows(lv, rows, a.props_root, a.max_height, types, a.keep_clear, a.gap)
        if problems:
            raise SystemExit("internal: the proposal fails its own check:\n" + "\n".join(problems))
        doc["missions"][mission] = rows
        print("%s: %d row(s) proposed (%d requested)" % (mission, len(rows), sum(u[1] for u in uses)), file=sys.stderr)
    text = dumps_placements(doc).rstrip("\n")
    if a.out:
        a.out.write_text(text + "\n", encoding="utf-8", newline="\n")
        print("wrote", a.out)
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
