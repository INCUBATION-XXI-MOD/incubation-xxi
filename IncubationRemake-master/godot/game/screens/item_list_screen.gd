class_name ItemListScreen
extends CampaignScreen

## *Item List* -- `Menu_b.lcl`'s `:ItemList;`, window 5, the catalogue the
## Upgrade screen's *Select Weapon* and *Select Equipment* buttons open.
##
## It is a **chooser, not a till**: picking a row here names the item the
## Upgrade screen then shows in its right-hand window, and *Buy Item* over
## there is what spends anything. That is the original's shape -- window 5 has
## no purchase button at all, only *Toggle List* and *Back*.
##
## Two numbers per row, and neither is a plain column of the balance table:
##
## * `Cost` is `+0x20` of the equipment record or `+0x3E` of the weapon's;
## * `Skills` is what the item costs **this soldier** -- the shortfall
##   `0x0047A6E0` / `0x0047A600` computes against their own six skills
##   ([Upgrade]) -- so the same rifle reads 3 for a recruit and 0 for the
##   veteran who already trained on it.
##
## A row the soldier cannot be given now is drawn dim rather than hidden: the
## engine greys the purchase (`0x0045A170` refuses when
## `rec[+0x18] < cost * 12`) and leaves the row where it is, and a catalogue
## that hid what is out of reach would make a tech level that never rises
## indistinguishable from a working one (docs/27 section 5.2).

const ID_TITLE: int = 150
const ID_TOGGLE: int = 3
const ID_POINTS: int = 153
const ID_SKILL_POINTS: int = 154
const ID_COST: int = 92
const ID_SKILLS: int = 91

## `GUI_SetButton (1, ..., 003_WinText, 410_x, 384_y)` and
## `(0, ..., 002_WinText, 410_x, 416_y)`.
const TOGGLE_AT: Vector2 = Vector2(410.0, 384.0)
const BACK_AT: Vector2 = Vector2(410.0, 416.0)

## The two counters. The **`Format`** column is the alignment (`0x00439777`),
## not `cX`: `GUI_SetText (1/2_txtID, ..., 070_x, ..., 0_Format)` are
## left-aligned captions and `(3/4_txtID, ..., 210_x, ..., 2_Format)` are
## right-aligned values. All four carry `1_cX`, which is a different column
## and is what this once read.
const COUNTER_LABEL_X: float = 70.0
const COUNTER_VALUE_X: float = 210.0
## The XXI captions are wider: the numbers move right by this.
const XXI_COUNTER_SHIFT: float = 14.0
const COUNTER_Y: Array[float] = [410.0, 425.0]

## The grid. `Menu_b.lcl` reserves no boxes for it -- the engine paints the
## rows itself -- so the two column origins and the row pitch are measured off
## the shipped screen and are the Unit Menu's own metrics, which is what they
## measure to.
const GRID_AT: Vector2 = Vector2(130.0, 70.0)
const GRID_COLUMN_STEP: float = 260.0
const GRID_ROW_HEIGHT: float = 30.0
## **Enough rows for the whole half, because the engine's painter has no
## bound.** `0x00459D10` steps the catalogue until the stepper runs out and
## lays each row down two columns -- `x` 80 then 330, wrapping at 500 with
## `y += 35` -- so nothing caps it and nothing scrolls; window 5 carries only
## *Toggle List* and *Back*. The widest half is equipment, whose ids run
## 0..20 (docs/27 section 5.2), so eleven rows of two hold every tech band
## there is. Eight fitted the shipped screen's tech-1 catalogue and silently
## dropped the rest of a fuller one.
const GRID_ROWS: int = 11
const GRID_COLUMNS: int = 2
## The two columns are **not** the same width on the shipped screen: the left
## rule runs 130..340 and the right 390..570, because the right column's
## picture stands between them.
const GRID_WIDTH: Array[float] = [210.0, 185.0]
## The item picture, left of its name -- as on the roster row.
const ICON_OFFSET: Vector2 = Vector2(-40.0, 2.0)
const ICON_SIZE: Vector2 = Vector2(36.0, 22.0)
const ROW_SECOND_LINE: float = 12.0
const ROW_SKILLS_X: float = 95.0


## The small inventory pictures, one per `icon` column.
const WEAPON_ICONS: String = "uweapons"
const EQUIPMENT_ICONS: String = "uequip"

## The remake's own line: the original never has an empty catalogue, because
## its tech level always admits something.
const OWN_EMPTY: String = "catalogue.empty"

var host: CampaignHost = null
## Which half of the catalogue is up -- [constant CampaignHost.KIND_WEAPONS] or
## [constant CampaignHost.KIND_EQUIPMENT].
var kind: String = CampaignHost.KIND_WEAPONS
## The roster slot the numbers are measured against.
var slot: int = Roster.NO_SLOT
var _grid: Control = null
var _counters: Control = null


func plate_name() -> String:
	return PLATE_MISSION_CONTROL


func plate_window() -> Rect2:
	return PLATE_WINDOW


func xxi_backdrop_group() -> String:
	return "catalogue"


var _catalogue_controls: Array[Control] = []
var _enhanced: bool = false
var _pitch: float = 34.0


func build() -> void:
	var _backing: ColorRect = shade_window()
	_grid = gui_layer()
	_counters = gui_layer()
	_rebuild_actions()
	refresh()


func xxi_layer_changed(enabled: bool) -> void:
	if _grid == null or enabled == _enhanced:
		return
	_rebuild_actions()
	refresh()


func _rebuild_actions() -> void:
	for child: Control in _catalogue_controls:
		child.get_parent().remove_child(child)
		child.queue_free()
	_catalogue_controls.clear()
	_enhanced = xxi_read()
	var title: Label = place_title(label_for(BANK_MISSION, ID_TITLE))
	var swap: Button = gui_button("toggle", BANK_MISSION, ID_TOGGLE, TOGGLE_AT)
	var leave: Button = gui_button("back", BANK_MISSION, ID_BACK, BACK_AT)
	_catalogue_controls.assign([title, swap, leave])
	if not _enhanced:
		return
	var face_hd: Font = xxi_colony_font(true)
	if face_hd == null:
		face_hd = ThemeDB.fallback_font
	title.add_theme_font_override("font", face_hd)
	title.add_theme_font_size_override("font_size", XXI_TITLE_SIZE + 5)
	var points: int = 16
	for key: Button in [swap, leave]:
		while points > 9 and face_hd.get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > 148.0:
			points -= 1
	for key: Button in [swap, leave]:
		place_on_plate(key, Vector2(401, 383 if key == swap else 420), Vector2(168, 29))
		_hq_button(key, face_hd, points, key == swap)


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


func _catalogue_text(copy: String, area: Rect2, size: int, ink: Color, into: Control,
		right: bool = false) -> void:
	var label: Label = make_label(copy, size, FNT_LABEL)
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", ink)
	place_on_plate(label, area.position, area.size)
	into.add_child(label)
	var font: Font = label.get_theme_font("font")
	while size > 8 and font.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > area.size.x - 2:
		size -= 1
	label.add_theme_font_size_override("font_size", size)


func refresh() -> void:
	if host == null or host.state == null or _grid == null:
		return
	clear_children(_grid)
	clear_children(_counters)
	var unit: UnitState = host.state.roster.record(slot)
	_draw_counters(unit)
	var rows: Array[Dictionary] = host.catalogue_rows(kind, unit)
	if rows.is_empty():
		var _empty: Label = gui_text(strings_own(OWN_EMPTY),
			GRID_AT, ALIGN_LEFT, INK_LABEL, _grid)
		return
	var shown: int = mini(rows.size(), GRID_ROWS * GRID_COLUMNS)
	_xxi_grid_pane(shown)
	for index: int in range(shown):
		_draw_row(index, rows[index])


## XXI only, under the rows: the pane the *count* rows fill, a band on every other line and the hairline between columns.
func _xxi_grid_pane(count: int) -> void:
	if not xxi_read() or count <= 0:
		return
	var lines: int = grid_cell(count - 1).y + 1
	_pitch = minf(34.0, 282.0 / float(lines))
	var pane: Rect2 = Rect2(79, 65, 490, _pitch * lines + 10.0)
	var _surface: ColorRect = xxi_pane(pane, _grid)
	for line: int in range(1, lines, 2):
		var _band: ColorRect = xxi_band(Rect2(81, 70 + line * _pitch, 486, _pitch), _grid)
	var _divider: ColorRect = xxi_rect(Rect2(324, 70, 1, _pitch * lines), XXI_PANE_RULE, _grid)


func _draw_counters(unit: UnitState) -> void:
	var points: int = host.state.points(0)
	var skills: int = Upgrade.skill_points(unit) if unit != null else 0
	var lines: Array[PackedStringArray] = [
		PackedStringArray([label_for(BANK_MISSION, ID_POINTS), str(points)]),
		PackedStringArray([label_for(BANK_MISSION, ID_SKILL_POINTS),
			str(skills)]),
	]
	if xxi_read():
		var _budget: ColorRect = xxi_pane(Rect2(79, 383, 214, 66), _counters)
		var _rule: ColorRect = xxi_rule(Vector2(89, 416), 194, _counters)
		for n: int in lines.size():
			_catalogue_text(lines[n][0], Rect2(89, 386 + 30 * n, 142, 29), 13, XXI_INK_LABEL, _counters)
			_catalogue_text(lines[n][1], Rect2(233, 386 + 30 * n, 49, 29), 15, XXI_ACCENT, _counters, true)
		return
	for index: int in range(lines.size()):
		var y: float = COUNTER_Y[index]
		var pair: PackedStringArray = lines[index]
		var _caption: Label = gui_text(pair[0],
			Vector2(COUNTER_LABEL_X, y), ALIGN_LEFT, INK_LABEL, _counters)
		var _value: Label = gui_text(pair[1],
			Vector2(COUNTER_VALUE_X + (XXI_COUNTER_SHIFT if xxi_read() else 0.0), y),
			ALIGN_RIGHT, INK_VALUE, _counters,
			FNT_VALUE)


## Which cell of the grid a catalogue row lands in, as `(column, line)`.
##
## **Across, then down.** `0x0045A13B` steps the painter's `x` by 250 for every
## row and only drops `y` when it passes 500, so item 0 goes left, item 1
## right and item 2 onto the next line -- not a column at a time. Filling by
## column ran a twelve-item catalogue eleven rows deep.
static func grid_cell(index: int) -> Vector2i:
	return Vector2i(index % GRID_COLUMNS, index / GRID_COLUMNS)


func _draw_row(index: int, row: Dictionary) -> void:
	var cell: Vector2i = grid_cell(index)
	var column: int = cell.x
	var line: int = cell.y
	var at: Vector2 = GRID_AT + Vector2(float(column) * GRID_COLUMN_STEP,
		float(line) * GRID_ROW_HEIGHT)
	var id: int = DictRead.as_int(row["id"])
	var carried: bool = DictRead.as_bool(row["carried"])
	var affordable: bool = DictRead.as_bool(row["affordable"])

	if xxi_read():
		_hd_row(row, id, cell, carried, affordable)
		return
	var span: float = GRID_WIDTH[column]
	var _hit: Button = row_hit("item:%d" % id,
		Rect2(at + Vector2(ICON_OFFSET.x, 0.0),
			Vector2(span - ICON_OFFSET.x, GRID_ROW_HEIGHT)),
		_grid, carried)

	var library: String = WEAPON_ICONS if kind == CampaignHost.KIND_WEAPONS \
		else EQUIPMENT_ICONS
	var _icon: TextureRect = gui_sprite(library, DictRead.as_int(row["icon"]),
		at + ICON_OFFSET, ICON_SIZE, _grid)
	# The original brackets what the soldier already has -- `* Light Armor *`
	# on the shipped screen -- and paints the rest in the catalogue's red.
	var shown: String = DictRead.as_string(row["name"])
	if carried:
		shown = "* %s *" % shown
	var _name: Label = gui_text(shown, at, ALIGN_LEFT,
		INK_ITEM if affordable or carried else unavailable_ink(INK_DISABLED), _grid)
	# XXI: an amber name says why. The cost reads amber when it is over the purse, the skills when that is what
	# holds the item back (cost within the purse, item still out of reach); otherwise they stay in the plain ink.
	var cost: int = DictRead.as_int(row["cost"])
	var over_purse: bool = cost > host.state.points(0)
	var short_skills: bool = not affordable and not carried and not over_purse
	var cost_ink: Color = XXI_INK_UNAVAILABLE if xxi_read() and over_purse and not carried else INK_LABEL
	var skills_ink: Color = XXI_INK_UNAVAILABLE if xxi_read() and short_skills else INK_LABEL
	var _cost: Label = gui_text("%s %d" % [label_for(BANK_MISSION, ID_COST), cost],
		at + Vector2(0.0, ROW_SECOND_LINE), ALIGN_LEFT, cost_ink, _grid)
	var _skills: Label = gui_text("%s %d" % [
		label_for(BANK_MISSION, ID_SKILLS), DictRead.as_int(row["skills"])],
		at + Vector2(ROW_SKILLS_X, ROW_SECOND_LINE), ALIGN_LEFT, skills_ink,
		_grid)
	var rule: ColorRect = ColorRect.new()
	rule.color = XXI_PANE_RULE if xxi_read() else INK_DISABLED
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place_on_plate(rule, at + Vector2(0.0, GRID_ROW_HEIGHT - 1.0),
		Vector2(span, 1.0))
	_grid.add_child(rule)


## *Toggle List* -- the one button that changes what the window is a list of.
func toggle() -> void:
	kind = CampaignHost.KIND_EQUIPMENT \
		if kind == CampaignHost.KIND_WEAPONS else CampaignHost.KIND_WEAPONS
	refresh()


func _hd_row(row: Dictionary, id: int, cell: Vector2i, carried: bool, affordable: bool) -> void:
	var x: float = 82.0 + 244.0 * cell.x
	var y: float = 70.0 + _pitch * cell.y
	var _hit: Button = row_hit("item:%d" % id, Rect2(x, y, 241, _pitch), _grid, carried)
	if carried:
		var _bar: ColorRect = xxi_rect(Rect2(x, y + 2, 3, _pitch - 4), XXI_ACCENT, _grid)
	var library: String = WEAPON_ICONS if kind == CampaignHost.KIND_WEAPONS else EQUIPMENT_ICONS
	var _icon: TextureRect = gui_sprite(library, DictRead.as_int(row["icon"]),
		Vector2(x + 6, y + (_pitch - 22.0) * 0.5), ICON_SIZE, _grid)
	var cost: int = DictRead.as_int(row["cost"])
	var over: bool = not carried and cost > host.state.points(0)
	var short: bool = not carried and not affordable and not over
	var ink: Color = XXI_INK_ITEM if affordable else XXI_INK_UNAVAILABLE
	var name_y: float = y + (_pitch - 28.0) * 0.5
	_catalogue_text(DictRead.as_string(row["name"]), Rect2(x + 48, name_y, 187, 15),
		12, XXI_ACCENT if carried else ink, _grid)
	_catalogue_text("%s %d" % [label_for(BANK_MISSION, ID_COST), cost],
		Rect2(x + 48, name_y + 15, 87, 13), 10, XXI_INK_UNAVAILABLE if over else XXI_INK_LABEL, _grid)
	_catalogue_text("%s %d" % [label_for(BANK_MISSION, ID_SKILLS), DictRead.as_int(row["skills"])],
		Rect2(x + 141, name_y + 15, 94, 13), 10, XXI_INK_UNAVAILABLE if short else XXI_INK_LABEL, _grid)
