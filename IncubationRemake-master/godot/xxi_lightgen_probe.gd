extends SceneTree

## Sprint 24: the scene probe of the XXI light-file generator
## (`XXI_Century_Mod_Build/xxi_lightgen.py`, which runs it). Presentation
## tooling only: it opens a mission the way the look captures do, reads what the
## game itself built, writes the facts as JSON and quits. Nothing here reaches a
## save, the hash or the simulation -- the units it deploys exist only in this
## throw-away run.
##
##     godot --path godot --resolution 1280x960 --script res://xxi_lightgen_probe.gd \
##       -- --mission=_C_140 --hd=DIR --xxi-light --facts-out=FILE
##
## The facts (`xxi.lightfacts/1`), every position in Godot metres:
## - `grid`: the map's size in cells and a cell's size; `floor_y`, the ground
##   the opening camera looks at ([member XxiLighting._floor_y]);
## - `camera`: the default game camera on the first deployed soldier: where it
##   stands, where it looks, the ground it looks at; `cameras`: where it stands,
##   where it looks and its vertical field of view on each of the player's units
##   (the deployed squad first, at most [constant CAMERAS_MAX]);
## - `cells`: per cell `[x, y, centre x, floor y, centre z, enterable, door,
##   landing, ceiling]` -- `door` from the cell's action point (a door id of
##   [constant Interact.DOOR_IDS]), `landing` a deployment cell, `ceiling` the
##   clear height over an enterable cell's floor (a ray up through the scenery;
##   -1 where none is hit within [constant UP_REACH]);
## - `units`: `[slot, player, x, y]` after the opening squad is deployed;
## - `lamps`: the lamps [XxiLighting] found in the level data (never the ones a
##   light file adds): position, page, colour, emitting area, the source's size,
##   strength, reach, signal and pool;
## - `walls`: for each side of an enterable cell whose neighbour is not
##   enterable (or off the map), a horizontal ray from the cell's centre out
##   through that side at each of [constant RAY_HEIGHTS] over the cell's floor:
##   `[height, distance, hit x, y, z, normal x, y, z, page]`, or `[height, -1]`
##   for no hit within [constant RAY_REACH]. Which of these hits is a wall, and
##   which a crate or a girder, the generator decides from them: the surface
##   roles come from the game's own scene, never from an asset tool's axes;
## - `pages`: every scenery page's mean colour (0..1, the page as the game
##   loads it, `--hd` included), so the generator can tell a pale wall from a
##   dark one.

const SCHEMA: String = "xxi.lightfacts/1"
const RAY_HEIGHTS: Array[float] = [0.5, 1.5, 2.5, 3.5, 5.0, 7.0, 10.0, 14.0]
const RAY_REACH: float = 8.0
const UP_REACH: float = 30.0
## The game must be up within this many frames, or the probe gives up (exit 1).
const START_FRAMES: int = 1200
## The default game camera is recorded on at most this many of the player's units.
const CAMERAS_MAX: int = 8
## The four sides of a cell: map dx, dy.
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var _main: SliceMain = null
var _args: PackedStringArray = OS.get_cmdline_user_args()
var _bodies: Array[StaticBody3D] = []
## Page name -> its mean colour ([method _mean_colour]).
var _pages: Dictionary = {}


func _initialize() -> void:
	var packed: PackedScene = load("res://game/main.tscn") as PackedScene
	_main = packed.instantiate() as SliceMain
	root.add_child(_main)
	_run.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for arg: String in _args:
		if arg.begins_with("--" + name + "="):
			return arg.substr(name.length() + 3)
	return fallback


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _fail(message: String) -> void:
	push_error("xxi_lightgen_probe: " + message)
	quit(1)


func _run() -> void:
	if _main == null:
		_fail("no main scene")
		return
	var out: String = _arg("facts-out", "")
	if out.is_empty():
		_fail("--facts-out=FILE is required")
		return
	var waited: int = 0
	while _main.world == null:
		waited += 1
		if waited > START_FRAMES:
			_fail("the game did not start within %d frames" % START_FRAMES)
			return
		await process_frame
	await _frames(4)
	var mission: String = _arg("mission", "_C_141")
	var _state: CampaignState = _main.campaign.start_new(1)
	_main.shell.close()
	_main.close_campaign_screen()
	_main._build(mission)
	_main.campaign.begin_mission(_main.world)
	_main._open_deployment_or_start()
	var landing: Array[Vector2i] = _main._landing_cells()
	var placed: PackedInt32Array = PackedInt32Array()
	var roster: PackedInt32Array = _main.campaign.state.roster.occupied_slots()
	for index: int in mini(roster.size(), landing.size()):
		var at: Vector2i = landing[index * 2 % landing.size()]
		var done: Dictionary = _main.place_from_roster(roster[index], at.x, at.y, 1)
		placed.append(DictRead.as_int(done["slot"]))
	_main._skip_deployment_turn()
	await _frames(4)
	var world: World = _main.world
	var xxi: XxiLighting = _main._xxi
	if xxi == null:
		_fail("run it with --xxi-light: the found lamps are XxiLighting's")
		return
	# The default game camera on each of the player's units, the deployed
	# squad and the mission's own (its heading follows the unit's place), at
	# most CAMERAS_MAX, the first deployed one last so the camera stays there.
	var mine: PackedInt32Array = PackedInt32Array()
	for slot: int in world.unit_slots():
		if DictRead.as_int(world.unit_view(slot)["player"]) == 0 and not placed.has(slot):
			mine.append(slot)
	mine = placed + mine
	mine = mine.slice(0, CAMERAS_MAX)
	var cameras: Array = []
	var camera: Camera3D = root.get_viewport().get_camera_3d()
	for at: int in range(mine.size() - 1, -1, -1):
		var _result: MoveMapResult = _main.select_unit(mine[at], false)
		var _flight: float = _main.camera_director().cycle(world, mine[at])
		_main.camera_rig().settle()
		await _frames(6)
		camera = root.get_viewport().get_camera_3d()
		cameras.push_front({"slot": mine[at], "at": _v(camera.global_position),
			"forward": _v(-camera.global_basis.z), "fov": _r(camera.fov)})
	await _frames(14)
	_add_bodies()
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = _bodies[0].get_world_3d().direct_space_state \
		if not _bodies.is_empty() else null
	if space == null:
		_fail("the scenery has no faces to probe")
		return
	var landing_set: Dictionary = {}
	for cell: Vector2i in landing:
		landing_set[cell] = true
	var cells: Array = []
	var walls: Array = []
	var width: int = world.resource.width
	var height: int = world.resource.height
	for y: int in range(height):
		for x: int in range(width):
			var view: Dictionary = world.cell_view(x, y)
			var centre: Vector3 = WorldSpace.cell_centre(x, y, DictRead.as_int(view["height"]))
			var open: bool = DictRead.as_bool(view["enterable"])
			var door: bool = Interact.DOOR_IDS.has(DictRead.as_int(view["action_point"]))
			var ceiling: float = -1.0
			if open:
				ceiling = _ray_length(space, centre + Vector3(0.0, 0.2, 0.0), Vector3.UP, UP_REACH)
				if ceiling >= 0.0:
					ceiling += 0.2
			cells.append([x, y, _r(centre.x), _r(centre.y), _r(centre.z), 1 if open else 0,
				1 if door else 0, 1 if landing_set.has(Vector2i(x, y)) else 0, _r(ceiling)])
			if not open:
				continue
			for side: Vector2i in SIDES:
				var nx: int = x + side.x
				var ny: int = y + side.y
				if nx >= 0 and ny >= 0 and nx < width and ny < height \
						and DictRead.as_bool(world.cell_view(nx, ny)["enterable"]):
					continue
				var ahead: Vector3 = Vector3(float(side.x), 0.0, -float(side.y))
				var hits: Array = []
				for over: float in RAY_HEIGHTS:
					hits.append(_hit(space, centre + Vector3(0.0, over, 0.0), ahead, over))
				walls.append({"cell": [x, y], "dir": [side.x, side.y], "hits": hits})
	var units: Array = []
	for slot: int in world.unit_slots():
		var unit: Dictionary = world.unit_view(slot)
		units.append([slot, DictRead.as_int(unit["player"]), DictRead.as_int(unit["x"]),
			DictRead.as_int(unit["y"])])
	var lamps: Array = []
	for lamp: XxiLighting.Lamp in xxi.lamps:
		if lamp.added:
			continue
		lamps.append({"at": _v(lamp.position), "page": lamp.page,
			"colour": [_r(lamp.colour.r), _r(lamp.colour.g), _r(lamp.colour.b)],
			"power": _r(lamp.power, 4), "size": _r(lamp.size), "intensity": _r(lamp.intensity),
			"reach": _r(lamp.radius), "signal": XxiLighting.is_signal(lamp.colour),
			"pool": lamp.pool})
	var facts: Dictionary = {
		"schema": SCHEMA,
		"mission": mission,
		"probe": "IncubationRemake-master/godot/xxi_lightgen_probe.gd",
		"hd": not _arg("hd", "").is_empty(),
		"grid": {"width": width, "height": height, "cell": WorldSpace.FIELD_METRES},
		"floor_y": _r(xxi._floor_y),
		"camera": {"at": _v(camera.global_position), "forward": _v(-camera.global_basis.z),
			"focus": _v(xxi._looked_at())},
		"cameras": cameras,
		"ray_heights": RAY_HEIGHTS,
		"ray_reach": RAY_REACH,
		"cells": cells,
		"units": units,
		"lamps": lamps,
		"walls": walls,
		"pages": _pages,
	}
	for body: StaticBody3D in _bodies:
		body.free()
	_bodies.clear()
	var file: FileAccess = FileAccess.open(out, FileAccess.WRITE)
	if file == null:
		_fail("cannot write %s" % out)
		return
	file.store_string(JSON.stringify(facts, " ", false))
	file.close()
	print("xxi_lightgen_probe: %s: %d cells, %d wall sides, %d units, %d lamps -> %s" % [
		mission, cells.size(), walls.size(), units.size(), lamps.size(), out])
	quit(0)


## One static body per visible scenery surface (a trimesh of its triangles, in
## world space), carrying the surface's page name, for the probe's rays only.
func _add_bodies() -> void:
	var textures: Dictionary = _main._textures
	var ids: Dictionary = {}
	for kind: String in [MeshBuilder.PLAIN, MeshBuilder.KEYED]:
		var made: Dictionary = DictRead.as_dict(textures.get(kind, {}))
		for id: Variant in made:
			ids[made[id]] = id
	var stack: Array[Node] = [_main._scenery]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var node3d: Node3D = node as Node3D
		if node3d != null and not node3d.visible:
			continue
		stack.append_array(node.get_children())
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var place: Transform3D = XxiLighting.placement(instance)
		for surface: int in range(instance.mesh.get_surface_count()):
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var faces: PackedVector3Array = PackedVector3Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				for index: int in indices:
					faces.append(place * vertices[index])
			else:
				for vertex: Vector3 in vertices:
					faces.append(place * vertex)
			if faces.size() < 3:
				continue
			var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(faces)
			var collision: CollisionShape3D = CollisionShape3D.new()
			collision.shape = shape
			var body: StaticBody3D = StaticBody3D.new()
			body.add_child(collision)
			var page: String = ""
			var material: ShaderMaterial = instance.get_active_material(surface) as ShaderMaterial
			if material != null:
				var bound: Variant = material.get_shader_parameter(&"page")
				if bound != null and ids.has(bound):
					var id: int = DictRead.as_int(ids[bound])
					page = MeshBuilder.page_name(textures, id)
					if not page.is_empty() and not _pages.has(page):
						_pages[page] = _mean_colour(MeshBuilder.source_image(textures, id))
			body.set_meta(&"page", page)
			root.add_child(body)
			_bodies.append(body)


## A page's mean colour (0..1, as stored), [-1, -1, -1] when it cannot be read.
static func _mean_colour(image: Image) -> Array:
	if image == null or image.is_empty():
		return [-1.0, -1.0, -1.0]
	var small: Image = image.duplicate()
	if small.is_compressed():
		var _decompressed: Error = small.decompress()
	small.convert(Image.FORMAT_RGB8)
	small.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var sum: Color = Color(0.0, 0.0, 0.0)
	for y: int in range(16):
		for x: int in range(16):
			var texel: Color = small.get_pixel(x, y)
			sum += Color(texel.r, texel.g, texel.b, 0.0)
	return [_r(sum.r / 256.0), _r(sum.g / 256.0), _r(sum.b / 256.0)]


## The distance along `ahead` from `from` to the first scenery face, or -1.
func _ray_length(space: PhysicsDirectSpaceState3D, from: Vector3, ahead: Vector3, reach: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + ahead * reach)
	query.hit_back_faces = true
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return -1.0
	var point: Vector3 = hit["position"]
	return from.distance_to(point)


## A wall ray's record (see the header).
func _hit(space: PhysicsDirectSpaceState3D, from: Vector3, ahead: Vector3, over: float) -> Array:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + ahead * RAY_REACH)
	query.hit_back_faces = true
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return [over, -1]
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	# The face's normal as the ray sees it: towards the cell it was cast from.
	if normal.dot(ahead) > 0.0:
		normal = -normal
	var page: String = ""
	var collider: Object = hit["collider"]
	if collider != null and collider.has_meta(&"page"):
		page = str(collider.get_meta(&"page"))
	return [over, _r(from.distance_to(point)), _r(point.x), _r(point.y), _r(point.z),
		_r(normal.x), _r(normal.y), _r(normal.z), page]


## `value` rounded to `places` decimals (a stable, short JSON).
static func _r(value: float, places: int = 3) -> float:
	var scale: float = pow(10.0, places)
	return roundf(value * scale) / scale


static func _v(value: Vector3) -> Array:
	return [_r(value.x), _r(value.y), _r(value.z)]
