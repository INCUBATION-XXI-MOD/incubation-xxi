"""xxi_lightgen.py -- draft a mission's XXI light file by rule (sprint 24).

The XXI look (`--xxi-light`, presentation only) reads a per-mission light file, `xxi_lights/<mission>.json`
(`xxi.lights/1`, XxiLighting.read_light_file): practicals with fixtures, wet zones, cold fill lamps and wall
add-ons. Sprint 23 had one, made by hand for _C_141 over three sprints. This tool drafts one for any mission of
the world set from the game's own scene, so the look can spread without hand work:

  1. `probe`   runs the remake's scene probe (IncubationRemake-master/godot/xxi_lightgen_probe.gd) through
               qa/godot_bg.py -- the mission as the game builds it: enterable cells and their floors, doors,
               the deployed squad, the default game camera, the lamps XxiLighting finds in the level data, and
               horizontal rays from every enterable cell out through each side that borders a closed cell --
               and writes the facts (`xxi.lightfacts/1`) to xxi_lights/facts/<mission>.json, the draft's
               source record.
  2. `draft`   turns a facts file into xxi_lights/<mission>.json by the rule below. Deterministic: the same
               facts give the same bytes.
  3. `generate` = probe + draft.  `check FILE` validates a light file as the loader does.  `selftest`.

THE RULE (constants below; look values from the hand-made _C_141 file of sprints 19-23, then two critic rounds)
  * A WALL is a side of an enterable cell on the main floor (the map's, within FLOOR_SLACK) whose rays at 2.5,
    3.5 and 5 m over the cell's floor all hit one vertical face (normal within 0.2 of horizontal, facing back
    along the ray) 0.75-2.0 m from the cell's centre, at distances within 0.12 m of each other: a continuous
    wall at the cell's edge, not a crate (too low) or a girder (slanted, or not at every height). Its height is
    the highest higher ray (7, 10, 14 m) still meeting it. Surface roles come only from these rays.
  * PRACTICALS (2-4): walls with enterable floor beside their cell on both sides along the wall and nothing
    standing out there by more than SIDE_PROUD (no niche, no corner -- a lamp there floods the faces beside
    it); a default game camera (on any of the player's units) must have the lamp in view (VIEW_CONE) and see
    the wall squarely enough (VIS_MIN; relaxed when fewer than two pass); within UNIT_REACH m of the units'
    area (the player's units' cells and the landing cells). Scored by how squarely they are seen, how close
    they are to the units, a door within DOOR_NEAR and a found warm lamp the fixture would give a source to;
    taken best first, at least SPACING apart. Each is carried by a pillar (with a hazard plinth at its foot)
    where the camera sees the wall squarely (PILLAR_VIS), the wall is clear at its foot and goes up at least
    PILLAR_MIN_UP, and the pillar's and plinth's bodies keep out of every enterable cell's inner square
    (XxiProps.blocked_cell, ported exactly); else by a wall housing (the same clearance); else by its own
    bracket. Each has a wall wash and a wet zone at its foot, weaker where the zone reaches a unit's cell.
  * DOOR ZONES: a wet zone on the threshold of up to two doors near the units' area.
  * COLD FILL (0-4): unshadowed cold table lamps low in front of standing faces near the units' area that a
    camera sees and that the found lamps and the practicals leave dark (the black bays; the darkness by the
    shader's own pool and facing terms), at least FILL_SPACING apart.

A draft carries a `generated` note. `draft` never overwrites a light file without one (the hand-made _C_141.json is
safe), and a person who edits a draft and wants the edit kept deletes the note. Stdlib only.
"""
import argparse
import glob
import hashlib
import json
import math
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
GODOT_PROJECT = os.path.join(ROOT, 'IncubationRemake-master', 'godot')
LIGHTS_DIR = os.path.join(HERE, 'xxi_lights')
FACTS_DIR = os.path.join(LIGHTS_DIR, 'facts')
PROBE_SCRIPT = 'res://xxi_lightgen_probe.gd'

FACTS_SCHEMA = 'xxi.lightfacts/1'
LIGHTS_SCHEMA = 'xxi.lights/1'
RULE_VERSION = 1
GENERATED_KEY = 'generated'

# --- the rule's constants (metres; Godot axes: y up, a map cell (x, y) at (2x, floor, -2y)) ---
WALL_RAYS = (2.5, 3.5, 5.0)       # the ray heights (over the floor) that must all hit the wall
WALL_NEAR, WALL_FAR = 0.75, 2.0   # where the wall face may lie from the cell's centre
WALL_SPREAD = 0.12                # the rays' hits within this of each other
WALL_TILT = 0.2                   # the face's normal: y within this
WALL_FACING = 0.9                 # ... and facing back along the ray at least this much
FOOT_RAYS = (0.5, 1.5)            # a hit this low and nearer than the wall: something stands at its foot
FOOT_SLACK = 0.15
FLOOR_SLACK = 0.5                 # walls and the units' area only on cells within this of the main floor
VIEW_CONE = 45.0                  # a point is in a game camera's view within this many degrees of its axis
VIS_MIN = 0.25                    # the wall's normal against the way back to the camera (cosine)
VIS_RELAXED = 0.0                 # used when fewer than PRACTICALS_MIN walls pass VIS_MIN; the fills' floor
UNIT_REACH = 9.0                  # a practical's lamp at most this far from the units' area
UNIT_REACH_RELAXED = 14.0
DOOR_NEAR = 6.0
MOTIVATE_NEAR = 2.5               # a found warm lamp this close: the fixture gives it a source
SPACING = 4.0                     # between practicals
SIDE_PROUD = 0.4                  # beside a practical's cell, on both sides along the wall, enterable floor and no
                                  # wall standing out more than this in front of its own (no niche, no corner)
PRACTICALS_MIN, PRACTICALS_MAX = 2, 4
SCORE_MORE = 1.25                 # a third and a fourth practical only at this score or better
LAMP_HEIGHT_WALL = 3.2            # _C_141: a bracket or housing practical's centre over the floor
LAMP_HEIGHT_PILLAR = 3.5          # _C_141: a pillar practical's
WALL_OFFSET = 0.21                # XxiLighting.WALL_OFFSET: a lamp's centre off a bare wall
PRACTICAL_COLOUR = [1.0, 0.64, 0.33]
PRACTICAL_INTENSITY = {'pillar': 4.0, 'housing': 2.6, 'bracket': 2.4}
PRACTICAL_REACH = 4.5             # round 2 (critic): a tighter pool than _C_141's 5.5, so warm pools instead of
                                  # tinting a whole wall
PRACTICAL_SIZE = 0.09
WASH = {'pillar': {'gain': 4.6, 'reach': 3.2, 'width': 0.3},   # _C_141's on its dark slit wall
        'housing': {'gain': 3.0, 'reach': 2.6, 'width': 0.3},
        'bracket': {'gain': 3.0, 'reach': 2.6, 'width': 0.3}}
PILLAR_SIZE = (0.45, 14.5, 0.2)   # along, up (at most), out
PILLAR_GLASS = 0.1                # the carried lamp's glass this far in front of the pillar
PILLAR_TOP_SPARE = 1.0            # a pillar ends this far under the ceiling over its cell
PILLAR_MIN_UP = 6.0               # no pillar on a wall seen lower than this (or under a ceiling)
PILLAR_VIS = 0.6                  # a pillar only on a wall a camera sees this squarely: seen edge-on, close to the
                                  # camera, a 14 m pillar is a dark slab across the frame's edge
PLINTH_SIZE = (0.69, 0.5, 0.3)
HOUSING_SIZE = (0.5, 0.46, 0.26)  # round 2 (critic): _C_141's 0.7 x 0.62 x 0.3 hangs at 6.6 m; at 3.2 m by the
                                  # camera it was the largest, darkest object in the frame
HOUSING_DROP = 0.22               # the housing's foot this far under its lamp
ZONE_OFF_WALL = 1.05              # a practical's wet zone: its centre this far out from the wall face
ZONE_SIZE = (2.8, 2.2)            # along the wall, out from it
ZONE_STRENGTH, ZONE_SOFT = 0.7, 0.7   # round 2 (critic): softer and weaker than _C_141's 0.85 / 0.5
ZONE_STRENGTH_UNITS = 0.45        # a zone reaching into a units' area cell's inner square: weaker still, so the
                                  # selected unit and its marker keep their contrast
DOOR_ZONE_SIZE = (3.2, 2.0)
DOOR_ZONES_MAX = 2
DOOR_ZONE_REACH = 8.0
FILL_COLOUR = [0.4, 0.6, 1.0]
FILL_INTENSITY, FILL_REACH, FILL_SIZE = 0.4, 3.5, 0.5   # round 2 (critic: bays left black): _C_141's 0.3, 3.0
FILL_HEIGHT, FILL_OFF_WALL = 0.8, 0.6
FILL_DARK = 0.25                  # a fill only where the lamps leave less than this (the table's units)
FILL_SPACING = 3.0
FILL_MAX = 4
FILL_REACH_UNITS = 10.0
FILL_SEEN_HEIGHT = 1.5            # a bay counts when a camera sees its wall at this height
BAY_FAR = 3.0                     # round 2: a bay is any face the ray at FILL_SEEN_HEIGHT meets within this, turned
BAY_TILT, BAY_FACING = 0.6, 0.5   # back (|normal y| at most BAY_TILT, facing back at least BAY_FACING): a slanted
                                  # girder or a crate side as well as a wall

# --- the loader's limits (XxiLighting, XxiProps; kept equal by `selftest` and the Godot unit checks) ---
ZONE_LIMIT = 8
ZONE_SIZE_MAX = 40.0
ZONE_CENTRE_MAX = 400.0
PROPS_LIMIT = 24
CELL_CLEAR = 0.65
CELL_SLACK = 0.001
HOUSING_ABOVE, HOUSING_GAP, HOUSING_REACH = 2.0, 0.05, 0.5
CHEEK, HOOD_THICK = 0.05, 0.12
INTENSITY_MAX = 16.0
COLOUR_MAX = 4.0
COORD_MAX = 400.0
WASH_LIMITS = {'gain': (0.0, 8.0), 'reach': (0.2, 12.0), 'width': (0.05, 4.0)}
# Sprint 29: a lamp's optional `model` (XxiFixtures.MODELS: its fixture's model).
FIXTURE_MODELS = ('bulkhead', 'strip', 'tripod')
PROP_TYPES = ('pillar', 'pipe', 'plinth', 'housing')
PROP_KEYS = ('type', 'name', 'at', 'out', 'size', 'material', 'lamp', 'note')


def r3(value):
    """A number rounded for a stable JSON (no negative zero)."""
    out = round(float(value), 3)
    return 0.0 if out == 0.0 else out


def v3(values):
    return [r3(v) for v in values]


# ------------------------------------------------------------------------------------------------ facts

class Facts:
    """A probe facts file, indexed."""

    def __init__(self, data):
        if data.get('schema') != FACTS_SCHEMA:
            raise ValueError('not an %s file' % FACTS_SCHEMA)
        self.data = data
        self.mission = data['mission']
        self.cell = float(data['grid']['cell'])
        self.width, self.height = int(data['grid']['width']), int(data['grid']['height'])
        self.floor = float(data['floor_y'])
        self.cells = {}
        for c in data['cells']:
            self.cells[(c[0], c[1])] = {'x': c[0], 'y': c[1], 'centre': (c[2], c[4]), 'floor': c[3],
                                        'open': bool(c[5]), 'door': bool(c[6]), 'landing': bool(c[7]),
                                        'ceiling': c[8]}
        self.open_centres = [c['centre'] for c in (self.cells[k] for k in sorted(self.cells)) if c['open']]
        area = set((u[2], u[3]) for u in data['units'] if u[1] == 0)
        area |= set(k for k, c in self.cells.items() if c['landing'])
        self.area = sorted(k for k in area if k in self.cells and self.on_floor(self.cells[k]))
        self.area_centres = [self.cells[k]['centre'] for k in self.area if k in self.cells]
        self.doors = [self.cells[k] for k in sorted(self.cells) if self.cells[k]['door']]
        heading = [0.0, 0.0]
        for cam in data.get('cameras') or [data['camera']]:
            f = cam['forward']
            length = math.hypot(f[0], f[2])
            if length > 1e-6:
                heading[0] += f[0] / length
                heading[1] += f[2] / length
        length = math.hypot(heading[0], heading[1])
        self.heading = (heading[0] / length, heading[1] / length) if length > 1e-6 else (0.0, 1.0)
        self.cameras = [(c['at'], c['forward']) for c in (data.get('cameras') or [data['camera']])]
        self.lamps = data['lamps']

    def on_floor(self, cell):
        """Whether `cell` stands on the main floor (the map's, `floor_y`), not on a raised walkway."""
        return abs(cell['floor'] - self.floor) <= FLOOR_SLACK

    def seen(self, point, out):
        """How squarely the default game cameras see a wall point facing `out` (x, z): the best cosine between
        the wall's normal and the way back to a camera that has the point inside its VIEW_CONE; None when no
        camera has it in view."""
        best = None
        for at, forward in self.cameras:
            to = [point[i] - at[i] for i in range(3)]
            length = math.sqrt(sum(t * t for t in to))
            flen = math.sqrt(sum(f * f for f in forward))
            if length < 1e-6 or flen < 1e-6:
                continue
            if sum(to[i] * forward[i] for i in range(3)) / (length * flen) < math.cos(math.radians(VIEW_CONE)):
                continue
            back = math.hypot(to[0], to[2])
            facing = -(out[0] * to[0] + out[1] * to[2]) / back if back > 1e-6 else 0.0
            best = facing if best is None else max(best, facing)
        return best


def wall_sides(facts):
    """Every side that is a wall by the rule, sorted by cell and side."""
    walls = []
    for w in sorted(facts.data['walls'], key=lambda w: (w['cell'][1], w['cell'][0], w['dir'][0], w['dir'][1])):
        cell = facts.cells.get(tuple(w['cell']))
        if cell is None or not facts.on_floor(cell):
            continue
        ahead = (float(w['dir'][0]), -float(w['dir'][1]))
        hits = {round(h[0], 3): h for h in w['hits']}
        upper = [hits.get(h) for h in WALL_RAYS]
        if any(h is None or len(h) < 9 or h[1] < 0 for h in upper):
            continue
        dist = [h[1] for h in upper]
        if min(dist) < WALL_NEAR or max(dist) > WALL_FAR or max(dist) - min(dist) > WALL_SPREAD:
            continue
        normals = [(h[5], h[6], h[7]) for h in upper]
        if any(abs(n[1]) > WALL_TILT or -(n[0] * ahead[0] + n[2] * ahead[1]) < WALL_FACING for n in normals):
            continue
        face = sorted(dist)[1]
        cx, cz = cell['centre']
        out = (-ahead[0], -ahead[1])
        foot_clear = True
        for h in FOOT_RAYS:
            hit = hits.get(round(h, 3))
            if hit is not None and len(hit) >= 2 and 0 <= hit[1] < face - FOOT_SLACK:
                foot_clear = False
        # How high the wall goes on: the highest ray over WALL_RAYS that still meets the same face, rays in order.
        top = max(WALL_RAYS)
        for h in sorted(k for k in hits if k > max(WALL_RAYS)):
            hit = hits[h]
            if len(hit) < 9 or hit[1] < 0 or abs(hit[1] - face) > WALL_SPREAD:
                break
            top = h
        walls.append({'cell': tuple(w['cell']), 'dir': tuple(w['dir']), 'out': out, 'floor': cell['floor'],
                      'face': (cx + ahead[0] * face, cz + ahead[1] * face), 'foot_clear': foot_clear,
                      'ceiling': cell['ceiling'], 'top': top, 'page': upper[1][8]})
    return walls


def zone_meets_units(centre, size, facts):
    """Whether a wet zone (centre x, z; size x, z) reaches into the inner square of a units' area cell."""
    for cx, cz in facts.area_centres:
        if abs(centre[0] - cx) < size[0] / 2.0 + CELL_CLEAR and abs(centre[1] - cz) < size[1] / 2.0 + CELL_CLEAR:
            return True
    return False


def bay_faces(facts):
    """The faces a cold fill may light (round 2): what the ray at FILL_SEEN_HEIGHT from each main-floor cell meets
    within BAY_FAR, standing (|normal y| <= BAY_TILT) and turned back to the cell (>= BAY_FACING); sorted."""
    out = []
    for w in sorted(facts.data['walls'], key=lambda w: (w['cell'][1], w['cell'][0], w['dir'][0], w['dir'][1])):
        cell = facts.cells.get(tuple(w['cell']))
        if cell is None or not facts.on_floor(cell):
            continue
        hit = {round(h[0], 3): h for h in w['hits']}.get(round(FILL_SEEN_HEIGHT, 3))
        if hit is None or len(hit) < 9 or hit[1] < 0 or hit[1] > BAY_FAR:
            continue
        ahead = (float(w['dir'][0]), -float(w['dir'][1]))
        normal = (hit[5], hit[6], hit[7])
        flat = math.hypot(normal[0], normal[2])
        if abs(normal[1]) > BAY_TILT or flat < 1e-6 or -(normal[0] * ahead[0] + normal[2] * ahead[1]) < BAY_FACING:
            continue
        out.append({'cell': tuple(w['cell']), 'dir': tuple(w['dir']), 'floor': cell['floor'],
                    'face': (hit[2], hit[4]), 'out': (normal[0] / flat, normal[2] / flat)})
    return out


def dist_xz(a, b):
    return math.hypot(a[0] - b[0], a[1] - b[1])


def nearest(point, centres):
    return min((dist_xz(point, c) for c in centres), default=float('inf'))


def falloff(distance, reach):
    near = max(1.0 - distance / max(reach, 1e-3), 0.0)
    return near * near * (3.0 - 2.0 * near)


def warm(colour):
    return colour[0] > colour[2]


def lit_at(point, normal, lamps):
    """The light the table's pools lay at `point` (x, y, z) on a face whose normal is `normal` (x, z), as the scene
    shader's `xxi_lamp_light` draws it: the fall-off times its wrapped facing term (no specular, no real lights)."""
    total = 0.0
    for lamp in lamps:
        if lamp.get('signal') or lamp['intensity'] <= 0.0:
            continue
        at = lamp['at']
        to = [at[i] - point[i] for i in range(3)]
        dist = max(math.sqrt(sum(t * t for t in to)), 1e-3)
        d = math.hypot(to[0], to[2]) if lamp.get('pool') else dist
        facing = min(max(((normal[0] * to[0] + normal[1] * to[2]) / dist + 0.35) / 1.35, 0.0), 1.0)
        total += lamp['intensity'] * falloff(d, lamp['reach']) * facing
    return total


# ------------------------------------------------------------------------- the loader's checks, ported

def footprint(at, out, size):
    """XxiProps.footprint: the body's rectangle seen from above (low x, low z, high x, high z)."""
    along = (out[1], -out[0])  # UP x out = (out.z, 0, -out.x)
    xs, zs = [], []
    for a in (-0.5, 0.5):
        for d in (0.0, 1.0):
            xs.append(at[0] + along[0] * a * size[0] + out[0] * d * size[2])
            zs.append(at[2] + along[1] * a * size[0] + out[1] * d * size[2])
    return min(xs), min(zs), max(xs), max(zs)


def blocked_cell(at, out, size, open_centres):
    """XxiProps.blocked_cell: the index of the first enterable cell whose inner square the body reaches into."""
    lx, lz, hx, hz = footprint(at, out, size)
    for index, (cx, cz) in enumerate(open_centres):
        if lx + CELL_SLACK < cx + CELL_CLEAR and cx - CELL_CLEAR + CELL_SLACK < hx \
                and lz + CELL_SLACK < cz + CELL_CLEAR and cz - CELL_CLEAR + CELL_SLACK < hz:
            return index
    return -1


def local_of(prop, point):
    """`point` in the prop's frame: x along the wall (UP x out), y up, z out."""
    out = prop['out']
    along = (out[2], 0.0, -out[0])
    rel = [point[i] - prop['at'][i] for i in range(3)]
    return (rel[0] * along[0] + rel[2] * along[2], rel[1], rel[0] * out[0] + rel[2] * out[2])


def housing_problem(prop, lamp_at):
    """XxiProps.housing_problem: why the carried lamp cannot sit in the prop, or ''."""
    x, y, z = local_of(prop, lamp_at)
    size = prop['size']
    if prop['type'] == 'housing':
        if abs(x) > size[0] * 0.5 - CHEEK:
            return 'not between the cheeks'
        if y < 0.0 or y > size[1] - HOOD_THICK:
            return 'not under the hood'
        if z < HOUSING_GAP or z > size[2]:
            return 'not inside the housing'
        return ''
    if abs(x) > size[0] * 0.5:
        return 'not in front of the pillar'
    if y < HOUSING_ABOVE or y > size[1]:
        return 'too low or above the pillar'
    past = z - size[2]
    if past < HOUSING_GAP or past > HOUSING_REACH:
        return 'not in front of the pillar face'
    return ''


def _numbers(raw, count, low, high):
    if not isinstance(raw, list) or len(raw) != count:
        return None
    for v in raw:
        if isinstance(v, bool) or not isinstance(v, (int, float)) or math.isnan(v) or math.isinf(v) \
                or v < low or v > high:
            return None
    return [float(v) for v in raw]


def check_lights(doc, open_centres=None):
    """Every reason the remake's loader (XxiLighting.read_light_file, XxiProps, XxiLighting._place_props) would
    refuse something of `doc` or warn about it: [] for a file it takes whole."""
    problems = []
    if not isinstance(doc, dict) or doc.get('schema') != LIGHTS_SCHEMA:
        return ['not an %s file' % LIGHTS_SCHEMA]
    if GENERATED_KEY in doc and not isinstance(doc[GENERATED_KEY], str):
        problems.append('`generated` must be a string')
    lamps = doc.get('lamps', [])
    if not isinstance(lamps, list):
        return problems + ['`lamps` is not a list']
    names, fixture_names, lamp_at = set(), set(), {}
    for i, lamp in enumerate(lamps):
        tag = 'lamp %d' % i
        if not isinstance(lamp, dict):
            problems.append(tag + ': not an object')
            continue
        if _numbers(lamp.get('at'), 3, -COORD_MAX, COORD_MAX) is None:
            problems.append(tag + ': `at`')
        if _numbers(lamp.get('colour', [1.0, 0.66, 0.36]), 3, 0.0, COLOUR_MAX) is None:
            problems.append(tag + ': `colour`')
        before = len(problems)
        if 'name' in lamp:
            if not isinstance(lamp['name'], str):
                problems.append(tag + ': `name`')
            elif lamp['name'] in names:
                problems.append(tag + ': name used twice')
        if _numbers([lamp.get('intensity', 1.5)], 1, 0.0, INTENSITY_MAX) is None \
                or not lamp.get('intensity', 1.5) > 0:
            problems.append(tag + ': `intensity`')
        for key, default in (('reach', 6.0), ('size', 0.12)):
            v = lamp.get(key, default)
            if isinstance(v, bool) or not isinstance(v, (int, float)) or not v > 0:
                problems.append(tag + ': `%s`' % key)
        out = _numbers(lamp.get('out', [0.0, 0.0, 1.0]), 3, -1e6, 1e6)
        if out is None or math.sqrt(sum(o * o for o in out)) < 1e-6:
            problems.append(tag + ': `out`')
            out = [0.0, 0.0, 1.0]
        for key in ('fixture', 'shadow'):
            if key in lamp and not isinstance(lamp[key], bool):
                problems.append(tag + ': `%s`' % key)
        if 'wash' in lamp:
            wash = lamp['wash']
            if not isinstance(wash, dict) or set(wash) - set(WASH_LIMITS):
                problems.append(tag + ': `wash` keys')
            else:
                for key, (low, high) in WASH_LIMITS.items():
                    v = wash.get(key)
                    if isinstance(v, bool) or not isinstance(v, (int, float)) or not (low < v <= high if key == 'gain'
                                                                                      else low <= v <= high):
                        problems.append(tag + ': `wash.%s`' % key)
            norm = math.sqrt(sum(o * o for o in out))
            if abs(out[1] / norm) > 0.5:
                problems.append(tag + ': a wash needs a wall')
        if 'model' in lamp and lamp['model'] not in FIXTURE_MODELS:
            problems.append(tag + ': `model`')
        if len(problems) > before:
            continue  # refused: like the loader, it takes no name and carries nothing
        if isinstance(lamp.get('name'), str):
            names.add(lamp['name'])
        if lamp.get('fixture', True) is True and isinstance(lamp.get('name'), str):
            fixture_names.add(lamp['name'])
            lamp_at[lamp['name']] = lamp.get('at')
    zones = doc.get('wet_zones', [])
    if not isinstance(zones, list):
        problems.append('`wet_zones` is not a list')
        zones = []
    if len(zones) > ZONE_LIMIT:
        problems.append('more than %d wet zones' % ZONE_LIMIT)
    for i, zone in enumerate(zones):
        ok = isinstance(zone, dict) and _numbers(zone.get('at'), 2, -ZONE_CENTRE_MAX, ZONE_CENTRE_MAX) is not None
        size = _numbers(zone.get('size') if isinstance(zone, dict) else None, 2, 0.0, ZONE_SIZE_MAX)
        ok = ok and size is not None and size[0] > 0 and size[1] > 0
        for key in ('strength', 'soft'):
            v = zone.get(key, 0.5) if isinstance(zone, dict) else None
            ok = ok and not isinstance(v, bool) and isinstance(v, (int, float)) and 0 < v <= 1
        if not ok:
            problems.append('wet zone %d' % i)
    props = doc.get('props', [])
    if not isinstance(props, list):
        return problems + ['`props` is not a list']
    if len(props) > PROPS_LIMIT:
        problems.append('more than %d props' % PROPS_LIMIT)
    carried = set()
    for i, prop in enumerate(props):
        tag = 'prop %d' % i
        if not isinstance(prop, dict) or set(prop) - set(PROP_KEYS) or prop.get('type') not in PROP_TYPES:
            problems.append(tag + ': keys or type')
            continue
        at = _numbers(prop.get('at'), 3, -COORD_MAX, COORD_MAX)
        out = _numbers(prop.get('out'), 3, -1e6, 1e6)
        size = _numbers(prop.get('size'), 3, 0.02, 40.0)
        if at is None or out is None or size is None or abs(out[1]) > 1e-6 or math.hypot(out[0], out[2]) < 1e-6:
            problems.append(tag + ': at, out or size')
            continue
        norm = math.hypot(out[0], out[2])
        out = [out[0] / norm, 0.0, out[2] / norm]
        if size[0] > 40.0 or size[1] > 20.0 or size[2] > 0.6:
            problems.append(tag + ': size beyond the limits')
        if prop['type'] == 'pipe' and size[1] > size[2]:
            problems.append(tag + ': pipe diameter')
        for key in ('name', 'material', 'lamp'):
            if key in prop and not isinstance(prop[key], str):
                problems.append(tag + ': `%s`' % key)
        lamp = prop.get('lamp', '')
        if not isinstance(lamp, str):
            continue
        if lamp:
            if prop['type'] not in ('pillar', 'housing') or lamp not in fixture_names:
                problems.append(tag + ': `lamp`')
            elif lamp in carried:
                problems.append(tag + ': lamp carried twice')
            else:
                carried.add(lamp)
                problem = housing_problem({'type': prop['type'], 'at': at, 'out': out, 'size': size}, lamp_at[lamp])
                if problem:
                    problems.append(tag + ': ' + problem)
        elif prop['type'] == 'housing':
            problems.append(tag + ': a housing must carry a lamp')
        if prop['type'] == 'housing' and (size[0] <= CHEEK * 2 or size[1] <= HOOD_THICK):
            problems.append(tag + ': housing size')
        if open_centres is not None and blocked_cell(at, (out[0], out[2]), size, open_centres) >= 0:
            problems.append(tag + ': reaches into an enterable cell')
    return problems


# ------------------------------------------------------------------------------------------------ draft

def draft(facts, facts_name='', facts_sha=''):
    """The light file the rule draws from `facts` (a Facts), as a dict."""
    walls = wall_sides(facts)
    found_warm = [l for l in facts.lamps if not l.get('signal') and not l.get('pool') and warm(l['colour'])
                  and l['intensity'] > 0.0]

    by_side = {(w['cell'], w['dir']): w for w in walls}

    def open_beside(w):
        """Whether the floor goes on beside `w`'s cell on both sides along the wall (enterable cells) and no wall
        there stands out in front of `w`'s by more than SIDE_PROUD: a lamp in a niche or a corner floods the
        faces beside it."""
        step = (abs(w['dir'][1]), abs(w['dir'][0]))
        for sign in (1, -1):
            cell = (w['cell'][0] + sign * step[0], w['cell'][1] + sign * step[1])
            if cell not in facts.cells or not facts.cells[cell]['open']:
                return False
            n = by_side.get((cell, w['dir']))
            if n is not None:
                proud = (n['face'][0] - w['face'][0]) * w['out'][0] + (n['face'][1] - w['face'][1]) * w['out'][1]
                if proud > SIDE_PROUD:
                    return False
        return True

    def candidates(vis_min, reach):
        out = []
        for w in walls:
            if not open_beside(w):
                continue
            lamp_at = (w['face'][0] + w['out'][0] * WALL_OFFSET, w['floor'] + LAMP_HEIGHT_WALL,
                       w['face'][1] + w['out'][1] * WALL_OFFSET)
            vis = facts.seen(lamp_at, w['out'])
            if vis is None or vis < vis_min:
                continue
            near_units = nearest(w['face'], facts.area_centres)
            if near_units > reach:
                continue
            door = nearest(w['face'], [d['centre'] for d in facts.doors]) <= DOOR_NEAR
            motivates = any(math.dist(l['at'], lamp_at) <= MOTIVATE_NEAR for l in found_warm)
            score = vis + (1.0 - near_units / reach) + (0.5 if door else 0.0) + (0.3 if motivates else 0.0)
            out.append((-round(score, 6), w['cell'][1], w['cell'][0], w['dir'], w, door, motivates, vis))
        return sorted(out, key=lambda c: c[:4])

    chosen = []
    for vis_min, reach in ((VIS_MIN, UNIT_REACH), (VIS_MIN, UNIT_REACH_RELAXED), (VIS_RELAXED, UNIT_REACH_RELAXED)):
        chosen = []
        for c in candidates(vis_min, reach):
            if len(chosen) >= PRACTICALS_MAX:
                break
            if len(chosen) >= PRACTICALS_MIN and -c[0] < SCORE_MORE:
                break
            if any(dist_xz(c[4]['face'], p[4]['face']) < SPACING for p in chosen):
                continue
            chosen.append(c)
        if len(chosen) >= PRACTICALS_MIN:
            break

    lamps, zones, props = [], [], []
    for index, c in enumerate(chosen, 1):
        w = c[4]
        ox, oz = w['out']
        out3 = [ox, 0.0, oz]
        fx, fz = w['face']
        floor = w['floor']
        name = 'practical %d, wall of cell %d,%d' % (index, w['cell'][0], w['cell'][1])
        carrier = 'bracket'
        # A pillar goes up the wall as far as the probe saw it go on, and under the ceiling over the cell.
        up = min(PILLAR_SIZE[1], w['top'])
        if w['ceiling'] is not None and w['ceiling'] >= 0:
            up = min(up, w['ceiling'] - PILLAR_TOP_SPARE)
        pillar = {'type': 'pillar', 'name': 'pillar of ' + name, 'at': v3([fx, floor, fz]), 'out': v3(out3),
                  'size': v3([PILLAR_SIZE[0], up, PILLAR_SIZE[2]]), 'lamp': name}
        plinth = {'type': 'plinth', 'name': 'plinth of ' + name, 'at': v3([fx, floor, fz]), 'out': v3(out3),
                  'size': v3(PLINTH_SIZE)}
        pillar_lamp = v3([fx + ox * (PILLAR_SIZE[2] + PILLAR_GLASS), floor + LAMP_HEIGHT_PILLAR,
                          fz + oz * (PILLAR_SIZE[2] + PILLAR_GLASS)])
        wall_lamp = v3([fx + ox * WALL_OFFSET, floor + LAMP_HEIGHT_WALL, fz + oz * WALL_OFFSET])
        housing = {'type': 'housing', 'name': 'housing of ' + name,
                   'at': v3([fx, floor + LAMP_HEIGHT_WALL - HOUSING_DROP, fz]), 'out': v3(out3),
                   'size': v3(HOUSING_SIZE), 'lamp': name}
        lamp_at = wall_lamp
        added = []
        if c[7] >= PILLAR_VIS and w['foot_clear'] and up >= PILLAR_MIN_UP and len(props) + 2 <= PROPS_LIMIT \
                and blocked_cell(pillar['at'], (ox, oz), pillar['size'], facts.open_centres) < 0 \
                and blocked_cell(plinth['at'], (ox, oz), plinth['size'], facts.open_centres) < 0 \
                and not housing_problem(pillar, pillar_lamp):
            carrier, lamp_at, added = 'pillar', pillar_lamp, [pillar, plinth]
        elif len(props) + 1 <= PROPS_LIMIT \
                and blocked_cell(housing['at'], (ox, oz), housing['size'], facts.open_centres) < 0 \
                and not housing_problem(housing, wall_lamp):
            carrier, added = 'housing', [housing]
        props.extend(added)
        lamps.append({'name': name, 'at': lamp_at, 'colour': list(PRACTICAL_COLOUR),
                      'intensity': PRACTICAL_INTENSITY[carrier], 'reach': PRACTICAL_REACH, 'size': PRACTICAL_SIZE,
                      'shadow': True, 'fixture': True, 'out': v3(out3), 'wash': dict(WASH[carrier]),
                      'note': 'carried by a %s; score %.2f%s%s' % (carrier, -c[0], ', near a door' if c[5] else '',
                                                                ', gives a found lamp its source' if c[6] else '')})
        along = abs(oz) >= abs(ox)
        size = ZONE_SIZE if along else ZONE_SIZE[::-1]
        centre = (fx + ox * ZONE_OFF_WALL, fz + oz * ZONE_OFF_WALL)
        zones.append({'name': 'under ' + name, 'at': v3(centre), 'size': v3(size),
                      'strength': ZONE_STRENGTH_UNITS if zone_meets_units(centre, size, facts) else ZONE_STRENGTH,
                      'soft': ZONE_SOFT})

    # Door thresholds: the enterable side of a door cell nearest the units' area.
    thresholds = []
    for door in facts.doors:
        best = None
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = facts.cells.get((door['x'] + dx, door['y'] + dy))
            if n is None or not n['open']:
                continue
            d = nearest(n['centre'], facts.area_centres)
            if best is None or d < best[0]:
                best = (d, n, dx, dy)
        if best is not None and best[0] <= DOOR_ZONE_REACH:
            thresholds.append((round(best[0], 6), door['y'], door['x'], best))
    for _, _, _, (d, n, dx, dy) in sorted(thresholds)[:DOOR_ZONES_MAX]:
        if len(zones) >= ZONE_LIMIT:
            break
        cx = (n['centre'][0] + facts.cells[(n['x'] - dx, n['y'] - dy)]['centre'][0]) / 2.0
        cz = (n['centre'][1] + facts.cells[(n['x'] - dx, n['y'] - dy)]['centre'][1]) / 2.0
        size = DOOR_ZONE_SIZE if dx == 0 else DOOR_ZONE_SIZE[::-1]
        zones.append({'name': 'door threshold at cell %d,%d' % (n['x'] - dx, n['y'] - dy), 'at': v3([cx, cz]),
                      'size': v3(size), 'strength': ZONE_STRENGTH, 'soft': ZONE_SOFT})

    # Cold fill in the black bays.
    lit = [l for l in facts.lamps] + [{'at': l['at'], 'intensity': l['intensity'], 'reach': l['reach'],
                                       'colour': l['colour'], 'pool': False} for l in lamps]
    bays = []
    for w in bay_faces(facts):
        vis = facts.seen((w['face'][0], w['floor'] + FILL_SEEN_HEIGHT, w['face'][1]), w['out'])
        near_units = nearest(w['face'], facts.area_centres)
        if vis is None or vis < VIS_RELAXED or near_units > FILL_REACH_UNITS:
            continue
        at = (w['face'][0] + w['out'][0] * FILL_OFF_WALL, w['floor'] + FILL_HEIGHT,
              w['face'][1] + w['out'][1] * FILL_OFF_WALL)
        level = lit_at((w['face'][0], w['floor'] + FILL_SEEN_HEIGHT, w['face'][1]), w['out'], lit)
        if level < FILL_DARK:
            bays.append((round(level, 6), round(near_units, 6), w['cell'][1], w['cell'][0], w['dir'], at, w))
    fills = []
    for bay in sorted(bays, key=lambda b: (round(b[0] + b[1] * 0.05, 6),) + b[:5]):
        if len(fills) >= FILL_MAX:
            break
        if any(dist_xz(bay[5][0::2], f['at'][0::2]) < FILL_SPACING for f in fills):
            continue
        w = bay[6]
        fills.append({'name': 'cold fill %d, wall of cell %d,%d' % (len(fills) + 1, w['cell'][0], w['cell'][1]),
                      'at': v3(bay[5]), 'colour': list(FILL_COLOUR), 'intensity': FILL_INTENSITY,
                      'reach': FILL_REACH, 'size': FILL_SIZE, 'fixture': False, 'shadow': False,
                      'out': v3([w['out'][0], 0.0, w['out'][1]])})
    lamps.extend(fills)

    doc = {
        'schema': LIGHTS_SCHEMA,
        'mission': facts.mission,
        GENERATED_KEY: 'drafted by XXI_Century_Mod_Build/xxi_lightgen.py (rule %d) from %s%s. A draft a person '
                       'may edit; the generator overwrites a file only while this key is in it, so delete it to '
                       'keep hand edits.' % (RULE_VERSION, facts_name or 'its facts',
                                             ' (sha256 %s)' % facts_sha[:16] if facts_sha else ''),
        'source': 'xxi_lightgen.py rule %d; presentation only (XxiLighting.read_light_file), never read by '
                  'gameplay, saves or the hash' % RULE_VERSION,
        'note': '%d practicals (%s), %d wet zones, %d cold fill lamps, %d wall add-ons; %d wall sides by the '
                'rule, camera heading (%.2f, %.2f), units\' area %d cells, %d doors.' % (
                    len(chosen), ', '.join(sorted(set(p['type'] for p in props))) or 'brackets', len(zones),
                    len(fills), len(props), len(walls), facts.heading[0], facts.heading[1], len(facts.area_centres),
                    len(facts.doors)),
        'lamps': lamps,
        'wet_zones': zones,
        'props': props,
    }
    return doc


def dumps(doc):
    return json.dumps(doc, indent=1, ensure_ascii=False) + '\n'


def refusal(path):
    """Why a draft may not replace the file at `path` ('' when it may): a file there without the `generated`
    note (a hand-made or hand-kept file, or one that does not parse)."""
    if not os.path.exists(path):
        return ''
    try:
        with open(path, encoding='utf-8') as handle:
            old = json.load(handle)
    except (OSError, ValueError):
        old = None
    if not isinstance(old, dict) or GENERATED_KEY not in old:
        return 'refused: %s exists and has no `%s` note (a hand-made file); nothing written' % (path, GENERATED_KEY)
    return ''


def write_draft(doc, path, force=False):
    """Write `doc` to `path` unless a light file without the `generated` note is there. Returns a message."""
    if not force and refusal(path):
        return refusal(path)
    text = dumps(doc)
    with open(path, 'w', encoding='utf-8', newline='\n') as handle:
        handle.write(text)
    return 'wrote %s (%d bytes)' % (path, len(text.encode('utf-8')))


# ------------------------------------------------------------------------------------------------ probe

def find_godot():
    """The newest Godot console exe under tools/godot/<version>/ (versions compared as numbers)."""
    def version(path):
        name = os.path.basename(os.path.dirname(path))
        return tuple(int(p) if p.isdigit() else -1 for p in name.replace('-', '.').split('.')), path
    found = sorted(glob.glob(os.path.join(HERE, 'tools', 'godot', '*', 'Godot_v*_console.exe')), key=version)
    return found[-1] if found else ''


def _godot(args, env, timeout):
    """One Godot run through qa/godot_bg.py (a private desktop; it takes Godot's arguments only and runs the exe
    in GODOT_BG_EXE). Godot outliving a timeout is reported, not waited for."""
    try:
        return subprocess.run([sys.executable, os.path.join(HERE, 'qa', 'godot_bg.py')] + args, env=env,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        raise SystemExit('Godot did not finish within %d s (%s); a Godot process may be left running' % (
            timeout, ' '.join(args[:6])))


def run_probe(mission, facts_path, godot='', hd='', cache='', timeout=600):
    godot = godot or find_godot()
    if not godot:
        raise SystemExit('no Godot console exe under XXI_Century_Mod_Build/tools/godot (pass --godot)')
    hd = hd or os.path.join(HERE, 'godot_hd')
    cache = cache or os.path.join(GODOT_PROJECT, 'data', 'cache')
    os.makedirs(os.path.dirname(os.path.abspath(facts_path)), exist_ok=True)
    user = tempfile.mkdtemp(prefix='xxi_lightgen_')
    try:
        settings = os.path.join(user, 'Godot', 'app_userdata', 'Incubation - Remake')
        os.makedirs(settings)
        with open(os.path.join(settings, 'settings.json'), 'w') as handle:
            handle.write('{"schema":"incubation.settings/1","graphics":2}')
        env = dict(os.environ, APPDATA=user, GODOT_BG_EXE=godot)
        # A --script run executes the last IMPORTED version of an edited script (IncubationRemake-master/
        # CLAUDE.md): import first. --fixed-fps keeps the probe's frames, and so its cameras, repeatable.
        _godot(['--headless', '--path', GODOT_PROJECT, '--import'], env, timeout)
        done = _godot(['--path', GODOT_PROJECT, '--resolution', '1280x960', '--fixed-fps', '60',
                       '--script', PROBE_SCRIPT, '--', '--mission=' + mission, '--cache=' + cache, '--hd=' + hd,
                       '--xxi-light', '--facts-out=' + os.path.abspath(facts_path)], env, timeout)
    finally:
        shutil.rmtree(user, ignore_errors=True)
    lines = [l for l in done.stdout.splitlines() if 'xxi_lightgen_probe' in l or 'ERROR' in l]
    if done.returncode != 0 or not os.path.exists(facts_path):
        raise SystemExit('probe failed (exit %d):\n%s' % (done.returncode, '\n'.join(lines[-20:])))
    return '\n'.join(lines)


def load_facts(path):
    with open(path, 'rb') as handle:
        raw = handle.read()
    return Facts(json.loads(raw.decode('utf-8'))), hashlib.sha256(raw).hexdigest()


def rel(path):
    try:
        return os.path.relpath(path, ROOT).replace(os.sep, '/')
    except ValueError:
        return path


def cmd_draft(facts_path, out=None, force=False):
    facts, sha = load_facts(facts_path)
    doc = draft(facts, rel(facts_path), sha)
    problems = check_lights(doc, facts.open_centres)
    if problems:
        raise SystemExit('the draft fails the loader checks (a rule bug): ' + '; '.join(problems))
    path = out or os.path.join(LIGHTS_DIR, facts.mission + '.json')
    print(write_draft(doc, path, force))
    print(doc['note'])


# ------------------------------------------------------------------------------------------------ selftest

# The ported loader limits and where the GDScript holds each (`selftest` compares them).
GD_CONSTANTS = {
    'ZONE_LIMIT': ('xxi_lighting.gd', 'ZONE_LIMIT'), 'ZONE_SIZE_MAX': ('xxi_lighting.gd', 'ZONE_SIZE_MAX'),
    'ZONE_CENTRE_MAX': ('xxi_lighting.gd', 'ZONE_CENTRE_MAX'), 'INTENSITY_MAX': ('xxi_lighting.gd', 'INTENSITY_MAX'),
    'COLOUR_MAX': ('xxi_lighting.gd', 'COLOUR_MAX'), 'WASH_gain': ('xxi_lighting.gd', 'WASH_GAIN_MAX'),
    'WASH_reach': ('xxi_lighting.gd', 'WASH_REACH_MAX'), 'WASH_width': ('xxi_lighting.gd', 'WASH_WIDTH_MAX'),
    'PROPS_LIMIT': ('xxi_props.gd', 'LIMIT'), 'CELL_CLEAR': ('xxi_props.gd', 'CELL_CLEAR'),
    'CELL_SLACK': ('xxi_props.gd', 'CELL_SLACK'), 'HOUSING_ABOVE': ('xxi_props.gd', 'HOUSING_ABOVE'),
    'HOUSING_GAP': ('xxi_props.gd', 'HOUSING_GAP'), 'HOUSING_REACH': ('xxi_props.gd', 'HOUSING_REACH'),
    'CHEEK': ('xxi_props.gd', 'CHEEK'), 'HOOD_THICK': ('xxi_props.gd', 'HOOD_THICK'),
    'COORD_MAX': ('xxi_props.gd', 'COORD_MAX'),
}


def gd_constant(script, name):
    """A numeric `const NAME: type = value` of the remake's game/<script>, or None."""
    path = os.path.join(GODOT_PROJECT, 'game', script)
    try:
        with open(path, encoding='utf-8') as handle:
            for line in handle:
                if line.startswith('const %s:' % name) and '=' in line:
                    return float(line.split('=', 1)[1].split('#')[0].strip())
    except (OSError, ValueError):
        return None
    return None

def gd_strings(script, name):
    """A `const NAME: Array[String] = ["a", ...]` (one line) of the remake's game/<script>, as a tuple, or None."""
    path = os.path.join(GODOT_PROJECT, 'game', script)
    try:
        with open(path, encoding='utf-8') as handle:
            for line in handle:
                if line.startswith('const %s:' % name) and '=' in line:
                    return tuple(json.loads(line.split('=', 1)[1].split('#')[0].strip()))
    except (OSError, ValueError):
        return None
    return None


def _synthetic():
    """A 6 x 5 room: walls round it, a door in the back wall, the squad in the front right, two found lamps."""
    W, H = 6, 5
    cells, walls = [], []
    door = (2, 4)
    for y in range(H):
        for x in range(W):
            open_ = not (x == 0 or y == 4)
            cells.append([x, y, 2.0 * x, 0.0, -2.0 * y, int(open_), int((x, y) == door), int((x, y) in [(4, 0), (5, 0)]),
                          20.0 if open_ else -1.0])
    for y in range(H):
        for x in range(W):
            if x == 0 or y == 4:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and not (nx == 0 or ny == 4):
                    continue
                hits = []
                for h in (0.5, 1.5, 2.5, 3.5, 5.0, 7.0, 10.0, 14.0):
                    if dy == 1 and x == 3 and h < 2.0:   # a crate at the foot of the back wall at cell 3
                        hits.append([h, 0.6, 6.0, h, -6.6, 0.0, 0.0, -1.0, 'wall'])
                    else:
                        hits.append([h, 1.0, 2.0 * x + dx, h, -2.0 * y - dy, -dx, 0.0, dy, 'hall6a_1'])
                walls.append({'cell': [x, y], 'dir': [dx, dy], 'hits': hits})
    return {'schema': FACTS_SCHEMA, 'mission': '_T_000', 'grid': {'width': W, 'height': H, 'cell': 2.0},
            'floor_y': 0.0, 'camera': {'at': [10.0, 6.0, 4.0], 'forward': [-0.4, -0.5, -0.77], 'focus': [8, 0, 0]},
            'cameras': [{'slot': 1, 'at': [10.0, 6.0, 4.0], 'forward': [-0.4, -0.5, -0.77]}],
            'cells': cells, 'units': [[1, 0, 4, 0], [2, 0, 5, 1], [3, 1, 2, 2]],
            'lamps': [{'at': [6.0, 3.0, -6.65], 'page': 'hall2_1', 'colour': [1.0, 0.66, 0.36], 'power': 0.4,
                       'size': 0.3, 'intensity': 1.2, 'reach': 3.5, 'signal': False, 'pool': False},
                      {'at': [9.0, 19.0, -4.0], 'page': 'haldach', 'colour': [0.72, 0.84, 1.0], 'power': 0.3,
                       'size': 0.3, 'intensity': 3.0, 'reach': 4.5, 'signal': False, 'pool': True}],
            'walls': walls}


def selftest():
    failures = []

    def check(name, ok):
        print('%s %s' % ('ok  ' if ok else 'FAIL', name))
        if not ok:
            failures.append(name)

    facts = Facts(_synthetic())
    walls = wall_sides(facts)
    check('walls: every side of the room is a wall', len(walls) == len(facts.data['walls']))
    check('walls: the crate at the back wall blocks its foot',
          [w['foot_clear'] for w in walls if w['cell'] == (3, 3) and w['dir'] == (0, 1)] == [False])
    girder = json.loads(json.dumps(facts.data))
    girder['walls'][0]['hits'][2][1] = 1.4
    check('walls: rays that disagree are no wall', len(wall_sides(Facts(girder))) == len(walls) - 1)
    a = dumps(draft(facts, 'synthetic', 'ab' * 32))
    b = dumps(draft(Facts(_synthetic()), 'synthetic', 'ab' * 32))
    check('draft: deterministic', a == b)
    doc = json.loads(a)
    check('draft: the loader takes it whole', check_lights(doc, facts.open_centres) == [])
    practicals = [l for l in doc['lamps'] if l.get('fixture', True)]
    check('draft: 2-4 practicals', PRACTICALS_MIN <= len(practicals) <= PRACTICALS_MAX)
    check('draft: practicals on walls a game camera sees',
          all((facts.seen(l['at'], (l['out'][0], l['out'][2])) or -1.0) >= VIS_RELAXED for l in practicals))
    check('draft: practicals at least SPACING apart (their wall points)', all(
        dist_xz(p['at'][0::2], q['at'][0::2]) >= SPACING - 0.7 for i, p in enumerate(practicals)
        for q in practicals[i + 1:]))
    check('draft: a wet zone under each practical', len([z for z in doc['wet_zones'] if z['name'].startswith('under ')])
          == len(practicals))
    check('draft: a door threshold zone', any(z['name'].startswith('door threshold') for z in doc['wet_zones']))
    check('draft: the generated note', isinstance(doc.get(GENERATED_KEY), str))
    names = [l['name'] for l in doc['lamps']]
    check('draft: lamp names unique', len(names) == len(set(names)))
    check('draft: no carrier over the crate at cell 3',
          not any(p['type'] == 'pillar' and abs(p['at'][0] - 6.0) < 0.01 for p in doc['props']))
    # The loader's checks, ported.
    open_centres = [(0.0, 0.0)]
    check('clearance: a body 0.65 m off a cell centre is allowed',
          blocked_cell([0.0, 0.0, 0.85], (0.0, -1.0), [0.45, 1.0, 0.2], open_centres) < 0)
    check('clearance: one reaching in is refused',
          blocked_cell([0.0, 0.0, 0.8], (0.0, -1.0), [0.45, 1.0, 0.2], open_centres) == 0)
    pillar = {'type': 'pillar', 'at': [0.0, 0.0, 1.0], 'out': [0.0, 0.0, -1.0], 'size': [0.45, 14.5, 0.2]}
    check('housing: a glass 0.1 m in front of the pillar sits', housing_problem(pillar, [0.0, 3.5, 0.7]) == '')
    check('housing: a glass behind the face does not', housing_problem(pillar, [0.0, 3.5, 0.85]) != '')
    bad = json.loads(a)
    bad['lamps'][0]['intensity'] = -1
    bad['wet_zones'][0]['strength'] = 1.5
    bad['props'].append({'type': 'housing', 'at': [0, 0, 0], 'out': [0, 0, 1], 'size': [0.7, 0.62, 0.3]})
    bad[GENERATED_KEY] = 3
    # 5: the refused lamp 0 carries nothing, so its pillar is refused too (as the loader does).
    check('check_lights: refuses what the loader refuses', len(check_lights(bad)) == 5)
    # Never overwrite a hand-made file.
    folder = tempfile.mkdtemp(prefix='xxi_lightgen_test_')
    try:
        hand = os.path.join(folder, 'hand.json')
        with open(hand, 'w') as handle:
            json.dump({'schema': LIGHTS_SCHEMA, 'lamps': []}, handle)
        before = open(hand).read()
        check('write: a file without the note is refused', write_draft(doc, hand).startswith('refused') and
              open(hand).read() == before)
        drafted = os.path.join(folder, 'draft.json')
        write_draft(doc, drafted)
        check('write: a draft is replaced', write_draft(doc, drafted).startswith('wrote'))
        with open(os.path.join(folder, 'broken.json'), 'w') as handle:
            handle.write('{not json')
        check('write: a broken file is refused', write_draft(doc, os.path.join(folder, 'broken.json')).startswith(
            'refused'))
    finally:
        shutil.rmtree(folder, ignore_errors=True)
    # The loader's limits, ported above, against the GDScript's own constants.
    for py, (script, gd) in sorted(GD_CONSTANTS.items()):
        found = gd_constant(script, gd)
        value = WASH_LIMITS[py[5:]][1] if py.startswith('WASH_') else globals()[py]
        check('limits: %s == %s.%s (%s)' % (py, script, gd, found), found is not None and float(found) == float(value))
    found = gd_strings('xxi_fixtures.gd', 'MODELS')
    check('limits: FIXTURE_MODELS == xxi_fixtures.gd MODELS (%s)' % (found,), found == FIXTURE_MODELS)
    modelled = json.loads(a)
    modelled['lamps'][0]['model'] = 'strip'
    check('check_lights: a lamp `model` the loader knows is taken', check_lights(modelled) == [])
    modelled['lamps'][0]['model'] = 'lantern'
    check('check_lights: an unknown `model` is refused', any('`model`' in p for p in check_lights(modelled)))
    # The tracked hand-made file passes the ported checks too.
    hand_made = os.path.join(LIGHTS_DIR, '_C_141.json')
    if os.path.exists(hand_made):
        with open(hand_made, encoding='utf-8') as handle:
            check('check_lights: _C_141.json (hand-made) passes', check_lights(json.load(handle)) == [])
    print('selftest: %d failures' % len(failures))
    return 1 if failures else 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    sub = parser.add_subparsers(dest='command', required=True)
    for name in ('probe', 'generate'):
        p = sub.add_parser(name)
        p.add_argument('mission')
        p.add_argument('--facts', help='facts file (default xxi_lights/facts/<mission>.json)')
        p.add_argument('--godot', default='', help='Godot console exe (default the newest under tools/godot)')
        p.add_argument('--hd', default='', help='the --hd override folder the game plays with (default godot_hd)')
        p.add_argument('--cache', default='', help='the remake cache (default godot/data/cache)')
        if name == 'generate':
            p.add_argument('--out', help='light file (default xxi_lights/<mission>.json)')
            p.add_argument('--force', action='store_true', help='overwrite even a file without the note')
    p = sub.add_parser('draft')
    p.add_argument('facts')
    p.add_argument('--out', help='light file (default xxi_lights/<mission>.json)')
    p.add_argument('--force', action='store_true', help='overwrite even a file without the note')
    p = sub.add_parser('check')
    p.add_argument('file')
    p.add_argument('--facts', help='facts file: also check the add-ons against its enterable cells')
    sub.add_parser('selftest')
    args = parser.parse_args(argv)
    if args.command == 'selftest':
        return selftest()
    if args.command == 'check':
        with open(args.file, encoding='utf-8') as handle:
            doc = json.load(handle)
        centres = load_facts(args.facts)[0].open_centres if args.facts else None
        problems = check_lights(doc, centres)
        print('\n'.join(problems) if problems else 'ok: the loader takes %s whole' % args.file)
        return 1 if problems else 0
    if args.command == 'draft':
        cmd_draft(args.facts, args.out, args.force)
        return 0
    facts_path = args.facts or os.path.join(FACTS_DIR, args.mission + '.json')
    target = args.out or os.path.join(LIGHTS_DIR, args.mission + '.json')
    if args.command == 'generate' and not args.force and refusal(target):
        print(refusal(target) + ' (and not probed)')
        return 1
    print(run_probe(args.mission, facts_path, args.godot, args.hd, args.cache))
    if args.command == 'generate':
        cmd_draft(facts_path, args.out, args.force)
    return 0


if __name__ == '__main__':
    sys.exit(main())
