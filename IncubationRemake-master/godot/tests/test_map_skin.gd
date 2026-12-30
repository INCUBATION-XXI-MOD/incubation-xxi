extends TestSuite

## The XXI campaign-map skin (sprint 141, `--xxi-map=DIR`, off by default).
##
## Oracle boundary: **specification-only**. It is the remake's own presentation: nothing here compares with the original. What
## is checked is the half this repository owns -- that the switch needs its flag, `--hd` and a readable pack, that a malformed
## pack is refused whole, that the layout keeps every part inside its pane on the canvases the project draws, and, the point
## of the sprint, that the screen under the skin **is the same screen**: every open location is on it with its 1997 name and
## band, the labels and keys read the same, a click on a location reaches the same `chose`, the End game question asks the
## same thing, and the pointer test still speaks the plate's units.

## Where this suite writes its small generated pack.
const SCRATCH_DIR: String = "user://tests/map_skin"
const CANVASES: Array[Vector2] = [Vector2(640.0, 480.0), Vector2(853.0, 480.0), Vector2(640.0, 560.0)]

var _art: Art = null
var _strings: Localization = null
var _font: FontFile = null
var _cache_dir: String = ""


func run(h: TestHarness) -> void:
	h.begin("map_skin", TestHarness.ORACLE_SPEC)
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
	h.check("switch.no_arg_no_dir", XxiMapSkin.dir_from_args(PackedStringArray()) == "")
	h.check("switch.dir_parsed", XxiMapSkin.dir_from_args(PackedStringArray(["--x", "--xxi-map=C:/pack"])) == "C:/pack")
	h.check("switch.last_dir_wins", XxiMapSkin.dir_from_args(PackedStringArray(["--xxi-map=a", "--xxi-map=b"])) == "b")
	h.check("switch.off_named", XxiMapSkin.is_off(PackedStringArray(["--xxi-off=hud,map"])))
	h.check("switch.off_not_named", not XxiMapSkin.is_off(PackedStringArray(["--xxi-off=hud"])))
	h.check("switch.off_without_arg", not XxiMapSkin.is_off(PackedStringArray()))
	h.check("switch.null_without_arg", XxiMapSkin.from_args(PackedStringArray(), "C:/hd") == null)
	h.check("switch.null_without_hd", XxiMapSkin.from_args(PackedStringArray(["--xxi-map=C:/pack"]), "") == null)
	h.check("switch.null_when_off", XxiMapSkin.from_args(
		PackedStringArray(["--xxi-map=C:/pack", "--xxi-off=map"]), "C:/hd") == null)
	h.check("switch.null_without_pack", XxiMapSkin.from_args(
		PackedStringArray(["--xxi-map=res://no_such_pack_141"]), "C:/hd") == null)
	h.check("off.map_listed_in_xxi_off_parts", XxiLighting.OFF_PARTS.has(XxiMapSkin.OFF_NAME))


func _good_layout() -> Dictionary:
	var nine: Dictionary = {}
	for name: String in XxiMapSkin.NINE_NAMES:
		nine[name] = {"file": name + ".png", "margin": [2, 2, 2, 2], "inner": [3, 3, 3, 3]}
	var tiles: Dictionary = {}
	for name: String in XxiMapSkin.TILE_NAMES:
		tiles[name] = {"file": name + ".png"}
	var colours: Dictionary = {}
	for name: String in XxiMapSkin.COLOR_NAMES:
		colours[name] = [10, 200, 120]
	return {"schema": XxiMapSkin.SCHEMA, "scale": 2.5, "fonts": {"regular": "a.ttf", "bold": "b.ttf", "stencil": "c.ttf"},
		"colors": colours, "tiles": tiles, "nine": nine, "markers": {"glow": "glow.png", "halo": "halo.png"}}


func _pack_check(h: TestHarness) -> void:
	h.check("pack.accepted", XxiMapSkin._check_pack(_good_layout()) == "")
	h.check("pack.not_object", XxiMapSkin._check_pack(null) != "" and XxiMapSkin._check_pack([1, 2]) != "")
	var bad: Dictionary = _good_layout()
	bad["schema"] = "xxi.briefing/1"
	h.check("pack.other_schema_refused", XxiMapSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad["scale"] = 0
	h.check("pack.scale_refused", XxiMapSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad.erase("fonts")
	h.check("pack.fonts_refused", XxiMapSkin._check_pack(bad) != "")
	bad = _good_layout()
	var nine: Dictionary = bad["nine"]
	nine.erase("pane")
	h.check("pack.missing_piece_refused", XxiMapSkin._check_pack(bad) != "")
	bad = _good_layout()
	nine = bad["nine"]
	nine["card"] = {"file": "card.png", "margin": [2, 2, 2], "inner": [1, 1, 1, 1]}
	h.check("pack.short_margin_refused", XxiMapSkin._check_pack(bad) != "")
	bad = _good_layout()
	nine = bad["nine"]
	nine["card"] = {"file": "card.png", "margin": [2, -1, 2, 2], "inner": [1, 1, 1, 1]}
	h.check("pack.negative_margin_refused", XxiMapSkin._check_pack(bad) != "")
	bad = _good_layout()
	var colours: Dictionary = bad["colors"]
	colours["teal"] = [1, 2]
	h.check("pack.short_colour_refused", XxiMapSkin._check_pack(bad) != "")
	bad = _good_layout()
	var tiles: Dictionary = bad["tiles"]
	tiles.erase("hazard")
	h.check("pack.missing_tile_refused", XxiMapSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad.erase("markers")
	h.check("pack.markers_refused", XxiMapSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad["markers"] = {"glow": "glow.png"}
	h.check("pack.halo_refused", XxiMapSkin._check_pack(bad) != "")


func _placement(h: TestHarness) -> void:
	var control: Control = Control.new()
	XxiMapSkin.place(control, Vector2(84.0, 77.0), Vector2(280.0, 276.0))
	h.equal("place.anchors_top_left", [control.anchor_left, control.anchor_top, control.anchor_right, control.anchor_bottom],
		[0.0, 0.0, 0.0, 0.0])
	h.equal("place.offsets_are_units", [control.offset_left, control.offset_top, control.offset_right, control.offset_bottom],
		[84.0, 77.0, 364.0, 353.0])
	control.free()


func _write_pack(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.4, 0.3, 1.0))
	for name: String in XxiMapSkin.NINE_NAMES + XxiMapSkin.TILE_NAMES + XxiMapSkin.MARKER_NAMES:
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


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return outer.grow(0.01).encloses(inner)


func _apart(a: Rect2, b: Rect2) -> bool:
	return not a.grow(-0.01).intersects(b.grow(-0.01))


func _generated_pack(h: TestHarness) -> void:
	_write_pack(SCRATCH_DIR)
	var args: PackedStringArray = PackedStringArray(["--xxi-map=" + SCRATCH_DIR])
	var skin: XxiMapSkin = XxiMapSkin.from_args(args, "C:/hd")
	h.check("pack.generated_is_taken", skin != null)
	if skin != null:
		h.check("pack.generated_has_pieces", skin._nine.size() == XxiMapSkin.NINE_NAMES.size()
			and skin._tiles.size() == XxiMapSkin.TILE_NAMES.size() and skin._markers.size() == XxiMapSkin.MARKER_NAMES.size())
		_layout_checks(h, skin)
		_pictures(h, skin)
		_keys(h, skin)
		skin.free()
	_screens(h, args)
	var broken: String = SCRATCH_DIR + "_broken"
	_write_pack(broken)
	DirAccess.remove_absolute(broken.path_join("pane.png"))
	h.check("pack.missing_file_refused", XxiMapSkin.from_args(PackedStringArray(["--xxi-map=" + broken]), "C:/hd") == null)
	_clear(broken)
	_clear(SCRATCH_DIR)


func _layout_checks(h: TestHarness, skin: XxiMapSkin) -> void:
	for canvas: Vector2 in CANVASES:
		var tag: String = "%dx%d" % [canvas.x, canvas.y]
		# Eight open locations and one long name: the list takes what it asks for, the picture keeps its room.
		var many: PackedInt32Array = PackedInt32Array()
		var names: Dictionary = {}
		for k: int in range(8):
			many.append(50 + k)
			names[50 + k] = "Location number %d with a name long enough to wrap" % k if k == 0 else "Place %d" % k
		skin.set_locations(many, {}, names)
		# Sprint 145 round 4: no header over the picture (it repeated the lit row): the name box is zero high, the rule sits under the strip.
		var no_header: Dictionary = skin.arrange(canvas, -1.0)
		var no_header_box: Rect2 = no_header["name"]
		var no_header_strip: Rect2 = no_header["strip"]
		h.check("layout.%s.no_header_repeats_the_lit_row" % tag, is_zero_approx(no_header_box.size.y)
			and DictRead.as_float(no_header["rule_y"]) <= no_header_strip.end.y + 12.0)
		# Sprint 145 round 2: the longest real names of the campaign (five open locations, two of them long) all get an index row, at the one
		# body size, and the header holds the name alone (no second "Enter Location" line under it).
		var real: Dictionary = {1: "Supply Shuttle Alpha", 4: "Battlefield", 11: "Rutherford's Office", 53: "Way to the Power Station",
			54: "Street Fight Area"}
		skin.set_locations(PackedInt32Array(real.keys()), {}, real)
		var real_plan: Dictionary = skin.arrange(canvas, -1.0)
		var real_list: Rect2 = real_plan["list"]
		var real_rows: Array[Dictionary] = skin.list_rows(real_list)
		var same_px: bool = true
		for row: Dictionary in real_rows:
			same_px = same_px and DictRead.as_int(row["px"]) == XxiMapSkin.BODY_PX
		h.check("layout.%s.every_open_location_has_a_row_at_one_size" % tag, real_rows.size() == 5 and same_px, "%d rows" % real_rows.size())
		var real_well: Rect2 = real_plan["well"]
		h.check("layout.%s.picture_keeps_a_usable_well" % tag, real_well.size.y >= 56.0, "%.1f" % real_well.size.y)
		skin.set_locations(many, {}, names)
		for content: float in [-1.0, 12.0, 120.0, 4000.0]:
			var plan: Dictionary = skin.arrange(canvas, content)
			var sub: String = "%s.%s" % [tag, "plain" if content < 0.0 else str(int(content))]
			var frame: Rect2 = plan["frame"]
			var window: Rect2 = plan["window"]
			var panel: Rect2 = plan["panel"]
			var glass: Rect2 = plan["glass"]
			var strip: Rect2 = plan["strip"]
			var caption: Rect2 = plan["caption"]
			var name_box: Rect2 = plan["name"]
			var well: Rect2 = plan["well"]
			var list: Rect2 = plan["list"]
			var dialog: Rect2 = plan["dialog"]
			var card: Rect2 = plan["card"]
			var short: Rect2 = plan["short"]
			var top: Rect2 = plan["top"]
			var bottom: Rect2 = plan["bottom"]
			var area: Rect2 = Rect2(Vector2.ZERO, canvas)
			h.check("layout.%s.bars_span_the_canvas" % sub, is_equal_approx(top.size.x, canvas.x)
				and is_equal_approx(bottom.size.x, canvas.x) and is_equal_approx(bottom.end.y, canvas.y))
			h.check("layout.%s.frame_between_the_bars" % sub, is_equal_approx(frame.position.y, top.end.y)
				and is_equal_approx(frame.end.y, bottom.position.y) and _inside(frame, area))
			h.check("layout.%s.panel_docked_right" % sub, is_equal_approx(panel.end.x, canvas.x)
				and is_equal_approx(panel.position.x, frame.end.x) and is_equal_approx(panel.size.y, frame.size.y))
			h.check("layout.%s.window_inside_frame" % sub, _inside(window, frame) and window.size.x > 200.0 and window.size.y > 200.0)
			h.check("layout.%s.glass_inside_panel" % sub, _inside(glass, panel))
			h.check("layout.%s.strip_and_caption_in_glass" % sub, _inside(strip, glass) and _inside(caption, strip))
			h.check("layout.%s.name_below_the_strip" % sub, _inside(name_box, glass)
				and name_box.size.y >= 0.0 and name_box.position.y >= strip.end.y)
			h.check("layout.%s.well_below_the_name" % sub, _inside(well, glass)
				and well.position.y >= name_box.end.y)
			h.check("layout.%s.list_below_the_well" % sub, _inside(list, glass) and _apart(list, well))
			h.check("layout.%s.dialog_inside_window" % sub, _inside(dialog, window))
			h.check("layout.%s.card_inside_window" % sub, _inside(card, window) and _inside(short, card))
			h.check("layout.%s.nothing_over_the_panel" % sub, _apart(window, panel))
			h.check("layout.%s.list_and_picture_keep_their_room" % sub, well.size.y >= 40.0
				and list.size.y > 0.0 and _inside(name_box, glass))
		var pin: Rect2 = XxiMapSkin.window_in_plate(canvas, Vector2(640.0, 480.0))
		var win: Rect2 = XxiMapSkin.window_for(canvas)
		h.check("layout.%s.plate_window_is_a_fraction" % tag, is_equal_approx(pin.position.x * canvas.x / 640.0, win.position.x)
			and is_equal_approx(pin.end.y * canvas.y / 480.0, win.end.y))
	h.equal("layout.empty_canvas_has_no_plate_window", XxiMapSkin.window_in_plate(Vector2.ZERO, Vector2(640.0, 480.0)), Rect2())
	skin.set_locations(PackedInt32Array(), {}, {})
	h.check("layout.type_is_large", XxiMapSkin.SHORT_PX >= 14 and XxiMapSkin.FIGURE_PX >= 26)
	# Sprint 145 round 2: every functional caption of the map (rows, header, nameplate name and action line, equipment-points label) is one
	# body size, larger than the 13 the rows had; the narrow display face keeps only the figure.
	h.check("layout.captions_share_one_body_size", XxiMapSkin.BODY_PX >= 15 and XxiMapSkin.ROW_PX == XxiMapSkin.BODY_PX
		and XxiMapSkin.NAME_PX == XxiMapSkin.BODY_PX and XxiMapSkin.TAG_PX == XxiMapSkin.BODY_PX
		and XxiMapSkin.TAG_SUB_PX == XxiMapSkin.BODY_PX and XxiMapSkin.LABEL_PX == XxiMapSkin.BODY_PX)
	h.check("grade.keeps_the_pictures_colours", not XxiMapSkin.GRADE.contains("tint") and not XxiMapSkin.GRADE.contains("scan")
		and not XxiMapSkin.GRADE.contains("grid") and not XxiMapSkin.GRADE.contains("tone"))


func _pictures(h: TestHarness, skin: XxiMapSkin) -> void:
	var raw: Image = Image.create(20, 10, false, Image.FORMAT_RGBA8)
	var small: ImageTexture = ImageTexture.create_from_image(raw)
	var big: Texture2D = skin.prepare_picture(small)
	h.equal("picture.enlarged_three_times", [big.get_width(), big.get_height()], [60, 30])
	h.check("picture.enlarged_once_then_cached", skin.prepare_picture(small) == big)
	h.check("picture.null_stays_null", skin.prepare_picture(null) == null)
	# The badge's photo frame is cut from the badge: the box of the blue frame, not the leader line that leaves its far corner.
	var badge: Image = Image.create(30, 24, false, Image.FORMAT_RGBA8)
	var blue: Color = Color(0.1, 0.1, 0.9, 1.0)
	for x: int in range(2, 14):
		for y: int in [3, 12]:
			badge.set_pixel(x, y, blue)
	for y: int in range(3, 13):
		for x: int in [2, 13]:
			badge.set_pixel(x, y, blue)
	for k: int in range(8):
		badge.set_pixel(14 + k, 12 + k, blue)
	h.equal("picture.frame_is_the_box_not_the_leader", XxiMapSkin._frame_of(badge), Rect2i(2, 3, 12, 10))
	h.equal("picture.no_frame_no_crop", XxiMapSkin._frame_of(Image.create(20, 10, false, Image.FORMAT_RGBA8)), Rect2i())


func _keys(h: TestHarness, skin: XxiMapSkin) -> void:
	var labels: Array[String] = ["Unit Menu", "Save game", "Options", "End game"]
	var buttons: Array[Button] = []
	for text: String in labels:
		var button: Button = Button.new()
		button.text = text
		buttons.append(button)
	skin.lay_out_keys(buttons, buttons[0])
	h.check("keys.docked_to_the_bottom", buttons[0].anchor_top == 1.0 and buttons[3].anchor_top == 1.0
		and buttons[0].offset_bottom < 0.0)
	h.check("keys.order_kept_from_the_left", buttons[0].offset_left < buttons[1].offset_left
		and buttons[1].offset_left < buttons[2].offset_left and buttons[2].offset_left < buttons[3].offset_left)
	h.check("keys.primary_is_the_widest", buttons[0].offset_right - buttons[0].offset_left
		> buttons[1].offset_right - buttons[1].offset_left)
	h.check("keys.no_overlap", buttons[1].offset_left > buttons[0].offset_right and buttons[2].offset_left > buttons[1].offset_right
		and buttons[3].offset_left > buttons[2].offset_right)
	h.equal("keys.text_untouched", [buttons[0].text, buttons[3].text], ["Unit Menu", "End game"])
	# Sprint 145 round 4: the keys in the body face at the body size, like every other caption (no longer the display face).
	h.check("keys.in_the_body_face", buttons[0].get_theme_font("font") == skin._label and buttons[3].get_theme_font("font") == skin._label
		and buttons[0].get_theme_font_size("font_size") == XxiMapSkin.BODY_PX and XxiMapSkin.KEY_PX == XxiMapSkin.BODY_PX)
	h.check("keys.row_fits_the_narrowest_canvas", buttons[3].offset_right <= XxiMapSkin.CANVAS_MIN_W)
	var one: Array[PackedStringArray] = [PackedStringArray(["GO"]), PackedStringArray(["GO"])]
	var fit: Dictionary = skin.key_layout(one, 1)
	var widths: PackedFloat32Array = fit["widths"]
	var short_px: int = fit["px"]
	h.equal("keys.short_labels_keep_the_minimum_widths", [short_px, Array(widths)],
		[XxiMapSkin.KEY_PX, [XxiMapSkin.KEY_W, XxiMapSkin.KEY_PRIMARY_W]])
	var long: Array[PackedStringArray] = [PackedStringArray(["A VERY LONG LABEL THAT NO ROW CAN HOLD AT ANY SIZE"]),
		PackedStringArray(["ANOTHER VERY LONG LABEL THAT NO ROW CAN HOLD AT ANY SIZE"]), PackedStringArray(["CONTINUE"])]
	fit = skin.key_layout(long, 2)
	var floor_px: int = fit["px"]
	var floor_fits: bool = fit["fits"]
	h.check("keys.floor_is_reached_and_reported", floor_px == XxiMapSkin.KEY_FLOOR_PX and not floor_fits)
	for button: Button in buttons:
		button.free()


# --- the screen under the skin is the same screen ----------------------------------------------

func _host(corner: String, mission: String) -> CampaignHost:
	var host: CampaignHost = CampaignHost.create(_cache_dir, CacheFixture.balance(), _strings)
	host.save_dir = "%s/%s" % [SCRATCH_DIR + "_saves", corner]
	var _state: CampaignState = host.start_new(1, 1)
	if not mission.is_empty():
		host.state.mission = mission
	return host


func _screen(host: CampaignHost, skin: XxiMapSkin, cells: Dictionary[int, Vector2i]) -> CampaignMapScreen:
	var map: CampaignMapScreen = CampaignMapScreen.new()
	map.host = host
	map.skin = skin
	map.has_picture = true
	map.location_cells = cells
	# A `B0` block of the shape the briefing documents have (the mission's own short briefing, here a two-line stand-in).
	map.paths = CacheFixture.paths()
	map.document = {"blocks": {CampaignMapScreen.SHORT_BLOCK: [
		{"text": "Victory:", "font": 1, "breaks": 0, "colour": 0},
		{"text": "Hold the hall.", "font": 0, "breaks": 1, "colour": 1}]}}
	map.setup(_art, _strings, _font)
	return map


func _cells_for(host: CampaignHost) -> Dictionary[int, Vector2i]:
	var out: Dictionary[int, Vector2i] = {}
	var index: int = 0
	for id: int in host.open_locations():
		out[id] = Vector2i(10 + index * 3, 5 + index)
		index += 1
	return out


## Every label and button text under a node, with the actions the buttons carry, sorted: what a player can read and press.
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
			var action: String = ""
			for connection: Dictionary in button.pressed.get_connections():
				var target: Callable = connection["callable"]
				var bound: Array = target.get_bound_arguments()
				if not bound.is_empty():
					action = str(bound[0])
			out.append("B:%s=%s" % [action, button.text])
		_collect(child, out)


func _screens(h: TestHarness, args: PackedStringArray) -> void:
	for mission: String in ["", "_C_102"]:
		var tag: String = "screen.%s" % ("start" if mission.is_empty() else mission)
		var plain_host: CampaignHost = _host("plain" + mission, mission)
		var skin_host: CampaignHost = _host("skin" + mission, mission)
		var skin: XxiMapSkin = XxiMapSkin.from_args(args, "C:/hd")
		if skin == null:
			h.check(tag + ".skin_built", false, "no skin")
			return
		var ids: PackedInt32Array = plain_host.open_locations()
		h.check(tag + ".has_open_locations", ids.size() > 0)
		var cells: Dictionary[int, Vector2i] = _cells_for(plain_host)
		var plain: CampaignMapScreen = _screen(plain_host, null, cells)
		var skinned: CampaignMapScreen = _screen(skin_host, skin, cells)

		# Today's screen: every text and every button, with the same action, in the skinned one.
		h.equal(tag + ".same_labels_and_keys", _face_of(skinned.root()), _face_of(plain.root()))
		var key_count: int = 0
		for entry: String in _face_of(plain.root()):
			if entry.begins_with("B:"):
				key_count += 1
		h.equal(tag + ".keys_are_the_four", key_count, 4, str(_face_of(plain.root())))
		h.equal(tag + ".same_actions", _actions_of(skinned), _actions_of(plain))
		h.equal(tag + ".same_caption", skinned._caption.text, plain._caption.text)
		h.check(tag + ".caption_names_the_points", skinned._caption.text.contains(str(skin_host.state.points(0))))
		h.equal(tag + ".same_open_locations", Array(skin_host.open_locations()), Array(ids))
		h.equal(tag + ".skin_knows_every_open_location", Array(skin._ids), Array(ids))
		var names_ok: bool = true
		for id: int in ids:
			names_ok = names_ok and DictRead.as_string(skin._names.get(id, "")) == skinned.label_for(CampaignMapScreen.BANK_LOCATIONS, id)
			names_ok = names_ok and DictRead.as_int(skin._bands.get(id, -2)) == CampaignMapScreen.badge_band(id)
		h.check(tag + ".skin_lists_the_1997_names_and_bands", names_ok)
		h.equal(tag + ".skin_has_one_key_per_button", skin._keys.size(), _actions_of(plain).size())
		# The focus (what the panel and the lit sign lead with): the first location until the pointer is on one; no name raised.
		h.equal(tag + ".focus_is_the_first_location_at_rest", [skin.focus(), skin.hovered(), skinned._name.text], [ids[0], -1, ""])
		h.check(tag + ".caption_label_is_clear_while_the_figure_is_drawn", is_zero_approx(skinned._caption.modulate.a))
		h.check(tag + ".at_most_one_picture_per_location", skin._pictures.size() <= ids.size())

		# The pointer test speaks the plate's units: the skin's hole as a fraction, today's hole without it.
		h.equal(tag + ".plain_window_is_the_1997_one", plain.plate_window(), CampaignScreen.PLATE_WINDOW)
		h.equal(tag + ".skinned_window_is_the_skins", skinned.plate_window(),
			XxiMapSkin.window_in_plate(skin.canvas(), CampaignScreen.PLATE_SIZE))
		h.equal(tag + ".skin_draws_the_plate_itself", [skinned.plate_name(), plain.plate_name()],
			[CampaignScreen.PLATE_NONE, CampaignMapScreen.PLATE_MAP])

		# Hover and click: the same words, the same `chose`.
		var seen_plain: PackedStringArray = PackedStringArray()
		var seen_skin: PackedStringArray = PackedStringArray()
		plain.chose.connect(func(what: String) -> void: seen_plain.append(what))
		skinned.chose.connect(func(what: String) -> void: seen_skin.append(what))
		var hover_same: bool = true
		for id: int in ids:
			if not cells.has(id):
				continue
			plain.world_hover(cells[id])
			skinned.world_hover(cells[id])
			hover_same = hover_same and plain._name.text == skinned._name.text and plain.hovered == skinned.hovered
			hover_same = hover_same and skin.hovered() == id and plain._name.text.contains(plain.label_for(CampaignMapScreen.BANK_LOCATIONS, id))
			plain.world_click(cells[id])
			skinned.world_click(cells[id])
		h.check(tag + ".hover_says_the_same", hover_same)
		h.equal(tag + ".click_reaches_the_same_chose", seen_skin, seen_plain)
		h.equal(tag + ".one_chose_per_location", seen_plain.size(), cells.size())
		plain.world_hover(Vector2i(-50, -50))
		skinned.world_hover(Vector2i(-50, -50))
		h.check(tag + ".hover_leaves", skin.hovered() == -1 and skinned._name.text.is_empty() and plain._name.text.is_empty() and skin.focus() == ids[0])
		h.equal(tag + ".a_cell_off_the_map_is_nothing", [skinned.location_at(Vector2i(-50, -50)), plain.location_at(Vector2i(-50, -50))], [-1, -1])

		# `B`: the short briefing is the same box on and off, raised and taken down by the same key.
		h.check(tag + ".no_box_before_b", plain._short == null and skinned._short == null)
		plain.toggle_short_briefing()
		skinned.toggle_short_briefing()
		h.check(tag + ".b_raises_the_box_on_both", plain._short != null and skinned._short != null)
		h.check(tag + ".skin_follows_the_box", skin._short == skinned._short)
		var plan: Dictionary = skin.plan()
		var card: Rect2 = plan["card"]
		var window: Rect2 = plan["window"]
		h.check(tag + ".card_stays_in_the_window", window.grow(0.01).encloses(card))
		var order: Node = skinned.root()
		h.check(tag + ".keys_stay_above_the_box", skinned._short.get_index() < skinned._buttons_row().get_index()
			and skinned._buttons_row().get_index() == order.get_child_count() - 1)
		# End game asks, and answers No / Yes, the same way.
		plain._on_pressed(CampaignMapScreen.END_GAME)
		skinned._on_pressed(CampaignMapScreen.END_GAME)
		h.equal(tag + ".end_game_asks", [skinned.pending, skinned._caption.text], [plain.pending, plain._caption.text])
		h.equal(tag + ".end_game_offers_no_and_yes", _actions_of(skinned), _actions_of(plain))
		h.check(tag + ".skin_raises_its_dialog", skin._alert and not skin._keys.is_empty())
		h.check(tag + ".the_question_label_is_shown_and_the_figure_keeps_the_points",
			is_equal_approx(skinned._caption.modulate.a, 1.0) and skin._points_text.contains(str(skin_host.state.points(0))))
		h.check(tag + ".keys_stay_above_the_box_while_asking", skinned._short.get_index() < skinned._buttons_row().get_index())
		if cells.has(ids[0]):
			plain.world_click(cells[ids[0]])
			skinned.world_click(cells[ids[0]])
		h.equal(tag + ".no_click_while_asking", seen_skin.size(), seen_plain.size())
		plain._on_pressed(CampaignScreen.CANCEL)
		skinned._on_pressed(CampaignScreen.CANCEL)
		h.equal(tag + ".no_closes_the_question", [skinned.pending, skinned._caption.text], [plain.pending, plain._caption.text])
		h.check(tag + ".skin_drops_its_dialog", not skin._alert)
		h.equal(tag + ".same_actions_again", _actions_of(skinned), _actions_of(plain))
		plain.toggle_short_briefing()
		skinned.toggle_short_briefing()
		h.check(tag + ".b_again_takes_it_down", plain._short == null and skinned._short == null and skin._short == null)

		plain.free()
		skinned.free()
	_clear(SCRATCH_DIR + "_saves")


func _actions_of(screen: CampaignScreen) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for button: Button in _buttons_of(screen):
		for connection: Dictionary in button.pressed.get_connections():
			var target: Callable = connection["callable"]
			var bound: Array = target.get_bound_arguments()
			if not bound.is_empty() and typeof(bound[0]) == TYPE_STRING:
				out.append(str(bound[0]))
	return out


func _buttons_of(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		var button: Button = child as Button
		if button != null:
			out.append(button)
		out.append_array(_buttons_of(child))
	return out
