class_name XxiHudSkin
extends Control

## Sprint 127 (a trial, the XXI path only, OFF by default): the mission screen drawn
## from a trial pack (sprint 117's `trial_pack/`: `layout.json`, `wells.png`,
## `frame.png`, `glass.png`, keys per language and state, soldier portraits and
## thumbs, the TTF faces its `fonts` names) instead of the 1997 plate.
##
## **Presentation only.** Every control stays the [MissionHud]'s own: the column
## and pad [TextureButton]s keep their event or command, their click and hover
## handlers and their `disabled` flag, which [ButtonColumns.refresh] and
## [CommandPad.refresh] set from the host's availability callables -- this only
## moves them onto the pack's rectangles and gives them the pack's faces, the
## `disabled` face being whatever the engine's own test left in `disabled`. The
## hotkeys are [SliceMain]'s and never pass through here. The 3D window is
## [method HudTables.window_for] as before (the camera frames the same field); the
## pack's viewport hole contains it, so no tile the 1997 screen showed is covered.
## The readouts are drawn here from the same `World.unit_view` the [UnitPanel]
## reads, which stays built (hidden) so its texts and counts are unchanged.
##
## `--xxi-hud=DIR` turns it on, with `--hd` (the XXI path) and under the
## ENHANCED preset only ([method MissionHud.set_skin_active]). The XXI
## labels and key artwork always use English.
## Portraits and thumbs are read from disk when the soldier on the panel or the
## squad changes (the pack's files may be replaced while the game runs).

## The pack's stock faces and the unit type that is always Bratt.
const FACES: int = 8
const BRATT_TYPE: int = 23
const ARG: String = "--xxi-hud="
const LANG_ARG: String = "--xxi-hud-lang="
const LANGUAGES: Array[String] = ["en", "pl"]
const BACKDROP: Color = Color(0.055, 0.063, 0.067)
const TEAL: Color = Color(0.408, 0.949, 0.722)
## Round 2 hierarchy: TEAL for the soldier's primary readout (name, AP, HP,
## ammo), SOFT for secondary values, LABEL for the captions. Round 3: captions
## and secondary values larger and brighter (the approved mock's captions
## measure about (147, 214, 179)), the hierarchy carried by size.
const SOFT: Color = Color(0.62, 0.96, 0.80)
const LABEL: Color = Color(0.60, 0.85, 0.72)
const DIM: Color = Color(0.40, 0.58, 0.49)
## Round 3 design sizes (px at 1280): captions, secondary values, their rows.
const LABEL_PX: float = 22.0
const VALUE_PX: float = 24.0
const ROW_STEP: float = 25.0
## The comms-link gauge at the right end of the top band's channel (design px).
const LINK_WIDTH: float = 118.0
## How far (canvas units) an outer command key may pass the canvas edge before a
## size that crops less is taken instead ([method _choose_size]). A key is 43-45 wide.
const KEY_CROP_SLACK: float = 12.0
## The weapon well's caption rows (word keys), which share one value column.
const WEAPON_ROWS: Array[String] = ["heat", "mode", "items"]
## Round 4 weapon well (design px): the picture and the ammo block share the
## band under the name, the out-of-ammo annunciator has its own slot under them,
## then the three rows, slightly tighter than the other wells' rows.
const WEAPON_PIC_TOP: float = 27.0
const WEAPON_PIC_BOTTOM: float = 80.0
const WEAPON_SLOT_TOP: float = 84.0
const WEAPON_SLOT_HEIGHT: float = 17.0
const WEAPON_ROW_Y: Array[float] = [122.0, 144.0, 165.0]
const WEAPON_LABEL_PX: float = 21.0
const WEAPON_VALUE_PX: float = 23.0
## Round 4b: the ammo number's baseline and largest size (design px); it shrinks down to
## AMMO_LEAST_PX so a three-digit magazine stays inside the well at 1280.
const AMMO_BASE_Y: float = 77.0
const AMMO_MAX_PX: float = 46.0
const AMMO_LEAST_PX: float = 14.0
## The "/max" tail is AMMO_TAIL_RATIO of the number's size, within [AMMO_TAIL_LEAST_PX,
## AMMO_TAIL_MOST_PX]. At AMMO_MAX_PX the ratio gives 46 * 0.4 = 18.4, so the upper clamp
## is never reached today; it only guards a larger AMMO_MAX_PX.
const AMMO_TAIL_RATIO: float = 0.4
const AMMO_TAIL_LEAST_PX: float = 12.0
const AMMO_TAIL_MOST_PX: float = 19.0
const ITEM_CELL: float = 18.0
## The key faces drawn while the enemy moves (the keys themselves are hidden).
const STANDBY: Color = Color(0.62, 0.66, 0.64)
const ALARM: Color = Color(1.0, 0.33, 0.25)
const AMBER: Color = Color(1.0, 0.69, 0.25)
const WHITE_TEXT: Color = Color(0.88, 0.95, 0.92)
## The look a key has no `disabled` face for (NEXT PLAYER) wears while unavailable.
const NO_DISABLED_FACE: Color = Color(0.5, 0.5, 0.5)
const INTER_PATH: String = "res://game/overlay/fonts/Inter.woff2"
const SEMIBOLD: float = 600.0
const BOLD: float = 760.0
## pad key name in the pack -> command ([constant HudTables.PAD_COMMANDS]).
const PAD_KEYS: Dictionary = {"pad:defend": 1, "pad:heal": 2, "pad:stimulant": 3,
	"pad:weapon_mode": 5, "pad:rest": 7, "pad:use": 8}
const WORDS: Dictionary = {
	"en": {"turn": "TURN", "enemy": "ENEMY", "rank": "RANK", "xp": "XP", "trn": "TRN",
		"tier": "TIER", "ap": "AP", "hp": "HP", "front": "FRONT", "rear": "REAR",
		"absorb": "ABSORB", "ammo": "AMMO", "heat": "HEAT", "mode": "MODE",
		"items": "ITEMS", "squad": "SQUAD", "radar": "RADAR", "enemy_turn": "ENEMY TURN",
		"enemy_1": "ENEMY", "enemy_2": "TURN", "activity": "ENEMY ACTIVITY",
		"standby": "STANDBY", "no_ammo": "OUT OF AMMO", "mission": "MISSION",
		"contacts": "CONTACTS", "squad_ap": "SQUAD AP", "link": "LINK"},
}
## The radar's compass marks in [constant HudTables.RADAR_COMPASS_SPRITES] order.
const COMPASS_LETTERS: Array[String] = ["N", "S", "W", "E"]
## 1997 radar units (its clip is 90 x 66 round its centre) the scope's radius covers.
const RADAR_REACH: float = 40.0
const SQUAD_ROWS: int = 6
## The HP number's size (design px): drawn and measured at the same size.
const HP_PX: float = 44.0
const HP_PIPS: int = 10
## The pack's readout wells; the first five are required ([method _check_pack]).
const READOUT_WELLS: Array[String] = ["unit_name", "ap_hp", "weapon", "squad", "radar", "turn", "hint"]

var _dir: String = ""
var _lang: String = "en"
var _layout: Dictionary = {}
var _art: Art = null
var _strings: Localization = null
var _columns: ButtonColumns = null
var _pad: CommandPad = null
var _panel: UnitPanel = null
var _radar: Radar = null
var _active: bool = false
## The pack size in use, its pixels per canvas unit and the canvas x offset.
var _size_key: String = ""
var _size: Dictionary = {}
var _k: float = 2.0
var _u: float = 1.0
var _dx: float = 0.0
var _canvas: Vector2 = Vector2.ZERO
var _keys: Dictionary = {}
## Column events already warned about (no key face in the pack), once each.
var _warned_keys: Dictionary = {}
var _under: Control = null
var _backdrop: Array[ColorRect] = []
## Unseen click stops over the side frames, left and right of the pack's viewport.
var _shields: Array[Control] = []
var _wells: TextureRect = null
var _portrait: TextureRect = null
var _frame: TextureRect = null
var _glass: TextureRect = null
var _zones: Array[Control] = []
var _tips: Array[Control] = []
var _regular: Font = null
var _bold: Font = null
var _stencil: Font = null
## What the readouts show, set by [method refresh].
var _view: Dictionary = {}
var _hp_max: int = 0
var _weapons: WeaponTable = null
var _types: UnitTypeTable = null
var _status: String = ""
var _status_id: int = 0
var _squad: Array[Dictionary] = []
## Every living own soldier and their AP left (the squad well shows at most SQUAD_ROWS).
var _squad_count: int = 0
var _squad_ap: int = 0
var _thumbs: Dictionary = {}
var _thumb_keys: String = ""
var _portrait_key: String = ""
## Faces for soldiers the pack has no own portrait of (keys `s1`..`s8`): who has which
## in this mission (kept while a soldier is away, so nobody changes face), the thumbs'
## face by slot and the face of the soldier on the panel.
var _faces: Dictionary = {}
var _face_of_slot: Dictionary = {}
var _view_face: String = ""
var _faces_mission: String = ""
var _mission: String = ""
var _lamp: int = -1
var _watched: bool = false
var _warned_hole: bool = false
## Round 2: the 1997 progress bar, turn label and radar sprites are kept (their
## state is what [method MissionHud.view] reads) but made transparent while the
## skin is on; the skin draws them in its own style from the same numbers.
var _progress: TurnProgress = null
var _turn_label: Label = null
var _hint_label: Label = null
## The tint of the caption the ticker draws (alpha 0 = the plain look). Set by [method MissionHud._show_hint] from the
## standing line's own tint; presentation only.
var caption_tint: Color = Color(0.0, 0.0, 0.0, 0.0):
	set(value):
		if value != caption_tint:
			caption_tint = value
			queue_redraw()


## Put the plain caption colour back on the hint label after a tint came off.
func restyle_hint(hint: Label) -> void:
	hint.add_theme_color_override("font_color", WHITE_TEXT)
var _turn_no: int = 0
var _turn_par: int = 0
## The last refresh that came before the first layout (world, selected, magnifier, watched, record).
var _replay: Array = []


## The pack folder `--xxi-hud=` names, or "".
static func dir_from_args(args: PackedStringArray) -> String:
	var out: String = ""
	for arg: String in args:
		if arg.begins_with(ARG):
			out = arg.substr(ARG.length())
	return out


## Parse legacy arguments for compatibility. They no longer select the skin language.
static func lang_from_args(args: PackedStringArray) -> String:
	var out: String = ""
	for arg: String in args:
		if arg.begins_with(LANG_ARG):
			out = arg.substr(LANG_ARG.length()).to_lower()
	return out if LANGUAGES.has(out) else ""


## The skin `--xxi-hud=` asks for, or null: none named, no `--hd` (the 1997 path
## and the plain remake never see it) or a pack that cannot be read.
static func from_args(args: PackedStringArray, hd_dir: String,
		_language: String) -> XxiHudSkin:
	var dir: String = dir_from_args(args)
	if dir.is_empty():
		return null
	if hd_dir.is_empty():
		push_warning("xxi: --xxi-hud needs --hd; ignored")
		return null
	var lang: String = "en"
	var skin: XxiHudSkin = XxiHudSkin.new()
	var error: String = skin._open(dir, lang)
	if not error.is_empty():
		push_warning("xxi: --xxi-hud=%s: %s; ignored" % [dir, error])
		skin.free()
		return null
	print("xxi: --xxi-hud: the trial mission screen from %s (%s)" % [dir, lang])
	return skin


func _open(dir: String, lang: String) -> String:
	var text: String = FileAccess.get_file_as_string(dir.path_join("layout.json"))
	if text.is_empty():
		return "no layout.json"
	return _use_layout(JSON.parse_string(text), dir, lang)


## The pack's parsed `layout.json`, checked ([method _check_pack]); "" when it
## is taken, else why not (the tests hand a layout in without a file).
func _use_layout(parsed: Variant, dir: String, _lang_request: String) -> String:
	_dir = dir
	_lang = "en"
	var problem: String = _check_pack(parsed)
	if not problem.is_empty():
		return problem
	_layout = DictRead.as_dict(parsed)
	return ""


## Every field the skin reads later, typed, so the reads after this can trust the
## pack: a malformed pack is refused whole ("ignored"), never half drawn.
static func _check_pack(parsed: Variant) -> String:
	if not parsed is Dictionary:
		return "layout.json is not a JSON object"
	var layout: Dictionary = parsed
	if layout.has("fonts"):
		if not _strings_only(layout["fonts"]):
			return "fonts is not a map of file names"
	var sizes: Dictionary = _dict(layout.get("sizes", null))
	if sizes.is_empty():
		return "layout.json has no sizes"
	for key: Variant in sizes:
		if not sizes[key] is Dictionary:
			return "size %s is not an object" % str(key)
		var entry: Dictionary = _dict(sizes[key])
		if not _numbers(entry.get("size", null), 2):
			return "size %s has no [w, h]" % str(key)
		if not _positive(entry["size"], 2):
			return "size %s: [w, h] must be positive" % str(key)
		if not _area(entry.get("viewport", null)):
			return "size %s has no viewport rectangle" % str(key)
		if entry.has("frame_outer") and not _area(entry["frame_outer"]):
			return "size %s: frame_outer is not a rectangle" % str(key)
		if entry.has("u") and (not _number(entry["u"]) or DictRead.as_float(entry["u"]) <= 0.0):
			return "size %s: u is not a positive number" % str(key)
		for field: String in ["portrait_px", "thumb_px"]:
			if entry.has(field) and not _positive(entry[field], 2):
				return "size %s: %s is not a positive [w, h]" % [str(key), field]
		var keys: Dictionary = _dict(entry.get("keys", null))
		if keys.is_empty():
			return "size %s has no keys" % str(key)
		for name_in_pack: Variant in keys:
			var face: Dictionary = _dict(keys[name_in_pack])
			if not _numbers(face.get("rect", null), 4):
				return "size %s key %s has no rectangle" % [str(key), str(name_in_pack)]
			if face.has("files") and not _strings_only(face["files"]):
				return "size %s key %s: files is not a map of file names" % [str(key), str(name_in_pack)]
		if not entry.get("readouts", null) is Dictionary:
			return "size %s has no readouts" % str(key)
		var readouts: Dictionary = _dict(entry["readouts"])
		for well: String in READOUT_WELLS:
			var required: bool = well in ["unit_name", "ap_hp", "weapon", "squad", "radar"]
			if not readouts.has(well) and not required:
				continue
			if not _numbers(_dict(readouts.get(well, null)).get("rect", null), 4):
				return "size %s readout %s has no rectangle" % [str(key), well]
		var radar: Dictionary = _dict(readouts["radar"])
		if radar.has("scope") and not _numbers(radar["scope"], 3):
			return "size %s: radar scope is not [x, y, r]" % str(key)
		for field: String in ["portrait", "lamp", "soldiers"]:
			if entry.has(field) and not entry[field] is Dictionary:
				return "size %s: %s is not an object" % [str(key), field]
		if entry.has("portrait") and not _numbers(_dict(entry["portrait"]).get("rect", null), 4):
			return "size %s: portrait has no rectangle" % str(key)
		if entry.has("lamp"):
			var lamp: Dictionary = _dict(entry["lamp"])
			if not _numbers(lamp.get("centre", null), 2) or not _number(lamp.get("r", null)) \
					or DictRead.as_float(lamp["r"]) <= 0.0 \
					or (lamp.has("label_rect") and not _numbers(lamp["label_rect"], 4)):
				return "size %s: lamp needs centre [x, y], r and an optional label_rect" % str(key)
		if entry.has("soldiers"):
			var soldiers: Dictionary = _dict(entry["soldiers"])
			for who: Variant in soldiers:
				if not _strings_only(soldiers[who]):
					return "size %s soldier %s is not a map of file names" % [str(key), str(who)]
	return ""


static func _number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT]


## *count* numbers, the first *count* of them above 0.
static func _positive(value: Variant, count: int) -> bool:
	if not _numbers(value, count):
		return false
	var items: Array = value
	for i: int in range(count):
		if DictRead.as_float(items[i]) <= 0.0:
			return false
	return true


## [x0, y0, x1, y1] with x1 > x0 and y1 > y0.
static func _area(value: Variant) -> bool:
	if not _numbers(value, 4):
		return false
	var a: Array = value
	return DictRead.as_float(a[2]) > DictRead.as_float(a[0]) \
		and DictRead.as_float(a[3]) > DictRead.as_float(a[1])


## *value* when it is a Dictionary, else an empty one (no unsafe cast).
static func _dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


static func _numbers(value: Variant, count: int) -> bool:
	if not value is Array:
		return false
	var items: Array = value
	if items.size() < count:
		return false
	for item: Variant in items:
		if not _number(item):
			return false
	return true


static func _strings_only(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	var map: Dictionary = value
	for item: Variant in map.values():
		if typeof(item) != TYPE_STRING:
			return false
	return true


## Hooked into the interface by [method MissionHud.use_skin]: the three picture
## layers go into *root* between the interface's own pieces -- wells and the
## portrait over the (hidden) plate, the frame over the keys, the glass over the
## readouts and the radar -- and this control, the readouts, after the panel.
func attach(root: Control, plate: Control, columns: ButtonColumns, pad: CommandPad,
		panel: UnitPanel, radar: Radar, progress: Control, art: Art,
		strings: Localization) -> void:
	_columns = columns
	_pad = pad
	_panel = panel
	_radar = radar
	_art = art
	_strings = strings
	name = "XxiHudReadouts"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_under = Control.new()
	_under.name = "XxiHudUnder"
	_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_under.set_anchors_preset(Control.PRESET_FULL_RECT)
	for i: int in range(4):
		var fill: ColorRect = ColorRect.new()
		fill.color = BACKDROP
		# Stops the click, as the 1997 plate does: behind the band lies map the player cannot see.
		fill.mouse_filter = Control.MOUSE_FILTER_STOP
		_under.add_child(fill)
		_backdrop.append(fill)
	# Under the keys (they come later in *root*), so only a click that missed one stops here.
	for side: String in ["XxiShieldLeft", "XxiShieldRight"]:
		var shield: Control = Control.new()
		shield.name = side
		shield.mouse_filter = Control.MOUSE_FILTER_STOP
		_under.add_child(shield)
		_shields.append(shield)
	_wells = _layer("XxiHudWells")
	_under.add_child(_wells)
	_portrait = _layer("XxiHudPortrait")
	_under.add_child(_portrait)
	_frame = _layer("XxiHudFrame")
	_glass = _layer("XxiHudGlass")
	root.add_child(_under)
	root.move_child(_under, plate.get_index() + 1)
	root.add_child(_frame)
	root.move_child(_frame, pad.get_index() + 1)
	root.add_child(self)
	root.move_child(self, panel.get_index() + 1)
	root.add_child(_glass)
	root.move_child(_glass, progress.get_index() + 1)
	for step: int in [Deployment.PREV, Deployment.NEXT]:
		var zone: Control = Control.new()
		zone.name = "XxiCyclePrev" if step == Deployment.PREV else "XxiCycleNext"
		zone.mouse_filter = Control.MOUSE_FILTER_STOP
		zone.visible = false
		zone.gui_input.connect(_on_zone_input.bind(step))
		add_child(zone)
		_zones.append(zone)
	# After each widget's own layout, so the pack's rectangles are the last word.
	columns.resized.connect(_relayout)
	pad.resized.connect(_relayout)
	radar.resized.connect(_relayout)
	_progress = progress as TurnProgress
	# One display family for every drawn label and value (the pack's `fonts`);
	# Inter only when the pack names none or a file cannot be read.
	_regular = _pack_font("regular", _inter(SEMIBOLD))
	_bold = _pack_font("bold", _inter(BOLD))
	_stencil = _pack_font("stencil", _bold)
	_set_layers_visible(false)


func _pack_font(style: String, fallback: Font) -> Font:
	var rel: String = DictRead.as_string(DictRead.as_dict(_layout.get("fonts", {})).get(style, ""))
	if rel.is_empty():
		return fallback
	var path: String = _dir.path_join(rel)
	var file: FontFile = FontFile.new()
	# load_dynamic_font may accept bytes that are no font: a face without "A" is refused.
	if not FileAccess.file_exists(path) or file.load_dynamic_font(path) != OK or not file.has_char(0x41):
		push_warning("xxi: --xxi-hud: font %s cannot be read" % path)
		return fallback
	var spare: Array[Font] = [fallback]
	file.fallbacks = spare
	return file


static func _layer(label: String) -> TextureRect:
	var out: TextureRect = TextureRect.new()
	out.name = label
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_SCALE
	out.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return out


static func _inter(weight: float) -> Font:
	var file: FontFile = null
	if ResourceLoader.exists(INTER_PATH):
		file = load(INTER_PATH) as FontFile
	if file == null:
		return ThemeDB.fallback_font
	var face: FontVariation = FontVariation.new()
	face.base_font = file
	var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	face.variation_opentype = {tag: weight}
	return face


func is_active() -> bool:
	return _active


## On under ENHANCED, off otherwise. Off puts the 1997 plate back: the widgets'
## own [method ButtonColumns.layout] / [method CommandPad.layout] and the radar's
## plain transform; their faces come back with the next refresh.
func set_active(on: bool) -> void:
	if on == _active:
		return
	_active = on
	_set_layers_visible(on)
	_set_replaced_visible(not on)
	if on:
		return
	for button: TextureButton in _all_buttons():
		button.visible = true
		button.stretch_mode = TextureButton.STRETCH_KEEP
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.self_modulate = Color.WHITE
	_columns.layout()
	_pad.layout()
	_radar.scale = Vector2.ONE
	_radar.position = Vector2.ZERO
	_clear_tips()
	for zone: Control in _zones:
		zone.visible = false


func _set_layers_visible(on: bool) -> void:
	visible = on
	_under.visible = on
	_frame.visible = on
	_glass.visible = on


## The 1997 widgets the skin redraws in its own style: transparent (never hidden,
## never moved off their state) while it is on, back to normal when it is off.
## Modulate is presentation only: input, `visible` and every count stay theirs.
func _set_replaced_visible(on: bool) -> void:
	var a: float = 1.0 if on else 0.0
	if _progress != null:
		_progress.modulate.a = a
	if _radar != null:
		_radar.modulate.a = a
	if _turn_label != null:
		_turn_label.self_modulate.a = a
	if _hint_label != null:
		# fxfix: its caption is drawn by the skin's own ticker while it is on (the label sits under the frame).
		_hint_label.self_modulate.a = a
	if _hint_label != null and on:
		_hint_label.clip_text = false


func _all_buttons() -> Array[TextureButton]:
	var out: Array[TextureButton] = []
	for column: int in range(HudTables.COLUMN_X.size()):
		for row: int in range(HudTables.COLUMN_ROWS):
			var button: TextureButton = _columns.button_at(column, row)
			if button != null:
				out.append(button)
	for number: int in PAD_KEYS.values():
		var button: TextureButton = _pad.socket_button(number)
		if button != null:
			out.append(button)
	return out


# --- layout -------------------------------------------------------------------

func _relayout() -> void:
	if _active and _canvas != Vector2.ZERO:
		layout(_canvas, null, null)


## Put every piece on the pack's rectangles for *canvas* (the interface's own
## units), and the turn and hint labels on the top band.
func layout(canvas: Vector2, turn: Label, hint: Label) -> void:
	if not _active or canvas.x <= 0.0 or canvas.y <= 0.0:
		return
	var canvas_changed: bool = canvas != _canvas
	_canvas = canvas
	_choose_size(canvas)
	if _size.is_empty():
		return
	var full: Rect2 = Rect2(Vector2(_dx, 0.0), _px_size() / _k)
	for item: TextureRect in [_wells, _frame, _glass]:
		item.position = full.position
		item.size = full.size
	var hole: Rect2 = _rect(_size.get("viewport", []))
	if not hole.grow(0.5).encloses(HudTables.window_for(canvas)) and not _warned_hole:
		_warned_hole = true
		push_warning("xxi: --xxi-hud: pack size %s's viewport %s does not contain the 3D window %s at canvas %s"
			% [_size_key, hole, HudTables.window_for(canvas), canvas])
	# Keep the opaque bands outside the playable window, including on later resizes.
	if not hole.grow(0.5).encloses(HudTables.window_for(canvas)):
		hole = hole.merge(HudTables.window_for(canvas)).intersection(Rect2(Vector2.ZERO, canvas))
	var bands: Array[Rect2] = [
		Rect2(0.0, 0.0, canvas.x, hole.position.y),
		Rect2(0.0, hole.end.y, canvas.x, canvas.y - hole.end.y),
		Rect2(0.0, hole.position.y, hole.position.x, hole.size.y),
		Rect2(hole.end.x, hole.position.y, canvas.x - hole.end.x, hole.size.y)]
	for i: int in range(_backdrop.size()):
		_backdrop[i].position = bands[i].position
		_backdrop[i].size = bands[i].size
	# A size narrower than the window (16:10 takes the 4:3 one) draws its side frames
	# over the 3D view: a click there must not pick the map the frame hides.
	var view: Rect2 = _rect(_size.get("viewport", []))
	# Only as far as the pack's picture goes: past it, on wide canvases, the map shows.
	var left: float = maxf(full.position.x, 0.0)
	var right: float = minf(full.end.x, canvas.x)
	var sides: Array[Rect2] = [Rect2(left, 0.0, maxf(view.position.x - left, 0.0), canvas.y),
		Rect2(view.end.x, 0.0, maxf(right - view.end.x, 0.0), canvas.y)]
	for i: int in range(_shields.size()):
		_shields[i].position = sides[i].position
		_shields[i].size = sides[i].size
	var keys: Dictionary = DictRead.as_dict(_size.get("keys", {}))
	for column: int in range(HudTables.COLUMN_X.size()):
		for row: int in range(HudTables.COLUMN_ROWS):
			var button: TextureButton = _columns.button_at(column, row)
			var key: String = _key_for(HudTables.column_event(column, row))
			if button == null or key.is_empty():
				continue
			_place(button, _rect(DictRead.as_dict(keys[key]).get("rect", [])))
	for key: String in PAD_KEYS:
		var button: TextureButton = _pad.socket_button(DictRead.as_int(PAD_KEYS[key]))
		var name_in_pack: String = _pad_key_name(key)
		if button != null and keys.has(name_in_pack):
			_place(button, _rect(DictRead.as_dict(keys[name_in_pack]).get("rect", [])))
	_place_radar()
	_place_portrait()
	# Refresh may have placed the hints using the previous pack's geometry.
	if canvas_changed and _replay.is_empty():
		_rebuild_tips()
	var zones: Array[Rect2] = Deployment.band_rects(canvas)
	for i: int in range(_zones.size()):
		_zones[i].position = zones[i].position
		_zones[i].size = zones[i].size
	if turn != null:
		# The turn is drawn in the header's TURN well ([method _draw_top]); the
		# label keeps its text and visibility for [method MissionHud.view].
		_turn_label = turn
		turn.self_modulate.a = 0.0
	if hint != null:
		_hint_label = hint
		_style_label(hint, _regular, 19.0)
		hint.add_theme_color_override("font_color", WHITE_TEXT)
		var channel: Rect2 = _readout("hint")
		if channel.size == Vector2.ZERO:
			hint.position = _pt(Vector2((hole.position.x - _dx) * _k / _u + 8.0, 12.0))
		else:
			# The ticker draws this caption; the label would print a second copy over it.
			hint.self_modulate.a = 0.0
			hint.clip_text = true
			# Clear of the link gauge at the channel's right end ([method _draw_ticker]).
			hint.size = Vector2(channel.size.x - _len(36.0 + LINK_WIDTH), hint.size.y)
			hint.position = Vector2(channel.position.x + _len(12.0),
				channel.get_center().y - hint.size.y * 0.5)
	queue_redraw()
	_replay_refresh()


func _replay_refresh() -> void:
	if _replay.is_empty():
		return
	var args: Array = _replay
	_replay = []
	var world: World = args[0]
	var selected: int = args[1]
	var magnifier: bool = args[2]
	var watched: bool = args[3]
	var record: UnitState = args[4]
	refresh(world, selected, magnifier, watched, record)


func _style_label(label: Label, font: Font, px: float) -> void:
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", _fs(px))
	label.size = label.get_minimum_size()


static func _place(button: TextureButton, rect: Rect2) -> void:
	button.position = rect.position
	button.size = rect.size


func _place_radar() -> void:
	var well: Rect2 = _readout("radar")
	if well.size == Vector2.ZERO:
		return
	var scope: Array = DictRead.as_array(DictRead.as_dict(DictRead.as_dict(
		_size.get("readouts", {})).get("radar", {})).get("scope", []))
	if scope.size() >= 3:
		# The 1997 radar's centre on the scope's centre; its clip's height spans
		# 0.8 of the scope (the sprites are transparent, its click zone stays).
		var centre: Vector2 = PlateLayout.anchored(Vector2(HudTables.RADAR_CENTRE),
			_radar.size, "bottom_right")
		var at: Vector2 = Vector2(DictRead.as_float(scope[0]), DictRead.as_float(scope[1])) / _k \
			+ Vector2(_dx, 0.0)
		var k: float = DictRead.as_float(scope[2]) / _k / RADAR_REACH
		_radar.scale = Vector2(k, k)
		_radar.position = at - centre * k
		return
	var inner: Rect2 = Rect2(well.position + Vector2(well.size.x * 0.06, _len(24.0)),
		Vector2(well.size.x * 0.88, well.size.y - _len(44.0)))
	var clip: Rect2 = Rect2(PlateLayout.anchored(Vector2(HudTables.RADAR_CLIP.position),
		_radar.size, "bottom_right"), Vector2(HudTables.RADAR_CLIP.size))
	var s: float = minf(inner.size.x / clip.size.x, inner.size.y / clip.size.y)
	_radar.scale = Vector2(s, s)
	_radar.position = inner.get_center() - clip.get_center() * s


func _choose_size(canvas: Vector2) -> void:
	var sizes: Dictionary = DictRead.as_dict(_layout.get("sizes", {}))
	var aspect: float = canvas.x / canvas.y
	var best: String = ""
	var best_gap: float = INF
	var best_over: float = INF
	for key: String in sizes:
		var px: Array = DictRead.as_array(DictRead.as_dict(sizes[key]).get("size", []))
		if px.size() < 2:
			continue
		var gap: float = absf(DictRead.as_float(px[0]) / DictRead.as_float(px[1]) - aspect)
		# The nearest aspect, unless it would put command keys off the canvas
		# (16:10 took the 16:9 size and lost both outer columns).
		var over: float = maxf(_key_overhang(DictRead.as_dict(sizes[key]), canvas) - KEY_CROP_SLACK, 0.0)
		if over < best_over or (over == best_over and gap < best_gap):
			best_over = over
			best_gap = gap
			best = key
	if best.is_empty():
		_size = {}
		return
	if best != _size_key:
		_size_key = best
		_size = DictRead.as_dict(sizes[best])
		_load_size()
	_u = DictRead.as_float(_size.get("u", 1.0))
	_k = _px_size().y / canvas.y
	_dx = (canvas.x - _px_size().x / _k) * 0.5


## How far (canvas units) *size*'s outermost key passes the left or right edge of
## *canvas*, placed as [method _choose_size] places it; 0 when every key is on it.
static func _key_overhang(size_entry: Dictionary, canvas: Vector2) -> float:
	var px: Array = DictRead.as_array(size_entry.get("size", []))
	var k: float = DictRead.as_float(px[1]) / canvas.y
	var dx: float = (canvas.x - DictRead.as_float(px[0]) / k) * 0.5
	var out: float = 0.0
	var keys: Dictionary = DictRead.as_dict(size_entry.get("keys", {}))
	for key: String in keys:
		var a: Array = DictRead.as_array(DictRead.as_dict(keys[key]).get("rect", []))
		if a.size() < 4:
			continue
		out = maxf(out, maxf(-(DictRead.as_float(a[0]) / k + dx), DictRead.as_float(a[2]) / k + dx - canvas.x))
	return out


func _px_size() -> Vector2:
	var px: Array = DictRead.as_array(_size.get("size", []))
	if px.size() < 2:
		return Vector2(640.0, 480.0)
	return Vector2(DictRead.as_float(px[0]), DictRead.as_float(px[1]))


func _load_size() -> void:
	_wells.texture = _texture(_size_key.path_join("wells.png"))
	_frame.texture = _texture(_size_key.path_join("frame.png"))
	_glass.texture = _texture(_size_key.path_join("glass.png"))
	_keys.clear()
	var keys: Dictionary = DictRead.as_dict(_size.get("keys", {}))
	for key: String in keys:
		var files: Dictionary = DictRead.as_dict(DictRead.as_dict(keys[key]).get("files", {}))
		var faces: Dictionary = {}
		for state: String in files:
			var rel: String = DictRead.as_string(files[state]).replace("<lang>", _lang)
			var face: Texture2D = _texture(rel)
			if face != null:
				faces[state] = face
		_keys[key] = faces
	_portrait_key = ""
	_thumb_keys = ""


func _texture(rel: String) -> Texture2D:
	var path: String = _dir.path_join(rel)
	if not FileAccess.file_exists(path):
		push_warning("xxi: --xxi-hud: %s is missing" % path)
		return null
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


## The pack's key for a column event: the one whose `event` is that number.
func _key_for(number: int) -> String:
	if number == 0:
		return ""
	var keys: Dictionary = DictRead.as_dict(_size.get("keys", {}))
	for key: String in keys:
		var event_id: Variant = DictRead.as_dict(keys[key]).get("event", null)
		if typeof(event_id) in [TYPE_INT, TYPE_FLOAT] and DictRead.as_int(event_id) == number:
			return key
	return ""


## The pack's key whose `event` is the pad name *pad_event*.
func _pad_key_name(pad_event: String) -> String:
	var keys: Dictionary = DictRead.as_dict(_size.get("keys", {}))
	for key: String in keys:
		var event_id: Variant = DictRead.as_dict(keys[key]).get("event", null)
		if typeof(event_id) == TYPE_STRING and DictRead.as_string(event_id) == pad_event:
			return key
	return ""


## [x0, y0, x1, y1] in the pack's pixels -> canvas units.
func _rect(value: Variant) -> Rect2:
	var a: Array = DictRead.as_array(value)
	if a.size() < 4:
		return Rect2()
	var p: Vector2 = Vector2(DictRead.as_float(a[0]), DictRead.as_float(a[1]))
	var q: Vector2 = Vector2(DictRead.as_float(a[2]), DictRead.as_float(a[3]))
	return Rect2(p / _k + Vector2(_dx, 0.0), (q - p) / _k)


## A point given in the 1280x960 design's pixels (scaled by the size's `u`).
func _pt(design: Vector2) -> Vector2:
	return design * _u / _k + Vector2(_dx, 0.0)


func _len(design: float) -> float:
	return design * _u / _k


func _fs(design_px: float) -> int:
	return maxi(1, roundi(design_px * _u / _k))


func _readout(key: String) -> Rect2:
	var readouts: Dictionary = DictRead.as_dict(_size.get("readouts", {}))
	return _rect(DictRead.as_dict(readouts.get(key, {})).get("rect", []))


# --- refresh ------------------------------------------------------------------

## After the widgets' own refresh: the pack's faces on the buttons (bound to the
## `disabled` flag the engine's test set), and the readouts from the world.
func refresh(world: World, selected: int, magnifier: bool, watched: bool,
		record: UnitState) -> void:
	if _active and _size.is_empty():
		_replay = [world, selected, magnifier, watched, record]
		return
	if not _active or _size.is_empty():
		return
	_replay = []
	_watched = watched
	_dress_buttons(magnifier)
	_view = {}
	_hp_max = 0
	_squad.clear()
	_squad_count = 0
	_squad_ap = 0
	_weapons = null
	_types = null
	_lamp = _radar.lamp_element
	_mission = ""
	_turn_no = 0
	_turn_par = 0
	if world != null:
		_turn_no = world.turn.turn
		_turn_par = world.turn.turn_control
		_weapons = world.weapons()
		_types = world.unit_types()
		if world.resource != null:
			_mission = world.resource.mission
		var deploying: bool = record != null and not watched
		if deploying and record.is_placed():
			_view = record.view()
			_hp_max = Interact.max_hit_points(world.unit_types(), record)
		elif not watched and selected >= 0 and world.has_unit(selected):
			_view = world.unit_view(selected)
			_hp_max = world.max_hit_points(selected)
		# The squad well stays lit while the enemy moves (own soldiers' HP only).
		_collect_squad(world, -1 if watched else selected)
		_assign_faces(world)
		for zone: Control in _zones:
			zone.visible = deploying
	_status = _status_line()
	_place_portrait()
	_load_thumbs()
	_rebuild_tips()
	queue_redraw()


func _dress_buttons(magnifier: bool) -> void:
	for column: int in range(HudTables.COLUMN_X.size()):
		for row: int in range(HudTables.COLUMN_ROWS):
			var button: TextureButton = _columns.button_at(column, row)
			if button == null:
				continue
			var number: int = HudTables.column_event(column, row)
			var key: String = _key_for(number)
			if key.is_empty() or not _dict(_keys.get(key, {})).has("normal"):
				button.self_modulate = Color.WHITE
				# A key the pack does not draw: a disabled one goes (nothing to reach), an
				# available one keeps its 1997 face so the mouse can still reach it.
				if not button.disabled:
					if not _warned_keys.has(number):
						_warned_keys[number] = true
						push_warning("xxi: --xxi-hud: no key face for column event %d" % number)
					button.visible = true
				else:
					button.visible = false
				continue
			button.visible = true
			var lit: bool = ButtonColumns.lit_element(number, 0, not button.disabled,
				magnifier) != 0
			_dress(button, DictRead.as_dict(_keys[key]), lit)
	for pad_event: String in PAD_KEYS:
		var button: TextureButton = _pad.socket_button(DictRead.as_int(PAD_KEYS[pad_event]))
		var key: String = _pad_key_name(pad_event)
		if button == null:
			continue
		if not _dict(_keys.get(key, {})).has("normal"):
			button.self_modulate = Color.WHITE
			continue
		_dress(button, DictRead.as_dict(_keys[key]), false)


## *lit*: event 13's mode is on -- the remake shows it on the face
## ([method ButtonColumns.lit_element]); the trial uses the pressed face.
static func _dress(button: TextureButton, faces: Dictionary, lit: bool) -> void:
	var normal: Texture2D = faces.get("normal", null)
	var pressed: Texture2D = faces.get("pressed", normal)
	var off: Texture2D = faces.get("disabled", null)
	button.texture_normal = pressed if lit else normal
	button.texture_hover = pressed if lit else normal
	button.texture_pressed = pressed
	button.texture_disabled = off if off != null else normal
	button.self_modulate = NO_DISABLED_FACE if button.disabled and off == null else Color.WHITE
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_SCALE
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _collect_squad(world: World, selected: int) -> void:
	for slot: int in world.unit_slots():
		var view: Dictionary = world.unit_view(slot)
		if view.is_empty() or DictRead.as_int(view["player"]) != MissionHud.PLAYER_HUMAN:
			continue
		if DictRead.as_int(view["hp"]) <= 0 or not DictRead.as_bool(view.get("placed", true)):
			continue
		var mp: int = DictRead.as_int(view.get("mp", 0))
		# The top band counts every soldier; the well shows the first SQUAD_ROWS.
		_squad_count += 1
		_squad_ap += mp
		if _squad.size() < SQUAD_ROWS:
			_squad.append({"slot": slot, "hp": DictRead.as_int(view["hp"]),
				"hp_max": maxi(1, world.max_hit_points(slot)), "selected": slot == selected,
				"mp": mp, "mp_full": _ap_full(view, mp)})


## The 1997 panel's status word after the name ([UnitPanel]'s `_status_text`).
func _status_line() -> String:
	_status_id = 0
	if _view.is_empty() or _weapons == null or _strings == null:
		return ""
	var id: int = 0
	var fp: int = DictRead.as_int(_view["fp"])
	var ammo: int = DictRead.as_int(_view["ammo"])
	var weapon: int = DictRead.as_int(_view["weapon"])
	var limit: int = UnitPanel._heat_limit(_view, _weapons)
	if fp == 0:
		id = HudTables.TEXT_PANIC
	elif fp == 1:
		id = HudTables.TEXT_LIGHT_PANIC
	elif limit != Refresh.HEAT_NONE and DictRead.as_int(_view["heat"]) >= limit \
			and ammo != 0 and _weapons.heat(weapon) != Refresh.HEAT_NONE:
		id = HudTables.TEXT_HOT
	elif ammo == 0:
		id = HudTables.TEXT_NO_AMMO
	_status_id = id
	return "" if id == 0 else _strings.shipped(HudTables.BANK_INTERFACE, id)


func _soldier_key(slot: int) -> String:
	var digits: String = _mission.get_slice("_", _mission.get_slice_count("_") - 1)
	return "q%s_%d" % [digits, slot]


func _soldier_file(slot: int, what: String, face: String = "") -> String:
	var soldiers: Dictionary = DictRead.as_dict(_size.get("soldiers", {}))
	var key: String = _soldier_key(slot)
	if not soldiers.has(key):
		key = face if not face.is_empty() else DictRead.as_string(_face_of_slot.get(slot, ""))
	return DictRead.as_string(DictRead.as_dict(soldiers.get(key, {})).get(what, ""))


## Bratt always wears the first face. Everyone else starts at a face picked from the
## name and moves to the next free one, so seven others never share; past seven they do.
static func face_for(name: String, type_id: int, taken: Array) -> String:
	if type_id == BRATT_TYPE:
		return "s1"
	var first: int = posmod(name.hash(), FACES - 1)
	for step: int in FACES - 1:
		var face: String = "s%d" % (2 + (first + step) % (FACES - 1))
		if not taken.has(face):
			return face
	return "s%d" % (2 + first)


func _face(view: Dictionary, twin: int) -> String:
	var who: String = DictRead.as_string(view.get("name", ""))
	if twin >= 0:
		who = "%s#%d" % [who, twin]
	if not _faces.has(who):
		_faces[who] = face_for(who, DictRead.as_int(view.get("type_id", -1)), _faces.values())
	return _faces[who]


func _assign_faces(world: World) -> void:
	if _faces_mission != _mission:
		_faces_mission = _mission
		_faces.clear()
	_face_of_slot.clear()
	var seen: Dictionary = {}
	for slot: int in world.unit_slots():
		var view: Dictionary = world.unit_view(slot)
		if view.is_empty() or DictRead.as_int(view["player"]) != MissionHud.PLAYER_HUMAN:
			continue
		# A name worn by two soldiers is told apart by slot.
		var who: String = DictRead.as_string(view.get("name", ""))
		_face_of_slot[slot] = _face(view, slot if seen.has(who) else -1)
		seen[who] = true
	_view_face = "" if _view.is_empty() else _face(_view, -1)
	var shown: int = DictRead.as_int(_view.get("slot", -1)) if not _view.is_empty() else -1
	# In battle the panel shows the unit of that slot; a deploying record does not.
	if _face_of_slot.has(shown) and DictRead.as_string(world.unit_view(shown).get("name", "")) \
			== DictRead.as_string(_view.get("name", "")):
		_view_face = _face_of_slot[shown]


## The portrait of the soldier on the panel, read from disk when it changes.
func _place_portrait() -> void:
	if _portrait == null:
		return
	var slot: int = DictRead.as_int(_view.get("slot", -1)) if not _view.is_empty() else -1
	var rel: String = _soldier_file(slot, "portrait", _view_face) if slot >= 0 else ""
	if rel != _portrait_key:
		_portrait_key = rel
		_portrait.texture = null if rel.is_empty() else _texture(rel)
	var at: Rect2 = _rect(DictRead.as_dict(_size.get("portrait", {})).get("rect", []))
	var px: Array = DictRead.as_array(_size.get("portrait_px", []))
	if px.size() >= 2:
		at.size = Vector2(DictRead.as_float(px[0]), DictRead.as_float(px[1])) / _k
	_portrait.position = at.position
	_portrait.size = at.size


func _load_thumbs() -> void:
	var wanted: PackedStringArray = PackedStringArray()
	for row: Dictionary in _squad:
		wanted.append(_soldier_file(DictRead.as_int(row["slot"]), "thumb"))
	var joined: String = "|".join(wanted)
	if joined == _thumb_keys:
		return
	_thumb_keys = joined
	_thumbs.clear()
	for rel: String in wanted:
		if not rel.is_empty() and not _thumbs.has(rel):
			_thumbs[rel] = _texture(rel)


func _clear_tips() -> void:
	for tip: Control in _tips:
		tip.visible = false


## The inventory's names under the pointer, as [UnitPanel]'s hint areas give them.
## The carriers persist and are only moved and re-captioned (recreating them on
## every refresh would restart the tooltip timer, as [UnitPanel] notes); the
## deployment cycle zones stay above them, as the panel's own do.
func _rebuild_tips() -> void:
	var used: int = 0
	for item: Dictionary in _inventory_items():
		var text: String = _panel.equipment_name(DictRead.as_int(item["id"]))
		if text.is_empty():
			continue
		if used == _tips.size():
			# TouchInputController keeps a held hint open only for HintControl.
			var carrier: HintControl = HintControl.new()
			carrier.readable_size = CampaignScreen.readable_size(CampaignScreen.FNT_LABEL)
			carrier.ink = CampaignScreen.INK_LABEL
			carrier.mouse_filter = Control.MOUSE_FILTER_PASS
			add_child(carrier)
			_tips.append(carrier)
			for zone: Control in _zones:
				move_child(zone, get_child_count() - 1)
		var tip: Control = _tips[used]
		used += 1
		var rect: Rect2 = item["rect"]
		tip.tooltip_text = text
		tip.position = rect.position
		tip.size = rect.size
		tip.visible = true
	for i: int in range(used, _tips.size()):
		_tips[i].visible = false


func _inventory_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _view.is_empty() or _art == null or not _weapon_shown():
		return out
	var well: Rect2 = _readout("weapon")
	# On the ITEMS row ([method _draw_weapon]): the value column, round 4's last row.
	var cell: float = _len(ITEM_CELL)
	var x: float = well.position.x + _len(_weapon_column())
	var y: float = well.position.y + _len(WEAPON_ROW_Y[2] - ITEM_CELL + 1.0)
	for id: int in DictRead.to_int32(_view["equipment"]):
		if not UnitPanel.INVENTORY_ELEMENTS.has(id):
			continue
		if x + cell > well.end.x - _len(4.0):
			break
		if _art.sprite(HudTables.LIB_INVENTORY, DictRead.as_int(UnitPanel.INVENTORY_ELEMENTS[id])) == null:
			continue
		out.append({"id": id, "element": DictRead.as_int(UnitPanel.INVENTORY_ELEMENTS[id]),
			"rect": Rect2(x, y, cell, cell)})
		x += cell + _len(3.0)
	return out


func _on_zone_input(event: InputEvent, step: int) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	# The panel's own signal, so the host's one handler answers as it does for
	# the 1997 band ([UnitPanel] `_on_zone_input`).
	_panel.cycled.emit(step)


# --- drawing ------------------------------------------------------------------
# Sizes are the 1280x960 design's pixels (scaled by the pack's `u`). Round 2
# hierarchy: the soldier's name, AP, HP and ammo are the big TEAL readout; the
# other values SOFT; every caption a quiet LABEL of at least 13 px.

func _word(key: String) -> String:
	return DictRead.as_string(DictRead.as_dict(WORDS.get(_lang, WORDS["en"])).get(key, key))


func _text(at_design: Vector2, well: Rect2, text: String, font: Font, px: float,
		colour: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		width_design: float = -1.0) -> void:
	var width: float = -1.0 if width_design < 0.0 else _len(width_design)
	draw_string(font, well.position + at_design * _u / _k, text, align, width, _fs(px), colour)


## Round 4: a primary readout with a soft glow of its own colour behind it.
func _hero(at_design: Vector2, well: Rect2, text: String, font: Font, px: float,
		colour: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		width_design: float = -1.0) -> void:
	var width: float = -1.0 if width_design < 0.0 else _len(width_design)
	var at: Vector2 = well.position + at_design * _u / _k
	draw_string_outline(font, at, text, align, width, _fs(px), maxi(1, roundi(_len(8.0))), Color(colour, 0.07))
	draw_string_outline(font, at, text, align, width, _fs(px), maxi(1, roundi(_len(4.0))), Color(colour, 0.13))
	draw_string(font, at, text, align, width, _fs(px), colour)


## The width of *text* in design pixels.
func _width(font: Font, text: String, px: float) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _fs(px)).x * _k / _u


## The largest size from *px* down to *least* at which *text* fits *room*.
func _fit(font: Font, text: String, px: float, least: float, room: float) -> float:
	var fitted_px: float = px
	while fitted_px > least and _width(font, text, fitted_px) > room:
		fitted_px -= 1.0
	return fitted_px


## A well's width in design pixels.
func _room(well: Rect2) -> float:
	return well.size.x * _k / _u


## A pack-pixel point -> canvas.
func _pack_point(value: Variant) -> Vector2:
	var a: Array = DictRead.as_array(value)
	if a.size() < 2:
		return Vector2.ZERO
	return Vector2(DictRead.as_float(a[0]), DictRead.as_float(a[1])) / _k + Vector2(_dx, 0.0)


func _draw() -> void:
	if not _active or _size.is_empty():
		return
	_draw_top()
	_draw_squad()
	_draw_radar()
	if _watched:
		_draw_enemy_turn()
		return
	# No portrait for this soldier: a closed armour plate, not an empty green frame.
	if _portrait_key.is_empty():
		_draw_portrait_blank()
	_draw_portrait_tag()
	if not _view.is_empty():
		_draw_unit()
		_draw_ap_hp()
		_draw_weapon()


func _late() -> bool:
	return _turn_par > 0 and _turn_no >= _turn_par - HudTables.TURN_RED_WITHIN


func _turn_string() -> String:
	return "%02d/%d" % [_turn_no, _turn_par] if _turn_par > 0 else "%02d" % _turn_no


## The header: the TURN well, the ENEMY lamp and its word (the hint channel's
## text is the interface's own label, styled in [method layout]).
func _draw_top() -> void:
	var well: Rect2 = _readout("turn")
	if well.size == Vector2.ZERO:
		well = Rect2(_pt(Vector2(8.0, 6.0)), Vector2(_len(86.0), _len(38.0)))
	if _turn_no > 0:
		var mid: float = well.size.y * 0.5 * _k / _u
		var number: String = _turn_string()
		# The number right-aligned 7 px in, clear of the word by 6 px.
		var room: float = _room(well) - 20.0 - _width(_regular, _word("turn"), 15.0)
		var px: float = _fit(_stencil, number, 27.0, 16.0, room)
		var colour: Color = ALARM if _late() else TEAL
		if _width(_stencil, number, px) <= room:
			_text(Vector2(7.0, mid + 5.0), well, _word("turn"), _regular, 15.0, LABEL)
			_text(Vector2(0.0, mid + 9.0), well, number, _stencil, px, colour,
				HORIZONTAL_ALIGNMENT_RIGHT, _room(well) - 7.0)
		else:
			# Too long to stand beside the word ("01/15"): the word above, the number below.
			_text(Vector2(0.0, mid - 6.0), well, _word("turn"), _regular, 13.0, LABEL,
				HORIZONTAL_ALIGNMENT_CENTER, _room(well))
			_text(Vector2(0.0, mid + 16.0), well, number, _stencil,
				_fit(_stencil, number, 22.0, 14.0, _room(well) - 10.0), colour,
				HORIZONTAL_ALIGNMENT_CENTER, _room(well))
	var lamp: Dictionary = DictRead.as_dict(_size.get("lamp", {}))
	var centre: Vector2 = _pack_point(lamp.get("centre", []))
	var r: float = DictRead.as_float(lamp.get("r", 10.0)) / _k
	var label: Rect2 = _rect(lamp.get("label_rect", []))
	if centre == Vector2.ZERO:
		var outer: Rect2 = _rect(_size.get("frame_outer", []))
		centre = Vector2(outer.end.x - _len(8.0), outer.position.y - _len(9.0))
		r = _len(7.0)
		label = Rect2(centre - Vector2(_len(110.0), _len(10.0)), Vector2(_len(96.0), _len(20.0)))
	var lit: Color = Color(0, 0, 0, 0)
	if _watched or _lamp == HudTables.RADAR_LAMP_VISIBLE:
		lit = ALARM
	elif _lamp == HudTables.RADAR_LAMP_DETECTED:
		lit = AMBER
	if lit.a > 0.0:
		draw_circle(centre, r * 2.3, Color(lit, 0.10))
		draw_circle(centre, r * 1.55, Color(lit, 0.22))
		draw_circle(centre, r * 0.95, lit)
		draw_circle(centre + Vector2(-r * 0.3, -r * 0.32), r * 0.32, Color(1.0, 0.92, 0.85, 0.75))
	var word: String = _word("enemy_turn") if _watched else _word("enemy")
	var room: float = label.size.x * _k / _u - 12.0
	var px: float = _fit(_bold, word, 17.0, 12.0, room)
	_text(Vector2(0.0, label.size.y * 0.5 * _k / _u + 6.0), label, word, _bold, px,
		lit if lit.a > 0.0 else DIM, HORIZONTAL_ALIGNMENT_RIGHT, room)
	_draw_ticker()


## The top band's channel, round 3: the interface's hint while it has one; else a
## status line from what this screen already shows (the mission's number, the
## squad, the radar's contacts, the squad's AP left; the enemy's turn). A link
## gauge closes the channel's right end either way. Nothing here is new state.
func _draw_ticker() -> void:
	var channel: Rect2 = _readout("hint")
	if channel.size == Vector2.ZERO:
		return
	var mid: float = channel.size.y * 0.5 * _k / _u
	var base: float = mid + 7.0
	# The link gauge: a word and five rising bars, lit (the line is up).
	var gauge_x: float = _room(channel) - LINK_WIDTH
	draw_line(channel.position + Vector2(_len(gauge_x - 8.0), _len(7.0)),
		channel.position + Vector2(_len(gauge_x - 8.0), channel.size.y - _len(7.0)), Color(TEAL, 0.22), _len(1.0))
	_text(Vector2(gauge_x + 4.0, base), channel, _word("link"), _regular,
		_fit(_regular, _word("link"), 18.0, 13.0, 60.0), LABEL)
	for k: int in range(5):
		var h: float = 6.0 + 3.0 * float(k)
		draw_rect(Rect2(channel.position + Vector2(_len(gauge_x + 70.0 + 8.0 * float(k)), _len(mid + 8.0 - h)),
			Vector2(_len(5.0), _len(h))), Color(TEAL, 0.9 if k < 4 else 0.3))
	if _hint_label != null and _hint_label.visible and not _hint_label.text.is_empty():
		var caption: String = _hint_label.text
		if caption_tint.a > 0.0:
			# A failure notice: the readout labels' own face (MISSION / SQUAD are drawn in `_regular`, in capitals), so the
			# line is set in capitals too -- the pack face's lowercase smudges at this size, seen live -- 2 px larger,
			# in the tint. The label's text is untouched (tests, tooltips); only what is drawn is upper-cased.
			var loud: String = caption.to_upper()
			_text(Vector2(14.0, base), channel, loud, _regular, _fit(_regular, loud, 22.0, 14.0, gauge_x - 30.0),
				caption_tint)
			return
		_text(Vector2(14.0, base), channel, caption, _regular, _fit(_regular, caption, 20.0, 12.0, gauge_x - 30.0), SOFT)
		return
	var x: float = 14.0
	var limit: float = gauge_x - 16.0
	var digits: String = _mission.get_slice("_", _mission.get_slice_count("_") - 1)
	if not digits.is_empty():
		x = _ticker_pair(channel, x, base, _word("mission"), digits, TEAL, limit)
	x = _ticker_pair(channel, x, base, _word("squad"), str(_squad_count), SOFT, limit)
	if _watched:
		if x + _width(_bold, _word("enemy_turn"), 20.0) <= limit:
			_text(Vector2(x, base), channel, _word("enemy_turn"), _bold, 20.0, ALARM)
		return
	var contacts: int = 0
	for mark: Dictionary in _radar.marks:
		var element: int = DictRead.as_int(mark["element"])
		if element == HudTables.RADAR_OTHER_PLAIN or element == HudTables.RADAR_OTHER_MARKED:
			contacts += 1
	x = _ticker_pair(channel, x, base, _word("contacts"), str(contacts),
		ALARM if contacts > 0 else SOFT, limit)
	_ticker_pair(channel, x, base, _word("squad_ap"), str(_squad_ap), SOFT, limit)


## One caption and value on the ticker from *x* (design px); returns the next x
## after a divider. A pair that would pass *limit* is not drawn (x stays).
func _ticker_pair(channel: Rect2, x: float, base: float, caption: String, value: String,
		colour: Color, limit: float) -> float:
	var caption_w: float = _width(_regular, caption, 18.0)
	if x + caption_w + 8.0 + _width(_bold, value, 22.0) > limit:
		return x
	_text(Vector2(x, base), channel, caption, _regular, 18.0, LABEL)
	x += caption_w + 8.0
	_text(Vector2(x, base + 1.0), channel, value, _bold, 22.0, colour)
	x += _width(_bold, value, 22.0) + 18.0
	draw_line(channel.position + Vector2(_len(x - 9.0), _len(9.0)),
		channel.position + Vector2(_len(x - 9.0), channel.size.y - _len(9.0)), Color(TEAL, 0.22), _len(1.0))
	return x


func _draw_portrait_blank() -> void:
	var at: Rect2 = _rect(DictRead.as_dict(_size.get("portrait", {})).get("rect", []))
	var px: Array = DictRead.as_array(_size.get("portrait_px", []))
	if px.size() >= 2:
		at.size = Vector2(DictRead.as_float(px[0]), DictRead.as_float(px[1])) / _k
	if at.size == Vector2.ZERO:
		return
	# No portrait in the data: a dim line drawing of a helmeted marine on the frame's own green screen.
	var unit: float = minf(at.size.x, at.size.y) / 100.0
	var mid: Vector2 = at.get_center() + Vector2(0.0, -6.0 * unit)
	var line: Color = Color(0.36, 0.78, 0.58, 0.55)
	var width: float = maxf(1.0, _len(2.0))
	for path: Array in [
			[-22, 14, -24, -6, -20, -22, -10, -31, 0, -33, 10, -31, 20, -22, 24, -6, 22, 14, 12, 24, -12, 24, -22, 14],
			[-17, -10, 17, -10, 15, 2, 5, 6, 0, 2, -5, 6, -15, 2, -17, -10],
			[-8, 13, 8, 13], [-6, 18, 6, 18],
			[-12, 24, -14, 29, -32, 34, -38, 44], [12, 24, 14, 29, 32, 34, 38, 44]]:
		var points: PackedVector2Array = PackedVector2Array()
		for i: int in range(0, path.size(), 2):
			points.append(mid + Vector2(DictRead.as_float(path[i]), DictRead.as_float(path[i + 1])) * unit)
		draw_polyline(points, line, width, true)
	draw_string(_bold, Vector2(at.position.x, at.end.y - 3.0 * unit), "NO IMAGE",
		HORIZONTAL_ALIGNMENT_CENTER, at.size.x, _fs(13.0), line)


func _draw_portrait_tag() -> void:
	if _view.is_empty():
		return
	var at: Rect2 = _rect(DictRead.as_dict(_size.get("portrait", {})).get("rect", []))
	_text(Vector2(12.0, 30.0), at, "%02d" % DictRead.as_int(_view.get("slot", 0)),
		_stencil, 26.0, TEAL)


## Caption at the left, value in the value column *at* (design px), as the
## approved mock sets them (the value next to its caption, not at the far edge).
func _row(well: Rect2, y: float, caption: String, value: String, colour: Color,
		at: float) -> void:
	_text(Vector2(10.0, y), well, caption, _regular, LABEL_PX, LABEL)
	_text(Vector2(at, y), well, value, _bold, VALUE_PX, colour)


## The value column after the widest of *captions* (their word keys).
func _column(captions: Array) -> float:
	var widest: float = 0.0
	for key: Variant in captions:
		widest = maxf(widest, _width(_regular, _word(str(key)), LABEL_PX))
	return 10.0 + widest + 10.0


## A status word on a red plate (panic, overheated, out of ammo).
func _alarm_plate(well: Rect2, top: float, height: float, text: String) -> void:
	var room: float = _room(well) - 20.0
	var box: Rect2 = Rect2(well.position + Vector2(_len(8.0), _len(top)),
		Vector2(_len(room + 4.0), _len(height)))
	draw_rect(box.grow(_len(3.0)), Color(ALARM, 0.14))
	draw_rect(box, Color(ALARM, 0.92))
	# Darker bands top and bottom: a lit plate, not a flat fill.
	draw_rect(Rect2(box.position, Vector2(box.size.x, _len(3.0))), Color(0.0, 0.0, 0.0, 0.22))
	draw_rect(Rect2(box.position + Vector2(0.0, box.size.y - _len(3.0)), Vector2(box.size.x, _len(3.0))),
		Color(0.0, 0.0, 0.0, 0.22))
	draw_rect(box, Color(1.0, 0.8, 0.7, 0.9), false, _len(1.0))
	var px: float = _fit(_bold, text, 18.0, 12.0, room - 8.0)
	draw_string(_bold, Vector2(box.position.x, box.get_center().y + _len(px * 0.33)), text,
		HORIZONTAL_ALIGNMENT_CENTER, box.size.x, _fs(px), Color(1.0, 0.97, 0.94))


func _draw_unit() -> void:
	var well: Rect2 = _readout("unit_name")
	var ep: int = DictRead.as_int(_view["ep"])
	var species: int = _species()
	var rank: String = "-" if species == UnitPanel.SPECIES_ALIEN else str(ep / Refresh.EP_PER_RANK)
	_text(Vector2(10.0, 24.0), well, _word("rank"), _regular, LABEL_PX, LABEL)
	_text(Vector2(16.0 + _width(_regular, _word("rank"), LABEL_PX), 24.0), well, rank, _bold,
		VALUE_PX, SOFT)
	var name_text: String = DictRead.as_string(_view["name"]).to_upper()
	var room: float = _room(well) - 20.0
	var px: float = _fit(_bold, name_text, 40.0, 16.0, room)
	_hero(Vector2(10.0, 60.0), well, name_text, _bold, px, TEAL)
	# Out of ammo is shown on the weapon well itself (a plate across it).
	if not _status.is_empty() and _status_id != HudTables.TEXT_NO_AMMO:
		_alarm_plate(well, 70.0, 20.0, _status.to_upper().lstrip("- ").strip_edges())
	var rows: Array = [["xp", str(ep)], ["trn", str(DictRead.as_int(_view["tp"]))],
		["tier", str(UnitPanel.tier_of(ep))]]
	var at: float = _column(["xp", "trn", "tier"])
	for i: int in range(rows.size()):
		var row: Array = rows[i]
		_row(well, 114.0 + ROW_STEP * float(i), _word(DictRead.as_string(row[0])),
			DictRead.as_string(row[1]), SOFT, at)


## The weapon well is drawn (and its item tooltips placed) for a human soldier
## with a human weapon, as the 1997 panel shows it.
func _weapon_shown() -> bool:
	if _view.is_empty() or _weapons == null or _species() == UnitPanel.SPECIES_ALIEN:
		return false
	var weapon: int = DictRead.as_int(_view["weapon"])
	return weapon < UnitPanel.WEAPON_ALIEN_LOW or weapon > UnitPanel.WEAPON_ALIEN_HIGH


func _species() -> int:
	if _view.is_empty() or _types == null:
		return UnitPanel.SPECIES_HUMAN
	return _types.species(DictRead.as_int(_view["type_id"]))


func _draw_ap_hp() -> void:
	var well: Rect2 = _readout("ap_hp")
	var mp: int = DictRead.as_int(_view["mp"])
	_text(Vector2(10.0, 24.0), well, _word("ap"), _regular, LABEL_PX, LABEL)
	var ring: Vector2 = well.position + Vector2(_len(46.0), _len(66.0))
	draw_arc(ring, _len(27.0), 0.0, TAU, 48, Color(TEAL, 0.16), _len(6.0), true)
	var full: int = _ap_full(_view, mp)
	if mp > 0:
		draw_arc(ring, _len(27.0), -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, float(mp) / float(full)),
			48, TEAL, _len(6.0), true)
	var ap_at: Vector2 = ring + Vector2(-_len(27.0), _len(15.0))
	_hero((ap_at - well.position) * _k / _u, well, str(mp), _stencil, 44.0, TEAL if mp > 0 else DIM,
		HORIZONTAL_ALIGNMENT_CENTER, 54.0)
	var hp: int = DictRead.as_int(_view["hp"])
	var low: bool = hp <= _hp_max / 2
	# Round 4: on a wide well the HP column moves to the well's middle.
	var hx: float = maxf(94.0, _room(well) * 0.52)
	_text(Vector2(hx + 2.0, 24.0), well, _word("hp"), _regular, LABEL_PX, LABEL)
	_hero(Vector2(hx, 66.0), well, str(hp), _stencil, HP_PX, ALARM if low else TEAL)
	_text(Vector2(hx + 3.0 + _width(_stencil, str(hp), HP_PX), 66.0), well, "/%d" % _hp_max,
		_regular, 19.0, LABEL)
	var pips: int = mini(_hp_max, HP_PIPS)
	var lit: int = 0 if _hp_max <= 0 else ceili(float(hp) * float(pips) / float(_hp_max))
	var span: float = minf(_room(well) - hx - 12.0, 96.0)
	var pitch: float = span / float(maxi(1, pips))
	for i: int in range(pips):
		var r: Rect2 = Rect2(well.position + Vector2(_len(hx + 2.0 + pitch * float(i)), _len(76.0)),
			Vector2(_len(pitch - 2.0), _len(6.0)))
		draw_rect(r, (ALARM if low else TEAL) if i < lit else Color(TEAL, 0.14))
	var rows: Array = [["front", DictRead.as_int(_view["armour_front"])],
		["rear", DictRead.as_int(_view["armour_rear"])],
		["absorb", DictRead.as_int(_view.get("absorber", 0))]]
	var at: float = _column(["front", "rear", "absorb"])
	# Armour marks after a two-digit value, as many as fit the well (at most 12).
	var marks_x: float = at + _width(_bold, "00", VALUE_PX) + 8.0
	var fits: int = clampi(floori((_room(well) - 10.0 - marks_x) / 6.0), 0, 12)
	for i: int in range(rows.size()):
		var row: Array = rows[i]
		var y: float = 114.0 + ROW_STEP * float(i)
		var value: int = DictRead.as_int(row[1])
		if value == 255:
			value = 0
		_row(well, y, _word(DictRead.as_string(row[0])), str(value), SOFT if value > 0 else DIM, at)
		if i < 2:
			for k: int in range(mini(value, fits)):
				draw_rect(Rect2(well.position + Vector2(_len(marks_x + 6.0 * float(k)), _len(y - 14.0)),
					Vector2(_len(4.0), _len(14.0))), Color(SOFT, 0.9))


## The AP ring's full mark: the type's base allowance (+1 rested, as
## Allowance.for_unit), never below what the unit has; equipment and Banner
## bonuses only reach the clamp.
func _ap_full(view: Dictionary, mp: int) -> int:
	var full: int = mp
	if _types != null and not view.is_empty():
		full = _types.mp_max(DictRead.as_int(view.get("type_id", 0))) \
			+ (1 if DictRead.as_int(view.get("rested", 0)) == Allowance.RESTED else 0)
	return maxi(1, maxi(full, mp))


func _draw_weapon() -> void:
	var well: Rect2 = _readout("weapon")
	if not _weapon_shown():
		return
	var weapon: int = DictRead.as_int(_view["weapon"])
	var room: float = _room(well) - 20.0
	var name_text: String = _weapons.name_of(weapon).to_upper()
	_text(Vector2(10.0, 21.0), well, name_text, _bold, _fit(_bold, name_text, 20.0, 13.0, room),
		SOFT, HORIZONTAL_ALIGNMENT_LEFT, room)
	# Round 4: a larger picture plate on the left, the ammo block on the right.
	var split: float = _weapon_split(well)
	var box: Rect2 = Rect2(well.position + Vector2(_len(8.0), _len(WEAPON_PIC_TOP)),
		Vector2(_len(split - 8.0), _len(WEAPON_PIC_BOTTOM - WEAPON_PIC_TOP)))
	draw_rect(box, Color(0.0, 0.0, 0.0, 0.26))
	for k: int in range(1, 6):  # a faint inspection grid
		var gx: float = box.position.x + box.size.x * float(k) / 6.0
		draw_line(Vector2(gx, box.position.y), Vector2(gx, box.end.y), Color(TEAL, 0.05), _len(1.0))
	for k: int in range(1, 3):
		var gy: float = box.position.y + box.size.y * float(k) / 3.0
		draw_line(Vector2(box.position.x, gy), Vector2(box.end.x, gy), Color(TEAL, 0.05), _len(1.0))
	_brackets(box, Color(TEAL, 0.55))
	if _art != null:
		var icon: Texture2D = _art.sprite(HudTables.LIB_WEAPONS, _weapons.icon(weapon))
		if icon != null:
			var inner: Rect2 = box.grow(-_len(5.0))
			var s: float = minf(inner.size.x / icon.get_width(), inner.size.y / icon.get_height())
			var fitted: Vector2 = icon.get_size() * s
			var at: Rect2 = Rect2(inner.get_center() - fitted * 0.5, fitted)
			draw_texture_rect(icon, Rect2(at.position + Vector2(_len(2.0), _len(3.0)), at.size), false,
				Color(0.0, 0.0, 0.0, 0.55))
			draw_texture_rect(icon, at, false, Color(0.84, 1.0, 0.92))
	var ammo: int = DictRead.as_int(_view["ammo"])
	var ammo_max: int = UnitPanel._ammo_max(_view, _weapons)
	var no_magazine: bool = _weapons.magazine(weapon) == Refresh.HEAT_NONE
	var empty: bool = ammo == 0 and not no_magazine
	var x: float = split + 9.0
	var column: float = _ammo_column(well)
	_text(Vector2(x + 1.0, 40.0), well, _word("ammo"), _regular, _fit(_regular, _word("ammo"), 18.0, 12.0, column),
		LABEL)
	var shown: String = "-" if no_magazine else str(ammo)
	var tail: String = "" if no_magazine else "/%d" % ammo_max
	var px: float = _ammo_px(shown, tail, column)
	_hero(Vector2(x, AMMO_BASE_Y), well, shown, _bold, px, ALARM if empty else TEAL)
	if not tail.is_empty():
		_text(Vector2(x + 3.0 + _width(_bold, shown, px), AMMO_BASE_Y), well, tail, _regular,
			_ammo_tail_px(px), LABEL)
	# The annunciator's own slot: unlit, or the warning on a lit plate.
	if empty:
		_alarm_plate(well, WEAPON_SLOT_TOP, WEAPON_SLOT_HEIGHT, _word("no_ammo"))
	else:
		var slot: Rect2 = Rect2(well.position + Vector2(_len(8.0), _len(WEAPON_SLOT_TOP)),
			Vector2(_len(_room(well) - 16.0), _len(WEAPON_SLOT_HEIGHT)))
		draw_rect(slot, Color(0.0, 0.0, 0.0, 0.24))
		draw_rect(slot, Color(TEAL, 0.14), false, _len(1.0))
		draw_circle(slot.position + Vector2(_len(9.0), slot.size.y * 0.5), _len(3.0), Color(ALARM, 0.20))
	var limit: int = UnitPanel._heat_limit(_view, _weapons)
	var heat: int = DictRead.as_int(_view["heat"])
	var at_x: float = _weapon_column()
	var y0: float = WEAPON_ROW_Y[0]
	_weapon_row(well, y0, _word("heat"), str(heat) if limit != Refresh.HEAT_NONE else "-", SOFT, at_x)
	# A rising segmented gauge, as the approved mock draws it.
	var segments: int = 12
	var left: float = at_x + _width(_bold, "00", WEAPON_VALUE_PX) + 8.0
	var pitch: float = (_room(well) - left - 12.0) / float(segments)
	var f: float = 0.0
	if limit != Refresh.HEAT_NONE and limit > 0:
		f = clampf(float(heat) / float(limit), 0.0, 1.0)
	var lit: int = ceili(f * float(segments))
	for k: int in range(segments):
		var h: float = 5.0 + 11.0 * float(k) / float(segments - 1)
		var colour: Color = Color(TEAL, 0.34)
		if k < lit:
			colour = ALARM if f >= 1.0 else AMBER
		draw_rect(Rect2(well.position + Vector2(_len(left + pitch * float(k)), _len(y0 - h)),
			Vector2(_len(pitch - 2.0), _len(h))), colour)
	var malfunction: int = DictRead.as_int(_view["malfunction"])
	var mode: String = "2*" if weapon >= UnitPanel.WEAPON_ALTERNATE_FIRST else str(malfunction)
	_weapon_row(well, WEAPON_ROW_Y[1], _word("mode"), mode, ALARM if malfunction >= 1 else SOFT, at_x)
	_text(Vector2(10.0, WEAPON_ROW_Y[2]), well, _word("items"), _regular, WEAPON_LABEL_PX, LABEL)
	for item: Dictionary in _inventory_items():
		var face: Texture2D = _art.sprite(HudTables.LIB_INVENTORY, DictRead.as_int(item["element"]))
		if face == null:
			continue
		var rect: Rect2 = item["rect"]
		var s: float = minf(rect.size.x / face.get_width(), rect.size.y / face.get_height())
		var fitted: Vector2 = face.get_size() * s
		draw_texture_rect(face, Rect2(rect.get_center() - fitted * 0.5, fitted), false, SOFT)


## Round 4b: the width (design px) of the ammo block's column, right of the picture plate:
## from the plate's split plus 9 to the well's right edge less 8.
func _ammo_column(well: Rect2) -> float:
	return _room(well) - 8.0 - (_weapon_split(well) + 9.0)


## Round 4b: the ammo number's size (design px): the largest from AMMO_MAX_PX down to
## AMMO_LEAST_PX at which the number and its "/max" tail fit *column* (no drawing).
func _ammo_px(shown: String, tail: String, column: float) -> float:
	var px: float = AMMO_MAX_PX
	while px > AMMO_LEAST_PX and _width(_bold, shown, px) + _ammo_tail_width(tail, px) > column:
		px -= 1.0
	return px


## Round 4b: the "/max" tail's size follows the number's (AMMO_TAIL_RATIO of it, 18.4 px at the
## largest), within [AMMO_TAIL_LEAST_PX, AMMO_TAIL_MOST_PX].
func _ammo_tail_px(number_px: float) -> float:
	return clampf(number_px * AMMO_TAIL_RATIO, AMMO_TAIL_LEAST_PX, AMMO_TAIL_MOST_PX)


func _ammo_tail_width(tail: String, number_px: float) -> float:
	return 0.0 if tail.is_empty() else _width(_regular, tail, _ammo_tail_px(number_px)) + 3.0


## Round 4: where the weapon well's picture plate ends and the ammo block starts
## (design px from the well's left edge).
func _weapon_split(well: Rect2) -> float:
	return clampf(_room(well) * 0.62, 120.0, 200.0)


## The weapon rows' value column, after the widest of their captions.
func _weapon_column() -> float:
	var widest: float = 0.0
	for key: String in WEAPON_ROWS:
		widest = maxf(widest, _width(_regular, _word(key), WEAPON_LABEL_PX))
	return 10.0 + widest + 10.0


func _weapon_row(well: Rect2, y: float, caption: String, value: String, colour: Color,
		at: float) -> void:
	_text(Vector2(10.0, y), well, caption, _regular, WEAPON_LABEL_PX, LABEL)
	_text(Vector2(at, y), well, value, _bold, WEAPON_VALUE_PX, colour)


## Corner brackets round *box* (a sighting frame, not a full outline).
func _brackets(box: Rect2, colour: Color) -> void:
	var arm: float = minf(_len(12.0), box.size.y * 0.3)
	var w: float = _len(1.5)
	for c: Vector2 in [box.position, Vector2(box.end.x, box.position.y), box.end,
			Vector2(box.position.x, box.end.y)]:
		var sx: float = 1.0 if c.x <= box.position.x else -1.0
		var sy: float = 1.0 if c.y <= box.position.y else -1.0
		draw_line(c, c + Vector2(arm * sx, 0.0), colour, w)
		draw_line(c, c + Vector2(0.0, arm * sy), colour, w)


## The part of a squad thumbnail that holds the head, as fractions of the picture.
const THUMB_HEAD: Rect2 = Rect2(0.17, 0.06, 0.66, 0.74)


func _draw_squad() -> void:
	var well: Rect2 = _readout("squad")
	_text(Vector2(10.0, 24.0), well, _word("squad"), _regular, LABEL_PX, LABEL)
	var height: float = well.size.y * _k / _u
	# Round 4: a small squad gets taller rows (larger thumbs), up to 42 px.
	var row_h: float = minf(42.0, (height - 36.0) / float(maxi(_squad.size(), 3)))
	var thumb_px: Array = DictRead.as_array(_size.get("thumb_px", []))
	if thumb_px.size() < 2:
		thumb_px = [48, 46]
	var aspect: float = DictRead.as_float(thumb_px[0]) / maxf(1.0, DictRead.as_float(thumb_px[1]))
	var width: float = _room(well)
	# The thumbnail is cut to the head, so the face fills the little box.
	aspect *= THUMB_HEAD.size.x / THUMB_HEAD.size.y
	# One pitch for every row, from the squad's longest bar (HP or AP allowance).
	var longest: int = 1
	for row: Dictionary in _squad:
		longest = maxi(longest, mini(HP_PIPS, maxi(DictRead.as_int(row["hp_max"]),
			DictRead.as_int(row["mp_full"]))))
	for i: int in range(_squad.size()):
		var row: Dictionary = _squad[i]
		var y: float = 32.0 + row_h * float(i)
		var slot: int = DictRead.as_int(row["slot"])
		var chosen: bool = DictRead.as_bool(row["selected"])
		var mp: int = DictRead.as_int(row["mp"])
		if chosen:
			draw_rect(Rect2(well.position + Vector2(_len(4.0), _len(y)),
				Vector2(well.size.x - _len(8.0), _len(row_h - 2.0))), Color(TEAL, 0.13))
			draw_rect(Rect2(well.position + Vector2(_len(4.0), _len(y)),
				Vector2(_len(3.0), _len(row_h - 2.0))), TEAL)
		# A soldier with no AP left reads dimmer: done for this turn.
		_text(Vector2(8.0, y + row_h * 0.5 + 8.0), well, "%02d" % slot, _bold, 22.0,
			TEAL if chosen else (SOFT if mp > 0 else DIM))
		var thumb: Texture2D = _thumbs.get(_soldier_file(slot, "thumb"), null)
		var h: float = row_h - 1.5
		if thumb != null:
			var at: Rect2 = Rect2(well.position + Vector2(_len(34.0), _len(y + 0.5)),
				Vector2(_len(h * aspect), _len(h)))
			draw_rect(at, Color(0.0, 0.0, 0.0, 0.30))
			draw_texture_rect_region(thumb, at,
				Rect2(THUMB_HEAD.position * thumb.get_size(), THUMB_HEAD.size * thumb.get_size()))
			draw_rect(at, Color(TEAL, 0.22), false, _len(1.0))
		# Round 3: the row carries the soldier's state -- an HP bar one segment per
		# hit point (at most HP_PIPS, so its length is the soldier's maximum), and
		# the AP left under it against the type's allowance. A fixed pitch keeps
		# the bars short on the wide screen.
		var hp: int = DictRead.as_int(row["hp"])
		var hp_max: int = DictRead.as_int(row["hp_max"])
		var left: float = 34.0 + h * aspect + 5.0
		var pitch: float = clampf((width - left - 10.0) / float(longest), 3.0, 9.0 if width < 180.0 else 11.0)
		var segments: int = mini(hp_max, HP_PIPS)
		var lit: int = ceili(float(hp) * float(segments) / float(hp_max))
		var mid: float = y + row_h * 0.5
		for k: int in range(segments):
			draw_rect(Rect2(well.position + Vector2(_len(left + pitch * float(k)), _len(mid - 10.0)),
				Vector2(_len(pitch - 1.5), _len(10.0))),
				(ALARM if hp <= hp_max / 2 else TEAL) if k < lit else Color(TEAL, 0.28))
		var full: int = mini(DictRead.as_int(row["mp_full"]), HP_PIPS)
		for k: int in range(full):
			draw_rect(Rect2(well.position + Vector2(_len(left + pitch * float(k)), _len(mid + 3.0)),
				Vector2(_len(pitch - 1.5), _len(5.0))),
				WHITE_TEXT if k < mp else Color(WHITE_TEXT, 0.22))


## Fit the entire radar clip inside the scope, leaving room for the blip.
## A single scale preserves bearings and distance ratios. The transparent
## radar control keeps its larger click area for zooming.
static func _scope_offset(offset: Vector2, radius: float) -> Vector2:
	var corner: float = Vector2(HudTables.RADAR_CLIP.size).length() * 0.5
	return offset * (radius * 0.90 / corner)


## The scope draws only marks already supplied by Radar.refresh.
func _draw_radar() -> void:
	var well: Rect2 = _readout("radar")
	_text(Vector2(10.0, 24.0), well, _word("radar"), _regular, LABEL_PX, LABEL)
	var scope: Array = DictRead.as_array(DictRead.as_dict(DictRead.as_dict(
		_size.get("readouts", {})).get("radar", {})).get("scope", []))
	if scope.size() < 3:
		return
	var centre: Vector2 = _pack_point(scope)
	var r: float = DictRead.as_float(scope[2]) / _k
	if _watched or not _radar.visible:
		var word: String = _word("standby")
		draw_string(_regular, centre + Vector2(-r, r * 0.62), word, HORIZONTAL_ALIGNMENT_CENTER,
			r * 2.0, _fs(_fit(_regular, word, 15.0, 12.0, r * 2.0 * _k / _u)), DIM)
		return
	# A fixed sweep wedge (no animation: frames stay deterministic).
	var steps: int = 10
	for i: int in range(steps):
		var a0: float = -PI * 0.5 + 0.9 * float(i) / float(steps)
		var a1: float = -PI * 0.5 + 0.9 * float(i + 1) / float(steps)
		var alpha: float = 0.16 * float(i + 1) / float(steps)
		draw_colored_polygon(PackedVector2Array([centre, centre + Vector2.from_angle(a0) * r,
			centre + Vector2.from_angle(a1) * r]), Color(TEAL, alpha))
	draw_line(centre, centre + Vector2.from_angle(-PI * 0.5 + 0.9) * r, Color(TEAL, 0.55), _len(1.0), true)
	var origin: Vector2 = PlateLayout.anchored(Vector2(HudTables.RADAR_CENTRE),
		_radar.size, "bottom_right")
	for mark: Dictionary in _radar.marks:
		var element: int = DictRead.as_int(mark["element"])
		var local: Vector2 = mark["at"]
		var at: Vector2 = centre + _scope_offset(local - origin, r)
		var compass: int = HudTables.RADAR_COMPASS_SPRITES.find(element)
		if compass >= 0:
			var letter: String = COMPASS_LETTERS[compass]
			var dir: Vector2 = (at - centre).normalized() if at != centre else Vector2.UP
			var p: Vector2 = centre + dir * (r * 0.86)
			draw_circle(p, _len(9.5), Color(0.02, 0.08, 0.06, 0.88))
			draw_string(_bold, p + Vector2(-_len(10.0), _len(6.0)), letter,
				HORIZONTAL_ALIGNMENT_CENTER, _len(20.0), _fs(19.0), SOFT)
			continue
		if element == HudTables.RADAR_LAMP_VISIBLE or element == HudTables.RADAR_LAMP_DETECTED:
			continue
		if element == HudTables.RADAR_OWN_SELECTED:
			draw_circle(at, _len(6.0), Color(TEAL, 0.25))
			draw_arc(at, _len(5.0), 0.0, TAU, 20, TEAL, _len(1.2), true)
			draw_circle(at, _len(2.6), Color(0.85, 1.0, 0.94))
		elif element == HudTables.RADAR_OWN:
			draw_circle(at, _len(3.4), TEAL)
		elif element == HudTables.RADAR_OWN_NO_MP:
			draw_circle(at, _len(3.0), Color(TEAL, 0.45))
		elif element == HudTables.RADAR_OTHER_PLAIN or element == HudTables.RADAR_OTHER_MARKED:
			draw_circle(at, _len(7.0), Color(ALARM, 0.25))
			draw_circle(at, _len(3.8), ALARM)
			if element == HudTables.RADAR_OTHER_MARKED:
				draw_arc(at, _len(5.5), 0.0, TAU, 20, ALARM, _len(1.2), true)
		elif element == HudTables.RADAR_DETECTED:
			draw_arc(at, _len(3.5), 0.0, TAU, 16, AMBER, _len(1.4), true)
	draw_circle(centre, _len(1.6), Color(TEAL, 0.8))
	var scale_text: String = "◂ %d ▸" % _radar.fields
	_text(Vector2(0.0, well.size.y * _k / _u - 9.0), well, scale_text, _bold, 18.0, SOFT,
		HORIZONTAL_ALIGNMENT_CENTER, _room(well))


## The enemy's turn as a state of its own: the keys stand by (their faces dimmed,
## the buttons themselves are hidden by the interface), the soldier wells show
## whose turn it is, the turn number and the enemy's progress in the new style.
func _draw_enemy_turn() -> void:
	var keys: Dictionary = DictRead.as_dict(_size.get("keys", {}))
	for key: String in keys:
		var faces: Dictionary = DictRead.as_dict(_keys.get(key, {}))
		var face: Texture2D = faces.get("disabled", faces.get("normal", null))
		if face == null:
			continue
		draw_texture_rect(face, _rect(DictRead.as_dict(keys[key]).get("rect", [])), false, STANDBY)
	var portrait: Rect2 = _rect(DictRead.as_dict(_size.get("portrait", {})).get("rect", []))
	var unit: Rect2 = _readout("unit_name")
	if portrait.size != Vector2.ZERO and unit.size != Vector2.ZERO:
		portrait.size.y = unit.size.y
		draw_rect(portrait.grow(-_len(6.0)), Color(ALARM, 0.05))
		# A hostile-contact reticle where the soldier's portrait stands.
		var c: Vector2 = portrait.get_center()
		var rr: float = minf(portrait.size.x, portrait.size.y) * 0.30
		var red: Color = Color(ALARM, 0.55)
		draw_arc(c, rr, 0.0, TAU, 48, red, _len(3.0), true)
		draw_arc(c, rr * 0.55, 0.0, TAU, 40, Color(ALARM, 0.35), _len(2.0), true)
		for q: int in range(4):
			var d: Vector2 = Vector2.from_angle(float(q) * PI * 0.5)
			draw_line(c + d * rr * 0.75, c + d * rr * 1.3, red, _len(3.0), true)
		draw_circle(c, _len(3.0), ALARM)
	var room: float = _room(unit) - 20.0
	var one: String = _word("enemy_1")
	var two: String = _word("enemy_2")
	var px: float = minf(_fit(_stencil, one, 34.0, 16.0, room), _fit(_stencil, two, 34.0, 16.0, room))
	_text(Vector2(10.0, 62.0), unit, one, _stencil, px, ALARM)
	_text(Vector2(10.0, 62.0 + px + 4.0), unit, two, _stencil, px, ALARM)
	var ap: Rect2 = _readout("ap_hp")
	_text(Vector2(10.0, 24.0), ap, _word("turn"), _regular, LABEL_PX, LABEL)
	if _turn_no > 0:
		var number: String = _turn_string()
		_text(Vector2(0.0, 104.0), ap, number, _stencil, _fit(_stencil, number, 64.0, 24.0, _room(ap) - 20.0),
			ALARM if _late() else TEAL, HORIZONTAL_ALIGNMENT_CENTER, _room(ap))
	var bar: Rect2 = _readout("weapon")
	_text(Vector2(10.0, 24.0), bar, _word("activity"), _regular, LABEL_PX, LABEL)
	var steps: int = HudTables.PROGRESS_STEPS
	var lit: int = _progress.lit_count() if _progress != null else 0
	var pitch: float = (_room(bar) - 20.0) / float(steps)
	for k: int in range(steps):
		draw_rect(Rect2(bar.position + Vector2(_len(10.0 + pitch * float(k)), _len(52.0)),
			Vector2(_len(pitch - 2.0), _len(24.0))), ALARM if k < lit else Color(ALARM, 0.12))
	var share: String = "%d%%" % roundi(100.0 * float(mini(lit, steps)) / float(steps))
	_text(Vector2(0.0, 136.0), bar, share, _stencil, 44.0, SOFT, HORIZONTAL_ALIGNMENT_CENTER, _room(bar))
