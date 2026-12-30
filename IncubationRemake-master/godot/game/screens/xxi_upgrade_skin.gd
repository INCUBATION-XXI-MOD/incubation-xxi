class_name XxiUpgradeSkin
extends Control

## Sprint 142 (a trial, the XXI path only, OFF by default): the Upgrade Menu as one composed screen in the mission screen's skin --
## worn steel bars, dark green glass, the pack's display faces -- instead of the 1997 plate. Concept V1 (sprint 126, round 3): the
## selected soldier is the hero, a live figure large in a lit bay.
##
## **Presentation only.** [UpgradeScreen] keeps every control, string and rule it has: the six skill boxes, the name field, the
## soldier arrows, the item window with its arrows and the *i*, every readout of the item, the weapon and what he carries, the six
## keys (Buy Item and Undo share one) and their sounds and actions, the equipment-points and commendation lines and the message
## line. This node draws what stands behind and over them and says where they go ([method arrange]). Nothing here connects to a
## signal that decides anything, no text is changed and no rule is read or written.
##
## **Layout.** Everything is docked edge to edge, as the mission screen is: a top bar (the title, the equipment points as a figure,
## the commendations), a band of the six skill boxes and the skill points left, a hero bay (the squad's roster as a docked column, the
## soldier's name as a large header, the live figure on a lit floor, his weapon and what he carries), the item panel (its name, the
## turntable, every readout as a docked field, and the catalogue of the kind on show as a list with the item on show lit) and a bottom
## bar with the six keys, the primary one bright. The canvas is the engine's units (640x480 at 4:3, wider at 16:9); the art is authored
## at `scale` px per unit and drawn at unit size.
##
## **Display only, not new input.** The roster column and the catalogue list show the squad and the catalogue; neither takes a click
## (a soldier is still chosen with the arrows, an item with the arrows and the Select Weapon / Select Equipment keys).
##
## `--xxi-menu=DIR` turns it on, with `--hd` (the XXI path) and under the ENHANCED preset only (the caller asks
## [method GraphicsMode.shadows]); `--xxi-off=menu` turns it off alone.

const ARG: String = "--xxi-menu="
const OFF_ARG: String = "--xxi-off="
const OFF_NAME: String = "menu"
const SCHEMA: String = "xxi.upgrade/1"
const INTER_PATH: String = "res://game/overlay/fonts/Inter.woff2"
const NINE_NAMES: Array[String] = ["bar_top", "bar_bottom", "pane", "hero", "strip", "card", "header", "key_normal",
	"key_hover", "key_pressed", "key_disabled", "keyp_normal", "keyp_hover", "keyp_pressed", "keyp_disabled"]
const TILE_NAMES: Array[String] = ["steel", "scan", "hazard", "grain"]
const COLOR_NAMES: Array[String] = ["teal", "soft", "label", "dim", "body"]
const FONT_STYLES: Array[String] = ["regular", "bold", "stencil"]
const BAY_NAMES: Array[String] = ["floor", "ring"]

## Plan numbers, in units (480 high).
const TOP_H: float = 30.0
const BOTTOM_H: float = 40.0
const BAND_H: float = 46.0
const BAY_FRACTION: float = 0.40
const BAY_MIN: float = 256.0
const BAY_MAX: float = 330.0
const WINDOW_INSET: float = 5.6
const PAD: float = 5.0
const ROSTER_W: float = 62.0
const HEAD_H: float = 36.0
const WEAPON_H: float = 80.0
const NAME_PX: int = 20
const NAME_FLOOR_PX: int = 13
const ITEM_NAME_PX: int = 17
const FIGURE_PX: int = 18
const MEDALS_PX: int = 18
const CAPTION_PX: int = 13
const SKILL_PX: int = 21
const FIELD_CAPTION_PX: int = 13
const FIELD_VALUE_PX: int = 16
const ROW_H: float = 25.0
const ROW_H_MAX: float = 36.0
const ROW_BIG_PX: int = 17
const ROW_PX: int = 15
const ROW_GAP: float = 2.0
const WELL_H: float = 128.0
const WELL_MIN_W: float = 150.0
const WELL_MAX_W: float = 250.0
const DESCRIPTION_PX: int = 15
const MESSAGE_H: float = 18.0
const ARROW_SCALE: float = 1.3
const SLOT_H: float = 64.0
const ROSTER_MIN_SLOT_H: float = 40.0
const ROSTER_ARROW_H: float = 10.0
const TITLE_PX: int = 19
const TITLE_X: float = 66.0
const KEY_PX: int = 16
const KEY_H: float = 29.0
const KEY_W: float = 62.0
const KEY_PRIMARY_W: float = 100.0
const KEY_PAD: float = 9.0
const KEY_FLOOR_PX: int = 10
const CANVAS_MIN_W: float = 640.0
const KEY_GAP: float = 5.0
const KEY_MARGIN: float = 10.0
const KEY_PIN_ROOM: float = 30.0
const ALERT: Color = Color(1.0, 0.45, 0.36)
const WELL: Color = Color(0.006, 0.026, 0.02)
const GLASS_TOP: Color = Color(0.011, 0.052, 0.04)
const GLASS_BOT: Color = Color(0.004, 0.022, 0.017)
const AMBER: Color = Color(1.0, 0.74, 0.30)
const SIGN_GREEN: Color = Color(0.46, 1.0, 0.74)
const SIGN_WHITE: Color = Color(0.92, 1.0, 0.97)
const SIGN_BACK: Color = Color(0.0, 0.035, 0.025)

## The turntable's camera under the skin: nearer than the 1997 one, so the figure fills the tall bay, and where the boots land in the
## picture (a fraction of its height) so the floor can be drawn under them. Same lens as the 1997 camera, same pitch.
const CAMERA_DISTANCE: float = 4.8
const CAMERA_HEIGHT: float = 1.77
const FEET_FRACTION: float = 0.905
const BOOT_GLOW: float = 0.86

## The canvas the screen has, in units. The caller sets it from the viewport before the screen is built; it follows the node's own
## size once the node has one.
var canvas_size: Vector2 = Vector2(640.0, 480.0)

signal laid_out

var _dir: String = ""
var _layout: Dictionary = {}
var _scale: float = 2.5
var _nine: Dictionary = {}
var _tiles: Dictionary = {}
var _colours: Dictionary = {}
var _bay: Dictionary = {}
var _portraits: Dictionary = {}
var _regular: Font = null
var _body: Font = null
var _key_material: ShaderMaterial = null
var _bold: Font = null
var _hazard_y: float = 2.0
var _plan: Dictionary = {}
var _keys: Array[Button] = []
var _primary: Button = null
var _over: Control = null
var _faces: Dictionary = {}
var _points_caption: String = ""
var _medals_caption: String = ""
var _view: Dictionary = {}


# --- the switch -----------------------------------------------------------------

## The skin `--xxi-menu=` asks for, or null: none named, no `--hd` (the 1997 path and the plain remake never see it), named off by
## `--xxi-off=menu`, or a pack that cannot be read (a warning, nothing attached).
static func from_args(args: PackedStringArray, hd_dir: String) -> XxiUpgradeSkin:
	var dir: String = dir_from_args(args)
	if dir.is_empty() or is_off(args):
		return null
	if hd_dir.is_empty():
		push_warning("xxi: --xxi-menu needs --hd; ignored")
		return null
	var skin: XxiUpgradeSkin = XxiUpgradeSkin.new()
	var error: String = skin.open(dir)
	if not error.is_empty():
		push_warning("xxi: --xxi-menu=%s: %s; ignored" % [dir, error])
		skin.free()
		return null
	return skin


## The pack folder `--xxi-menu=` names (the last one wins), or "".
static func dir_from_args(args: PackedStringArray) -> String:
	var out: String = ""
	for arg: String in args:
		if arg.begins_with(ARG):
			out = arg.substr(ARG.length())
	return out


## Whether any `--xxi-off=` lists the menu.
static func is_off(args: PackedStringArray) -> bool:
	for arg: String in args:
		if not arg.begins_with(OFF_ARG):
			continue
		for part: String in arg.substr(OFF_ARG.length()).split(",", false):
			if part.strip_edges() == OFF_NAME:
				return true
	return false


# --- the pack -------------------------------------------------------------------

## "" when the pack in *dir* is taken, else why not.
func open(dir: String) -> String:
	if not FileAccess.file_exists(dir.path_join("layout.json")):
		return "no layout.json"
	var text: String = FileAccess.get_file_as_string(dir.path_join("layout.json"))
	if text.is_empty():
		return "no layout.json"
	return use_layout(JSON.parse_string(text), dir)


## The parsed `layout.json`, checked and its art read ([method _check_pack]); "" when taken.
func use_layout(parsed: Variant, dir: String) -> String:
	var problem: String = _check_pack(parsed)
	if not problem.is_empty():
		return problem
	_dir = dir
	_layout = DictRead.as_dict(parsed)
	_scale = DictRead.as_float(_layout["scale"])
	var tiles: Dictionary = DictRead.as_dict(_layout["tiles"])
	for name: String in TILE_NAMES:
		var entry: Dictionary = DictRead.as_dict(tiles[name])
		var image: Image = _read(dir, DictRead.as_string(entry.get("file", "")))
		if image == null:
			return "tile %s cannot be read" % name
		_tiles[name] = ImageTexture.create_from_image(image)
		if name == "hazard" and _number_ok(entry.get("y_px", null)):
			_hazard_y = DictRead.as_float(entry["y_px"])
	var nine: Dictionary = DictRead.as_dict(_layout["nine"])
	for name: String in NINE_NAMES:
		var entry: Dictionary = DictRead.as_dict(nine[name])
		var image: Image = _read(dir, DictRead.as_string(entry.get("file", "")))
		if image == null:
			return "piece %s cannot be read" % name
		if image.get_width() <= 0 or image.get_height() <= 0:
			return "piece %s is empty" % name
		_nine[name] = {"tex": ImageTexture.create_from_image(image),
			"margin": _quad(entry["margin"]), "inner": _quad(entry["inner"])}
	var bay: Dictionary = DictRead.as_dict(_layout["bay"])
	for name: String in BAY_NAMES:
		var image: Image = _read(dir, DictRead.as_string(bay.get(name, "")))
		if image == null:
			return "bay piece %s cannot be read" % name
		_bay[name] = ImageTexture.create_from_image(image)
	var portraits: Dictionary = DictRead.as_dict(_layout.get("portraits", {}))
	for key: String in portraits:
		var art: Image = _read(dir, DictRead.as_string(portraits[key]))
		if art != null:
			_portraits[key.to_lower()] = ImageTexture.create_from_image(art)
	var colours: Dictionary = DictRead.as_dict(_layout["colors"])
	for name: String in COLOR_NAMES:
		var c: Array = DictRead.as_array(colours[name])
		_colours[name] = Color8(DictRead.as_int(c[0]), DictRead.as_int(c[1]), DictRead.as_int(c[2]))
	_regular = _pack_font("regular", _inter(600.0))
	_bold = _pack_font("bold", _inter(760.0))
	_body = _inter(620.0)
	return ""


static func _read(dir: String, file: String) -> Image:
	if file.is_empty():
		return null
	var path: String = dir.path_join(file)
	if not FileAccess.file_exists(path):
		return null
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	return image


static func _quad(value: Variant) -> Array[float]:
	var out: Array[float] = []
	for item: Variant in DictRead.as_array(value):
		out.append(DictRead.as_float(item))
	return out


## Every field the skin reads later, typed: a malformed pack is refused whole, never half drawn.
static func _check_pack(parsed: Variant) -> String:
	if not parsed is Dictionary:
		return "layout.json is not a JSON object"
	var layout: Dictionary = parsed
	if DictRead.as_string(layout.get("schema", "")) != SCHEMA:
		return "schema is not %s" % SCHEMA
	if not _number_ok(layout.get("scale", null)) or DictRead.as_float(layout["scale"]) < 0.5 \
			or DictRead.as_float(layout["scale"]) > 8.0:
		return "scale is not a number from 0.5 to 8"
	if not layout.get("fonts", null) is Dictionary:
		return "no fonts"
	var fonts: Dictionary = layout["fonts"]
	for style: String in FONT_STYLES:
		if typeof(fonts.get(style, null)) != TYPE_STRING:
			return "fonts.%s is not a file name" % style
	var colours: Dictionary = _dict(layout.get("colors", null))
	for name: String in COLOR_NAMES:
		if not _numbers(colours.get(name, null), 3):
			return "colors.%s is not [r, g, b]" % name
	var tiles: Dictionary = _dict(layout.get("tiles", null))
	for name: String in TILE_NAMES:
		if typeof(_dict(tiles.get(name, null)).get("file", null)) != TYPE_STRING:
			return "tiles.%s has no file" % name
	var nine: Dictionary = _dict(layout.get("nine", null))
	for name: String in NINE_NAMES:
		var entry: Dictionary = _dict(nine.get(name, null))
		if typeof(entry.get("file", null)) != TYPE_STRING:
			return "nine.%s has no file" % name
		if not _numbers(entry.get("margin", null), 4) or not _numbers(entry.get("inner", null), 4):
			return "nine.%s needs margin and inner [l, t, r, b]" % name
		for item: Variant in DictRead.as_array(entry["margin"]):
			if DictRead.as_float(item) < 0.0:
				return "nine.%s has a negative margin" % name
	var bay: Dictionary = _dict(layout.get("bay", null))
	for name: String in BAY_NAMES:
		if typeof(bay.get(name, null)) != TYPE_STRING:
			return "bay.%s has no file" % name
	return ""


static func _dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		var out: Dictionary = value
		return out
	return {}


static func _number_ok(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT]


static func _numbers(value: Variant, count: int) -> bool:
	if not value is Array:
		return false
	var items: Array = value
	if items.size() < count:
		return false
	for i: int in range(count):
		if not _number_ok(items[i]):
			return false
	return true


func _pack_font(style: String, fallback: Font) -> Font:
	var rel: String = DictRead.as_string(DictRead.as_dict(_layout["fonts"]).get(style, ""))
	var path: String = _dir.path_join(rel)
	var file: FontFile = FontFile.new()
	# load_dynamic_font may accept bytes that are no font: a face without "A" is refused.
	if not FileAccess.file_exists(path) or file.load_dynamic_font(path) != OK or not file.has_char(0x41):
		push_warning("xxi: --xxi-menu: font %s cannot be read" % path)
		return fallback
	return file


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


func _spaced(base: Font, glyph: int) -> Font:
	var key: int = base.get_instance_id() * 8 + glyph
	if _faces.has(key):
		var cached: Font = _faces[key]
		return cached
	var face: FontVariation = FontVariation.new()
	face.base_font = base
	face.spacing_glyph = glyph
	_faces[key] = face
	return face


func colour(name: String) -> Color:
	return DictRead.as_dict(_colours).get(name, Color.WHITE)


## The display face the pack carries (bold, a little tracked) -- for the screen's own labels.
func face() -> Font:
	return _spaced(_bold, 1)


## The material for the item's picture: its black ground becomes clear so the picture stands in the well's light, lifted a little;
## the colours of the picture are its own.
func item_material() -> ShaderMaterial:
	if _key_material == null:
		var shader: Shader = Shader.new()
		shader.code = "shader_type canvas_item;
uniform float lift = 1.28;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float k = smoothstep(0.02, 0.14, max(c.r, max(c.g, c.b)));
	COLOR = vec4(c.rgb * lift, c.a * k);
}
"
		_key_material = ShaderMaterial.new()
		_key_material.shader = shader
	return _key_material


## The plain face for labels and running text (Inter, mixed case): readable at play size where the tracked display face is not.
func body_face() -> Font:
	return _body if _body != null else _inter(620.0)


## The largest size from *max_px* down to *min_px* at which *text* is no wider than *width*.
func fit_px(text: String, width: float, max_px: int, min_px: int, plain: bool = false) -> int:
	var px: int = max_px
	var f: Font = body_face() if plain else face()
	while px > min_px and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px


## A label of the screen, dressed in the skin's face: [param px], colour, alignment; a soft dark shadow so it holds on the glass.
func dress(label: Label, px: int, ink: Color, h_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		v_align: VerticalAlignment = VERTICAL_ALIGNMENT_CENTER, plain: bool = false) -> void:
	label.add_theme_font_override("font", body_face() if plain else face())
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.05, 0.03, 0.85))
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.horizontal_alignment = h_align
	label.vertical_alignment = v_align
	label.autowrap_mode = TextServer.AUTOWRAP_OFF


# --- attaching ------------------------------------------------------------------

## Put the backdrop first under [param root]'s children and the overlay (key faces) over what is there; called once from
## [method UpgradeScreen.build], before the screen's own controls so those stay above the backdrop.
func attach(root: Control) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(self)
	root.move_child(self, 0)
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_over.draw.connect(_draw_over)
	root.add_child(_over)
	resized.connect(_on_resized)
	_arrange_now()


## Unit placement: the rectangle's top-left and size in the canvas's units (a zero *size* keeps the control's own).
static func place(control: Control, at: Vector2, size: Vector2 = Vector2.ZERO) -> void:
	control.anchor_left = 0.0
	control.anchor_right = 0.0
	control.anchor_top = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = at.x
	control.offset_top = at.y
	control.offset_right = at.x + size.x
	control.offset_bottom = at.y + size.y


static func place_rect(control: Control, area: Rect2) -> void:
	place(control, area.position, area.size)


# --- the layout -----------------------------------------------------------------

## The bay's width on a canvas.
static func bay_width(canvas: Vector2) -> float:
	return clampf(canvas.x * BAY_FRACTION, BAY_MIN, BAY_MAX)


## A nine-slice's `inner` in units: [left, top, right, bottom].
func inset(name: String) -> Array[float]:
	var inner: Array[float] = _inner(name)
	return [inner[0] / _scale, inner[1] / _scale, inner[2] / _scale, inner[3] / _scale]


## The whole plan for a canvas: every rectangle the skin draws or places a control in. Pure in the canvas, the two captions of the
## top bar ([method set_captions]) and the pack's insets.
func arrange(canvas: Vector2) -> Dictionary:
	var top: Rect2 = Rect2(0.0, 0.0, canvas.x, TOP_H)
	var bottom: Rect2 = Rect2(0.0, canvas.y - BOTTOM_H, canvas.x, BOTTOM_H)
	var band: Rect2 = Rect2(0.0, TOP_H, canvas.x, BAND_H)
	var body_top: float = band.end.y
	var body_h: float = maxf(bottom.position.y - body_top, 40.0)
	var bay_w: float = bay_width(canvas)
	var bay: Rect2 = Rect2(0.0, body_top, bay_w, body_h)
	var side: Rect2 = Rect2(bay_w, body_top, maxf(canvas.x - bay_w, 40.0), body_h)
	var pin: Array[float] = inset("pane") if not _nine.is_empty() else [7.2, 7.2, 7.2, 7.2]
	var bay_glass: Rect2 = _shrunk(bay, pin)
	var side_glass: Rect2 = _shrunk(side, pin)
	# The top bar: the title, then the two figures from the right (the lamp sits at the far right of the bar).
	var title: Rect2 = Rect2(TITLE_X, 0.0, maxf(canvas.x * 0.4 - TITLE_X, 40.0), TOP_H)
	var right: float = canvas.x - 44.0
	var m_value: Rect2 = Rect2(right - 34.0, 0.0, 34.0, TOP_H)
	var m_caption_w: float = _caption_width(_medals_caption) + 4.0
	var m_caption: Rect2 = Rect2(m_value.position.x - 7.0 - m_caption_w, 0.0, m_caption_w, TOP_H)
	var p_value: Rect2 = Rect2(m_caption.position.x - 18.0 - 60.0, 0.0, 60.0, TOP_H)
	var p_caption_w: float = _caption_width(_points_caption) + 4.0
	var p_caption: Rect2 = Rect2(p_value.position.x - 7.0 - p_caption_w, 0.0, p_caption_w, TOP_H)
	title.size.x = minf(title.size.x, maxf(40.0, p_caption.position.x - 8.0 - title.position.x))
	# The band: six skill boxes and the skill points left.
	var left_w: float = clampf(canvas.x * 0.23, 130.0, 190.0)
	var cell_w: float = (canvas.x - left_w) / 6.0
	var cells: Array[Rect2] = []
	for i: int in range(6):
		cells.append(Rect2(float(i) * cell_w + 2.0, band.position.y + 3.0, cell_w - 4.0, band.size.y - 6.0))
	var left_cell: Rect2 = Rect2(6.0 * cell_w + 2.0, band.position.y + 3.0, left_w - 4.0, band.size.y - 6.0)
	var icons: Array[Rect2] = []
	var numbers: Array[Rect2] = []
	for cell: Rect2 in cells:
		icons.append(Rect2(cell.position.x + 5.0, cell.position.y + 3.0, 42.0, cell.size.y - 6.0))
		numbers.append(Rect2(cell.position.x + 50.0, cell.position.y + 6.0, maxf(cell.size.x - 55.0, 12.0), cell.size.y - 12.0))
	# The bay: the roster column, then the hero column (name, the figure, his weapon and what he carries).
	var roster: Rect2 = Rect2(bay_glass.position.x + 3.0, bay_glass.position.y + 4.0, ROSTER_W, bay_glass.size.y - 8.0)
	var hero_x: float = roster.end.x + PAD
	var hero: Rect2 = Rect2(hero_x, bay_glass.position.y + 4.0, bay_glass.end.x - 3.0 - hero_x, bay_glass.size.y - 8.0)
	var name_box: Rect2 = Rect2(hero.position, Vector2(hero.size.x, HEAD_H - 4.0))
	var fig_top: float = name_box.end.y + 4.0
	var figure: Rect2 = Rect2(hero.position.x, fig_top, hero.size.x, maxf(hero.end.y - WEAPON_H - 4.0 - fig_top, 40.0))
	var window: Rect2 = Rect2(figure.position + Vector2(WINDOW_INSET, WINDOW_INSET), figure.size - Vector2(WINDOW_INSET, WINDOW_INSET) * 2.0)
	var weapon: Rect2 = Rect2(hero.position.x, figure.end.y + 4.0, hero.size.x, hero.end.y - figure.end.y - 4.0)
	var weapon_name: Rect2 = Rect2(weapon.position.x + 10.0, weapon.position.y + 3.0, weapon.size.x - 18.0, 19.0)
	var weapon_icon: Rect2 = Rect2(weapon.position.x + 10.0, weapon.position.y + 24.0, 64.0, 32.0)
	var weapon_ammo: Rect2 = Rect2(weapon_icon.end.x + 10.0, weapon.position.y + 24.0, 64.0, 32.0)
	var carried: Rect2 = Rect2(weapon.position.x + 10.0, weapon.position.y + 59.0, weapon.size.x - 18.0, weapon.size.y - 62.0)
	var rank_box: Rect2 = Rect2(window.position + Vector2(5.0, 5.0), Vector2(34.0, 34.0))
	var hp_box: Rect2 = Rect2(window.end.x - 79.0, window.position.y + 6.0, 74.0, 32.0)
	var unit_arrows: Rect2 = Rect2(window.end.x - 28.0, window.end.y - 50.0, 26.0, 44.0)
	# The item panel: its name, the turntable and the readout fields beside it, the catalogue list, the message line.
	var item_name: Rect2 = Rect2(side_glass.position.x + PAD, side_glass.position.y + 4.0, side_glass.size.x - 2.0 * PAD, 26.0)
	var well_w: float = clampf(side_glass.size.x * 0.44, WELL_MIN_W, WELL_MAX_W)
	var well: Rect2 = Rect2(side_glass.position.x + PAD, item_name.end.y + 6.0, well_w, WELL_H)
	var item_window: Rect2 = Rect2(well.position + Vector2(WINDOW_INSET, WINDOW_INSET), well.size - Vector2(WINDOW_INSET, WINDOW_INSET) * 2.0)
	var fields_x: float = well.end.x + 8.0
	var fields_w: float = maxf(side_glass.end.x - PAD - fields_x, 40.0)
	var fields: Array[Rect2] = []
	var field_w: float = (fields_w - 4.0) * 0.5
	var field_h: float = (WELL_H - 6.0) / 3.0
	for i: int in range(6):
		fields.append(Rect2(fields_x + float(i % 2) * (field_w + 4.0), well.position.y + floorf(float(i) * 0.5) * (field_h + 3.0), field_w, field_h))
	var hero_item: Rect2 = Rect2(well.position, Vector2(side_glass.end.x - PAD - well.position.x, WELL_H))
	var hero_window: Rect2 = Rect2(hero_item.position + Vector2(WINDOW_INSET, WINDOW_INSET), hero_item.size - Vector2(WINDOW_INSET, WINDOW_INSET) * 2.0)
	var item_arrows: Rect2 = Rect2(item_window.end.x - 26.0, item_window.get_center().y - 20.0, 26.0, 40.0)
	var info: Rect2 = Rect2(item_window.end.x - 22.0, item_window.end.y - 22.0, 20.0, 20.0)
	var item_arrows_info: Rect2 = Rect2(hero_window.end.x - 26.0, hero_window.get_center().y - 20.0, 26.0, 40.0)
	var info_info: Rect2 = Rect2(hero_window.end.x - 22.0, hero_window.end.y - 22.0, 20.0, 20.0)
	var message: Rect2 = Rect2(side_glass.position.x + PAD, side_glass.end.y - MESSAGE_H - 3.0, side_glass.size.x - 2.0 * PAD, MESSAGE_H)
	var list_head: Rect2 = Rect2(side_glass.position.x + PAD, well.end.y + 8.0, side_glass.size.x - 2.0 * PAD, 16.0)
	var list: Rect2 = Rect2(list_head.position.x, list_head.end.y + 3.0, list_head.size.x, maxf(message.position.y - 4.0 - list_head.end.y - 3.0, 0.0))
	return {"canvas": canvas, "top": top, "bottom": bottom, "band": band, "bay": bay, "side": side, "bay_glass": bay_glass,
		"side_glass": side_glass, "title": title, "points_caption": p_caption, "points_value": p_value,
		"medals_caption": m_caption, "medals_value": m_value, "cells": cells, "icons": icons, "numbers": numbers, "left_cell": left_cell, "roster": roster,
		"hero": hero, "name": name_box, "figure": figure, "window": window, "weapon": weapon, "weapon_icon": weapon_icon,
		"weapon_name": weapon_name, "weapon_ammo": weapon_ammo, "carried": carried, "rank": rank_box, "hp": hp_box,
		"unit_arrows": unit_arrows, "item_name": item_name, "well": well, "item_window": item_window, "fields": fields,
		"item_arrows": item_arrows, "info": info, "hero_item": hero_item, "hero_window": hero_window,
		"item_arrows_info": item_arrows_info, "info_info": info_info, "message": message, "list_head": list_head, "list": list}


static func _shrunk(rect: Rect2, by: Array[float]) -> Rect2:
	return Rect2(rect.position + Vector2(by[0], by[1]), rect.size - Vector2(by[0] + by[2], by[1] + by[3]))


func _caption_width(text: String) -> float:
	if text.is_empty() or _bold == null:
		return 90.0
	return ceilf(body_face().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, CAPTION_PX).x)


## Where the boots stand in the figure's window (the window's fraction of its height is [constant FEET_FRACTION]).
func feet_point() -> Vector2:
	var win: Rect2 = DictRead.as_dict(_plan).get("window", Rect2())
	return Vector2(win.get_center().x, win.position.y + win.size.y * FEET_FRACTION)


func plan() -> Dictionary:
	return _plan


func rect_of(key: String) -> Rect2:
	if _plan.is_empty() or not _plan.has(key):
		return Rect2()
	var found: Rect2 = _plan[key]
	return found


## The readout boxes for what is on show: the six of a weapon; an item with two readouts uses the first two of the same six, at the
## same size.
func field_boxes() -> Array[Rect2]:
	return rects_of("fields")


func rects_of(key: String) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _plan.is_empty() or not _plan.has(key):
		return out
	for item: Variant in DictRead.as_array(_plan[key]):
		var r: Rect2 = item
		out.append(r)
	return out


func canvas() -> Vector2:
	return size if size.x > 0.0 and size.y > 0.0 else canvas_size


func _on_resized() -> void:
	_arrange_now()


func _arrange_now() -> void:
	if _nine.is_empty():
		return
	var before: Dictionary = _plan
	_plan = arrange(canvas())
	queue_redraw()
	if _over != null:
		_over.queue_redraw()
	if before.is_empty() or DictRead.as_dict(before).get("canvas", Vector2.ZERO) != _plan["canvas"]:
		laid_out.emit()


## The two captions of the top bar (the screen's own strings), so the figures can be laid out from the right.
func set_captions(points: String, medals: String) -> void:
	if points == _points_caption and medals == _medals_caption:
		return
	_points_caption = points
	_medals_caption = medals
	_arrange_now()


## What the screen shows now, for what the skin draws itself: `roster` (name, rank, icon, selected), `rows` (name, cost, carried,
## affordable, selected), `left` (skill points left), `fields` (how many readout fields), `has_unit`.
func set_view(view: Dictionary) -> void:
	_view = view
	queue_redraw()
	if _over != null:
		_over.queue_redraw()


## The title label of the screen, dressed and placed in the top bar.
func adopt_title(title: Label) -> void:
	title.clip_text = true
	dress(title, fit_px(title.text, rect_of("title").size.x, TITLE_PX, 12), colour("teal"), HORIZONTAL_ALIGNMENT_LEFT)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	var box: Rect2 = rect_of("title")
	place_rect(title, box)


# --- the keys ---------------------------------------------------------------------

## The action row, in the screen's own order from the left of the bottom bar; the primary key is wider and lit, and the last key is
## pinned to the right end when the bar has room. The face is drawn by [method _draw_over] under the button; the button keeps its own
## text, sounds and action.
func lay_out_keys(row: Array[Button], primary: Button) -> void:
	_keys = row
	_primary = primary
	if row.is_empty():
		return
	var labels: Array[String] = []
	for button: Button in row:
		labels.append(button.text)
	var fit: Dictionary = key_layout(labels, row.find(primary), maxf(canvas().x, CANVAS_MIN_W))
	var key_px: int = fit["px"]
	var key_widths: PackedFloat32Array = fit["widths"]
	if not fit["fits"]:
		push_warning("xxi: menu keys: the labels %s do not fit a %d-unit row at %d px; clipping labels to keep all actions reachable" % [
			str(labels), int(maxf(canvas().x, CANVAS_MIN_W)), key_px])
	var top: float = -BOTTOM_H + (BOTTOM_H - KEY_H) * 0.5 + 1.5
	var left: float = KEY_MARGIN
	var total: float = 2.0 * KEY_MARGIN + KEY_GAP * float(row.size() - 1)
	for w: float in key_widths:
		total += w
	var pin_last: bool = canvas().x - total >= KEY_PIN_ROOM and row.size() > 1
	var none: StyleBoxEmpty = StyleBoxEmpty.new()
	for index: int in range(row.size()):
		var button: Button = row[index]
		var wide: bool = button == primary
		button.clip_text = true
		var key_w: float = key_widths[index]
		button.anchor_top = 1.0
		button.anchor_bottom = 1.0
		button.offset_top = top
		button.offset_bottom = top + KEY_H
		if pin_last and index == row.size() - 1:
			button.anchor_left = 1.0
			button.anchor_right = 1.0
			button.offset_left = -KEY_MARGIN - key_w
			button.offset_right = -KEY_MARGIN
		else:
			button.anchor_left = 0.0
			button.anchor_right = 0.0
			button.offset_left = left
			button.offset_right = left + key_w
			left += key_w + KEY_GAP
		for box: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			button.add_theme_stylebox_override(box, none)
		button.add_theme_font_override("font", _key_font())
		button.add_theme_font_size_override("font_size", key_px)
		var lit: Color = Color(0.75, 1.0, 0.84) if wide else SIGN_WHITE
		button.add_theme_color_override("font_color", lit)
		button.add_theme_color_override("font_hover_color", Color(0.9, 1.0, 0.96))
		button.add_theme_color_override("font_pressed_color", colour("label"))
		button.add_theme_color_override("font_focus_color", lit)
		button.add_theme_color_override("font_disabled_color", Color(0.59, 0.68, 0.64))
		button.add_theme_constant_override("outline_size", 0)
		if not button.draw.is_connected(_redraw_over):
			button.draw.connect(_redraw_over)
	_redraw_over()


func _redraw_over() -> void:
	if _over != null:
		_over.queue_redraw()


## The key row's label size and widths for *labels*. Each key is at least [constant KEY_W] ([constant KEY_PRIMARY_W] for the key at
## *primary_index*) and wide enough for its label plus [constant KEY_PAD] each side at the size; the size starts at [constant KEY_PX]
## and goes one down at a time (to [constant KEY_FLOOR_PX]) until the row fits *room* units. `fits` is false when it still does not
## fit at the floor. Returns `{px, widths, fits}`.
func key_layout(labels: Array[String], primary_index: int, room: float = CANVAS_MIN_W) -> Dictionary:
	var f: Font = _key_font()
	var px: int = KEY_PX
	var widths: PackedFloat32Array = PackedFloat32Array()
	var fits: bool = false
	while true:
		widths.clear()
		var total: float = 2.0 * KEY_MARGIN + KEY_GAP * float(maxi(labels.size() - 1, 0))
		for index: int in range(labels.size()):
			var longest: float = f.get_string_size(labels[index], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var least: float = KEY_PRIMARY_W if index == primary_index else KEY_W
			var key_w: float = maxf(least, ceilf(longest) + 2.0 * KEY_PAD)
			widths.append(key_w)
			total += key_w
		fits = total <= room
		if fits or px <= KEY_FLOOR_PX:
			break
		px -= 1
	if not fits and not labels.is_empty():
		# Reserve each key's minimum first, then share the spare width among long labels.
		var room_left: float = room - 2.0 * KEY_MARGIN - KEY_GAP * float(labels.size() - 1)
		var minimum: float = KEY_W * float(labels.size())
		if primary_index >= 0 and primary_index < labels.size():
			minimum += KEY_PRIMARY_W - KEY_W
		var extra: float = -minimum
		for width: float in widths:
			extra += width
		for index: int in range(widths.size()):
			var base: float = KEY_PRIMARY_W if index == primary_index else KEY_W
			var share: float = (widths[index] - base) / maxf(extra, 1.0)
			widths[index] = floorf(base * clampf(room_left / minimum, 0.0, 1.0) + share * maxf(room_left - minimum, 0.0))
	return {"px": px, "widths": widths, "fits": fits}


# --- drawing ----------------------------------------------------------------------

func _draw() -> void:
	if _nine.is_empty() or _plan.is_empty():
		return
	var full: Vector2 = _plan["canvas"]
	_tile_on(self, "steel", Rect2(Vector2.ZERO, full))
	_draw_band()
	var bay: Rect2 = _plan["bay"]
	var side: Rect2 = _plan["side"]
	var bay_glass: Rect2 = _plan["bay_glass"]
	var side_glass: Rect2 = _plan["side_glass"]
	_draw_nine("pane", bay)
	_draw_nine("pane", side)
	# The glass is near black green (the value range of the mission screen's panels is held by the frame lines, the lit headers and
	# the selected row, not by the surface): a gradient, a little grain and scan, a bloom from the top edge.
	for glass: Rect2 in [bay_glass, side_glass]:
		_fade(self, glass, GLASS_TOP, GLASS_BOT, true)
		_tile_on(self, "scan", glass)
		_tile_on(self, "grain", glass)
		_light_pane(glass)
	_draw_bay()
	_draw_side()
	var top: Rect2 = _plan["top"]
	var bottom: Rect2 = _plan["bottom"]
	_draw_nine("bar_top", top)
	_draw_nine("bar_bottom", bottom)
	_tile_on(self, "hazard", Rect2(bottom.position.x, bottom.position.y + _hazard_y / _scale, bottom.size.x,
		minf(7.0 / _scale, bottom.size.y)))
	_draw_top(top)


## Depth for the docked glass: a teal bloom from the top edge, a dark fall-off at the foot and the sides.
func _light_pane(glass: Rect2) -> void:
	if glass.size.x < 8.0 or glass.size.y < 8.0:
		return
	var clear: Color = Color(0.0, 0.0, 0.0, 0.0)
	var bloom: Color = Color(colour("teal"), 0.07)
	var rise: float = minf(glass.size.y * 0.22, 60.0)
	_fade(self, Rect2(glass.position, Vector2(glass.size.x, rise)), bloom, clear, true)
	var shade: Color = Color(0.0, 0.02, 0.014, 0.50)
	var fall: float = minf(glass.size.y * 0.24, 60.0)
	_fade(self, Rect2(glass.position.x, glass.end.y - fall, glass.size.x, fall), clear, shade, true)
	var edge: float = minf(glass.size.x * 0.07, 16.0)
	_fade(self, Rect2(glass.position, Vector2(edge, glass.size.y)), shade, clear, false)
	_fade(self, Rect2(glass.end.x - edge, glass.position.y, edge, glass.size.y), clear, shade, false)


static func _fade(canvas_item: CanvasItem, area: Rect2, a: Color, b: Color, vertical: bool) -> void:
	var pts: PackedVector2Array = PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end,
		Vector2(area.position.x, area.end.y)])
	var cols: PackedColorArray = PackedColorArray([a, a, b, b] if vertical else [a, b, b, a])
	canvas_item.draw_polygon(pts, cols)


## A dark field: near-black green with a thin teal frame and two bright corner ticks (the fight markers' bracket language).
func _dark_field(rect: Rect2, frame: float = 0.42, tick: Color = SIGN_GREEN) -> void:
	if rect.size.x < 6.0 or rect.size.y < 6.0:
		return
	_fade(self, rect, Color(0.010, 0.050, 0.038, 0.97), Color(0.003, 0.020, 0.015, 0.97), true)
	draw_rect(rect, Color(colour("teal"), frame), false, 1.0)
	var t: float = minf(7.0, minf(rect.size.x, rect.size.y) * 0.4)
	draw_rect(Rect2(rect.position, Vector2(t, 1.6)), tick)
	draw_rect(Rect2(rect.position, Vector2(1.6, t)), tick)
	draw_rect(Rect2(rect.end.x - t, rect.end.y - 1.6, t, 1.6), tick)
	draw_rect(Rect2(rect.end.x - 1.6, rect.end.y - t, 1.6, t), tick)


## A lit header: a dark field with a thin rule along its foot and a bright lead on the rule. *accent* is the family's teal, or amber
## for the description state.
func _header(rect: Rect2, accent: Color) -> void:
	_fade(self, rect, Color(0.012, 0.058, 0.044, 0.97), Color(0.004, 0.024, 0.018, 0.97), true)
	draw_rect(rect, Color(accent, 0.30), false, 1.0)
	draw_rect(Rect2(rect.position.x + 1.0, rect.end.y - 2.0, rect.size.x - 2.0, 1.0), Color(accent, 0.55))
	draw_rect(Rect2(rect.position.x + 1.0, rect.end.y - 3.0, 40.0, 2.4), accent)


## The band under the top bar: the six skill boxes and the skill-points-left box, each a dark field with the 1997 icon at size and its
## number in a field of its own.
func _draw_band() -> void:
	var cells: Array[Rect2] = rects_of("cells")
	var numbers: Array[Rect2] = rects_of("numbers")
	var tone: Color = colour("teal")
	for index: int in range(cells.size()):
		_nine_on(self, "strip", cells[index])
		_dark_field(cells[index].grow(-1.5), 0.40)
		if index < numbers.size():
			draw_rect(numbers[index], Color(0.0, 0.012, 0.009, 0.86))
			draw_rect(numbers[index], Color(tone, 0.26), false, 1.0)
	var left_cell: Rect2 = _plan["left_cell"]
	_nine_on(self, "strip", left_cell)
	_dark_field(left_cell.grow(-1.5), 0.40)
	# The segmented bar under the skill points left: ten cells, one per attainable skill point, as the 1997 bar has.
	var left: int = DictRead.as_int(_view.get("left", 0))
	var segments: int = 10
	var inner: Rect2 = Rect2(left_cell.position.x + 9.0, left_cell.end.y - 9.0, left_cell.size.x - 18.0, 3.0)
	var step: float = inner.size.x / float(segments)
	for i: int in range(segments):
		var lit: bool = i < left
		draw_rect(Rect2(inner.position.x + step * float(i), inner.position.y, step - 1.5, inner.size.y),
			SIGN_GREEN if lit else Color(tone, 0.20))


## The bay: the roster column, the name header, the lit stage of the figure (back wall, light pool, deck pad), the weapon strip.
func _draw_bay() -> void:
	var roster: Rect2 = _plan["roster"]
	var tone: Color = colour("teal")
	var name_box: Rect2 = _plan["name"]
	var figure: Rect2 = _plan["figure"]
	var weapon: Rect2 = _plan["weapon"]
	# The roster column: a docked strip of tabs.
	draw_rect(roster, Color(0.0, 0.016, 0.012, 0.72))
	draw_rect(roster, Color(tone, 0.28), false, 1.0)
	_draw_roster(roster)
	draw_rect(Rect2(roster.end.x + PAD * 0.5, roster.position.y, 1.0, roster.size.y), Color(tone, 0.22))
	_header(name_box, tone)
	_draw_stage(figure)
	_nine_on(self, "hero", figure)
	# The rank ring and the hit points sit in the window's top corners, in the mission screen's number style.
	if DictRead.as_bool(_view.get("has_unit", false)):
		_draw_rank_hp()
	# The weapon strip.
	_dark_field(weapon, 0.34, Color(tone, 0.0))
	draw_rect(Rect2(weapon.position.x, weapon.position.y, 3.0, weapon.size.y), Color(tone, 0.85))
	var carried: Rect2 = _plan["carried"]
	draw_rect(Rect2(carried.position.x, carried.position.y - 2.0, carried.size.x, 1.0), Color(tone, 0.22))


## The lit stage the live figure stands in (drawn under the 3D picture): a dark back wall with seams, a soft pool of light behind the
## figure and a cool shaft from above, a dark metal deck with a pad under the boots whose frame and corner brackets are the fight
## markers' language.
func _draw_stage(figure: Rect2) -> void:
	var window: Rect2 = _plan["window"]
	var tone: Color = colour("teal")
	var feet: Vector2 = feet_point()
	var halo: Texture2D = _bay["floor"]
	var ring: Texture2D = _bay["ring"]
	var floor_y: float = feet.y - window.size.y * 0.075
	var wall: Rect2 = Rect2(figure.position, Vector2(figure.size.x, floor_y - figure.position.y))
	var deck: Rect2 = Rect2(figure.position.x, floor_y, figure.size.x, figure.end.y - floor_y)
	# The back wall and its seams.
	_fade(self, wall, Color(0.003, 0.016, 0.014), Color(0.008, 0.034, 0.030), true)
	var cx: float = figure.get_center().x
	for k: int in [-1, 1]:
		var sx: float = cx + float(k) * figure.size.x * 0.36
		draw_rect(Rect2(sx - 0.5, wall.position.y + 4.0, 1.0, wall.size.y - 4.0), Color(tone, 0.10))
		draw_rect(Rect2(sx - 3.0, wall.position.y + 4.0, 6.0, 1.2), Color(tone, 0.28))
	draw_rect(Rect2(figure.position.x + 3.0, wall.position.y + 14.0, figure.size.x - 6.0, 1.0), Color(tone, 0.07))
	# The soft pool of light behind the figure and the cool shaft that falls through it.
	var pool_w: float = figure.size.x * 1.35
	var pool_h: float = window.size.y * 0.95
	draw_texture_rect(halo, Rect2(cx - pool_w * 0.5, window.position.y + window.size.y * 0.46 - pool_h * 0.5, pool_w, pool_h),
		false, Color(0.50, 0.90, 0.86, 0.34))
	var shaft: PackedVector2Array = PackedVector2Array([Vector2(cx - figure.size.x * 0.12, wall.position.y),
		Vector2(cx + figure.size.x * 0.12, wall.position.y), Vector2(cx + figure.size.x * 0.46, floor_y),
		Vector2(cx - figure.size.x * 0.46, floor_y)])
	var clear: Color = Color(0.5, 0.95, 0.9, 0.0)
	var lit: Color = Color(0.5, 0.95, 0.9, 0.11)
	draw_polygon(shaft, PackedColorArray([lit, lit, clear, clear]))
	# The deck: dark metal with the floor's lines running to the horizon, a rim line where the wall meets it.
	_fade(self, deck, Color(0.020, 0.036, 0.038), Color(0.003, 0.008, 0.009), true)
	draw_rect(Rect2(figure.position.x, floor_y - 0.5, figure.size.x, 1.0), Color(tone, 0.30))
	for i: int in range(-3, 4):
		var from: Vector2 = Vector2(cx + float(i) * figure.size.x * 0.34, figure.end.y)
		var to: Vector2 = Vector2(cx + float(i) * figure.size.x * 0.10, floor_y)
		draw_line(from, to, Color(tone, 0.07), 1.0)
	draw_rect(Rect2(figure.position.x, floor_y + deck.size.y * 0.36, figure.size.x, 1.0), Color(tone, 0.06))
	draw_rect(Rect2(figure.position.x, floor_y + deck.size.y * 0.72, figure.size.x, 1.0), Color(tone, 0.05))
	# The pad under the boots: glow beyond its edge, a dark plate, a thin frame, bright corner brackets, the contact shadow.
	var pw: float = minf(window.size.x * 0.70, 124.0)
	var ph: float = pw * 0.30
	var top_w: float = pw * 0.84
	draw_texture_rect(halo, Rect2(feet.x - pw * 0.78, feet.y - ph * 1.0, pw * 1.56, ph * 2.0), false, Color(tone, 0.32))
	var quad: PackedVector2Array = PackedVector2Array([Vector2(feet.x - top_w * 0.5, feet.y - ph * 0.5),
		Vector2(feet.x + top_w * 0.5, feet.y - ph * 0.5), Vector2(feet.x + pw * 0.5, feet.y + ph * 0.5),
		Vector2(feet.x - pw * 0.5, feet.y + ph * 0.5)])
	var plate_a: Color = Color(0.040, 0.070, 0.072)
	var plate_b: Color = Color(0.012, 0.026, 0.028)
	draw_polygon(quad, PackedColorArray([plate_b, plate_b, plate_a, plate_a]))
	draw_texture_rect(halo, Rect2(feet.x - pw * 0.42, feet.y - ph * 0.5, pw * 0.84, ph), false, Color(0.7, 1.0, 0.95, 0.16))
	draw_texture_rect(ring, Rect2(feet.x - pw * 0.32, feet.y - ph * 0.36, pw * 0.64, ph * 0.72), false, Color(1.0, 1.0, 1.0, 0.55))
	var frame: PackedVector2Array = quad.duplicate()
	frame.append(quad[0])
	draw_polyline(frame, Color(tone, 0.80), 1.2, true)
	for corner: int in range(4):
		var p: Vector2 = quad[corner]
		var along_x: float = -1.0 if corner == 1 or corner == 2 else 1.0
		var along_y: float = 1.0 if corner < 2 else -1.0
		var run: float = pw * 0.14
		draw_line(p, p + Vector2(run * along_x, 0.0), SIGN_GREEN, 2.2, true)
		draw_line(p, p + Vector2(0.0, ph * 0.28 * along_y), SIGN_GREEN, 2.2, true)
	draw_texture_rect(halo, Rect2(feet.x - pw * 0.20, feet.y - ph * 0.22, pw * 0.40, ph * 0.44), false, Color(0.0, 0.0, 0.0, 0.62))


## The rank in a ring and the hit points in a field with a cross and a segmented bar, in the figure window's top corners: the
## mission screen's number style (ring number, HP field).
func _draw_rank_hp() -> void:
	var rank: Rect2 = _plan["rank"]
	var hp: Rect2 = _plan["hp"]
	var tone: Color = colour("teal")
	var centre: Vector2 = rank.get_center()
	var r: float = rank.size.x * 0.5
	draw_circle(centre, r + 2.0, Color(SIGN_BACK, 0.90))
	draw_arc(centre, r, 0.0, TAU, 48, SIGN_GREEN, 2.0, true)
	draw_arc(centre, r - 4.2, 0.0, TAU, 40, Color(tone, 0.30), 1.0, true)
	draw_circle(centre, r - 4.6, Color(tone, 0.10))
	draw_rect(hp, Color(SIGN_BACK, 0.90))
	draw_rect(hp, Color(tone, 0.55), false, 1.0)
	var cross: Vector2 = Vector2(hp.position.x + 10.0, hp.position.y + (hp.size.y - 7.0) * 0.5)
	draw_rect(Rect2(cross.x - 1.5, cross.y - 5.0, 3.0, 10.0), ALERT)
	draw_rect(Rect2(cross.x - 5.0, cross.y - 1.5, 10.0, 3.0), ALERT)
	var maximum: int = clampi(DictRead.as_int(_view.get("hp_max", 0)), 0, 12)
	var points: int = clampi(DictRead.as_int(_view.get("hp", 0)), 0, maximum)
	if maximum > 0:
		var bar: Rect2 = Rect2(hp.position.x + 21.0, hp.end.y - 7.0, hp.size.x - 27.0, 3.0)
		var step: float = bar.size.x / float(maximum)
		for i: int in range(maximum):
			draw_rect(Rect2(bar.position.x + step * float(i), bar.position.y, step - 1.5, bar.size.y),
				(ALERT if points <= maximum / 2 else SIGN_GREEN) if i < points else Color(tone, 0.24))


## The portrait the pack carries for a soldier called *who* (the lower-cased name holds the key), or null.
func portrait_for(who: String) -> Texture2D:
	var low: String = who.to_lower()
	for key: String in _portraits:
		if low.contains(key):
			var tex: Texture2D = _portraits[key]
			return tex
	return null


## The squad as a docked column of tabs: the soldier's small portrait where the pack has the art, else a drawn class sign (his weapon's
## sign in a ring), then his name; the one on show lit. Display only.
func _draw_roster(area: Rect2) -> void:
	var entries: Array = DictRead.as_array(_view.get("roster", []))
	if entries.is_empty():
		return
	var f: Font = _key_font()
	var tone: Color = colour("teal")
	# A big squad (up to 30 in the pool) must not shrink the tabs to slivers: show the tabs that fit at a readable height, a window around the
	# lit one, with a small arrow where more wait above or below.
	var avail: float = area.size.y - 4.0
	var shown: int = clampi(int(floorf(avail / ROSTER_MIN_SLOT_H)), 1, entries.size())
	var cut: bool = shown < entries.size()
	if cut:
		avail -= 2.0 * ROSTER_ARROW_H
		shown = clampi(int(floorf(avail / ROSTER_MIN_SLOT_H)), 1, entries.size())
	var first: int = 0
	if cut:
		var lit_at: int = 0
		for i: int in entries.size():
			if DictRead.as_bool(DictRead.as_dict(entries[i]).get("selected", false)):
				lit_at = i
				break
		first = clampi(lit_at - shown / 2, 0, entries.size() - shown)
	var slot_h: float = minf(SLOT_H, avail / float(shown))
	var y: float = area.position.y + 2.0 + (ROSTER_ARROW_H if cut else 0.0)
	if first > 0:
		var cx: float = area.get_center().x
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 5.0, area.position.y + 8.0), Vector2(cx + 5.0, area.position.y + 8.0), Vector2(cx, area.position.y + 2.0)]), Color(tone, 0.9))
	if first + shown < entries.size():
		var cx2: float = area.get_center().x
		draw_colored_polygon(PackedVector2Array([Vector2(cx2 - 5.0, area.end.y - 8.0), Vector2(cx2 + 5.0, area.end.y - 8.0), Vector2(cx2, area.end.y - 2.0)]), Color(tone, 0.9))
	for at: int in range(first, first + shown):
		var entry: Variant = entries[at]
		var item: Dictionary = DictRead.as_dict(entry)
		var box: Rect2 = Rect2(area.position.x + 2.0, y, area.size.x - 4.0, slot_h - 3.0)
		var lit: bool = DictRead.as_bool(item.get("selected", false))
		if lit:
			_fade(self, box, Color(tone, 0.34), Color(tone, 0.14), true)
			draw_rect(box, Color(tone, 0.90), false, 1.2)
			draw_rect(Rect2(box.position.x, box.position.y, 3.0, box.size.y), SIGN_GREEN)
		else:
			_fade(self, box, Color(0.010, 0.046, 0.036, 0.9), Color(0.003, 0.018, 0.014, 0.9), true)
			draw_rect(box, Color(tone, 0.20), false, 1.0)
		var name: String = DictRead.as_string(item.get("name", ""))
		var room: float = box.size.x - 10.0
		var px: int = 14
		while px > 10 and f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			px -= 1
		var plate: Rect2 = Rect2(box.position.x + 5.0, box.position.y + 5.0, box.size.x - 10.0, maxf(box.size.y - float(px) - 13.0, 14.0))
		_draw_sign(plate, name, item.get("icon", null), lit)
		if f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
			while not name.is_empty() and f.get_string_size(name + "...", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
				name = name.left(name.length() - 1)
			name += "..."
		var extent: Vector2 = f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var base: float = box.end.y - 5.0
		draw_string(f, Vector2(box.get_center().x - extent.x * 0.5 + 1.0, base + 1.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.0, 0.05, 0.03, 0.8))
		draw_string(f, Vector2(box.get_center().x - extent.x * 0.5, base), name, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
			SIGN_WHITE if lit else Color(0.78, 0.96, 0.88))
		y += slot_h


## The plate of one tab: the soldier's portrait (cropped to fill) or, where the pack has none, the class sign.
func _draw_sign(plate: Rect2, who: String, picture: Variant, lit: bool) -> void:
	var tone: Color = colour("teal")
	draw_rect(plate, Color(0.0, 0.016, 0.012, 1.0))
	var art: Texture2D = portrait_for(who)
	if art != null:
		var want: float = plate.size.x / plate.size.y
		var have: float = float(art.get_width()) / float(art.get_height())
		var src: Rect2 = Rect2(Vector2.ZERO, art.get_size())
		if have > want:
			src.size.x = art.get_height() * want
			src.position.x = (art.get_width() - src.size.x) * 0.5
		else:
			src.size.y = art.get_width() / want
			src.position.y = 0.0
		draw_texture_rect_region(art, plate, src, Color(1.0, 1.0, 1.0, 1.0 if lit else 0.82))
	else:
		var halo: Texture2D = _bay["floor"]
		draw_texture_rect(halo, plate.grow_individual(plate.size.x * 0.1, plate.size.y * 0.2, plate.size.x * 0.1, plate.size.y * 0.2), false,
			Color(tone, 0.55 if lit else 0.34))
		if picture is Texture2D:
			var tex: Texture2D = picture
			var k: float = minf((plate.size.x - 6.0) / tex.get_width(), (plate.size.y - 6.0) / tex.get_height())
			var shown: Vector2 = tex.get_size() * k
			draw_texture_rect(tex, Rect2(plate.get_center() - shown * 0.5, shown), false, Color(1.9, 1.9, 1.9, 1.0 if lit else 0.9))
		var t: float = 6.0
		for corner: int in range(4):
			var p: Vector2 = plate.position + Vector2(plate.size.x if corner % 2 == 1 else 0.0, plate.size.y if corner >= 2 else 0.0)
			var dx: float = -1.0 if corner % 2 == 1 else 1.0
			var dy: float = -1.0 if corner >= 2 else 1.0
			draw_line(p + Vector2(0.0, dy * 0.8), p + Vector2(dx * t, dy * 0.8), Color(SIGN_GREEN, 0.9 if lit else 0.6), 1.6)
			draw_line(p + Vector2(dx * 0.8, 0.0), p + Vector2(dx * 0.8, dy * t), Color(SIGN_GREEN, 0.9 if lit else 0.6), 1.6)
	draw_rect(plate, Color(tone, 0.34 if lit else 0.22), false, 1.0)


## The item panel: the lit well with its frame, the readout fields, the catalogue list with its rule.
func _draw_side() -> void:
	var tone: Color = colour("teal")
	var item_name: Rect2 = _plan["item_name"]
	var well: Rect2 = _plan["well"]
	var message: Rect2 = _plan["message"]
	var head: Rect2 = _plan["list_head"]
	var info: bool = DictRead.as_bool(_view.get("info", false))
	_header(item_name, AMBER if info else tone)
	var hero: Rect2 = _plan["hero_item"] if info else well
	var window: Rect2 = _plan["hero_window"] if info else _plan["item_window"]
	draw_rect(hero, WELL)
	_fade(self, hero, Color(0.004, 0.022, 0.018), Color(0.001, 0.008, 0.007), true)
	if not info:
		# The item stands in a pool of light with a faint cool shaft over it.
		var halo: Texture2D = _bay["floor"]
		var centre: Vector2 = window.get_center()
		draw_texture_rect(halo, Rect2(centre.x - window.size.x * 0.62, centre.y - window.size.y * 0.72, window.size.x * 1.24,
			window.size.y * 1.44), false, Color(0.55, 0.92, 0.88, 0.36))
		var shaft: PackedVector2Array = PackedVector2Array([Vector2(centre.x - window.size.x * 0.10, window.position.y),
			Vector2(centre.x + window.size.x * 0.10, window.position.y), Vector2(centre.x + window.size.x * 0.40, window.end.y),
			Vector2(centre.x - window.size.x * 0.40, window.end.y)])
		var lit: Color = Color(0.5, 0.95, 0.9, 0.09)
		var clear: Color = Color(0.5, 0.95, 0.9, 0.0)
		draw_polygon(shaft, PackedColorArray([lit, lit, clear, clear]))
		draw_rect(Rect2(window.position.x + 4.0, window.end.y - 3.0, window.size.x - 8.0, 1.0), Color(tone, 0.22))
	_nine_on(self, "hero", hero)
	var fields: Array[Rect2] = field_boxes()
	var count: int = DictRead.as_int(_view.get("fields", 0))
	for i: int in range(mini(count, fields.size())):
		_dark_field(fields[i], 0.40)
	# The list's header rule, then the rows.
	draw_rect(Rect2(head.position.x, head.end.y, head.size.x, 1.2), Color(tone, 0.50))
	draw_rect(Rect2(head.position.x, head.end.y - 0.6, 40.0, 3.0), tone)
	_draw_list()
	draw_rect(Rect2(message.position.x, message.position.y - 1.0, message.size.x, 1.0), Color(tone, 0.20))


## Where [method _draw_list] put each row: [code]index -> Rect2[/code], only the rows that are on show.
func list_boxes() -> Dictionary:
	var boxes: Dictionary = {}
	var area: Rect2 = _plan["list"]
	var rows: Array = DictRead.as_array(_view.get("rows", []))
	if rows.is_empty() or area.size.y < ROW_H:
		return boxes
	var row_h: float = clampf((area.size.y + ROW_GAP) / float(rows.size()) - ROW_GAP, ROW_H, ROW_H_MAX)
	var fit: int = maxi(floori((area.size.y + ROW_GAP) / (row_h + ROW_GAP)), 1)
	var at: int = 0
	for i: int in range(rows.size()):
		if DictRead.as_bool(DictRead.as_dict(rows[i]).get("selected", false)):
			at = i
			break
	var first: int = clampi(at - (fit >> 1), 0, maxi(rows.size() - fit, 0))
	var y: float = area.position.y
	for i: int in range(first, mini(first + fit, rows.size())):
		boxes[i] = Rect2(area.position.x, y, area.size.x, row_h)
		y += row_h + ROW_GAP
	return boxes


## The catalogue of the kind on show, one row for each: a sign for its state (a ring when he carries it, filled when he can buy it,
## dim when he cannot), the name and the cost; the item on show lit as a plate. As many rows as fit are drawn around that one.
func _draw_list() -> void:
	var area: Rect2 = _plan["list"]
	var rows: Array = DictRead.as_array(_view.get("rows", []))
	if rows.is_empty() or area.size.y < ROW_H:
		return
	var f: Font = face()
	var tone: Color = colour("teal")
	# A short list is given the room: the rows grow (to ROW_H_MAX) so the pane is not left half empty.
	var row_h: float = clampf((area.size.y + ROW_GAP) / float(rows.size()) - ROW_GAP, ROW_H, ROW_H_MAX)
	var row_px: int = ROW_BIG_PX if row_h >= 31.0 else ROW_PX
	var fit: int = maxi(floori((area.size.y + ROW_GAP) / (row_h + ROW_GAP)), 1)
	var at: int = 0
	for i: int in range(rows.size()):
		if DictRead.as_bool(DictRead.as_dict(rows[i]).get("selected", false)):
			at = i
			break
	var first: int = clampi(at - (fit >> 1), 0, maxi(rows.size() - fit, 0))
	var y: float = area.position.y
	for i: int in range(first, mini(first + fit, rows.size())):
		var row: Dictionary = DictRead.as_dict(rows[i])
		var box: Rect2 = Rect2(area.position.x, y, area.size.x, row_h)
		var lit: bool = DictRead.as_bool(row.get("selected", false))
		var carried: bool = DictRead.as_bool(row.get("carried", false))
		var affordable: bool = DictRead.as_bool(row.get("affordable", false))
		if lit:
			_fade(self, box, Color(tone, 0.36), Color(tone, 0.12), false)
			draw_rect(box, Color(tone, 0.85), false, 1.2)
			draw_rect(Rect2(box.position.x, box.position.y, 3.5, box.size.y), SIGN_GREEN)
		else:
			draw_rect(box, Color(0.0, 0.016, 0.012, 0.50))
			draw_rect(Rect2(box.position.x, box.end.y - 0.5, box.size.x, 1.0), Color(tone, 0.12))
		var ink: Color = SIGN_WHITE if lit else (Color(0.78, 0.96, 0.88) if affordable or carried else Color(0.50, 0.62, 0.56))
		var centre: Vector2 = Vector2(box.position.x + 14.0, box.get_center().y)
		draw_circle(centre, 6.4, Color(SIGN_BACK, 0.85))
		if carried:
			draw_arc(centre, 4.6, 0.0, TAU, 28, SIGN_GREEN, 1.8, true)
		elif affordable:
			draw_circle(centre, 3.6, SIGN_GREEN)
		else:
			draw_arc(centre, 3.6, 0.0, TAU, 28, ALERT, 1.5, true)
		var cost: String = str(DictRead.as_int(row.get("cost", 0)))
		var cost_w: float = f.get_string_size(cost, HORIZONTAL_ALIGNMENT_LEFT, -1, row_px).x
		var name: String = DictRead.as_string(row.get("name", ""))
		var room: float = box.size.x - 28.0 - cost_w - 14.0
		var px: int = fit_px(name, room, row_px, 11)
		var base: float = box.get_center().y + (f.get_ascent(px) - f.get_descent(px)) * 0.5
		draw_string(f, Vector2(box.position.x + 27.0, base + 1.0), name, HORIZONTAL_ALIGNMENT_LEFT, room, px, Color(0.0, 0.05, 0.03, 0.8))
		draw_string(f, Vector2(box.position.x + 26.0, base), name, HORIZONTAL_ALIGNMENT_LEFT, room, px, ink)
		var cost_ink: Color = ink if affordable or carried or lit else ALERT
		draw_string(f, Vector2(box.end.x - 8.0 - cost_w, base), cost, HORIZONTAL_ALIGNMENT_LEFT, -1, row_px, cost_ink)
		y += row_h + ROW_GAP


func _draw_top(top: Rect2) -> void:
	var cy: float = top.size.y * 0.5
	# The lamp in the right field.
	var lamp: Vector2 = Vector2(top.size.x - 28.0, cy)
	draw_circle(lamp, 5.2, Color(0.0, 0.0, 0.0, 0.55))
	draw_circle(lamp, 4.2, colour("teal").darkened(0.35))
	draw_circle(lamp, 2.7, colour("teal"))
	draw_circle(lamp + Vector2(-0.9, -0.9), 1.0, Color(0.9, 1.0, 0.96, 0.9))


## Over the rest: the key faces.
func _draw_over() -> void:
	if _over == null or _plan.is_empty() or _nine.is_empty():
		return
	for button: Button in _keys:
		if is_instance_valid(button):
			_draw_key(button)


func _tile_on(canvas_item: CanvasItem, name: String, area: Rect2) -> void:
	var tex: Texture2D = _tiles[name]
	var tile: Vector2 = tex.get_size() / _scale
	var y: float = area.position.y
	while y < area.end.y - 0.01:
		var h: float = minf(tile.y, area.end.y - y)
		var x: float = area.position.x
		while x < area.end.x - 0.01:
			var w: float = minf(tile.x, area.end.x - x)
			canvas_item.draw_texture_rect_region(tex, Rect2(x, y, w, h), Rect2(0.0, 0.0, w * _scale, h * _scale))
			x += tile.x
		y += tile.y


func _inner(name: String) -> Array[float]:
	return DictRead.as_dict(_nine[name])["inner"]


func _draw_nine(name: String, rect: Rect2, state_tex: Texture2D = null) -> void:
	_nine_on(self, name, rect, state_tex)


## A nine-slice: the corners at their own size, the edges and the centre stretched.
func _nine_on(canvas_item: CanvasItem, name: String, rect: Rect2, state_tex: Texture2D = null) -> void:
	var entry: Dictionary = DictRead.as_dict(_nine[name])
	var tex: Texture2D = state_tex if state_tex != null else entry["tex"]
	var m: Array[float] = entry["margin"]
	var tw: float = tex.get_width()
	var th: float = tex.get_height()
	var l: float = m[0] / _scale
	var t: float = m[1] / _scale
	var r: float = m[2] / _scale
	var b: float = m[3] / _scale
	var kx: float = minf(1.0, rect.size.x / maxf(l + r, 0.001))
	var ky: float = minf(1.0, rect.size.y / maxf(t + b, 0.001))
	l *= kx
	r *= kx
	t *= ky
	b *= ky
	var xs: Array[float] = [rect.position.x, rect.position.x + l, rect.end.x - r, rect.end.x]
	var ys: Array[float] = [rect.position.y, rect.position.y + t, rect.end.y - b, rect.end.y]
	var sx: Array[float] = [0.0, m[0], tw - m[2], tw]
	var sy: Array[float] = [0.0, m[1], th - m[3], th]
	for j: int in range(3):
		for i: int in range(3):
			var dst: Rect2 = Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
			var src: Rect2 = Rect2(sx[i], sy[j], sx[i + 1] - sx[i], sy[j + 1] - sy[j])
			if dst.size.x <= 0.0 or dst.size.y <= 0.0 or src.size.x <= 0.0 or src.size.y <= 0.0:
				continue
			canvas_item.draw_texture_rect_region(tex, dst, src)


func _key_font() -> Font:
	return _bold if _bold != null else ThemeDB.fallback_font


func _draw_key(button: Button) -> void:
	if not button.visible:
		return
	var fill: Color = Color(0.075, 0.26, 0.18) if button == _primary else Color(0.018, 0.068, 0.052, 0.98)
	var edge: Color = Color(0.46, 0.95, 0.70) if button == _primary else Color(0.42, 0.66, 0.52, 0.60)
	match button.get_draw_mode():
		BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED:
			fill = Color(0.03, 0.15, 0.11)
			edge = SIGN_GREEN
		BaseButton.DRAW_HOVER:
			fill = Color(0.10, 0.33, 0.24)
			edge = SIGN_GREEN
		BaseButton.DRAW_DISABLED:
			fill = Color(0.03, 0.055, 0.047, 0.94)
			edge = Color(0.42, 0.66, 0.52, 0.29)
	if button.has_focus() and not button.disabled:
		edge = SIGN_WHITE
	var box: Rect2 = Rect2(button.position, button.size)
	_over.draw_rect(box, fill)
	_over.draw_rect(box.grow(-0.5), edge, false, 1.0)
