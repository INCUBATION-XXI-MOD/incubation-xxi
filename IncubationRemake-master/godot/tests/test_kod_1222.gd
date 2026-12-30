extends TestSuite

## Four code findings of 2026-12-22 (B/pomocnicy/diag_1222/PLAN_POPRAWEK.md, section Kod); the fifth, touch, is parked.
## The XXI switches are set with [method Object.set], so this file also loads against
## the code without them and fails there instead of not parsing.

const MISSION: String = "_C_129"
const PROTOTYPE: String = "L040EA00.3DI"
const MODEL_WORLD_SET: String = "A00"
const MODEL: String = "A_PANEL.3DI"


func run(h: TestHarness) -> void:
	h.begin("kod_1222", TestHarness.ORACLE_SPEC)
	_blob_reuse(h)
	_rides(h)
	_frozen_shot(h)
	_undo_after_pan(h)


func _blob_reuse(h: TestHarness) -> void:
	var geometry: Dictionary = CacheFixture.geometry(MODEL_WORLD_SET)
	var prototypes: Dictionary = DictRead.as_dict(geometry.get("prototypes", {}))
	if not prototypes.has(MODEL):
		h.check("blob.fixture", false, "no %s in %s" % [MODEL, MODEL_WORLD_SET])
		return
	var index: Dictionary[String, int] = {MODEL: 0}
	var models: BlobModels = BlobModels.new()
	models.setup(prototypes, {}, index)
	var triples: Array[Vector3i] = [Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]
	var _a: bool = models.place(3, MODEL, Vector3i(1600, 1600, 0), triples)
	var first: int = models.get_child(0).get_instance_id()
	var _b: bool = models.place(3, MODEL, Vector3i(3200, 1600, 0), triples)
	h.equal("blob.same_node_is_reused", models.get_child(0).get_instance_id(), first,
		"a model name with a dot must not rebuild the node every frame")
	h.equal("blob.one_node", models.get_child_count(), 1)
	models.free()


## `[scenery, first node, second node]` with one object on `cell` and one on the next.
func _pair(loaded: Dictionary, geometry: Dictionary, cell: int, whole: bool) -> Array:
	var document: Dictionary = DictRead.as_dict(loaded["document"])
	var width: int = DictRead.as_int(document["width"])
	var scenery: Scenery = Scenery.new()
	scenery.build(document, geometry, {})
	scenery.set("xxi_whole_rides", whole)
	var field: int = WorldSpace.WORLD_UNITS_PER_FIELD
	var nodes: Array = [scenery]
	for step: int in range(2):
		var at: int = cell + step
		var _ok: bool = scenery.insert_object(PROTOTYPE, Vector3i(
			(at % width) * field + field / 2, (at / width) * field + field / 2, 0), 0)
		nodes.append(scenery.objects_on(at).back())
	return nodes


## How far, in fields, the two stand from where they were put.
func _travelled(pair: Array, was: PackedFloat32Array) -> Array:
	var field: float = WorldSpace.to_godot(WorldSpace.WORLD_UNITS_PER_FIELD, 0, 0).x
	var out: Array = []
	for i: int in range(2):
		var node: Node3D = pair[i + 1]
		out.append(roundi((node.position.x - was[i]) / field))
	return out


func _at(pair: Array) -> PackedFloat32Array:
	var first: Node3D = pair[1]
	var second: Node3D = pair[2]
	return PackedFloat32Array([first.position.x, second.position.x])


## A cell from which three cells to the east, in the same row, hold no object (the lattice marker stands on every cell).
func _empty_run(loaded: Dictionary, geometry: Dictionary) -> int:
	var document: Dictionary = DictRead.as_dict(loaded["document"])
	var width: int = DictRead.as_int(document["width"])
	var probe: Scenery = Scenery.new()
	probe.build(document, geometry, {})
	var found: int = -1
	for cell: int in range(width, width * (DictRead.as_int(document["height"]) - 1)):
		if cell % width > width - 4:
			continue
		var free_run: bool = true
		for step: int in range(3):
			if not probe.objects_on(cell + step).is_empty():
				free_run = false
		if free_run:
			found = cell
			break
	probe.free()
	return found


func _rides(h: TestHarness) -> void:
	var loaded: Dictionary = CacheFixture.load_world(MISSION)
	if loaded.is_empty():
		h.check("ride.fixture", false, CacheFixture.missing_hint())
		return
	var world: World = loaded["world"]
	var header: Dictionary = DictRead.as_dict(
		DictRead.as_dict(loaded["document"])["header"])
	var geometry: Dictionary = CacheFixture.geometry(
		DictRead.as_string(header["world_set"]))
	var cell: int = _empty_run(loaded, geometry)
	if cell < 0:
		h.check("ride.fixture_run", false, "no three empty cells on " + MISSION)
		return
	var block: PackedInt32Array = PackedInt32Array([cell, cell + 1])

	var ride: Array = _pair(loaded, geometry, cell, true)
	var ride_s: Scenery = ride[0]
	var was: PackedFloat32Array = _at(ride)
	var _moved: int = ride_s.move_objects(
		world.terrain_snapshot(), block, 1, 0)
	h.equal("ride.each_object_moves_once", _travelled(ride, was), [1, 1])
	ride_s.free()

	var classic: Array = _pair(loaded, geometry, cell, false)
	var classic_s: Scenery = classic[0]
	was = _at(classic)
	_moved = classic_s.move_objects(
		world.terrain_snapshot(), block, 1, 0)
	h.equal("ride.without_xxi_as_before", _travelled(classic, was), [2, 1],
		"the classic picture is not changed by the fix")
	classic_s.free()

	var restored: Array = _pair(loaded, geometry, cell, true)
	var restored_s: Scenery = restored[0]
	was = _at(restored)
	var record: Dictionary = {"moves": [[cell, 1, 0], [cell + 1, 1, 0]]}
	var _done: int = restored_s.restore_poses(record,
		world.terrain_snapshot())
	h.equal("restore.each_object_moves_once", _travelled(restored, was), [1, 1])
	_done = restored_s.restore_poses(record, world.terrain_snapshot())
	h.equal("restore.twice_is_once", _travelled(restored, was), [1, 1])
	restored_s.free()


## The first shipped clip that stops at a `BREAK` note.
func _break_clip() -> CharismaClip:
	var folder: String = "%s/animations" % CacheFixture.cache_dir()
	var names: PackedStringArray = DirAccess.get_files_at(folder)
	names.sort()
	for name: String in names:
		if not name.ends_with(".json"):
			continue
		var document: Dictionary = CacheFixture.read_json("%s/%s" % [folder, name])
		if document.is_empty():
			continue
		var clip: CharismaClip = CharismaClip.from_document(document)
		if clip != null and clip.break_time() >= 0.0:
			return clip
	return null


func _frozen_shot(h: TestHarness) -> void:
	var clip: CharismaClip = _break_clip()
	var loaded: Dictionary = CacheFixture.load_mission("_C_140")
	if clip == null or loaded.is_empty():
		h.check("shot.fixture", false, "no clip, or no _C_140 in the cache")
		return
	var world: World = loaded["world"]
	var slot: int = world.unit_slots()[0]
	var view: Dictionary = world.unit_view(slot)
	var x: int = DictRead.as_int(view["x"])
	var y: int = DictRead.as_int(view["y"])
	var step: int = 4 if x + 4 < world.resource.width else -4
	var tick: float = 1.0 / CharismaState.FRAMES_PER_SECOND
	for ends: bool in [true, false]:
		var units: UnitsView = UnitsView.new()
		units.shown_ref = world
		units.set("xxi_frozen_shots", ends)
		var node: Node3D = Node3D.new()
		node.name = "unit_%d" % slot
		units.add_child(node)
		units.states[slot] = CharismaState.create(null, null, null, clip)
		var length: float = units.fire(slot, x + step, y)
		var frames: int = int(length / tick) + 30
		for _i: int in range(frames):
			units.animate(tick, world, true)
		# As [ShotSequence] does: past the note, then wait for the clip to stop.
		var left: int = units.resume_past_break(slot)
		for _i: int in range(left + int(clip.duration / tick) + 30):
			units.animate(tick, world, true)
		if ends:
			h.check("shot.plays_out_above_the_freeze_height",
				not units.is_playing(slot), "%.3f s to the note" % length)
		else:
			h.check("shot.without_xxi_as_before", units.is_playing(slot))
		units.free()


func _undo_after_pan(h: TestHarness) -> void:
	var field: int = WorldSpace.WORLD_UNITS_PER_FIELD
	var heights: PackedInt32Array = PackedInt32Array()
	heights.resize(400)
	heights.fill(0)
	var at: Vector3i = Vector3i(10 * field + field / 2, 10 * field + field / 2, 800)
	var from: Vector3i = at + Vector3i(-6 * field, 0, 30000)
	var rig: CameraRig = CameraRig.new()
	rig.setup(20, 20, heights, 60000)
	rig.set_now(from, at)
	var _taken: int = rig.zoom_in_undoably(1)
	rig.zoom_by(1.0)
	h.equal("undo.unpanned_is_exact", rig.eye_goal(), from)
	rig.set_now(from, at)
	_taken = rig.zoom_in_undoably(1)
	var panned: bool = rig.pan_units(Vector2i(-43 * field / 10, 0))
	var before: Vector3i = rig.eye_goal()
	h.check("undo.fixture", panned and rig.clamp_box(before) == before,
		"the eye is inside the box after the pan")
	rig.zoom_by(1.0)
	h.equal("undo.after_a_pan_stays_in_the_box", rig.clamp_box(rig.eye_goal()),
		rig.eye_goal())
	rig.free()
