extends TestSuite

## The XXI Upgrade Menu skin (sprint 142, `--xxi-menu=DIR`, off by default).
##
## Oracle boundary: **specification-only**. It is the remake's own presentation: nothing here compares with the original. What
## is checked is the half this repository owns -- that the switch needs its flag, `--hd` and a readable pack, that a malformed
## pack is refused whole, that the layout keeps every part on the canvases the project draws, that the type stays at least as
## large as 1997's, and, the point of the sprint, that the screen under the skin **is the same screen**: every label, key and
## hover hint of today's screen is on it, each press reaches the same `chose` and the same result, the Buy / Undo key, the
## hint toggle and the rename flow behave alike, and the points, medals, soldiers and equipment end up equal.

## Where this suite writes its small generated pack.
const SCRATCH_DIR: String = "user://tests/upgrade_skin"
const KEYS: Array[String] = ["select_unit", "commend", "select_weapon", "select_equipment", "buy", "undo", "map"]
const CANVASES: Array[Vector2] = [Vector2(640.0, 480.0), Vector2(853.0, 480.0), Vector2(640.0, 560.0)]

var _art: Art = null
var _strings: Localization = null
var _font: FontFile = null
var _cache_dir: String = ""


func run(h: TestHarness) -> void:
	h.begin("upgrade_skin", TestHarness.ORACLE_SPEC)
	var paths: CachePaths = CacheFixture.paths()
	_cache_dir = CacheFixture.cache_dir()
	_strings = Localization.from_cache(paths)
	_art = Art.open(paths)
	_font = GameFont.load_from(paths, "font_2")
	_switch(h)
	_pack_check(h)
	_placement(h)
	_generated_pack(h)


func _switch(h: TestHarness) -> void:
	h.check("switch.no_arg_no_dir", XxiUpgradeSkin.dir_from_args(PackedStringArray()) == "")
	h.check("switch.dir_parsed", XxiUpgradeSkin.dir_from_args(PackedStringArray(["--x", "--xxi-menu=C:/pack"])) == "C:/pack")
	h.check("switch.last_dir_wins", XxiUpgradeSkin.dir_from_args(PackedStringArray(["--xxi-menu=a", "--xxi-menu=b"])) == "b")
	h.check("switch.off_named", XxiUpgradeSkin.is_off(PackedStringArray(["--xxi-off=hud,menu"])))
	h.check("switch.off_not_named", not XxiUpgradeSkin.is_off(PackedStringArray(["--xxi-off=hud"])))
	h.check("switch.off_without_arg", not XxiUpgradeSkin.is_off(PackedStringArray()))
	h.check("switch.null_without_arg", XxiUpgradeSkin.from_args(PackedStringArray(), "C:/hd") == null)
	h.check("switch.null_without_hd", XxiUpgradeSkin.from_args(PackedStringArray(["--xxi-menu=C:/pack"]), "") == null)
	h.check("switch.null_when_off", XxiUpgradeSkin.from_args(
		PackedStringArray(["--xxi-menu=C:/pack", "--xxi-off=menu"]), "C:/hd") == null)
	h.check("switch.null_without_pack", XxiUpgradeSkin.from_args(
		PackedStringArray(["--xxi-menu=res://no_such_pack_142"]), "C:/hd") == null)
	h.check("off.menu_listed_in_xxi_off_parts", XxiLighting.OFF_PARTS.has(XxiUpgradeSkin.OFF_NAME))


func _good_layout() -> Dictionary:
	var nine: Dictionary = {}
	for name: String in XxiUpgradeSkin.NINE_NAMES:
		nine[name] = {"file": name + ".png", "margin": [2, 2, 2, 2], "inner": [18, 18, 18, 18]}   # the shipped pack's 7.2 units
	var tiles: Dictionary = {}
	for name: String in XxiUpgradeSkin.TILE_NAMES:
		tiles[name] = {"file": name + ".png"}
	var colours: Dictionary = {}
	for name: String in XxiUpgradeSkin.COLOR_NAMES:
		colours[name] = [10, 200, 120]
	return {"schema": XxiUpgradeSkin.SCHEMA, "scale": 2.5, "fonts": {"regular": "a.ttf", "bold": "b.ttf", "stencil": "c.ttf"},
		"colors": colours, "tiles": tiles, "nine": nine, "bay": {"floor": "floor.png", "ring": "ring.png"}}


func _pack_check(h: TestHarness) -> void:
	h.check("pack.accepted", XxiUpgradeSkin._check_pack(_good_layout()) == "")
	h.check("pack.not_object", XxiUpgradeSkin._check_pack(null) != "" and XxiUpgradeSkin._check_pack([1, 2]) != "")
	var bad: Dictionary = _good_layout()
	bad["schema"] = "xxi.map/1"
	h.check("pack.other_schema_refused", XxiUpgradeSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad["scale"] = 0
	h.check("pack.scale_refused", XxiUpgradeSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad.erase("fonts")
	h.check("pack.fonts_refused", XxiUpgradeSkin._check_pack(bad) != "")
	bad = _good_layout()
	var nine: Dictionary = bad["nine"]
	nine.erase("pane")
	h.check("pack.missing_piece_refused", XxiUpgradeSkin._check_pack(bad) != "")
	bad = _good_layout()
	nine = bad["nine"]
	nine["card"] = {"file": "card.png", "margin": [2, 2, 2], "inner": [1, 1, 1, 1]}
	h.check("pack.short_margin_refused", XxiUpgradeSkin._check_pack(bad) != "")
	bad = _good_layout()
	nine = bad["nine"]
	nine["card"] = {"file": "card.png", "margin": [2, -1, 2, 2], "inner": [1, 1, 1, 1]}
	h.check("pack.negative_margin_refused", XxiUpgradeSkin._check_pack(bad) != "")
	bad = _good_layout()
	var colours: Dictionary = bad["colors"]
	colours["teal"] = [1, 2]
	h.check("pack.short_colour_refused", XxiUpgradeSkin._check_pack(bad) != "")
	bad = _good_layout()
	var tiles: Dictionary = bad["tiles"]
	tiles.erase("steel")
	h.check("pack.missing_tile_refused", XxiUpgradeSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad.erase("bay")
	h.check("pack.bay_refused", XxiUpgradeSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad["bay"] = {"floor": "floor.png"}
	h.check("pack.ring_refused", XxiUpgradeSkin._check_pack(bad) != "")


func _placement(h: TestHarness) -> void:
	var control: Control = Control.new()
	XxiUpgradeSkin.place(control, Vector2(84.0, 77.0), Vector2(280.0, 276.0))
	h.equal("place.anchors_top_left", [control.anchor_left, control.anchor_top, control.anchor_right, control.anchor_bottom],
		[0.0, 0.0, 0.0, 0.0])
	h.equal("place.offsets_are_units", [control.offset_left, control.offset_top, control.offset_right, control.offset_bottom],
		[84.0, 77.0, 364.0, 353.0])
	control.free()


func _write_pack(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.4, 0.3, 1.0))
	var files: Array[String] = []
	files.append_array(XxiUpgradeSkin.NINE_NAMES)
	files.append_array(XxiUpgradeSkin.TILE_NAMES)
	files.append_array(XxiUpgradeSkin.BAY_NAMES)
	for name: String in files:
		image.save_png(dir.path_join(name + ".png"))
	var file: FileAccess = FileAccess.open(dir.path_join("layout.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(_good_layout()))
		file.close()


func _clear(folder: String) -> void:
	var access: DirAccess = DirAccess.open(folder)
	if access != null:
		for entry: String in access.get_files():
			access.remove(entry)
	DirAccess.remove_absolute(folder)


func _inside(inner: Variant, outer: Variant) -> bool:
	var small: Rect2 = inner
	var big: Rect2 = outer
	return big.grow(0.01).encloses(small)


func _apart(a: Variant, b: Variant) -> bool:
	var first: Rect2 = a
	var second: Rect2 = b
	return not first.grow(-0.01).intersects(second.grow(-0.01))


func _rects(plan: Dictionary, key: String) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for item: Variant in DictRead.as_array(plan[key]):
		var r: Rect2 = item
		out.append(r)
	return out


func _rect(plan: Dictionary, key: String) -> Rect2:
	var out: Rect2 = plan[key]
	return out


func _generated_pack(h: TestHarness) -> void:
	_write_pack(SCRATCH_DIR)
	var args: PackedStringArray = PackedStringArray(["--xxi-menu=" + SCRATCH_DIR])
	var skin: XxiUpgradeSkin = XxiUpgradeSkin.from_args(args, "C:/hd")
	h.check("pack.generated_is_taken", skin != null)
	if skin != null:
		h.check("pack.generated_has_pieces", skin._nine.size() == XxiUpgradeSkin.NINE_NAMES.size()
			and skin._tiles.size() == XxiUpgradeSkin.TILE_NAMES.size() and skin._bay.size() == XxiUpgradeSkin.BAY_NAMES.size())
		_layout_checks(h, skin)
		_keys(h, skin)
		skin.free()
	_screens(h, args)
	var broken: String = SCRATCH_DIR + "_broken"
	_write_pack(broken)
	DirAccess.remove_absolute(broken.path_join("pane.png"))
	h.check("pack.missing_file_refused", XxiUpgradeSkin.from_args(PackedStringArray(["--xxi-menu=" + broken]), "C:/hd") == null)
	_clear(broken)
	_clear(SCRATCH_DIR)


func _layout_checks(h: TestHarness, skin: XxiUpgradeSkin) -> void:
	for canvas: Vector2 in CANVASES:
		var tag: String = "%dx%d" % [canvas.x, canvas.y]
		var plan: Dictionary = skin.arrange(canvas)
		var area: Rect2 = Rect2(Vector2.ZERO, canvas)
		var top: Rect2 = plan["top"]
		var bottom: Rect2 = plan["bottom"]
		var band: Rect2 = plan["band"]
		var bay: Rect2 = plan["bay"]
		var side: Rect2 = plan["side"]
		h.check("layout.%s.bars_span_the_canvas" % tag, is_equal_approx(top.size.x, canvas.x)
			and is_equal_approx(bottom.size.x, canvas.x) and is_equal_approx(bottom.end.y, canvas.y))
		h.check("layout.%s.body_docks_edge_to_edge" % tag, is_equal_approx(band.position.y, top.end.y)
			and is_equal_approx(bay.position.y, band.end.y) and is_equal_approx(bay.end.y, bottom.position.y)
			and is_equal_approx(bay.position.x, 0.0) and is_equal_approx(side.end.x, canvas.x)
			and is_equal_approx(side.position.x, bay.end.x))
		for key: String in ["title", "points_caption", "points_value", "medals_caption", "medals_value"]:
			h.check("layout.%s.%s_in_the_top_bar" % [tag, key], _inside(plan[key], top))
		var cells: Array[Rect2] = _rects(plan, "cells")
		h.equal("layout.%s.six_skill_cells" % tag, cells.size(), 6)
		for index: int in range(cells.size()):
			h.check("layout.%s.cell_%d_in_the_band" % [tag, index], _inside(cells[index], band))
			if index > 0:
				h.check("layout.%s.cell_%d_apart" % [tag, index], _apart(cells[index], cells[index - 1]))
		h.check("layout.%s.left_cell_in_the_band" % tag, _inside(plan["left_cell"], band) and _apart(plan["left_cell"], cells[5]))
		for key: String in ["roster", "hero", "name", "figure", "window", "weapon", "weapon_icon", "weapon_name", "weapon_ammo",
				"carried", "rank", "hp", "unit_arrows"]:
			h.check("layout.%s.%s_in_the_bay" % [tag, key], _inside(plan[key], bay))
		var strip: Rect2 = plan["carried"]
		for count: int in [1, 4, 5, 6, 10]:
			var edge: float = strip.position.x
			var fits: bool = true
			for index: int in range(count):
				var slot: Rect2 = UpgradeScreen.carried_slot(strip, index, count)
				fits = fits and slot.has_area() and slot.position.x >= edge and _inside(slot, strip)
				edge = slot.end.x
			h.check("layout.%s.carried_%d_fit" % [tag, count], fits)
		h.check("layout.%s.short_strip_unchanged" % tag, UpgradeScreen.carried_slot(strip, 3, 4).is_equal_approx(
			Rect2(strip.position + Vector2(102.0, 0.0), Vector2(30.0, 18.0))))
		h.check("layout.%s.roster_beside_the_hero" % tag, _apart(plan["roster"], plan["hero"]))
		h.check("layout.%s.name_figure_weapon_stack" % tag, _apart(plan["name"], plan["figure"])
			and _apart(plan["figure"], plan["weapon"]) and _inside(plan["window"], plan["figure"]))
		h.check("layout.%s.window_is_large" % tag, _rect(plan, "window").size.x > 140.0 and _rect(plan, "window").size.y > 180.0)
		h.check("layout.%s.rank_hp_arrows_in_the_window" % tag, _inside(plan["rank"], plan["window"])
			and _inside(plan["hp"], plan["window"]) and _inside(plan["unit_arrows"], plan["window"]))
		for key: String in ["item_name", "well", "item_window", "item_arrows", "info", "message", "list_head", "list"]:
			h.check("layout.%s.%s_in_the_side_pane" % [tag, key], _inside(plan[key], side))
		var fields: Array[Rect2] = _rects(plan, "fields")
		h.equal("layout.%s.six_readout_fields" % tag, fields.size(), 6)
		for index: int in range(fields.size()):
			h.check("layout.%s.field_%d_beside_the_well" % [tag, index], _inside(fields[index], side)
				and _apart(fields[index], plan["well"]))
		h.check("layout.%s.well_arrows_and_info_in_the_well" % tag, _inside(plan["item_window"], plan["well"])
			and _inside(plan["item_arrows"], plan["well"]) and _inside(plan["info"], plan["well"]))
		h.check("layout.%s.list_below_the_well_above_the_message" % tag, _apart(plan["list"], plan["well"])
			and _apart(plan["list"], plan["message"]) and _rect(plan, "list").size.y > 100.0
			and _rect(plan, "list_head").end.y <= _rect(plan, "list").position.y + 0.01)
		h.check("layout.%s.nothing_off_the_canvas" % tag, _inside(plan["bay"], area) and _inside(plan["side"], area))
		skin._plan = plan   # the skin is not attached here: hand it the plan so feet_point() reads this canvas
		var feet: Vector2 = skin.feet_point()
		h.check("layout.%s.feet_are_in_the_window_low_and_centred" % tag, _rect(plan, "window").has_point(feet)
			and feet.y > _rect(plan, "window").get_center().y)
	h.check("layout.type_is_large", XxiUpgradeSkin.ROW_PX >= 14 and XxiUpgradeSkin.NAME_PX >= 18
		and XxiUpgradeSkin.FIELD_VALUE_PX >= 16 and XxiUpgradeSkin.SKILL_PX >= 16 and XxiUpgradeSkin.KEY_PX >= 12)


func _keys(h: TestHarness, skin: XxiUpgradeSkin) -> void:
	var labels: Array[String] = ["Select Unit", "Commend Unit", "Select Weapon", "Select Equipment", "Buy Item", "Exit"]
	var buttons: Array[Button] = []
	for text: String in labels:
		var button: Button = Button.new()
		button.text = text
		buttons.append(button)
	skin.canvas_size = Vector2(853.0, 480.0)
	skin.lay_out_keys(buttons, buttons[4])
	h.check("keys.docked_to_the_bottom", buttons[0].anchor_top == 1.0 and buttons[5].anchor_top == 1.0
		and buttons[0].offset_bottom < 0.0)
	var in_order: bool = true
	for index: int in range(0, 4):
		in_order = in_order and buttons[index].offset_left < buttons[index + 1].offset_left \
			and buttons[index].offset_right <= buttons[index + 1].offset_left
	h.check("keys.order_kept_from_the_left", in_order)
	h.check("keys.primary_is_the_widest_of_the_short", buttons[4].offset_right - buttons[4].offset_left
		>= XxiUpgradeSkin.KEY_PRIMARY_W)
	h.check("keys.last_key_pinned_right", buttons[5].anchor_left == 1.0 and buttons[5].offset_right < 0.0)
	h.equal("keys.text_untouched", [buttons[0].text, buttons[5].text], ["Select Unit", "Exit"])
	var fit: Dictionary = skin.key_layout(labels, 4, XxiUpgradeSkin.CANVAS_MIN_W)
	var fitted: bool = fit["fits"]
	var px: int = fit["px"]
	h.check("keys.row_fits_the_narrowest_canvas", fitted and px >= XxiUpgradeSkin.KEY_FLOOR_PX)
	var one: Array[String] = ["GO", "GO"]
	fit = skin.key_layout(one, 1)
	var widths: PackedFloat32Array = fit["widths"]
	var short_px: int = fit["px"]
	h.equal("keys.short_labels_keep_the_minimum_widths", [short_px, Array(widths)],
		[XxiUpgradeSkin.KEY_PX, [XxiUpgradeSkin.KEY_W, XxiUpgradeSkin.KEY_PRIMARY_W]])
	var long: Array[String] = ["A VERY LONG LABEL THAT NO ROW CAN HOLD AT ANY SIZE", "ANOTHER VERY LONG LABEL THAT NO ROW CAN HOLD", "GO"]
	fit = skin.key_layout(long, 2)
	var clipped: PackedFloat32Array = fit["widths"]
	var span: float = 2.0 * XxiUpgradeSkin.KEY_MARGIN + float(clipped.size() - 1) * XxiUpgradeSkin.KEY_GAP
	for width: float in clipped:
		span += width
	h.check("keys.overflow_keeps_actions_visible", span <= XxiUpgradeSkin.CANVAS_MIN_W and clipped[2] >= XxiUpgradeSkin.KEY_PRIMARY_W)
	var floor_px: int = fit["px"]
	var floor_fits: bool = fit["fits"]
	h.check("keys.floor_is_reached_and_reported", floor_px == XxiUpgradeSkin.KEY_FLOOR_PX and not floor_fits)
	for button: Button in buttons:
		button.free()


# --- the screen under the skin is the same screen ----------------------------------------------

func _host(corner: String) -> CampaignHost:
	var host: CampaignHost = CampaignHost.create(_cache_dir, CacheFixture.balance(), _strings)
	host.save_dir = "%s/%s" % [SCRATCH_DIR + "_saves", corner]
	var _state: CampaignState = host.start_new(1, 1)
	return host


func _screen(host: CampaignHost, skin: XxiUpgradeSkin) -> UpgradeScreen:
	var screen: UpgradeScreen = UpgradeScreen.new()
	screen.host = host
	screen.skin = skin
	screen.paths = CacheFixture.paths()
	screen.setup(_art, _strings, _font)
	screen.select(0)
	return screen


## Every label and button under a node with the action the button carries, sorted: what a player can read and press.
func _face_of(node: Node) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	_collect(node, out)
	out.sort()
	return out


func _collect(node: Node, out: PackedStringArray) -> void:
	for child: Node in node.get_children():
		var label: Label = child as Label
		if label != null and not label.text.is_empty():
			out.append("L:" + label.text)
		var button: Button = child as Button
		if button != null:
			out.append("B:%s=%s=%s" % [_action_of(button), button.text, "off" if button.disabled else "on"])
		var control: Control = child as Control
		if control != null and not control.tooltip_text.is_empty():
			out.append("T:" + control.tooltip_text)
		_collect(child, out)


func _action_of(button: Button) -> String:
	for connection: Dictionary in button.pressed.get_connections():
		var target: Callable = connection["callable"]
		var bound: Array = target.get_bound_arguments()
		if not bound.is_empty() and typeof(bound[0]) == TYPE_STRING:
			return str(bound[0])
	return ""


func _fields_of(node: Node) -> Array[LineEdit]:
	var out: Array[LineEdit] = []
	for child: Node in node.get_children():
		var field: LineEdit = child as LineEdit
		if field != null:
			out.append(field)
		out.append_array(_fields_of(child))
	return out


func _buttons_of(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		var button: Button = child as Button
		if button != null:
			out.append(button)
		out.append_array(_buttons_of(child))
	return out


## Press the enabled button carrying *action* (what a click does) and return what `chose` said; "" when none is there to press.
func _press(screen: UpgradeScreen, action: String) -> String:
	var seen: PackedStringArray = PackedStringArray()
	var take: Callable = func(what: String) -> void: seen.append(what)
	screen.chose.connect(take)
	for button: Button in _buttons_of(screen.root()):
		if _action_of(button) == action and not button.disabled:
			button.pressed.emit()
			break
	screen.chose.disconnect(take)
	return ",".join(seen)


## `Main._upgrade_action`'s cases, which act on the screen that is up.
func _apply(screen: UpgradeScreen, action: String) -> void:
	match action:
		"buy":
			screen.buy()
		"undo":
			screen.undo()
		"commend":
			screen.commend()
		"prev_unit":
			screen.step_unit(-1)
		"next_unit":
			screen.step_unit(1)
		"prev_item":
			screen.step_item(-1)
		"next_item":
			screen.step_item(1)
		"info":
			screen.hints = not screen.hints
			screen.refresh()
		"rename":
			screen.begin_rename()


func _state_of(screen: UpgradeScreen) -> Dictionary:
	var host: CampaignHost = screen.host
	var units: Array = []
	for slot: int in host.state.roster.occupied_slots():
		var u: UnitState = host.state.roster.record(slot)
		units.append([slot, u.name, u.weapon, u.ammo, u.hp, u.ep, Array(u.skills), Array(u.equipment)])
	return {"selected": screen.selected, "kind": screen.item_kind, "id": screen.item_id, "hints": screen.hints,
		"renaming": screen.is_renaming(), "points": host.state.points(0), "medals": host.state.commendations[0],
		"buy": screen.buy_offered(), "undo": screen.undo_offered(), "units": units, "message": screen._message.text}


## Plain's face must be wholly in the skinned one (a multiset); what the skin adds is named and small.
func _covers(skinned: PackedStringArray, plain: PackedStringArray) -> bool:
	var rest: PackedStringArray = skinned.duplicate()
	for entry: String in plain:
		var at: int = rest.find(entry)
		if at < 0:
			return false
		rest.remove_at(at)
	return true


func _extras(skinned: PackedStringArray, plain: PackedStringArray) -> PackedStringArray:
	var rest: PackedStringArray = skinned.duplicate()
	for entry: String in plain:
		var at: int = rest.find(entry)
		if at >= 0:
			rest.remove_at(at)
	return rest


# --- an arrow or an Undo key that does nothing (2026-12-22) ------------------------------------

func _idle_keys(h: TestHarness, args: PackedStringArray) -> void:
	# its own skin: freeing the screen frees the skin with it
	var skin: XxiUpgradeSkin = XxiUpgradeSkin.from_args(args, "C:/hd")
	var host: CampaignHost = _host("one")
	for _index: int in range(Roster.USABLE_SLOTS):
		var slots: PackedInt32Array = host.state.roster.occupied_slots()
		if slots.size() > 1:
			var _paid: int = host.dismiss(slots[slots.size() - 1])
	h.equal("idle.one_soldier", host.state.roster.occupied_slots().size(), 1)
	host.state.commendations[0] = 1
	# a fresh soldier has no experience, so no decoration is allowed yet
	var only: int = host.state.roster.occupied_slots()[0]
	var veteran: UnitState = host.state.roster.record(only)
	veteran.ep = 100000
	veteran.tp = 0
	host.state.roster.put(only, veteran)
	var screen: UpgradeScreen = _screen(host, skin)
	screen.select(host.state.roster.occupied_slots()[0])
	screen.commend()
	h.check("idle.undo_armed_by_commend", screen.undo_offered())
	screen.step_unit(1)
	h.check("idle.next_arrow_keeps_undo", screen.undo_offered())
	screen.step_unit(-1)
	h.check("idle.previous_arrow_keeps_undo", screen.undo_offered())
	screen.free()
	for enhanced: bool in [true, false]:
		var tag: String = "idle.xxi" if enhanced else "idle.plain"
		var squad: UnitMenuScreen = UnitMenuScreen.new()
		squad.host = _host(tag)
		squad.xxi_gate = func() -> bool: return enhanced
		squad.setup(_art, _strings, _font)
		var key: Button = null
		for button: Button in _buttons_of(squad.root()):
			if _action_of(button) == "roster_undo":
				key = button
		if key == null:
			h.check(tag + ".roster_undo_key", false, "no key")
			squad.free()
			continue
		h.equal(tag + ".nothing_to_undo", key.disabled, enhanced)
		squad.remember()
		var _slot: int = squad.host.recruit()
		squad.refresh()
		h.check(tag + ".after_a_hire", not key.disabled)
		squad.undo()
		h.equal(tag + ".after_undo", key.disabled, enhanced)
		squad.free()


func _screens(h: TestHarness, args: PackedStringArray) -> void:
	var skin: XxiUpgradeSkin = XxiUpgradeSkin.from_args(args, "C:/hd")
	if skin == null:
		h.check("screen.skin_built", false, "no skin")
		return
	_idle_keys(h, args)
	var plain_host: CampaignHost = _host("plain")
	var skin_host: CampaignHost = _host("skin")
	var plain: UpgradeScreen = _screen(plain_host, null)
	var skinned: UpgradeScreen = _screen(skin_host, skin)
	h.check("screen.skin_draws_the_plate_itself", skinned.plate_name() == CampaignScreen.PLATE_NONE
		and plain.plate_name() == UpgradeScreen.PLATE_UPGRADE)
	var covered: bool = _covers(_face_of(skinned.root()), _face_of(plain.root()))
	h.check("screen.start.skinned_face_holds_every_1997_label_key_and_hint", covered,
		str(_extras(_face_of(plain.root()), _face_of(skinned.root()))))
	var added: Array = []
	for _row: int in skin.list_boxes():
		added.append("B:weapons==on")
	h.check("screen.start.list_rows_are_clickable", not added.is_empty())
	added.append("L:" + skinned.label_for(UpgradeScreen.BANK_MISSION, UpgradeScreen.ID_SELECT_WEAPON))
	h.equal("screen.start.skin_adds_only_the_kind_header_and_list_rows", Array(_extras(_face_of(skinned.root()), _face_of(plain.root()))),
		added)
	var keys: Array = []
	for button: Button in _buttons_of(skinned._buttons_row()):
		keys.append(_action_of(button))
	h.equal("screen.keys_in_the_1997_order", keys, ["select_unit", "commend", "select_weapon", "select_equipment", "buy", "map"])
	h.equal("screen.same_keys_as_1997", _key_states(skinned), _key_states(plain))
	h.equal("screen.same_start_state", _state_of(skinned), _state_of(plain))

	# The squad: the same soldiers, the same ranks, in the same order, in the skin's roster column.
	var roster: Array[Dictionary] = skinned._roster_view()
	var names: Array = []
	for entry: Dictionary in roster:
		names.append(entry["name"])
	var squad: Array = []
	for slot: int in plain_host.state.roster.occupied_slots():
		squad.append(plain_host.state.roster.record(slot).name)
	h.equal("screen.roster_is_the_squad", names, squad)
	h.check("screen.roster_marks_the_selected_one", roster.size() > 0 and DictRead.as_bool(roster[0]["selected"]))

	# Every press reaches the same `chose` and does the same on both screens, in an order that walks the whole screen.
	var walk: Array[String] = ["next_unit", "prev_unit", "info", "info", "select_weapon", "next_item", "next_item", "prev_item",
		"select_equipment", "next_item", "buy", "undo", "select_weapon", "next_item", "buy", "next_unit", "commend", "prev_unit",
		"rename", "map"]
	for step: int in range(walk.size()):
		var action: String = walk[step]
		var said_plain: String = _press(plain, action)
		var said_skin: String = _press(skinned, action)
		h.equal("screen.walk.%02d_%s_same_chose" % [step, action], said_skin, said_plain)
		if not said_plain.is_empty():
			_apply(plain, said_plain)
			_apply(skinned, said_skin)
		if action == "select_weapon" or action == "select_equipment":
			var kind: String = CampaignHost.KIND_WEAPONS if action == "select_weapon" else CampaignHost.KIND_EQUIPMENT
			plain.show_item(kind, plain.item_id if plain.item_kind == kind else 0)
			skinned.show_item(kind, skinned.item_id if skinned.item_kind == kind else 0)
		if plain.is_renaming():
			plain.commit_rename("Rename %d" % step)
			skinned.commit_rename("Rename %d" % step)
		h.equal("screen.walk.%02d_%s_same_result" % [step, action], _state_of(skinned), _state_of(plain))
		h.check("screen.walk.%02d_%s_face_still_covers" % [step, action], _covers(_face_of(skinned.root()), _face_of(plain.root())),
			str(_extras(_face_of(plain.root()), _face_of(skinned.root()))))
		h.equal("screen.walk.%02d_%s_same_key_states" % [step, action], _key_states(skinned), _key_states(plain))
	# The rename flow through the field itself: the same soldier, the same box opening, the same typed name committed on Enter.
	plain.select(1)
	skinned.select(1)
	for screen: UpgradeScreen in [plain, skinned]:
		screen.begin_rename()
	var fields: Array[LineEdit] = []
	for screen: UpgradeScreen in [plain, skinned]:
		var found: Array[LineEdit] = _fields_of(screen.root())
		h.equal("screen.rename.%s_opens_one_field" % ("skin" if screen == skinned else "plain"), found.size(), 1)
		if not found.is_empty():
			found[0].text = "Zed"
			fields.append(found[0])
	for field: LineEdit in fields:
		field.text_submitted.emit(field.text)
	h.equal("screen.rename.same_result", _state_of(skinned), _state_of(plain))
	h.check("screen.rename.name_committed_and_box_shut", skin_host.state.roster.record(1).name == "Zed"
		and plain_host.state.roster.record(1).name == "Zed" and not skinned.is_renaming() and not plain.is_renaming())
	# Buy took points and Undo gave them back the same way on both (the walk's `buy`, `undo`, `buy` pairs); the equipment
	# the soldiers carry is the proof that nothing was bought twice.
	h.equal("screen.end.points_equal", skin_host.state.points(0), plain_host.state.points(0))
	h.equal("screen.end.medals_equal", skin_host.state.commendations[0], plain_host.state.commendations[0])
	# Start a fresh visit with enough training and points for weapon 1.
	var buyer: UnitState = skin_host.state.roster.record(1)
	buyer.weapon = 0
	buyer.tp = 120
	skin_host.state.roster.put(1, buyer)
	skin_host.state.set_points(0, 100)
	skinned.select(1)
	skinned.show_item(CampaignHost.KIND_WEAPONS, 1)
	for action: String in ["buy", "undo"]:
		skinned.begin_rename()
		var editors: Array[LineEdit] = _fields_of(skinned.root())
		var target: Button = skinned._buy_button
		h.check("screen.blur.%s_ready" % action, editors.size() == 1
			and _action_of(target) == action and not target.disabled)
		if editors.size() != 1:
			break
		editors[0].text = "Ace"
		editors[0].focus_exited.emit()
		h.check("screen.blur.%s_keeps_target" % action,
			target == skinned._buy_button and target.get_parent() == skinned._buttons_row()
			and not target.is_queued_for_deletion() and not target.disabled
			and _action_of(target) == action and not skinned.is_renaming()
			and skin_host.state.roster.record(1).name == "Ace")
		# Release the exact button captured before focus changed.
		var seen: PackedStringArray = PackedStringArray()
		var take: Callable = func(what: String) -> void: seen.append(what)
		skinned.chose.connect(take)
		if target.get_parent() == skinned._buttons_row() and not target.disabled:
			target.pressed.emit()
		skinned.chose.disconnect(take)
		h.equal("screen.blur.%s_once" % action, Array(seen), [action])
		if seen.size() == 1:
			_apply(skinned, seen[0])
		if action == "buy":
			h.equal("screen.blur.weapon_bought", skin_host.state.roster.record(1).weapon, 1)
	h.equal("screen.blur.undo_restores_visit",
		[skin_host.state.roster.record(1).weapon, skin_host.state.roster.record(1).name,
			skin_host.state.points(0)], [0, "Zed", 100])
	plain.free()
	skinned.free()   # the skin is a child of its root and goes with it
	_clear(SCRATCH_DIR + "_saves")


## The state of each key (greyed or live) by action: Buy / Undo share one place, so its action is part of the answer.
func _key_states(screen: UpgradeScreen) -> Array:
	var out: Array = []
	for button: Button in _buttons_of(screen.root()):
		var action: String = _action_of(button)
		if KEYS.has(action):
			out.append("%s=%s" % [action, "off" if button.disabled else "on"])
	out.sort()
	return out
