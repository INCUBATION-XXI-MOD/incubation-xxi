extends TestSuite

## Oracle boundary: specification-only. Sprint 77's `--xxi-markers` experiment ([XxiMarkers]) is the remake's own
## presentation; what is checked is the contract that lets it ride dark:
## * **Off is off.** Without the flag nothing asks for it, and [GroundSprites] draws the own-cell frame as always;
##   the frame is left out only while the layer says it stands in for it.
## * **Roles from the world, read only.** The acting unit, its living drawn comrades, and the shown enemy under the
##   pointer when its cell carries a band -- only on the acting side's turn; reading them changes nothing.
## * **On the floor it stands on.** A marker lies at its cell's floor height (a raised cell too) plus the lift, and a
##   platform ride moves it with the deck.
## * **Steady.** The breath stays within its depth.
## * **Sprint 89, the guides from the game's own answers.** The reach is the move map's reachable cells, the path is
##   [method World.walk_path]'s walk over it (reading either leaves the world as it was); the outline is one line
##   round the area (small holes left out, diagonal neighbours kept apart); each part leaves with its `--xxi-off=`
##   name, and with all four off the layer lays exactly sprint 79's quads; the guides wait while held.


func run(h: TestHarness) -> void:
	h.begin("xxi_markers", TestHarness.ORACLE_SPEC)
	_flag(h)
	_roles(h)
	_placing(h)
	_breath(h)
	_plate_and_body(h)
	_raised_and_target(h)
	_own_cell_frame(h)
	_outline_geometry(h)
	_guides_from_the_game(h)
	_guides_laid(h)


func _flag(h: TestHarness) -> void:
	h.check("flag.not_given", not XxiMarkers.requested(PackedStringArray(["--xxi-light", "--xxi-units", "--xxi-fx"])))
	h.check("flag.given", XxiMarkers.requested(PackedStringArray([XxiMarkers.ARG])))
	h.check("flag.suites_run_without_it", not XxiMarkers.requested(OS.get_cmdline_user_args()))


## Units: 0 acting (player 0, 3,3), 1 comrade (3,4), 2 enemy shown (5,5), 3 dead comrade (2,2), 4 enemy hidden (6,6),
## 5 comrade on a raised cell (1,1, height 3200).
func _world() -> World:
	var units: Array = [TestFixtures.unit(0, 3, 3), TestFixtures.unit(1, 3, 4), TestFixtures.unit(2, 5, 5, 0, 1),
		TestFixtures.unit(3, 2, 2, 0, 0, 4, 0, [], 0, 0, 0, 0), TestFixtures.unit(4, 6, 6, 0, 1, 4, Fog.HIDDEN),
		TestFixtures.unit(5, 1, 1)]
	var heights: Array = []
	for i: int in range(49):
		heights.append(3200 if i == 1 * 7 + 1 else 0)
	return World.create(TestFixtures.map_document(7, 7, units, [], heights), TestFixtures.balance(), 1.0)


func _roles(h: TestHarness) -> void:
	var world: World = _world()
	var before: String = world.canonical_hash_hex()
	var bands: Dictionary[Vector2i, int] = {Vector2i(5, 5): 33, Vector2i(6, 6): 31}
	var roles: Dictionary[int, int] = XxiMarkers.roles_for(world, 0, Vector2i(5, 5), bands, 0)
	h.equal("roles.aim", roles, _typed({0: XxiMarkers.ROLE_ACTING, 1: XxiMarkers.ROLE_SQUAD, 5: XxiMarkers.ROLE_SQUAD,
		2: XxiMarkers.ROLE_TARGET}), "acting, two living comrades, the banded enemy under the pointer")
	h.check("roles.dead_comrade_unmarked", not roles.has(3), str(roles))
	h.equal("roles.pointer_off_the_enemy", XxiMarkers.roles_for(world, 0, Vector2i(4, 4), bands, 0),
		_typed({0: XxiMarkers.ROLE_ACTING, 1: XxiMarkers.ROLE_SQUAD, 5: XxiMarkers.ROLE_SQUAD}), "no target ring")
	h.equal("roles.hidden_enemy_not_targeted",
		XxiMarkers.roles_for(world, 0, Vector2i(6, 6), bands, 0).has(4), false, "a band over a hidden unit")
	h.equal("roles.no_band_no_target",
		XxiMarkers.roles_for(world, 0, Vector2i(5, 5), {} as Dictionary[Vector2i, int], 0).has(2), false, "")
	h.equal("roles.pointer_on_a_comrade",
		XxiMarkers.roles_for(world, 0, Vector2i(3, 4), {Vector2i(3, 4): 33} as Dictionary[Vector2i, int], 0)[1],
		XxiMarkers.ROLE_SQUAD, "a comrade never takes the creature ring")
	h.equal("roles.other_sides_turn", XxiMarkers.roles_for(world, 0, Vector2i(5, 5), bands, 1).size(), 0, "")
	var contact: World = _world()
	var _blip: bool = contact.apply_unit_record(2, {"visibility": Fog.CONTACT})
	h.check("roles.contact_not_targeted", not XxiMarkers.roles_for(contact, 0, Vector2i(5, 5), bands, 0).has(2),
		"a detected blip takes no creature ring")
	h.equal("roles.nothing_selected", XxiMarkers.roles_for(world, -1, Vector2i(5, 5), bands, 0).size(), 0, "")
	h.equal("roles.unknown_slot", XxiMarkers.roles_for(world, 99, Vector2i(5, 5), bands, 0).size(), 0, "")
	h.equal("roles.null_world", XxiMarkers.roles_for(null, 0, Vector2i(5, 5), bands, 0).size(), 0, "")
	h.equal("roles.read_only", world.canonical_hash_hex(), before, "reading the roles leaves the world as it was")


func _typed(pairs: Dictionary) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for key: Variant in pairs:
		out[DictRead.as_int(key)] = DictRead.as_int(pairs[key])
	return out


func _placing(h: TestHarness) -> void:
	var world: World = _world()
	var bands: Dictionary[Vector2i, int] = {Vector2i(5, 5): 33}
	var markers: XxiMarkers = XxiMarkers.new()
	markers.refresh(world, 0, Vector2i(5, 5), bands, 0)
	h.equal("place.inactive_draws_nothing", _quads(markers), 0, "the preset is not ENHANCED")
	markers.set_active(true)
	markers.refresh(world, 0, Vector2i(5, 5), bands, 0)
	h.equal("place.one_quad_per_role", _quads(markers), 4, str(markers.placed()))
	var plate: Dictionary = markers.plate_state()
	h.equal("plate.the_acting_units_name_and_points", [plate["name"], plate["points"]], ["UNIT 0", 4],
		"the name in capitals and view[mp], nothing else")
	h.equal("plate.hidden_without_a_camera", plate["visible"], false, "not in a tree: no camera, no plate")
	var target: ShaderMaterial = markers.material(XxiMarkers.ROLE_TARGET)
	h.equal("target.cut_round_the_1997_band", target.get_shader_parameter("gap_on"), 1.0, "")
	h.equal("target.cut_at_the_cells_mark_point", target.get_shader_parameter("gap_centre"),
		WorldSpace.cell_centre(5, 5, 0) + Vector3(0.0, GroundSprites.LIFT, 0.0), "")
	h.equal("place.placed", markers.placed(), XxiMarkers.roles_for(world, 0, Vector2i(5, 5), bands, 0), "")
	h.check("place.replaces_own_cell", markers.replaces_own_cell(), "")
	var raised: Node3D = markers.get_node_or_null("marker_5") as Node3D
	var flat: Node3D = markers.get_node_or_null("marker_0") as Node3D
	h.check("place.raised_cell", raised != null and is_equal_approx(raised.position.y,
		3200.0 / WorldSpace.WORLD_UNITS_PER_METRE + XxiMarkers.LIFT),
		str(raised.position if raised != null else Vector3.ZERO))
	h.check("place.floor_cell", flat != null and flat.position.is_equal_approx(
		WorldSpace.cell_centre(3, 3, 0) + Vector3(0.0, XxiMarkers.LIFT, 0.0)), "")
	h.equal("place.raised_point", XxiMarkers.floor_point(world, Vector2i(1, 1)),
		WorldSpace.cell_centre(1, 1, 3200) + Vector3(0.0, XxiMarkers.LIFT, 0.0), "")
	var unshadowed: int = 0
	var meshes: int = 0
	for child: Node in markers.get_children():
		var quad: MeshInstance3D = child as MeshInstance3D
		if quad != null:
			meshes += 1
		if quad != null and quad.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			unshadowed += 1
	h.equal("place.no_shadows", unshadowed, meshes, "every quad and guide (sprint 89: %d meshes)" % meshes)
	h.check("place.after_the_occlusion_pass",
		markers.material(XxiMarkers.ROLE_ACTING).render_priority > XxiUnits.PRIORITY_AO, "")
	var one_field: Vector3i = Vector3i(WorldSpace.WORLD_UNITS_PER_FIELD, 0, 0)
	h.equal("place.ride_moves", markers.shift_cells([Vector2i(3, 3)] as Array[Vector2i], one_field), 2,
		"the acting disc and (sprint 89) its dashed line")
	h.check("place.ride_moved_a_field", flat != null and flat.position.is_equal_approx(
		WorldSpace.cell_centre(3, 3, 0) + Vector3(WorldSpace.FIELD_METRES, XxiMarkers.LIFT, 0.0)), "")
	h.equal("place.ride_elsewhere", markers.shift_cells([Vector2i(0, 6)] as Array[Vector2i], one_field), 0, "")
	markers.refresh(world, 0, Vector2i(4, 4), bands, 0)
	h.equal("target.no_target_no_cut", markers.material(XxiMarkers.ROLE_TARGET).get_shader_parameter("gap_on"), 0.0, "")
	markers.refresh(world, -1, Vector2i(5, 5), bands, 0)
	h.check("place.no_disc_keeps_the_frame", not markers.replaces_own_cell(), "nothing selected: the 1997 frame stays")
	markers.refresh(world, 0, Vector2i(5, 5), bands, 1)
	h.check("place.other_turn_keeps_the_frame", not markers.replaces_own_cell(), "")
	markers.refresh(world, 0, Vector2i(5, 5), bands, 0)
	markers.set_active(false)
	h.check("place.off_hides", not markers.visible and not markers.replaces_own_cell(), "")
	markers.refresh(world, 0, Vector2i(5, 5), bands, 0)
	h.equal("place.off_draws_nothing", markers.placed().size(), 0, "")
	markers.free()


## The units' marker quads (sprint 89's guides and dashed line are counted apart).
func _quads(markers: XxiMarkers) -> int:
	var count: int = 0
	for child: Node in markers.get_children():
		if child is MeshInstance3D and String(child.name).begins_with("marker_"):
			count += 1
	return count


## Sprint 78: the plate's rules and the creature ring's seat.
func _plate_and_body(h: TestHarness) -> void:
	var area: Rect2 = Rect2(100.0, 50.0, 1000.0, 600.0)
	h.equal("plate.full_inside", XxiMarkerPlate.edge_alpha(Vector2(600.0, 350.0), area, 0.06), 1.0, "")
	h.equal("plate.none_outside", XxiMarkerPlate.edge_alpha(Vector2(600.0, 20.0), area, 0.06), 0.0, "")
	h.check("plate.fades_at_the_edge", is_equal_approx(
		XxiMarkerPlate.edge_alpha(Vector2(118.0, 350.0), area, 0.06), 0.5), "18 px in of a 36 px margin")
	h.check("plate.pips", XxiMarkerPlate.as_pips(1) and XxiMarkerPlate.as_pips(XxiMarkerPlate.MAX_PIPS)
		and not XxiMarkerPlate.as_pips(0) and not XxiMarkerPlate.as_pips(XxiMarkerPlate.MAX_PIPS + 1),
		"1..8 as pips, none or many as a numeral")
	var plate: XxiMarkerPlate = XxiMarkerPlate.new()
	plate.set_unit("Sgt. Bratt", -2)
	h.equal("plate.capitals_and_no_negative", [plate.text, plate.points], ["SGT. BRATT", 0], "")
	h.check("plate.font_is_inter", XxiMarkerPlate.plate_font() is FontVariation, "the shipped Inter, not the fallback")
	plate.free()
	h.equal("body.no_body_no_box", XxiMarkers.body_box(null), AABB(), "")
	var body: Node3D = Node3D.new()
	var part: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(2.0, 1.0, 0.6)
	part.mesh = mesh
	part.position = Vector3(0.7, 0.5, 0.0)
	body.add_child(part)
	var box: AABB = XxiMarkers.body_box(body)
	h.check("body.box_is_the_parts", box.get_center().is_equal_approx(Vector3(0.7, 0.5, 0.0))
		and box.size.is_equal_approx(Vector3(2.0, 1.0, 0.6)), str(box))
	h.check("body.ring_from_the_footprint", is_equal_approx(XxiMarkers.target_radius(box),
		maxf(1.0 * XxiMarkers.TARGET_RING_SHARE, XxiMarkers.TARGET_RING_MIN)), "")
	h.equal("body.ring_bounds", [XxiMarkers.target_radius(AABB(Vector3.ZERO, Vector3(0.1, 1.0, 0.1))),
		XxiMarkers.target_radius(AABB(Vector3.ZERO, Vector3(9.0, 1.0, 9.0)))],
		[XxiMarkers.TARGET_RING_MIN, XxiMarkers.TARGET_RING_MAX], "")
	# Through an intermediate joint, and a hidden part left out.
	var joint: Node3D = Node3D.new()
	joint.position = Vector3(0.0, 0.0, 1.0)
	body.add_child(joint)
	var hand: MeshInstance3D = MeshInstance3D.new()
	hand.mesh = mesh
	hand.position = Vector3(0.0, 0.0, 1.0)
	joint.add_child(hand)
	var hidden: MeshInstance3D = MeshInstance3D.new()
	hidden.mesh = mesh
	hidden.position = Vector3(50.0, 0.0, 0.0)
	hidden.visible = false
	body.add_child(hidden)
	body.position = Vector3(10.0, 0.0, 0.0)
	var walked: AABB = XxiMarkers.body_box(body)
	h.check("body.through_joints_and_without_hidden_parts",
		walked.end.z > 2.2 and walked.end.x < 12.0 and walked.position.x > 8.0, str(walked))
	body.free()
	h.check("plate.fade_from_the_plates_side", XxiMarkerPlate.edge_alpha(Vector2(160.0, 350.0), area, 0.06, 50.0)
		< 0.5 and XxiMarkerPlate.edge_alpha(Vector2(160.0, 350.0), area, 0.06) == 1.0, "")
	# The creature ring's radius goes back to its look on a refresh.
	var world: World = _world()
	var markers: XxiMarkers = XxiMarkers.new()
	markers.set_active(true)
	markers.material(XxiMarkers.ROLE_TARGET).set_shader_parameter("ring_radius", 1.4)
	markers.refresh(world, 0, Vector2i(5, 5), {Vector2i(5, 5): 33} as Dictionary[Vector2i, int], 0)
	h.equal("target.radius_reset", markers.material(XxiMarkers.ROLE_TARGET).get_shader_parameter("ring_radius"),
		XxiMarkers.LOOKS[XxiMarkers.ROLE_TARGET]["ring_radius"], "no body here: the look's own radius")
	markers.free()


## Sprint 79: the acting disc fitted on a raised top, the cells standing in front, the creature ring's shader.
func _raised_and_target(h: TestHarness) -> void:
	var world: World = _world()
	var before: String = world.canonical_hash_hex()
	var open: Dictionary = XxiMarkers.surroundings(world, Vector2i(4, 4))
	h.equal("raised.open_floor", [open["raised"], open["raised_mask"]], [false, 0],
		"nothing higher or lower within two cells of 4,4")
	var top: Dictionary = XxiMarkers.surroundings(world, Vector2i(1, 1))
	h.equal("raised.top", [top["raised"], top["raised_mask"]], [true, 0], "1,1 stands 2 m over its neighbours")
	var beside: Dictionary = XxiMarkers.surroundings(world, Vector2i(2, 2))
	h.equal("raised.block_in_front", [beside["raised"], beside["raised_mask"]], [false, 1 << ((-1 + 2) + 5 * (2 - -1))],
		"1,1 is the cell dx -1, dy -1 from 2,2: Godot ix -1, iz +1")
	h.equal("raised.off_the_map", XxiMarkers.surroundings(world, Vector2i(-4, 0))["raised_mask"], 0, "")
	var markers: XxiMarkers = XxiMarkers.new()
	markers.set_active(true)
	var acting: ShaderMaterial = markers.material(XxiMarkers.ROLE_ACTING)
	var nowhere: Vector2i = Vector2i(-1, -1)
	var no_bands: Dictionary[Vector2i, int] = {}
	markers.refresh(world, 5, nowhere, no_bands, 0)
	h.check("raised.fitted_on_the_top",
		DictRead.as_float(acting.get_shader_parameter("ring_radius")) == XxiMarkers.RAISED_FIT["ring_radius"]
		and DictRead.as_float(acting.get_shader_parameter("fill")) == XxiMarkers.RAISED_FIT["fill"], "")
	h.check("raised.fit_inside_the_cell", XxiMarkers.RAISED_FIT["ring_radius"] + 0.1 < WorldSpace.FIELD_METRES * 0.5, "")
	markers.refresh(world, 0, nowhere, no_bands, 0)
	h.check("raised.own_look_on_the_floor",
		DictRead.as_float(acting.get_shader_parameter("ring_radius"))
		== DictRead.as_float(XxiMarkers.LOOKS[XxiMarkers.ROLE_ACTING]["ring_radius"])
		and DictRead.as_int(acting.get_shader_parameter("raised_mask"))
		== DictRead.as_int(XxiMarkers.surroundings(world, Vector2i(3, 3))["raised_mask"]),
		"3,3 is on the floor; 1,1 (two cells off) is its one raised block")
	h.equal("raised.read_only", world.canonical_hash_hex(), before, "")
	h.equal("target.own_shader", [acting.shader.resource_path,
		markers.material(XxiMarkers.ROLE_TARGET).shader.resource_path],
		[XxiMarkers.SHADER, XxiMarkers.SHADER_TARGET], "the creature ring is drawn through what stands in front")
	h.check("target.only_it_reads_through", DictRead.as_float(XxiMarkers.LOOKS[XxiMarkers.ROLE_TARGET]["ghost"]) > 0.0
		and not XxiMarkers.LOOKS[XxiMarkers.ROLE_ACTING].has("ghost")
		and not XxiMarkers.LOOKS[XxiMarkers.ROLE_SQUAD].has("ghost"), "")
	markers.free()


func _breath(h: TestHarness) -> void:
	var low: float = 1.0
	var high: float = 0.0
	for i: int in range(200):
		var b: float = XxiMarkers.breath_at(float(i) * XxiMarkers.BREATH_SECONDS / 200.0)
		low = minf(low, b)
		high = maxf(high, b)
	h.check("breath.within_depth", high <= 1.0 and low >= 1.0 - XxiMarkers.BREATH_DEPTH - 1e-6,
		"%.4f..%.4f" % [low, high])
	h.check("breath.slow", XxiMarkers.BREATH_SECONDS >= 2.0, "a breath, not a blink")


func _own_cell_frame(h: TestHarness) -> void:
	var loaded: Dictionary = CacheFixture.load_mission("_C_140")
	if loaded.is_empty():
		h.check("own_cell.cache", false, "no _C_140 in the cache")
		return
	var world: World = loaded["world"]
	var art: Art = Art.open(CacheFixture.paths())
	var slot: int = -1
	for s: int in world.unit_slots():
		if slot < 0 and DictRead.as_int(world.unit_view(s)["player"]) == 0:
			slot = s
	var query: MoveMapResult = world.submit_move_query(MoveQueryCommand.create(slot))
	var view: Dictionary = world.unit_view(slot)
	var own: Vector2i = Vector2i(DictRead.as_int(view["x"]), DictRead.as_int(view["y"]))
	var ground: GroundSprites = GroundSprites.new()
	var nowhere: Vector2i = Vector2i(-1, -1)
	h.check("own_cell.default_off", not ground.hide_own_cell, "")
	ground.refresh(art, world, slot, query, nowhere, {}, 0, false)
	h.check("own_cell.drawn_by_default", ground.drawn_at(own).has(["mp", HudTables.PATH_FRAME]),
		str(ground.drawn_at(own)))
	var count: int = ground.get_child_count()
	ground.hide_own_cell = true
	ground.refresh(art, world, slot, query, nowhere, {}, 0, false)
	h.check("own_cell.left_out", not ground.drawn_at(own).has(["mp", HudTables.PATH_FRAME]),
		str(ground.drawn_at(own)))
	h.equal("own_cell.only_that_mark", ground.get_child_count(), count - 1, "")
	# The pointer over the own cell still takes its frame.
	ground.refresh(art, world, slot, query, own, {}, 0, false)
	h.check("own_cell.pointer_frame_stays", ground.drawn_at(own).has(["mp", HudTables.HOVER_FRAME]),
		str(ground.drawn_at(own)))
	ground.free()


func _cells(list: Array) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	for c: Variant in list:
		var cell: Vector2i = c
		out[cell] = true
	return out


func _areas(loops: Array[PackedVector2Array]) -> Array[float]:
	var out: Array[float] = []
	for loop: PackedVector2Array in loops:
		out.append(XxiMarkerGuides.signed_area(loop))
	out.sort()
	return out


## Sprint 89: the outline's geometry alone.
func _outline_geometry(h: TestHarness) -> void:
	var one: Array[PackedVector2Array] = XxiMarkerGuides.outline_loops(_cells([Vector2i(0, 0)]))
	h.check("outline.one_cell", one.size() == 1 and one[0].size() == 4
		and is_equal_approx(XxiMarkerGuides.signed_area(one[0]), 1.0)
		and one[0].has(Vector2(-0.5, -0.5)) and one[0].has(Vector2(0.5, 0.5)), str(one))
	var ell: Array[PackedVector2Array] = XxiMarkerGuides.outline_loops(_cells([Vector2i(0, 0), Vector2i(1, 0),
		Vector2i(2, 0), Vector2i(0, 1)]))
	h.check("outline.corners_only", ell.size() == 1 and ell[0].size() == 6
		and is_equal_approx(XxiMarkerGuides.signed_area(ell[0]), 4.0), "an L of four cells: six corners, area 4")
	var ring: Array = []
	for y: int in 3:
		for x: int in 3:
			if x != 1 or y != 1:
				ring.append(Vector2i(x, y))
	h.equal("outline.small_hole_left_out", _areas(XxiMarkerGuides.outline_loops(_cells(ring))), [9.0] as Array[float],
		"a comrade's cell inside the reach: one line round the area")
	var wide: Array = []
	for y: int in 5:
		for x: int in 5:
			if x == 0 or y == 0 or x == 4 or y == 4:
				wide.append(Vector2i(x, y))
	h.equal("outline.large_hole_kept", _areas(XxiMarkerGuides.outline_loops(_cells(wide))),
		[-9.0, 25.0] as Array[float], "a 3x3 block inside: its own (clockwise) loop")
	h.equal("outline.diagonal_apart", _areas(XxiMarkerGuides.outline_loops(_cells([Vector2i(0, 0), Vector2i(1, 1)]))),
		[1.0, 1.0] as Array[float], "two cells touching at a corner keep two loops")
	h.equal("outline.empty", XxiMarkerGuides.outline_loops(_cells([])).size(), 0, "")
	var square: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var inner: PackedVector2Array = XxiMarkerGuides.inset(square, 0.1)
	h.check("outline.inset_inwards", is_equal_approx(XxiMarkerGuides.signed_area(inner), 0.64)
		and inner[0].is_equal_approx(Vector2(0.1, 0.1)), str(inner))
	var big: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(4, 4), Vector2(0, 4)])
	var round_big: PackedVector2Array = XxiMarkerGuides.rounded(big, true, 0.3)
	var inside: bool = true
	var on_side: int = 0
	for p: Vector2 in round_big:
		inside = inside and p.x >= -1e-4 and p.y >= -1e-4 and p.x <= 4.0001 and p.y <= 4.0001
		if is_zero_approx(p.y) and p.x > 0.5 and p.x < 3.5:
			on_side += 1
	h.check("outline.rounded_corners_straight_sides", inside and on_side >= 2
		and not round_big.has(Vector2(0, 0)), "%d points on the bottom side" % on_side)
	var straight: PackedVector2Array = PackedVector2Array([Vector2(0, 0), Vector2(3, 0)])
	var cut: PackedVector2Array = XxiMarkerGuides.trimmed(straight, 0.5, 0.5)
	h.check("outline.trimmed", cut.size() == 2 and cut[0].is_equal_approx(Vector2(0.5, 0))
		and cut[1].is_equal_approx(Vector2(2.5, 0)), str(cut))
	h.equal("outline.trimmed_away", XxiMarkerGuides.trimmed(straight, 2.0, 1.5).size(), 0, "")
	var pieces: PackedVector2Array = XxiMarkerGuides.resampled(straight, false, 0.25)
	h.equal("outline.resampled", pieces.size(), 13, "3 cells in 0.25 pieces: 12 pieces")
	var line: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(4, 0, 0)])
	var mesh: ArrayMesh = XxiMarkerGuides.ribbon([line] as Array[PackedVector3Array], 0.3)
	var arrays: Array = mesh.surface_get_arrays(0) if mesh != null else []
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if not arrays.is_empty() else PackedVector2Array()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if not arrays.is_empty() else PackedVector3Array()
	h.check("outline.ribbon", verts.size() == 6 and uvs[0] == Vector2(-1.0, 0.0) and uvs[5] == Vector2(1.0, 4.0)
		and verts[1].is_equal_approx(Vector3(0, 0, -0.3)), "two sides, metres along, +1 on the left seen from above")
	h.equal("outline.no_ribbon", XxiMarkerGuides.ribbon([PackedVector3Array([Vector3.ZERO])] as Array[PackedVector3Array],
		0.3), null, "")


## Sprint 89: the reach and the path are the game's own values, read only.
func _guides_from_the_game(h: TestHarness) -> void:
	var world: World = _world()
	var query: MoveMapResult = world.submit_move_query(MoveQueryCommand.create(0))
	var before: String = world.canonical_hash_hex()
	var reach: Dictionary[Vector2i, bool] = XxiMarkerGuides.reach_cells(query, Vector2i(3, 3))
	var expected: Dictionary[Vector2i, bool] = {}
	for y: int in query.height:
		for x: int in query.width:
			if query.is_reachable(x, y):
				expected[Vector2i(x, y)] = true
	expected[Vector2i(3, 3)] = true
	h.check("guides.reach_is_the_fill", query.reachable_count() > 0 and reach == expected,
		"%d reachable cells and the soldier's own" % query.reachable_count())
	h.equal("guides.no_fill_no_reach", XxiMarkerGuides.reach_cells(null, Vector2i(3, 3)).size(), 0, "")
	var target: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in expected:
		if absi(c.x - 3) + absi(c.y - 3) >= 2 and target.x < 0:
			target = c
	var cells: Array[Vector2i] = XxiMarkerGuides.path_cells(world, query, 0, target)
	var walked: Dictionary = world.walk_path(query, 0, target.x, target.y)
	var indices: PackedInt32Array = walked["path"]
	var from_engine: Array[Vector2i] = []
	for k: int in range(indices.size() - 1, -1, -1):
		from_engine.append(Vector2i(indices[k] % 7, indices[k] / 7))
	h.check("guides.path_is_the_engines_walk", target.x >= 0 and cells.size() >= 3 and cells == from_engine
		and cells[0] == Vector2i(3, 3) and cells[cells.size() - 1] == target, "%s -> %s" % [target, cells])
	h.equal("guides.no_path_to_an_unreachable_cell", XxiMarkerGuides.path_cells(world, query, 0, Vector2i(6, 6)).size(),
		0, "the hidden enemy's cell")
	h.equal("guides.no_path_off_the_map", XxiMarkerGuides.path_cells(world, query, 0, Vector2i(-1, -1)).size(), 0, "")
	h.equal("guides.no_path_to_own_cell", XxiMarkerGuides.path_cells(world, query, 0, Vector2i(3, 3)).size(), 0, "")
	var line: PackedVector3Array = XxiMarkerGuides.path_line(world, cells, 1.05, 0.58, XxiMarkers.LIFT)
	h.check("guides.path_on_the_floor", line.size() >= 2 and is_equal_approx(line[0].y, XxiMarkers.LIFT)
		and line[0].distance_to(WorldSpace.cell_centre(3, 3, 0)) > 0.9, str(line[0] if line.size() > 0 else Vector3.ZERO))
	var lines: Array[PackedVector3Array] = XxiMarkerGuides.outline(world, reach, XxiMarkers.LIFT)
	h.check("guides.outline_closed", lines.size() >= 1 and lines[0][0].is_equal_approx(lines[0][lines[0].size() - 1]),
		"%d loops" % lines.size())
	h.equal("guides.read_only", world.canonical_hash_hex(), before, "the reach, the walk and the lines change nothing")


func _child_names(markers: XxiMarkers) -> Array[String]:
	var out: Array[String] = []
	for child: Node in markers.get_children():
		if child is MeshInstance3D:
			out.append(String(child.name))
	out.sort()
	return out


## Sprint 89: what the layer lays, each part's switch, the hold.
## Sprint 95: how far along x the points of *loop* that lie on the line y = *y* reach (0 with fewer than two).
func _run_on_line(loop: PackedVector2Array, y: float) -> float:
	var low: float = INF
	var high: float = -INF
	for point: Vector2 in loop:
		if absf(point.y - y) < 1e-4:
			low = minf(low, point.x)
			high = maxf(high, point.x)
	return high - low if high > low else 0.0


func _guides_laid(h: TestHarness) -> void:
	h.check("parts.known", XxiLighting.OFF_PARTS.has(XxiMarkers.OFF_REACH) and XxiLighting.OFF_PARTS.has(XxiMarkers.OFF_PATH)
		and XxiLighting.OFF_PARTS.has(XxiMarkers.OFF_FIRE) and XxiLighting.OFF_PARTS.has(XxiMarkers.OFF_HIDDEN), "")
	h.equal("parts.from_args", XxiMarkers.parts_off(PackedStringArray(["--xxi-off=ao,mkpath", "--xxi-off=mkfire,bogus"])),
		PackedStringArray(["mkpath", "mkfire"]), "the layer's own names only")
	var world: World = _world()
	var query: MoveMapResult = world.submit_move_query(MoveQueryCommand.create(0))
	var bands: Dictionary[Vector2i, int] = {Vector2i(5, 5): 33}
	var reachable: Vector2i = Vector2i(-1, -1)
	for y: int in 7:
		for x: int in 7:
			if reachable.x < 0 and query.is_reachable(x, y) and absi(x - 3) + absi(y - 3) >= 2:
				reachable = Vector2i(x, y)
	var markers: XxiMarkers = XxiMarkers.new()
	markers.set_active(true)
	markers.refresh(world, 0, reachable, bands, 0, query)
	var laid: Dictionary[String, int] = markers.laid()
	h.check("laid.reach_path_hidden", DictRead.as_int(laid.get(XxiMarkers.OFF_REACH, 0)) >= 1
		and DictRead.as_int(laid.get(XxiMarkers.OFF_PATH, 0)) == 1 and DictRead.as_int(laid.get(XxiMarkers.OFF_HIDDEN, 0)) == 1
		and not laid.has(XxiMarkers.OFF_FIRE), str(laid))
	h.check("laid.nodes", _child_names(markers).has("guide_reach") and _child_names(markers).has("guide_path")
		and _child_names(markers).has("hidden_0"), str(_child_names(markers)))
	# Sprint 95: no ring of the layer's own on the pointer's cell (it doubled the 1997 pointer's arrows); the path
	# ends short of that cell's centre.
	h.check("laid.no_dest_ring", not _child_names(markers).has("guide_dest"), str(_child_names(markers)))
	var acting_radius: float = DictRead.as_float(XxiMarkers.LOOKS[XxiMarkers.ROLE_ACTING]["ring_radius"])
	var path_line: PackedVector3Array = XxiMarkerGuides.path_line(world, XxiMarkerGuides.path_cells(world, query, 0,
		reachable), acting_radius + XxiMarkers.PATH_CLEAR, XxiMarkers.PATH_END_CLEAR, XxiMarkers.LIFT)
	var end_at: Vector3 = XxiMarkers.floor_point(world, reachable)
	var gap: float = Vector2(path_line[path_line.size() - 1].x - end_at.x,
		path_line[path_line.size() - 1].z - end_at.z).length() if path_line.size() >= 2 else -1.0
	var laid_length: float = DictRead.as_float(markers.guide_material(XxiMarkers.OFF_PATH).get_shader_parameter("length_m"))
	h.check("laid.path_ends_short_of_the_pointer", gap > XxiMarkers.PATH_END_CLEAR * 0.7
		and gap <= XxiMarkers.PATH_END_CLEAR + 1e-3
		and is_equal_approx(laid_length, XxiMarkerGuides.line_length(path_line)),
		"%.3f m from the pointer's cell centre; laid %.3f m" % [gap, laid_length])
	# The fades: the look's own on a long path, scaled down on a one-step one so its middle stays lit.
	var long_fades: Vector2 = XxiMarkers.path_fades(4.0)
	var short_fades: Vector2 = XxiMarkers.path_fades(0.6)
	var look_path: Dictionary = XxiMarkers.GUIDE_LOOKS[XxiMarkers.OFF_PATH]
	h.check("laid.path_fades", is_equal_approx(long_fades.x, DictRead.as_float(look_path["fade_in"]))
		and is_equal_approx(long_fades.y, DictRead.as_float(look_path["fade_out"]))
		and short_fades.x + short_fades.y <= 0.6 * XxiMarkers.PATH_FADE_SHARE + 1e-4 and short_fades.x > 0.0
		and XxiMarkers.path_fades(0.0) == Vector2.ZERO, "%s %s" % [long_fades, short_fades])
	# Sprint 95: the dashed line is soft light (the critic: "UI dashes"), the outline stronger, the chevrons larger.
	var hidden_look: Dictionary = XxiMarkers.LOOKS[XxiMarkers.ROLE_HIDDEN]
	var include: String = FileAccess.get_file_as_string("res://game/overlay/xxi_markers.gdshaderinc")
	var ghost_only: int = include.find("#ifdef XXI_GHOST_ONLY")
	var soft_at: int = include.find("uniform float ghost_soft")
	h.check("look.dashes_are_soft_light", DictRead.as_float(hidden_look.get("ghost_soft", 0.0)) == 1.0
		and DictRead.as_float(hidden_look.get("ghost_glow", 0.0)) > 0.0 and ghost_only >= 0 and soft_at > ghost_only
		and include.find("#endif", ghost_only) > soft_at, "declared inside XXI_GHOST_ONLY, so no other variant changes")
	var reach_look: Dictionary = XxiMarkers.GUIDE_LOOKS[XxiMarkers.OFF_REACH]
	var fire_look: Dictionary = XxiMarkers.GUIDE_LOOKS[XxiMarkers.OFF_FIRE]
	# The outline's rounding: a side of one cell (inset: 1 -/+ 2 x INSET) keeps no straight piece, a side of two
	# cells (at least 2 - 2 x INSET) keeps one; the chevrons stay inside the ribbon's unfaded 80 %.
	var reach2: float = 2.0 * XxiMarkerGuides.OUTLINE_CORNER_REACH
	h.check("look.outline_and_chevrons", DictRead.as_float(reach_look["core"]) >= 0.45
		and reach2 >= 1.0 + 2.0 * XxiMarkerGuides.INSET and reach2 < 2.0 - 2.0 * XxiMarkerGuides.INSET
		and DictRead.as_float(fire_look["chevron_reach"]) <= 0.8 * DictRead.as_float(fire_look["half_width"]),
		"reach x 2 = %.2f" % reach2)
	# And in the geometry: the straight run left on a side (the points still on its line) is long on a 2 x 1 strip's
	# long side and short on a single cell's (Chaikin leaves only its middle there).
	var strip: Dictionary[Vector2i, bool] = {Vector2i(0, 0): true, Vector2i(1, 0): true}
	var single: Dictionary[Vector2i, bool] = {Vector2i(0, 0): true}
	var strip_loop: PackedVector2Array = XxiMarkerGuides.rounded(XxiMarkerGuides.inset(
		XxiMarkerGuides.outline_loops(strip)[0], XxiMarkerGuides.INSET), true, XxiMarkerGuides.OUTLINE_CORNER_REACH)
	var single_loop: PackedVector2Array = XxiMarkerGuides.rounded(XxiMarkerGuides.inset(
		XxiMarkerGuides.outline_loops(single)[0], XxiMarkerGuides.INSET), true, XxiMarkerGuides.OUTLINE_CORNER_REACH)
	var strip_run: float = _run_on_line(strip_loop, -0.5 + XxiMarkerGuides.INSET)
	var single_run: float = _run_on_line(single_loop, -0.5 + XxiMarkerGuides.INSET)
	h.check("look.outline_rounding", strip_run > 1.0 and single_run < 0.3,
		"straight run %.3f on the strip's side, %.3f on the cell's (cell units)" % [strip_run, single_run])
	h.check("laid.pointer_rule_kept", markers.placed() == XxiMarkers.roles_for(world, 0, reachable, bands, 0),
		"the units' roles as in sprint 79")
	markers.refresh(world, 0, Vector2i(5, 5), bands, 0, query)
	var fire: MeshInstance3D = markers.get_node_or_null("guide_fire") as MeshInstance3D
	h.check("laid.fire_on_a_target", DictRead.as_int(markers.laid().get(XxiMarkers.OFF_FIRE, 0)) == 1 and fire != null
		and fire.mesh != null and not markers.laid().has(XxiMarkers.OFF_PATH)
		and not markers.laid().has(XxiMarkers.OFF_REACH),
		"the pointer on the banded creature: a line of fire, no path (its cell is no reachable one), no outline")
	var fire_material: ShaderMaterial = markers.guide_material(XxiMarkers.OFF_FIRE)
	h.check("laid.fire_length", DictRead.as_float(fire_material.get_shader_parameter("length_m")) > XxiMarkers.FIRE_MIN
		and fire_material.shader.resource_path == XxiMarkers.SHADER_GUIDE, "")
	var old_length: float = DictRead.as_float(fire_material.get_shader_parameter("length_m"))
	var target_face: ShaderMaterial = markers.material(XxiMarkers.ROLE_TARGET)
	var old_radius: float = DictRead.as_float(target_face.get_shader_parameter("ring_radius"))
	target_face.set_shader_parameter("ring_radius", old_radius + 0.2)
	markers._follow()
	h.check("fire.stationary_pose", DictRead.as_float(fire_material.get_shader_parameter("length_m")) < old_length - 0.1,
		"a wider target ring shortens the chevrons without a centre change")
	var run: float = XxiMarkers.FIRE_FLOW * XxiMarkers.BREATH_SECONDS
	var spacing: float = DictRead.as_float(XxiMarkers.GUIDE_LOOKS[XxiMarkers.OFF_FIRE]["chevron_spacing"])
	var left_over: float = fmod(run, spacing)
	h.check("fire.flow_seamless", run >= spacing and (left_over < 1e-4 or spacing - left_over < 1e-4),
		"one breath moves the chevrons %.3f m, spacing %.3f m" % [run, spacing])
	markers.hold_guides(true)
	h.check("hold.hides_the_guides", fire != null and not fire.visible and markers.guides_held(), "")
	markers.refresh(world, 0, reachable, bands, 0, query)
	var path: Node3D = markers.get_node_or_null("guide_path") as Node3D
	var hidden: Node3D = markers.get_node_or_null("hidden_0") as Node3D
	h.check("hold.laid_while_held_stays_hidden", path != null and not path.visible and hidden != null and hidden.visible,
		"the dashed line is the acting mark, never held")
	markers.hold_guides(false)
	h.check("hold.back", path != null and path.visible, "")
	h.equal("hidden.own_shader", markers.material(XxiMarkers.ROLE_HIDDEN).shader.resource_path, XxiMarkers.SHADER_HIDDEN, "")
	h.equal("hidden.on_the_floor_only_behind_blocks",
		markers.material(XxiMarkers.ROLE_HIDDEN).get_shader_parameter("ghost_all"), 0.0, "")
	markers.refresh(world, 5, Vector2i(-1, -1), {} as Dictionary[Vector2i, int], 0, null)
	var hidden_material: ShaderMaterial = markers.material(XxiMarkers.ROLE_HIDDEN)
	h.check("hidden.all_round_on_a_raised_top", DictRead.as_float(hidden_material.get_shader_parameter("ghost_all")) == 1.0
		and DictRead.as_float(hidden_material.get_shader_parameter("ring_radius")) == XxiMarkers.RAISED_FIT["ring_radius"],
		"")
	h.equal("laid.no_fill_no_reach", markers.laid().has(XxiMarkers.OFF_REACH), false, "")
	markers.set_parts(PackedStringArray(XxiMarkers.OFF_PARTS))
	markers.refresh(world, 0, reachable, bands, 0, query)
	h.equal("parts.all_off_is_sprint_79", [_child_names(markers), markers.laid().size()],
		[["marker_0", "marker_1", "marker_5"], 0], "only the units' quads")
	markers.set_parts(PackedStringArray([XxiMarkers.OFF_PATH]))
	markers.refresh(world, 0, reachable, bands, 0, query)
	h.check("parts.one_off", not markers.laid().has(XxiMarkers.OFF_PATH) and markers.laid().has(XxiMarkers.OFF_REACH)
		and not markers.part_on(XxiMarkers.OFF_PATH) and markers.part_on(XxiMarkers.OFF_FIRE), str(markers.laid()))
	markers.free()
