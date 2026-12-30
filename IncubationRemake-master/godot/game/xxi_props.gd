class_name XxiProps
extends Node3D

## Sprint 22 (look development, `--xxi-light` only): the wall add-ons -- a few
## heavy pieces of real geometry stood in front of the ORIGINAL wall pictures
## to give the flat, slit-lit walls depth and parallax: a pillar (optionally
## carrying one of the light file's practicals in a lamp housing, in place of
## its bare bracket), a horizontal pipe or cable run on brackets, a
## hazard-striped base plinth.
##
## **Presentation only.** Described per mission in the light file's `props`
## list ([method read_props]) and built at load under [XxiLighting], which hides
## them with itself outside the *enhanced* preset. Plain MeshInstance3D: no
## collision body, nothing the game's picking (an analytic ray against units and
## cells) can hit, never in a save, the hash or the RNG. A prop whose body would
## reach into an enterable cell -- where a unit, its marker or the grid lines are
## drawn -- is refused by name ([method blocked_cell]).
##
## **A prop** (`{"type", "at", "out", "size", "material"?, "lamp"?, "name"?}`,
## Godot metres): `at` is the point on the wall face under the middle of the
## prop's foot, `out` the wall's horizontal normal (where the prop stands out
## to), `size` the envelope `[along the wall, up, out from the wall]`. A pipe's
## `size` is `[length, diameter, standoff]` (the pipe touches the front of the
## envelope). `material` names one of the round's add-on materials
## ([method XxiMaterials.prop_material]; default [constant DEFAULT_MATERIAL]).
## A pillar's `lamp` names a practical of the same light file (its `name`); that
## lamp's glass must stand in front of the pillar ([method housing_problem]), and
## its fixture is then the pillar's housing instead of a backplate and an arm.
## Sprint 23: a `housing` is a lamp housing set straight on the wall (backplate,
## hood, two cheeks, the envelope's size), for a practical with no pillar under
## it; it must carry its lamp, whose glass stands inside the envelope.
##
## Sprint 23: every vertex carries its height over the floor (UV2's y, metres;
## the floor is [method build]'s `floor_y`), which the add-on material darkens
## towards the foot (its grade's `grime_*`, [method XxiMaterials.prop_uniforms]).

const TYPES: Array[String] = ["pillar", "pipe", "plinth", "housing"]
## The types that carry a lamp (a housing must).
const CARRIERS: Array[String] = ["pillar", "housing"]
const KEYS: Array[String] = ["type", "name", "at", "out", "size", "material", "lamp", "note"]
## At most this many props per mission; the rest are refused (they are meant to
## be few and heavy).
const LIMIT: int = 24
## The add-ons stand down while the camera looks down steeper than this (the
## map view looks almost straight down, -0.99; the game camera -0.53, measured on
## _C_141): seen from above, a tall pillar is a slab across the frame's edge
## that tells nothing about the plan (critic, sprint 22 round 1).
const MAP_STEEP: float = 0.9
## The envelope's limits, metres: `along` and `up` from SIZE_MIN to these,
## `out` from SIZE_MIN to DEPTH_MAX (an add-on stands against its wall).
const SIZE_MIN: float = 0.02
const ALONG_MAX: float = 40.0
const UP_MAX: float = 20.0
const DEPTH_MAX: float = 0.6
## `at` within this many metres of the origin on every axis (a typo guard).
const COORD_MAX: float = 400.0
## How close (in x and in z) a prop's body may come to the centre of an
## enterable cell: a unit's body, its selection marker and the grid lines lie
## within the inner 2 x 0.65 m of a 2 m cell.
const CELL_CLEAR: float = 0.65
const CELL_SLACK: float = 0.001
## A carried lamp: its glass at least HOUSING_ABOVE over the prop's foot (above
## a soldier's head, so the housing that reaches over the envelope hides no
## cell), and between HOUSING_GAP and HOUSING_REACH in front of the pillar.
const HOUSING_ABOVE: float = 2.0
const HOUSING_GAP: float = 0.05
const HOUSING_REACH: float = 0.5
const DEFAULT_MATERIAL: Dictionary = {"pillar": "steel", "pipe": "steel", "plinth": "hazard",
	"housing": "steel"}
## A pipe's bracket every this many metres at most, and its sides.
const BRACKET_EVERY: float = 1.6
const PIPE_SIDES: int = 12
## Look-development constants (sprint 22, by eye on _C_141): the pillar's top
## band, the share of the envelope the pipe's radius fills (its clamp rings fill
## the rest), and the housing's parts.
const BAND_HEIGHT: float = 0.22
const BAND_INSET: float = 0.05
const BAND_EVERY: float = 4.5
const PIPE_SHARE: float = 0.44
const RING_GROWTH: float = 1.13
const HOOD_DEPTH_PAST: float = 0.1
const HOOD_THICK: float = 0.12
const HOOD_OVER: float = 0.08
const CHEEK: float = 0.05

## One add-on as read from the light file.
class Prop:
	var type: String = ""
	var name: String = ""
	var at: Vector3 = Vector3.ZERO
	var out: Vector3 = Vector3(0.0, 0.0, 1.0)
	var size: Vector3 = Vector3.ONE
	var material: String = ""
	var lamp: String = ""
	## The floor's height (Godot y) the vertices' UV2 is measured from (set by
	## [method XxiProps.build]).
	var floor_y: float = 0.0

	## The prop's frame: x along the wall (up x out), y up, z out from it.
	func frame() -> Basis:
		return Basis(Vector3.UP.cross(out).normalized(), Vector3.UP, out)

	## A point given in the prop's frame, in Godot metres.
	func point(local: Vector3) -> Vector3:
		return at + frame() * local


## The props of a light file: `{"props": Array of [Prop], "reasons":
## PackedStringArray}`; `listed` is the file's `props` value (absent: none),
## `lamp_names` the names of the file's own fixture lamps (name -> true). A prop
## that is not what [method read_prop] asks is refused with its reason, the
## others kept; past [constant LIMIT] the rest are left out.
static func read_props(listed: Variant, lamp_names: Dictionary) -> Dictionary:
	var props: Array = []
	var reasons: PackedStringArray = PackedStringArray()
	if listed == null:
		return {"props": props, "reasons": reasons}
	if not listed is Array:
		reasons.append("`props` is not a list")
		return {"props": props, "reasons": reasons}
	var carried: Dictionary = {}
	for entry: Variant in DictRead.as_array(listed):
		var read: Variant = read_prop(entry, lamp_names)
		if read is String:
			reasons.append("prop %d: %s" % [props.size() + reasons.size(), str(read)])
			continue
		var prop: Prop = read
		if not prop.lamp.is_empty() and carried.has(prop.lamp):
			reasons.append("prop %d: lamp `%s` is carried by an earlier pillar" % [
				props.size() + reasons.size(), prop.lamp])
			continue
		if props.size() >= LIMIT:
			reasons.append("more than %d props: the rest are left out" % LIMIT)
			break
		if not prop.lamp.is_empty():
			carried[prop.lamp] = true
		props.append(prop)
	return {"props": props, "reasons": reasons}


## `entry` as a [Prop], or the reason (a String) it is refused: an object with
## only [constant KEYS]; `type` one of [constant TYPES]; `at` three finite numbers
## within [constant COORD_MAX]; `out` three finite numbers, horizontal (y 0) and
## not zero; `size` three finite numbers in their limits (a pipe's diameter no
## more than its standoff); `material`, `name`, `lamp` strings; `lamp` only on a
## pillar, naming one of `lamp_names`.
static func read_prop(entry: Variant, lamp_names: Dictionary) -> Variant:
	if not entry is Dictionary:
		return "not an object"
	var item: Dictionary = DictRead.as_dict(entry)
	for key: Variant in item:
		if not KEYS.has(str(key)):
			return "unknown key `%s`" % str(key)
	var type: Variant = item.get("type")
	if not (type is String and TYPES.has(str(type))):
		return "`type` must be one of %s, got %s" % [", ".join(TYPES), str(type)]
	var prop: Prop = Prop.new()
	prop.type = str(type)
	var at: Variant = numbers(item.get("at"), 3, -COORD_MAX, COORD_MAX)
	if at == null:
		return "`at` must be three numbers within +-%s m" % str(COORD_MAX)
	prop.at = at
	var out: Variant = numbers(item.get("out"), 3, -1e6, 1e6)
	if out == null:
		return "`out` must be three numbers"
	var facing: Vector3 = out
	if absf(facing.y) > 1e-6 or Vector2(facing.x, facing.z).length() < 1e-6:
		return "`out` must be a horizontal direction (y 0, not zero)"
	prop.out = facing.normalized()
	var size: Variant = numbers(item.get("size"), 3, SIZE_MIN, maxf(ALONG_MAX, UP_MAX))
	if size == null:
		return "`size` must be three numbers of at least %s m" % str(SIZE_MIN)
	prop.size = size
	if prop.size.x > ALONG_MAX or prop.size.y > UP_MAX or prop.size.z > DEPTH_MAX:
		return "`size` is at most [%s, %s, %s] m (along, up, out)" % [str(ALONG_MAX),
			str(UP_MAX), str(DEPTH_MAX)]
	if prop.type == "pipe" and prop.size.y > prop.size.z:
		return "a pipe's diameter (`size` y) must not exceed its standoff (`size` z)"
	for key: String in ["name", "material", "lamp"]:
		if item.has(key) and not item[key] is String:
			return "`%s` must be a string" % key
	prop.name = DictRead.as_string(item.get("name", ""))
	prop.material = DictRead.as_string(item.get("material", DEFAULT_MATERIAL[prop.type]))
	prop.lamp = DictRead.as_string(item.get("lamp", ""))
	if not prop.lamp.is_empty():
		if not CARRIERS.has(prop.type):
			return "only a pillar or a housing carries a lamp"
		if not lamp_names.has(prop.lamp):
			return "`lamp` names no fixture lamp of this file: `%s`" % prop.lamp
	elif prop.type == "housing":
		return "a housing must carry a `lamp`"
	if prop.type == "housing" and (prop.size.x <= CHEEK * 2.0 or prop.size.y <= HOOD_THICK):
		return "a housing's `size` must be wider than %s m and taller than %s m" % [
			str(CHEEK * 2.0), str(HOOD_THICK)]
	return prop


## `raw` as `count` finite numbers within `low`..`high` (a Vector3 for three), or null.
static func numbers(raw: Variant, count: int, low: float, high: float) -> Variant:
	if not raw is Array:
		return null
	var list: Array = DictRead.as_array(raw)
	if list.size() != count:
		return null
	var out: Array[float] = []
	for number: Variant in list:
		if not (number is float or number is int):
			return null
		var value: float = DictRead.as_float(number)
		if is_nan(value) or is_inf(value) or value < low or value > high:
			return null
		out.append(value)
	return Vector3(out[0], out[1], out[2])


## Why `lamp` (a [XxiLighting.Lamp] at Godot position `at`) cannot sit in
## `pillar`'s housing, or "": its glass must lie within the pillar's width, at
## least [constant HOUSING_ABOVE] over its foot and under its top, and
## [constant HOUSING_GAP]..[constant HOUSING_REACH] in front of its face.
static func housing_problem(pillar: Prop, at: Vector3) -> String:
	var local: Vector3 = pillar.frame().inverse() * (at - pillar.at)
	if pillar.type == "housing":
		# Sprint 23, a wall housing: the glass inside the envelope -- between the
		# cheeks, under the hood, HOUSING_GAP or more off the wall and within the
		# envelope's depth, so the hood reaches over it.
		if absf(local.x) > pillar.size.x * 0.5 - CHEEK:
			return "lamp `%s` is not between the housing's cheeks (%.2f m along it)" % [pillar.lamp, local.x]
		if local.y < 0.0 or local.y > pillar.size.y - HOOD_THICK:
			return "lamp `%s` must hang inside the housing, under its hood (%.2f m over its foot)" % [
				pillar.lamp, local.y]
		if local.z < HOUSING_GAP or local.z > pillar.size.z:
			return "lamp `%s` must stand %s..%s m off the wall, inside the housing (%.2f m)" % [
				pillar.lamp, str(HOUSING_GAP), str(pillar.size.z), local.z]
		return ""
	if absf(local.x) > pillar.size.x * 0.5:
		return "lamp `%s` is not in front of the pillar (%.2f m along it)" % [pillar.lamp, local.x]
	if local.y < HOUSING_ABOVE or local.y > pillar.size.y:
		return "lamp `%s` must hang %s m or more over the pillar's foot and under its top (%.2f m)" % [
			pillar.lamp, str(HOUSING_ABOVE), local.y]
	var past: float = local.z - pillar.size.z
	if past < HOUSING_GAP or past > HOUSING_REACH:
		return "lamp `%s` must stand %s..%s m in front of the pillar (%.2f m)" % [pillar.lamp,
			str(HOUSING_GAP), str(HOUSING_REACH), past]
	return ""


## Whether the add-ons are shown to a camera looking along `ahead` (any length):
## not while it looks down steeper than [constant MAP_STEEP].
static func shown_from(ahead: Vector3) -> bool:
	return ahead.length() < 1e-6 or ahead.normalized().y > -MAP_STEEP


## The prop's body seen from above: its envelope's rectangle in Godot x, z.
static func footprint(prop: Prop) -> Rect2:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for along: float in [-0.5, 0.5]:
		for depth: float in [0.0, 1.0]:
			var corner: Vector3 = prop.point(Vector3(along * prop.size.x, 0.0, depth * prop.size.z))
			low = low.min(Vector2(corner.x, corner.z))
			high = high.max(Vector2(corner.x, corner.z))
	return Rect2(low, high - low)


## The index in `open_cells` (enterable cells' centres, Godot x and z) of the
## first cell whose inner square ([constant CELL_CLEAR] each way) `prop`'s body
## reaches into, or -1.
static func blocked_cell(prop: Prop, open_cells: PackedVector2Array) -> int:
	return rect_blocks(footprint(prop), open_cells)


## Sprint 29: [method blocked_cell] for any body seen from above (`body`, Godot
## x, z): the index of the first of `open_cells` whose inner square it reaches
## into, or -1.
static func rect_blocks(body: Rect2, open_cells: PackedVector2Array) -> int:
	for at: int in range(open_cells.size()):
		var centre: Vector2 = open_cells[at]
		var inner: Rect2 = Rect2(centre - Vector2(CELL_CLEAR, CELL_CLEAR),
			Vector2(CELL_CLEAR, CELL_CLEAR) * 2.0)
		# Touching the inner square's edge is allowed: the overlap must exceed
		# CELL_SLACK, so a prop authored exactly on the limit does not hang on a
		# float's last bit.
		if body.position.x + CELL_SLACK < inner.end.x and inner.position.x + CELL_SLACK < body.end.x \
				and body.position.y + CELL_SLACK < inner.end.y \
				and inner.position.y + CELL_SLACK < body.end.y:
			return at
	return -1


## Build `props` (Array of [Prop], already checked against the cells and their
## lamps) under a new XxiProps added to `parent`, each with its material from
## `materials` (null: the stand-in, [method XxiMaterials.prop_material] on an
## empty set). `housings` maps a carried lamp's name to its glass position.
## `floor_y` is the floor's height (Godot y) the vertices' UV2 heights start from.
static func build(parent: Node3D, props: Array, materials: XxiMaterials,
		housings: Dictionary, floor_y: float = 0.0) -> XxiProps:
	var made: XxiProps = XxiProps.new()
	made.name = "XxiProps"
	parent.add_child(made)
	var source: XxiMaterials = materials if materials != null else XxiMaterials.new()
	for entry: Variant in props:
		var prop: Prop = entry
		prop.floor_y = floor_y
		var look: Array = source.prop_material(prop.material)
		var material: ShaderMaterial = look[0]
		var period: float = DictRead.as_float(look[1])
		var body: SurfaceTool = _begin()
		var housing: SurfaceTool = null
		match prop.type:
			"pillar":
				_pillar(body, prop, period)
				if housings.has(prop.lamp):
					var glass: Vector3 = housings[prop.lamp]
					housing = _begin()
					_housing(housing, prop, glass, period)
			"pipe":
				_pipe(body, prop, period)
			"plinth":
				_box(body, prop, Vector3(0.0, prop.size.y * 0.5, prop.size.z * 0.5),
					prop.size * 0.5, period)
			"housing":
				_wall_housing(body, prop, period)
		made._add(body, material, prop)
		if housing != null:
			made._add(housing, material, prop)
	return made


## One piece of a prop. It casts no shadow: a carried lamp's shadowed light stands
## a hand's breadth in front of its own pillar, and the pillar in that light's
## shadow map darkened the whole wall pool round it (sprint 22, first trial); the
## add-ons give depth through their own lit faces instead.
func _add(tool: SurfaceTool, material: ShaderMaterial, prop: Prop) -> void:
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.name = prop.type.capitalize() + (" " + prop.name if not prop.name.is_empty() else "")
	piece.mesh = tool.commit()
	piece.material_override = material
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)


static func _begin() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## A pillar: its shaft a little inside the envelope's depth, a band round it every
## [constant BAND_EVERY] metres from the foot and one at its top (when the pillar
## is tall enough to carry them), at the envelope's full depth.
static func _pillar(tool: SurfaceTool, prop: Prop, period: float) -> void:
	var size: Vector3 = prop.size
	var band: bool = has_bands(prop)
	var depth: float = shaft_depth(prop)
	var shaft_width: float = size.x - BAND_INSET * 2.0 if band else size.x
	_box(tool, prop, Vector3(0.0, size.y * 0.5, depth * 0.5),
		Vector3(shaft_width, size.y, depth) * 0.5, period)
	if not band:
		return
	var heights: Array[float] = []
	var at: float = BAND_EVERY
	while at < size.y - BAND_EVERY * 0.5:
		heights.append(at)
		at += BAND_EVERY
	heights.append(size.y - BAND_HEIGHT * 0.5)
	for height: float in heights:
		_box(tool, prop, Vector3(0.0, height, size.z * 0.5),
			Vector3(size.x, BAND_HEIGHT, size.z) * 0.5, period)


## Whether a pillar is tall and deep enough to carry its bands.
static func has_bands(prop: Prop) -> bool:
	return prop.size.y > BAND_HEIGHT * 4.0 and prop.size.z > BAND_INSET * 2.0


## How far a pillar's shaft stands out of the wall (its bands take the full depth).
static func shaft_depth(prop: Prop) -> float:
	return prop.size.z - BAND_INSET if has_bands(prop) else prop.size.z


## A carried lamp's housing on the pillar's face: a hood over the glass reaching
## a little past it, a cheek on either side, a backplate behind it.
static func _housing(tool: SurfaceTool, prop: Prop, glass: Vector3, period: float) -> void:
	var local: Vector3 = prop.frame().inverse() * (glass - prop.at)
	var face: float = shaft_depth(prop)
	var reach: float = local.z + HOOD_DEPTH_PAST
	var width: float = minf(prop.size.x * 0.8, 0.5)
	var hood_low: float = local.y + HOOD_OVER
	_box(tool, prop, Vector3(local.x, hood_low + HOOD_THICK * 0.5, (face + reach) * 0.5),
		Vector3(width, HOOD_THICK, reach - face) * 0.5, period)
	var cheek_low: float = local.y - 0.18
	for side: float in [-1.0, 1.0]:
		_box(tool, prop, Vector3(local.x + side * (width - CHEEK) * 0.5,
			(cheek_low + hood_low) * 0.5, (face + reach) * 0.5),
			Vector3(CHEEK, hood_low - cheek_low, reach - face) * 0.5, period)
	_box(tool, prop, Vector3(local.x, (cheek_low + hood_low) * 0.5, face + 0.02),
		Vector3(width, hood_low - cheek_low, 0.04) * 0.5, period)


## Sprint 23: a lamp housing on the wall, its envelope's size: a backplate on
## the wall, a hood over the whole depth at the top, a cheek down either side
## (the lamp's glass hangs between them, [method housing_problem]).
static func _wall_housing(tool: SurfaceTool, prop: Prop, period: float) -> void:
	var size: Vector3 = prop.size
	_box(tool, prop, Vector3(0.0, size.y * 0.5, 0.02), Vector3(size.x, size.y, 0.04) * 0.5, period)
	_box(tool, prop, Vector3(0.0, size.y - HOOD_THICK * 0.5, size.z * 0.5),
		Vector3(size.x, HOOD_THICK, size.z) * 0.5, period)
	var cheek_height: float = size.y - HOOD_THICK
	for side: float in [-1.0, 1.0]:
		_box(tool, prop, Vector3(side * (size.x - CHEEK) * 0.5, cheek_height * 0.5, size.z * 0.5),
			Vector3(CHEEK, cheek_height, size.z) * 0.5, period)


## A pipe along the wall at the envelope's front, on brackets with clamp rings.
static func _pipe(tool: SurfaceTool, prop: Prop, period: float) -> void:
	var size: Vector3 = prop.size
	var radius: float = size.y * PIPE_SHARE
	var centre_out: float = size.z - size.y * 0.5
	var centre_up: float = size.y * 0.5
	_cylinder(tool, prop, Vector2(centre_up, centre_out), -size.x * 0.5, size.x * 0.5,
		radius, period)
	var count: int = maxi(ceili(size.x / BRACKET_EVERY) + 1, 2)
	for i: int in range(count):
		var along: float = lerpf(-size.x * 0.5 + 0.15, size.x * 0.5 - 0.15, float(i) / float(count - 1))
		if size.x < 0.4:
			along = 0.0
		var ring: float = minf(0.04, size.x * 0.5)
		_cylinder(tool, prop, Vector2(centre_up, centre_out), along - ring, along + ring,
			radius * RING_GROWTH, period)
		if centre_out - radius > 0.005:
			_box(tool, prop, Vector3(along, centre_up, (centre_out - radius) * 0.5),
				Vector3(0.05, size.y * 0.7, centre_out - radius) * 0.5, period)


## An axis-aligned box of the prop's frame: centre and half extents in it. Each
## face is mapped in metres / `period`: on an upright face u runs along it and v
## down it (the picture's down is the world's), on a top or bottom face u along
## the wall and v out from it.
static func _box(tool: SurfaceTool, prop: Prop, centre: Vector3, half: Vector3,
		period: float) -> void:
	var frame: Basis = prop.frame()
	for axis: int in range(3):
		for way: float in [-1.0, 1.0]:
			var n: Vector3 = Vector3.ZERO
			n[axis] = way
			# Two in-face axes with e1 x e2 = n.
			var e1: Vector3
			var e2: Vector3
			if axis == 1:
				e1 = Vector3(1, 0, 0)
				e2 = Vector3(0, 0, -1) * way
			else:
				e2 = Vector3.UP
				e1 = e2.cross(n)
			var c: Vector3 = centre + n * half[axis]
			var s1: float = absf(e1.dot(half))
			var s2: float = absf(e2.dot(half))
			var corners: Array[Vector3] = [c - e1 * s1 - e2 * s2, c + e1 * s1 - e2 * s2,
				c + e1 * s1 + e2 * s2, c - e1 * s1 + e2 * s2]
			var uvs: Array[Vector2] = []
			for p: Vector3 in corners:
				if axis == 1:
					uvs.append(Vector2(p.x, p.z) / period)
				else:
					var across: float = p.x if axis == 2 else p.z
					uvs.append(Vector2(across * (e1[0 if axis == 2 else 2]), -p.y) / period)
			_quad(tool, frame, prop.at, corners, uvs, frame * n, prop.floor_y)


## A cylinder about the wall's axis between `from` and `to` along it, at
## (`centre.x` up, `centre.y` out), capped at both ends.
static func _cylinder(tool: SurfaceTool, prop: Prop, centre: Vector2, from: float, to: float,
		radius: float, period: float) -> void:
	var frame: Basis = prop.frame()
	var arc: float = TAU * radius / float(PIPE_SIDES)
	for side: int in range(PIPE_SIDES):
		var a0: float = TAU * float(side) / float(PIPE_SIDES)
		var a1: float = TAU * float(side + 1) / float(PIPE_SIDES)
		var r0: Vector3 = Vector3(0.0, cos(a0), sin(a0))
		var r1: Vector3 = Vector3(0.0, cos(a1), sin(a1))
		var axis_at: Vector3 = Vector3(0.0, centre.x, centre.y)
		var corners: Array[Vector3] = [axis_at + r0 * radius + Vector3(from, 0, 0),
			axis_at + r1 * radius + Vector3(from, 0, 0), axis_at + r1 * radius + Vector3(to, 0, 0),
			axis_at + r0 * radius + Vector3(to, 0, 0)]
		var v0: float = arc * float(side) / period
		var v1: float = arc * float(side + 1) / period
		var uvs: Array[Vector2] = [Vector2(from / period, v0), Vector2(from / period, v1),
			Vector2(to / period, v1), Vector2(to / period, v0)]
		# Smooth shading round the pipe: each corner takes its own radial normal.
		var radial: Array[Vector3] = [frame * r0, frame * r1, frame * r1, frame * r0]
		for i: int in [0, 2, 1, 0, 3, 2]:
			var at: Vector3 = prop.at + frame * corners[i]
			tool.set_normal(radial[i])
			tool.set_color(Color(1, 1, 1, 1))
			tool.set_uv(uvs[i])
			tool.set_uv2(Vector2(0.0, at.y - prop.floor_y))
			tool.add_vertex(at)
	for end: float in [from, to]:
		var way: float = 1.0 if end == to else -1.0
		for side: int in range(PIPE_SIDES):
			var a0: float = TAU * float(side) / float(PIPE_SIDES)
			var a1: float = TAU * float(side + 1) / float(PIPE_SIDES)
			var hub: Vector3 = Vector3(end, centre.x, centre.y)
			var p0: Vector3 = hub + Vector3(0.0, cos(a0), sin(a0)) * radius
			var p1: Vector3 = hub + Vector3(0.0, cos(a1), sin(a1)) * radius
			var points: Array[Vector3] = [hub, p0, p1]
			if way > 0.0:
				points = [hub, p1, p0]
			var normal: Vector3 = frame * Vector3(way, 0.0, 0.0)
			for p: Vector3 in points:
				var at: Vector3 = prop.at + frame * p
				tool.set_normal(normal)
				tool.set_color(Color(1, 1, 1, 1))
				tool.set_uv(Vector2(p.z, -p.y) / period)
				tool.set_uv2(Vector2(0.0, at.y - prop.floor_y))
				tool.add_vertex(at)


## A quad (corners counter-clockwise seen from outside, in the prop's frame) as
## two triangles in Godot's clockwise front winding, with the face's normal, its
## uv, its height over `floor_y` as UV2's y and a white vertex colour (alpha 1:
## the scene shader's scenery face).
static func _quad(tool: SurfaceTool, frame: Basis, origin: Vector3, corners: Array[Vector3],
		uvs: Array[Vector2], normal: Vector3, floor_y: float) -> void:
	for i: int in [0, 2, 1, 0, 3, 2]:
		var at: Vector3 = origin + frame * corners[i]
		tool.set_normal(normal)
		tool.set_color(Color(1, 1, 1, 1))
		tool.set_uv(uvs[i])
		tool.set_uv2(Vector2(0.0, at.y - floor_y))
		tool.add_vertex(at)
