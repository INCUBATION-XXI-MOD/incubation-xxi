class_name XxiMapSkin
extends Control

## Sprint 141 (a trial, the XXI path only, OFF by default): the campaign map ("Main Map") as one composed screen in the mission
## screen's skin -- worn steel bars, dark green glass, the pack's display faces -- instead of the 1997 plate.
##
## **Presentation only.** [CampaignMapScreen] keeps every control and string it has (title, equipment-points line, the pointed-at
## location's name, the `B` box, the four keys with their sounds, actions and the End game question) and its input: a click on a
## location is still [method CampaignMapScreen.world_click]. This node draws what stands behind and over them and says where
## they go ([method arrange]). Nothing here connects to a signal that decides anything and no text is changed.
##
## **Layout.** Everything is docked edge to edge, as the mission screen is: a top bar across the width, a bottom bar with the
## keys, and between them the map -- the chain's own 3D map, seen through a lit frame, with its own colours (a shader over the
## window adds only a gentle contrast lift and a soft vignette) -- and on the right a docked glass panel: the equipment-points
## figure in its own field, the focus location's 1997 band badge picture, and the list of open locations, the focus one lit (sprint 145
## round 4: no header over the picture repeating the lit row's name) (the End game question takes the figure's place in the dialog). The canvas is the engine's units (640x480 at 4:3, wider
## at 16:9); the art is authored at `scale` px per unit and drawn at unit size.
##
## **The locations.** 1997 draws only the OPEN locations (state 3: a 17x17 ring) and names the one under the pointer; locked
## and finished locations are not drawn at all, so there is no such state to show and none is invented. Each open location is
## one lit sign of one shape (backing disc, bold ring, core); the focus location (the pointed-at one, else the first) is larger,
## whiter and pulses slowly, the pointed-at one carries its name tag. The kind of a location is told, as in 1997, by the picture
## raised on hover, which the panel shows.
##
## `--xxi-map=DIR` turns it on, with `--hd` (the XXI path) and under the ENHANCED preset only (the caller asks
## [method GraphicsMode.shadows]); `--xxi-off=map` turns it off alone.

const ARG: String = "--xxi-map="
const OFF_ARG: String = "--xxi-off="
const OFF_NAME: String = "map"
const SCHEMA: String = "xxi.map/1"
const INTER_PATH: String = "res://game/overlay/fonts/Inter.woff2"
const NINE_NAMES: Array[String] = ["bar_top", "bar_bottom", "pane", "hero", "strip", "card", "header", "key_normal",
	"key_hover", "key_pressed", "key_disabled", "keyp_normal", "keyp_hover", "keyp_pressed", "keyp_disabled"]
const TILE_NAMES: Array[String] = ["steel", "scan", "hazard", "grain"]
const COLOR_NAMES: Array[String] = ["teal", "soft", "label", "dim", "body"]
const FONT_STYLES: Array[String] = ["regular", "bold", "stencil"]
const MARKER_NAMES: Array[String] = ["glow", "halo"]

## Plan numbers, in units (480 high).
const TOP_H: float = 30.0
const BOTTOM_H: float = 40.0
const PANEL_FRACTION: float = 0.29
const PANEL_MIN: float = 176.0
const PANEL_MAX: float = 232.0
## The lit frame's glass starts this far inside the frame (hero9 `inner` 14 px at scale 2.5).
const WINDOW_INSET: float = 5.6
const PANEL_PAD: float = 6.0
const WELL_ASPECT_MAX: float = 1.0
## Sprint 145 round 2: every functional caption of the map (the nameplate's name and its action line, the panel's location title, the index
## rows, the equipment-points label) is set in the body face (Inter, [method _label_face]) at this ONE size. The 1997 display face is narrow
## and spaced small-caps: 19 units of it read as 14 of an ordinary face, so one 15-unit size is larger than any of them was, in every
## place, and nothing shrinks to fit (a long name wraps instead). Only the big figure keeps the display face.
const BODY_PX: int = 15
## The index of open locations: rows with room, a long name wraps to a second line.
const ROW_H: float = 24.0
const ROW_PX: int = BODY_PX
const ROW_FLOOR_PX: int = BODY_PX
const ROW_GAP: float = 3.0
## Vertical padding of a row around its text (units).
const ROW_PAD: float = 6.0
const TAG_PX: int = BODY_PX
const TAG_SUB_PX: int = BODY_PX
const STRIP_H: float = 52.0
const FIGURE_PX: int = 28
const LABEL_PX: int = BODY_PX
## The `B` box, over the map as 1997 raises it (200x300 units there), on a glass card.
const WELL_GAP: float = 8.0
const SHORT_W: float = 214.0
const SHORT_H: float = 300.0
const SHORT_PAD: float = 5.0

const TITLE_PX: int = 19
const TITLE_X: float = 66.0
const NAME_PX: int = BODY_PX
const NAME_FLOOR_PX: int = BODY_PX
const CAPTION_PX: int = 13
const SHORT_PX: int = 14
const BAR_PX: int = 14
## Sprint 145 round 4: the bottom keys are set in the body face (Inter, [method _label_face]) at the body size, like every other caption.
const KEY_PX: int = BODY_PX
const KEY_H: float = 30.4
const KEY_W: float = 92.0
const KEY_PRIMARY_W: float = 150.0
const KEY_PAD: float = 14.0
const KEY_FLOOR_PX: int = 10
const CANVAS_MIN_W: float = 640.0
const KEY_GAP: float = 6.0
const KEY_MARGIN: float = 10.0
const ALERT: Color = Color(1.0, 0.45, 0.36)
const WELL: Color = Color(0.012, 0.045, 0.035)

## The signs.
const SIGN_R: float = 15.0
## Sprint 145 round 2: an alternate destination is ONE hollow ring of this radius and [constant SIGN_RING_W] stroke (a dark outline behind it
## keeps it legible on bright sky); only the active sign ([method focus]: the hovered one, else the first) is the filled bullseye.
## Round 4 (critic R2 pass 2: rings lost on the dark city): a dark halo outside the stroke and a dark glass inside it (no core, no bloom:
## still hollow beside the bullseye), a light hairline on the stroke's inner edge, four short ticks and a soft glow.
const SIGN_RING_R: float = 14.0
const SIGN_RING_W: float = 3.0
const SIGN_RING_TICK: float = 4.5
const SIGN_BLOOM: float = 46.0
const SIGN_HOT: float = 1.25
const SIGN_GREEN: Color = Color(0.46, 1.0, 0.74)
const SIGN_WHITE: Color = Color(0.92, 1.0, 0.97)
const SIGN_BACK: Color = Color(0.0, 0.035, 0.025)
const PULSE_SECONDS: float = 2.2
## Sprint 145 (whole-campaign check): two locations whose signs would sit closer than SIGN_APART units are drawn apart (each sign moves half
## the shortfall, with a thin leader to the true place), and every sign is kept SIGN_EDGE inside the picture window so its ring is never cut by
## the frame; a location whose true place lies outside the window (four missions: the drawbridge, a point behind the list) is drawn at the edge
## with an arrow toward it instead of not at all.
const SIGN_APART: float = 54.0
const SIGN_EDGE: float = 28.0
## The End game question as a dialog over the map (units).
const DIALOG_W: float = 300.0
const DIALOG_H: float = 122.0
const DIALOG_PX: int = 17
const AMBER: Color = Color(1.0, 0.74, 0.30)
const PING_SECONDS: float = 2.6
const BAND_BASE: int = 0
const BAND_DIALOGUE: int = 1
const BAND_BATTLE: int = 2
## Our own band pictures (12-26), `<hd>/ui/map_badges/<band>.png`, shown instead of the enlarged 1997 badge; frame colour per band.
const PICTURE_DIR: String = "ui/map_badges"
const PICTURE_FRAMES: Array[Color] = [Color(0.20, 0.90, 0.75), Color(0.35, 0.95, 0.35), Color(1.0, 0.74, 0.30)]

## The grade over the map window (reads the 3D already drawn; no pixel of the pack is behind it). The picture keeps its own colours
## (the 1997 city's warm sky against cold dark buildings is this screen's mood): a gentle contrast lift, a touch of colour and a soft
## vignette; no tint, no scan lines, no grid. Green belongs to the frame, the panel, the keys and the signs.
const GRADE: String = "shader_type canvas_item;
" 	+ "uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
" 	+ "uniform vec2 rect_units = vec2(480.0, 400.0);
" 	+ "uniform float gain = 1.07;
uniform float gamma = 0.97;
uniform float contrast = 0.22;
" 	+ "uniform float saturation = 1.10;
uniform float vignette = 0.34;
" 	+ "void fragment() {
" 	+ "	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
" 	+ "	c = pow(max(c, vec3(0.0)), vec3(gamma)) * gain;
" 	+ "	c = clamp(c, 0.0, 1.0);
" 	+ "	c = mix(c, c * c * (3.0 - 2.0 * c), contrast);
" 	+ "	float l = dot(c, vec3(0.299, 0.587, 0.114));
" 	+ "	c = mix(vec3(l), c, saturation);
" 	+ "	vec2 q = UV * 2.0 - 1.0;
" 	+ "	c *= 1.0 - vignette * smoothstep(0.55, 1.35, length(q * vec2(0.92, 1.0)));
" 	+ "	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
"

## The canvas the screen has, in units. The caller sets it from the viewport before the screen is built; it follows the node's own size
## once the node has one.
var canvas_size: Vector2 = Vector2(640.0, 480.0)
## location id -> its place on the canvas, in units (the caller answers from the 3D camera); empty = no signs.
var point_source: Callable = Callable()

signal laid_out

var _dir: String = ""
var _layout: Dictionary = {}
var _scale: float = 2.5
var _nine: Dictionary = {}
var _tiles: Dictionary = {}
var _colours: Dictionary = {}
var _markers: Dictionary = {}
var _regular: Font = null
var _bold: Font = null
var _body: Font = null
var _label: Font = null
var _hazard_y: float = 2.0
var _plan: Dictionary = {}
## Canvas positions from the last overlay draw, after clamping and separation.
var _shown_signs: Dictionary = {}
var _keys: Array[Button] = []
var _primary: Button = null
var _over: Control = null
var _grade: ColorRect = null
var _grade_material: ShaderMaterial = null
var _title: Label = null
var _caption: Label = null
var _name: Label = null
var _short: Control = null
var _ids: PackedInt32Array = PackedInt32Array()
var _bands: Dictionary = {}
var _names: Dictionary = {}
var _hovered: int = -1
var _badge: Texture2D = null
## id -> the 1997 band badge picture, cut to its photo and enlarged (what the panel shows for that location).
var _pictures: Dictionary = {}
var _crops: Dictionary = {}
## band -> our own picture (empty when the override tree has none).
var _own_pictures: Dictionary = {}
var _alert: bool = false
var _clock: float = 0.0
var _enlarged: Dictionary = {}
var _faces: Dictionary = {}
var _short_content: float = -1.0
## The equipment-points line as the screen last said it (the caption label carries the End game question while that is asked).
var _points_text: String = ""


# --- the switch -----------------------------------------------------------------

## The skin `--xxi-map=` asks for, or null: none named, no `--hd` (the 1997 path and the plain remake never see it), named
## off by `--xxi-off=map`, or a pack that cannot be read (a warning, nothing attached).
static func from_args(args: PackedStringArray, hd_dir: String) -> XxiMapSkin:
	var dir: String = dir_from_args(args)
	if dir.is_empty() or is_off(args):
		return null
	if hd_dir.is_empty():
		push_warning("xxi: --xxi-map needs --hd; ignored")
		return null
	var skin: XxiMapSkin = XxiMapSkin.new()
	var error: String = skin.open(dir)
	if not error.is_empty():
		push_warning("xxi: --xxi-map=%s: %s; ignored" % [dir, error])
		skin.free()
		return null
	skin.load_own_pictures(hd_dir)
	return skin


## The pack folder `--xxi-map=` names (the last one wins), or "".
static func dir_from_args(args: PackedStringArray) -> String:
	var out: String = ""
	for arg: String in args:
		if arg.begins_with(ARG):
			out = arg.substr(ARG.length())
	return out


## Whether any `--xxi-off=` lists the map.
static func is_off(args: PackedStringArray) -> bool:
	for arg: String in args:
		if not arg.begins_with(OFF_ARG):
			continue
		for part: String in arg.substr(OFF_ARG.length()).split(",", false):
			if part.strip_edges() == OFF_NAME:
				return true
	return false


# --- the pack -------------------------------------------------------------------

## Read the band pictures of [constant PICTURE_DIR] under *hd_dir*; a missing one leaves that band on the 1997 badge.
func load_own_pictures(hd_dir: String) -> void:
	_own_pictures.clear()
	for band: int in [BAND_BASE, BAND_DIALOGUE, BAND_BATTLE]:
		var image: Image = _read(hd_dir, PICTURE_DIR.path_join("%d.png" % band))
		if image != null:
			_own_pictures[band] = ImageTexture.create_from_image(image)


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
	var markers: Dictionary = DictRead.as_dict(_layout["markers"])
	for name: String in MARKER_NAMES:
		var image: Image = _read(dir, DictRead.as_string(markers.get(name, "")))
		if image == null:
			return "marker %s cannot be read" % name
		_markers[name] = ImageTexture.create_from_image(image)
	var colours: Dictionary = DictRead.as_dict(_layout["colors"])
	for name: String in COLOR_NAMES:
		var c: Array = DictRead.as_array(colours[name])
		_colours[name] = Color8(DictRead.as_int(c[0]), DictRead.as_int(c[1]), DictRead.as_int(c[2]))
	_regular = _pack_font("regular", _inter(600.0))
	_bold = _pack_font("bold", _inter(760.0))
	_body = _inter(560.0)
	_label = _inter(640.0)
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
	var markers: Dictionary = _dict(layout.get("markers", null))
	for name: String in MARKER_NAMES:
		if typeof(markers.get(name, null)) != TYPE_STRING:
			return "markers.%s has no file" % name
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
		push_warning("xxi: --xxi-map: font %s cannot be read" % path)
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


## The body face the map's functional captions are set in (Inter, a touch heavier than the briefing body so it holds on the glass).
func _label_face() -> Font:
	return _label if _label != null else _inter(640.0)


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


# --- attaching ------------------------------------------------------------------

## Put the backdrop first under [param root]'s children, then the grade over the map window and the overlay (signs, lit frame);
## called once from [method CampaignMapScreen.build], before the screen's own controls so those stay above all three.
func attach(root: Control) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(self)
	root.move_child(self, 0)
	_grade = ColorRect.new()
	_grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = Shader.new()
	shader.code = GRADE
	_grade_material = ShaderMaterial.new()
	_grade_material.shader = shader
	_grade.material = _grade_material
	root.add_child(_grade)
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


# --- the layout -----------------------------------------------------------------

## The panel's width on a canvas.
static func panel_width(canvas: Vector2) -> float:
	return clampf(canvas.x * PANEL_FRACTION, PANEL_MIN, PANEL_MAX)


## The map frame: between the bars, left of the panel.
static func frame_for(canvas: Vector2) -> Rect2:
	return Rect2(0.0, TOP_H, maxf(canvas.x - panel_width(canvas), 8.0), maxf(canvas.y - TOP_H - BOTTOM_H, 8.0))


## The hole the 3D shows through: the frame less the lit rim's inset, in canvas units. Pure.
static func window_for(canvas: Vector2) -> Rect2:
	var frame: Rect2 = frame_for(canvas)
	return Rect2(frame.position + Vector2(WINDOW_INSET, WINDOW_INSET), frame.size - Vector2(WINDOW_INSET, WINDOW_INSET) * 2.0)


## The hole as the 1997 plate's own units (a fraction of the canvas times the 640x480 plate), which is what the screen's
## [method CampaignScreen.plate_window] and the pointer test of [SliceMain] speak.
static func window_in_plate(canvas: Vector2, plate: Vector2) -> Rect2:
	var win: Rect2 = window_for(canvas)
	if canvas.x <= 0.0 or canvas.y <= 0.0:
		return Rect2()
	return Rect2(win.position.x / canvas.x * plate.x, win.position.y / canvas.y * plate.y,
		win.size.x / canvas.x * plate.x, win.size.y / canvas.y * plate.y)


## A nine-slice's `inner` in units: [left, top, right, bottom].
func inset(name: String) -> Array[float]:
	var inner: Array[float] = _inner(name)
	return [inner[0] / _scale, inner[1] / _scale, inner[2] / _scale, inner[3] / _scale]


## The whole plan for a canvas: every rectangle the skin draws or places a control in. Pure in the canvas (and the pack's insets).
func arrange(canvas: Vector2, short_content: float = -1.0) -> Dictionary:
	var panel_w: float = panel_width(canvas)
	var frame: Rect2 = frame_for(canvas)
	var window: Rect2 = window_for(canvas)
	var panel: Rect2 = Rect2(canvas.x - panel_w, TOP_H, panel_w, frame.size.y)
	var top: Rect2 = Rect2(0.0, 0.0, canvas.x, TOP_H)
	var bottom: Rect2 = Rect2(0.0, canvas.y - BOTTOM_H, canvas.x, BOTTOM_H)
	var pin: Array[float] = inset("pane") if not _nine.is_empty() else [7.2, 7.2, 7.2, 7.2]
	var glass: Rect2 = Rect2(panel.position + Vector2(pin[0], pin[1]), panel.size - Vector2(pin[0] + pin[2], pin[1] + pin[3]))
	var strip: Rect2 = Rect2(glass.position + Vector2(4.0, 4.0), Vector2(glass.size.x - 8.0, STRIP_H))
	var name_w: float = glass.size.x - 2.0 * PANEL_PAD - 4.0
	# Round 4: no header (it repeated the lit row of the list); the box only holds the screen's own clear name label, zero high.
	var name_box: Rect2 = Rect2(glass.position.x + PANEL_PAD + 2.0, strip.end.y + 8.0, name_w, 0.0)
	var rule_y: float = name_box.end.y + 2.0
	var well_w: float = glass.size.x - 2.0 * PANEL_PAD
	var well_top: float = rule_y + WELL_GAP
	# The list asks for the room its rows need (at most 75% of what is left); the picture takes the rest, up to its aspect.
	var left_over: float = glass.end.y - PANEL_PAD - well_top
	var want: float = _list_want(well_w)
	var well_h: float = clampf(left_over - minf(want, left_over * 0.75) - WELL_GAP, 40.0, well_w * WELL_ASPECT_MAX)
	var well: Rect2 = Rect2(glass.position.x + PANEL_PAD, well_top, well_w, well_h)
	var list_top: float = well.end.y + WELL_GAP
	var list: Rect2 = Rect2(glass.position.x + PANEL_PAD, list_top, well_w, maxf(glass.end.y - PANEL_PAD - list_top, 0.0))
	var dialog: Rect2 = Rect2(window.position + (window.size - Vector2(DIALOG_W, DIALOG_H)) * 0.5, Vector2(DIALOG_W, DIALOG_H))
	var card_w: float = minf(SHORT_W, window.size.x - 24.0)
	var card_h: float = minf(SHORT_H, window.size.y - 24.0)
	var cin: Array[float] = inset("card") if not _nine.is_empty() else [4.4, 4.4, 4.4, 4.4]
	if short_content >= 0.0:
		# The card is as tall as the text it holds (a short block is not a 300-unit slab), up to the 1997 box's height.
		card_h = clampf(short_content + cin[1] + cin[3] + 2.0 * SHORT_PAD + 2.0, 48.0, card_h)
	var short_card: Rect2 = Rect2(window.position + (window.size - Vector2(card_w, card_h)) * 0.5, Vector2(card_w, card_h))
	var short_box: Rect2 = Rect2(short_card.position + Vector2(cin[0] + SHORT_PAD, cin[1] + SHORT_PAD),
		short_card.size - Vector2(cin[0] + cin[2] + 2.0 * SHORT_PAD, cin[1] + cin[3] + 2.0 * SHORT_PAD))
	var sin: Array[float] = inset("strip") if not _nine.is_empty() else [4.0, 5.6, 4.0, 3.2]
	var caption: Rect2 = Rect2(strip.position + Vector2(sin[0], sin[1]), strip.size - Vector2(sin[0] + sin[2], sin[1] + sin[3]))
	var dialog_text: Rect2 = Rect2(dialog.position + Vector2(16.0, 18.0), Vector2(dialog.size.x - 32.0, 54.0))
	var title: Rect2 = Rect2(TITLE_X, 0.0, maxf(canvas.x - 2.0 * TITLE_X, 40.0), TOP_H)
	return {"canvas": canvas, "top": top, "bottom": bottom, "frame": frame, "window": window, "panel": panel, "glass": glass,
		"name": name_box, "rule_y": rule_y, "well": well, "list": list, "strip": strip, "dialog": dialog, "dialog_text": dialog_text, "short": short_box, "card": short_card, "caption": caption, "title": title}


## The room the index asks for in a column of *width*: every open location's row at its natural height (a long name wraps to a second
## line at [constant ROW_PX]), at least three rows' worth.
func _list_want(width: float) -> float:
	var total: float = 8.0
	var rows: int = 0
	if _label != null:
		var face: Font = _label_face()
		for id: int in _ids:
			var extent: Vector2 = face.get_multiline_string_size(DictRead.as_string(_names.get(id, "")), HORIZONTAL_ALIGNMENT_LEFT,
				width - 30.0, ROW_PX)
			total += maxf(ROW_H, extent.y + ROW_PAD) + ROW_GAP
			rows += 1
	return total + float(maxi(3 - rows, 0)) * (ROW_H + ROW_GAP)


func plan() -> Dictionary:
	return _plan


## The hole the 3D shows through, in canvas units (an empty rectangle before the first layout).
func window_rect() -> Rect2:
	if _plan.is_empty():
		return Rect2()
	var win: Rect2 = _plan["window"]
	return win


func canvas() -> Vector2:
	return size if size.x > 0.0 and size.y > 0.0 else canvas_size


func _on_resized() -> void:
	_arrange_now()


func _arrange_now() -> void:
	if _nine.is_empty():
		return
	var before: Rect2 = Rect2()
	if not _plan.is_empty():
		before = _plan["window"]
	_plan = arrange(canvas(), _short_content if _short != null and is_instance_valid(_short) else -1.0)
	var win: Rect2 = _plan["window"]
	if _grade != null:
		place(_grade, win.position, win.size)
		_grade_material.set_shader_parameter("rect_units", win.size)
	var title_box: Rect2 = _plan["title"]
	if _title != null:
		place(_title, title_box.position, title_box.size)
	var name_box: Rect2 = _plan["name"]
	if _name != null:
		place(_name, name_box.position, name_box.size)
	var caption_box: Rect2 = _plan["dialog_text"] if _alert else _plan["caption"]
	if _caption != null:
		place(_caption, caption_box.position, caption_box.size)
		_caption.add_theme_font_size_override("font_size", DIALOG_PX if _alert else CAPTION_PX)
	var short_box: Rect2 = _plan["short"]
	if _short != null:
		place(_short, short_box.position, short_box.size)
	queue_redraw()
	if _alert and not _keys.is_empty():
		lay_out_keys(_keys, _primary)
	if _over != null:
		_over.queue_redraw()
	if win != before:
		laid_out.emit()


# --- what the screen tells the skin ---------------------------------------------------

## The screen's own labels, dressed and placed: its title, the equipment-points / question line, the pointed-at name.
func adopt(title: Label, caption: Label, name_label: Label) -> void:
	_title = title
	_caption = caption
	_name = name_label
	title.add_theme_font_override("font", _spaced(_bold, 1))
	title.add_theme_font_size_override("font_size", TITLE_PX)
	title.add_theme_color_override("font_color", colour("teal"))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 1)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_override("font", _spaced(_bold, 0))
	caption.add_theme_font_size_override("font_size", CAPTION_PX)
	caption.add_theme_color_override("font_shadow_color", Color(0.0, 0.05, 0.03, 0.8))
	caption.add_theme_constant_override("shadow_offset_y", 1)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# The label keeps the 1997 line and its place; outside the End game question the skin draws that same text as the panel's figure.
	name_label.add_theme_font_override("font", _spaced(_bold, 1))
	name_label.add_theme_font_size_override("font_size", NAME_PX)
	name_label.add_theme_color_override("font_color", colour("soft"))
	name_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.05, 0.03, 0.8))
	name_label.add_theme_constant_override("shadow_offset_y", 1)
	name_label.add_theme_constant_override("line_spacing", 1)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# The label keeps the 1997 line ("<name>  --  Enter Location") and its place in the tree; the skin draws that same text set
	# in two parts (the name, then the call to act), so the label itself is clear.
	name_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_set_alert_colour()
	_arrange_now()


## The `B` box (a [BriefingText]) in the panel, dressed for the glass; null takes it away.
func set_short(box: Control) -> void:
	_short = box
	_short_content = -1.0
	if box == null:
		if _over != null:
			_over.queue_redraw()
		return
	# A click on the briefing box must not open the location under it.
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	var rich: RichTextLabel = box as RichTextLabel
	if rich != null:
		for slot: String in ["normal_font", "bold_font", "italics_font", "bold_italics_font"]:
			rich.add_theme_font_override(slot, _spaced(_bold, 1) if slot.begins_with("bold") else _body)
			rich.add_theme_font_size_override(slot + "_size", SHORT_PX + 1 if slot.begins_with("bold") else SHORT_PX)
		rich.add_theme_color_override("default_color", colour("body"))
		rich.add_theme_constant_override("line_separation", 2)
	_arrange_now()


## The open locations (in the screen's order), each one's id band ([constant BAND_BASE] .. [constant BAND_BATTLE], -1 none), its 1997
## name and its 1997 band badge picture (a Texture2D, or none).
func set_locations(ids: PackedInt32Array, bands: Dictionary, names: Dictionary = {}, pictures: Dictionary = {}) -> void:
	_ids = ids
	_bands = bands
	_names = names
	_pictures.clear()
	for key: Variant in pictures:
		if pictures[key] is Texture2D:
			var tex: Texture2D = pictures[key]
			_pictures[DictRead.as_int(key)] = prepare_picture(tex)
	_arrange_now()


## The location under the pointer (-1 none) and the 1997 badge picture for its band (null for none), shown in the panel's well.
func set_hover(id: int, badge: Texture2D) -> void:
	_hovered = id
	_badge = prepare_picture(badge)
	if id >= 0 and _badge != null:
		_pictures[id] = _badge
	queue_redraw()
	if _over != null:
		_over.queue_redraw()


## The End game question is up: its line is drawn in the alert colour.
func set_alert(on: bool) -> void:
	if on == _alert:
		return
	if on and _caption != null and not _caption.text.is_empty():
		_points_text = _caption.text
	_alert = on
	_set_alert_colour()
	if not _keys.is_empty():
		lay_out_keys(_keys, _primary)
	_arrange_now()


func _set_alert_colour() -> void:
	if _caption != null:
		_caption.add_theme_color_override("font_color", AMBER if _alert else colour("body"))
		_caption.modulate = Color(1.0, 1.0, 1.0, 1.0 if _alert else 0.0)


func hovered() -> int:
	return _hovered


## The location the panel and the signs lead with: the pointed-at one, else (nothing pointed at) the first open location, which
## is the one the list opens on. Presentation only: nothing here is the screen's own state, and no name is raised on the map for it.
func focus() -> int:
	if _hovered >= 0:
		return _hovered
	return _ids[0] if not _ids.is_empty() else -1


## A picture as the skin shows it: enlarged once with a clean filter. The 1997 texture is untouched. The photo's own frame (the
## badge's blue box, without its leader line and ring) is remembered in [member _crops] for the panel.
func prepare_picture(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var key: int = texture.get_instance_id()
	if _enlarged.has(key):
		var cached: Texture2D = _enlarged[key]
		return cached
	var out: Texture2D = texture
	var image: Image = texture.get_image()
	if image != null and not image.is_empty() and image.get_width() > 0:
		image = image.duplicate()
		image.convert(Image.FORMAT_RGBA8)
		var frame: Rect2i = _frame_of(image)
		_recolour(image)
		image.resize(image.get_width() * 3, image.get_height() * 3, Image.INTERPOLATE_LANCZOS)
		out = ImageTexture.create_from_image(image)
		_crops[out.get_instance_id()] = Rect2(Vector2(frame.position * 3), Vector2(frame.size * 3)) if frame.size.x > 0 			else Rect2(Vector2.ZERO, out.get_size())
	_enlarged[key] = out
	return out


## The box of the badge's blue frame in *image* (before it is recoloured), or an empty rectangle when there is none.
static func _frame_of(image: Image) -> Rect2i:
	var lo: Vector2i = Vector2i(image.get_width(), image.get_height())
	var hi: Vector2i = Vector2i(-1, -1)
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var c: Color = image.get_pixel(x, y)
			if c.a >= 0.05 and c.b > c.r + 0.25 and c.b > c.g + 0.15:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	if hi.x < lo.x or hi.x - lo.x < 8 or hi.y - lo.y < 8:
		return Rect2i()
	# The frame is the box whose top edge and left edge are the first runs from the corner (the leader line leaves it at the far corner).
	var width: int = 0
	while lo.x + width <= hi.x and _is_frame(image, lo.x + width, lo.y):
		width += 1
	var height: int = 0
	while lo.y + height <= hi.y and _is_frame(image, lo.x, lo.y + height):
		height += 1
	if width < 8 or height < 8:
		return Rect2i(lo, hi - lo + Vector2i(1, 1))
	return Rect2i(lo, Vector2i(width, height))


static func _is_frame(image: Image, x: int, y: int) -> bool:
	var c: Color = image.get_pixel(x, y)
	return c.a >= 0.05 and c.b > c.r + 0.25 and c.b > c.g + 0.15


## The badge's blue frame goes to the screen's teal and its red ring to amber (the green frame stays); shapes and shading are kept.
func _recolour(image: Image) -> void:
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var c: Color = image.get_pixel(x, y)
			if c.a < 0.05:
				continue
			var l: float = c.get_luminance()
			if c.b > c.r + 0.25 and c.b > c.g + 0.15:
				image.set_pixel(x, y, Color(0.10 + 0.5 * l, 0.62 + 0.4 * l, 0.50 + 0.3 * l, c.a))
			elif c.r > c.g + 0.30 and c.r > c.b + 0.30:
				image.set_pixel(x, y, Color(0.95, 0.55 + 0.35 * l, 0.15 + 0.2 * l, c.a))


## The action row, in the screen's own order from the left of the bottom bar; the primary key is wider and lit, and when it is the
## last of the row it is pinned to the right end of the bar instead. The face is drawn
## by [method _draw] under the button; the button keeps its own text, sounds and action.
func lay_out_keys(row: Array[Button], primary: Button) -> void:
	_keys = row
	_primary = primary
	if row.is_empty():
		return
	var labels: Array[PackedStringArray] = []
	for button: Button in row:
		labels.append(PackedStringArray([button.text]))
	var fit: Dictionary = key_layout(labels, row.find(primary))
	var key_px: int = fit["px"]
	var key_widths: PackedFloat32Array = fit["widths"]
	if not fit["fits"]:
		push_warning("xxi: map keys: the labels %s do not fit a %d-unit row at %d px; clipping labels to keep all actions reachable" % [
			str(labels), int(CANVAS_MIN_W), key_px])
	var top: float = -BOTTOM_H + (BOTTOM_H - KEY_H) * 0.5 + 1.5
	var left: float = KEY_MARGIN
	var none: StyleBoxEmpty = StyleBoxEmpty.new()
	# The End game question: the keys sit in the dialog, centred at its foot, instead of in the bottom bar.
	var in_dialog: bool = _alert and not _plan.is_empty()
	var dialog: Rect2 = _plan["dialog"] if in_dialog else Rect2()
	if in_dialog:
		var span: float = KEY_GAP * float(row.size() - 1)
		for w: float in key_widths:
			span += w
		left = dialog.position.x + (dialog.size.x - span) * 0.5
		top = dialog.end.y - 14.0 - KEY_H
	for index: int in range(row.size()):
		var button: Button = row[index]
		var wide: bool = button == primary
		button.clip_text = not fit["fits"]
		var key_w: float = key_widths[index]
		button.anchor_top = 0.0 if in_dialog else 1.0
		button.anchor_bottom = 0.0 if in_dialog else 1.0
		button.offset_top = top
		button.offset_bottom = top + KEY_H
		if wide and index == row.size() - 1 and not in_dialog:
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
		button.add_theme_font_override("font", _label_face())
		button.add_theme_font_size_override("font_size", key_px)
		var lit: Color = Color(0.86, 1.0, 0.94) if wide else colour("teal")
		button.add_theme_color_override("font_color", lit)
		button.add_theme_color_override("font_hover_color", Color(0.9, 1.0, 0.96))
		button.add_theme_color_override("font_pressed_color", colour("label"))
		button.add_theme_color_override("font_focus_color", lit)
		button.add_theme_color_override("font_disabled_color", colour("dim"))
		button.add_theme_constant_override("outline_size", 0)
		if not button.draw.is_connected(_redraw_over):
			button.draw.connect(_redraw_over)
	_redraw_over()


func _redraw_over() -> void:
	if _over != null:
		_over.queue_redraw()


## The key row's label size and widths for *labels* (per key, as the key says it; body face). Each key is at least [constant KEY_W]
## ([constant KEY_PRIMARY_W] for the key at *primary_index*) and wide enough for its label plus [constant KEY_PAD] each side
## at [constant KEY_PX]; when the row would not fit [constant CANVAS_MIN_W] every label goes one size smaller, down to
## [constant KEY_FLOOR_PX]. `fits` is false when it still does not fit at the floor. Returns `{px, widths, fits}`.
func key_layout(labels: Array[PackedStringArray], primary_index: int) -> Dictionary:
	var face: Font = _label_face()
	var px: int = KEY_PX
	var widths: PackedFloat32Array = PackedFloat32Array()
	var fits: bool = false
	while true:
		widths.clear()
		var total: float = 2.0 * KEY_MARGIN + KEY_GAP * float(maxi(labels.size() - 1, 0))
		for index: int in range(labels.size()):
			var longest: float = 0.0
			for text: String in labels[index]:
				longest = maxf(longest, face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
			var least: float = KEY_PRIMARY_W if index == primary_index else KEY_W
			var key_w: float = maxf(least, ceilf(longest) + 2.0 * KEY_PAD)
			widths.append(key_w)
			total += key_w
		fits = total <= CANVAS_MIN_W
		if fits or px <= KEY_FLOOR_PX:
			break
		px -= 1
	if not fits and not labels.is_empty():
		# Reserve each key's minimum first, then share the spare width among long labels.
		var room_left: float = CANVAS_MIN_W - 2.0 * KEY_MARGIN - KEY_GAP * float(labels.size() - 1)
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

func _process(delta: float) -> void:
	_clock += delta
	var rich: RichTextLabel = _short as RichTextLabel
	if rich != null and is_instance_valid(rich):
		var content: float = float(rich.get_content_height())
		if absf(content - _short_content) > 0.5:
			_short_content = content
			_arrange_now()
	if _over != null and not _plan.is_empty():
		_over.queue_redraw()


func _draw() -> void:
	if _nine.is_empty() or _plan.is_empty():
		return
	var win: Rect2 = _plan["window"]
	var full: Vector2 = _plan["canvas"]
	# Steel everywhere but the hole the 3D shows through.
	for piece: Rect2 in [Rect2(0.0, 0.0, full.x, win.position.y), Rect2(0.0, win.end.y, full.x, full.y - win.end.y),
			Rect2(0.0, win.position.y, win.position.x, win.size.y), Rect2(win.end.x, win.position.y, full.x - win.end.x, win.size.y)]:
		if piece.size.x > 0.0 and piece.size.y > 0.0:
			_tile_on(self, "steel", piece)
	var panel: Rect2 = _plan["panel"]
	var glass: Rect2 = _plan["glass"]
	_draw_nine("pane", panel)
	_tile_on(self, "scan", glass)
	_tile_on(self, "grain", glass)
	_light_pane(glass)
	_draw_panel(glass)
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
	var bloom: Color = Color(colour("teal"), 0.14)
	var rise: float = minf(glass.size.y * 0.30, 80.0)
	_fade(self, Rect2(glass.position, Vector2(glass.size.x, rise)), bloom, clear, true)
	var shade: Color = Color(0.0, 0.03, 0.02, 0.42)
	var fall: float = minf(glass.size.y * 0.28, 70.0)
	_fade(self, Rect2(glass.position.x, glass.end.y - fall, glass.size.x, fall), clear, shade, true)
	var edge: float = minf(glass.size.x * 0.08, 18.0)
	_fade(self, Rect2(glass.position, Vector2(edge, glass.size.y)), shade, clear, false)
	_fade(self, Rect2(glass.end.x - edge, glass.position.y, edge, glass.size.y), clear, shade, false)


static func _fade(canvas_item: CanvasItem, area: Rect2, a: Color, b: Color, vertical: bool) -> void:
	var pts: PackedVector2Array = PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end,
		Vector2(area.position.x, area.end.y)])
	var cols: PackedColorArray = PackedColorArray([a, a, b, b] if vertical else [a, b, b, a])
	canvas_item.draw_polygon(pts, cols)


## The panel's fixed furniture, top to bottom: the docked field with the equipment-points figure, the focus location's name as a large
## header with its rule, and (below the well, [method _draw_well]) the index of open locations.
func _draw_panel(glass: Rect2) -> void:
	var name_box: Rect2 = _plan["name"]
	var rule_y: float = _plan["rule_y"]
	var strip: Rect2 = _plan["strip"]
	var lit: bool = _hovered >= 0
	var tone: Color = colour("teal")
	_draw_nine("strip", strip)
	_draw_figure()
	draw_rect(Rect2(name_box.position.x, rule_y, name_box.size.x, 1.5), Color(tone, 0.70 if lit else 0.40))
	draw_rect(Rect2(name_box.position.x, rule_y + 1.5, name_box.size.x, 1.0), Color(0.0, 0.0, 0.0, 0.45))
	draw_rect(Rect2(name_box.position.x, rule_y - 0.5, 34.0, 3.0), tone if lit else Color(tone, 0.65))
	_draw_list()


## The equipment-points line as a figure in its own docked field: the label (body face) on the left, the number large (display face) on the right. The text is
## the screen's own caption label (which stays in the tree, clear, while this is drawn); the End game question uses the label itself,
## and the figure keeps the line the label had.
func _draw_figure() -> void:
	if _caption == null:
		return
	if not _alert and not _caption.text.is_empty():
		_points_text = _caption.text
	var text: String = _points_text.strip_edges()
	if text.is_empty():
		return
	var box: Rect2 = _plan["caption"]
	var cut: int = text.rfind(" ")
	var head: String = text.substr(0, cut).strip_edges().trim_suffix(":").strip_edges() if cut >= 0 else ""
	var figure: String = text.substr(cut + 1).strip_edges() if cut >= 0 else text
	if not figure.is_valid_int():
		head = ""
		figure = text
	var big: Font = _spaced(_bold, 1)
	var px: int = FIGURE_PX
	while px > 16 and big.get_string_size(figure, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > box.size.x * (0.58 if not head.is_empty() else 1.0):
		px -= 1
	var wide: float = big.get_string_size(figure, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var base: float = box.get_center().y + (big.get_ascent(px) - big.get_descent(px)) * 0.5
	var x: float = box.end.x - 3.0 - wide if not head.is_empty() else box.get_center().x - wide * 0.5
	draw_string(big, Vector2(x, base + 1.0), figure, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.0, 0.05, 0.03, 0.8))
	draw_string(big, Vector2(x, base), figure, HORIZONTAL_ALIGNMENT_LEFT, -1, px, SIGN_WHITE)
	if head.is_empty():
		return
	var small: Font = _label_face()
	var room: float = maxf(box.size.x - wide - 14.0, 24.0)
	var label: String = head
	var extent: Vector2 = small.get_multiline_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, room, LABEL_PX)
	var top: float = box.get_center().y - extent.y * 0.5 + small.get_ascent(LABEL_PX)
	draw_multiline_string(small, Vector2(box.position.x + 4.0, top), label, HORIZONTAL_ALIGNMENT_LEFT, room, LABEL_PX, -1,
		colour("label"))


## The index rows that fit in *area*: {"id", "text", "px", "h", "size"} each, in the screen's order. Rows keep their full height when they fit;
## many locations compress them (down to 70%), and what still does not fit is cut from the end, never the focus row. Sprint 145 round 2:
## the size is fixed at [constant ROW_PX] (a long name wraps instead of shrinking), so the layout reserves the room ([method _list_want]).
func list_rows(area: Rect2) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if _ids.is_empty() or area.size.y < ROW_H:
		return rows
	var face: Font = _label_face()
	var room: float = area.size.x - 30.0
	var focus_id: int = focus()
	var total: float = 0.0
	for squeeze: float in [1.0, 0.88, 0.78, 0.70]:
		rows.clear()
		total = 0.0
		var fits: bool = true
		for id: int in _ids:
			var text: String = DictRead.as_string(_names.get(id, ""))
			var extent: Vector2 = face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, room, ROW_PX)
			var height: float = maxf(ROW_H * squeeze, extent.y + ROW_PAD * squeeze)
			if total + height > area.size.y + 0.01:
				fits = false
				if id == focus_id and not rows.is_empty():
					var last: Dictionary = rows.pop_back()
					total -= DictRead.as_float(last["h"]) + ROW_GAP
					if total + height > area.size.y + 0.01:
						break
				else:
					continue
			rows.append({"id": id, "text": text, "px": ROW_PX, "h": height, "size": extent})
			total += height + ROW_GAP
		if fits:
			break
	return rows


## The open locations as an index under the well, in large type: the sign and the 1997 name of each, the focus one lit as a plate. Not a
## control (the map is where a location is chosen). A name that does not fit wraps to a second line; as many rows as fit are drawn.
func _draw_list() -> void:
	var area: Rect2 = _plan["list"]
	if _ids.is_empty() or area.size.y < ROW_H:
		return
	var tone: Color = colour("teal")
	var face: Font = _label_face()
	var room: float = area.size.x - 30.0
	var focus_id: int = focus()
	draw_rect(Rect2(area.position.x, area.position.y - 4.0, area.size.x, 1.0), Color(tone, 0.34))
	var rows: Array[Dictionary] = list_rows(area)
	var total: float = 0.0
	for row: Dictionary in rows:
		total += DictRead.as_float(row["h"]) + ROW_GAP
	if rows.is_empty():
		return
	var extra: float = clampf((area.size.y - total) / float(rows.size()), 0.0, 6.0)
	var y: float = area.position.y
	for row: Dictionary in rows:
		var id: int = DictRead.as_int(row["id"])
		var height: float = DictRead.as_float(row["h"]) + extra
		var box: Rect2 = Rect2(area.position.x, y, area.size.x, height)
		var lit: bool = id == focus_id
		if lit:
			draw_rect(box, Color(tone, 0.24))
			draw_rect(box, Color(tone, 0.80), false, 1.0)
			draw_rect(Rect2(box.position.x, box.position.y, 3.5, box.size.y), SIGN_GREEN)
		else:
			draw_rect(box, Color(0.0, 0.03, 0.022, 0.45))
		var centre_y: float = box.get_center().y
		_draw_sign_mini(self, Vector2(box.position.x + 15.0, centre_y), 6.0, SIGN_WHITE if lit else SIGN_GREEN, lit)
		var px: int = DictRead.as_int(row["px"])
		var extent: Vector2 = row["size"]
		var top: float = centre_y - extent.y * 0.5 + face.get_ascent(px)
		var label: String = DictRead.as_string(row["text"])
		draw_multiline_string(face, Vector2(box.position.x + 28.0, top + 1.0), label, HORIZONTAL_ALIGNMENT_LEFT, room, px, -1,
			Color(0.0, 0.05, 0.03, 0.8))
		draw_multiline_string(face, Vector2(box.position.x + 28.0, top), label, HORIZONTAL_ALIGNMENT_LEFT, room, px, -1,
			SIGN_WHITE if lit else Color(0.74, 0.95, 0.84))
		y += height + ROW_GAP


## The well: the 1997 badge picture of the focus location (its photo, cut from the badge, in the screen's frame colours). Over the grade.
func _draw_well() -> void:
	var well: Rect2 = _plan["well"]
	var lit: bool = _hovered >= 0
	var tone: Color = colour("teal")
	_over.draw_rect(well, WELL)
	var shown_picture: Variant = _pictures.get(focus(), null)
	var band: int = DictRead.as_int(_bands.get(focus(), -1))
	var own: Variant = _own_pictures.get(band, null)
	if own is Texture2D:
		var art: Texture2D = own
		var fit: Vector2 = well.size - Vector2(10.0, 10.0)
		var size_out: Vector2 = art.get_size() * minf(fit.x / art.get_width(), fit.y / art.get_height())
		var box: Rect2 = Rect2(well.get_center() - size_out * 0.5, size_out)
		_over.draw_texture_rect(art, box, false, Color(1.0, 1.0, 1.0, 1.0 if lit else 0.9))
		_over.draw_rect(box.grow(1.0), Color(PICTURE_FRAMES[band], 0.95 if lit else 0.7), false, 2.0)
	elif shown_picture is Texture2D:
		var picture: Texture2D = shown_picture
		var crop: Rect2 = _crops.get(picture.get_instance_id(), Rect2(Vector2.ZERO, picture.get_size()))
		var room: Vector2 = well.size - Vector2(14.0, 14.0)
		var k: float = minf(room.x / crop.size.x, room.y / crop.size.y)
		var shown: Vector2 = crop.size * k
		var at: Rect2 = Rect2(well.get_center() - shown * 0.5, shown)
		_over.draw_texture_rect_region(picture, at, crop, Color(1.0, 1.0, 1.0, 1.0 if lit else 0.82))
		_over.draw_rect(at.grow(1.0), Color(tone, 0.9 if lit else 0.55), false, 1.5)
	_over.draw_rect(well, Color(tone, 0.6 if lit else 0.35), false, 1.0)
	_corner_brackets(_over, well, 8.0, Color(tone, 0.95 if lit else 0.55))
	_tile_on(_over, "scan", well)


static func _corner_brackets(canvas_item: CanvasItem, rect: Rect2, leg: float, tone: Color) -> void:
	for corner: int in range(4):
		var x: float = rect.position.x if corner % 2 == 0 else rect.end.x
		var y: float = rect.position.y if corner < 2 else rect.end.y
		var dx: float = leg if corner % 2 == 0 else -leg
		var dy: float = leg if corner < 2 else -leg
		canvas_item.draw_line(Vector2(x, y), Vector2(x + dx, y), tone, 1.2)
		canvas_item.draw_line(Vector2(x, y), Vector2(x, y + dy), tone, 1.2)


func _draw_top(top: Rect2) -> void:
	var cy: float = top.size.y * 0.5
	# The lamp in the right field.
	var lamp: Vector2 = Vector2(top.size.x - 28.0, cy)
	draw_circle(lamp, 5.2, Color(0.0, 0.0, 0.0, 0.55))
	draw_circle(lamp, 4.2, colour("teal").darkened(0.35))
	draw_circle(lamp, 2.7, colour("teal"))
	draw_circle(lamp + Vector2(-0.9, -0.9), 1.0, Color(0.9, 1.0, 0.96, 0.9))


## Over the grade: the signs, the well, the lit frame, then a dimmed map with the `B` card or the End game dialog, and the key faces.
func _draw_over() -> void:
	_shown_signs = {}
	if _over == null or _plan.is_empty() or _nine.is_empty():
		return
	var win: Rect2 = _plan["window"]
	var frame: Rect2 = _plan["frame"]
	if point_source.is_valid():
		var points: Dictionary = DictRead.as_dict(point_source.call())
		var clip: Rect2 = win.grow(-4.0)
		var lead: int = focus()
		var places: Dictionary = sign_places(points, clip)
		var shown: Dictionary = DictRead.as_dict(places["at"])
		_shown_signs = shown
		var truth: Dictionary = DictRead.as_dict(places["true"])
		for id: int in _ids:
			if id == lead or not shown.has(id):
				continue
			var at: Vector2 = shown[id]
			var true_pt: Vector2 = truth[id]
			_draw_place(at, true_pt, clip, id, false)
		if lead >= 0 and shown.has(lead):
			var there: Vector2 = shown[lead]
			var there_true: Vector2 = truth[lead]
			_draw_place(there, there_true, clip, lead, _hovered >= 0)
	_nine_on(_over, "hero", frame)
	_draw_ticks(win)
	_draw_well()
	var shown_short: bool = _short != null and is_instance_valid(_short)
	if shown_short or _alert:
		_over.draw_rect(win, Color(0.0, 0.02, 0.015, 0.55))
	if shown_short:
		var card: Rect2 = _plan["card"]
		_over.draw_rect(card, Color(0.008, 0.035, 0.028, 0.95))
		_nine_on(_over, "card", card)
	if _alert:
		var dialog: Rect2 = _plan["dialog"]
		_over.draw_rect(dialog, Color(0.008, 0.035, 0.028, 0.96))
		_nine_on(_over, "card", dialog)
		_over.draw_rect(Rect2(dialog.position.x + 6.0, dialog.position.y + 6.0, dialog.size.x - 12.0, 2.0), Color(AMBER, 0.85))
	for button: Button in _keys:
		if is_instance_valid(button):
			_draw_key(button)


## A display overlay that leaves the picture's colours alone: fine tick marks along the window's inner edges, low opacity.
func _draw_ticks(win: Rect2) -> void:
	var tone: Color = Color(colour("teal"), 0.30)
	var step: float = 20.0
	var x: float = win.position.x + step
	while x < win.end.x - 8.0:
		var major: float = 4.0 if roundi((x - win.position.x) / step) % 5 == 0 else 2.5
		_over.draw_line(Vector2(x, win.position.y + 1.0), Vector2(x, win.position.y + 1.0 + major), tone, 1.0)
		_over.draw_line(Vector2(x, win.end.y - 1.0), Vector2(x, win.end.y - 1.0 - major), tone, 1.0)
		x += step
	var y: float = win.position.y + step
	while y < win.end.y - 8.0:
		var major: float = 4.0 if roundi((y - win.position.y) / step) % 5 == 0 else 2.5
		_over.draw_line(Vector2(win.position.x + 1.0, y), Vector2(win.position.x + 1.0 + major, y), tone, 1.0)
		_over.draw_line(Vector2(win.end.x - 1.0, y), Vector2(win.end.x - 1.0 - major, y), tone, 1.0)
		y += step


## Pick the visible sign before the host tries the original projected dots.
func sign_at(pointer: Vector2, reach: float) -> int:
	var nearest: int = -1
	var best: float = reach
	for id: int in _shown_signs:
		var centre: Vector2 = _shown_signs[id]
		var distance: float = pointer.distance_to(centre)
		if distance < best:
			best = distance
			nearest = id
	return nearest


## Sprint 145: where the signs go. [param points] = id -> the true screen point of each open location, [param clip] = the drawing window.
## Returns {"at": id -> where its sign is drawn, "true": id -> the true point}. A point outside the window is clamped to the window's edge
## ([constant SIGN_EDGE] from it); then pairs closer than [constant SIGN_APART] are pushed apart along their line, a few passes, never out of
## the window. Deterministic (ids in the skin's own order); nothing but the drawing reads it.
func sign_places(points: Dictionary, clip: Rect2) -> Dictionary:
	var inner: Rect2 = clip.grow(-SIGN_EDGE)
	var at: Dictionary = {}
	var truth: Dictionary = {}
	var order: Array[int] = []
	for id: int in _ids:
		if not points.has(id):
			continue
		var p: Vector2 = points[id]
		truth[id] = p
		at[id] = Vector2(clampf(p.x, inner.position.x, inner.end.x), clampf(p.y, inner.position.y, inner.end.y))
		order.append(id)
	for _pass: int in 6:
		var moved: bool = false
		for i: int in order.size():
			for j: int in range(i + 1, order.size()):
				var a: Vector2 = at[order[i]]
				var b: Vector2 = at[order[j]]
				var gap: float = a.distance_to(b)
				if gap >= SIGN_APART - 0.5:
					continue
				var dir: Vector2 = (b - a).normalized() if gap > 0.5 else Vector2(1.0, -0.35).normalized()
				var push: float = (SIGN_APART - gap) * 0.5
				at[order[i]] = _inside(a - dir * push, inner)
				at[order[j]] = _inside(b + dir * push, inner)
				moved = true
		if not moved:
			break
	return {"at": at, "true": truth}


## A sign position kept inside the window's inner margin.
func _inside(p: Vector2, inner: Rect2) -> Vector2:
	return Vector2(clampf(p.x, inner.position.x, inner.end.x), clampf(p.y, inner.position.y, inner.end.y))


## One sign at its drawn place, plus (sprint 145) the leader to the true place when it was moved, or an arrow toward it when the true place is
## outside the window.
func _draw_place(at: Vector2, true_at: Vector2, clip: Rect2, id: int, hot: bool) -> void:
	if clip.has_point(true_at):
		var distance: float = at.distance_to(true_at)
		var rim: float = SIGN_RING_R + SIGN_RING_W if sign_kind(id) == "ring" else SIGN_R * SIGN_HOT
		if distance > maxf(3.0, rim):
			var end: Vector2 = at + (true_at - at).normalized() * rim
			_over.draw_line(true_at, end, Color(SIGN_BACK, 0.9), 4.0, true)
			_over.draw_line(true_at, end, Color(SIGN_GREEN, 0.85), 1.6, true)
			_over.draw_circle(true_at, 3.6, Color(SIGN_BACK, 0.95))
			_over.draw_circle(true_at, 2.2, SIGN_GREEN)
	else:
		var dir: Vector2 = (true_at - at).normalized() if true_at.distance_to(at) > 0.5 else Vector2.LEFT
		var tip: Vector2 = at + dir * (SIGN_R + 13.0)
		var base: Vector2 = at + dir * (SIGN_R + 5.0)
		var side: Vector2 = Vector2(-dir.y, dir.x) * 6.5
		_over.draw_colored_polygon(PackedVector2Array([tip + dir * 1.5, base + side, base - side]), Color(SIGN_BACK, 0.95))
		_over.draw_colored_polygon(PackedVector2Array([tip, base + side * 0.7, base - side * 0.7]), SIGN_GREEN)
	_draw_sign(at, id, hot)


## What sign a location gets (sprint 145 round 2): [code]"bullseye"[/code] for the active one (the pointed-at location, else the first: the
## one [method focus] names), [code]"ring"[/code] for every alternate destination.
func sign_kind(id: int) -> String:
	return "bullseye" if id == focus() else "ring"


## One location's sign at *at* (units). An alternate destination is ONE hollow ring ([method _draw_ring_sign]); the active location (the
## pointed-at one, else the first) is the filled bullseye: a dark backing disc that holds it against bright sky and dark facades, a bloom,
## a bold green ring with a dark outline and its ticks, and a bright core, larger, whiter and pulsing slowly; the pointed-at one also gets
## its name tag.
func _draw_sign(at: Vector2, id: int, hot: bool) -> void:
	if sign_kind(id) == "ring":
		_draw_ring_sign(at)
		return
	var glow: Texture2D = _markers["glow"]
	var halo: Texture2D = _markers["halo"]
	var beat: float = 0.5 + 0.5 * sin(_clock * TAU / PULSE_SECONDS)
	var r: float = SIGN_R * SIGN_HOT * (1.0 + 0.05 * beat)
	var bloom: float = SIGN_BLOOM * 1.35
	var tone: Color = SIGN_GREEN.lerp(SIGN_WHITE, 0.50 + 0.40 * beat)
	_over.draw_circle(at, r + 6.0, Color(SIGN_BACK, 0.72))
	_over.draw_texture_rect(glow, Rect2(at - Vector2(bloom, bloom), Vector2(bloom, bloom) * 2.0), false,
		Color(1.0, 1.0, 1.0, 0.78 + 0.22 * beat))
	_over.draw_circle(at, r, Color(colour("teal"), 0.26))
	var half: float = r / 0.78
	_over.draw_texture_rect(halo, Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), false, Color(tone, 0.85))
	_over.draw_arc(at, r, 0.0, TAU, 56, Color(SIGN_BACK, 0.92), 6.0, true)
	_over.draw_arc(at, r, 0.0, TAU, 56, tone, 3.4, true)
	var core: float = r * 0.40
	_over.draw_circle(at, core + 2.2, Color(SIGN_BACK, 0.95))
	_over.draw_circle(at, core, tone)
	# The slow pulse: a ring that leaves the sign and fades.
	var phase: float = fmod(_clock / PULSE_SECONDS, 1.0)
	_over.draw_arc(at, r + 18.0 * phase, 0.0, TAU, 56, Color(SIGN_BACK, 0.5 * (1.0 - phase)), 4.0, true)
	_over.draw_arc(at, r + 18.0 * phase, 0.0, TAU, 56, Color(tone, 0.85 * (1.0 - phase)), 2.0, true)
	if hot:
		_draw_tag(at, r)


## An alternate destination: one hollow ring -- no core, no bloom, no light inside it. Round 4: a dark glass inside the ring and a dark
## halo outside it separate the stroke from a busy facade, a light hairline on its inner edge and a soft glow lift it off the dark
## city, and four short ticks make it read as a target at a glance.
func _draw_ring_sign(at: Vector2) -> void:
	var r: float = SIGN_RING_R
	var w: float = SIGN_RING_W
	_over.draw_circle(at, r - w * 0.5, Color(SIGN_BACK, 0.42))
	# Round 4 pass 2 (critic R4: a strong glow read as a sticker): a softer, narrower glow; the halo and the glass carry the contrast.
	_over.draw_arc(at, r, 0.0, TAU, 56, Color(SIGN_GREEN, 0.08), w + 9.0, true)
	_over.draw_arc(at, r, 0.0, TAU, 56, Color(SIGN_GREEN, 0.20), w + 4.5, true)
	_over.draw_arc(at, r, 0.0, TAU, 56, Color(SIGN_BACK, 0.92), w + 3.0, true)
	_over.draw_arc(at, r, 0.0, TAU, 56, SIGN_GREEN, w, true)
	_over.draw_arc(at, r - w * 0.5 + 0.4, 0.0, TAU, 56, Color(SIGN_WHITE, 0.85), 0.9, true)
	for k: int in range(4):
		var d: Vector2 = Vector2.from_angle(TAU * 0.25 * float(k))
		var a: Vector2 = at + d * (r + w * 0.5 + 1.5)
		var b: Vector2 = a + d * SIGN_RING_TICK
		_over.draw_line(a, b, Color(SIGN_BACK, 0.92), 3.6, true)
		_over.draw_line(a, b, SIGN_GREEN, 1.6, true)


## The sign shape in small, for the index rows, in the map's own two kinds: the active row's bullseye (a backing disc, the ring and the
## core) and every other row's hollow ring.
static func _draw_sign_mini(canvas_item: CanvasItem, at: Vector2, r: float, tone: Color, active: bool) -> void:
	if not active:
		canvas_item.draw_arc(at, r, 0.0, TAU, 32, Color(SIGN_BACK, 0.8), SIGN_RING_W + 1.6, true)
		canvas_item.draw_arc(at, r, 0.0, TAU, 32, tone, 1.3, true)
		return
	canvas_item.draw_circle(at, r + 3.0, Color(SIGN_BACK, 0.8))
	canvas_item.draw_arc(at, r, 0.0, TAU, 32, tone, 2.0, true)
	canvas_item.draw_circle(at, r * 0.40, tone)


## The name tag of the pointed-at sign: the location's 1997 name in large type on a solid dark-green plate, the 1997 call to act in small
## type under it, joined to the sign by a leader line; kept inside the window. 1997 names a location only under the pointer, so does this.
func _draw_tag(at: Vector2, r: float) -> void:
	var text: String = DictRead.as_string(_names.get(_hovered, ""))
	if text.is_empty():
		return
	var sub: String = ""
	if _name != null:
		var cut: int = _name.text.find("--")
		sub = _name.text.substr(cut + 2).strip_edges() if cut >= 0 else ""
	var win: Rect2 = _plan["window"]
	var face: Font = _label_face()
	var tone: Color = colour("teal")
	var extent: Vector2 = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_PX)
	var extent_sub: Vector2 = face.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SUB_PX) if not sub.is_empty() else Vector2.ZERO
	var plate: Vector2 = Vector2(maxf(extent.x, extent_sub.x) + 22.0, extent.y + extent_sub.y + (13.0 if not sub.is_empty() else 10.0))
	var reach: float = r * 1.9 + 8.0
	var side: float = 1.0 if at.x + reach + plate.x < win.end.x - 6.0 else -1.0
	var top_left: Vector2 = Vector2(at.x + reach if side > 0.0 else at.x - reach - plate.x, at.y + r * 1.5)
	if top_left.y + plate.y > win.end.y - 6.0:
		top_left.y = at.y - r * 1.5 - plate.y
	top_left.x = clampf(top_left.x, win.position.x + 6.0, win.end.x - 6.0 - plate.x)
	var box: Rect2 = Rect2(top_left, plate)
	var anchor: Vector2 = Vector2(box.position.x if side > 0.0 else box.end.x, box.end.y if box.position.y < at.y else box.position.y)
	var start: Vector2 = at + (anchor - at).normalized() * (r + 4.0)
	_over.draw_line(start, anchor, Color(SIGN_BACK, 0.9), 5.0, true)
	_over.draw_line(start, anchor, SIGN_GREEN, 2.2, true)
	_over.draw_rect(Rect2(box.position + Vector2(2.5, 2.5), box.size), Color(0.0, 0.0, 0.0, 0.55))
	_over.draw_rect(box, Color(0.014, 0.085, 0.062, 1.0))
	_over.draw_rect(box, Color(SIGN_GREEN, 0.95), false, 1.6)
	_over.draw_rect(Rect2(box.position.x, box.position.y, 4.0, box.size.y), SIGN_GREEN)
	_over.draw_string(face, Vector2(box.position.x + 12.0, box.position.y + 4.0 + face.get_ascent(TAG_PX)), text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_PX, SIGN_WHITE)
	if not sub.is_empty():
		_over.draw_string(face, Vector2(box.position.x + 12.0, box.position.y + 6.0 + extent.y + face.get_ascent(TAG_SUB_PX)), sub,
			HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SUB_PX, tone)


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


func _draw_key(button: Button) -> void:
	var family: String = "keyp_" if button == _primary else "key_"
	var name: String = family + "normal"
	match button.get_draw_mode():
		BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED:
			name = family + "pressed"
		BaseButton.DRAW_HOVER:
			name = family + "hover"
		BaseButton.DRAW_DISABLED:
			name = family + "disabled"
	if not button.visible:
		return
	_nine_on(_over, name, Rect2(button.position, button.size))
