class_name XxiMarkerPlate
extends Control

## Sprint 78, `--xxi-markers`: the acting soldier's plate over its head, after the
## painted direction 4 of `XXI_Century_Mod_Build/qa/sprint76` -- a dark plate with
## a warm keyline, a red tab, the unit's **name** and its **action points** as
## pips, joined to the head by a short stem. The two values are the ones the unit
## panel shows (`view["name"]`, `view["mp"]`); nothing else is shown or derived.
## More than [constant MAX_PIPS] points, or none, read as a numeral.
##
## Drawn by [XxiMarkers] in a [CanvasLayer] under the HUD, inside a clipping
## control the size of the mission window; this control only draws, at the head's
## window point [member head], with the opacity [member alpha].
##
## The face is Inter (SIL OFL 1.1, `fonts/Inter.woff2` and its licence beside it).
## The painted concept used a stencil face; no stencil face that is free to ship
## is on this machine, so the name is Inter in heavy capitals.

const FONT_PATH: String = "res://game/overlay/fonts/Inter.woff2"
const FONT_WEIGHT: float = 760.0
## The name's size in rows of the 1997 layout's 480 (19 px at 960).
const FONT_ROWS: float = 9.5
const MAX_PIPS: int = 8
## Colours: the squad's warm lamp white, the plate, its keyline, the red tab.
const WARM: Color = Color(1.0, 0.894, 0.714)
const PLATE: Color = Color(0.045, 0.05, 0.058, 0.86)
const KEYLINE: Color = Color(1.0, 0.894, 0.714, 0.5)
const TAB: Color = Color(0.86, 0.2, 0.12)
const PIP_OFF: Color = Color(1.0, 0.894, 0.714, 0.22)

var text: String = ""
var points: int = 0
## The head's point in this control's space, and the opacity.
var head: Vector2 = Vector2.ZERO
var alpha: float = 0.0
var _font: Font = null
var _size_px: int = 16


func _init() -> void:
	_font = plate_font()


## Inter at [constant FONT_WEIGHT], or Godot's own face when the file is missing.
static func plate_font() -> Font:
	var file: FontFile = null
	if ResourceLoader.exists(FONT_PATH):
		file = load(FONT_PATH) as FontFile
	if file == null:
		push_warning("xxi markers: %s cannot be loaded; the plate falls back to Godot's own face" % FONT_PATH)
		return ThemeDB.fallback_font
	var face: FontVariation = FontVariation.new()
	face.base_font = file
	var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	face.variation_opentype = {tag: FONT_WEIGHT}
	face.spacing_glyph = 1
	return face


## The opacity for a head at window point *at*: full inside, fading to none over
## *fade* of the window's height at its edges, none outside. *half_width* is the
## plate's half width: at the left and right edges the fade is measured from the
## plate's own side, so it fades out before the window's edge would cut it.
static func edge_alpha(at: Vector2, area: Rect2, fade: float, half_width: float = 0.0) -> float:
	var margin: float = maxf(area.size.y * fade, 1.0)
	var inside: float = minf(minf(at.x - half_width - area.position.x, area.end.x - half_width - at.x),
		minf(at.y - area.position.y, area.end.y - at.y))
	return clampf(inside / margin, 0.0, 1.0)


## Half the plate's width at the size last placed, in this control's units.
func half_width() -> float:
	return width() * 0.5


## The plate's width at the size last placed.
func width() -> float:
	if _font == null:
		return 0.0
	var fs: float = float(_size_px)
	var name_w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size_px).x
	var right_w: float = _font.get_string_size(str(points), HORIZONTAL_ALIGNMENT_LEFT, -1, _size_px).x
	if as_pips(points):
		right_w = float(points) * _pip_w(fs) + float(points - 1) * _pip_gap(fs)
	return _tab_w(fs) + _pad(fs) + name_w + _gap(fs) + 1.0 + _gap(fs) + right_w + _pad(fs)


static func _pad(fs: float) -> float:
	return roundf(fs * 0.45)


static func _tab_w(fs: float) -> float:
	return maxf(roundf(fs * 0.2), 2.0)


static func _gap(fs: float) -> float:
	return roundf(fs * 0.42)


static func _pip_w(fs: float) -> float:
	return maxf(roundf(fs * 0.3), 3.0)


static func _pip_gap(fs: float) -> float:
	return maxf(roundf(fs * 0.16), 2.0)


## The unit shown: its name (in capitals) and its action points left.
func set_unit(unit_name: String, action_points: int) -> void:
	text = unit_name.to_upper()
	points = maxi(action_points, 0)
	queue_redraw()


## Stand the plate over *at* (this control's space) for a viewport *rows_px*
## pixels tall, at opacity *opacity*.
func place(at: Vector2, rows_px: float, opacity: float) -> void:
	head = at
	alpha = opacity
	_size_px = maxi(int(roundf(FONT_ROWS * rows_px / 480.0)), 8)
	queue_redraw()


## Whether the points read as pips (else a numeral).
static func as_pips(count: int) -> bool:
	return count > 0 and count <= MAX_PIPS


func _fade(colour: Color) -> Color:
	return Color(colour.r, colour.g, colour.b, colour.a * alpha)


func _draw() -> void:
	if alpha <= 0.0 or text.is_empty() or _font == null:
		return
	var fs: float = float(_size_px)
	var pad: float = _pad(fs)
	var tab_w: float = _tab_w(fs)
	var height: float = roundf(fs * 1.6)
	var stem: float = roundf(fs * 0.95)
	var gap: float = _gap(fs)
	var name_w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size_px).x
	var pip_w: float = _pip_w(fs)
	var pip_h: float = roundf(fs * 0.72)
	var pip_gap: float = _pip_gap(fs)
	var numeral: String = "" if as_pips(points) else str(points)
	var plate_w: float = width()
	var x0: float = roundf(head.x - plate_w * 0.5)
	var y1: float = roundf(head.y - stem)
	var y0: float = y1 - height
	var plate: Rect2 = Rect2(x0, y0, plate_w, height)
	draw_rect(plate, _fade(PLATE))
	draw_rect(Rect2(x0, y0, tab_w, height), _fade(TAB))
	draw_rect(plate.grow(-0.5), _fade(KEYLINE), false, 1.0)
	var baseline: float = roundf(y0 + (height + _font.get_ascent(_size_px) - _font.get_descent(_size_px)) * 0.5)
	var x: float = x0 + tab_w + pad
	draw_string(_font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, _size_px, _fade(WARM))
	x += name_w + gap
	draw_line(Vector2(x + 0.5, y0 + height * 0.22), Vector2(x + 0.5, y1 - height * 0.22), _fade(KEYLINE), 1.0)
	x += 1.0 + gap
	if numeral.is_empty():
		var top: float = roundf(y0 + (height - pip_h) * 0.5)
		for i: int in range(points):
			draw_rect(Rect2(x, top, pip_w, pip_h), _fade(WARM))
			x += pip_w + pip_gap
	else:
		draw_string(_font, Vector2(x, baseline), numeral, HORIZONTAL_ALIGNMENT_LEFT, -1, _size_px, _fade(WARM))
	# The stem and the point it stands on.
	draw_line(Vector2(head.x, y1), Vector2(head.x, head.y - fs * 0.12), _fade(WARM), maxf(fs * 0.08, 1.0))
	draw_circle(head, maxf(fs * 0.13, 1.5), _fade(WARM))
