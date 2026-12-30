extends TestSuite

## Oracle boundary: specification-only. Sprint 297's XXI reading aids are the remake's own presentation: they are
## off unless the game hands a screen its gate, and the game's gate is shut without `--hd`.


func run(h: TestHarness) -> void:
	h.begin("xxi_read", TestHarness.ORACLE_SPEC)
	var screen: CampaignScreen = CampaignScreen.new()
	h.check("read.off_without_a_gate", not screen.xxi_read(), "the default Callable is no gate")
	var inks: Array[Color] = [CampaignScreen.INK_LABEL, CampaignScreen.INK_ITEM, CampaignScreen.INK_DISABLED,
		CampaignScreen.INK_VALUE]
	var written: Array[Color] = []
	for ink: Color in inks:
		written.append(screen.readable_ink(ink))
	h.equal("read.ink_unchanged_when_off", written, inks, "every ink as the screen names it")
	h.equal("read.text_size_off", screen.text_size(CampaignScreen.FNT_LABEL), 10, "the plate's own size")
	h.equal("read.no_amber_off", screen.unavailable_ink(CampaignScreen.INK_ITEM), CampaignScreen.INK_ITEM, "1997 red")
	screen.xxi_gate = func() -> bool: return true
	h.equal("read.body_text", screen.text_size(CampaignScreen.FNT_LABEL), 13, "1.3x body text")
	h.equal("read.title_text", screen.text_size(CampaignScreen.FNT_TITLE), 16, "titles are not stepped")
	h.equal("read.mint_item", screen.readable_ink(CampaignScreen.INK_ITEM), CampaignScreen.XXI_INK_ITEM, "no red text")
	h.equal("read.amber", screen.unavailable_ink(CampaignScreen.INK_ITEM), CampaignScreen.XXI_INK_UNAVAILABLE,
		"cannot be had")
	h.check("read.no_font_without_a_pack", screen.display_font() == null, "no directory, plain face")
	h.equal("read.sentence_case", CampaignScreen.sentence_case("Select Soldier"), "Select soldier", "sentence case")
	h.equal("read.sentence_shouted", CampaignScreen.sentence_case("ITEM LIST"), "Item list", "no forced capitals")
	h.equal("read.sentence_single_letter", CampaignScreen.sentence_case("Mission A"), "Mission A", "single letters stay")
	h.equal("read.sentence_roman", CampaignScreen.sentence_case("Campaign II Select"), "Campaign II select",
		"numerals stay, plain words drop")
	h.equal("read.sentence_inner_capital", CampaignScreen.sentence_case("Load McKay Game"), "Load McKay game",
		"inner capitals stay")
	h.equal("read.sentence_nouns", CampaignScreen.sentence_case("Neuer Auftrag", false), "Neuer Auftrag",
		"another language keeps its capitals")
	var title: Label = screen.make_label("Item List")
	screen.dress_title(title)
	h.equal("read.title_case", title.text, "Item list", "a title")
	h.check("read.title_plain_face", not title.has_theme_font_override("font"), "body face")
	h.equal("read.title_size", title.get_theme_font_size("font_size"), CampaignScreen.XXI_TITLE_SIZE, "s308 size")
	h.equal("read.title_no_outline", title.get_theme_constant("shadow_outline_size"), 0, "no black outline")
	h.equal("read.title_no_shadow", title.get_theme_color("font_shadow_color").a, 0.0, "no shadow on a frame")
	screen.dress_title(title, true)
	h.check("read.painted_shadow", title.get_theme_color("font_shadow_color").a > 0.0
		and title.get_theme_constant("shadow_offset_x") == 1, "one pixel on the painted menu")
	title.free()
	screen.xxi_font_dir = "user://no_such_pack"
	var missing: String = screen.xxi_font_dir.path_join(CampaignScreen.XXI_DISPLAY_FONT)
	h.check("read.missing_font_null", screen.display_font() == null, "plain face")
	h.check("read.missing_font_cached", screen.font_failures.has(missing), "tried once, warned once")
	h.equal("read.missing_font_one_attempt", screen.font_load_attempts, 1, "one disk try, one warning")
	h.check("read.missing_font_not_retried", screen.display_font() == null and screen.display_font() == null
		and screen.font_load_attempts == 1, "a failed path is not tried or warned about again")
	var probe: CampaignScreen = CampaignScreen.new()
	h.check("read.failures_per_screen", probe.font_failures.is_empty() and not probe.font_failures.has(missing),
		"no state shared between screens (no static var)")
	probe.free()
	# Reset: a fresh screen starts with no failure on record, so the next test's first ask goes to the disk.
	screen.font_failures.clear()
	screen.font_load_attempts = 0
	h.check("read.failures_reset", screen.font_failures.is_empty() and screen.font_load_attempts == 0, "reset")
	h.check("read.retry_after_reset", screen.display_font() == null and screen.font_load_attempts == 1,
		"after a reset the path is tried once again")
	h.equal("read.scroll_cue_top", MissionSelectScreen.scroll_cue(0, 10, 74), "1-10 / 74  \u25bc", "more below")
	h.equal("read.scroll_cue_end", MissionSelectScreen.scroll_cue(64, 10, 74), "\u25b2  65-74 / 74", "more above")
	screen.free()
	var options: OptionsScreen = OptionsScreen.new()
	h.check("read.slider_plain_off", options._volume_fill(32) is StyleBoxEmpty, "1997: no fill")
	options.xxi_gate = func() -> bool: return true
	h.check("read.slider_filled", options._volume_fill(32) is StyleBoxFlat, "XXI: value fill")
	options.free()
	var main: SliceMain = SliceMain.new()
	h.check("read.shut_without_hd", not main._xxi_reading(), "no --hd directory: the 1997 screens")
	main.free()
	_panes(h)
	_hint_pane(h)


## Sprint 323: the hover hint takes a pane on the XXI path only; its words and size stay.
static func _hint_pane(h: TestHarness) -> void:
	var owner_screen: CampaignScreen = CampaignScreen.new()
	var held: Control = Control.new()
	owner_screen.add_child(held)
	var hint: HintControl = HintControl.over(held, "Ammo", null, 10, CampaignScreen.INK_LABEL)
	var plain: PanelContainer = hint._make_custom_tooltip("Ammo")
	var plain_box: StyleBoxFlat = plain.get_theme_stylebox("panel")
	h.check("hint.off_1997_box", not hint.xxi_read() and plain_box.bg_color == HintControl.BACKING
		and plain_box.border_color == HintControl.BORDER and plain_box.border_width_left == 1
		and plain_box.content_margin_left == HintControl.PAD_X and plain.draw.get_connections().is_empty(),
		"the 1997 box, nothing drawn over it")
	owner_screen.xxi_gate = func() -> bool: return true
	var lit: PanelContainer = hint._make_custom_tooltip("Ammo")
	var lit_box: StyleBoxFlat = lit.get_theme_stylebox("panel")
	var words: Label = lit.get_child(0)
	h.check("hint.on_pane", hint.xxi_read() and lit_box.border_width_left == 0
		and lit_box.bg_color == Color(CampaignScreen.XXI_PANE_FILL, HintControl.XXI_HINT_ALPHA)
		and lit.draw.get_connections().size() == 1, "glass and drawn edges, asked of the owning screen")
	h.check("hint.on_text_same", words.text == "Ammo" and words.get_theme_font_size("font_size") == 10
		and words.get_theme_color("font_color") == CampaignScreen.XXI_INK_LABEL, "same words and size, lifted ink")
	hint.xxi_gate = func() -> bool: return false
	h.check("hint.own_gate_wins", not hint.xxi_read(), "a gate set on the hint is the answer")
	plain.free()
	lit.free()
	owner_screen.free()


## Sprint 316: the pane look of the Mission report, the Unit Menu and the Load list. Nothing is drawn off the XXI path;
## on it, the panes and the amber/mint verdict appear and the 1997 text stays where it is.
static func _panes(h: TestHarness) -> void:
	var plain: CampaignScreen = CampaignScreen.new()
	var held: Control = Control.new()
	h.check("panes.helpers_null_off", plain.xxi_pane(Rect2(0, 0, 10, 10), held) == null
		and plain.xxi_rule(Vector2.ZERO, 5.0, held) == null and plain.xxi_band(Rect2(0, 0, 4, 4), held) == null
		and plain.xxi_layer() == null and plain.xxi_decor() == null and held.get_child_count() == 0,
		"no gate: nothing is drawn")
	plain.xxi_gate = func() -> bool: return true
	var glass: ColorRect = plain.xxi_pane(Rect2(10, 10, 100, 40), held, CampaignScreen.XXI_ACCENT)
	h.check("panes.pane_on", glass != null and held.get_child_count() == 6, "glass, four edges and an accent bar")
	h.check("panes.pane_no_accent", plain.xxi_pane(Rect2(0, 0, 9, 9), held) != null and held.get_child_count() == 11,
		"no accent: five pieces")
	held.free()
	plain.free()

	var report: Dictionary = {"result": ScoreRecord.RESULT_WON, "recovered": [{"name": "Bratt"}],
		"lost": [{"name": "Okoye", "reason": MissionEnd.DROP_POOL_FULL}], "purse": 10}
	var off: DebriefingScreen = DebriefingScreen.new()
	off.report = report
	off.board = ScoreRecord.new()
	off.setup(null, null, null)
	h.check("panes.report_off_no_decor", off._xxi_decor == null, "1997 report: no pane layer")
	var off_verdict: Label = off.body().get_child(1) as Label
	h.check("panes.report_off_verdict_plain", off_verdict.position == Vector2(8.0, 30.0)
		and not off_verdict.has_theme_color_override("font_color"), "1997 verdict where it was")
	off.free()
	var won: DebriefingScreen = DebriefingScreen.new()
	won.report = report
	won.board = ScoreRecord.new()
	won.xxi_gate = func() -> bool: return true
	won.setup(null, null, null)
	h.check("panes.report_on_decor", won._xxi_decor != null and won._xxi_decor.get_child_count() > 12
		and won._xxi_decor.get_index() < won.body().get_index(), "panes sit under the body")
	h.equal("panes.verdict_mint_on_a_win", (won.body().get_child(1) as Label).get_theme_color("font_color"),
		CampaignScreen.XXI_ACCENT, "mint")
	won.free()
	var lost: DebriefingScreen = DebriefingScreen.new()
	lost.report = {"result": ScoreRecord.RESULT_DEFEAT, "recovered": [], "lost": []}
	lost.board = ScoreRecord.new()
	lost.xxi_gate = func() -> bool: return true
	lost.setup(null, null, null)
	h.equal("panes.verdict_amber_on_a_defeat", (lost.body().get_child(1) as Label).get_theme_color("font_color"),
		CampaignScreen.XXI_INK_UNAVAILABLE, "amber, never red")
	lost.free()

	var roster_off: UnitMenuScreen = UnitMenuScreen.new()
	roster_off.setup(null, null, null)
	var roster_on: UnitMenuScreen = UnitMenuScreen.new()
	roster_on.xxi_gate = func() -> bool: return true
	roster_on.setup(null, null, null)
	h.check("panes.roster_layer_only_on", roster_on.root().get_child_count() > roster_off.root().get_child_count(),
		"the roster and counters panes join the XXI screen only")
	roster_off.free()
	roster_on.free()

	# Sprint 317: the Recruit window, the Item List and the Please Wait message take their panes on the XXI path only.
	var recruit_off: RecruitScreen = RecruitScreen.new()
	recruit_off.setup(null, null, null)
	var recruit_on: RecruitScreen = RecruitScreen.new()
	recruit_on.xxi_gate = func() -> bool: return true
	recruit_on.setup(null, null, null)
	h.check("panes.recruit_layer_only_on", recruit_on.root().get_child_count() > recruit_off.root().get_child_count(),
		"the candidates' and the counters' panes join the XXI screen only")
	recruit_off.free()
	recruit_on.free()
	var items_off: ItemListScreen = ItemListScreen.new()
	items_off.setup(null, null, null)
	var items_on: ItemListScreen = ItemListScreen.new()
	items_on.xxi_gate = func() -> bool: return true
	items_on.setup(null, null, null)
	h.check("panes.items_layer_only_on", items_on.root().get_child_count() > items_off.root().get_child_count(),
		"the counters' pane joins the XXI screen only")
	items_off.free()
	items_on.free()
	var message_off: MessageScreen = MessageScreen.new()
	message_off.setup(null, null, null)
	var message_on: MessageScreen = MessageScreen.new()
	message_on.xxi_gate = func() -> bool: return true
	message_on.setup(null, null, null)
	h.check("panes.message_pane_only_on", message_on.root().get_child_count() == message_off.root().get_child_count() + 1,
		"one layer holding the caption's pane on the XXI path, none on the 1997 one")
	message_off.free()
	message_on.free()

	var slots_off: SaveSlotsScreen = SaveSlotsScreen.new()
	slots_off.setup(null, null, null)
	var slots_on: SaveSlotsScreen = SaveSlotsScreen.new()
	slots_on.xxi_gate = func() -> bool: return true
	slots_on.setup(null, null, null)
	var row_off: Button = slots_off._list.get_child(0) as Button
	var row_on: Button = slots_on._list.get_child(0) as Button
	h.check("panes.slots_rows_keep_text_off", not row_off.text.is_empty() and slots_off._row_drawn.is_empty(),
		"1997 rows carry their own caption")
	h.check("panes.slots_rows_drawn_on", slots_on._row_drawn.size() == SaveSlotsScreen.LIST_ROWS
		and row_on.text.is_empty(), "XXI rows are drawn in parts over a blank face")
	h.equal("panes.slots_text_is_the_same", slots_on._row_text(0), slots_off._row_text(0), "one text, two drawings")
	h.equal("panes.slots_no_stamp_when_empty", slots_on._row_parts(0)[1], "", "an empty slot has no stamp")
	slots_off.free()
	slots_on.free()
	_counters_without_a_map(h)
	_item_list_panes(h)
	_recruit_rows(h)
	_main_menu_rows(h)
	_options_panes(h)
	_options_layer_switch(h)
	_item_inks(h)
	_roster_lit_row(h)


## A host with no mission behind it, standing in for the campaign: `deployment_cells` is the *cells* it is given (empty: no
## map, so the placefield counter would read `?`), the Recruit window's presets are the ids in *known* and the purse covers the
## ones in *offered*, and the Item List's catalogue is *listed*.
class _StubHost extends CampaignHost:
	var cells: Array[Vector2i] = []
	var known: PackedInt32Array = PackedInt32Array()
	var offered: PackedInt32Array = PackedInt32Array()
	var listed: Array[Dictionary] = []

	func deployment_cells() -> Array[Vector2i]:
		return cells.duplicate()

	func preset(id: int) -> Dictionary:
		return {"weapon": 0, "equipment": PackedInt32Array()} if known.has(id) else {}

	func preset_affordable(id: int) -> bool:
		return offered.has(id)

	func preset_name(id: int) -> String:
		return "P%d" % id

	func preset_price(_id: int) -> int:
		return 10

	func row_for(_kind: String, _id: int) -> Dictionary:
		return {"name": "w"}

	func catalogue_rows(_kind: String, _unit: UnitState) -> Array[Dictionary]:
		return listed.duplicate()


## The Recruit window with the remake's own price line given (no string catalogue is loaded here, and the missing-string
## marker has no place for the price and the load-out).
class _PlainRecruit extends RecruitScreen:
	func strings_own(key: String) -> String:
		return "%d -- %s" if key == RecruitScreen.OWN_PRICE else key


static func _stub(cells: int = 0) -> _StubHost:
	var host: _StubHost = _StubHost.new()
	host.state = CampaignState.create()
	for index: int in range(cells):
		host.cells.append(Vector2i(index, 0))
	return host


## Every [ColorRect] of exactly *color* under *node*.
static func _rects(node: Node, color: Color) -> Array[ColorRect]:
	var out: Array[ColorRect] = []
	for child: Node in node.get_children():
		var rect: ColorRect = child as ColorRect
		if rect != null and rect.color == color:
			out.append(rect)
		out.append_array(_rects(child, color))
	return out


## The height, in plate units, of the glass whose top left corner is *area*'s; -1 when there is none.
static func _glass_height(node: Node, area: Rect2) -> float:
	for rect: ColorRect in _rects(node, CampaignScreen.XXI_PANE_FILL):
		if is_equal_approx(rect.anchor_left * CampaignScreen.PLATE_SIZE.x, area.position.x) \
				and is_equal_approx(rect.anchor_top * CampaignScreen.PLATE_SIZE.y, area.position.y):
			return snappedf((rect.anchor_bottom - rect.anchor_top) * CampaignScreen.PLATE_SIZE.y, 0.001)
	return -1.0


## Sprint 317 audit fix: with no map behind the Unit Menu and the Recruit window, the XXI counters have two lines, no `?`, and
## a pane one counter step shorter; the 1997 screens keep three lines with the `?`. A map brings the third line back.
static func _counters_without_a_map(h: TestHarness) -> void:
	h.equal("counters.step_is_the_line_pitch", [UnitMenuScreen.COUNTER_Y[1] - UnitMenuScreen.COUNTER_Y[0],
		UnitMenuScreen.COUNTER_Y[2] - UnitMenuScreen.COUNTER_Y[1], UnitMenuScreen.COUNTER_STEP],
		[RecruitScreen.COUNTER_STEP, RecruitScreen.COUNTER_STEP, RecruitScreen.COUNTER_STEP], "one step, both screens")
	h.equal("counters.recruit_step_is_the_line_pitch", [RecruitScreen.COUNTER_Y[1] - RecruitScreen.COUNTER_Y[0],
		RecruitScreen.COUNTER_Y[2] - RecruitScreen.COUNTER_Y[1]], [RecruitScreen.COUNTER_STEP, RecruitScreen.COUNTER_STEP],
		"the Recruit window's lines are one step apart")
	for which: String in ["unit_menu", "recruit"]:
		for on: bool in [false, true]:
			for cells: int in [0, 3]:
				var menu: UnitMenuScreen = UnitMenuScreen.new() if which == "unit_menu" else null
				var hire: RecruitScreen = RecruitScreen.new() if which == "recruit" else null
				var screen: CampaignScreen = menu if menu != null else hire
				if on:
					screen.xxi_gate = func() -> bool: return true
				screen.setup(null, null, null)
				var host: _StubHost = _stub(cells)
				var lines: Array[PackedStringArray] = []
				if menu != null:
					menu.host = host
					lines = menu._counter_lines(0)
				else:
					hire.host = host
					lines = hire._counter_lines()
				var values: PackedStringArray = PackedStringArray()
				for pair: PackedStringArray in lines:
					values.append(pair[1])
				var key: String = "counters.%s_%s_%d" % [which, "xxi" if on else "1997", cells]
				var expect_lines: int = 2 if on and cells == 0 else 3
				h.equal(key + "_lines", lines.size(), expect_lines, "XXI leaves the placeholder line out; 1997 prints it")
				h.equal(key + "_question_mark", values.has("?"), (not on) and cells == 0,
					"the `?` is the 1997 placeholder only")
				var full: Rect2 = UnitMenuScreen.XXI_COUNTERS_PANE if menu != null else RecruitScreen.XXI_COUNTERS_PANE
				var step: float = UnitMenuScreen.COUNTER_STEP if menu != null else RecruitScreen.COUNTER_STEP
				var area: Rect2 = menu._counters_pane_area(lines.size()) if menu != null \
					else hire._counters_pane_area(lines.size())
				h.equal(key + "_pane_height", area.size.y, full.size.y - float(3 - lines.size()) * step,
					"one counter step per missing line")
				var before: int = screen.root().get_child_count()
				if menu != null:
					menu._xxi_panes()
				else:
					hire._xxi_panes()
				if not on:
					h.equal(key + "_no_pane", screen.root().get_child_count(), before, "1997: nothing is drawn")
				else:
					var layer: Node = screen.root().get_child(before)
					h.equal(key + "_drawn_height", _glass_height(layer, full), area.size.y,
						"the pane that is drawn is the one the lines call for")
					var rules: int = _rects(layer, CampaignScreen.XXI_PANE_RULE).size()
					h.equal(key + "_hairlines", rules, lines.size() - 1, "one hairline between each pair of lines")
				if menu != null:
					menu.host = null
				else:
					hire.host = null
				screen.free()


## Sprint 317: the Item List's pane is sized to its rows, with a band on every other line, one hairline between the two
## columns, and a mint bar only on a carried item; none of it is drawn off the XXI path.
static func _item_list_panes(h: TestHarness) -> void:
	var host: _StubHost = _stub()
	for index: int in range(5):
		host.listed.append({"id": index, "kind": CampaignHost.KIND_WEAPONS, "name": "I%d" % index, "cost": 1,
			"icon": 0, "skills": 0, "carried": index == 2, "affordable": true})
	for on: bool in [false, true]:
		var screen: ItemListScreen = ItemListScreen.new()
		if on:
			screen.xxi_gate = func() -> bool: return true
		screen.setup(null, null, null)
		screen.host = host
		screen.refresh()
		var key: String = "items." + ("xxi" if on else "1997")
		var grid: Node = screen._grid
		var lines: int = ItemListScreen.grid_cell(host.listed.size() - 1).y + 1
		var top_left: Rect2 = Rect2(ItemListScreen.XXI_GRID_PANE_LEFT, ItemListScreen.XXI_GRID_PANE_TOP, 0.0, 0.0)
		var bands: int = _rects(grid, CampaignScreen.XXI_PANE_BAND).size()
		var bars: int = _rects(grid, CampaignScreen.XXI_ACCENT).size()
		var divides: int = 0
		for rect: ColorRect in _rects(grid, CampaignScreen.XXI_PANE_RULE):
			if is_equal_approx(rect.anchor_left * CampaignScreen.PLATE_SIZE.x, ItemListScreen.XXI_COLUMN_RULE_X):
				divides += 1
		h.equal(key + "_lines", lines, 3, "five rows across two columns fall on three lines")
		h.equal(key + "_pane_height", _glass_height(grid, top_left),
			ItemListScreen.GRID_AT.y - ItemListScreen.XXI_GRID_PANE_TOP + float(lines) * ItemListScreen.GRID_ROW_HEIGHT
			+ ItemListScreen.XXI_GRID_PANE_PAD * 0.5 if on else -1.0, "sized to the rows, none off XXI")
		h.equal(key + "_bands", bands, 1 if on else 0, "the lines 1 of 0..2")
		h.equal(key + "_column_rule", divides, 1 if on else 0, "one hairline between the columns")
		h.equal(key + "_carried_bar", bars, 1 if on else 0, "the one carried item")
		# One row alone: the pane shrinks to its single line and has no column hairline.
		host.listed = [host.listed[2]]
		screen.refresh()
		grid = screen._grid
		h.equal(key + "_one_row_height", _glass_height(grid, top_left),
			ItemListScreen.GRID_AT.y - ItemListScreen.XXI_GRID_PANE_TOP + ItemListScreen.GRID_ROW_HEIGHT
			+ ItemListScreen.XXI_GRID_PANE_PAD * 0.5 if on else -1.0, "one line")
		var alone: int = 0
		for rect: ColorRect in _rects(grid, CampaignScreen.XXI_PANE_RULE):
			if is_equal_approx(rect.anchor_left * CampaignScreen.PLATE_SIZE.x, ItemListScreen.XXI_COLUMN_RULE_X):
				alone += 1
		h.equal(key + "_one_row_no_column_rule", alone, 0, "a single cell has no column to divide")
		host.listed = []
		screen.refresh()
		h.equal(key + "_empty_no_pane", _rects(screen._grid, CampaignScreen.XXI_PANE_FILL).size(), 0,
			"an empty catalogue draws no pane")
		screen.host = null
		screen.free()
		host.listed = []
		for index: int in range(5):
			host.listed.append({"id": index, "kind": CampaignHost.KIND_WEAPONS, "name": "I%d" % index, "cost": 1,
				"icon": 0, "skills": 0, "carried": index == 2, "affordable": true})


## Sprint 317: the Recruit window draws a hairline between its rows, never under the last one, whatever the category lists;
## the bands are laid out for the longest category.
static func _recruit_rows(h: TestHarness) -> void:
	h.equal("recruit.max_rows", RecruitScreen.max_rows(), 5, "the longest category lists five")
	h.equal("recruit.category_rows", [RecruitScreen.category_types(0).size(), RecruitScreen.category_types(1).size(),
		RecruitScreen.category_types(2).size(), RecruitScreen.category_types(3).size(),
		RecruitScreen.category_types(4).size()], [4, 5, 4, 5, 5], "two categories list four rows")
	var host: _StubHost = _stub()
	for which: int in range(RecruitScreen.CATEGORY_TYPES.size()):
		host.known.append_array(RecruitScreen.category_types(which))
	# Category 2's third preset is one the cache lacks: three rows are drawn, not four.
	host.known.remove_at(host.known.find(22))
	host.offered = PackedInt32Array([0, 1])
	for on: bool in [false, true]:
		var screen: RecruitScreen = _PlainRecruit.new()
		if on:
			screen.xxi_gate = func() -> bool: return true
		screen.setup(null, null, null)
		screen.host = host
		var key: String = "recruit." + ("xxi" if on else "1997")
		for which: int in range(RecruitScreen.CATEGORY_TYPES.size()):
			screen.choose(which)
			var rows: Control = screen._rows
			var drawn: int = screen.presets_in(which).size()
			h.equal("%s_rows_%d" % [key, which], drawn, 3 if which == 2 else RecruitScreen.category_types(which).size(),
				"the rows the cache carries")
			h.equal("%s_hairlines_%d" % [key, which], _rects(rows, CampaignScreen.XXI_PANE_RULE).size(),
				maxi(drawn - 1, 0) if on else 0, "between rows only: none under the last")
			var accent: int = _rects(rows, CampaignScreen.XXI_ACCENT).size()
			var amber: int = _rects(rows, CampaignScreen.XXI_INK_UNAVAILABLE).size()
			h.equal("%s_accents_%d" % [key, which], [accent, amber],
				[mini(drawn, 2) if on and which == 0 else 0, drawn - 2 if on and which == 0 else (drawn if on else 0)],
				"mint on an offered row, amber on the rest")
		screen.host = null
		screen.free()



## Every [Button] under *node*.
static func _buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		var button: Button = child as Button
		if button != null:
			out.append(button)
		out.append_array(_buttons(child))
	return out


## Sprint 318 (round 2, s344): the main menu's rows are glass panes with a mint bar (amber for the exits) under flat, centred
## buttons on the XXI path, in one column; the question of a confirmation sits on an amber pane; the 1997 menu draws none of
## it and keeps its cascade of pills.
static func _main_menu_rows(h: TestHarness) -> void:
	for on: bool in [false, true]:
		var menu: MainMenuScreen = MainMenuScreen.new()
		if on:
			menu.xxi_gate = func() -> bool: return true
		menu.setup(null, null, null)
		var key: String = "menu." + ("xxi" if on else "1997")
		var buttons: Array[Button] = _buttons(menu._entries)
		var flat: int = 0
		for button: Button in buttons:
			if button.flat:
				flat += 1
		h.equal(key + "_rows", buttons.size(), 4, "campaign, instant action, options, exit")
		h.equal(key + "_flat_rows", flat, 4 if on else 0, "XXI rows are flat buttons over panes")
		h.equal(key + "_mint_bars", _rects(menu._entries, CampaignScreen.XXI_ACCENT).size(), 3 if on else 0,
			"three ways in")
		h.equal(key + "_amber_bars", _rects(menu._entries, CampaignScreen.XXI_INK_UNAVAILABLE).size(), 1 if on else 0,
			"the exit")
		h.equal(key + "_glass", _rects(menu._entries, Color(CampaignScreen.XXI_PANE_FILL, CampaignScreen.XXI_ROW_LIT.a)).size(),
			4 if on else 0, "one darker resting glass per row (s318 round 2)")
		# Round 2: one column at the right of the title, not the cascade: the four rows share a left edge; the 1997 menu keeps
		# its cascade (the rows' left edges all differ).
		var distinct: Dictionary = {}
		for button: Button in buttons:
			distinct[snappedf(button.anchor_left, 0.0001)] = true
		h.equal(key + "_columns", distinct.size(), 1 if on else buttons.size(), "a column on XXI, a cascade in 1997")
		if on:
			h.equal(key + "_centred", buttons[0].alignment, HORIZONTAL_ALIGNMENT_CENTER, "XXI captions are centred")
		# A paused mission: the confirmation. The question's pane and the amber answer carry amber bars; Cancel is mint.
		menu.paused = true
		menu.pending = MainMenuScreen.MAIN_MENU
		menu._show_actions()
		var asked: Array[Button] = _buttons(menu._entries)
		h.equal(key + "_question_answers", asked.size(), 2, "cancel and the pending action")
		h.equal(key + "_question_amber", _rects(menu._entries, CampaignScreen.XXI_INK_UNAVAILABLE).size(),
			2 if on else 0, "the question's pane and the leaving answer")
		h.equal(key + "_question_mint", _rects(menu._entries, CampaignScreen.XXI_ACCENT).size(), 1 if on else 0,
			"the way back")
		menu.free()


## Sprint 318 (round 2, s344): the options volumes sit on one pane; the settings below keep the plate and get a guide hairline
## under each row that stops before the field; none of it off the XXI path. In a mission the difficulty is left out.
static func _options_panes(h: TestHarness) -> void:
	for on: bool in [false, true]:
		for in_mission: bool in [false, true]:
			var screen: OptionsScreen = OptionsScreen.new()
			screen.settings = GameSettings.new()
			screen.in_mission = in_mission
			if on:
				screen.xxi_gate = func() -> bool: return true
			screen.setup(null, null, null)
			var key: String = "options.%s_%s" % ["xxi" if on else "1997", "mission" if in_mission else "menu"]
			var count: int = OptionsScreen.XXI_ROWS_BASE + (0 if in_mission else 1)
			var pane_at: Vector2 = OptionsScreen.XXI_PANE_AT + Vector2(0.0, OptionsScreen.XXI_ROW_DROP - OptionsScreen.XXI_PANE_PAD)
			h.equal(key + "_pane_height", _glass_height(screen.root(), Rect2(pane_at, Vector2.ZERO)),
				OptionsScreen.ROW_STEP * float(count) + 2.0 * OptionsScreen.XXI_PANE_PAD if on else -1.0, "one pane under all the rows")
			h.equal(key + "_bands", _rects(screen.root(), CampaignScreen.XXI_PANE_BAND).size(), 0, "no bands (round 2)")
			h.equal(key + "_hairlines", _rects(screen.root(), CampaignScreen.XXI_PANE_RULE).size(),
				count - 1 if on else 0, "a guide between each pair of rows")
			screen.free()


## The graphics row switches the layer while the Options screen stands: panes and heading follow it both ways,
## and a second switch on does not stack a second set.
static func _options_layer_switch(h: TestHarness) -> void:
	var lit: Array[bool] = [false]
	var screen: OptionsScreen = OptionsScreen.new()
	screen.settings = GameSettings.new()
	screen.xxi_gate = func() -> bool: return lit[0]
	screen.setup(null, null, null)
	var hairlines: int = OptionsScreen.XXI_ROWS_BASE + 1 - 1
	var step: int = 0
	for on: bool in [true, true, false, false, true, false]:
		lit[0] = on
		screen.refresh_xxi_backdrop()
		screen.refresh()
		var key: String = "options.switch_%d" % step
		h.equal(key + "_hairlines", _rects(screen.root(), CampaignScreen.XXI_PANE_RULE).size(),
			hairlines if on else 0, "one set of panes on XXI, none on 1997")
		h.equal(key + "_heading", screen._title.has_theme_constant_override("shadow_offset_x"), on,
			"the heading is dressed on XXI only")
		h.check(key + "_under_rows", not on or screen._xxi_under.get_index() < screen._rows.get_index(),
			"the panes sit under the rows")
		step += 1
	screen.free()


## Sprint 318: an unavailable item says why. Its name is amber; the cost is amber when it is over the purse, the skills when
## that is what holds it back; a carried item and an affordable one write plain inks. The 1997 list writes no amber at all.
static func _item_inks(h: TestHarness) -> void:
	var host: _StubHost = _stub()
	host.listed = [
		{"id": 0, "name": "short_skills", "cost": 0, "icon": 0, "skills": 5, "carried": false, "affordable": false},
		{"id": 1, "name": "over_purse", "cost": 99999, "icon": 0, "skills": 0, "carried": false, "affordable": false},
		{"id": 2, "name": "fine", "cost": 0, "icon": 0, "skills": 0, "carried": false, "affordable": true},
		{"id": 3, "name": "carried", "cost": 99999, "icon": 0, "skills": 9, "carried": true, "affordable": false},
	]
	for on: bool in [false, true]:
		var screen: ItemListScreen = ItemListScreen.new()
		if on:
			screen.xxi_gate = func() -> bool: return true
		screen.setup(null, null, null)
		screen.host = host
		screen.refresh()
		var amber: int = 0
		for child: Node in screen._grid.get_children():
			var line: Label = child as Label
			if line != null and line.get_theme_color("font_color") == CampaignScreen.XXI_INK_UNAVAILABLE:
				amber += 1
		# Two names (rows 0 and 1), the skills of row 0 and the cost of row 1.
		h.equal("itemink." + ("xxi" if on else "1997"), amber, 4 if on else 0, "amber only where something is short")
		screen.host = null
		screen.free()


## A stand-in whose catalogue rows have a picture, for the roster rows.
class _IconHost extends _StubHost:
	func row_for(_kind: String, _id: int) -> Dictionary:
		return {"name": "w", "icon": 0}


## Sprint 318: the lit row of the Unit Menu runs on under the dismiss cross to the pane's inner edge on the XXI path, and stops
## at the list's own width on the 1997 one.
static func _roster_lit_row(h: TestHarness) -> void:
	for on: bool in [false, true]:
		var host: _IconHost = _IconHost.new()
		host.state = CampaignState.create()
		var unit: UnitState = UnitState.new()
		unit.name = "Bratt"
		unit.hp = 10
		var _slot: int = host.state.roster.add(unit)
		var screen: UnitMenuScreen = UnitMenuScreen.new()
		if on:
			screen.xxi_gate = func() -> bool: return true
		screen.setup(null, null, null)
		screen.host = host
		screen.refresh()
		var lit: Array[ColorRect] = _rects(screen._rows, CampaignScreen.ROW_CLEAR)
		lit.append_array(_rects(screen._rows, CampaignScreen.ROW_CHOSEN))
		var wide: float = -1.0
		for rect: ColorRect in lit:
			if rect.anchor_right > rect.anchor_left and rect.get_parent() == screen._rows:
				wide = maxf(wide, snappedf((rect.anchor_right - rect.anchor_left) * CampaignScreen.PLATE_SIZE.x, 0.001))
		var expect: float = UnitMenuScreen.XXI_ROSTER_PANE.end.x - 2.0 - UnitMenuScreen.ICON_AT.x if on \
			else UnitMenuScreen.LIST_WIDTH + UnitMenuScreen.LIST_AT.x - UnitMenuScreen.ICON_AT.x
		h.equal("roster_lit." + ("xxi" if on else "1997"), wide, snappedf(expect, 0.001), "where the row's light stops")
		screen.host = null
		screen.free()
