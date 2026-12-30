class_name MissionSelectScreen
extends CampaignScreen

## *Instant Action*'s `Leveloptions` page.
##
## A row selects a map; it does not launch it.  In the retail flow `ArenaMode`
## accepts the player setup first, then switches Menu_a's window selector to
## `:Leveloptions;`; gadget 21 validates the selected row before a battle is
## built.  The old remake made every manifest entry a launch button, including
## campaign backdrops and upgrade maps which cannot be played as a skirmish.
##
## The owner gives this page only maps supported by the local single-player
## session.  A missing converted `_S_*` map is therefore an empty catalogue,
## not a button that starts an empty or nonsensical battle.

## `Txtmod_a` 110 -- the title of the original's window 10.
const ID_LEVEL_OPTIONS: int = 110
## `Mission.lcl` -- the original turns `_S_004` into text id 4 before it
## paints the row.  The mission stem remains the selection key; this bank is
## presentation only.
const BANK_LEVEL_NAMES: String = "Mission"
## The shipped list reserves ten rows. The supported single-player catalogue
## currently has exactly ten `_S_*` maps, but keep the paging rule at its
## source shape if a later corpus supplies more.

var missions: PackedStringArray = PackedStringArray()

var _rows: Control = null
## XXI only: the pane, bands and rules under the rows; null on the 1997 path.
var _xxi_marks: Control = null


## `GUI_SetListbox (0..9, ..., 060_x, 120+22i_y, 8_Width)`.
const LIST_AT: Vector2 = Vector2(60.0, 120.0)
const LIST_WIDTH: int = 12
const LIST_ROWS: int = 10
## `GUI_SetIcon (10, 30_Library, 320, 120)` and `(11, 32_Library, 320, 155)`
## -- the list's own two arrows, which is how a shipped listbox is paged.
## They are moved to the list's right edge here, where the rows are wider.
const UP_AT: Vector2 = Vector2(480.0, 120.0)
const DOWN_AT: Vector2 = Vector2(480.0, 155.0)
const UP_INDEX: int = 30
const DOWN_INDEX: int = 32

## The same left pane as the enhanced HQ. The right side stays clear for the portrait.
const MISSION_PANE: Rect2 = Rect2(79, 71, 306, 278)
const MISSION_ROWS: Rect2 = Rect2(87, 80, 290, 260)
const XXI_ROW_HOVER: Color = Color(0.05, 0.14, 0.105, 0.90)
const XXI_ROW_CHOSEN: Color = Color(0.075, 0.29, 0.20, 0.98)
const XXI_ROW_CHOSEN_HOVER: Color = Color(0.10, 0.35, 0.24, 0.99)
const MISSION_INSET: float = 39.0
var _hd_list: bool = false
var _hd_heading: Label = null
var _page_keys: Control = null

## The first row on show.
var first_row: int = 0
## The selected map survives paging.  It is a name rather than a row number:
## paging changes indices but must not silently select another map.
var selected: String = ""


func xxi_backdrop_group() -> String:
	return "soldier"


func xxi_layer_changed(enabled: bool) -> void:
	# The first call is before build. Rebuild only this screen's controls
	# when a live preset change swaps its skin, keeping selection and page.
	if _rows == null or enabled == _hd_list:
		return
	for part: Control in [_hd_heading, _rows, _xxi_marks, _page_keys]:
		if part != null:
			part.get_parent().remove_child(part)
			part.queue_free()
	_hd_heading = null
	_page_keys = null
	clear_children(body())
	clear_children(_buttons_row())
	build()
	_lay_out_buttons()


func build() -> void:
	_hd_list = xxi_read()
	if _hd_list:
		_hd_heading = place_title(label_for(BANK_MENU, ID_LEVEL_OPTIONS))
		_hd_heading.clip_text = true
		var display: Font = xxi_colony_font(true)
		if display != null:
			_hd_heading.add_theme_font_override("font", display)
			_hd_heading.add_theme_font_size_override("font_size", XXI_TITLE_SIZE + 5)
	else:
		var title: Label = make_label(label_for(BANK_MENU, ID_LEVEL_OPTIONS))
		title.position = Vector2(8.0, 0.0)
		dress_title(title)
		body().add_child(title)
	_xxi_marks = xxi_layer()
	_rows = gui_layer()
	if _hd_list:
		var _wired: int = _rows.resized.connect(_arrange_rows)
	if missions.size() > LIST_ROWS:
		if _hd_list:
			_page_keys = gui_layer()
			_page_key("scroll_up", UP_INDEX, 71.0, "\u25b2")
			_page_key("scroll_down", DOWN_INDEX, 105.0, "\u25bc")
		else:
			var _up: Button = gui_icon("scroll_up", UP_INDEX, UP_AT, body())
			var _down: Button = gui_icon("scroll_down", DOWN_INDEX, DOWN_AT, body())
	add_button("back", BANK_MISSION, ID_BACK, 0)
	# Do not offer an inert Continue button when the cache was produced without
	# `--instant-action-maps`.
	if not missions.is_empty():
		add_button("instant_start", BANK_MISSION, ID_CONTINUE, 1)
	if selected == "" and not missions.is_empty():
		selected = missions[0]
	refresh()


func _page_key(action: String, icon_index: int, top: float, glyph: String) -> void:
	var key: Button = gui_icon(action, icon_index, Vector2(399, top), _page_keys)
	_hq_button(key, ThemeDB.fallback_font, 12, false)
	place_on_plate(key, Vector2(399, top), Vector2(29, 28))
	var arrow_label: Label = Label.new()
	arrow_label.text = glyph
	arrow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow_label.add_theme_font_size_override("font_size", 12)
	arrow_label.add_theme_color_override("font_color", XXI_INK_LABEL)
	arrow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_child(arrow_label)
	arrow_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _lay_out_buttons() -> void:
	if not _hd_list:
		super()
		return
	var chosen: Font = xxi_colony_font(true)
	if chosen == null:
		chosen = ThemeDB.fallback_font
	var points: int = 16
	var keys: Array[Button] = []
	for child: Node in _buttons_row().get_children():
		var key: Button = child as Button
		if key != null:
			keys.append(key)
			while points > 9 and chosen.get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT,
					-1.0, points).x > 148.0:
				points -= 1
	for index: int in keys.size():
		_hq_button(keys[index], chosen, points, index == 1)
		place_on_plate(keys[index], Vector2(79 if index == 0 else 401, 420), Vector2(168, 29))


func _hq_button(key: Button, chosen: Font, points: int, primary: bool) -> void:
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


## Ten rows a page, which is what `Menu_a.lcl`'s *Leveloptions* reserves; a
## cache with more missions than that is **paged** rather than scrolled,
## because a shipped listbox has no scroll bar -- it has two arrows.
func refresh() -> void:
	if _rows == null:
		return
	clear_children(_rows)
	first_row = clampi(first_row, 0, maxi(0, missions.size() - LIST_ROWS))
	var shown: int = mini(missions.size() - first_row, LIST_ROWS)
	for index: int in range(shown):
		var name: String = missions[first_row + index]
		var _row: Button = gui_list_row("select_mission:" + name,
			mission_label(name),
			LIST_AT + Vector2(0.0, LIST_ROW_HEIGHT * float(index)),
			LIST_WIDTH, index, shown, _rows)
		_row.toggle_mode = true
		_row.button_pressed = name == selected
		if xxi_read():
			_xxi_row_skin(_row, first_row + index + 1)
	_xxi_panes(shown)
	if _hd_list:
		_arrange_rows()
		if scrolls():
			var cue: Label = gui_text(scroll_cue(first_row, shown, missions.size()),
				Vector2.ZERO, ALIGN_LEFT, INK_VALUE, _rows)
			cue.name = "ScrollCue"
			cue.clip_text = true
			cue.add_theme_font_size_override("font_size", 12)
			place_on_plate(cue, Vector2(97, 319), Vector2(270, 21))


func _row_pitch() -> float:
	return (MISSION_ROWS.size.y - (24.0 if scrolls() else 0.0)) / float(LIST_ROWS)


## Preserve the Listbox anchors. The picture and the button use the same
## offsets even if the sprite library is missing or the window changes size.
func _arrange_rows() -> void:
	if not _hd_list or _rows == null or _rows.size.x <= 0.0 or _rows.size.y <= 0.0:
		return
	var ratio: Vector2 = _rows.size / PLATE_SIZE
	var pitch: float = _row_pitch()
	var index: int = 0
	for child: Node in _rows.get_children():
		var row: Button = child as Button
		if row == null:
			continue
		var at: Vector2 = (MISSION_ROWS.position + Vector2(0, pitch * index)) * ratio
		var extent: Vector2 = Vector2(MISSION_ROWS.size.x, pitch - 1.0) * ratio
		row.offset_left = at.x - row.anchor_left * _rows.size.x
		row.offset_right = at.x + extent.x - row.anchor_right * _rows.size.x
		row.offset_top = at.y - row.anchor_top * _rows.size.y
		row.offset_bottom = at.y + extent.y - row.anchor_bottom * _rows.size.y
		index += 1


func _xxi_panes(shown: int) -> void:
	if _xxi_marks == null:
		return
	clear_children(_xxi_marks)
	var _pane: ColorRect = xxi_pane(MISSION_PANE, _xxi_marks, Color(XXI_ACCENT, 0.28))
	var pitch: float = _row_pitch()
	for index: int in shown:
		var at: Vector2 = MISSION_ROWS.position + Vector2(0, pitch * index)
		if index % 2 == 0:
			var _band: ColorRect = xxi_band(Rect2(at, Vector2(MISSION_ROWS.size.x, pitch - 1.0)), _xxi_marks)
		if index < shown - 1:
			var _rule: ColorRect = xxi_rule(at + Vector2(9, pitch - 1.0), MISSION_ROWS.size.x - 18.0, _xxi_marks)


## XXI only: *row* as a flat list line -- no picture face; the chosen row is lit glass with a mint bar down its
## left edge, a row under the pointer or the keyboard is lit without the bar. The ordinal stays separate from the mission name.
func _xxi_row_skin(row: Button, ordinal: int) -> void:
	row.clip_text = true
	row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_theme_font_size_override("font_size", 14)
	var number: Label = Label.new()
	number.text = "%02d" % ordinal
	number.clip_text = true
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size", 11)
	number.add_theme_color_override("font_color", XXI_ACCENT if row.button_pressed else XXI_INK_DISABLED)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(number)
	number.anchor_bottom = 1.0
	number.offset_left = 6.0
	number.offset_right = 32.0
	var rest: StyleBoxEmpty = StyleBoxEmpty.new()
	rest.content_margin_left = MISSION_INSET
	rest.content_margin_right = 8.0
	row.add_theme_stylebox_override("normal", rest)
	row.add_theme_stylebox_override("disabled", rest)
	row.add_theme_stylebox_override("hover", _xxi_row_box(XXI_ROW_HOVER, 0))
	row.add_theme_stylebox_override("pressed", _xxi_row_box(XXI_ROW_CHOSEN, int(XXI_ACCENT_WIDTH)))
	row.add_theme_stylebox_override("hover_pressed", _xxi_row_box(XXI_ROW_CHOSEN_HOVER, int(XXI_ACCENT_WIDTH)))
	var ring: StyleBoxFlat = StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = XXI_ACCENT
	ring.set_border_width_all(1)
	row.add_theme_stylebox_override("focus", ring)
	row.add_theme_color_override("font_color", XXI_INK_LABEL)
	for state: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		row.add_theme_color_override(state, XXI_INK_HOVER)


func _xxi_row_box(fill: Color, bar: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_width_left = bar
	box.border_color = XXI_ACCENT
	box.content_margin_left = MISSION_INSET
	box.content_margin_right = 8.0
	return box


static func scroll_cue(first: int, shown: int, total: int) -> String:
	var above: String = "\u25b2  " if first > 0 else ""
	var below: String = "  \u25bc" if first + shown < total else ""
	return "%s%d-%d / %d%s" % [above, first + 1, first + shown, total, below]


## `aBuildMissionTxtSys` (`Incubation.exe` `0x00419BA0`) reads characters
## 3..5 of an underscore-prefixed stem as the id in `Mission.lcl`.  Missing
## ids keep the stem, which is the original's fallback and also keeps custom
## maps identifiable.
func mission_label(name: String) -> String:
	if not name.begins_with("_") or name.length() < 6:
		return name
	var digits: String = name.substr(3, 3)
	if not digits.is_valid_int():
		return name
	var title: String = label_for(BANK_LEVEL_NAMES, digits.to_int())
	if title.begins_with(Localization.MISSING_PREFIX):
		return name
	return title


func select_mission(name: String) -> bool:
	if not missions.has(name):
		return false
	selected = name
	refresh()
	return true


## One arrow, a page at a time.
func scroll(by: int) -> void:
	first_row += by * LIST_ROWS
	refresh()


func scrolls() -> bool:
	return missions.size() > LIST_ROWS


## The wheel, one row at a time -- the arrows turn a page and the wheel does
## not, which is the difference between the two controls.
func step_rows(rows: int) -> void:
	var previous: int = first_row
	first_row += rows
	refresh()
	if first_row != previous:
		_play_xxi_effect("ui_scroll_tick")
