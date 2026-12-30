class_name UnitMenuScreen
extends CampaignScreen

## *Unit Menu* -- window 4, the screen `Txtmod_b` 70 names.
##
## **This window has no layout program.** `Menu_b.lcl`'s selector carries
## `EnvVarCmpNum(_A_WindowSelector, 04_SelectUnits); Goto(SelectUnits);` and
## the file defines no such label -- nor one for `WaitForPlayers` -- so two of
## the twelve windows the selector names are not in the shipped data at all.
## Every coordinate below is therefore **measured off the shipped screen**, not
## read out of the LCL, and is marked UNVERIFIED as a group: the captions are
## the original's and the geometry is this remake's reading of a screenshot.
##
## **This is the roster, not the deployment map.** The two are easy to conflate
## because the window is called `SelectUnits`: the original's placing of
## soldiers on the map is `aPI.cpp`, a different module entirely
## (docs/43 section 5.5), and the remake does *that* inside the mission on
## turn 0. What this one does is what docs/27 section 3.2 and 3.3 describe --
## hire, dismiss, and pick whose equipment the Upgrade screen will change.
##
## The list is nine rows of 30 at `(130, 70)`, the scroll arrows are
## `buttons.LIB` 30 and 32 at `(425, 65)` and `(425, 98)`, and the three
## counters are right-aligned at 540 with their values at 550 -- the same
## pairing the *Recruit* window does write down.
##
## The plate is `plate_3` with the frame's window left clear, because that is
## what the original shows: Mission Control loads that plate once at
## `aInitGUI` and this window loads none of its own, so the 3D scene behind it
## is visible through the inset.

## `Txtmod_b`, the bank docs/27 section 1.2 names for these screens.
const ID_TITLE: int = 70
const ID_RECRUIT: int = 81
const ID_POINTS: int = 83
const ID_PLACEFIELDS: int = 87
const ID_IN_SQUAD: int = 89
const ID_SKILLS: int = 91
const ID_EXP: int = 93
const ID_UNDO: int = 134
const ID_BUILD_SQUAD: int = 12

## The rows, measured: nine of 30 from `(130, 70)`, 240 wide.
const LIST_AT: Vector2 = Vector2(130.0, 70.0)
const ROSTER_ROW_HEIGHT: float = 30.0
const LIST_WIDTH: float = 240.0
const LIST_ROWS: int = 9
## The weapon icon sits left of the box; the original draws it inside the row's
## own paint rather than through the layout table, so its x is measured off the
## shipped screen rather than read out of `Menu_b.lcl`.
const ICON_AT: Vector2 = Vector2(84.0, 2.0)
const ICON_SIZE: Vector2 = Vector2(42.0, 20.0)
## Where the second line of a row starts, and where `Exp` sits on it.
const ROW_SECOND_LINE: float = 12.0
const ROW_EXP_X: float = 60.0
## One per row at `x = 395`, and `buttons.LIB` 52 is a **red cross**: the
## button that takes that soldier off
## the squad. The screen therefore dismisses per row rather than through the
## selection, and the *Undo* button below puts the whole row back.
const DROP_X: float = 395.0
const DROP_Y: float = 79.0
const DROP_INDEX: int = 52

## The two scroll arrows, `buttons.LIB` 30 over 32.
const UP_AT: Vector2 = Vector2(425.0, 65.0)
const DOWN_AT: Vector2 = Vector2(425.0, 98.0)
const UP_INDEX: int = 30
const DOWN_INDEX: int = 32

## The three counters: caption right-aligned at 540, value left at 550.
const COUNTER_LABEL_X: float = 540.0
const COUNTER_VALUE_X: float = 550.0
## The three counters' line pitch, in plate units: 307, 326, 345 are 19 apart. The XXI counters' pane shortens by one of these
## per line it leaves out, so the pane and the lines move together (the Recruit window's counters use the same step).
const COUNTER_STEP: float = 19.0
const COUNTER_Y: Array[float] = [307.0, 307.0 + COUNTER_STEP, 307.0 + 2.0 * COUNTER_STEP]

const RECRUIT_AT: Vector2 = Vector2(410.0, 385.0)
const DISMISS_AT: Vector2 = Vector2(55.0, 385.0)
const BACK_AT: Vector2 = Vector2(410.0, 418.0)
## **The remake's own placement of a shipped button.** `Build squad`
## (`Txtmod_b` 12) belongs to the HQ window, which this shell does not raise:
## the campaign map opens the Unit Menu directly. The caption is the original's
## and the corner is the one `Menu_b.lcl` leaves empty on this window.
const UPGRADE_AT: Vector2 = Vector2(55.0, 418.0)
## **Instant Action's two ways out of the HQ.** Outside a campaign `aInitGUI`
## opens `Menu_b` window 0 -- *deploy units* (`Txtmod_b` 13) at `(330, 418)`
## and no map to go back to -- over the pool this screen edits. The remake's
## one window carries both: *Deploy units* takes the corner *Main Map* has in
## a campaign, and the way back to the level list sits between the two rows'
## corners, four pieces wide so it clears both.
const ID_DEPLOY: int = 13
const DEPLOY_AT: Vector2 = BACK_AT
const LEVELS_AT: Vector2 = Vector2(256.0, 418.0)
const LEVELS_WIDTH: int = 4

## Sprint 316, the XXI start only: the roster as a pane of nine slots and the counters as a pane of their own,
## in plate units. Nothing here moves a row or a counter.
## Sprint 317: wide enough to hold the dismiss crosses (x 395 on), which stood outside the pane.
const XXI_ROSTER_PANE: Rect2 = Rect2(79.0, 71.0, 306.0, 278.0)
## Sprint 317: starts right of the widened roster pane (x 412), under the captions.
const XXI_COUNTERS_PANE: Rect2 = Rect2(399.0, 259.0, 170.0, 90.0)
const XXI_CHOSEN_BAR: Rect2 = Rect2(80.0, 0.0, 3.0, 29.0)

## The library the roster row's weapon picture comes from -- the small
## inventory icons, not the 30-frame turntables the Upgrade screen uses.
const WEAPON_ICON_LIBRARY: String = "uweapons"

## The remake's own line, for the one thing the original never has to say.
const OWN_EMPTY: String = "roster.empty"

## On an empty enhanced roster, leave the right-hand portrait visible.
## The two panes share a baseline and sit inside the existing picture frame.
const EMPTY_SQUAD_PANE: Rect2 = XXI_ROSTER_PANE
const STATS_PAD: float = 8.0
var _hq_keys: Array[Button] = []
var _panes_layer: Control = null
var _keys_hd: bool = false
var _roster_glass: Control = null
var _roster_up: Button = null
var _roster_down: Button = null

var host: CampaignHost = null
## The roster **slot** the player picked, or [constant Roster.NO_SLOT]. A slot
## and not a row: `0x00478630`'s sort moves records between slots, so a screen
## that remembered a row would sell a different soldier after a sort
## (docs/29 section 1.4).
var selected: int = Roster.NO_SLOT
## The first roster slot the list shows, stepped by the two arrows.
var first_row: int = 0

## What *Undo* puts back: the live row and the purse as they stood before the
## last hire or dismissal. A hire or a dismissal moves every slot after it
## (`aRemoveUnitFromUnitPool` compacts), so there is nothing narrower to undo.
var _saved: Array[UnitState] = []
var _saved_points: int = 0
var _saved_selection: int = Roster.NO_SLOT

var _rows: Control = null
var _counters: Control = null
## Instant Action's *Deploy units*, kept so [method refresh] can gate it on the
## pool the way `0x004579A3` does: off while nobody has been hired.
var _deploy: Button = null
## XXI: greyed while there is nothing to put back.
var _undo_key: Button = null


func plate_name() -> String:
	return PLATE_MISSION_CONTROL


func plate_window() -> Rect2:
	return PLATE_WINDOW


func xxi_backdrop_group() -> String:
	return "soldier"


func xxi_text_font(heavy: bool) -> Font:
	# Small body text keeps the plain face: the pack face is too thin to read there.
	return xxi_colony_font(true) if heavy else null


## XXI: a counter's caption steps down until it stands inside the counters' pane.
func _fit_counter(caption: Label) -> void:
	if not xxi_read() or face(FNT_LABEL) != null:
		return
	var plain: Font = caption.get_theme_font("font")
	var size: int = text_size(FNT_LABEL)
	var room: float = COUNTER_LABEL_X - XXI_COUNTERS_PANE.position.x - 5.0
	while size > 8 and plain.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x > room:
		size -= 1
	caption.add_theme_font_size_override("font_size", size)


func build() -> void:
	var _title: Label = place_title(label_for(BANK_MISSION, ID_TITLE))
	dress_display(_title)
	if xxi_colony_font(true) != null:
		_title.add_theme_font_override("font", xxi_colony_font(true))
		_title.add_theme_font_size_override("font_size", XXI_TITLE_SIZE + 5)
	# Under everything else: the roster and the three counters are both
	# written across the base's 3D scene.
	var _backing: ColorRect = shade_window()
	_xxi_panes()
	_rows = gui_layer()
	_counters = gui_layer()
	_build_keys()
	refresh()


func _build_keys() -> void:
	for old: Button in _hq_keys:
		old.get_parent().remove_child(old)
		old.queue_free()
	_hq_keys.clear()
	_keys_hd = xxi_read()
	_roster_up = gui_icon("scroll_up", UP_INDEX, UP_AT)
	_roster_down = gui_icon("scroll_down", DOWN_INDEX, DOWN_AT)
	var _hire: Button = gui_button("recruit", BANK_MISSION, ID_RECRUIT,
		RECRUIT_AT)
	_undo_key = gui_button("roster_undo", BANK_MISSION, ID_UNDO,
		DISMISS_AT)
	var _up_screen: Button = gui_button("upgrade", BANK_MISSION,
		ID_BUILD_SQUAD, UPGRADE_AT)
	_hq_keys.assign([_hire, _undo_key, _up_screen])
	if host != null and host.is_instant_action():
		_deploy = gui_button("deploy", BANK_MISSION, ID_DEPLOY, DEPLOY_AT)
		var _levels: Button = gui_button("instant_levels", BANK_MISSION,
			ID_BACK, LEVELS_AT, LEVELS_WIDTH)
		_hq_keys.append(_deploy)
		_hq_keys.append(_levels)
	else:
		var _back: Button = gui_button("map", BANK_MISSION, ID_BACK, BACK_AT)
		_hq_keys.append(_back)
	if _keys_hd:
		_style_hq_keys()
	_hq_keys.append(_roster_up)
	_hq_keys.append(_roster_down)


## All actions use one typeface, one measured size, and equal internal padding.
## Keep their original callbacks, focus order, hover sounds and disabled states.
func _style_hq_keys() -> void:
	var chosen: Font = xxi_colony_font(true)
	if chosen == null:
		chosen = ThemeDB.fallback_font
	var points: int = 16
	var layout: Array[Rect2] = [
		Rect2(401, 383, 168, 29), Rect2(79, 383, 168, 29),
		Rect2(79, 420, 168, 29), Rect2(401, 420, 168, 29),
		Rect2(259, 420, 130, 29)]
	for i: int in range(_hq_keys.size()):
		var caption: String = _hq_keys[i].text
		while points > 9 and chosen.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT,
				-1.0, points).x > layout[i].size.x - 20.0:
			points -= 1
	for i: int in range(_hq_keys.size()):
		var key: Button = _hq_keys[i]
		place_on_plate(key, layout[i].position, layout[i].size)
		_hq_button(key, chosen, points, i == 0)
	for arrow: Button in [_roster_up, _roster_down]:
		var up: bool = arrow == _roster_up
		place_on_plate(arrow, Vector2(399, 71 if up else 105), Vector2(29, 28))
		arrow.text = "▲" if up else "▼"
		_hq_button(arrow, ThemeDB.fallback_font, 12, false)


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


## Redraw the list and the three counters. Called after every hire and every
## dismissal, because both renumber the slots.
func refresh() -> void:
	if host == null or host.state == null or _rows == null:
		return
	if _deploy != null:
		_deploy.disabled = host.nobody_to_deploy()
	if _undo_key != null:
		_undo_key.disabled = xxi_read() and _saved.is_empty()
	clear_children(_rows)
	clear_children(_counters)
	var slots: PackedInt32Array = host.state.roster.occupied_slots()
	# A dismissal can leave the window past the end of a shortened roster.
	first_row = clampi(first_row, 0, maxi(0, slots.size() - LIST_ROWS))
	if not slots.has(selected):
		selected = slots[0] if not slots.is_empty() else Roster.NO_SLOT
	var show_empty: bool = slots.is_empty() and xxi_read()
	_roster_up.visible = not xxi_read() or slots.size() > LIST_ROWS
	_roster_down.visible = _roster_up.visible
	if _panes_layer != null:
		_panes_layer.visible = xxi_read()
	if _roster_glass != null:
		_roster_glass.visible = xxi_read() and not show_empty
	if xxi_read():
		_draw_squad_stats(slots.size())
		if show_empty:
			_draw_empty_squad()
			return
	else:
		_draw_counters(slots.size())
	if slots.is_empty():
		var empty: Label = gui_text(strings_own(OWN_EMPTY),
			LIST_AT + Vector2(0.0, 4.0), ALIGN_LEFT, INK_LABEL, _rows)
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	for index: int in range(LIST_ROWS):
		var at: int = first_row + index
		if at >= slots.size():
			break
		_draw_row(index, slots[at])


func xxi_layer_changed(enabled: bool) -> void:
	# The first backdrop update precedes build(). A later live switch must
	# remove the hint on Original and restore the old controls on first hire.
	if _rows == null:
		return
	if _keys_hd != enabled:
		_build_keys()
	if enabled and _roster_glass == null:
		_xxi_panes()
		if _roster_glass != null:
			root().move_child(_panes_layer, _rows.get_index())
	refresh()


## All new artwork lives on the disposable click-through row layer.
func _draw_empty_squad() -> void:
	var _glass: ColorRect = xxi_pane(EMPTY_SQUAD_PANE, _rows)
	var crest: Control = gui_layer(_rows)
	var _connected: int = crest.draw.connect(_draw_empty_crest.bind(crest))
	var centre: float = EMPTY_SQUAD_PANE.get_center().x
	_squad_text(strings_own("roster.xxi.empty.title").to_upper(), Rect2(centre - 132.0, 201.0, 264.0, 36.0),
		25, FNT_TITLE, HORIZONTAL_ALIGNMENT_CENTER, XXI_INK_LABEL)
	var recruit: String = label_for(BANK_MISSION, ID_RECRUIT).strip_edges()
	_squad_text(strings_own("roster.xxi.empty.hint").replace("%s", recruit), Rect2(centre - 134.0, 240.0, 268.0, 26.0),
		13, FNT_LABEL, HORIZONTAL_ALIGNMENT_CENTER, XXI_INK_ITEM)


func _draw_squad_stats(count: int) -> void:
	var lines: Array[PackedStringArray] = _counter_lines(count)
	var area: Rect2 = _counters_pane_area(lines.size())
	var pitch: float = (area.size.y - 2.0 * STATS_PAD) / float(lines.size())
	for i: int in range(lines.size()):
		var y: float = area.position.y + STATS_PAD + i * pitch
		_squad_text(lines[i][0], Rect2(area.position.x + STATS_PAD, y, 112.0, pitch),
			11, FNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, XXI_INK_LABEL)
		_squad_text(lines[i][1], Rect2(area.end.x - STATS_PAD - 36.0, y, 36.0, pitch),
			15, FNT_VALUE, HORIZONTAL_ALIGNMENT_RIGHT, XXI_ACCENT)


func _squad_text(copy: String, bounds: Rect2, preferred: int, fnt: int,
		align: HorizontalAlignment, ink: Color) -> void:
	var line: Label = make_label(copy, preferred, fnt)
	line.clip_text = true
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.horizontal_alignment = align
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_theme_color_override("font_color", ink)
	line.add_theme_color_override("font_shadow_color", XXI_INK_SHADOW)
	line.add_theme_constant_override("shadow_offset_y", 1)
	place_on_plate(line, bounds.position, bounds.size)
	_rows.add_child(line)
	var measured: Font = line.get_theme_font("font")
	var points: int = preferred
	while points > 8 and measured.get_string_size(copy, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x > bounds.size.x:
		points -= 1
	line.add_theme_font_size_override("font_size", points)


## A winged enlistment insignia, using the frame's own green and line weight.
func _draw_empty_crest(canvas: Control) -> void:
	if not xxi_read() or canvas.size.x <= 0.0 or canvas.size.y <= 0.0:
		return
	var ratio: Vector2 = canvas.size / PLATE_SIZE
	var centre: Vector2 = Vector2(EMPTY_SQUAD_PANE.get_center().x, 157.0)
	canvas.draw_set_transform(centre * ratio, 0.0, ratio)
	var shield: PackedVector2Array = PackedVector2Array([
		Vector2(0, -26), Vector2(23, -19), Vector2(20, 9),
		Vector2(13, 19), Vector2(0, 28), Vector2(-13, 19),
		Vector2(-20, 9), Vector2(-23, -19)])
	canvas.draw_colored_polygon(shield, Color(XXI_ACCENT, 0.095))
	shield.append(shield[0])
	canvas.draw_polyline(shield, XXI_ACCENT, 1.25, true)
	for side: float in [-1.0, 1.0]:
		for i: int in range(3):
			var y: float = -12.0 + 7.0 * i
			var inner: float = side * (29.0 - i)
			var outer: float = side * (64.0 - 10.0 * i)
			canvas.draw_line(Vector2(inner, y), Vector2(outer, y), XXI_PANE_EDGE, 1.5, true)
	# Small helmet, visor and shoulder plates. No sprite or font dependency.
	var helmet: PackedVector2Array = PackedVector2Array([
		Vector2(-9, -4), Vector2(-8, -10), Vector2(-4, -14), Vector2(4, -14),
		Vector2(8, -10), Vector2(9, -4), Vector2(7, 2), Vector2(3, 6),
		Vector2(-3, 6), Vector2(-7, 2)])
	canvas.draw_colored_polygon(helmet, XXI_ACCENT)
	canvas.draw_line(Vector2(-7, -5), Vector2(7, -5), XXI_PANE_FILL, 4.0, true)
	for side: float in [-1.0, 1.0]:
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(side * 2, 12), Vector2(side * 8, 6), Vector2(side * 15, 9),
			Vector2(side * 11, 14), Vector2(side * 2, 20)]), XXI_ACCENT)


## XXI only, above the shade and under everything the screen writes: the nine-slot roster pane with a faint band on
## every other slot (empty ones included), and the counters' pane with a hairline between its three lines.
func _xxi_panes() -> void:
	var under: Control = xxi_layer()
	if under == null:
		return
	_panes_layer = under
	_roster_glass = gui_layer(under)
	var _roster: ColorRect = xxi_pane(XXI_ROSTER_PANE, _roster_glass)
	for index: int in range(1, LIST_ROWS, 2):
		var _band: ColorRect = xxi_band(Rect2(XXI_ROSTER_PANE.position.x + 2.0,
			LIST_AT.y + 5.0 + float(index) * ROSTER_ROW_HEIGHT, XXI_ROSTER_PANE.size.x - 4.0, ROSTER_ROW_HEIGHT), _roster_glass)
	var lines: int = COUNTER_Y.size() if host == null or host.state == null else _counter_lines(0).size()
	var _counters_pane: ColorRect = xxi_pane(_counters_pane_area(lines), under)
	var _coat: ColorRect = xxi_rect(_counters_pane_area(lines).grow(-1.0), Color(XXI_PANE_FILL, 0.85), under)
	var pitch: float = (_counters_pane_area(lines).size.y - 2.0 * STATS_PAD) / float(lines)
	for index: int in range(1, lines):
		var _rule: ColorRect = xxi_rule(Vector2(XXI_COUNTERS_PANE.position.x + STATS_PAD, XXI_COUNTERS_PANE.position.y + STATS_PAD + index * pitch),
			XXI_COUNTERS_PANE.size.x - 2.0 * STATS_PAD, under)


## The counters' pane for *lines* counter lines: the full pane less one [constant COUNTER_STEP] per line left out.
func _counters_pane_area(lines: int) -> Rect2:
	return Rect2(XXI_COUNTERS_PANE.position,
		Vector2(XXI_COUNTERS_PANE.size.x, XXI_COUNTERS_PANE.size.y - float(COUNTER_Y.size() - lines) * COUNTER_STEP))


func _draw_counters(in_squad: int) -> void:
	var lines: Array[PackedStringArray] = _counter_lines(in_squad)
	for index: int in range(lines.size()):
		var y: float = COUNTER_Y[index]
		var pair: PackedStringArray = lines[index]
		var _caption: Label = gui_text(pair[0],
			Vector2(COUNTER_LABEL_X, y), ALIGN_RIGHT, INK_LABEL, _counters)
		_fit_counter(_caption)
		var _value: Label = gui_text(pair[1],
			Vector2(COUNTER_VALUE_X, y), ALIGN_LEFT, INK_VALUE, _counters, FNT_VALUE)


## The three counters' captions and values.
##
## `Grid positions on map:` is the deployment ring's size, which only a built mission knows. On the roster screen there
## is none, and the original prints its own placeholder rather than a zero -- the shipped screen reads `?` there. The XXI
## start leaves that line out while it is the placeholder, and the line under it closes up (sprint 317).
func _counter_lines(in_squad: int) -> Array[PackedStringArray]:
	var lines: Array[PackedStringArray] = [
		PackedStringArray([label_for(BANK_MISSION, ID_POINTS), str(host.state.points(0))]),
	]
	var placefields: String = _placefields()
	if placefields != "?" or not xxi_read():
		lines.append(PackedStringArray([label_for(BANK_MISSION, ID_PLACEFIELDS), placefields]))
	lines.append(PackedStringArray([label_for(BANK_MISSION, ID_IN_SQUAD), str(in_squad)]))
	return lines


## `Txtmod_b` 21 is the placeholder the shipped screen prints when there is no
## map to count landing cells on -- and the roster screen never has one.
func _placefields() -> String:
	var cells: Array[Vector2i] = host.deployment_cells()
	return str(cells.size()) if not cells.is_empty() else "?"


func _draw_row(index: int, slot: int) -> void:
	var unit: UnitState = host.state.roster.record(slot)
	if unit == null:
		return
	var top: float = LIST_AT.y + float(index) * ROSTER_ROW_HEIGHT + (5.0 if xxi_read() else 0.0)
	# The whole row is the click target, drawn flat so the plate shows through
	# and the row reads as text rather than as a widget -- but it lights under
	# the pointer, and the chosen one stays lit.
	# XXI: the lit row runs on to the pane's inner edge, under the dismiss cross (sprint 318).
	var hit_width: float = (358.0 if xxi_read() else LIST_WIDTH + LIST_AT.x) - ICON_AT.x
	var lit_width: float = XXI_ROSTER_PANE.end.x - 2.0 - ICON_AT.x if xxi_read() else hit_width
	var _hit: Button = row_hit("pick:%d" % slot,
		Rect2(Vector2(ICON_AT.x, top), Vector2(hit_width, ROSTER_ROW_HEIGHT)),
		_rows, slot == selected, lit_width)

	var weapon: Dictionary = host.row_for(CampaignHost.KIND_WEAPONS,
		unit.weapon)
	if not weapon.is_empty():
		var _icon: TextureRect = gui_sprite(WEAPON_ICON_LIBRARY,
			DictRead.as_int(weapon["icon"]),
			Vector2(ICON_AT.x, top + ICON_AT.y), ICON_SIZE, _rows)
	# **The hero's mark, and it is the remake's own.** No format string in
	# `Incubation.exe` appends a star to a unit's name: the only `"* %s *"` is
	# `0x004CAAD0`, which `0x0045A476` and `0x0045A645` use for an item the
	# soldier already **carries**, and that is the Item List's marker rather
	# than a roster one. So this is not the original's star -- it is kept
	# because `pool_flag == 2` is real (docs/27 section 3.1 seeds it on Bratt)
	# and this window has nothing else that says so. Which row is *chosen* is
	# the lit backing under it now, not the star.
	var star: String = " *" if unit.pool_flag == UnitState.HERO_POOL_FLAG else ""
	var roster_ink: Color = XXI_INK_ITEM if xxi_read() else INK_ROSTER
	if xxi_read():
		_squad_text(unit.name + star, Rect2(LIST_AT.x, top, 224.0, 15.0),
			12, FNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, XXI_INK_LABEL if slot == selected else roster_ink)
		_squad_text("%s %d" % [label_for(BANK_MISSION, ID_SKILLS), Upgrade.skill_points(unit)],
			Rect2(LIST_AT.x, top + 15.0, 102.0, 13.0), 10, FNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, XXI_INK_ITEM)
		_squad_text("%s %d" % [label_for(BANK_MISSION, ID_EXP), unit.ep],
			Rect2(LIST_AT.x + 110.0, top + 15.0, 114.0, 13.0), 10, FNT_LABEL, HORIZONTAL_ALIGNMENT_LEFT, XXI_INK_ITEM)
	else:
		var _name: Label = gui_text(unit.name + star, Vector2(LIST_AT.x, top),
			ALIGN_LEFT, INK_VALUE if slot == selected else roster_ink, _rows)
		var _skills: Label = gui_text("%s %d" % [
			label_for(BANK_MISSION, ID_SKILLS), Upgrade.skill_points(unit)],
			Vector2(LIST_AT.x, top + ROW_SECOND_LINE), ALIGN_LEFT, INK_LABEL,
			_rows)
		var _exp: Label = gui_text("%s %d" % [
			label_for(BANK_MISSION, ID_EXP), unit.ep],
			Vector2(LIST_AT.x + ROW_EXP_X, top + ROW_SECOND_LINE), ALIGN_LEFT,
			INK_LABEL, _rows)
	if xxi_read() and slot == selected:
		var _bar: ColorRect = xxi_rect(Rect2(XXI_CHOSEN_BAR.position + Vector2(0.0, top), XXI_CHOSEN_BAR.size),
			XXI_ACCENT, _rows)
	var rule: ColorRect = ColorRect.new()
	rule.color = XXI_PANE_RULE if xxi_read() else INK_DISABLED
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# XXI: the hairline runs on under the dismiss cross, to the pane's inner edge.
	var rule_width: float = XXI_ROSTER_PANE.end.x - 6.0 - LIST_AT.x if xxi_read() else LIST_WIDTH
	place_on_plate(rule, Vector2(LIST_AT.x, top + ROSTER_ROW_HEIGHT - 1.0),
		Vector2(rule_width, 1.0))
	_rows.add_child(rule)
	# `GUI_SetIcon` again, so it lights under the pointer like every other one:
	# `buttons.LIB` 52 is the cross and 53 is the same cross lit.
	var _drop: Button = gui_icon("drop:%d" % slot, DROP_INDEX,
		Vector2(DROP_X, DROP_Y + float(index) * ROSTER_ROW_HEIGHT), _rows)
	if xxi_read():
		place_on_plate(_drop, Vector2(360, top + 5.0), Vector2(20, 20))
		_drop.text = "×"
		_hq_button(_drop, ThemeDB.fallback_font, 13, false)


## Which soldier the Upgrade screen will open on.
func pick(slot: int) -> void:
	selected = slot
	refresh()


## The two arrows, `0x00478630`'s list stepped by one row.
func scrolls() -> bool:
	return host != null and host.state != null \
		and host.state.roster.occupied_slots().size() > LIST_ROWS


## The wheel. This list's arrows already step a row at a time -- `0x00478A20`
## adds and subtracts one -- so the two controls agree here and the wheel is
## simply another way to press them.
func step_rows(rows: int) -> void:
	var previous: int = first_row
	scroll(rows)
	if first_row != previous:
		_play_xxi_effect("ui_scroll_tick")


func scroll(by: int) -> void:
	first_row += by
	refresh()


## Only later slots shift when the roster closes the gap. A dismissed
## selection falls back to the first occupied slot in refresh().
func dismiss_row(slot: int) -> void:
	var keep: bool = xxi_read()
	if keep and (slot < 0 or slot >= Roster.USABLE_SLOTS or host.state.roster.record(slot) == null):
		return
	remember()
	var _paid: int = host.dismiss(slot)
	if not keep or selected == slot:
		selected = Roster.NO_SLOT
	elif selected > slot:
		selected -= 1
	refresh()
	host.upgrade_slot = selected if keep else Roster.NO_SLOT


## Remember the roster before a hire or a dismissal, so *Undo* has something
## to put back.
func remember() -> void:
	if host == null or host.state == null:
		return
	_saved = host.state.roster.records()
	_saved_points = host.state.points(0)
	_saved_selection = selected


## *Undo* -- `Txtmod_b` 134, the same caption the Upgrade screen gives its own
## snapshot restore.
func undo() -> void:
	if host == null or host.state == null or _saved.is_empty():
		return
	host.state.restore_roster(0, _saved, _saved_points)
	_saved = []
	if xxi_read():
		selected = _saved_selection
	refresh()
	if xxi_read():
		host.upgrade_slot = selected
