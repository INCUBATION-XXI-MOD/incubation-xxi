class_name XxiBriefingSkin
extends Control

## Sprint 136 (a trial, the XXI path only, OFF by default): the mission briefing as one composed screen in the mission
## screen's skin -- worn steel bars, dark green glass, the pack's display faces -- instead of the 1997 plate.
##
## **Presentation only.** [BriefingScreen] keeps every control and every string it has: the text label with its
## typewriter and scrolling, the picture programme with its captions, the three buttons with their sounds and actions.
## This node only draws what stands behind and over them and says where they go ([method arrange]). Nothing connects to a
## signal that decides anything, no `disabled` flag is set, no text is changed.
##
## **Layout (round 4).** Everything is docked edge to edge, as the mission screen is: a top bar across the width
## (the screen's title, the mission's number and name), a bottom bar with the three keys, and between them two glass
## panes that share a steel seam -- the text on the left, on the right a hero picture (a still of the mission's own
## opening view from the pack, else the programme's first 1997 picture) over equal cards for the programme's other
## pictures with their own captions. The canvas is the engine's units (640x480 at 4:3, wider at 16:9), the art is authored
## at `scale` px per unit and drawn at unit size; nothing is stretched except the bars and panes along their length.
##
## `--xxi-briefing=DIR` turns it on, with `--hd` (the XXI path) and under the ENHANCED preset only (the caller asks
## [method GraphicsMode.shadows]); `--xxi-off=briefing` turns it off alone.

const ARG: String = "--xxi-briefing="
const ENLARGE_BELOW_PX: int = 640
const OFF_ARG: String = "--xxi-off="
const OFF_NAME: String = "briefing"
const SCHEMA: String = "xxi.briefing/2"
const INTER_PATH: String = "res://game/overlay/fonts/Inter.woff2"
const NINE_NAMES: Array[String] = ["bar_top", "bar_bottom", "pane", "hero", "strip", "card", "header", "rule",
	"key_normal", "key_hover", "key_pressed", "key_disabled",
	"keyp_normal", "keyp_hover", "keyp_pressed", "keyp_disabled"]
const TILE_NAMES: Array[String] = ["steel", "scan", "hazard"]
const COLOR_NAMES: Array[String] = ["teal", "soft", "label", "dim", "body"]
const FONT_STYLES: Array[String] = ["regular", "bold", "stencil"]

## Frame, in units.
const TOP_H: float = 30.0
const BOTTOM_H: float = 40.0
const LEFT_FRACTION: float = 0.575
const TEXT_PAD_X: float = 9.0
const TEXT_PAD_Y: float = 7.0
const GUTTER: float = 14.0
const RIGHT_PAD: float = 5.0
const CARD_GAP: float = 5.0
const CAPTION_GAP: float = 3.0
const HERO_ASPECT_MAX: float = 1.9
const STRIP_MIN_H: float = 18.0
## Display sizes in units. The body is never below [constant BODY_FLOOR]: the 1997 readable face's own size.
const BODY_FLOOR: int = 10
const BODY_CAP: int = 13
const BODY_AIM_CHARS: float = 50.0
const BODY_EM: float = 0.52
const HEAD_RATIO: float = 1.6
const LINE_RATIO: float = 0.3
## Sprint 145: a block that still does not fit at the floor size tightens its line spacing step by step (down to this ratio) before it
## scrolls: the two overlong campaign briefings (_C_110, _C_116) then fit whole instead of ending in a cut line.
const LINE_RATIO_MIN: float = 0.08
const LINE_RATIO_STEP: float = 0.05
## Sprint 145: pictures the 1997 programme names for "there is no picture" (the bitmaps say "no pictures available"): the skin draws
## nothing for them, so the hero is the pack's still, or the designed plate when the pack has none.
const PLACEHOLDER_PICTURES: Array[String] = ["none", "nopic"]
## Sprint 145 round 2: ONE right column for every mission and both blocks -- the hero (still, first picture or plate), under it
## the mission card of [constant MISSION_CARD_H], and at the foot the objectives band of [constant OBJ_BAND_H]: the block's other
## programme pictures as equal cards with their captions, or, when the block has none, one card with the mission's victory lines.
const MISSION_CARD_H: float = 46.0
## Round 3: the mission card gives way first (down to this) when a grown objectives band would leave the hero under its minimum.
const MISSION_CARD_MIN_H: float = 34.0
const OBJ_BAND_H: float = 126.0
const OBJ_BAND_MIN_H: float = 84.0
## A block whose captions fit no grid of the band (the tips of `_C_101`, four pictures) grows it (the hero gives way) up to this.
const OBJ_BAND_MAX_H: float = 186.0
const OBJ_COLS: int = 3
const PIC_MIN_SHARE: float = 0.4
const OBJECTIVE_TAG: String = "Objective"
const BODY_WEIGHT: float = 560.0
## Round 2: every functional caption (the hero's strip, the cards' captions, the tags) in the body face at this one size.
const CAPTION_PX: int = 12
const TAG_PX: int = 11
const TITLE_PX: int = 13
## The title never goes under this size. The tab the title stands in is 38.4 units wide, and the English "BRIEFING"
## fits it at exactly 8 (measured on the pack's bold face), which is what today's frames show; a longer word keeps 8 and
## the label grows to the right instead of shrinking further ([method _fit_title]).
const TITLE_FLOOR_PX: int = 8
## The room the mission's number starts from in the top bar when the title is short (the tab's right edge and a gap).
const TOP_STRIP_X: float = 66.0
const BAR_PX: int = 14
const KEY_PX: int = 14
const KEY_H: float = 30.4
const KEY_W: float = 92.0
const KEY_PRIMARY_W: float = 150.0
## Space left and right of a key's label. The widths above are minimums: a longer label widens its key.
const KEY_PAD: float = 14.0
## A key label never shrinks under the body's floor (the 1997 readable face's own size).
const KEY_FLOOR_PX: int = BODY_FLOOR
## The narrowest canvas the screen is drawn on (4:3 is 640 units wide, 16:9 wider): the key row must fit in it.
const CANVAS_MIN_W: float = 640.0
const KEY_GAP: float = 6.0
const KEY_MARGIN: float = 10.0
const ALERT: Color = Color(1.0, 0.45, 0.36)
const MARKER_RED: Color = Color(0.93, 0.27, 0.22)
const WELL: Color = Color(0.012, 0.045, 0.035)
## Paragraph roles ([method set_roles]).
const ROLE_BODY: int = 0
const ROLE_HEADING: int = 1
const ROLE_VICTORY: int = 2
const ROLE_DEFEAT: int = 3
const HERO_LABEL: String = "Location"
const SHEEN: String = "shader_type canvas_item;\n" \
	+ "uniform float gain = 1.32;\nuniform float gamma = 0.76;\nuniform float lift = 0.02;\n" \
	+ "void fragment() {\n\tvec4 c = texture(TEXTURE, UV);\n" \
	+ "\tc.rgb = clamp(pow(max(c.rgb, vec3(0.0)), vec3(gamma)) * gain + vec3(lift), 0.0, 1.0);\n\tCOLOR = c;\n}\n"

## cele_1225: a picture on its card. It fills the card whatever its shape (no black bars): a near fit is cropped to cover; a
## narrow one stands whole, its edges fading into its own backdrop. A figure on the green grid is not lifted (it washed out to
## white); everything else keeps the lift of [constant SHEEN].
const CARD_SHADER: String = """shader_type canvas_item;
uniform bool figure = false;
uniform vec3 backdrop = vec3(0.05, 0.16, 0.12);
void fragment() {
	vec2 d = fwidth(UV);
	float box = d.y / max(d.x, 0.000001);
	float pic = TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x;
	bool wide = pic > box;
	vec2 cover = (UV - 0.5) * (wide ? vec2(box / pic, 1.0) : vec2(1.0, pic / box)) + 0.5;
	vec2 whole = (UV - 0.5) * (wide ? vec2(1.0, pic / box) : vec2(box / pic, 1.0)) + 0.5;
	bool near = max(box / pic, pic / box) <= 1.2;
	vec3 c = texture(TEXTURE, near ? cover : clamp(whole, vec2(0.0), vec2(1.0))).rgb;
	if (!near) {
		vec3 around = backdrop;
		if (!figure) {
			around = vec3(0.0);
			for (int i = 0; i < 25; i++) {
				vec2 tap = vec2(float(i % 5), float(i / 5)) - 2.0;
				around += texture(TEXTURE, clamp(cover + tap * 0.035, vec2(0.0), vec2(1.0))).rgb;
			}
			around = around / 25.0 * 0.55 + vec3(0.0, 0.035, 0.025);
		}
		vec2 edge = min(whole, 1.0 - whole);
		float inside = smoothstep(0.0, wide ? 0.001 : 0.09, edge.x) * smoothstep(0.0, wide ? 0.09 : 0.001, edge.y);
		c = mix(around, c, inside);
	}
	if (figure) {
		c = pow(max(c, vec3(0.0)), vec3(1.25)) * 0.97;
	} else {
		c = clamp(pow(max(c, vec3(0.0)), vec3(0.76)) * 1.32 + vec3(0.02), 0.0, 1.0);
	}
	vec2 rim = min(UV, 1.0 - UV);
	c *= mix(0.72, 1.0, smoothstep(0.0, 0.16, min(rim.x, rim.y)));
	COLOR = vec4(c, COLOR.a);
}
"""
## cele_1225: where [method card_material] looks for the green grid backdrop (just inside the picture's own frame).
const CARD_PROBES: Array[Vector2] = [Vector2(0.1, 0.1), Vector2(0.5, 0.08), Vector2(0.9, 0.1), Vector2(0.08, 0.35),
	Vector2(0.92, 0.35), Vector2(0.08, 0.65), Vector2(0.92, 0.65), Vector2(0.1, 0.9), Vector2(0.35, 0.92), Vector2(0.9, 0.9),
	Vector2(0.22, 0.14), Vector2(0.78, 0.14)]

var _card_shader: Shader = null
var _dir: String = ""
var _layout: Dictionary = {}
var _scale: float = 2.5
var _nine: Dictionary = {}
var _tiles: Dictionary = {}
var _colours: Dictionary = {}
var _regular: Font = null
var _bold: Font = null
var _body: Font = null
var _caption_font: Font = null
var _horn: Texture2D = null
var _heroes: Dictionary = {}
var _hero_tex: Texture2D = null
var _hazard_y: float = 2.0
var _body_px: int = BODY_FLOOR
var _line_ratio: float = LINE_RATIO
var _head_font: Font = null
var _plan: Dictionary = {}
## Spaced faces by base font and glyph spacing.
var _faces: Dictionary = {}
var _keys: Array[Button] = []
var _primary: Button = null
var _over: Control = null
var _text: BriefingText = null
var _roles: PackedInt32Array = PackedInt32Array()
var _starts: PackedInt32Array = PackedInt32Array()
var _number: String = ""
var _name: String = ""
var _objectives: PackedStringArray = PackedStringArray()
var _title: Label = null
var _title_end: float = 0.0
var _material: ShaderMaterial = null
var _enlarged: Dictionary = {}
var _last_scroll: float = -1.0
var _last_visible: int = -2


## The skin `--xxi-briefing=` asks for, or null: none named, no `--hd` (the 1997 path and the plain remake never see
## it), named off by `--xxi-off=briefing`, or a pack that cannot be read (a warning, nothing attached).
static func from_args(args: PackedStringArray, hd_dir: String) -> XxiBriefingSkin:
	var dir: String = dir_from_args(args)
	if dir.is_empty() or is_off(args):
		return null
	if hd_dir.is_empty():
		push_warning("xxi: --xxi-briefing needs --hd; ignored")
		return null
	var skin: XxiBriefingSkin = XxiBriefingSkin.new()
	var error: String = skin.open(dir)
	if not error.is_empty():
		push_warning("xxi: --xxi-briefing=%s: %s; ignored" % [dir, error])
		skin.free()
		return null
	return skin


## The pack folder `--xxi-briefing=` names (the last one wins), or "".
static func dir_from_args(args: PackedStringArray) -> String:
	var out: String = ""
	for arg: String in args:
		if arg.begins_with(ARG):
			out = arg.substr(ARG.length())
	return out


## Whether any `--xxi-off=` lists the briefing.
static func is_off(args: PackedStringArray) -> bool:
	for arg: String in args:
		if not arg.begins_with(OFF_ARG):
			continue
		for part: String in arg.substr(OFF_ARG.length()).split(",", false):
			if part.strip_edges() == OFF_NAME:
				return true
	return false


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
	var colours: Dictionary = DictRead.as_dict(_layout["colors"])
	for name: String in COLOR_NAMES:
		var c: Array = DictRead.as_array(colours[name])
		_colours[name] = Color8(DictRead.as_int(c[0]), DictRead.as_int(c[1]), DictRead.as_int(c[2]))
	var horn: Dictionary = _dict(_dict(_layout.get("ornaments", null)).get("horn", null))
	var horn_image: Image = _read(dir, DictRead.as_string(horn.get("file", "")))
	if horn_image != null:
		_horn = ImageTexture.create_from_image(horn_image)
	_heroes = _dict(_layout.get("heroes", null))
	_regular = _pack_font("regular", _inter(600.0))
	_bold = _pack_font("bold", _inter(760.0))
	_body = _inter(BODY_WEIGHT)
	_caption_font = _inter(580.0)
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
	if layout.has("heroes") and not layout["heroes"] is Dictionary:
		return "heroes is not an object"
	return ""


## *value* when it is a JSON object, else an empty one (DictRead.as_dict refuses anything else).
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
		push_warning("xxi: --xxi-briefing: font %s cannot be read" % path)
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


## The ramp colours [BriefingText] draws a span in while the skin is on: the box's own (headings) in teal, the
## green-grey body in a near white, the alert ramp in a warm red -- the same three ramps, only the inks change.
func ramps() -> Dictionary:
	return {0: colour("teal"), 1: colour("body"), 2: ALERT}


# --- attaching ------------------------------------------------------------------

const Ambient = preload("res://game/screens/xxi_ambient.gd")
var _ambient: bool = false


## Put the backdrop first under [param root]'s children; call once from [method BriefingScreen.build].
func attach(root: Control, layer_on: bool = true) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(self)
	root.move_child(self, 0)
	_ambient = layer_on and Ambient.attach(root, "briefing")


## The layer was switched while the briefing stands: show or hide the ambient picture; the steel tile fills in when
## it is hidden.
func set_layer(enabled: bool) -> void:
	var parent: Node = get_parent()
	var node: Node = parent.get_node_or_null("XxiAmbient") if parent != null else null
	if enabled and node == null and parent is Control and Ambient.attach(parent as Control, "briefing"):
		# Ambient.attach places the picture behind the skin's panes, as on initial setup.
		node = parent.get_node_or_null("XxiAmbient")
	if node != null:
		node.set("visible", enabled)
	_ambient = enabled and node != null
	queue_redraw()


## The overlay over the pictures (the hero's lit frame, the cards' rims, the text's rules and markers), added by the
## screen right after its pictures so the text and the keys stay above it.
func add_overlay(root: Control) -> void:
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_over.draw.connect(_draw_over)
	root.add_child(_over)


## Unit placement: the rectangle's top-left and size in the canvas's units (a zero *size* keeps the control's own, as
## the screen's does).
static func place(control: Control, at: Vector2, size: Vector2 = Vector2.ZERO) -> void:
	control.anchor_left = 0.0
	control.anchor_right = 0.0
	control.anchor_top = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = at.x
	control.offset_top = at.y
	control.offset_right = at.x + size.x
	control.offset_bottom = at.y + size.y


# --- what the screen tells the skin ---------------------------------------------------

## The mission's number and name for the top bar ("" leaves a field empty), and its hero still when the pack has one.
func set_mission(mission: String, location_name: String) -> void:
	var digits: String = ""
	for i: int in range(mission.length()):
		if mission[i] >= "0" and mission[i] <= "9":
			digits += mission[i]
	_number = digits
	_name = location_name
	_hero_tex = null
	var file: String = DictRead.as_string(_heroes.get(mission, ""))
	if not file.is_empty():
		var image: Image = _read(_dir, file)
		if image != null:
			_hero_tex = ImageTexture.create_from_image(image)
	queue_redraw()


## Whether the pack holds a still for the mission last named.
func has_still() -> bool:
	return _hero_tex != null


## Which paragraph of the text is a heading, a victory or a defeat line (the `ROLE_*` constants, one per paragraph).
func set_roles(text: BriefingText, roles: PackedInt32Array) -> void:
	_text = text
	_roles = roles
	_starts = PackedInt32Array()
	var plain: String = text.get_parsed_text()
	var at: int = 0
	for line: String in plain.split("\n"):
		_starts.append(at)
		at += line.length() + 1
	if _over != null:
		_over.queue_redraw()


## Paragraph roles of a block's spans: the first span of every paragraph tells it. Headings are the shipped font 1; of three or
## more headings the second introduces the victory lines, the third the defeat lines (every shipped block with them is
## written that way).
static func roles_for(spans: Array) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var heads: int = 0
	var paragraph: int = 0
	var section: int = ROLE_BODY
	var total: int = 0
	for entry: Variant in spans:
		var span: Dictionary = entry
		if DictRead.as_int(span.get("font", 0)) == 1 and DictRead.as_string(span.get("text", "")) != "":
			total += 1
	var seen: Dictionary = {}
	for entry: Variant in spans:
		var span: Dictionary = entry
		paragraph += DictRead.as_int(span.get("breaks", 0))
		# Sprint 145: a span of blanks only ("Victory Conditions:" then " " then the line, in nine shipped blocks) is a blank line,
		# not a paragraph: it carries no marker.
		if DictRead.as_string(span.get("text", "")).strip_edges() == "":
			continue
		while out.size() <= paragraph:
			out.append(ROLE_BODY)
		if seen.has(paragraph):
			continue
		seen[paragraph] = true
		if DictRead.as_int(span.get("font", 0)) == 1:
			heads += 1
			section = ROLE_BODY
			if total >= 3:
				if heads == 2:
					section = ROLE_VICTORY
				elif heads == 3:
					section = ROLE_DEFEAT
			out[paragraph] = ROLE_HEADING
		else:
			out[paragraph] = section
	return out


## Sprint 145 round 2: whether a span is a 1997 authoring note ("** Short briefing (only the victory and defeat conditions)*", left in
## the defeat list of `_C_128` and `_C_130`): starred at both ends. The skin's screen does not show it; the string is not changed.
static func is_authoring_note(text: String) -> bool:
	var t: String = text.strip_edges()
	return t.length() > 3 and t.begins_with("**") and t.ends_with("*")


## A block's spans without the authoring notes ([method is_authoring_note]).
static func without_notes(spans: Array) -> Array:
	var out: Array = []
	for entry: Variant in spans:
		var span: Dictionary = entry
		if not is_authoring_note(DictRead.as_string(span.get("text", ""))):
			out.append(span)
	return out


## The victory lines of a block's spans (the paragraphs [method roles_for] marks [constant ROLE_VICTORY]), each paragraph one line.
static func objectives_for(spans: Array) -> PackedStringArray:
	var roles: PackedInt32Array = roles_for(spans)
	var order: Array[int] = []
	var lines: Dictionary = {}
	var paragraph: int = 0
	for entry: Variant in spans:
		var span: Dictionary = entry
		paragraph += DictRead.as_int(span.get("breaks", 0))
		var text: String = DictRead.as_string(span.get("text", ""))
		if text.strip_edges() == "" or paragraph >= roles.size() or roles[paragraph] != ROLE_VICTORY:
			continue
		if not lines.has(paragraph):
			order.append(paragraph)
			lines[paragraph] = ""
		lines[paragraph] = DictRead.as_string(lines[paragraph]) + text
	var out: PackedStringArray = PackedStringArray()
	for p: int in order:
		var line: String = DictRead.as_string(lines[p]).strip_edges()
		if not line.is_empty():
			out.append(line)
	return out


## The mission's victory lines for the objectives band when a block has no picture of its own ([method objectives_for]).
func set_objectives(lines: PackedStringArray) -> void:
	_objectives = lines
	queue_redraw()


# --- dressing the screen's own controls -------------------------------------------

func dress_title(title: Label) -> void:
	_title = title
	# The display face is small caps: set whole it reads evenly ("fi" is not a pair in it).
	title.text = title.text.to_upper()
	title.add_theme_font_override("font", _spaced(_bold, 1))
	title.add_theme_color_override("font_color", colour("teal"))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	title.add_theme_constant_override("shadow_offset_y", 1)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", TITLE_PX)


## The title label's size: as large as the top bar's left field holds, never under [constant TITLE_FLOOR_PX]. A title
## that is still wider at the floor is not cut: the label widens to the right and the mission's number moves along
## ([method mission_x]).
func _fit_title(field: Rect2) -> void:
	if _title == null:
		return
	var px: int = TITLE_PX
	var face: Font = _title.get_theme_font("font")
	while px > TITLE_FLOOR_PX and face.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > field.size.x - 2.0:
		px -= 1
	_title.add_theme_font_size_override("font_size", px)
	var wide: float = maxf(field.size.x, face.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 2.0)
	_title_end = field.position.x + wide
	place(_title, field.position, Vector2(wide, field.size.y))


## The title's size as last fitted.
func title_px() -> int:
	return _title.get_theme_font_size("font_size") if _title != null else 0


## Where the top bar's mission number starts: [constant TOP_STRIP_X], or further right when a long title reaches past it.
func mission_x() -> float:
	return maxf(TOP_STRIP_X, _title_end + 8.0)


func dress_text(text: BriefingText) -> void:
	_text = text
	_head_font = _spaced(_bold, 1)
	for slot: String in BriefingText.FONT_SLOTS:
		var bold: bool = slot.begins_with("bold")
		text.add_theme_font_override(slot, _head_font if bold else _body)
	_set_text_sizes(text)
	text.add_theme_color_override("default_color", colour("body").lightened(0.2))
	text.add_theme_color_override("font_shadow_color", Color(0.0, 0.04, 0.03, 0.8))
	text.add_theme_constant_override("shadow_offset_x", 0)
	text.add_theme_constant_override("shadow_offset_y", 1)
	text.ramps = ramps()
	var bar: VScrollBar = text.get_v_scroll_bar()
	if bar != null:
		var track: StyleBoxFlat = StyleBoxFlat.new()
		track.bg_color = Color(0.02, 0.12, 0.08, 0.8)
		var grab: StyleBoxFlat = StyleBoxFlat.new()
		grab.bg_color = colour("teal").darkened(0.15)
		for box: String in ["scroll", "scroll_focus"]:
			bar.add_theme_stylebox_override(box, track)
		for box: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
			bar.add_theme_stylebox_override(box, grab)


func _set_text_sizes(text: BriefingText) -> void:
	for slot: String in BriefingText.FONT_SLOTS:
		var bold: bool = slot.begins_with("bold")
		text.add_theme_font_size_override(slot + "_size", roundi(float(_body_px) * HEAD_RATIO) if bold else _body_px)
	text.add_theme_constant_override("line_separation", roundi(float(_body_px) * _line_ratio))


## The body size a text column of *width* units starts from: about [constant BODY_AIM_CHARS] characters a line, never
## under the floor (the 1997 readable face's own size) nor over the cap.
static func start_size(width: float) -> int:
	return clampi(floori(width / (BODY_AIM_CHARS * BODY_EM)), BODY_FLOOR, BODY_CAP)


## The body size back to where a new block starts from, for the text column the plan gives.
func reset_text_size(text: BriefingText) -> void:
	var width: float = 300.0
	if _plan.has("text"):
		var rect: Rect2 = _plan["text"]
		width = rect.size.x
	var size_px: int = start_size(width)
	if size_px != _body_px or not is_equal_approx(_line_ratio, LINE_RATIO):
		_body_px = size_px
		_line_ratio = LINE_RATIO
		_set_text_sizes(text)


## One step smaller when the block's lines are taller than the column: the size down to the floor, then (sprint 145) the line
## spacing down to [constant LINE_RATIO_MIN]; below that the label scrolls, as the overlong 1997 blocks do. True when something
## changed: the label lays itself out again and reports again.
func fit_text(text: BriefingText) -> bool:
	if text.size.y <= 0.0 or float(text.get_content_height()) <= text.size.y + 2.0:
		return false
	if _body_px > BODY_FLOOR:
		_body_px -= 1
	elif _line_ratio > LINE_RATIO_MIN + 0.001:
		_line_ratio = maxf(_line_ratio - LINE_RATIO_STEP, LINE_RATIO_MIN)
	else:
		return false
	_set_text_sizes(text)
	return true


## Whether the programme's picture *name* is the 1997 "no picture" placeholder (see [constant PLACEHOLDER_PICTURES]).
static func is_placeholder(picture: String) -> bool:
	return PLACEHOLDER_PICTURES.has(picture.to_lower())


func body_px() -> int:
	return _body_px


func dress_caption(caption: Label) -> void:
	caption.add_theme_font_override("font", _caption_font)
	caption.add_theme_font_size_override("font_size", CAPTION_PX)
	caption.add_theme_color_override("font_color", colour("body").darkened(0.08))
	caption.add_theme_color_override("font_shadow_color", Color(0.0, 0.05, 0.03, 0.8))
	caption.add_theme_constant_override("shadow_offset_y", 1)
	caption.add_theme_constant_override("line_spacing", 0)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## A programme picture as the skin shows it: enlarged once with a clean filter (Lanczos) and, on the control, lifted
## to the screen's level by a small shader. The programme's own texture is untouched.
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
		if image.get_width() < ENLARGE_BELOW_PX:
			image.convert(Image.FORMAT_RGBA8)
			image.resize(image.get_width() * 2, image.get_height() * 2, Image.INTERPOLATE_LANCZOS)
			out = ImageTexture.create_from_image(image)
	_enlarged[key] = out
	return out


## The lift shader for a picture's control.
func sheen() -> ShaderMaterial:
	if _material == null:
		var shader: Shader = Shader.new()
		shader.code = SHEEN
		_material = ShaderMaterial.new()
		_material.shader = shader
	return _material


## cele_1225: the card material for *texture*: [constant CARD_SHADER] with the picture's own backdrop.
func card_material(texture: Texture2D) -> ShaderMaterial:
	if _card_shader == null:
		_card_shader = Shader.new()
		_card_shader.code = CARD_SHADER
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = _card_shader
	var image: Image = texture.get_image() if texture != null else null
	if image == null or image.is_empty() or image.is_compressed():
		return made
	var green: Color = Color(0.0, 0.0, 0.0)
	var hits: int = 0
	for at: Vector2 in CARD_PROBES:
		var c: Color = image.get_pixel(int(at.x * float(image.get_width())), int(at.y * float(image.get_height())))
		if c.g > c.r * 1.3 and c.g >= c.b and c.g < 0.5 and c.g > 0.04:
			green += c
			hits += 1
	if hits >= 7:
		made.set_shader_parameter("figure", true)
		made.set_shader_parameter("backdrop", Vector3(green.r, green.g, green.b) / float(hits))
	return made


## The action row: the primary key pinned to the right end of the bottom bar, the others in order from the left. The
## face is drawn by [method _draw] under the button; the button keeps its own text, sounds and action.
## *spare* names, per button, the other labels the screen may put on it later (the tips key turns into "Briefing"): the key
## is wide enough for the longest of them, so a label is never cut.
func lay_out_keys(row: Array[Button], primary: Button, spare: Dictionary = {}) -> void:
	_keys = row
	_primary = primary
	if row.is_empty():
		return
	var labels: Array[PackedStringArray] = []
	for button: Button in row:
		var names: PackedStringArray = PackedStringArray([button.text.to_upper()])
		for other: Variant in DictRead.as_array(spare.get(button, [])):
			names.append(DictRead.as_string(other).to_upper())
		labels.append(names)
	var fit: Dictionary = key_layout(labels, row.find(primary))
	var key_px: int = fit["px"]
	var key_widths: PackedFloat32Array = fit["widths"]
	if not fit["fits"]:
		push_warning("xxi: briefing keys: the labels %s do not fit a %d-unit row at %d px; clipping labels to keep all actions reachable" % [
			str(labels), int(CANVAS_MIN_W), key_px])
	# Anchored to the bottom edge (and the primary key to the right edge), so the keys stand right before the canvas is sized.
	var top: float = -BOTTOM_H + (BOTTOM_H - KEY_H) * 0.5 + 1.5
	var left: float = KEY_MARGIN
	var none: StyleBoxEmpty = StyleBoxEmpty.new()
	for index: int in range(row.size()):
		var button: Button = row[index]
		var wide: bool = button == primary
		button.clip_text = not fit["fits"]
		var key_w: float = key_widths[index]
		button.anchor_top = 1.0
		button.anchor_bottom = 1.0
		button.offset_top = top
		button.offset_bottom = top + KEY_H
		if wide:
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
		button.text = button.text.to_upper()
		button.add_theme_font_override("font", _spaced(_bold, 1))
		button.add_theme_font_size_override("font_size", key_px)
		var lit: Color = Color(0.86, 1.0, 0.94) if wide else colour("teal")
		button.add_theme_color_override("font_color", lit)
		button.add_theme_color_override("font_hover_color", Color(0.9, 1.0, 0.96))
		button.add_theme_color_override("font_pressed_color", colour("label"))
		button.add_theme_color_override("font_focus_color", lit)
		button.add_theme_color_override("font_disabled_color", colour("dim"))
		button.add_theme_color_override("font_outline_color", Color(0.0, 0.1, 0.06, 0.8))
		button.add_theme_constant_override("outline_size", 0)
		if not button.draw.is_connected(queue_redraw):
			button.draw.connect(queue_redraw)
	queue_redraw()


## The key row's label size and widths for *labels* (per key, every label it may carry, upper case). Each key is at least
## [constant KEY_W] ([constant KEY_PRIMARY_W] for the key at *primary_index*) and wide enough for its longest label plus
## [constant KEY_PAD] on both sides at [constant KEY_PX]; when the row would not fit [constant CANVAS_MIN_W], every
## label goes one size smaller, down to [constant KEY_FLOOR_PX]. `fits` is false when it still does not fit at the floor.
## Returns `{px, widths, fits}`.
func key_layout(labels: Array[PackedStringArray], primary_index: int) -> Dictionary:
	var face: Font = _spaced(_bold, 1)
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


# --- the layout ---------------------------------------------------------------------

## A nine-slice's `inner` in units: [left, top, right, bottom].
func inset(name: String) -> Array[float]:
	var inner: Array[float] = _inner(name)
	return [inner[0] / _scale, inner[1] / _scale, inner[2] / _scale, inner[3] / _scale]


func _caption_height(text: String, width: float) -> float:
	if text.is_empty() or width <= 4.0:
		return 0.0
	return _caption_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, width, CAPTION_PX).y


## Where everything goes on a canvas of *canvas* units, as a Dictionary of units: `top`, `bottom`, `left`, `right`
## (the bars and the two panes), `text` (the text column, its marker gutter excluded), `hero` (the lit frame), `hero_pic`,
## `strip` (the caption strip), `hero_text` (what the strip says when the pack's own still stands in the hero; else ""), and
## `slots`, one per programme picture in order: `{pic, caption, card, hero}` (rectangles; `card` is empty for the hero); round 2:
## `dossier` (the mission card, always), `band` (the objectives band, always) and `objective` (the band again when the block has no
## other picture and the band shows the victory lines; else empty).
## *naturals* are the pictures' own sizes, *captions* their texts; with no still the first picture takes the hero place.
func arrange(canvas: Vector2, naturals: Array[Vector2], captions: PackedStringArray, still: bool) -> Dictionary:
	var plan: Dictionary = {}
	var width: float = canvas.x
	var height: float = canvas.y
	var main_h: float = height - TOP_H - BOTTOM_H
	var left_w: float = roundf(width * LEFT_FRACTION)
	var left: Rect2 = Rect2(0.0, TOP_H, left_w, main_h)
	var right: Rect2 = Rect2(left_w, TOP_H, width - left_w, main_h)
	plan["top"] = Rect2(0.0, 0.0, width, TOP_H)
	plan["bottom"] = Rect2(0.0, height - BOTTOM_H, width, BOTTOM_H)
	plan["left"] = left
	plan["right"] = right
	var pane: Array[float] = inset("pane")
	plan["text"] = Rect2(left.position.x + pane[0] + TEXT_PAD_X + GUTTER, left.position.y + pane[1] + TEXT_PAD_Y,
		left.size.x - pane[0] - pane[2] - 2.0 * TEXT_PAD_X - GUTTER,
		left.size.y - pane[1] - pane[3] - 2.0 * TEXT_PAD_Y)
	var c: Rect2 = Rect2(right.position.x + pane[0] + RIGHT_PAD, right.position.y + pane[1] + RIGHT_PAD,
		right.size.x - pane[0] - pane[2] - 2.0 * RIGHT_PAD, right.size.y - pane[1] - pane[3] - 2.0 * RIGHT_PAD)
	var hero: Array[float] = inset("hero")
	var card: Array[float] = inset("card")
	var strip_in: Array[float] = inset("strip")
	var pic_w: float = c.size.x - hero[0] - hero[2]
	var hero_index: int = -1 if still else 0
	if naturals.is_empty():
		hero_index = -1
	var plate: bool = hero_index < 0 and not still
	var hero_text: String = ""
	if hero_index >= 0:
		hero_text = captions[0] if captions.size() > 0 else ""
	elif still:
		hero_text = HERO_LABEL
	else:
		hero_text = _name if not _name.is_empty() else "Field briefing"
	var strip_text_h: float = _caption_height(hero_text, pic_w - 16.0)
	var strip_h: float = maxf(STRIP_MIN_H, strip_text_h + strip_in[1] + strip_in[3] + 3.0)
	var hero_min: float = hero[1] + hero[3] + strip_h + pic_w / HERO_ASPECT_MAX
	var cards: Array[int] = []
	for i: int in range(naturals.size()):
		if i != hero_index:
			cards.append(i)
	var count: int = cards.size()
	# Round 2: one geometry for every mission -- the hero, the mission card, the objectives band -- whatever the block holds.
	var band_h: float = OBJ_BAND_H
	if count > 0:
		while band_h < OBJ_BAND_MAX_H and not _band_fits(Rect2(c.position.x, 0.0, c.size.x, band_h), cards, captions, card):
			band_h += 6.0
	var card_h: float = MISSION_CARD_H
	var hero_h: float = c.size.y - band_h - card_h - 2.0 * CARD_GAP
	if hero_h < hero_min:
		card_h = maxf(MISSION_CARD_MIN_H, card_h - (hero_min - hero_h))
		hero_h = c.size.y - band_h - card_h - 2.0 * CARD_GAP
	if hero_h < hero_min:
		band_h = maxf(OBJ_BAND_MIN_H, band_h - (hero_min - hero_h))
		hero_h = c.size.y - band_h - card_h - 2.0 * CARD_GAP
	var frame: Rect2 = Rect2(c.position, Vector2(c.size.x, hero_h))
	plan["hero"] = frame
	plan["hero_pic"] = Rect2(frame.position.x + hero[0], frame.position.y + hero[1], pic_w,
		hero_h - hero[1] - hero[3] - strip_h)
	var strip: Rect2 = Rect2(frame.position.x + hero[0], frame.end.y - hero[3] - strip_h, pic_w, strip_h)
	plan["strip"] = strip
	plan["hero_text"] = hero_text if hero_index < 0 else ""
	plan["plate"] = plate
	plan["dossier"] = Rect2(c.position.x, frame.end.y + CARD_GAP, c.size.x, card_h)
	var band: Rect2 = Rect2(c.position.x, c.end.y - band_h, c.size.x, band_h)
	plan["band"] = band
	plan["objective"] = band if count == 0 else Rect2()
	var slots: Array = []
	for i: int in range(naturals.size()):
		slots.append({})
	if hero_index >= 0:
		var hero_pic: Rect2 = plan["hero_pic"]
		slots[hero_index] = {"pic": hero_pic,
			"caption": Rect2(strip.position.x + 8.0, strip.position.y + strip_in[1] + 1.5, strip.size.x - 16.0,
				strip_text_h), "card": Rect2(), "hero": true}
	if count > 0:
		# Up to three cards in one row; more (only tips blocks carry four) try two rows of two, then one card a row, and take the first
		# grid in which every caption fits its place and every picture keeps some height.
		var placed: Dictionary = {}
		for grid: Vector2i in _grids(count):
			placed = _band_grid(band, grid.x, grid.y, cards, captions, card)
			if DictRead.as_bool(placed.get("fits", false)):
				break
		var cells: Array = DictRead.as_array(placed.get("slots", []))
		for k: int in range(count):
			slots[cards[k]] = cells[k]
	plan["slots"] = slots
	_plan = plan
	# The title label stands in the top bar's left field.
	_fit_title(Rect2(16.0, 4.8, 38.4, 20.4))
	if _over != null:
		_over.queue_redraw()
	queue_redraw()
	return plan


## The grids the band tries for *count* cards, in order of preference.
static func _grids(count: int) -> Array[Vector2i]:
	if count == 1:
		return [Vector2i(1, 1)]
	if count <= OBJ_COLS:
		return [Vector2i(count, 1), Vector2i(1, count)]
	return [Vector2i(2, ceili(float(count) / 2.0)), Vector2i(1, count), Vector2i(OBJ_COLS, ceili(float(count) / float(OBJ_COLS)))]


## Whether one of the band's grids holds the cards in *band*.
func _band_fits(band: Rect2, cards: Array[int], captions: PackedStringArray, card: Array[float]) -> bool:
	for grid: Vector2i in _grids(cards.size()):
		if DictRead.as_bool(_band_grid(band, grid.x, grid.y, cards, captions, card).get("fits", false)):
			return true
	return false


## The objectives band's cards in a *cols* x *rows* grid: `{slots, fits}`. One card alone, or a card in a grid of one column, has its
## picture on the left and its caption beside it; otherwise the caption stands under the picture. `fits` is false when a caption is
## taller than its place or, under a caption, a picture keeps less than [constant PIC_MIN_SHARE] of the card's height.
func _band_grid(band: Rect2, cols: int, rows: int, cards: Array[int], captions: PackedStringArray, card: Array[float]) -> Dictionary:
	var count: int = cards.size()
	var card_w: float = (band.size.x - float(cols - 1) * CARD_GAP) / float(cols)
	var card_h: float = (band.size.y - float(rows - 1) * CARD_GAP) / float(rows)
	var inner_w: float = card_w - card[0] - card[2]
	var inner_h: float = card_h - card[1] - card[3]
	var side: bool = cols == 1
	var fits: bool = true
	var caption_h: float = 0.0
	if not side:
		for i: int in cards:
			var line: String = captions[i] if i < captions.size() else ""
			caption_h = maxf(caption_h, _caption_height(line, inner_w - 6.0))
		var room: float = inner_h * (1.0 - PIC_MIN_SHARE) - CAPTION_GAP
		if caption_h > room:
			fits = false
			caption_h = maxf(room, 0.0)
	var out: Array = []
	for k: int in range(count):
		var at: Rect2 = Rect2(band.position.x + float(k % cols) * (card_w + CARD_GAP),
			band.position.y + float(k / cols) * (card_h + CARD_GAP), card_w, card_h)
		var line: String = captions[cards[k]] if cards[k] < captions.size() else ""
		var picture: Rect2
		var words: Rect2
		if side:
			var share: float = 0.55 if count == 1 else 0.3
			var pic_w: float = minf(inner_h * 1.34, inner_w * (share if not line.is_empty() else 1.0))
			picture = Rect2(at.position.x + card[0], at.position.y + card[1], pic_w, inner_h)
			var wide: float = maxf(at.end.x - card[2] - picture.end.x - 12.0, 0.0)
			var need: float = _caption_height(line, wide)
			if need > inner_h + 0.5:
				fits = false
			var tall: float = minf(need, inner_h)
			words = Rect2(picture.end.x + 8.0, at.position.y + (at.size.y - tall) * 0.5, wide, tall)
		else:
			var gap: float = CAPTION_GAP if caption_h > 0.0 else 0.0
			picture = Rect2(at.position.x + card[0], at.position.y + card[1], inner_w, inner_h - gap - caption_h)
			words = Rect2(picture.position.x + 3.0, picture.end.y + gap, inner_w - 6.0, caption_h)
		out.append({"pic": picture, "caption": words, "card": at, "hero": false})
	return {"slots": out, "fits": fits}


## The plan as last arranged (empty before the first [method arrange]).
func plan() -> Dictionary:
	return _plan


# --- drawing ----------------------------------------------------------------------

func _process(_delta: float) -> void:
	if _text == null or _over == null or not is_instance_valid(_text):
		return
	var bar: VScrollBar = _text.get_v_scroll_bar()
	var value: float = bar.value if bar != null else 0.0
	if _text.typing() or not is_equal_approx(value, _last_scroll) or _text.visible_characters != _last_visible:
		_last_scroll = value
		_last_visible = _text.visible_characters
		_over.queue_redraw()


func _draw() -> void:
	if _nine.is_empty():
		return
	if not _ambient:
		_tile("steel", Rect2(Vector2.ZERO, size))
	if _plan.is_empty():
		return
	var left: Rect2 = _plan["left"]
	var right: Rect2 = _plan["right"]
	for pane: Rect2 in [left, right]:
		_draw_nine("pane", pane)
		_scan(pane, "pane")
		_light_pane(pane)
	var top: Rect2 = _plan["top"]
	var bottom: Rect2 = _plan["bottom"]
	_draw_nine("bar_top", top)
	_draw_nine("bar_bottom", bottom)
	_tile("hazard", Rect2(bottom.position.x, bottom.position.y + _hazard_y / _scale, bottom.size.x,
		minf(7.0 / _scale, bottom.size.y)))
	_draw_top(top)
	_draw_horns(top)
	_draw_hero()
	var slots: Array = _plan["slots"]
	for entry: Variant in slots:
		var slot: Dictionary = entry
		if slot.is_empty():
			continue
		var cell: Rect2 = slot["card"]
		var is_hero: bool = slot["hero"]
		if not is_hero:
			_draw_nine("card", cell)
			_scan(cell, "card")
		var picture: Rect2 = slot["pic"]
		draw_rect(picture, WELL)
	_draw_dossier()
	_draw_objective()
	for button: Button in _keys:
		if is_instance_valid(button):
			_draw_key(button)


## Sprint 145: the mission card under a still that has no hint pictures to sit beside: the mission's number in the display face and
## the place's name, both facts the top bar shows too (nothing 1997 does not say).
func _draw_dossier() -> void:
	var box: Rect2 = _plan.get("dossier", Rect2())
	if box.size.y <= 0.0:
		return
	_draw_nine("card", box)
	var inner: Array[float] = inset("card")
	var glass: Rect2 = Rect2(box.position.x + inner[0], box.position.y + inner[1], box.size.x - inner[0] - inner[2],
		box.size.y - inner[1] - inner[3])
	draw_rect(glass, WELL)
	_tile_on(self, "scan", glass)
	var mark: Font = _spaced(_bold, 2)
	var digits: String = _number if not _number.is_empty() else "--"
	var size_px: int = int(minf(glass.size.y * 0.86, 36.0))
	var wide_n: float = mark.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var number_x: float = glass.position.x + 9.0
	var base_y: float = glass.get_center().y + (mark.get_ascent(size_px) - mark.get_descent(size_px)) * 0.5
	draw_rect(Rect2(glass.position.x, glass.position.y, 3.0, glass.size.y), Color(colour("teal"), 0.85))
	draw_string(mark, Vector2(number_x, base_y), digits, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, colour("teal").lightened(0.05))
	var split_x: float = number_x + wide_n + 9.0
	draw_rect(Rect2(split_x, glass.position.y + 5.0, 1.0, glass.size.y - 10.0), Color(colour("teal"), 0.45))
	var x: float = split_x + 9.0
	var room: float = glass.end.x - x - 8.0
	var place: String = _name.to_upper() if not _name.is_empty() else "FIELD BRIEFING"
	var face: Font = _spaced(_bold, 1)
	var px: int = 13
	while px > 9 and face.get_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	var lines: int = 1 if face.get_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room else 2
	var name_h: float = face.get_height(px) * float(lines)
	var tag_h: float = _caption_font.get_height(TAG_PX)
	var with_tag: bool = tag_h + name_h <= glass.size.y - 2.0
	var top: float = glass.get_center().y - ((tag_h if with_tag else 0.0) + name_h) * 0.5
	if with_tag:
		draw_string(_caption_font, Vector2(x, top + _caption_font.get_ascent(TAG_PX)), "Mission", HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_PX,
			colour("dim").lightened(0.15))
		top += tag_h
	draw_multiline_string(face, Vector2(x, top + face.get_ascent(px)), place, HORIZONTAL_ALIGNMENT_LEFT, room, px, 2, colour("soft"))


## Round 2: the objectives band of a block with no picture of its own: a card with the mission's victory lines (the same 1997 lines
## the text column shows; [method set_objectives]), each behind the column's victory marker. The place's name when there are none.
func _draw_objective() -> void:
	var box: Rect2 = _plan.get("objective", Rect2())
	if box.size.y <= 0.0:
		return
	_draw_nine("card", box)
	var inner: Array[float] = inset("card")
	var glass: Rect2 = Rect2(box.position.x + inner[0], box.position.y + inner[1], box.size.x - inner[0] - inner[2],
		box.size.y - inner[1] - inner[3])
	draw_rect(glass, WELL)
	_tile_on(self, "scan", glass)
	# round 3: a split card, a reticle tile on the left (the plate's mark), the tag and the victory lines beside it, centred as a block
	var tile_w: float = minf(52.0, glass.size.x * 0.22)
	var tile: Rect2 = Rect2(glass.position.x, glass.position.y, tile_w, glass.size.y)
	_fade(tile, Color(colour("teal"), 0.16), Color(colour("teal"), 0.05), false)
	draw_rect(Rect2(tile.end.x, glass.position.y + 6.0, 1.0, glass.size.y - 12.0), Color(colour("teal"), 0.45))
	_draw_reticle_mark(tile.get_center(), minf(tile_w * 0.34, 15.0))
	var x: float = tile.end.x + 10.0
	var lines: PackedStringArray = _objectives
	if lines.is_empty():
		lines = PackedStringArray([_name if not _name.is_empty() else "Field briefing"])
	var text_x: float = x + 12.0
	var width: float = glass.end.x - text_x - 10.0
	var line_h: float = _caption_font.get_height(CAPTION_PX)
	var head_h: float = _caption_font.get_height(TAG_PX) + 3.0 + 6.0
	var block_h: float = head_h - 5.0
	for line: String in lines:
		block_h += _caption_font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, width, CAPTION_PX).y + 5.0
	var y: float = glass.position.y + maxf(6.0, (glass.size.y - block_h) * 0.5)
	draw_string(_caption_font, Vector2(x, y + _caption_font.get_ascent(TAG_PX)), OBJECTIVE_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_PX,
		colour("dim").lightened(0.15))
	y += _caption_font.get_height(TAG_PX) + 3.0
	draw_rect(Rect2(x, y, glass.end.x - x - 10.0, 1.0), Color(colour("teal"), 0.35))
	y += 6.0
	for line: String in lines:
		var room: int = int(floorf((glass.end.y - 4.0 - y) / line_h))
		if room <= 0:
			break
		var size: Vector2 = _caption_font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, width, CAPTION_PX, room)
		var mid: Vector2 = Vector2(x + 4.0, y + line_h * 0.5)
		var r: float = 2.7
		draw_circle(mid, r + 2.4, Color(colour("teal"), 0.16))
		draw_colored_polygon(PackedVector2Array([mid + Vector2(0.0, -r), mid + Vector2(r, 0.0), mid + Vector2(0.0, r),
			mid + Vector2(-r, 0.0)]), colour("teal"))
		draw_multiline_string(_caption_font, Vector2(text_x, y + _caption_font.get_ascent(CAPTION_PX)), line, HORIZONTAL_ALIGNMENT_LEFT,
			width, CAPTION_PX, room, colour("body").lightened(0.2))
		y += size.y + 5.0


## Depth for a docked pane: a teal bloom from the top edge, a dark fall-off at the foot and the sides (over the glass only).
func _light_pane(pane: Rect2) -> void:
	var inset_in: Array[float] = inset("pane")
	var glass: Rect2 = Rect2(pane.position + Vector2(inset_in[0], inset_in[1]),
		pane.size - Vector2(inset_in[0] + inset_in[2], inset_in[1] + inset_in[3]))
	if glass.size.x < 8.0 or glass.size.y < 8.0:
		return
	var clear: Color = Color(0.0, 0.0, 0.0, 0.0)
	var bloom: Color = Color(colour("teal"), 0.13)
	var rise: float = minf(glass.size.y * 0.32, 80.0)
	_fade(Rect2(glass.position, Vector2(glass.size.x, rise)), bloom, clear, true)
	var shade: Color = Color(0.0, 0.03, 0.02, 0.42)
	var fall: float = minf(glass.size.y * 0.30, 70.0)
	_fade(Rect2(glass.position.x, glass.end.y - fall, glass.size.x, fall), clear, shade, true)
	var edge: float = minf(glass.size.x * 0.08, 26.0)
	_fade(Rect2(glass.position, Vector2(edge, glass.size.y)), shade, clear, false)
	_fade(Rect2(glass.end.x - edge, glass.position.y, edge, glass.size.y), clear, shade, false)


## Round 3: the objective card's mark, a targeting reticle (ring, four ticks, a centre dot) in the terminal teal.
func _draw_reticle_mark(at: Vector2, r: float) -> void:
	var teal: Color = colour("teal")
	draw_circle(at, r + 5.0, Color(teal, 0.08))
	draw_arc(at, r, 0.0, TAU, 40, Color(teal, 0.9), 1.6, true)
	draw_arc(at, r * 0.55, 0.0, TAU, 28, Color(teal, 0.45), 1.0, true)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(at + d * (r - 3.0), at + d * (r + 4.0), teal, 1.6, true)
	draw_circle(at, 1.8, teal)


## A rectangle filled with a gradient from colour *a* (top or left) to *b* (bottom or right).
func _fade(area: Rect2, a: Color, b: Color, vertical: bool, canvas: CanvasItem = null) -> void:
	var target: CanvasItem = self if canvas == null else canvas
	var pts: PackedVector2Array = PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end,
		Vector2(area.position.x, area.end.y)])
	var cols: PackedColorArray = PackedColorArray([a, a, b, b] if vertical else [a, b, b, a])
	target.draw_polygon(pts, cols)


## A tactical-display finish over the hero picture: scanlines, a dark vignette and a ruler along the foot.
func _finish_hero(over: CanvasItem, picture: Rect2) -> void:
	var y: float = picture.position.y + 1.0
	while y < picture.end.y - 1.0:
		over.draw_rect(Rect2(picture.position.x, y, picture.size.x, 0.6), Color(0.0, 0.04, 0.03, 0.08))
		y += 1.6
	var dark: Color = Color(0.0, 0.03, 0.02, 0.28)
	var clear: Color = Color(0.0, 0.0, 0.0, 0.0)
	var w: float = minf(picture.size.x * 0.12, 34.0)
	var h: float = minf(picture.size.y * 0.16, 30.0)
	_fade(Rect2(picture.position, Vector2(picture.size.x, h)), dark, clear, true, over)
	_fade(Rect2(picture.position.x, picture.end.y - h, picture.size.x, h), clear, dark, true, over)
	_fade(Rect2(picture.position, Vector2(w, picture.size.y)), dark, clear, false, over)
	_fade(Rect2(picture.end.x - w, picture.position.y, w, picture.size.y), clear, dark, false, over)
	var tick: Color = Color(colour("teal"), 0.55)
	var x: float = picture.position.x + 14.0
	var n: int = 0
	var base: float = picture.end.y - 2.0
	while x < picture.end.x - 12.0:
		var long_tick: bool = n % 5 == 0
		over.draw_rect(Rect2(x, base - (5.0 if long_tick else 2.6), 0.8, 5.0 if long_tick else 2.6), tick)
		x += 9.0
		n += 1


func _draw_top(top: Rect2) -> void:
	var cy: float = top.size.y * 0.5
	var strip_x: float = mission_x()
	var head: Font = _spaced(_bold, 1)
	var number: String = "MISSION %s" % _number if not _number.is_empty() else ""
	var x: float = strip_x
	if not number.is_empty():
		draw_string(head, Vector2(x, cy + 4.2), number, HORIZONTAL_ALIGNMENT_LEFT, -1, BAR_PX, colour("teal"))
		x += head.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, BAR_PX).x + 16.0
	if not _name.is_empty():
		var room: float = top.size.x - 60.0 - x - 6.0
		draw_string(_regular, Vector2(x, cy + 4.0), _name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, maxf(room, 20.0), BAR_PX - 1,
			colour("soft"))
	# The lamp in the right field.
	var lamp: Vector2 = Vector2(top.size.x - 28.0, cy)
	draw_circle(lamp, 5.2, Color(0.0, 0.0, 0.0, 0.55))
	draw_circle(lamp, 4.2, colour("teal").darkened(0.35))
	draw_circle(lamp, 2.7, colour("teal"))
	draw_circle(lamp + Vector2(-0.9, -0.9), 1.0, Color(0.9, 1.0, 0.96, 0.9))


## The pack's horn at both outer ends of the top bar (the right one mirrored), over the bar and the panes' rims.
func _draw_horns(top: Rect2) -> void:
	if _horn == null:
		return
	var reach: float = _horn.get_width() / _scale
	for right: bool in [false, true]:
		draw_set_transform(Vector2(top.size.x if right else 0.0, 0.0), 0.0, Vector2(-1.0 if right else 1.0, 1.0))
		draw_texture_rect(_horn, Rect2(Vector2.ZERO, Vector2(reach, _horn.get_height() / _scale)), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The hero: the pack's still, cropped to cover its picture area (the programme's own picture, when there is no still,
## is a control placed there by the screen).
func _draw_hero() -> void:
	var picture: Rect2 = _plan["hero_pic"]
	draw_rect(picture, WELL)
	var plate: bool = _plan["plate"]
	if plate:
		_tile_on(self, "scan", picture)
		var mid: Vector2 = picture.get_center()
		var ring: float = minf(picture.size.y * 0.24, 46.0)
		var ink: Color = Color(colour("teal"), 0.5)
		draw_arc(mid, ring, 0.0, TAU, 64, ink, 1.4, true)
		draw_arc(mid, ring * 0.45, 0.0, TAU, 48, Color(colour("teal"), 0.3), 1.0, true)
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(mid + d * ring * 0.7, mid + d * ring * 1.35, ink, 1.2, true)
		draw_circle(mid, 2.2, colour("teal"))
	if _hero_tex != null:
		var source: Vector2 = _hero_tex.get_size()
		var cover: float = maxf(picture.size.x / source.x, picture.size.y / source.y)
		var region: Vector2 = picture.size / cover
		draw_texture_rect_region(_hero_tex, picture, Rect2((source - region) * 0.5, region))
	var strip: Rect2 = _plan["strip"]
	_draw_nine("strip", strip)
	var words: String = _plan["hero_text"]
	if not words.is_empty():
		var face: Font = _caption_font
		var wide: float = face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, CAPTION_PX).x
		var base: float = strip.get_center().y + (face.get_ascent(CAPTION_PX) - face.get_descent(CAPTION_PX)) * 0.5
		draw_string(face, Vector2(strip.position.x + (strip.size.x - wide) * 0.5, base), words, HORIZONTAL_ALIGNMENT_LEFT, -1,
			CAPTION_PX, colour("soft"))


func _tile(name: String, area: Rect2) -> void:
	_tile_on(self, name, area)


func _scan(area: Rect2, kind: String) -> void:
	var inner: Array[float] = _inner(kind)
	var glass: Rect2 = Rect2(area.position + Vector2(inner[0], inner[1]) / _scale,
		area.size - Vector2(inner[0] + inner[2], inner[1] + inner[3]) / _scale)
	if glass.size.x > 0.0 and glass.size.y > 0.0:
		_tile_on(self, "scan", glass)


func _tile_on(canvas: CanvasItem, name: String, area: Rect2) -> void:
	var tex: Texture2D = _tiles[name]
	var tile: Vector2 = tex.get_size() / _scale
	var y: float = area.position.y
	while y < area.end.y - 0.01:
		var h: float = minf(tile.y, area.end.y - y)
		var x: float = area.position.x
		while x < area.end.x - 0.01:
			var w: float = minf(tile.x, area.end.x - x)
			canvas.draw_texture_rect_region(tex, Rect2(x, y, w, h), Rect2(0.0, 0.0, w * _scale, h * _scale))
			x += tile.x
		y += tile.y


func _inner(name: String) -> Array[float]:
	return DictRead.as_dict(_nine[name])["inner"]


## A nine-slice: the corners at their own size, the edges and the centre stretched.
func _draw_nine(name: String, rect: Rect2, state_tex: Texture2D = null) -> void:
	_nine_on(self, name, rect, state_tex)


func _nine_on(canvas: CanvasItem, name: String, rect: Rect2, state_tex: Texture2D = null) -> void:
	var entry: Dictionary = DictRead.as_dict(_nine[name])
	var tex: Texture2D = state_tex if state_tex != null else entry["tex"]
	var m: Array[float] = entry["margin"]
	var tw: float = tex.get_width()
	var th: float = tex.get_height()
	# Corner sizes on screen: the margin in units, shrunk if the rectangle is too small for both sides.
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
			# Let the room show through the glass only. Keep every rim, image and caption opaque.
			if _ambient and name == "pane" and i == 1 and j == 1:
				canvas.draw_texture_rect_region(tex, dst, src, Color(1.0, 1.0, 1.0, 0.48))
			else:
				canvas.draw_texture_rect_region(tex, dst, src)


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
	_draw_nine(name, Rect2(button.position, button.size))


## Over the pictures: the hero's lit frame, a hairline round every picture, and over the text's gutter the headings' rules
## and the victory and defeat markers (only for paragraphs the typewriter has reached).
func _draw_over() -> void:
	if _over == null or _plan.is_empty():
		return
	var frame: Rect2 = _plan["hero"]
	var hero_pic: Rect2 = _plan["hero_pic"]
	_finish_hero(_over, hero_pic)
	_nine_on(_over, "hero", frame)
	var slots: Array = _plan["slots"]
	for entry: Variant in slots:
		var slot: Dictionary = entry
		if slot.is_empty():
			continue
		var is_hero: bool = slot["hero"]
		if is_hero:
			continue
		var picture: Rect2 = slot["pic"]
		_over.draw_rect(picture, Color(0.62, 0.95, 0.8, 0.22), false, 1.0)
		_over.draw_rect(Rect2(picture.position, Vector2(picture.size.x, picture.size.y * 0.45)), Color(0.55, 1.0, 0.85, 0.035))
	_draw_marks()


func _draw_marks() -> void:
	if _text == null or not is_instance_valid(_text) or _roles.is_empty() or not _text.is_inside_tree():
		return
	var box: Rect2 = Rect2(_text.position, _text.size)
	var bar: VScrollBar = _text.get_v_scroll_bar()
	var scroll: float = bar.value if bar != null else 0.0
	var shown: int = _text.visible_characters
	var count: int = mini(_text.get_paragraph_count(), _roles.size())
	var head_h: float = _head_font.get_height(roundi(float(_body_px) * HEAD_RATIO)) if _head_font != null else 14.0
	var body_h: float = _body.get_height(_body_px) if _body != null else 12.0
	var gutter_x: float = box.position.x - GUTTER + 1.0
	for p: int in range(count):
		var role: int = _roles[p]
		if role == ROLE_BODY or p >= _starts.size():
			continue
		if shown >= 0 and _starts[p] >= shown:
			continue
		var y: float = box.position.y + _text.get_paragraph_offset(p) - scroll
		if y < box.position.y - 2.0 or y > box.end.y:
			continue
		if role == ROLE_HEADING:
			var rule_y: float = y + head_h + 0.5
			if rule_y + 3.0 <= box.end.y + 2.0:
				_over.draw_rect(Rect2(gutter_x, rule_y, box.size.x + GUTTER - 4.0, 1.0), Color(colour("teal"), 0.55))
				_over.draw_rect(Rect2(gutter_x, rule_y + 1.0, box.size.x + GUTTER - 4.0, 1.0), Color(0.0, 0.0, 0.0, 0.4))
				_over.draw_rect(Rect2(gutter_x, rule_y - 0.5, 18.0, 2.0), colour("teal"))
		else:
			var tone: Color = colour("teal") if role == ROLE_VICTORY else MARKER_RED
			var mid: Vector2 = Vector2(gutter_x + 4.0, y + body_h * 0.55)
			var r: float = 2.7
			var pts: PackedVector2Array = PackedVector2Array([mid + Vector2(0.0, -r), mid + Vector2(r, 0.0),
				mid + Vector2(0.0, r), mid + Vector2(-r, 0.0)])
			_over.draw_circle(mid, r + 2.4, Color(tone, 0.16))
			_over.draw_colored_polygon(pts, tone)
