extends TestSuite

## Oracle boundary: specification-only. Sprint 174 (Z11) cached the unit points the scenery's key shadows read: [UnitsView] keeps a
## dirty flag ([method UnitsView.take_scenery_unit_points_dirty]) that a moved, shown, hidden, added or removed unit node, or a
## new picture, sets, and [method SliceMain._update_xxi_scenery_unit_points] recomputes only when it was set. What is checked
## here is the half that needs no scene tree (these suites run before the root enters it, so a node is never "inside the tree"):
## * **The flag.** Dirty at the start, clear after it is taken, set again by an invalidation (and by a node's own signal).
## * **Opt-in.** Only a view built with `track_scenery_unit_points` makes watched unit nodes; the default makes plain ones.
## * **The callback.** No view: null. A taken flag with no unit in the tree: nothing to draw and nothing changed (null), and a
##   clean flag does not recompute (a marker planted in the cache survives).
## * **The mirror.** A new picture ([method SliceMain._resync_shown]) and an applied event invalidate the flag, but only while the
##   scenery layer exists (a flags-off run never touches the view's flag).
## What moving, showing, hiding or removing a unit does to the points is checked in the tree, by `tests/xxi_z11_integration.gd`
## (`godot --path godot --script res://tests/xxi_z11_integration.gd`).

const XxiScenery = preload("res://game/xxi_scenery.gd")

const MISSION: String = "_C_141"


func run(h: TestHarness) -> void:
	h.begin("xxi_unit_points", TestHarness.ORACLE_SPEC)
	_flag(h)
	_tracking(h)
	_callback(h)
	_mirror(h)


func _flag(h: TestHarness) -> void:
	var units: UnitsView = UnitsView.new()
	h.equal("flag.tracking_off_by_default", units.track_scenery_unit_points, false)
	h.equal("flag.dirty_at_the_start", units.take_scenery_unit_points_dirty(), true, "nothing was ever answered")
	h.equal("flag.clear_after_taking", units.take_scenery_unit_points_dirty(), false, "taking it clears it")
	units.invalidate_scenery_unit_points()
	h.equal("flag.invalidate_sets_it", units.take_scenery_unit_points_dirty(), true)
	h.equal("flag.and_it_clears_again", units.take_scenery_unit_points_dirty(), false)
	units.free()


## A unit view over the mission's world, built the way [method SliceMain._build] does with no look pack (capsules for bodies).
func _view(h: TestHarness, world: World, track: bool, tag: String) -> UnitsView:
	var units: UnitsView = UnitsView.new()
	units.track_scenery_unit_points = track
	units.build(world, {"prototypes": {}}, {})
	h.check("%s.units_built" % tag, units.get_child_count() > 0, "the mission has drawn units")
	return units


func _tracking(h: TestHarness) -> void:
	var loaded: Dictionary = CacheFixture.load_mission(MISSION)
	if not h.check("tracking.mission_in_the_cache", not loaded.is_empty(), CacheFixture.missing_hint()):
		return
	var world: World = loaded["world"]
	var plain: UnitsView = _view(h, world, false, "plain")
	var watched: UnitsView = _view(h, world, true, "watched")
	var plain_kinds: Array = []
	var watched_kinds: Array = []
	for node: Node in plain.get_children():
		plain_kinds.append(node is UnitsView.SceneryUnit)
	for node: Node in watched.get_children():
		watched_kinds.append(node is UnitsView.SceneryUnit)
	h.equal("tracking.default_nodes_are_plain", plain_kinds.has(true), false, "flags off: the nodes are what they always were")
	h.equal("tracking.opt_in_nodes_are_watched", [watched_kinds.has(false), watched_kinds.size() == plain_kinds.size()],
		[false, true], "every unit node of the view is a SceneryUnit, the same units")
	var first: UnitsView.SceneryUnit = watched.get_child(0) as UnitsView.SceneryUnit
	if h.check("tracking.first_node", first != null):
		h.check("tracking.node_signal_reaches_the_flag", first.point_changed.is_connected(watched.invalidate_scenery_unit_points))
		h.check("tracking.node_notifies_local_transform", first.is_local_transform_notification_enabled())
		var _taken: bool = watched.take_scenery_unit_points_dirty()
		h.equal("tracking.clean_before_the_signal", watched.take_scenery_unit_points_dirty(), false)
		first.point_changed.emit()
		h.equal("tracking.a_node_signal_sets_the_flag", watched.take_scenery_unit_points_dirty(), true)
	plain.free()
	watched.free()


func _callback(h: TestHarness) -> void:
	var loaded: Dictionary = CacheFixture.load_mission(MISSION)
	if loaded.is_empty():
		return
	var world: World = loaded["world"]
	var main: SliceMain = SliceMain.new()
	main.world = world
	h.equal("callback.no_view_no_answer", main._update_xxi_scenery_unit_points(), null)
	var units: UnitsView = _view(h, world, true, "callback")
	main._units = units
	# not in the tree: no node counts as shown, so the first answer is "nothing to draw, nothing changed"
	h.equal("callback.first_answer_without_a_tree", [main._update_xxi_scenery_unit_points(), main._xxi_scenery_points.size()],
		[null, 0], "nothing is inside the tree; an empty set against an empty cache is no change")
	# a marker in the cache survives while the flag is clear, and goes when the flag is set (the cache is recomputed)
	main._xxi_scenery_points.append(Vector2(123.0, 456.0))
	h.equal("callback.clean_flag_does_not_recompute", [main._update_xxi_scenery_unit_points(), main._xxi_scenery_points],
		[null, PackedVector2Array([Vector2(123.0, 456.0)])], "the marker is still there")
	units.invalidate_scenery_unit_points()
	var answer: Variant = main._update_xxi_scenery_unit_points()
	h.equal("callback.invalidated_recomputes", [answer is PackedVector2Array, main._xxi_scenery_points.size()], [true, 0],
		"the stale marker is dropped (the count fell: a change)")
	h.equal("callback.and_is_clean_again", main._update_xxi_scenery_unit_points(), null)
	units.free()
	main.free()


func _mirror(h: TestHarness) -> void:
	var loaded: Dictionary = CacheFixture.load_mission(MISSION)
	if loaded.is_empty():
		return
	var world: World = loaded["world"]
	var main: SliceMain = SliceMain.new()
	main.world = world
	var units: UnitsView = _view(h, world, true, "mirror")
	main._units = units
	var _taken: bool = units.take_scenery_unit_points_dirty()
	main._resync_shown()
	h.equal("mirror.resync_without_the_layer_leaves_the_flag", units.take_scenery_unit_points_dirty(), false,
		"flags off: the view is never told")
	var scenery: XxiScenery = XxiScenery.new()
	main._xxi_scenery = scenery
	main._resync_shown()
	h.equal("mirror.resync_with_the_layer_sets_the_flag", units.take_scenery_unit_points_dirty(), true)
	var event: Dictionary = {"kind": "z11_probe", "slot": -1, "payload": {}, "delta": {}}
	main._apply_event(event)
	h.equal("mirror.event_with_the_layer_sets_the_flag", units.take_scenery_unit_points_dirty(), true,
		"a delta can change the occupied slots before the view is rebuilt")
	main._xxi_scenery = null
	main._apply_event(event)
	h.equal("mirror.event_without_the_layer_leaves_the_flag", units.take_scenery_unit_points_dirty(), false)
	scenery.free()
	units.free()
	main.free()
