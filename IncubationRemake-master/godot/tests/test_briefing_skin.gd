extends TestSuite

## The XXI briefing skin (sprint 136, `--xxi-briefing=DIR`, off by default).
##
## Oracle boundary: **specification-only**. It is the remake's own presentation: nothing here compares with the
## original. What is checked is the half this repository owns -- that the switch needs its flag, `--hd` and a readable
## pack, that a malformed pack is refused whole, how the paragraph roles are read out of a block, and that the layout
## the skin hands back (text column, hero, cards) keeps every part inside its pane and clear of the others on both
## canvases the project draws (4:3 and 16:9), for every picture count the programme has.

## Where this suite writes its small generated pack.
const SCRATCH_DIR: String = "user://tests/briefing_skin"
const CANVASES: Array[Vector2] = [Vector2(640.0, 480.0), Vector2(868.0, 480.0), Vector2(640.0, 560.0)]


func run(h: TestHarness) -> void:
	h.begin("briefing_skin", TestHarness.ORACLE_SPEC)
	_switch(h)
	_pack_check(h)
	_placement(h)
	_roles(h)
	_sizes(h)
	_generated_pack(h)


func _switch(h: TestHarness) -> void:
	h.check("switch.no_arg_no_dir", XxiBriefingSkin.dir_from_args(PackedStringArray()) == "")
	h.check("switch.dir_parsed", XxiBriefingSkin.dir_from_args(
		PackedStringArray(["--x", "--xxi-briefing=C:/pack"])) == "C:/pack")
	h.check("switch.last_dir_wins", XxiBriefingSkin.dir_from_args(
		PackedStringArray(["--xxi-briefing=a", "--xxi-briefing=b"])) == "b")
	h.check("switch.off_named", XxiBriefingSkin.is_off(PackedStringArray(["--xxi-off=hud,briefing"])))
	h.check("switch.off_not_named", not XxiBriefingSkin.is_off(PackedStringArray(["--xxi-off=hud"])))
	h.check("switch.off_without_arg", not XxiBriefingSkin.is_off(PackedStringArray()))
	h.check("switch.null_without_arg", XxiBriefingSkin.from_args(PackedStringArray(), "C:/hd") == null)
	h.check("switch.null_without_hd",
		XxiBriefingSkin.from_args(PackedStringArray(["--xxi-briefing=C:/pack"]), "") == null)
	h.check("switch.null_when_off", XxiBriefingSkin.from_args(
		PackedStringArray(["--xxi-briefing=C:/pack", "--xxi-off=briefing"]), "C:/hd") == null)
	h.check("switch.null_without_pack", XxiBriefingSkin.from_args(
		PackedStringArray(["--xxi-briefing=res://no_such_pack_136"]), "C:/hd") == null)
	h.check("off.briefing_listed_in_xxi_off_parts", XxiLighting.OFF_PARTS.has(XxiBriefingSkin.OFF_NAME))


func _good_layout() -> Dictionary:
	var nine: Dictionary = {}
	for name: String in XxiBriefingSkin.NINE_NAMES:
		nine[name] = {"file": name + ".png", "margin": [2, 2, 2, 2], "inner": [3, 3, 3, 3]}
	var tiles: Dictionary = {}
	for name: String in XxiBriefingSkin.TILE_NAMES:
		tiles[name] = {"file": name + ".png"}
	var colours: Dictionary = {}
	for name: String in XxiBriefingSkin.COLOR_NAMES:
		colours[name] = [10, 200, 120]
	return {"schema": XxiBriefingSkin.SCHEMA, "scale": 2.5, "fonts": {"regular": "a.ttf", "bold": "b.ttf",
		"stencil": "c.ttf"}, "colors": colours, "tiles": tiles, "nine": nine}


func _pack_check(h: TestHarness) -> void:
	h.check("pack.accepted", XxiBriefingSkin._check_pack(_good_layout()) == "")
	h.check("pack.not_object", XxiBriefingSkin._check_pack(null) != ""
		and XxiBriefingSkin._check_pack([1, 2]) != "")
	var bad: Dictionary = _good_layout()
	bad["schema"] = "xxi.briefing/1"
	h.check("pack.old_schema_refused", XxiBriefingSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad["scale"] = 0
	h.check("pack.scale_refused", XxiBriefingSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad.erase("fonts")
	h.check("pack.fonts_refused", XxiBriefingSkin._check_pack(bad) != "")
	bad = _good_layout()
	var nine: Dictionary = bad["nine"]
	nine.erase("pane")
	h.check("pack.missing_piece_refused", XxiBriefingSkin._check_pack(bad) != "")
	bad = _good_layout()
	nine = bad["nine"]
	nine["card"] = {"file": "card.png", "margin": [2, 2, 2], "inner": [1, 1, 1, 1]}
	h.check("pack.short_margin_refused", XxiBriefingSkin._check_pack(bad) != "")
	bad = _good_layout()
	nine = bad["nine"]
	nine["card"] = {"file": "card.png", "margin": [2, -1, 2, 2], "inner": [1, 1, 1, 1]}
	h.check("pack.negative_margin_refused", XxiBriefingSkin._check_pack(bad) != "")
	bad = _good_layout()
	var colours: Dictionary = bad["colors"]
	colours["teal"] = [1, 2]
	h.check("pack.short_colour_refused", XxiBriefingSkin._check_pack(bad) != "")
	bad = _good_layout()
	var tiles: Dictionary = bad["tiles"]
	tiles.erase("hazard")
	h.check("pack.missing_tile_refused", XxiBriefingSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad["heroes"] = [1]
	h.check("pack.heroes_must_be_an_object", XxiBriefingSkin._check_pack(bad) != "")
	bad = _good_layout()
	bad["heroes"] = {"_C_141": "hero.png"}
	h.check("pack.heroes_accepted", XxiBriefingSkin._check_pack(bad) == "")


func _placement(h: TestHarness) -> void:
	var control: Control = Control.new()
	XxiBriefingSkin.place(control, Vector2(84.0, 77.0), Vector2(280.0, 276.0))
	h.equal("place.anchors_top_left", [control.anchor_left, control.anchor_top, control.anchor_right,
		control.anchor_bottom], [0.0, 0.0, 0.0, 0.0])
	h.equal("place.offsets_are_units", [control.offset_left, control.offset_top, control.offset_right,
		control.offset_bottom], [84.0, 77.0, 364.0, 353.0])
	control.free()


func _span(text: String, font: int, breaks: int) -> Dictionary:
	return {"text": text, "font": font, "breaks": breaks, "colour": 0 if font == 1 else 1}


func _roles(h: TestHarness) -> void:
	var spans: Array = [_span("Mission Briefing:", 1, 0), _span("Go.", 0, 1), _span("Victory Conditions:", 1, 2),
		_span("Win.", 0, 1), _span("Win more.", 0, 1), _span("Defeat Conditions:", 1, 2), _span("Lose.", 0, 1)]
	var roles: PackedInt32Array = XxiBriefingSkin.roles_for(spans)
	h.equal("roles.three_headings", Array(roles), [XxiBriefingSkin.ROLE_HEADING, XxiBriefingSkin.ROLE_BODY,
		XxiBriefingSkin.ROLE_BODY, XxiBriefingSkin.ROLE_HEADING, XxiBriefingSkin.ROLE_VICTORY,
		XxiBriefingSkin.ROLE_VICTORY, XxiBriefingSkin.ROLE_BODY, XxiBriefingSkin.ROLE_HEADING,
		XxiBriefingSkin.ROLE_DEFEAT])
	var tips: Array = [_span("Tips:", 1, 0), _span("- one", 0, 2), _span("- two", 0, 2)]
	h.equal("roles.tips_have_no_victory", Array(XxiBriefingSkin.roles_for(tips)), [XxiBriefingSkin.ROLE_HEADING,
		XxiBriefingSkin.ROLE_BODY, XxiBriefingSkin.ROLE_BODY, XxiBriefingSkin.ROLE_BODY, XxiBriefingSkin.ROLE_BODY])
	var plain: Array = [_span("Just text.", 0, 0)]
	h.equal("roles.plain_block", Array(XxiBriefingSkin.roles_for(plain)), [XxiBriefingSkin.ROLE_BODY])
	h.equal("roles.empty_block", XxiBriefingSkin.roles_for([]).size(), 0)
	var joined: Array = [_span("Head:", 1, 0), _span("one ", 0, 1), _span("same paragraph", 0, 0)]
	h.equal("roles.spans_of_one_paragraph", Array(XxiBriefingSkin.roles_for(joined)),
		[XxiBriefingSkin.ROLE_HEADING, XxiBriefingSkin.ROLE_BODY])


func _sizes(h: TestHarness) -> void:
	h.equal("size.floor_is_the_1997_readable_size", XxiBriefingSkin.BODY_FLOOR, BriefingText.READABLE_SIZE)
	h.equal("size.never_under_the_floor", XxiBriefingSkin.start_size(10.0), XxiBriefingSkin.BODY_FLOOR)
	h.equal("size.never_over_the_cap", XxiBriefingSkin.start_size(5000.0), XxiBriefingSkin.BODY_CAP)
	var mid: int = XxiBriefingSkin.start_size(320.0)
	h.check("size.4to3_column_is_larger_than_1997", mid > XxiBriefingSkin.BODY_FLOOR, "got %d" % mid)
	# About fifty characters a line at the start size, never under forty-five nor over seventy at the cap.
	var chars: float = 320.0 / (float(mid) * XxiBriefingSkin.BODY_EM)
	h.check("size.line_length_45_to_70", chars >= 45.0 and chars <= 70.0, "got %.1f" % chars)
	h.check("size.wide_column_line_length_at_most_70", 452.0 / (float(XxiBriefingSkin.start_size(452.0))
		* XxiBriefingSkin.BODY_EM) <= 70.0)


func _write_pack(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.4, 0.3, 1.0))
	for name: String in XxiBriefingSkin.NINE_NAMES + XxiBriefingSkin.TILE_NAMES:
		image.save_png(dir.path_join(name + ".png"))
	var layout: Dictionary = _good_layout()
	layout["heroes"] = {"_C_141": "steel.png"}
	var file: FileAccess = FileAccess.open(dir.path_join("layout.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(layout))
		file.close()


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return outer.grow(0.01).encloses(inner)


func _apart(a: Rect2, b: Rect2) -> bool:
	return not a.grow(-0.01).intersects(b.grow(-0.01))


func _naturals(count: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var shapes: Array[Vector2] = [Vector2(180.0, 137.0), Vector2(120.0, 110.0), Vector2(50.0, 79.0), Vector2(69.0, 61.0)]
	for i: int in range(count):
		out.append(shapes[i % shapes.size()])
	return out


func _words(count: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var lines: PackedStringArray = PackedStringArray(["", "Block both tubes. Before...and after.",
		"One has to stand on the \"A\" square.", "Sergeant Bratt must survive."])
	for i: int in range(count):
		out.append(lines[i % lines.size()])
	return out


func _layout_checks(h: TestHarness, skin: XxiBriefingSkin) -> void:
	for canvas: Vector2 in CANVASES:
		for count: int in range(0, 5):
			for still: bool in [true, false]:
				var tag: String = "%dx%d.%d.%s" % [canvas.x, canvas.y, count, "still" if still else "first"]
				var plan: Dictionary = skin.arrange(canvas, _naturals(count), _words(count), still)
				var left: Rect2 = plan["left"]
				var right: Rect2 = plan["right"]
				var text: Rect2 = plan["text"]
				var hero: Rect2 = plan["hero"]
				var hero_pic: Rect2 = plan["hero_pic"]
				var strip: Rect2 = plan["strip"]
				var slots: Array = plan["slots"]
				h.check("layout.%s.panes_fill_the_width" % tag, is_equal_approx(left.size.x + right.size.x, canvas.x)
					and is_equal_approx(right.position.x, left.end.x))
				h.check("layout.%s.panes_between_the_bars" % tag, is_equal_approx(left.position.y, XxiBriefingSkin.TOP_H)
					and is_equal_approx(left.end.y, canvas.y - XxiBriefingSkin.BOTTOM_H))
				h.check("layout.%s.text_inside_left_pane" % tag, _inside(text, left) and text.size.x > 100.0 and text.size.y > 100.0)
				h.check("layout.%s.hero_inside_right_pane" % tag, _inside(hero, right) and _inside(hero_pic, hero)
					and _inside(strip, hero) and _apart(hero_pic, strip))
				h.check("layout.%s.text_clear_of_hero" % tag, _apart(text, hero))
				h.equal("layout.%s.one_slot_per_picture" % tag, slots.size(), count)
				var cards: Array[Rect2] = []
				for index: int in range(slots.size()):
					var slot: Dictionary = slots[index]
					var pic: Rect2 = slot["pic"]
					var line: Rect2 = slot["caption"]
					var is_hero: bool = slot["hero"]
					var cell: Rect2 = slot["card"]
					if is_hero:
						h.check("layout.%s.hero_slot_is_the_first_picture_without_a_still" % tag, index == 0 and not still)
						h.check("layout.%s.hero_slot_stands_in_the_frame" % tag, _inside(pic, hero))
						continue
					cards.append(cell)
					h.check("layout.%s.card_%d_inside_right_pane" % [tag, index], _inside(cell, right))
					h.check("layout.%s.card_%d_clear_of_hero" % [tag, index], _apart(cell, hero))
					h.check("layout.%s.card_%d_holds_picture_and_caption" % [tag, index], _inside(pic, cell)
						and _inside(line, cell) and pic.size.x > 8.0 and pic.size.y > 8.0)
				for a: int in range(cards.size()):
					for b: int in range(a + 1, cards.size()):
						h.check("layout.%s.cards_%d_%d_apart" % [tag, a, b], _apart(cards[a], cards[b]))
				var strip_words: String = plan["hero_text"]
				h.equal("layout.%s.strip_text_only_without_a_picture_hero" % tag, strip_words.is_empty(), not still and count > 0)


## Sprint 145 round 2: ONE right column for every block -- the hero frame, the mission card and the objectives band stand at the
## same place whatever the block holds (0 to 3 other pictures, a still or not); the band shows the victory lines only when it has no
## card; the 1997 authoring note is left out and the victory lines are read from the roles.
func _one_layout(h: TestHarness, skin: XxiBriefingSkin) -> void:
	for canvas: Vector2 in CANVASES:
		var first: Dictionary = skin.arrange(canvas, _naturals(0), _words(0), true)
		var hero0: Rect2 = first["hero"]
		var card0: Rect2 = first["dossier"]
		var band0: Rect2 = first["band"]
		var right: Rect2 = first["right"]
		var tag0: String = "%dx%d" % [canvas.x, canvas.y]
		h.check("one_layout.%s.card_and_band_inside_and_apart" % tag0, _inside(card0, right) and _inside(band0, right)
			and _apart(card0, hero0) and _apart(band0, card0) and card0.size.y > 20.0 and band0.size.y >= XxiBriefingSkin.OBJ_BAND_MIN_H)
		for count: int in range(0, 5):
			for still: bool in [true, false]:
				var tag: String = "%s.%d.%s" % [tag0, count, "still" if still else "first"]
				var plan: Dictionary = skin.arrange(canvas, _naturals(count), _words(count), still)
				var hero: Rect2 = plan["hero"]
				var card: Rect2 = plan["dossier"]
				var band: Rect2 = plan["band"]
				# Four cards may grow the band (the hero gives way); up to three never change anything.
				var cards_n: int = count if still else maxi(count - 1, 0)
				if cards_n <= XxiBriefingSkin.OBJ_COLS:
					h.check("one_layout.%s.same_geometry" % tag, hero.is_equal_approx(hero0) and card.is_equal_approx(card0)
						and band.is_equal_approx(band0))
				else:
					h.check("one_layout.%s.grown_band_keeps_the_order" % tag, _apart(hero, card) and _apart(card, band)
						and band.size.y <= XxiBriefingSkin.OBJ_BAND_MAX_H and is_equal_approx(band.end.y, band0.end.y))
				var cards: int = count if still else maxi(count - 1, 0)
				var objective: Rect2 = plan["objective"]
				h.equal("one_layout.%s.objective_card_only_without_cards" % tag, objective.size.y > 0.0, cards == 0)
				for slot: Variant in DictRead.as_array(plan["slots"]):
					var s: Dictionary = DictRead.as_dict(slot)
					if DictRead.as_bool(s.get("hero", false)):
						continue
					var cell: Rect2 = s["card"]
					h.check("one_layout.%s.cards_in_the_band" % tag, _inside(cell, band.grow(0.01)))
	var spans: Array = [_span("Mission Briefing:", 1, 0), _span("Go.", 0, 2), _span("Victory Conditions:", 1, 2),
		_span("Reach the ", 0, 2), _span("red exit area.", 0, 0), _span("Defeat Conditions:", 1, 2), _span("Bratt dies.", 0, 2),
		_span("** Short briefing (only the victory and defeat conditions)*", 0, 1)]
	h.check("notes.authoring_note_is_known", XxiBriefingSkin.is_authoring_note("** Short briefing (only the victory and defeat conditions)*")
		and not XxiBriefingSkin.is_authoring_note("Reach the red exit area.") and not XxiBriefingSkin.is_authoring_note("* * *"))
	var kept: Array = XxiBriefingSkin.without_notes(spans)
	h.equal("notes.without_notes_drops_only_the_note", kept.size(), spans.size() - 1)
	h.equal("objectives.victory_lines", Array(XxiBriefingSkin.objectives_for(kept)), ["Reach the red exit area."])


## Long labels (German and Russian ones are longer than the English): a key grows to hold its label, the label only
## shrinks when the whole row would not fit the narrowest canvas, and never under the floor.
func _keys_grow(h: TestHarness, skin: XxiBriefingSkin) -> void:
	var face: Font = skin._spaced(skin._bold, 1)
	var short: Array[PackedStringArray] = [PackedStringArray(["OK"]), PackedStringArray(["GO"]), PackedStringArray(["GO"])]
	var fit: Dictionary = skin.key_layout(short, 2)
	var short_px: int = fit["px"]
	var short_widths: PackedFloat32Array = fit["widths"]
	h.equal("keys.short_labels_keep_the_minimum_widths", [short_px, Array(short_widths)],
		[XxiBriefingSkin.KEY_PX, [XxiBriefingSkin.KEY_W, XxiBriefingSkin.KEY_W, XxiBriefingSkin.KEY_PRIMARY_W]])
	var long: Array[PackedStringArray] = [PackedStringArray(["ZURUECK ZUM EINSATZ"]),
		PackedStringArray(["TIPPS", "EINSATZBESPRECHUNG"]), PackedStringArray(["WEITER"])]
	fit = skin.key_layout(long, 2)
	var widths: PackedFloat32Array = fit["widths"]
	var px: int = fit["px"]
	var fits: bool = fit["fits"]
	var total: float = 2.0 * XxiBriefingSkin.KEY_MARGIN + 2.0 * XxiBriefingSkin.KEY_GAP
	var held: bool = true
	for index: int in range(long.size()):
		total += widths[index]
		for text: String in long[index]:
			held = held and face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 2.0 * XxiBriefingSkin.KEY_PAD <= widths[index]
	h.check("keys.long_labels_fit_their_keys", held)
	h.check("keys.long_row_fits_the_narrowest_canvas", fits and total <= XxiBriefingSkin.CANVAS_MIN_W, "total %.1f" % total)
	h.check("keys.label_size_between_floor_and_key_size", px >= XxiBriefingSkin.KEY_FLOOR_PX and px <= XxiBriefingSkin.KEY_PX)
	h.check("keys.long_label_widens_its_key", widths[1] > XxiBriefingSkin.KEY_W)
	var absurd: Array[PackedStringArray] = [PackedStringArray(["A VERY LONG LABEL THAT NO ROW CAN HOLD AT ANY SIZE"]),
		PackedStringArray(["ANOTHER VERY LONG LABEL THAT NO ROW CAN HOLD AT ANY SIZE"]), PackedStringArray(["CONTINUE"])]
	fit = skin.key_layout(absurd, 2)
	var clipped: PackedFloat32Array = fit["widths"]
	var span: float = 2.0 * XxiBriefingSkin.KEY_MARGIN + float(clipped.size() - 1) * XxiBriefingSkin.KEY_GAP
	for width: float in clipped:
		span += width
	h.check("keys.overflow_keeps_actions_visible", span <= XxiBriefingSkin.CANVAS_MIN_W and clipped[2] >= XxiBriefingSkin.KEY_PRIMARY_W)
	var absurd_px: int = fit["px"]
	var absurd_fits: bool = fit["fits"]
	h.check("keys.absurd_row_stops_at_the_floor_and_says_so", absurd_px == XxiBriefingSkin.KEY_FLOOR_PX and not absurd_fits)
	# Through lay_out_keys: the tips key is wide enough for the label it turns into later.
	var buttons: Array[Button] = [Button.new(), Button.new(), Button.new()]
	for index: int in range(buttons.size()):
		buttons[index].text = ["Zurueck", "Tipps", "Weiter"][index]
	skin.lay_out_keys(buttons, buttons[2], {buttons[1]: ["Einsatzbesprechung"]})
	var tips_w: float = buttons[1].offset_right - buttons[1].offset_left
	var later: float = face.get_string_size("EINSATZBESPRECHUNG", HORIZONTAL_ALIGNMENT_LEFT, -1,
		buttons[1].get_theme_font_size("font_size")).x
	h.check("keys.spare_label_is_held", tips_w >= later + 2.0 * XxiBriefingSkin.KEY_PAD, "%.1f vs %.1f" % [tips_w, later])
	h.check("keys.grown_keys_do_not_overlap", buttons[1].offset_left >= buttons[0].offset_right
		and buttons[1].offset_right <= buttons[2].offset_left + 640.0)
	for button: Button in buttons:
		button.free()


## The title never shrinks under its floor; a title wider than the tab at the floor widens the label and moves the
## mission's number along instead of being cut.
func _title_floor(h: TestHarness, skin: XxiBriefingSkin) -> void:
	var naturals: Array[Vector2] = _naturals(2)
	var label: Label = Label.new()
	label.text = "Briefing"
	skin.dress_title(label)
	skin.arrange(CANVASES[0], naturals, _words(2), true)
	h.check("title.english_between_floor_and_size", skin.title_px() >= XxiBriefingSkin.TITLE_FLOOR_PX
		and skin.title_px() <= XxiBriefingSkin.TITLE_PX, "got %d" % skin.title_px())
	label.text = "EINSATZBESPRECHUNG FUER ALLE"
	skin.arrange(CANVASES[0], naturals, _words(2), true)
	h.equal("title.long_title_stops_at_the_floor", skin.title_px(), XxiBriefingSkin.TITLE_FLOOR_PX)
	var face: Font = label.get_theme_font("font")
	var wide: float = face.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, skin.title_px()).x
	h.check("title.long_title_is_not_cut", label.offset_right - label.offset_left >= wide, "%.1f vs %.1f" % [
		label.offset_right - label.offset_left, wide])
	h.check("title.mission_number_clears_the_long_title", skin.mission_x() >= label.offset_right)
	label.text = "OK"
	skin.arrange(CANVASES[0], naturals, _words(2), true)
	h.equal("title.short_title_keeps_the_bar_start", skin.mission_x(), XxiBriefingSkin.TOP_STRIP_X)
	label.free()


func _generated_pack(h: TestHarness) -> void:
	var dir: String = SCRATCH_DIR
	_write_pack(dir)
	var skin: XxiBriefingSkin = XxiBriefingSkin.from_args(
		PackedStringArray(["--xxi-briefing=" + dir]), "C:/hd")
	h.check("pack.generated_is_taken", skin != null)
	if skin != null:
		h.check("pack.generated_has_pieces", skin._nine.size() == XxiBriefingSkin.NINE_NAMES.size()
			and skin._tiles.size() == XxiBriefingSkin.TILE_NAMES.size())
		var label: Label = Label.new()
		label.text = "Briefing"
		skin.dress_caption(label)
		h.check("pack.caption_dressed", label.has_theme_font_override("font"))
		skin.dress_title(label)
		h.equal("pack.title_set_whole", label.text, "BRIEFING")
		label.free()
		_layout_checks(h, skin)
		_one_layout(h, skin)
		skin.set_mission("_C_141", "Transmitter Hall")
		h.check("mission.still_found", skin.has_still())
		skin.set_mission("_C_999", "")
		h.check("mission.no_still_for_other_missions", not skin.has_still())
		var raw: Image = Image.create(20, 10, false, Image.FORMAT_RGBA8)
		var small: ImageTexture = ImageTexture.create_from_image(raw)
		var big: Texture2D = skin.prepare_picture(small)
		h.equal("picture.enlarged_twice", [big.get_width(), big.get_height()], [40, 20])
		h.check("picture.enlarged_once_then_cached", skin.prepare_picture(small) == big)
		h.check("picture.null_stays_null", skin.prepare_picture(null) == null)
		h.check("picture.sheen_is_one_shader", skin.sheen() == skin.sheen() and skin.sheen().shader != null)
		var grid: Image = Image.create(40, 40, false, Image.FORMAT_RGBA8)
		grid.fill(Color(0.05, 0.2, 0.15))
		var on_grid: ShaderMaterial = skin.card_material(ImageTexture.create_from_image(grid))
		h.equal("card.figure_on_the_green_grid", on_grid.get_shader_parameter("figure"), true)
		grid.fill(Color(0.5, 0.5, 0.5))
		var on_grey: ShaderMaterial = skin.card_material(ImageTexture.create_from_image(grid))
		h.equal("card.photo_is_not_a_figure", on_grey.get_shader_parameter("figure"), null)
		h.check("card.one_shader_a_material_each", on_grey != on_grid and on_grey.shader == on_grid.shader)
		var buttons: Array[Button] = [Button.new(), Button.new(), Button.new()]
		for index: int in range(buttons.size()):
			buttons[index].text = ["Back", "Tips", "Continue"][index]
		skin.lay_out_keys(buttons, buttons[2])
		h.check("keys.docked_to_the_bottom", buttons[0].anchor_top == 1.0 and buttons[2].anchor_top == 1.0
			and buttons[0].offset_bottom < 0.0)
		h.check("keys.primary_pinned_right", buttons[2].anchor_left == 1.0 and buttons[0].anchor_left == 0.0)
		h.check("keys.primary_is_the_widest", buttons[2].offset_right - buttons[2].offset_left
			> buttons[0].offset_right - buttons[0].offset_left)
		h.check("keys.others_in_order_without_overlap", buttons[1].offset_left > buttons[0].offset_right)
		h.equal("keys.text_set_whole", buttons[2].text, "CONTINUE")
		for button: Button in buttons:
			button.free()
		_keys_grow(h, skin)
		_title_floor(h, skin)
		skin.free()
	var broken: String = SCRATCH_DIR + "_broken"
	_write_pack(broken)
	DirAccess.remove_absolute(broken.path_join("pane.png"))
	h.check("pack.missing_file_refused", XxiBriefingSkin.from_args(
		PackedStringArray(["--xxi-briefing=" + broken]), "C:/hd") == null)
	for folder: String in [dir, broken]:
		var access: DirAccess = DirAccess.open(folder)
		if access != null:
			for entry: String in access.get_files():
				access.remove(entry)
		DirAccess.remove_absolute(folder)
