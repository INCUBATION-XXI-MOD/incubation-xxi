class_name RecruitScreen
extends CampaignScreen

## *Select Soldier* -- `Menu_b.lcl`'s `:Recruit;`, window 9, `Txtmod_b` 180.
##
## **The campaign never reaches it, and that is the engine's own gate.**
## `0x0045B7F8` reads the game mode and, at mode 1, falls straight through to
## the direct hire at `0x0045B81F` -- `weapon[0].cost + 50`, then
## `aEnlargeUnitPool`. Only outside campaign mode, and only with `0x00509F10`
## set (*soft mode*, on by default at `0x0043AE38`), does it call this
## window's builder at `0x00456640`. So the Unit Menu's *Recruit unit* hires
## on the spot in a campaign, and this screen is what the other mode gets.
##
## **The rows are presets, not unit types** *(corrected 2026-09-13)*. The
## five buttons each write a list of numbers into `0x00510A14` (see
## [constant CATEGORY_TYPES]), and a click on a row hands its number to
## `0x00476260`, which builds a ready-made **type 0** soldier from it: a
## `Txtmod_h` name (140..163), a weapon and a bag of equipment bought through
## `aBuyWeapon`/`aBuyEquipment`, EP and FP by literal, HP from the ceiling,
## and a price that is the items' costs plus a per-preset markup. Reading the
## numbers as `Info.lcl` unit types offered *Human Soldier (2)* and three
## aliens here, and hired a type-1 soldier for player 0 -- a unit the model
## selector has no body for. The presets come out of the cache's
## `campaign.json` (`campaign_tables.py`'s `preset.*` checks read them back
## out of the executable); [method CampaignHost.recruit_preset] hires one.
##
## The purse gate is the row painter's, not the category arm's: `0x00455C00`
## compares the preset's cost against the purse (`0x00455EDF`) and paints an
## unaffordable row red with its gadget disabled. The same here, with the
## hire's own refusal spoken as well.

const ID_TITLE: int = 180
const ID_FIRST_CATEGORY: int = 181
const ID_POINTS: int = 83
const ID_PLACEFIELDS: int = 87
const ID_IN_SQUAD: int = 89
const ID_PLACEFIELDS_VALUE: int = 87
## The remake's own line for the row's price and load-out.
const OWN_PRICE: String = "recruit.price"
## `recruit.<result>` for a hire the engine would refuse silently.
const OWN_REFUSAL: String = "recruit.%s"
## Where the refusal is written: under the rows, left of the counters.
const MESSAGE_AT: Vector2 = Vector2(80.0, 380.0)

## `GUI_SetButton (20..24, ..., 181..185_WinText, 410_x, 070+40i_y)`.
const CATEGORY_AT: Vector2 = Vector2(410.0, 70.0)
const CATEGORY_STEP: float = 40.0
## **Five explicit lists of preset ids, not five bases.** `0x0045615F` clears
## all five slots of `0x00510A14` to -1 and disables the five row gadgets,
## then `0x004561C9`'s jump table fills the slots for the chosen category,
## one `mov dword [0x510A14 + 4k], imm32` per row. Reading them off gives
## twenty-three writes, not twenty-five: **categories 0 and 2 fill four
## slots and leave the fifth at -1**, and category 3's fifth is **35, not
## 34** (34, *Heavy Energy Unit*, has a name in `Txtmod_h` and no arm in the
## builder).
const CATEGORY_TYPES: Array[Array] = [
	[0, 1, 2, 3],
	[10, 11, 12, 13, 14],
	[20, 21, 22, 23],
	[30, 31, 32, 33, 35],
	[40, 41, 42, 43, 44],
]


## One category's list, narrowed. A `PackedInt32Array` cannot be a constant
## expression, so the table above is plain arrays and this is the boundary.
static func category_types(which: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for value: Variant in CATEGORY_TYPES[clampi(which, 0,
			CATEGORY_TYPES.size() - 1)]:
		out.append(DictRead.as_int(value))
	return out


## The most rows any category lists (five); the XXI candidates' pane is laid out for that many, and it is not the number of
## categories, which only happens to be the same.
static func max_rows() -> int:
	var most: int = 0
	for rows: Array in CATEGORY_TYPES:
		most = maxi(most, rows.size())
	return most


## `GUI_SetIcon (00..04, 54_Library, 348_x, 080+60i_y)` -- the row markers.
const ROW_MARK_AT: Vector2 = Vector2(348.0, 80.0)
const ROW_STEP: float = 60.0
const ROW_MARK_INDEX: int = 54
## Where a candidate's two lines go, left of the marker.
const ROW_TEXT_X: float = 80.0
const ROW_SECOND_LINE: float = 16.0
## Enhanced layout uses the same plate, gutters and counters as the Unit Menu.
const XXI_ROWS_PANE: Rect2 = Rect2(79.0, 71.0, 306.0, 278.0)
const XXI_COUNTERS_PANE: Rect2 = Rect2(399.0, 259.0, 170.0, 90.0)
const XXI_LOAD_OUT_WIDTH: float = 282.0
const STATS_PAD: float = 8.0

const COUNTER_LABEL_X: float = 540.0
const COUNTER_VALUE_X: float = 550.0
## The three counters' line pitch, in plate units: 307, 326, 345 are 19 apart. The XXI counters' pane shortens by one of these
## per line it leaves out, so the pane and the lines move together (the Unit Menu's own counters use the same step).
const COUNTER_STEP: float = 19.0
const COUNTER_Y: Array[float] = [307.0, 307.0 + COUNTER_STEP, 307.0 + 2.0 * COUNTER_STEP]

const BACK_AT: Vector2 = Vector2(410.0, 399.0)

## The remake's own line for an empty category.
const OWN_EMPTY: String = "recruit.empty"

var host: CampaignHost = null
## Which of the five buttons is down, 0..4.
var category: int = 0

var _rows: Control = null
var _counters: Control = null
var _message: Label = null
var _heading: Label = null
var _panes: Control = null
var _keys: Array[Button] = []
var _hd_keys: bool = false


func plate_name() -> String:
	return PLATE_MISSION_CONTROL


func plate_window() -> Rect2:
	return PLATE_WINDOW


func xxi_backdrop_group() -> String:
	return "recruit"


func xxi_text_font(heavy: bool) -> Font:
	# Small body text keeps the plain face: the pack face is too thin to read there.
	return xxi_colony_font(true) if heavy else null


func build() -> void:
	_build_heading()
	var _backing: ColorRect = shade_window()
	_xxi_panes()
	_rows = gui_layer()
	_counters = gui_layer()
	_build_keys()
	refresh()


func _build_heading() -> void:
	if _heading != null:
		_heading.get_parent().remove_child(_heading)
		_heading.queue_free()
	_heading = place_title(label_for(BANK_MISSION, ID_TITLE))
	dress_display(_heading)
	if xxi_colony_font(true) != null:
		_heading.add_theme_font_override("font", xxi_colony_font(true))
		_heading.add_theme_font_size_override("font_size", XXI_TITLE_SIZE + 5)


func _build_keys() -> void:
	for old: Button in _keys:
		old.get_parent().remove_child(old)
		old.queue_free()
	_keys.clear()
	_hd_keys = xxi_read()
	for index: int in range(CATEGORY_TYPES.size()):
		var pick: Button = gui_button("category:%d" % index, BANK_MISSION,
			ID_FIRST_CATEGORY + index,
			CATEGORY_AT + Vector2(0.0, float(index) * CATEGORY_STEP))
		_keys.append(pick)
	_keys.append(gui_button("back", BANK_MISSION, ID_BACK, BACK_AT))
	if _message != null:
		_message.get_parent().remove_child(_message)
		_message.queue_free()
	_message = gui_text("", MESSAGE_AT, ALIGN_LEFT, INK_LABEL)
	if _hd_keys:
		_style_keys()
		_message.clip_text = true
		_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_message.add_theme_color_override("font_color", XXI_INK_UNAVAILABLE)
		_message.add_theme_font_size_override("font_size", 12)
		place_on_plate(_message, Vector2(79, 379), Vector2(306, 40))


## A live layer switch replaces the controls with the appropriate original
## or enhanced faces. Keep the same category and any refusal on screen.
func xxi_layer_changed(enabled: bool) -> void:
	if _rows == null or enabled == _hd_keys:
		return
	var last_message: String = _message.text
	_build_heading()
	_build_keys()
	if enabled and _panes == null:
		_xxi_panes()
		if _panes != null:
			root().move_child(_panes, _rows.get_index())
	if _panes != null:
		_panes.visible = enabled
	refresh()
	say(last_message)


## Measure all six captions together, including Back. No individual key
## gets a different font size. The selected category has a mint outline.
func _style_keys() -> void:
	var chosen: Font = xxi_colony_font(true)
	if chosen == null:
		chosen = ThemeDB.fallback_font
	var points: int = 16
	for key: Button in _keys:
		while points > 9 and chosen.get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT,
				-1.0, points).x > 148.0:
			points -= 1
	for i: int in range(_keys.size()):
		var key: Button = _keys[i]
		if i < CATEGORY_TYPES.size():
			place_on_plate(key, Vector2(399, 71 + 36 * i), Vector2(170, 29))
		else:
			place_on_plate(key, Vector2(401, 383), Vector2(168, 29))
		_category_style(key, chosen, points, i == category)


func _category_style(key: Button, chosen: Font, points: int, primary: bool) -> void:
	key.clip_text = true
	key.alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_theme_font_override("font", chosen)
	key.add_theme_font_size_override("font_size", points)
	var dark: Color = Color(0.018, 0.068, 0.052, 0.98)
	var off: Color = Color(0.03, 0.055, 0.047, 0.94)
	for state_name: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.set_corner_radius_all(2)
		box.set_border_width_all(1)
		box.content_margin_left = 4.0
		box.content_margin_right = 4.0
		box.bg_color = Color(0.075, 0.26, 0.18) if primary else dark
		box.border_color = XXI_ACCENT if primary else XXI_PANE_EDGE
		match state_name:
			"hover":
				box.bg_color = Color(0.10, 0.33, 0.24)
				box.border_color = XXI_ACCENT
			"pressed":
				box.bg_color = Color(0.045, 0.16, 0.12)
				box.border_color = XXI_INK_LABEL
			"disabled":
				box.bg_color = off
				box.border_color = Color(XXI_PANE_EDGE, 0.29)
			"focus":
				box.draw_center = false
				box.border_color = XXI_INK_ITEM
		key.add_theme_stylebox_override(state_name, box)
	key.add_theme_color_override("font_color", XXI_INK_LABEL)
	key.add_theme_color_override("font_hover_color", Color.WHITE)
	key.add_theme_color_override("font_pressed_color", XXI_ACCENT)
	key.add_theme_color_override("font_disabled_color", Color(0.59, 0.68, 0.64))


func _xxi_panes() -> void:
	var under: Control = xxi_layer()
	if under == null:
		return
	_panes = under
	var _rows_pane: ColorRect = xxi_pane(XXI_ROWS_PANE, under)
	var lines: int = COUNTER_Y.size() if host == null or host.state == null else _counter_lines().size()
	var area: Rect2 = _counters_pane_area(lines)
	var _counters_pane: ColorRect = xxi_pane(area, under)
	var _coat: ColorRect = xxi_rect(area.grow(-1.0), Color(XXI_PANE_FILL, 0.85), under)
	var pitch: float = (area.size.y - 2.0 * STATS_PAD) / float(lines)
	for index: int in range(1, lines):
		var _rule: ColorRect = xxi_rule(Vector2(area.position.x + STATS_PAD,
			area.position.y + STATS_PAD + index * pitch), area.size.x - 2.0 * STATS_PAD, under)


## The counters' pane for *lines* counter lines: the full pane less one [constant COUNTER_STEP] per line left out.
func _counters_pane_area(lines: int) -> Rect2:
	return Rect2(XXI_COUNTERS_PANE.position,
		Vector2(XXI_COUNTERS_PANE.size.x, XXI_COUNTERS_PANE.size.y - float(COUNTER_Y.size() - lines) * COUNTER_STEP))


## The refusal line under the rows; cleared by the next redraw.
func say(line: String) -> void:
	if _message != null:
		_message.text = line


func refresh() -> void:
	if host == null or host.state == null or _rows == null:
		return
	clear_children(_rows)
	clear_children(_counters)
	if _message != null:
		_message.text = ""
	_draw_counters()
	var candidates: PackedInt32Array = presets_in(category)
	if candidates.is_empty():
		if xxi_read():
			_hd_text(strings_own(OWN_EMPTY), Rect2(91, 193, 282, 34), 13,
				FNT_LABEL, HORIZONTAL_ALIGNMENT_CENTER, XXI_INK_LABEL, _rows)
			return
		var _empty: Label = gui_text(strings_own(OWN_EMPTY),
			Vector2(ROW_TEXT_X, ROW_MARK_AT.y), ALIGN_LEFT, INK_LABEL, _rows)
		return
	for index: int in range(candidates.size()):
		_draw_row(index, candidates[index], candidates.size())


## The preset ids one category offers, skipping any the cache does not carry.
func presets_in(which: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if host == null:
		return out
	for id: int in category_types(which):
		if not host.preset(id).is_empty():
			out.append(id)
	return out


## `Txtmod_b` 83/87/89 -- the three counters the shipped window prints; the
## placefield count is the map's, `?` off the roster with no map behind it.
func _draw_counters() -> void:
	var lines: Array[PackedStringArray] = _counter_lines()
	for index: int in range(lines.size()):
		var pair: PackedStringArray = lines[index]
		if xxi_read():
			var area: Rect2 = _counters_pane_area(lines.size())
			var pitch: float = (area.size.y - 2.0 * STATS_PAD) / float(lines.size())
			var top: float = area.position.y + STATS_PAD + float(index) * pitch
			_hd_text(pair[0], Rect2(area.position.x + STATS_PAD, top, 112, pitch),
				11, FNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, XXI_INK_LABEL, _counters)
			_hd_text(pair[1], Rect2(area.end.x - STATS_PAD - 36, top, 36, pitch),
				15, FNT_VALUE, HORIZONTAL_ALIGNMENT_RIGHT, XXI_ACCENT, _counters)
			continue
		var y: float = COUNTER_Y[index]
		var _caption: Label = gui_text(pair[0],
			Vector2(COUNTER_LABEL_X, y), ALIGN_RIGHT, INK_LABEL, _counters)
		var _value: Label = gui_text(pair[1],
			Vector2(COUNTER_VALUE_X, y), ALIGN_LEFT, INK_VALUE, _counters, FNT_VALUE)


## The counters' captions and values. The XXI start leaves out the placefield count while it is the `?` placeholder (no map
## behind it), and the lines under it close up.
func _counter_lines() -> Array[PackedStringArray]:
	var cells: Array[Vector2i] = host.deployment_cells()
	var lines: Array[PackedStringArray] = [
		PackedStringArray([label_for(BANK_MISSION, ID_POINTS), str(host.state.points(0))]),
	]
	if not cells.is_empty() or not xxi_read():
		lines.append(PackedStringArray([label_for(BANK_MISSION, ID_PLACEFIELDS),
			str(cells.size()) if not cells.is_empty() else "?"]))
	lines.append(PackedStringArray([label_for(BANK_MISSION, ID_IN_SQUAD), str(host.state.roster.used_slots())]))
	return lines


## One preset: its name, and under it what it carries and what it costs. *rows* is how many rows this category draws; the
## XXI hairline goes between rows, so none under the last.
func _draw_row(index: int, id: int, rows: int) -> void:
	var top: float = ROW_MARK_AT.y + float(index) * ROW_STEP
	# `0x00455EDF`: a row the purse cannot cover is painted in the alert ink
	# and its gadget stays disabled.
	var offered: bool = host.preset_affordable(id)
	if xxi_read():
		_draw_hd_row(index, id, rows, offered)
		return
	var hit: Button = row_hit("hire:%d" % id,
		Rect2(Vector2(ROW_TEXT_X, top - 8.0),
			Vector2(ROW_MARK_AT.x - ROW_TEXT_X, ROW_STEP - 8.0)), _rows)
	hit.disabled = not offered
	var _name: Label = gui_text(host.preset_name(id),
		Vector2(ROW_TEXT_X, top), ALIGN_LEFT,
		INK_ROSTER if offered else unavailable_ink(INK_ITEM), _rows)
	var _stats: Label = gui_text(load_out_line(id),
		Vector2(ROW_TEXT_X, top + ROW_SECOND_LINE), ALIGN_LEFT,
		INK_LABEL if offered else unavailable_ink(INK_ITEM), _rows)
	var _mark: TextureRect = gui_sprite(Art.BUTTON_LIBRARY, ROW_MARK_INDEX,
		Vector2(ROW_MARK_AT.x, top), Vector2.ZERO, _rows)


## Use the actual number of candidates. The price lives on the name line,
## leaving a full two lines for equipment and a clear gap to the divider.
func _draw_hd_row(index: int, id: int, rows: int, offered: bool) -> void:
	var pitch: float = (XXI_ROWS_PANE.size.y - 8.0) / float(rows)
	var top: float = XXI_ROWS_PANE.position.y + 4.0 + index * pitch
	var body_y: float = top + (pitch - 46.0) * 0.5
	var accent: Color = XXI_ACCENT if offered else XXI_INK_UNAVAILABLE
	var area: Rect2 = Rect2(82.0, top + 1.0, 300.0, pitch - 2.0)
	if index % 2 == 1:
		var _band: ColorRect = xxi_band(area, _rows)
	var hit: Button = row_hit("hire:%d" % id, area, _rows)
	hit.disabled = not offered
	var _bar: ColorRect = xxi_rect(Rect2(82, top + 5, 2, pitch - 10), accent, _rows)
	if index < rows - 1:
		var _rule: ColorRect = xxi_rule(Vector2(90.0, top + pitch), 284.0, _rows)
	var description: String = load_out_line(id)
	var parts: PackedStringArray = description.split(" -- ", true, 1)
	var cost: String = parts[0] if parts.size() == 2 else str(host.preset_price(id))
	var loadout: String = parts[1] if parts.size() == 2 else description
	_hd_text(host.preset_name(id), Rect2(91, body_y, 200, 18), 14,
		FNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, XXI_INK_ITEM if offered else accent, _rows)
	_hd_text(cost, Rect2(298, body_y, 75, 18), 15, FNT_VALUE, HORIZONTAL_ALIGNMENT_RIGHT, accent, _rows)
	# Split at an item boundary. The plate scales glyphs and controls separately,
	# so a wrapped Label can lose its last visible line after a preset change.
	var ink: Color = XXI_INK_LABEL if offered else XXI_INK_DISABLED
	var split_at: int = -1
	var best_width: int = loadout.length()
	for pos: int in loadout.length():
		if loadout[pos] != ",":
			continue
		var longest: int = maxi(pos + 1, loadout.length() - pos - 1)
		if longest < best_width:
			split_at = pos + 1
			best_width = longest
	if split_at < 0 or loadout.length() <= 38:
		_hd_text(loadout, Rect2(91, body_y + 18, XXI_LOAD_OUT_WIDTH, 26), 11,
			FNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, ink, _rows)
	else:
		_hd_text(loadout.left(split_at), Rect2(91, body_y + 18, XXI_LOAD_OUT_WIDTH, 14), 11,
			FNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, ink, _rows)
		_hd_text(loadout.substr(split_at).strip_edges(), Rect2(91, body_y + 32, XXI_LOAD_OUT_WIDTH, 14), 11,
			FNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, ink, _rows)


func _hd_text(copy: String, bounds: Rect2, preferred: int, fnt: int,
		align: HorizontalAlignment, ink: Color, into: Control) -> void:
	var line: Label = make_label(copy, preferred, fnt)
	line.clip_text = true
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.horizontal_alignment = align
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_color_override("font_color", ink)
	line.add_theme_color_override("font_shadow_color", XXI_INK_SHADOW)
	line.add_theme_constant_override("shadow_offset_y", 1)
	place_on_plate(line, bounds.position, bounds.size)
	into.add_child(line)
	var measured: Font = line.get_theme_font("font")
	var points: int = preferred
	while points > 8 and measured.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x > bounds.size.x:
		points -= 1
	line.add_theme_font_size_override("font_size", points)


## `price -- weapon, item, item`, the row's second line.
func load_out_line(id: int) -> String:
	var preset: Dictionary = host.preset(id)
	var names: PackedStringArray = PackedStringArray()
	names.append(DictRead.as_string(host.row_for(CampaignHost.KIND_WEAPONS,
		DictRead.as_int(preset.get("weapon", 0))).get("name", "")))
	for item: int in DictRead.to_int32(
			preset.get("equipment", PackedInt32Array())):
		names.append(DictRead.as_string(host.row_for(
			CampaignHost.KIND_EQUIPMENT, item).get("name", "")))
	return strings_own(OWN_PRICE) % [host.preset_price(id),
		", ".join(names)]


## One of the five buttons.
func choose(which: int) -> void:
	category = clampi(which, 0, CATEGORY_TYPES.size() - 1)
	if _hd_keys:
		_style_keys()
	refresh()
