extends SceneTree

## Sprint 174 (Z11), the half of the checks that needs a scene tree: a node is only "inside the tree" from the first frame, and
## the suites of `tests/main.gd` run before that. Run it on its own (headless, after an `--import`):
##
##     godot --headless --path godot --script res://tests/xxi_z11_integration.gd
##
## It prints one line per check and quits 0 when every one held, 1 otherwise (`INTEGRATION-RESULT`).
## * **The unit points' dirty flag** ([method UnitsView.take_scenery_unit_points_dirty], [method SliceMain._update_xxi_scenery_unit_points]):
##   a moved, hidden, shown, suppressed, removed or rebuilt unit, or a moved ancestor, refreshes the points to what the uncached
##   walk of the units gives; an unchanged one does not recompute (a marker planted in the cache survives).
## * **The restyle `rect`** ([method XxiScenery._restyle]): a valid rect restyles only the surfaces whose box meets it (the box is
##   placed by its global transform, which needs the tree), none restyles all.

const XxiScenery = preload("res://game/xxi_scenery.gd")
const SUITE: String = "res://tests/test_xxi_scenery.gd"
const MISSION: String = "_C_141"
const MARK: Vector2 = Vector2(-7777.0, 7777.0)

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail: String = "") -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print("  %s %s%s" % ["ok  " if ok else "FAIL", name, "" if ok or detail.is_empty() else " -- " + detail])


func _run() -> void:
	await _unit_points()
	_rect()
	print("INTEGRATION-RESULT: %s (%d checks, %d failures)" % ["OK" if _failures == 0 else "FAILED", _checks, _failures])
	quit(0 if _failures == 0 else 1)


# --- the unit points ---------------------------------------------------------------------------------------------------

## The uncached walk: the shown units' (x, z) in slot order, the nodes inside the tree and visible in it.
static func _reference(main: SliceMain, units: UnitsView) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for slot: int in main.shown().unit_slots():
		var node: Node3D = units._node_of(slot)
		if node == null or not node.is_inside_tree() or not node.is_visible_in_tree():
			continue
		out.append(Vector2(node.global_position.x, node.global_position.z))
	return out


## Asks the callback; true when it answered the reference (and the cache holds it), false otherwise.
func _refreshed(main: SliceMain, units: UnitsView) -> bool:
	var answer: Variant = main._update_xxi_scenery_unit_points()
	return answer is PackedVector2Array and answer == _reference(main, units) and main._xxi_scenery_points == answer


## A clean flag: the callback answers null and does not touch the cache (a marker planted in it survives).
func _untouched(main: SliceMain) -> bool:
	main._xxi_scenery_points.append(MARK)
	var answer: Variant = main._update_xxi_scenery_unit_points()
	var kept: bool = answer == null and main._xxi_scenery_points.has(MARK)
	main._xxi_scenery_points.remove_at(main._xxi_scenery_points.size() - 1)
	return kept


func _unit_points() -> void:
	var loaded: Dictionary = CacheFixture.load_mission(MISSION)
	if not _checkp("mission_in_the_cache", not loaded.is_empty()):
		return
	var world: World = loaded["world"]
	var main: SliceMain = SliceMain.new()
	main.world = world
	var scenery: XxiScenery = XxiScenery.new()
	main._xxi_scenery = scenery
	var units: UnitsView = UnitsView.new()
	units.track_scenery_unit_points = true
	main._units = units
	root.add_child(units)
	units.build(world, {"prototypes": {}}, {})
	await process_frame
	var count: int = units.get_child_count()
	_check("units.mission_has_more_than_eight", count > XxiScenery.MAX_UNITS, "%d unit nodes" % count)
	_check("units.first_answer_is_the_uncached_points", _refreshed(main, units) and main._xxi_scenery_points.size() == count)
	_check("units.stationary_does_not_recompute", _untouched(main))
	await process_frame
	await process_frame
	_check("units.stationary_frames_do_not_recompute", _untouched(main))
	# a walking unit
	var node: Node3D = units.get_child(2) as Node3D
	node.position += Vector3(1.5, 0.0, -0.5)
	await process_frame
	_check("units.a_moved_unit_refreshes", _refreshed(main, units))
	_check("units.and_then_rests", _untouched(main))
	# the same frame as the move: the notification is not a frame late
	node.position += Vector3(0.0, 0.0, 2.0)
	await process_frame
	_check("units.a_second_move_refreshes", _refreshed(main, units))
	# a move that changes nothing a point shows (height only) is a notification, not a different point
	node.position += Vector3(0.0, 3.0, 0.0)
	await process_frame
	var height_answer: Variant = main._update_xxi_scenery_unit_points()
	_check("units.a_height_only_move_answers_the_same_points", height_answer == null
		and main._xxi_scenery_points == _reference(main, units))
	# hide and show one
	node.visible = false
	await process_frame
	_check("units.a_hidden_unit_refreshes_and_drops_out", _refreshed(main, units) and main._xxi_scenery_points.size() == count - 1)
	_check("units.hidden_then_rests", _untouched(main))
	node.visible = true
	await process_frame
	_check("units.a_shown_unit_refreshes_and_is_back", _refreshed(main, units) and main._xxi_scenery_points.size() == count)
	# a set piece's suppression (the view's own hide)
	var slot: int = int(String(node.name).get_slice("_", 1))
	units.suppress(slot)
	await process_frame
	_check("units.suppress_refreshes", _refreshed(main, units) and main._xxi_scenery_points.size() == count - 1)
	units.reveal(slot)
	await process_frame
	_check("units.reveal_refreshes", _refreshed(main, units) and main._xxi_scenery_points.size() == count)
	# an ancestor moves every point without moving a unit's local position
	units.position = Vector3(5.0, 0.0, -3.0)
	await process_frame
	_check("units.a_moved_ancestor_refreshes", _refreshed(main, units))
	_check("units.ancestor_then_rests", _untouched(main))
	# an ancestor hidden: no unit is visible in the tree; shown: all are back
	units.visible = false
	await process_frame
	_check("units.a_hidden_ancestor_empties_the_points", _refreshed(main, units) and main._xxi_scenery_points.is_empty())
	units.visible = true
	await process_frame
	_check("units.a_shown_ancestor_restores_them", _refreshed(main, units) and main._xxi_scenery_points.size() == count)
	# a node removed, then the view rebuilt (the nodes are made anew; the same units stand in the same places)
	var gone: Node = units.get_child(0)
	units.remove_child(gone)
	gone.free()
	await process_frame
	_check("units.a_removed_node_refreshes", _refreshed(main, units) and main._xxi_scenery_points.size() == count - 1)
	units.build(world, {"prototypes": {}}, {})
	await process_frame
	var rebuilt: Variant = main._update_xxi_scenery_unit_points()
	_check("units.a_rebuild_restores_the_points", main._xxi_scenery_points == _reference(main, units)
		and main._xxi_scenery_points.size() == count and rebuilt is PackedVector2Array)
	# a new picture (the mirror replaced) and a delta
	main._resync_shown()
	main._xxi_scenery_points.append(MARK)
	var after_resync: Variant = main._update_xxi_scenery_unit_points()
	_check("units.a_new_picture_recomputes", after_resync is PackedVector2Array and not main._xxi_scenery_points.has(MARK)
		and main._xxi_scenery_points == _reference(main, units))
	main._apply_event({"kind": "z11_probe", "slot": -1, "payload": {}, "delta": {}})
	main._xxi_scenery_points.append(MARK)
	var after_event: Variant = main._update_xxi_scenery_unit_points()
	_check("units.an_event_recomputes", after_event is PackedVector2Array and not main._xxi_scenery_points.has(MARK)
		and main._xxi_scenery_points == _reference(main, units))
	# the layer's own consumer: the callback's answers drive the deck's uniforms at most eight at a time
	units.free()
	scenery.free()
	main.free()


## [method _check] for a precondition: false stops the part.
func _checkp(name: String, ok: bool) -> bool:
	_check(name, ok, CacheFixture.missing_hint())
	return ok


# --- the restyle rect ------------------------------------------------------------------------------------------------------

func _rect() -> void:
	var suite: Object = (load(SUITE) as GDScript).new()
	var dir: String = "user://xxi_z11_integration_%d" % OS.get_process_id()
	suite.set("_root", dir)
	suite.call("_write_packs")
	var good: String = dir.path_join("good")
	var cases: Array = [["_T_RS", 4, true, "no_rect"], ["_T_RR_ok", 3, false, "one_cell"],
		["_T_RR_ok5", 3, false, "extra_entries_ignored"]]
	for entry: Array in cases:
		var mission: String = str(entry[0])
		var want_count: int = DictRead.as_int(entry[1])
		var want_far: bool = entry[2] == true
		var tag: String = str(entry[3])
		var panels: Dictionary[String, MeshInstance3D] = {}
		var stage: RefCounted = suite.call("_rr_stage", panels)
		var scene_root: Node3D = stage.get("scene_root")
		var camera: Camera3D = stage.get("camera")
		root.add_child(scene_root)
		root.add_child(camera)
		var scenery: Node3D = stage.get("scenery")
		var layer: XxiScenery = XxiScenery.create(good, mission, scene_root, scenery, Callable(stage, "unit_points"))
		if _checkp("rect.%s_layer_made" % tag, layer != null):
			layer.set_active(true)
			var far_has: bool = panels["wall2"].get_surface_override_material(0) != null
			_check("rect.%s_restyles_the_surfaces_that_meet_it" % tag, layer.restyled == want_count and far_has == want_far,
				"restyled %d, the far panel %s" % [layer.restyled, far_has])
			layer.set_active(false)
			_check("rect.%s_off_restores" % tag, panels["wall"].get_surface_override_material(0) == null
				and panels["wall2"].get_surface_override_material(0) == null)
		root.remove_child(camera)
		root.remove_child(scene_root)
		camera.free()
		scene_root.free()
	suite.call("_remove_tree", dir)
