class_name XxiFixtures
extends RefCounted

## Sprint 29 (look development, `--xxi-light` only): the modelled lamp fixtures
## -- a caged bulkhead lamp and a strip light in a steel channel on the walls, a
## work lamp on a tripod where a lamp has no wall behind it -- that give the
## light file's practicals a visible source in place of the bare look-pass
## bracket ([method XxiLighting._add_fixture]).
##
## **Presentation only.** The models are runtime assets beside the light files
## (`<lights dir>/fixtures/`, else the override folder's `lights/fixtures/`,
## [method folder]): glTF binaries and a manifest `fixtures.json` (schema
## [constant SCHEMA], also their source record). They are plain MeshInstance3D
## under [XxiLighting]: no collision body, nothing the game's picking (an analytic
## ray against units and cells) can hit, never in a save, the hash or the RNG,
## hidden with the look outside the *enhanced* preset, left out with
## `--xxi-off=fixtures`.
##
## **The manifest** (`{"schema", "models": {name: {"file", "kind", "lens",
## "size", "foot_radius"?, ...}}, ...}`, Godot axes, metres): a `wall` model's origin is
## on the wall plane behind its lens centre and it faces +z; a `floor` model's
## origin is on the floor under it and it faces +z. `lens` is the lens centre
## relative to the origin. A model's lens is its surface material named
## [constant LENS_MATERIAL]: it glows in the lamp's colour (sprint 30: drawn with
## [constant LENS_SHADER] on the glTF's emission map).

const SCHEMA: String = "xxi.fixtures/1"
const MANIFEST: String = "fixtures.json"
const FOLDER: String = "fixtures"
const MODELS: Array[String] = ["bulkhead", "strip", "tripod"]
const KINDS: Dictionary = {"bulkhead": "wall", "strip": "wall", "tripod": "floor"}
const LENS_MATERIAL: String = "lens"
const BODY_MATERIAL: String = "body"
## The body's shader (the hall's light on the baked maps), and the render layer
## every fixture mesh is drawn on alone: XxiLighting's own lights leave it out
## ([method XxiLighting._raise]), since a lamp's real light stands at its glass.
const BODY_SHADER: String = "res://game/shaders/xxi_fixture.gdshader"
const LAYER: int = 1 << 19
## A lens centre within this many metres of the origin (a typo guard), a foot
## radius up to FOOT_MAX.
const LENS_MAX: float = 3.0
const FOOT_MAX: float = 1.5
const SIZE_MAX: float = 4.0
## Look-development constants (sprint 29, by eye at the game camera and close
## up on _C_141): the lens's emission per unit of the lamp's colour, scaled by
## the lamp's strength relative to STRENGTH_REF and kept in STRENGTH_LOW..HIGH
## (a restrained source; sprint 30: the lens shader's `energy`, eased by its
## highlight shoulder).
## Sprint 30: the gain 1.6 -> 2.0 (the lens holds a little bloom at the game
## camera) and the floor 0.85 -> 0.95 (the _C_141 bare-wall lamp, strength 2.6,
## read dull beside the pillar ones).
const LENS_GAIN: float = 2.0
## The lens's tint taken this far towards white (a hot filament reads paler than
## the pool it lays).
const LENS_WHITE: float = 0.25
const STRENGTH_REF: float = 4.0
const STRENGTH_LOW: float = 0.95
const STRENGTH_HIGH: float = 1.0
## A tripod's lens may sit this far above or below the height its model gives it
## over the floor; further, the lamp keeps no model (it would float or sink).
const TRIPOD_SLACK: float = 0.3
## A bare wall lamp's wall ([method surface_behind]): looked for from this far in
## front of the lamp to WALL_REACH behind it; a wall found at most WALL_SUNK in
## front of the lamp still carries it (the model then stands on that face).
const PROBE_FRONT: float = 0.3
const WALL_REACH: float = 0.6
const WALL_SUNK: float = 0.25
## Sprint 30: a bare wall lamp's model turns to its wall's own face when that
## face stands more than this many degrees off the lamp's `out` ([method
## wall_facing]).
const WALL_TURN: float = 20.0
const WALL_TURN_MAX: float = 80.0
## A tripod's place is free when nothing of the scenery stands more than this
## over the floor within its feet's radius, up to its own height.
const FLOOR_SLACK: float = 0.12
## How far a lens's spill reaches over its own fixture's body, metres, per model
## (the tripod's head only; the hall's pool lights its legs).
const SPILL_REACH: Dictionary = {"bulkhead": 0.6, "strip": 0.6, "tripod": 0.55}
## Sprint 30: the lens's own shader (the frosted glass lit from inside, unshaded),
## and the glow its glass keeps where the bulb's hot spot (the glTF's emission
## map) is not -- what makes a lens read as lit glass, not a dull disc, from the
## game camera.
const LENS_SHADER: String = "res://game/shaders/xxi_fixture_lens.gdshader"
## Sprint 30: a wall model's spill on its own mounting surface ([method spill],
## the table's row [constant XxiLighting.SPILL_ROW], drawn by the scene shader's
## xxi_spill()): the warm light round the housing on the wall or the pillar face
## behind it, so the lamp reads as lit from the game camera and its pool has a
## visible source. Per model: the half-length of the line it is drawn round,
## metres (a strip is a line source). A floor model (the
## tripod) has no wall and lays none. (Its radius on the wall is the scene
## shader's XXI_SPILL_RADIUS.)
const WALL_SPILL_HALF: Dictionary = {"bulkhead": 0.0, "strip": 0.5}
## Its strength: WALL_SPILL_GAIN times STRENGTH_REF in the lamp's colour at the
## housing, scaled by the lamp's strength over STRENGTH_REF kept in
## WALL_SPILL_LOW..WALL_SPILL_HIGH (a weak lamp still reads as lit, a strong one
## does not flood its wall). (A metre above the lamp counts as the scene
## shader's XXI_SPILL_UP metres: a hooded lamp throws more down its wall.)
const WALL_SPILL_GAIN: float = 5.0
const WALL_SPILL_LOW: float = 0.75
const WALL_SPILL_HIGH: float = 1.2
## Sprint 30: the grime under a wall fixture ([method wall_run], [method
## grime]): rust run-off and soot on the wall below the housing, drawn as a
## darkening film GRIME_LIFT off the wall. At most GRIME_LONGEST metres per
## model, GRIME_WIDTH wide, and only as far down as the wall stays one plane
## (probed every GRIME_STEP metres, within GRIME_FLAT of the first face found);
## GRIME_ABOVE of it reaches over the lens centre (the smudge round the housing).
const GRIME_SHADER: String = "res://game/shaders/xxi_fixture_grime.gdshader"
const GRIME_LONGEST: Dictionary = {"bulkhead": 1.1, "strip": 0.9}
const GRIME_WIDTH: Dictionary = {"bulkhead": 0.42, "strip": 1.5}
const GRIME_ABOVE: float = 0.3
const GRIME_LIFT: float = 0.012
const GRIME_STEP: float = 0.1
const GRIME_FLAT: float = 0.04
## Sprint 31 ([method fixings]): where the rust runs from, per model: its fixings relative to the
## lens centre (metres, x across, y up) -- the bulkhead's two lower bolts, the
## strip's two brackets and its cable gland. Read off the models (fixtures.json
## sizes, the review renders), by eye.
const GRIME_FIXINGS: Dictionary = {
	"bulkhead": [Vector2(-0.115, -0.165), Vector2(0.115, -0.165)],
	"strip": [Vector2(-0.39, -0.1), Vector2(0.5, -0.1), Vector2(0.63, -0.05)],
}
## Shorter than this, no grime is drawn.
const GRIME_SHORTEST: float = 0.3


## The fixtures folder for `lights_dir` (the tracked light files) or the
## override folder `hd_dir`: the first that holds a [constant MANIFEST]; "".
static func folder(lights_dir: String, hd_dir: String) -> String:
	var candidates: PackedStringArray = PackedStringArray()
	if not lights_dir.is_empty():
		candidates.append(lights_dir.path_join(FOLDER))
	if not hd_dir.is_empty():
		candidates.append(hd_dir.path_join(XxiLighting.LIGHTS_DIR).path_join(FOLDER))
	for dir: String in candidates:
		if FileAccess.file_exists(dir.path_join(MANIFEST)):
			return dir
	return ""


## The manifest `parsed` as `{"models": {name: {"file": String, "kind": String,
## "lens": Vector3, "foot_radius": float, "height": float}}, "reason": String}`: only the names of
## [constant MODELS], each with its [constant KINDS] kind, a `file` that is a
## plain `.glb` name (no folder), a `lens` of three finite numbers within
## [constant LENS_MAX], a `size` (its bounding box, of which the height is
## kept) of three numbers over 0 and up to [constant SIZE_MAX], a floor model's `foot_radius` in (0, [constant
## FOOT_MAX]]. A model that is not so is left out with its reason.
static func read_manifest(parsed: Variant) -> Dictionary:
	var models: Dictionary = {}
	if not parsed is Dictionary:
		return {"models": models, "reason": "not a JSON object"}
	var document: Dictionary = DictRead.as_dict(parsed)
	if DictRead.as_string(document.get("schema", "")) != SCHEMA:
		return {"models": models, "reason": "not an %s manifest" % SCHEMA}
	if not document.get("models") is Dictionary:
		return {"models": models, "reason": "`models` is not an object"}
	var reasons: PackedStringArray = PackedStringArray()
	var listed: Dictionary = DictRead.as_dict(document["models"])
	for key: Variant in listed:
		var name: String = str(key)
		if not MODELS.has(name):
			reasons.append("unknown model `%s`" % name)
			continue
		var entry: Variant = listed[key]
		if not entry is Dictionary:
			reasons.append("model `%s` is not an object" % name)
			continue
		var item: Dictionary = DictRead.as_dict(entry)
		var file: Variant = item.get("file")
		if not file is String or not str(file).ends_with(".glb") \
				or str(file).get_file() != str(file) or str(file).contains(".."):
			reasons.append("model `%s`: `file` must be a .glb name in the folder" % name)
			continue
		if DictRead.as_string(item.get("kind", "")) != KINDS[name]:
			reasons.append("model `%s`: `kind` must be `%s`" % [name, KINDS[name]])
			continue
		var lens: Variant = XxiProps.numbers(item.get("lens"), 3, -LENS_MAX, LENS_MAX)
		if lens == null:
			reasons.append("model `%s`: `lens` must be three numbers within +-%s m" % [name,
				str(LENS_MAX)])
			continue
		var size: Variant = XxiProps.numbers(item.get("size"), 3, 0.001, SIZE_MAX)
		if size == null:
			reasons.append("model `%s`: `size` must be three numbers over 0 and up to %s m" % [name,
				str(SIZE_MAX)])
			continue
		var extent: Vector3 = size
		var foot: float = 0.0
		if KINDS[name] == "floor":
			var raw: Variant = item.get("foot_radius")
			if not (raw is float or raw is int) or not DictRead.as_float(raw) > 0.0 \
					or DictRead.as_float(raw) > FOOT_MAX:
				reasons.append("model `%s`: `foot_radius` must be over 0 and at most %s m" % [
					name, str(FOOT_MAX)])
				continue
			foot = DictRead.as_float(raw)
		models[name] = {"file": str(file), "kind": KINDS[name], "lens": lens, "foot_radius": foot,
			"height": extent.y}
	return {"models": models, "reason": "; ".join(reasons)}


## The model a fixture lamp gets: its light file's `model` when it names one,
## else the strip light for a lamp a wall housing carries (`carrier_type`
## "housing": a wide, shallow box high on a wall) and the bulkhead lamp for any
## other (bare or on a pillar).
static func model_for(chosen: String, carrier_type: String) -> String:
	if not chosen.is_empty():
		return chosen
	return "strip" if carrier_type == "housing" else "bulkhead"


## How far behind a wall lamp at `at` (facing `out`, unit, horizontal) the
## surface it is mounted on lies: the carrier's face (a pillar's shaft, a wall
## housing's wall) when it has one, else `bare` (the look pass's wall offset).
static func mount_depth(at: Vector3, carrier: XxiProps.Prop, bare: float) -> float:
	if carrier == null:
		return bare
	var local: Vector3 = carrier.frame().inverse() * (at - carrier.at)
	var face: float = XxiProps.shaft_depth(carrier) if carrier.type == "pillar" else 0.0
	return maxf(local.z - face, 0.0)


## How far behind `at` (Godot world metres), along -`out`, the first face of the
## scenery under `scenery` lies, or INF when none does within `reach`: a bare
## wall lamp's wall, measured on the level's own meshes (they have no collision
## bodies). The ray starts [constant PROBE_FRONT] in front of the lamp, so a lamp
## sunk a little into its wall still finds it (a negative distance). `cache` is
## [method first_hit]'s.
static func surface_behind(scenery: Node, at: Vector3, out: Vector3, reach: float,
		cache: Dictionary) -> float:
	return DictRead.as_float(wall_behind(scenery, at, out, reach, cache)["distance"])


## Sprint 30: [method surface_behind]'s wall with its face: `{"distance":
## float (INF for none), "normal": Vector3}` ([method first_face]).
static func wall_behind(scenery: Node, at: Vector3, out: Vector3, reach: float,
		cache: Dictionary) -> Dictionary:
	var back: Vector3 = -out.normalized()
	var face: Dictionary = first_face(scenery, at - back * PROBE_FRONT, back, reach + PROBE_FRONT, cache)
	var found: float = DictRead.as_float(face["distance"])
	return {"distance": found - PROBE_FRONT if found < INF else INF, "normal": face["normal"]}


## Sprint 30: the way a bare wall lamp's model faces when the wall found behind
## it ([method wall_behind]) is not square to the lamp's `out`: the face's
## `normal` made horizontal and turned to the lamp's side, when it stands more
## than [constant WALL_TURN] degrees off `out`; else ZERO (keep `out`). A face
## that is mostly a floor or a ceiling (horizontal part under half) gives ZERO.
## On _C_141 the light file's left-wall lamp faces +x on a wall turned 72
## degrees from it: its model stood half inside the wall, and its spill and
## grime found no wall square to it. A face more than [constant WALL_TURN_MAX]
## degrees off `out` (nearly along the lamp's way: a jamb, a girder's side) is
## not its wall: ZERO.
static func wall_facing(normal: Vector3, out: Vector3) -> Vector3:
	var flat: Vector3 = Vector3(normal.x, 0.0, normal.z)
	var ahead: Vector3 = Vector3(out.x, 0.0, out.z)
	if flat.length() < 0.5 or ahead.length() < 1e-4:
		return Vector3.ZERO
	flat = flat.normalized()
	ahead = ahead.normalized()
	if flat.dot(ahead) < 0.0:
		flat = -flat
	if flat.dot(ahead) > cos(deg_to_rad(WALL_TURN)) or flat.dot(ahead) < cos(deg_to_rad(WALL_TURN_MAX)):
		return Vector3.ZERO
	return flat


## Whether the scenery under `scenery` stands in a tripod's place: a ray down
## from `height` over the floor `floor_y` at `centre` (Godot world) and at
## four points `radius` round it meets a face more than [constant FLOOR_SLACK]
## over the floor (a girder's foot, a crate, a machine -- why a cell next to the
## open floor is not enterable). `cache` is [method first_hit]'s.
static func occupied(scenery: Node, centre: Vector3, radius: float, floor_y: float,
		height: float, cache: Dictionary) -> bool:
	var down: Vector3 = Vector3(0.0, -1.0, 0.0)
	for offset: Vector3 in [Vector3.ZERO, Vector3(radius, 0, 0), Vector3(-radius, 0, 0),
			Vector3(0, 0, radius), Vector3(0, 0, -radius)]:
		var top: Vector3 = Vector3(centre.x + offset.x, floor_y + height, centre.z + offset.z)
		var probe: Dictionary = first_face(scenery, top, down, height - FLOOR_SLACK, cache, true)
		if DictRead.as_float(probe["distance"]) < INF:
			return true
	return false


## The distance along `way` (unit, Godot world: the frame [method
## XxiLighting.placement] gives, which needs no tree) from `origin` to the first
## solid face of the scenery's meshes within `span`, or INF. Only opaque
## surfaces count ([method solid]): an additive glow or light cone drawn in
## front of a wall is not the wall. `cache` (an empty Dictionary at first, kept
## by the caller across its probes) holds each surface's TriangleMesh (a BVH), so
## a mesh's faces are read once per load, not once per ray.
static func first_hit(scenery: Node, origin: Vector3, way: Vector3, span: float,
		cache: Dictionary) -> float:
	return DictRead.as_float(first_face(scenery, origin, way, span, cache)["distance"])


## Sprint 30: [method first_hit]'s face: `{"distance": float (INF for none),
## "normal": Vector3}` -- the face's unit normal in Godot world (ZERO for none),
## as the mesh has it (it may point into the wall).
static func first_face(scenery: Node, origin: Vector3, way: Vector3, span: float,
		cache: Dictionary, check_inside: bool = false) -> Dictionary:
	var best: float = INF
	var normal: Vector3 = Vector3.ZERO
	var solids: Array[TriangleMesh] = []
	for instance: MeshInstance3D in meshes(scenery):
		if not instance.visible or _hidden_above(instance):
			continue
		var to_local: Transform3D = XxiLighting.placement(instance).affine_inverse()
		var from: Vector3 = to_local * origin
		var to: Vector3 = to_local * (origin + way * span)
		var bounds: AABB = instance.mesh.get_aabb().grow(0.01)
		if bounds.intersects_segment(from, to) == null:
			continue
		var test_head: bool = check_inside and bounds.has_point(from)
		solids.clear()
		for surface: int in instance.mesh.get_surface_count():
			var key: String = "%d:%d" % [instance.get_instance_id(), surface]
			if not cache.has(key):
				cache[key] = _surface_bvh(instance, surface)
			var bvh: TriangleMesh = cache[key]
			if bvh == null:
				continue
			if test_head:
				solids.append(bvh)
			var hit: Dictionary = bvh.intersect_segment(from, to)
			if hit.is_empty():
				continue
			var point: Vector3 = hit["position"]
			var along: float = (XxiLighting.placement(instance) * point - origin).dot(way)
			if along >= 0.0 and along < best:
				best = along
				var face: Vector3 = hit["normal"]
				normal = (XxiLighting.placement(instance).basis.inverse().transposed() * face).normalized()
		if test_head and best == INF and _inside_solid(from, bounds, solids):
			return {"distance": 0.0, "normal": Vector3.ZERO}
	return {"distance": best, "normal": normal}


## A tripod head inside a tall closed mesh can miss both caps. Count
## crossings to outside the local bounds, merging coincident surface hits.
## Require odd parity in opposing directions so a lone sheet stays clear.
static func _inside_solid(point: Vector3, bounds: AABB, solids: Array[TriangleMesh]) -> bool:
	var reach: float = bounds.size.length() + 0.01
	var skew: Vector3 = Vector3(1.0, 0.317, 0.173).normalized()
	for direction: Vector3 in [skew, -skew, Vector3.UP, Vector3.DOWN]:
		var end_point: Vector3 = point + direction * reach
		var cursor: float = 0.0
		var odd: bool = false
		while cursor < reach:
			var nearest: float = INF
			for surface: TriangleMesh in solids:
				var hit: Dictionary = surface.intersect_segment(point + direction * cursor, end_point)
				if not hit.is_empty():
					var crossing: Vector3 = hit["position"]
					nearest = minf(nearest, (crossing - point).dot(direction))
			if nearest == INF:
				break
			odd = not odd
			var next: float = nearest + 0.0001
			if next <= cursor:
				return false
			cursor = next
		if not odd:
			return false
	return true


## Whether a Node3D parent of `instance` is hidden (a mission's hide rect hides the 1997 chunk by its parent).
## Walks the flags, not is_visible_in_tree(): the probe tests use nodes outside the tree.
static func _hidden_above(instance: Node) -> bool:
	var parent: Node3D = instance.get_parent() as Node3D
	while parent != null:
		if not parent.visible:
			return true
		parent = parent.get_parent() as Node3D
	return false


## A surface's faces as a TriangleMesh, or null when it is not [method solid].
static func _surface_bvh(instance: MeshInstance3D, surface: int) -> TriangleMesh:
	if not solid(instance, surface):
		return null
	var arrays: Array = instance.mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces: PackedVector3Array = points
	var raw: Variant = arrays[Mesh.ARRAY_INDEX]
	if raw is PackedInt32Array:
		var order: PackedInt32Array = raw
		if not order.is_empty():
			faces = PackedVector3Array()
			for index: int in order:
				faces.append(points[index])
	var array_mesh: ArrayMesh = instance.mesh as ArrayMesh
	if faces.size() < 3 or faces.size() % 3 != 0 or (array_mesh != null
			and array_mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES):
		return null
	var bvh: TriangleMesh = TriangleMesh.new()
	return bvh if bvh.create_from_faces(faces) else null


## Whether a scenery surface is solid for the probes: not drawn additive,
## subtractive or blended (MeshBuilder's `add`, `sub` and `flat_blend` scene
## variants; a BaseMaterial3D with transparency).
static func solid(instance: MeshInstance3D, surface: int) -> bool:
	var material: Material = instance.material_override
	if material == null:
		material = instance.get_surface_override_material(surface)
	if material == null:
		material = instance.mesh.surface_get_material(surface)
	var shader_material: ShaderMaterial = material as ShaderMaterial
	if shader_material != null and shader_material.shader != null:
		var path: String = shader_material.shader.resource_path
		for variant: String in [MeshBuilder.VARIANT_ADD, MeshBuilder.VARIANT_SUB,
				MeshBuilder.VARIANT_FLAT_BLEND]:
			if path == MeshBuilder.SHADER_DIR + variant + MeshBuilder.SHADER_SUFFIX:
				return false
	var base: BaseMaterial3D = material as BaseMaterial3D
	return base == null or base.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED


## A model's frame for a lamp facing `out`: +z along the horizontal part of
## `out` (a vertical or zero one: the hall's +z), +y up.
static func facing(out: Vector3) -> Basis:
	var flat: Vector3 = Vector3(out.x, 0.0, out.z)
	if flat.length() < 1e-4:
		flat = Vector3(0.0, 0.0, 1.0)
	flat = flat.normalized()
	return Basis(Vector3.UP.cross(flat).normalized(), Vector3.UP, flat)


## Where a model's origin goes for a lamp at `at` facing `out`: a wall model on
## the mounting surface `mount` metres behind the lamp, its lens centre level with
## and across from it; a floor model on the floor `floor_y` under the lamp, its
## lens centre at the lamp's x, z.
static func placement(kind: String, lens: Vector3, at: Vector3, out: Vector3, mount: float,
		floor_y: float) -> Transform3D:
	var basis: Basis = facing(out)
	if kind == "floor":
		var foot: Vector3 = at - basis * Vector3(lens.x, 0.0, lens.z)
		return Transform3D(basis, Vector3(foot.x, floor_y, foot.z))
	var wall: Vector3 = at - basis.z * mount
	return Transform3D(basis, wall - basis * Vector3(lens.x, lens.y, 0.0))


## Why a tripod lamp at `at` cannot stand on the floor at `floor_y`, or "": its
## model's lens (`lens` over the origin) must come within [constant
## TRIPOD_SLACK] of the lamp's height.
static func tripod_problem(at: Vector3, lens: Vector3, floor_y: float) -> String:
	var off: float = at.y - (floor_y + lens.y)
	if absf(off) > TRIPOD_SLACK:
		return "its lamp hangs %.2f m from the tripod head's height over the floor (%.2f m)" % [
			off, lens.y]
	return ""


## A floor model's footprint (Godot x, z) at `origin`: the square round its feet.
static func foot_rect(origin: Vector3, radius: float) -> Rect2:
	return Rect2(Vector2(origin.x - radius, origin.z - radius), Vector2(radius, radius) * 2.0)


## The lens emission's strength for a lamp of `intensity`.
static func lens_energy(intensity: float) -> float:
	return LENS_GAIN * clampf(intensity / STRENGTH_REF, STRENGTH_LOW, STRENGTH_HIGH)


## Sprint 30: a wall model's spill for a lamp of `intensity` whose model faces
## `facing` (unit, horizontal: out of its wall) on a wall `mount` metres behind
## the lamp along it (negative: in front of it), as the table's row [constant
## XxiLighting.SPILL_ROW] holds it: (the facing's heading atan2(x, z), gain per
## unit of the lamp's colour times strength, the half-length of its line,
## `mount`); zero for a model without one (the tripod) or a lamp without
## strength. The light it lays is WALL_SPILL_GAIN x STRENGTH_REF x the lamp's
## strength over STRENGTH_REF kept in WALL_SPILL_LOW..HIGH.
static func spill(model: String, intensity: float, facing: Vector3, mount: float) -> Vector4:
	if not WALL_SPILL_HALF.has(model) or not intensity > 0.0:
		return Vector4.ZERO
	var level: float = clampf(intensity / STRENGTH_REF, WALL_SPILL_LOW, WALL_SPILL_HIGH)
	return Vector4(atan2(facing.x, facing.z), WALL_SPILL_GAIN * STRENGTH_REF * level / intensity,
		DictRead.as_float(WALL_SPILL_HALF[model]), mount)


## Sprint 30: where the grime under a wall fixture may lie on the scenery's
## wall: from `top` (Godot world, in front of the wall: the lens centre), along
## -`out` (unit, horizontal), the wall's face behind `top`; how far to either
## side it stays one plane (probed every half [constant GRIME_STEP] up to
## `half_width`: a lamp beside a recess or a panel gets a narrower film); and
## how far down that width stays on it (probed every GRIME_STEP down to
## `longest`, at the centre and both edges), a face more than [constant
## GRIME_FLAT] off the first one or none ending it (the wall's edge, a crate, a
## girder in front of it). Returns Vector3(the run down, metres; the wall's
## distance behind `top`; the half-width), or Vector3(0, INF, 0) when no wall
## lies within [constant WALL_REACH] behind `top`.
static func wall_run(scenery: Node, top: Vector3, out: Vector3, half_width: float, longest: float,
		cache: Dictionary) -> Vector3:
	var back: Vector3 = -out.normalized()
	var side: Vector3 = Vector3.UP.cross(out).normalized()
	var plane: float = _behind(scenery, top, back, cache)
	if plane == INF:
		return Vector3(0.0, INF, 0.0)
	var half: float = 0.0
	while half + GRIME_STEP * 0.5 <= half_width + 1e-4:
		var wider: float = half + GRIME_STEP * 0.5
		if absf(_behind(scenery, top + side * wider, back, cache) - plane) > GRIME_FLAT 				or absf(_behind(scenery, top - side * wider, back, cache) - plane) > GRIME_FLAT:
			break
		half = wider
	# A film narrower than the probes' step keeps a quarter step (the face found
	# under the lens is flat at least that far, or the model would not stand).
	half = maxf(half, GRIME_STEP * 0.25)
	var run: float = 0.0
	while run + GRIME_STEP <= longest + 1e-4:
		var down: float = run + GRIME_STEP
		var flat: bool = true
		for across: float in [-half, 0.0, half]:
			var found: float = _behind(scenery, top + Vector3.DOWN * down + side * across, back, cache)
			if absf(found - plane) > GRIME_FLAT:
				flat = false
				break
		if not flat:
			break
		run = down
	return Vector3(run, plane, half)


## The distance from `at` along `back` to the scenery's first face, looked for
## from [constant PROBE_FRONT] in front of `at` to [constant WALL_REACH] behind
## it (negative: the face is in front of `at`); INF for none.
static func _behind(scenery: Node, at: Vector3, back: Vector3, cache: Dictionary) -> float:
	var found: float = first_hit(scenery, at - back * PROBE_FRONT, back, WALL_REACH + PROBE_FRONT, cache)
	return found - PROBE_FRONT if found < INF else INF


## Sprint 31: model `name`'s [constant GRIME_FIXINGS] (none for a model
## without).
static func fixings(name: String) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for entry: Variant in DictRead.as_array(GRIME_FIXINGS.get(name, [])):
		var point: Vector2 = entry
		out.append(point)
	return out


## Sprint 30: the grime film under a wall fixture: a quad `width` wide on the
## wall plane `frame` gives (+z out of the wall, +y up; its origin on the wall
## behind the lens centre), reaching [constant GRIME_ABOVE] over the origin and
## `run` metres under it, [constant GRIME_LIFT] off the wall, drawn with
## [constant GRIME_SHADER] (alpha-blended to a near-black and a dark rust: it
## darkens what the wall shows, the spill included -- not blend_mul, which draws
## black on the Compatibility renderer). `variation` varies the streaks from
## fixture to fixture. Sprint 31: the rust runs in drips from `fixings` (at most
## four points relative to the lens centre, metres, x across and y up:
## [constant GRIME_FIXINGS]).
static func grime(frame: Transform3D, width: float, run: float, variation: float,
		fixings: PackedVector2Array = PackedVector2Array()) -> MeshInstance3D:
	var film: MeshInstance3D = MeshInstance3D.new()
	film.name = "Grime"
	var quad: QuadMesh = QuadMesh.new()
	var height: float = run + GRIME_ABOVE
	quad.size = Vector2(width, height)
	film.mesh = quad
	film.transform = Transform3D(frame.basis, frame * Vector3(0.0, GRIME_ABOVE - height * 0.5, GRIME_LIFT))
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(GRIME_SHADER)
	material.set_shader_parameter(&"size", Vector2(width, height))
	material.set_shader_parameter(&"above", GRIME_ABOVE)
	material.set_shader_parameter(&"seed", variation)
	if fixings.size() > 4:
		push_warning("xxi: grime: %d fixings, the film draws the first 4" % fixings.size())
	var points: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for index: int in mini(fixings.size(), 4):
		points[index] = fixings[index]
	material.set_shader_parameter(&"fixings_a", Vector4(points[0].x, points[0].y, points[1].x, points[1].y))
	material.set_shader_parameter(&"fixings_b", Vector4(points[2].x, points[2].y, points[3].x, points[3].y))
	material.set_shader_parameter(&"fixing_count", mini(fixings.size(), 4))
	# Drawn before the halo (both transparent), so the film never darkens the glow.
	material.render_priority = Material.RENDER_PRIORITY_MIN
	film.material_override = material
	film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.layers = LAYER
	return film


## The models of the manifest in `dir` (`read`, [method read_manifest]), loaded:
## name -> a Node3D scene (not in the tree; the caller frees it). A file that does
## not load is left out with a warning.
static func load_models(dir: String, read: Dictionary) -> Dictionary:
	var loaded: Dictionary = {}
	var models: Dictionary = DictRead.as_dict(read.get("models", {}))
	for key: Variant in models:
		var name: String = str(key)
		var path: String = dir.path_join(DictRead.as_string(DictRead.as_dict(models[key])["file"]))
		var document: GLTFDocument = GLTFDocument.new()
		var state: GLTFState = GLTFState.new()
		if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
			push_warning("xxi: fixture model %s does not load; left out" % path)
			continue
		var scene: Node = document.generate_scene(state)
		var root: Node3D = scene as Node3D
		if root == null:
			if scene != null:
				scene.free()
			push_warning("xxi: fixture model %s holds no 3D scene; left out" % path)
			continue
		if not _has_lens(root):
			root.free()
			push_warning("xxi: fixture model %s has no `%s` material; left out" % [path,
				LENS_MATERIAL])
			continue
		_prepare(root)
		loaded[name] = root
	return loaded


## Every MeshInstance3D under `root`.
static func meshes(root: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		pending.append_array(node.get_children())
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance != null and instance.mesh != null:
			found.append(instance)
	return found


static func _has_lens(root: Node3D) -> bool:
	for instance: MeshInstance3D in meshes(root):
		for surface: int in instance.mesh.get_surface_count():
			var material: Material = instance.mesh.surface_get_material(surface)
			if material != null and material.resource_name == LENS_MATERIAL:
				return true
	return false


## No shadows (a fixture stands at its own lamp, whose shadow map it would
## darken the wall with), its own render layer ([constant LAYER]), the glTF's
## textures mipmapped (the runtime import leaves them without, which shimmers at
## the game camera's distance), and the body drawn with [constant BODY_SHADER]
## from its maps.
static func _prepare(root: Node3D) -> void:
	var redone: Dictionary = {}
	var slots: Array[BaseMaterial3D.TextureParam] = [BaseMaterial3D.TEXTURE_ALBEDO,
		BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_ROUGHNESS,
		BaseMaterial3D.TEXTURE_METALLIC, BaseMaterial3D.TEXTURE_AMBIENT_OCCLUSION,
		BaseMaterial3D.TEXTURE_EMISSION]
	var shader: Shader = load(BODY_SHADER)
	for instance: MeshInstance3D in meshes(root):
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.layers = LAYER
		for surface: int in instance.mesh.get_surface_count():
			var material: BaseMaterial3D = instance.mesh.surface_get_material(surface) as BaseMaterial3D
			if material == null:
				continue
			for slot: BaseMaterial3D.TextureParam in slots:
				var texture: Texture2D = material.get_texture(slot)
				if texture == null:
					continue
				var key: int = texture.get_rid().get_id()
				if not redone.has(key):
					redone[key] = _mipmapped(texture, slot == BaseMaterial3D.TEXTURE_NORMAL)
				var made: Texture2D = redone[key]
				material.set_texture(slot, made)
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if material.resource_name == BODY_MATERIAL:
				var body: ShaderMaterial = ShaderMaterial.new()
				body.resource_name = BODY_MATERIAL
				body.shader = shader
				body.set_shader_parameter(&"albedo_map", material.albedo_texture)
				body.set_shader_parameter(&"orm_map", material.roughness_texture)
				body.set_shader_parameter(&"normal_map", material.normal_texture)
				instance.mesh.surface_set_material(surface, body)


static func _mipmapped(texture: Texture2D, normal: bool) -> Texture2D:
	var image: Image = texture.get_image()
	if image == null or image.has_mipmaps():
		return texture
	if image.is_compressed():
		return texture
	image.generate_mipmaps(normal)
	return ImageTexture.create_from_image(image)


## A copy of `template` for a lamp of `colour` and `intensity`: its lens tinted
## and lit ([method lens_energy], sprint 30: [constant LENS_SHADER]), its body lit by that lens's spill from
## `lens_at` (Godot world metres) over `reach` metres.
static func instance(template: Node3D, colour: Color, intensity: float, lens_at: Vector3,
		reach: float) -> Node3D:
	var made: Node3D = template.duplicate() as Node3D
	for mesh_instance: MeshInstance3D in meshes(made):
		for surface: int in mesh_instance.mesh.get_surface_count():
			var source: Material = mesh_instance.mesh.surface_get_material(surface)
			if source == null:
				continue
			if source.resource_name == LENS_MATERIAL and source is BaseMaterial3D:
				# Sprint 30: the lens's own shader on the glTF's emission map (the
				# bulb's hot spot), unshaded: the glass glows by its lamp alone, so
				# a lens on a wall the hall's sun misses is as lit as one it reaches
				# (the _C_141 bare-wall lamp's dull lens).
				var glass: BaseMaterial3D = source as BaseMaterial3D
				var lens: ShaderMaterial = ShaderMaterial.new()
				lens.resource_name = LENS_MATERIAL
				lens.shader = load(LENS_SHADER)
				var tint: Color = Color(colour.r, colour.g, colour.b).lerp(Color.WHITE, LENS_WHITE)
				lens.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
				lens.set_shader_parameter(&"energy", lens_energy(intensity))
				if glass.emission_texture != null:
					lens.set_shader_parameter(&"emit_map", glass.emission_texture)
				mesh_instance.set_surface_override_material(surface, lens)
			elif source.resource_name == BODY_MATERIAL and source is ShaderMaterial:
				var body: ShaderMaterial = source.duplicate() as ShaderMaterial
				body.set_shader_parameter(&"spill_at", lens_at)
				body.set_shader_parameter(&"spill_colour", Vector3(colour.r, colour.g, colour.b))
				body.set_shader_parameter(&"spill_reach", reach)
				mesh_instance.set_surface_override_material(surface, body)
	return made
