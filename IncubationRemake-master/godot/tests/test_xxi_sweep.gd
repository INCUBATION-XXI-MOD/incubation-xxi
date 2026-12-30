extends TestSuite

## Oracle boundary: specification-only. Phase 4a (recovery): the XXI look's pre-draw pass ([method XxiLighting._sweep_begin]).
## For a few frames after the shader warm-up the camera is put over the whole map, a black cover over the screen, so the
## driver's first draw of everything a fight will show is paid in the load and not in the fight's first shots; then the camera
## is given back exactly. The plan and the cover's input rule need no running scene; the real pass needs a live tree.
## * **The plan.** [method XxiLighting.sweep_plan]: nothing for a map without cells; a fixed small number of views whatever the
##   map's size; every view keeps the mission camera's own tilt and height (a grid view is the camera moved over a cell) and
##   looks at a cell of the map.
## * **The switch.** `--xxi-off=sweep` is a known part; with it (or with no camera in the tree) the pass does not start.
## * **Given back.** A pass run through to its end, or cut short by `set_active(false)`, leaves the camera and the rig's six
##   numbers (goals included) as they were, takes its cover and its light away, and chooses the lamps and shadows again for
##   the camera given back; it waits for a current camera and a shown scene.
## * **Input.** With a live tree, events pushed through a private viewport to a stand-in for SliceMain.
## The frames a real mission draws with it, and that the first visible frame and the reference frames stay byte-identical,
## are checked by `qa/audit_recovery/proof_stalls`.

const FOV: float = 75.0
const FAR: float = 400.0


func run(h: TestHarness) -> void:
	h.begin("xxi_sweep", TestHarness.ORACLE_SPEC)
	_plan(h)
	_switch(h)
	_restore(h)
	_compass(h)
	_cover_input(h)
	_pass(h)


func _home() -> Transform3D:
	var eye: Vector3 = Vector3(22.0, 11.8, -8.0)
	return Transform3D(Basis.looking_at(Vector3(0.74, -0.53, 0.42), Vector3.UP), eye)


func _plan(h: TestHarness) -> void:
	var home: Transform3D = _home()
	var target: Vector3 = Vector3(18.0, 0.0, -6.0)
	var none: Array[Transform3D] = XxiLighting.sweep_plan(Vector2i.ZERO, home, target, 14.0)
	h.equal("plan.no_cells_no_views", none.size(), 0)
	var cells: Vector2i = Vector2i(30, 20)
	var grid: Array[Transform3D] = XxiLighting.sweep_plan(cells, home, target, 14.0)
	h.check("plan.grid_not_empty", grid.size() > 0)
	h.check("plan.grid_fixed_small_number", grid.size() <= XxiLighting.SWEEP_MAX_VIEWS, "%d views" % grid.size())
	var same_tilt: bool = true
	var inside: bool = true
	var hi: Vector2 = Vector2(float(cells.x - 1) * WorldSpace.FIELD_METRES, 0.0)
	var lo: Vector2 = Vector2(0.0, -float(cells.y - 1) * WorldSpace.FIELD_METRES)
	for view: Transform3D in grid:
		same_tilt = same_tilt and view.basis.is_equal_approx(home.basis) and is_equal_approx(view.origin.y, home.origin.y)
		# The cell it looks at: the view's shift of the target.
		var looked: Vector2 = Vector2(target.x + view.origin.x - home.origin.x, target.z + view.origin.z - home.origin.z)
		inside = inside and looked.x >= lo.x - 0.001 and looked.x <= hi.x + 0.001 and looked.y >= lo.y - 0.001 \
			and looked.y <= hi.y + 0.001
	h.check("plan.grid_keeps_the_cameras_tilt_and_height", same_tilt)
	h.check("plan.grid_looks_at_the_map", inside)
	var huge: Array[Transform3D] = XxiLighting.sweep_plan(Vector2i(400, 400), home, target, 1.0)
	h.check("plan.fixed_number_on_a_huge_map", huge.size() > 0 and huge.size() <= XxiLighting.SWEEP_MAX_VIEWS,
		"%d views" % huge.size())
	var again: Array[Transform3D] = XxiLighting.sweep_plan(cells, home, target, 14.0)
	var identical: bool = again.size() == grid.size()
	for i: int in mini(again.size(), grid.size()):
		identical = identical and again[i] == grid[i]
	h.check("plan.deterministic", identical)


func _switch(h: TestHarness) -> void:
	h.check("switch.sweep_is_a_known_off_part", XxiLighting.OFF_PARTS.has(XxiLighting.OFF_SWEEP))
	var parsed: PackedStringArray = XxiLighting.off_from_args(PackedStringArray([XxiLighting.OFF_ARG + XxiLighting.OFF_SWEEP]))
	h.check("switch.parsed_from_the_argument", parsed.has(XxiLighting.OFF_SWEEP))
	# No camera in a tree: nothing starts, whatever else is set.
	var bare: XxiLighting = XxiLighting.new()
	bare._map_cells = Vector2i(30, 20)
	bare._sweep_begin()
	h.equal("switch.no_camera_no_pass", bare._sweep_at, -1)
	bare.free()


func _restore(h: TestHarness) -> void:
	var rig: Node3D = Node3D.new()
	var camera: Camera3D = Camera3D.new()
	camera.fov = FOV
	camera.far = FAR
	rig.add_child(camera)
	camera.transform = _home()
	var made: XxiLighting = XxiLighting.new()
	made._camera = camera
	made._map_cells = Vector2i(30, 20)
	var before: Transform3D = camera.transform
	# The detached camera cannot start a pass, even in the exported runner -- and the camera stays.
	made._sweep_begin()
	h.equal("restore.untouched_outside_a_tree", camera.transform, before)
	# The end of a pass that never began changes nothing.
	made._sweep_end()
	h.equal("restore.end_without_begin_is_harmless", camera.transform, before)
	h.equal("restore.no_cover_left", made._sweep_cover, null)
	# The cover takes the mouse (round 3): a click under the black screen must not reach the game.
	var cover: CanvasLayer = XxiLighting.sweep_cover()
	var black: ColorRect = cover.get_child(0) as ColorRect
	h.check("cover.takes_the_mouse", black != null and black.mouse_filter == Control.MOUSE_FILTER_STOP)
	h.equal("cover.above_the_interface", cover.layer, 120)
	cover.free()
	made.free()
	rig.free()


## The suite runs outside the tree. Record the actual camera at the radar call
## instead of relying on viewport projection, which needs a running scene.
class SweepRadar extends Radar:
	var source_camera: Camera3D = null
	var requests: int = 0
	var sampled: Transform3D = Transform3D.IDENTITY

	func refresh(world: World, selected: int, north: Vector2, east: Vector2,
			bands: Dictionary[Vector2i, int], current_player: int) -> void:
		requests += 1
		sampled = source_camera.transform
		super.refresh(world, selected, north, east, bands, current_player)


func _compass(h: TestHarness) -> void:
	var game: SliceMain = SliceMain.new()
	game.world = TestFixtures.tiny_world()
	var rig: CameraRig = CameraRig.new()
	rig.setup(30, 20, PackedInt32Array(), 48000)
	game._rig = rig
	var radar: SweepRadar = SweepRadar.new()
	radar.setup(Art.new())
	radar.source_camera = rig.camera()
	game._hud = MissionHud.new()
	game._hud.radar = radar
	var made: XxiLighting = XxiLighting.new()
	made._camera = rig.camera()
	made.sweep_camera_restored.connect(game._on_sweep_camera_restored)
	made._sweep_end()
	h.equal("compass.no_pass", radar.requests, 0)
	# The rig settled under the cover, then the last view displaced its camera.
	made._sweep_home = rig.camera().transform
	made._sweep_started = Time.get_ticks_usec()
	made._sweep_views = [_home()]
	made._sweep_at = 0
	rig.set_now(Vector3i(8000, 16000, 12000), Vector3i(16000, 12000, 0))
	var settled: Transform3D = rig.camera().transform
	rig.camera().transform = made._sweep_views[0]
	made._sweep_end()
	h.equal("compass.one_refresh", radar.requests, 1)
	h.equal("compass.at_settled_view", radar.sampled, settled)
	h.equal("compass.four_letters", radar.marks.size(), 4)
	made._sweep_end()
	h.equal("compass.no_repeat", radar.requests, 1)
	# The node's exit from the tree is quiet; a pass cut short by `set_active(false)` is not (its camera is given back too).
	made._sweep_at = 0
	made._sweep_end(true)
	h.equal("compass.quiet_exit_no_refresh", radar.requests, 1)
	made._sweep_at = 0
	made._sweep_end()
	h.equal("compass.cancel_refreshes", radar.requests, 2)
	var _frames: int = rig.fly(rig.eye() + Vector3i(3200, 0, 0), rig.target())
	made._sweep_at = 0
	made._sweep_end()
	h.check("compass.flight_continues", rig.is_flying())
	h.equal("compass.no_refresh_in_flight", radar.requests, 2)
	made.free()
	radar.free()
	game._hud.free()
	rig.free()
	game.free()


class InputProbe extends Node3D:
	var received: Array[InputEvent] = []
	var flying: bool = false

	func is_flying() -> bool:
		return flying

	func _input(event: InputEvent) -> void:
		received.append(event)

	func send(events: Array[InputEvent]) -> void:
		received.clear()
		for event: InputEvent in events:
			get_viewport().push_input(event, true)


func _events() -> Array[InputEvent]:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	var repeat_key: InputEventKey = InputEventKey.new()
	repeat_key.keycode = KEY_LEFT
	repeat_key.pressed = true
	repeat_key.echo = true
	var key_up: InputEventKey = InputEventKey.new()
	key_up.keycode = KEY_ESCAPE
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	var button_up: InputEventJoypadButton = InputEventJoypadButton.new()
	button_up.button_index = JOY_BUTTON_A
	var motion: InputEventJoypadMotion = InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_X
	motion.axis_value = -0.75
	return [key, repeat_key, key_up, button, button_up, motion]


func _cover_input(h: TestHarness) -> void:
	var events: Array[InputEvent] = _events()
	var made: XxiLighting = XxiLighting.new()
	var cover: XxiLighting.SweepCover = XxiLighting.sweep_cover()
	made._sweep_cover = cover
	for i: int in events.size():
		h.check("input.covered_%d" % i, cover.blocks(events[i]))
	h.check("input.mouse_stays_with_rect", not cover.blocks(InputEventMouseButton.new()))
	h.check("input.touch_unchanged", not cover.blocks(InputEventScreenTouch.new()))
	made._sweep_end()
	for i: int in events.size():
		h.check("input.released_same_frame_%d" % i, not cover.blocks(events[i]))
	made.free()


## A rig, a probe standing in for SliceMain and a look that has a map, all in the live tree. Null when the suite runs before
## the root has entered the tree (then [method _pass] reports it, and the real pass is checked by `qa/audit_recovery`).
class Scene extends RefCounted:
	var holder: Node3D = null
	var probe: InputProbe = null
	var rig: CameraRig = null
	var look: XxiLighting = null
	var restored: Array[int] = [0]

	func free_all() -> void:
		holder.free()

	func counted() -> void:
		restored[0] += 1


func _scene(root: Window, off: PackedStringArray) -> Scene:
	var s: Scene = Scene.new()
	s.holder = Node3D.new()
	root.add_child(s.holder)
	s.probe = InputProbe.new()
	s.holder.add_child(s.probe)
	s.rig = CameraRig.new()
	s.rig.setup(30, 20, PackedInt32Array(), 48000)
	s.probe.add_child(s.rig)
	s.rig.camera().current = true
	var scenery: Node3D = Node3D.new()
	s.probe.add_child(scenery)
	s.look = XxiLighting.create(s.probe, scenery, {}, s.rig.camera(), Environment.new(),
		Vector3.ZERO, off, {"map_size": Vector2i(30, 20)})
	s.look.set_active(true)
	s.look.sweep_camera_restored.connect(s.counted)
	return s


func _pass(h: TestHarness) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or not tree.root.is_inside_tree():
		h.check("pass.live_tree_available_or_left_to_the_gates", true, "the root is not in the tree yet")
		return
	var events: Array[InputEvent] = _events()
	var quiet: PackedStringArray = PackedStringArray(["warmup", "materials", "fixtures", "ao", "lamps", XxiLighting.OFF_LIGHTS])
	# A save refused synchronously after world creation must leave the UI usable.
	var refused_off: PackedStringArray = quiet.duplicate()
	refused_off.remove_at(refused_off.find("warmup"))
	var refused: Scene = _scene(tree.root, refused_off)
	h.check("pass.refused_armed", refused.look._warm_scenery != null)
	refused.look.cancel_pending_load_cover()
	refused.look._process(0.0)
	h.check("pass.refused_no_cover", refused.look._warm_scenery == null and refused.look._warm_board == null
		and refused.look._warm_cover == null and not refused.look._sweep_pending and refused.look._sweep_at < 0)
	refused.probe.send(events)
	h.check("pass.refused_input", refused.probe.received == events)
	refused.free_all()
	# The warm-up left out: nothing covers, nothing is held back.
	var s: Scene = _scene(tree.root, quiet)
	for _frame: int in range(XxiLighting.WARM_FRAMES + 1):
		s.look._process(0.0)
	s.probe.send(events)
	h.check("pass.warmup_off_no_cover", s.look._sweep_cover == null and s.probe.received == events)
	# `--xxi-off=sweep`: the pass does not start and does not wait.
	s.look._off = PackedStringArray([XxiLighting.OFF_SWEEP])
	s.look._sweep_pending = true
	s.look._sweep_begin()
	h.check("pass.off_sweep_no_pass", s.look._sweep_cover == null and s.look._sweep_at == -1 and not s.look._sweep_pending)
	s.probe.send(events)
	h.check("pass.off_sweep_input_passes", s.probe.received == events)
	s.look._off = PackedStringArray()
	# A flying camera: left out, and the waiting ends.
	var start_eye: Vector3i = s.rig.eye()
	var start_target: Vector3i = s.rig.target()
	var _flight: int = s.rig.fly(start_eye + Vector3i(3200, 0, 0), start_target)
	s.look._sweep_pending = true
	s.look._sweep_begin()
	h.check("pass.flying_left_out", s.rig.is_flying() and s.look._sweep_cover == null and s.look._sweep_at == -1
		and not s.look._sweep_pending)
	s.rig.set_now(start_eye, start_target)
	# Finding 4: not the current camera, or the scene hidden: it waits.
	s.rig.camera().current = false
	s.look._sweep_pending = true
	s.look._sweep_begin()
	h.check("pass.waits_for_the_current_camera", s.look._sweep_at == -1 and s.look._sweep_pending and s.look._sweep_cover == null)
	s.rig.camera().current = true
	s.look.hide()
	s.look._process(0.0)
	h.check("pass.waits_for_the_shown_scene", s.look._sweep_at == -1 and s.look._sweep_pending)
	s.look.show()
	# A whole pass, started by the waiting itself.
	var camera: Camera3D = s.rig.camera()
	var before: Transform3D = camera.transform
	var eye: Vector3i = s.rig.eye()
	var target: Vector3i = s.rig.target()
	s.look._process(0.0)
	h.check("pass.starts_once_it_may", s.look._sweep_at == 0 and s.look._sweep_cover != null and not s.look._sweep_pending)
	var views: int = s.look._sweep_views.size()
	h.check("pass.first_view_set", camera.global_transform == s.look._sweep_views[0])
	s.probe.send(events)
	h.check("pass.input_held_back", s.probe.received.is_empty())
	var steps: int = 0
	while s.look._sweep_at >= 0 and steps < views + 4:
		s.look._process(0.0)
		steps += 1
	h.equal("pass.steps_are_the_views", steps, views)
	h.check("pass.cover_taken_off", s.look._sweep_cover == null and s.look._sweep_light == null)
	h.equal("pass.camera_given_back", camera.transform, before)
	h.check("pass.rig_numbers_kept", s.rig.eye() == eye and s.rig.target() == target and s.rig.eye_goal() == eye
		and s.rig.target_goal() == target and not s.rig.is_flying())
	h.equal("pass.compass_told_once", s.restored[0], 1)
	h.check("pass.shadows_chosen_for_the_given_back_camera",
		s.look._shadow_focus.distance_to(s.look._looked_at()) <= XxiLighting.REASSIGN_METRES)
	s.probe.send(events)
	h.check("pass.input_back", s.probe.received == events)
	# Finding 2: a flight asked for while the pass ran keeps its goal; nothing is snapped.
	s.look._sweep_pending = true
	s.look._process(0.0)
	var goal: Vector3i = eye + Vector3i(3200, 0, 0)
	var _frames: int = s.rig.fly(goal, target)
	while s.look._sweep_at >= 0 and steps < 3 * views:
		s.look._process(0.0)
		steps += 1
	h.check("pass.flight_goal_kept", s.rig.is_flying() and s.rig.eye_goal() == goal and s.rig.target_goal() == target)
	h.equal("pass.no_compass_in_flight", s.restored[0], 1)
	# Cut short by `set_active(false)`: cover gone, camera back, compass told.
	s.rig.set_now(eye, target)
	var settled: Transform3D = camera.transform
	s.look._sweep_pending = true
	s.look._process(0.0)
	h.check("pass.second_pass_covered", s.look._sweep_cover != null)
	s.look.set_active(false)
	h.check("pass.deactivated_cover_gone", s.look._sweep_cover == null and s.look._sweep_at == -1)
	h.equal("pass.deactivated_camera_back", camera.transform, settled)
	h.equal("pass.deactivated_compass_told", s.restored[0], 2)
	s.probe.send(events)
	h.check("pass.deactivated_input_back", s.probe.received == events)
	# The node leaving the tree during a pass: given back, nobody told.
	s.look.set_active(true)
	s.look._sweep_pending = true
	s.look._process(0.0)
	h.check("pass.third_pass_covered", s.look._sweep_cover != null)
	s.probe.remove_child(s.look)
	h.equal("pass.exit_is_quiet", s.restored[0], 2)
	h.equal("pass.exit_camera_back", camera.transform, settled)
	s.look.free()
	s.free_all()
