class_name XxiDeck
extends RefCounted

## Sprint 140, `--xxi-deck=DIR` (a trial, off by default): the floor marks of the 1997 battle interface -- the movement
## points left on a cell, the selected soldier's cell, the pointer's frame, the hit bands, the warp and deployment cells
## and the defending, jam and panic marks -- redrawn as signs painted and lit on the deck ("Znaki na pokladzie").
##
## **It shows what 1997 shows, nothing more.** [GroundSprites] still decides every mark: which cell, which state, at
## which moment, with the blink, the platform ride and the far view as before. It keeps creating the 1997 [Sprite3D] for
## each of them; with a deck set, a covered mark loses the sprite's texture and gets one decal as its child (so the decal
## moves, hides and blinks with the mark). A mark the pack does not cover -- the far view's flags, the victory-point
## letters, a state the pack has no sign for -- stays the 1997 sprite. No path, no line of fire, no squad or contact marks.
## One sign 1997 lacks (sprint 149, owner 12-03): the squad commander's leader sign under the units whose type the pack's
## `leader_types` lists, drawn only when the pack has a `leader` entry (no entry, no sign; `--xxi-off=dklead` turns it off).
##
## **Like 1997, no depth test**: a marked cell is never hidden by what stands in front of it (docs/43 section 3);
## the decal's shader draws over crates and bodies exactly where the sprite did.
##
## The art is a pack folder (`PACK_SPEC.md` of qa/sprint140; `deck.json` + PNG) read from disk, so presentation only: it never
## reaches `core/`, a save or the canonical hash. Needs `--hd` and the ENHANCED preset, like the other XXI layers.
## `--xxi-off=` names five parts ([constant OFF_PARTS]); `--xxi-deck-band=a|b|c|d` picks the hit band's treatment.

const ARG: String = "--xxi-deck="
const BAND_ARG: String = "--xxi-deck-band="
const SHADER: String = "res://game/overlay/xxi_deck.gdshader"
## ringfix_1219: the twin used for floor-flat signs (modes cell and yaw): still no depth test (a marked cell and its digit
## stay visible behind walls and crates), but a soldier standing in the cell is not painted over. Tag signs keep SHADER.
const SHADER_FLOOR: String = "res://game/overlay/xxi_deck_floor.gdshader"
const SCHEMA: String = "xxi_deck/1"
## The `--xxi-off=` names: own cell (state 50), pointer frame, cell marks (digits, warp, deployment), hit bands, unit marks.
const OFF_OWN: String = "dkown"
const OFF_HOVER: String = "dkhover"
const OFF_CELL: String = "dkcell"
const OFF_BAND: String = "dkband"
const OFF_UNIT: String = "dkunit"
## Sprint 149: the leader sign under the squad commander (a unit whose type the pack's `leader_types` lists).
const OFF_LEAD: String = "dklead"
const OFF_PARTS: Array[String] = [OFF_OWN, OFF_HOVER, OFF_CELL, OFF_BAND, OFF_UNIT, OFF_LEAD]
## The kinds [GroundSprites] names a mark by.
const KIND_OWN: String = "own"
const KIND_HOVER: String = "hover"
const KIND_DIGIT: String = "digit"
const KEY_DIGIT_CELL: String = "digit_cell"
const KIND_WARP: String = "warp"
const KIND_DEPLOY: String = "deploy"
const KIND_BAND: String = "band"
const KIND_DEFEND: String = "defend"
const KIND_JAM: String = "jam"
const KIND_PANIC: String = "panic"
## Sprint 149: not a 1997 mark; drawn only when the pack has a `leader` entry and `leader_types`.
const KIND_LEADER: String = "leader"
const KINDS: Array[String] = [KIND_OWN, KIND_HOVER, KIND_DIGIT, KIND_WARP, KIND_DEPLOY, KIND_BAND, KIND_DEFEND, KIND_JAM,
	KIND_PANIC]
## The 1997 element of the first band (`mp[43]` = level 1 .. `mp[47]` = level 5, state 34 the best chance).
const BAND_ELEMENT_FIRST: int = 43
const BAND_LEVELS: int = 5
const BAND_TREATMENTS: Array[String] = ["a", "b", "c", "d"]
const MODES: Array[String] = ["cell", "yaw", "tag"]
const MODE_CELL: int = 0
const MODE_YAW: int = 1
const MODE_TAG: int = 2
## Drawn after the world's transparent things, as the 1997 marks are on top of the frame.
const PRIORITY: int = 40
## Sprint 311: the bright own-cell and deployment signs glared over the marines' red armour (Grok's blind read of _C_159/_C_160:
## marker near Y 187, armour near Y 65-80). Their pictures are toned down when the material is made, by key ([method calm_image]);
## the pack's files, the marked cells and every timing stay as they are.
##   `peak` = the luminance (0..255, Rec. 709) the `percentile` of the opaque pixels is scaled down to (`alpha_min` = the alpha, 0..255,
##   above which a pixel counts as opaque for that percentile);
##   `ceil` = no pixel is brighter than this;
##   `corner` = keep only corner brackets: what is farther than this share of the picture from both middle axes (0 = the whole
##   picture); `soft` = the width of that cut's soft edge, in the same share.
## Sprint 315 (a busy grate floor swallowed the calm sign): the sign can also be given a dark rim and a slightly heavier stroke, in
## *picture* pixels (the 512 px sign is about 7 picture px per screen px at the game camera):
##   `stroke` = how far the strokes grow outward, same colour and level; `outline` = the width of the dark rim beyond that;
##   `rim_alpha` = its opacity; `rim_dark` = its grey level (0..1). The peak luminance is untouched: the rim is dark.
## **Both are 0 (off).** Grok's blind reads did not pick the rimmed sign over the thin s311 one on the plain floors: stroke 4 + rim 10
## scored 6/5/6 against 8/7/5 for today (read as fat and dated, Z3151), stroke 1.5 + rim 8 scored 7/6/6 against 8/7/6 (the rim hardly
## darkens the ring at game size, Z3152). Left tunable; a different recipe (e.g. a soft shadow instead of a hard rim) is an open idea.
const CALM: Dictionary[String, Dictionary] = {
	"own": {"peak": 125.0, "ceil": 130.0, "corner": 0.15, "soft": 0.012, "percentile": 0.95, "alpha_min": 128,
		"stroke": 0.0, "outline": 0.0, "rim_alpha": 0.85, "rim_dark": 0.03},
	"deploy": {"peak": 125.0, "ceil": 130.0, "corner": 0.0, "soft": 0.0, "percentile": 0.95, "alpha_min": 128,
		"stroke": 0.0, "outline": 0.0, "rim_alpha": 0.85, "rim_dark": 0.03},
}
## [method _grown]: the offsets tried per radius and the radii (a quarter of the way out each).
const GROW_STEPS: int = 16
const GROW_RINGS: int = 4
const DIGITS_MAX: int = 99
## The movement digit as a small HUD chip: the chip's height as a share of the pack's digit height, the padding as a
## share of the glyph height, and the colours (dark glass, teal edge, teal-tinted glyphs).
const CHIP_SCALE: float = 0.75
const CHIP_PAD: float = 0.2
const CHIP_FILL: Color = Color(0.012, 0.060, 0.048, 0.52)
const CHIP_EDGE: Color = Color(0.30, 0.82, 0.60, 0.32)
const CHIP_TINT: Color = Color(0.48, 0.98, 0.70)

## Whether the signs replace the 1997 sprites right now (the ENHANCED preset).
var active: bool = false
## The hit band's treatment, "a", "b", "c" or "d".
var band_treatment: String = "d"
var _off: PackedStringArray = PackedStringArray()
## key -> {"image": Image, "cells": float, "mode": int, "dy": float, "gain": float}
var _entries: Dictionary[String, Dictionary] = {}
var _digit_images: Array[Image] = []
var _digit_height: float = 0.42
var _digit_gap: float = 0.03
var _digit_mode: int = MODE_YAW
var _digit_gain: float = 1.0
## Round 5: the digits' on-screen size by camera distance (`persp_k` 0 = off: the plain perspective of the deck). Size on the screen goes as
## distance^(k-1); the quad's scale is clamped to [scale_min, scale_max]. The shader does the work, from the camera's floor focus distance.
var _digit_persp_k: float = 0.0
var _digit_scale_min: float = 0.5
var _digit_scale_max: float = 2.0
var _shader: Shader = null
var _floor_shader: Shader = null
var _meshes: Dictionary[String, PlaneMesh] = {}
var _materials: Dictionary[String, ShaderMaterial] = {}
var _number_images: Dictionary[int, Image] = {}
var _number_meshes: Dictionary[int, PlaneMesh] = {}
var _number_materials: Dictionary[int, ShaderMaterial] = {}
var _dir: String = ""
## Sprint 149: the unit types that take the leader sign (deck.json `leader_types`; empty = no sign).
var _leader_types: PackedInt32Array = PackedInt32Array()
## Sprint 149: the leader sign's material while its unit is selected (made once, [method make_leader]).
var _leader_faded: ShaderMaterial = null


static func dir_from_args(args: PackedStringArray) -> String:
	var dir: String = ""
	for arg: String in args:
		if arg.begins_with(ARG):
			dir = arg.substr(ARG.length())
	return dir


static func band_from_args(args: PackedStringArray) -> String:
	var band: String = ""
	for arg: String in args:
		if arg.begins_with(BAND_ARG):
			band = arg.substr(BAND_ARG.length()).strip_edges()
	return band


## The parts `--xxi-off=` names that are this layer's.
static func parts_off(args: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for name: String in DictRead.to_strings(XxiLighting.parse_off(args)["off"]):
		if OFF_PARTS.has(name):
			out.append(name)
	return out


## The deck of `--xxi-deck=DIR`, or null: no argument, no `--hd`, or a pack that cannot be read (warned, nothing attached).
static func from_args(args: PackedStringArray, hd_dir: String) -> XxiDeck:
	var dir: String = dir_from_args(args)
	if dir.is_empty():
		return null
	if hd_dir.is_empty():
		push_warning("xxi: --xxi-deck needs --hd; ignored")
		return null
	var deck: XxiDeck = XxiDeck.new()
	var error: String = deck.open(dir)
	if not error.is_empty():
		push_warning("xxi: --xxi-deck=%s: %s; ignored" % [dir, error])
		return null
	deck.set_off(parts_off(args))
	var band: String = band_from_args(args)
	if not band.is_empty():
		if BAND_TREATMENTS.has(band):
			deck.band_treatment = band
		else:
			push_warning("xxi: --xxi-deck-band=%s is not one of a, b, c, d; keeping %s" % [band, deck.band_treatment])
	print("xxi: --xxi-deck: the floor marks of the battle interface as deck signs from %s (band %s)" % [
		dir, deck.band_treatment])
	return deck


## Read the pack: "" when it is taken, else why not. A sign missing from it leaves that mark the 1997 sprite.
func open(dir: String) -> String:
	_dir = dir
	var text: String = FileAccess.get_file_as_string(dir.path_join("deck.json"))
	if text.is_empty():
		return "no deck.json"
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return "deck.json is not an object"
	var doc: Dictionary = parsed
	if _str(doc.get("schema", ""), "") != SCHEMA:
		return "deck.json schema is not %s" % SCHEMA
	_entries.clear()
	_meshes.clear()
	_materials.clear()
	_number_images.clear()
	_number_meshes.clear()
	_number_materials.clear()
	var entries: Dictionary = _dict(doc.get("entries", {}))
	for key: Variant in entries:
		var name: String = _str(key, "")
		var row: Dictionary = _dict(entries[key])
		var spec: Dictionary = _sign(dir, row)
		if spec.is_empty():
			push_warning("xxi: --xxi-deck: %s in %s is unusable; that mark stays the 1997 sprite" % [name, dir])
			continue
		_entries[name] = spec
	_leader_types = PackedInt32Array()
	_leader_faded = null
	for t: Variant in _array(doc.get("leader_types", [])):
		if t is int or t is float:
			_leader_types.append(roundi(_num(t, -1.0)))
	var digits: Dictionary = _dict(doc.get("digits", {}))
	_digit_images.clear()
	for file: Variant in _array(digits.get("files", [])):
		var image: Image = _load(dir.path_join(_str(file, "")))
		if image == null:
			_digit_images.clear()
			break
		_digit_images.append(image)
	if _digit_images.size() != 10 and not _digit_images.is_empty():
		_digit_images.clear()
	for glyph: Image in _digit_images:
		if glyph.get_height() != _digit_images[0].get_height():
			_digit_images.clear()
			break
	if _digit_images.is_empty():
		push_warning("xxi: --xxi-deck: %s holds no usable digit set (ten PNGs of one height); the movement digits stay the 1997 sprites" % dir)
	_digit_height = maxf(0.05, _num(digits.get("height_cells", 0.42), 0.42))
	_digit_gap = maxf(0.0, _num(digits.get("gap_cells", 0.03), 0.03))
	_digit_gain = _num(digits.get("gain", 1.0), 1.0)
	_digit_persp_k = clampf(_num(digits.get("persp_k", 0.0), 0.0), 0.0, 1.0)
	_digit_scale_min = clampf(_num(digits.get("scale_min", 0.5), 0.5), 0.1, 1.0)
	_digit_scale_max = clampf(_num(digits.get("scale_max", 2.0), 2.0), 1.0, 4.0)
	_digit_mode = MODES.find(_str(digits.get("mode", "yaw"), "yaw"))
	if _digit_mode < 0:
		_digit_mode = MODE_YAW
	if _entries.is_empty() and _digit_images.is_empty():
		return "the pack holds no usable sign"
	_shader = load(SHADER) as Shader
	if _shader == null:
		return "%s cannot be loaded" % SHADER
	_floor_shader = load(SHADER_FLOOR) as Shader
	return ""


func _sign(dir: String, row: Dictionary) -> Dictionary:
	var image: Image = _load(dir.path_join(_str(row.get("file", ""), "")))
	var cells: float = _num(row.get("cells", 0.0), 0.0)
	var mode: int = MODES.find(_str(row.get("mode", "cell"), ""))
	if image == null or cells <= 0.0 or mode < 0:
		return {}
	# Round 7: join_u / join_v = the picture point (fractions of the image, v down) that sits on the target frame's near corner (yaw mode with edge_cells > 0).
	var join_u: float = _num(row.get("join_u", -1.0), -1.0)
	var join_v: float = _num(row.get("join_v", -1.0), -1.0)
	var has_join: bool = join_u >= 0.0 and join_u <= 1.0 and join_v >= 0.0 and join_v <= 1.0
	return {"image": image, "cells": cells, "mode": mode, "dy": _num(row.get("dy", 0.0), 0.0),
		"gain": _num(row.get("gain", 1.0), 1.0), "edge": clampf(_num(row.get("edge_cells", 0.0), 0.0), 0.0, 2.0),
		"far_fade": clampf(_num(row.get("far_fade", 1.0), 1.0), 0.0, 1.0),
		"join": Vector2(join_u, join_v) if has_join else Vector2(-1.0, -1.0),
		# Sprint 149: a slow shader pulse (amplitude 0..0.5, period seconds; 0 = none, every other sign) and the
		# sign's visual offset in the unit body's own frame (metres, x right, z forward; presentation only, the cell is unchanged).
		"pulse": clampf(_num(row.get("pulse", 0.0), 0.0), 0.0, 0.5), "pulse_s": clampf(_num(row.get("pulse_s", 2.5), 2.5), 0.5, 10.0),
		"foot": _foot(row.get("foot", [])),
		# Sprint 149 (owner 12-03): the sign's alpha while its unit is the selected one (the green own frame on the same cell);
		# 1 = no fade (every other sign).
		"sel_fade": clampf(_num(row.get("sel_fade", 1.0), 1.0), 0.0, 1.0)}


## Sprint 149: deck.json `foot` = [x, z] metres, clamped to half a field; anything else = no offset.
static func _foot(value: Variant) -> Vector2:
	if not (value is Array):
		return Vector2.ZERO
	var pair: Array = value
	if pair.size() != 2:
		return Vector2.ZERO
	var half: float = WorldSpace.FIELD_METRES * 0.5
	return Vector2(clampf(_num(pair[0], 0.0), -half, half), clampf(_num(pair[1], 0.0), -half, half))


## Sprint 149: the leader sign's offset in the body's frame (x right, z forward, metres), or zero.
func leader_foot() -> Vector2:
	if not _entries.has(KIND_LEADER):
		return Vector2.ZERO
	var spec: Dictionary = _entries[KIND_LEADER]
	return spec.get("foot", Vector2.ZERO)


## Typed reads of the untrusted deck.json: a value of the wrong type is the fallback, never a script error.
static func _str(value: Variant, fallback: String) -> String:
	return value if value is String else fallback


static func _num(value: Variant, fallback: float) -> float:
	if value is float:
		var f: float = value
		return f
	if value is int:
		var i: int = value
		return float(i)
	return fallback


static func _dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		var d: Dictionary = value
		return d
	return {}


static func _array(value: Variant) -> Array:
	if value is Array:
		var a: Array = value
		return a
	return []


static func _load(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	image.convert(Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	return image


func set_active(on: bool) -> void:
	active = on


func set_off(off: PackedStringArray) -> void:
	_off = off


## The `--xxi-off=` part a kind belongs to.
static func part_of(kind: String) -> String:
	match kind:
		KIND_OWN:
			return OFF_OWN
		KIND_HOVER:
			return OFF_HOVER
		KIND_DIGIT, KIND_WARP, KIND_DEPLOY:
			return OFF_CELL
		KIND_BAND:
			return OFF_BAND
		KIND_DEFEND, KIND_JAM, KIND_PANIC:
			return OFF_UNIT
		KIND_LEADER:
			return OFF_LEAD
	return ""


## The kind a cell state draws as, or "" for a state the deck does not redraw (`GroundSprites.cell_states`' own list:
## 10 digit, 30..34 band, 50 own cell, 60 warp, 70..73 deployment).
static func kind_for_state(state: int) -> String:
	if state == HudTables.STATE_REACHABLE:
		return KIND_DIGIT
	if state >= HudTables.STATE_BAND_FIRST and state < HudTables.STATE_BAND_FIRST + BAND_LEVELS:
		return KIND_BAND
	if state == HudTables.STATE_OWN_CELL:
		return KIND_OWN
	if state == HudTables.STATE_WARP:
		return KIND_WARP
	if state >= HudTables.STATE_DEPLOY_FIRST and state <= HudTables.STATE_DEPLOY_LAST:
		return KIND_DEPLOY
	return ""


## The band's level 1..5 for its 1997 element (43..47), 0 for any other.
static func band_level(element: int) -> int:
	var level: int = element - BAND_ELEMENT_FIRST + 1
	return level if level >= 1 and level <= BAND_LEVELS else 0


## The pack key a kind and its 1997 element draw (empty for none): the band's key carries the treatment and the level.
func key_for(kind: String, element: int) -> String:
	if kind == KIND_BAND:
		var level: int = band_level(element)
		return "band_%s_%d" % [band_treatment, level] if level > 0 else ""
	if kind == KIND_DIGIT:
		return ""
	return kind


## Whether this deck would draw *kind* (with its *element*) now: on, the part not off, the sign in the pack.
func covers(kind: String, element: int = 0) -> bool:
	if not active or part_of(kind).is_empty() or _off.has(part_of(kind)):
		return false
	if kind == KIND_DIGIT:
		return not _digit_images.is_empty()
	return _entries.has(key_for(kind, element))


## Sprint 149: whether a unit of *type_id* takes the leader sign now.
func leads(type_id: int) -> bool:
	return _leader_types.has(type_id) and covers(KIND_LEADER)


## Sprint 149: the leader sign's decal, or null (see [method make_decal]); *selected* = its unit is the selected one (the green own
## frame on the same cell): the sign then fades to the pack's `sel_fade` (one shared material, the alpha only).
func make_leader(selected: bool) -> MeshInstance3D:
	var node: MeshInstance3D = make_decal(KIND_LEADER, 0)
	if node == null or not selected:
		return node
	var fade: float = DictRead.as_float(_entries[KIND_LEADER].get("sel_fade", 1.0))
	if fade >= 1.0:
		return node
	if _leader_faded == null:
		_leader_faded = (node.material_override as ShaderMaterial).duplicate() as ShaderMaterial
		_leader_faded.set_shader_parameter("alpha_mul", fade)
	node.material_override = _leader_faded
	return node


## One decal for a 1997 mark of *kind* (*element* = the 1997 sprite's element: the movement points left for a digit, 43..47
## for a band), or null when the deck does not cover it. Centred on the node's origin, the cell's floor point.
func make_decal(kind: String, element: int) -> MeshInstance3D:
	if not covers(kind, element):
		return null
	var node: MeshInstance3D = MeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == KIND_DIGIT:
		var number: int = clampi(element, 0, DIGITS_MAX)
		node.name = "Deck_digit"
		node.mesh = _number_mesh(number)
		node.material_override = _number_material(number)
		# The cell's own footprint under the digit (optional pack entry): faint corner ticks, the same cell the 1997 digit marks.
		if _entries.has(KEY_DIGIT_CELL):
			var spec_cell: Dictionary = _entries[KEY_DIGIT_CELL]
			var foot: MeshInstance3D = MeshInstance3D.new()
			foot.name = "Deck_" + KEY_DIGIT_CELL
			foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			foot.mesh = _sign_mesh(KEY_DIGIT_CELL, spec_cell)
			foot.material_override = _sign_material(KEY_DIGIT_CELL, spec_cell)
			node.add_child(foot)
		return node
	var key: String = key_for(kind, element)
	var spec: Dictionary = _entries[key]
	node.name = "Deck_" + key
	node.mesh = _sign_mesh(key, spec)
	node.material_override = _sign_material(key, spec)
	if DictRead.as_int(spec["mode"]) == MODE_CELL:
		node.position = Vector3(0.0, 0.0, -DictRead.as_float(spec["dy"]) * WorldSpace.FIELD_METRES)
	return node


func _sign_mesh(key: String, spec: Dictionary) -> PlaneMesh:
	if _meshes.has(key):
		return _meshes[key]
	var image: Image = spec["image"]
	var width: float = DictRead.as_float(spec["cells"]) * WorldSpace.FIELD_METRES
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = Vector2(width, width * float(image.get_height()) / float(image.get_width()))
	_meshes[key] = mesh
	return mesh


func _sign_material(key: String, spec: Dictionary) -> ShaderMaterial:
	if _materials.has(key):
		return _materials[key]
	var image: Image = spec["image"]
	var mesh: PlaneMesh = _sign_mesh(key, spec)
	var picture: Image = calm_image(image, CALM[key]) if CALM.has(key) else image
	var material: ShaderMaterial = _material(ImageTexture.create_from_image(picture), DictRead.as_int(spec["mode"]),
		DictRead.as_float(spec["gain"]), DictRead.as_float(spec["dy"]), mesh.size.y)
	# Round 5 (yaw mode): dy is measured from the target frame's near edge (half a cell frame = edge_cells), not from the cell's centre.
	material.set_shader_parameter("edge_m", DictRead.as_float(spec["edge"]) * WorldSpace.FIELD_METRES)
	material.set_shader_parameter("far_fade", DictRead.as_float(spec["far_fade"]))
	# Sprint 149: the pulse (time-based in the shader only; nothing in the game reads it).
	material.set_shader_parameter("pulse_amp", DictRead.as_float(spec["pulse"]))
	material.set_shader_parameter("pulse_s", DictRead.as_float(spec["pulse_s"]))
	# Round 7: the picture's join point sits on the near corner of the target frame (yaw mode, edge_cells > 0); the join point in mesh metres (x right, z towards the camera).
	var join: Vector2 = spec["join"]
	var joined: bool = join.x >= 0.0 and DictRead.as_int(spec["mode"]) == MODE_YAW and DictRead.as_float(spec["edge"]) > 0.0
	material.set_shader_parameter("join_on", 1.0 if joined else 0.0)
	if joined:
		material.set_shader_parameter("join_m", Vector2((join.x - 0.5) * mesh.size.x, (join.y - 0.5) * mesh.size.y))
	_materials[key] = material
	return material


## A toned-down copy of the RGBA8 *image* after *look* ([constant CALM]); *image* itself is not written. A picture already
## under `peak` keeps its colours. Dark pixels (the sign's own outline) only scale with the rest, so the outline stays. Then the
## strokes grow by `stroke` and get a dark rim of `outline` (both may be 0), so the sign reads by shape on a busy floor.
static func calm_image(image: Image, look: Dictionary) -> Image:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var data: PackedByteArray = image.get_data().slice(0, width * height * 4)
	var alpha_min: int = DictRead.as_int(look["alpha_min"])
	var histogram: PackedInt32Array = PackedInt32Array()
	histogram.resize(256)
	var opaque: int = 0
	for i: int in range(0, data.size(), 4):
		if data[i + 3] > alpha_min:
			histogram[roundi(0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2])] += 1
			opaque += 1
	var high: int = 0
	var seen: int = 0
	while high < 255 and seen + histogram[high] < ceili(DictRead.as_float(look["percentile"]) * opaque):
		seen += histogram[high]
		high += 1
	var scale: float = minf(1.0, DictRead.as_float(look["peak"]) / maxf(1.0, float(high)))
	var limit: float = DictRead.as_float(look["ceil"])
	var corner: float = DictRead.as_float(look["corner"])
	var soft: float = maxf(0.0001, DictRead.as_float(look["soft"]))
	var stroke: float = DictRead.as_float(look["stroke"])
	var outline: float = DictRead.as_float(look["outline"])
	var rim: PackedByteArray = PackedByteArray()
	if outline > 0.0:
		rim.resize(data.size())
	var rim_grey: int = roundi(255.0 * DictRead.as_float(look["rim_dark"]))
	var rim_alpha: float = DictRead.as_float(look["rim_alpha"])
	for y: int in height:
		var from_v: float = absf((float(y) + 0.5) / float(height) - 0.5)
		for x: int in width:
			var i: int = (y * width + x) * 4
			if data[i + 3] == 0:
				continue
			var luma: float = 0.2126 * data[i] + 0.7152 * data[i + 1] + 0.0722 * data[i + 2]
			var gain: float = scale if luma * scale <= limit else limit / luma
			for c: int in 3:
				data[i + c] = int(data[i + c] * gain)
			if corner > 0.0:
				var from_u: float = absf((float(x) + 0.5) / float(width) - 0.5)
				data[i + 3] = int(data[i + 3] * smoothstep(corner - soft, corner + soft, minf(from_u, from_v)))
			if outline > 0.0:
				rim[i] = rim_grey
				rim[i + 1] = rim_grey
				rim[i + 2] = rim_grey
				rim[i + 3] = int(data[i + 3] * rim_alpha)
	var out: Image = Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)
	if stroke > 0.0 or outline > 0.0:
		var grown: Image = _grown(out, stroke) if stroke > 0.0 else out
		var rimmed: Image = grown
		if outline > 0.0:
			rimmed = _grown(Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, rim), stroke + outline)
			rimmed.blend_rect(grown, Rect2i(0, 0, width, height), Vector2i.ZERO)
		# The sign's own opaque pixels, and the grown stroke's, are written back as they are: the rim and the repeated
		# copies never thicken or darken a part of the picture that already counts as opaque.
		var stroked: PackedByteArray = grown.get_data()
		var final: PackedByteArray = rimmed.get_data()
		for i: int in range(0, data.size(), 4):
			if data[i + 3] > alpha_min:
				for c: int in 4:
					final[i + c] = data[i + c]
			elif stroked[i + 3] > alpha_min:
				for c: int in 4:
					final[i + c] = stroked[i + c]
		out = Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, final)
	out.generate_mipmaps()
	return out


## *image* with every opaque part repeated at offsets up to *radius* pixels away (rings a quarter of the way out each), laid
## under the original: the strokes grow outward by about *radius*. RGBA8 without mipmaps in, the same out.
static func _grown(image: Image, radius: float) -> Image:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var out: Image = Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, image.get_data())
	var whole: Rect2i = Rect2i(0, 0, width, height)
	var seen: Dictionary[Vector2i, bool] = {}
	for ring: int in GROW_RINGS:
		var reach: float = radius * float(GROW_RINGS - ring) / float(GROW_RINGS)
		for step: int in GROW_STEPS:
			var angle: float = TAU * (float(step) + 0.5 * float(ring % 2)) / float(GROW_STEPS)
			var at: Vector2i = Vector2i(roundi(cos(angle) * reach), roundi(sin(angle) * reach))
			if at != Vector2i.ZERO and not seen.has(at):
				seen[at] = true
				out.blend_rect(image, whole, at)
	out.blend_rect(image, whole, Vector2i.ZERO)
	return out


## The digits 0-9 of the pack side by side, composed once per number.
func _number_image(number: int) -> Image:
	if _number_images.has(number):
		return _number_images[number]
	var text: String = str(number)
	var glyph: Image = _digit_images[0]
	var gap: int = roundi(_digit_gap / _digit_height * float(glyph.get_height()))
	var width: int = gap * (text.length() - 1)
	for i: int in text.length():
		width += _digit_images[text.unicode_at(i) - 48].get_width()
	var out: Image = Image.create(width, glyph.get_height(), false, Image.FORMAT_RGBA8)
	var x: int = 0
	for i: int in text.length():
		var one: Image = _digit_images[text.unicode_at(i) - 48]
		out.blit_rect(one, Rect2i(0, 0, one.get_width(), one.get_height()), Vector2i(x, 0))
		x += one.get_width() + gap
	out = _chip(out)
	out.generate_mipmaps()
	_number_images[number] = out
	return out


## *glyphs* tinted teal on a dark chip with a teal edge and cut corners.
static func _chip(glyphs: Image) -> Image:
	var pad: int = maxi(1, roundi(CHIP_PAD * float(glyphs.get_height())))
	var width: int = glyphs.get_width() + 2 * pad
	var height: int = glyphs.get_height() + 2 * pad
	var edge: int = maxi(1, pad / 3)
	var cut: int = pad
	var out: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	for y: int in height:
		for x: int in width:
			var dx: int = mini(x, width - 1 - x)
			var dy: int = mini(y, height - 1 - y)
			if dx + dy < cut:
				continue
			out.set_pixel(x, y, CHIP_EDGE if dx < edge or dy < edge or dx + dy < cut + edge else CHIP_FILL)
	var tinted: Image = glyphs.duplicate() as Image
	for y: int in tinted.get_height():
		for x: int in tinted.get_width():
			tinted.set_pixel(x, y, tinted.get_pixel(x, y) * CHIP_TINT)
	out.blend_rect(tinted, Rect2i(Vector2i.ZERO, tinted.get_size()), Vector2i(pad, pad))
	return out


func _number_mesh(number: int) -> PlaneMesh:
	if _number_meshes.has(number):
		return _number_meshes[number]
	var image: Image = _number_image(number)
	var height: float = _digit_height * CHIP_SCALE * WorldSpace.FIELD_METRES
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = Vector2(height * float(image.get_width()) / float(image.get_height()), height)
	_number_meshes[number] = mesh
	return mesh


func _number_material(number: int) -> ShaderMaterial:
	if _number_materials.has(number):
		return _number_materials[number]
	var mesh: PlaneMesh = _number_mesh(number)
	var material: ShaderMaterial = _material(ImageTexture.create_from_image(_number_image(number)), _digit_mode,
		_digit_gain, 0.0, mesh.size.y)
	material.set_shader_parameter("persp_k", _digit_persp_k)
	material.set_shader_parameter("scale_min", _digit_scale_min)
	material.set_shader_parameter("scale_max", _digit_scale_max)
	_number_materials[number] = material
	return material


## The near corner of a cell-aligned square frame of half-side *edge* as the shader finds it (round 7): the corner with the largest extent along *back*
## (the camera's floor-down axis, a unit vector in the floor plane). Returns (lateral offset along *right*, extent along *back*), in the frame's units.
## A mirror of the shader's join, for the tests; the extent equals edge * (|back.x| + |back.z|), the shift of round 5.
static func corner_join(back: Vector3, right: Vector3, edge: float) -> Vector2:
	var corner: Vector2 = Vector2(1.0 if back.x >= 0.0 else -1.0, 1.0 if back.z >= 0.0 else -1.0) * edge
	return Vector2(corner.x * right.x + corner.y * right.z, corner.x * back.x + corner.y * back.z)


## The camera's distance to the floor point at the screen centre, as the digit shader takes it (*floor_y* = the cell's floor height), or 0 when the
## camera is level or not above the floor (then the digit keeps its plain size). A mirror of the shader, for the tests.
static func persp_focus(cam: Transform3D, floor_y: float) -> float:
	var forward: Vector3 = -cam.basis.z
	var height: float = cam.origin.y - floor_y
	if forward.y >= -0.05 or height <= 0.0:
		return 0.0
	return height / -forward.y


## The scale the digit shader gives a digit at view depth *depth* (a mirror of the shader's formula, for the tests and the pack's author):
## the on-screen size is scale / depth, so with 0 < *k* < 1 the near/far size ratio is the depth ratio ^ (1 - k), within [*lo*, *hi*].
static func persp_scale(depth: float, focus: float, k: float, lo: float, hi: float) -> float:
	if k <= 0.0 or focus <= 0.0:
		return 1.0
	return clampf(pow(maxf(depth, 0.001) / focus, k), lo, hi)


func _material(texture: Texture2D, mode: int, gain: float, dy_cells: float, height_m: float) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = _floor_shader if (mode != MODE_TAG and _floor_shader != null) else _shader
	if mode != MODE_TAG and _floor_shader != null:
		# The floor twin rebuilds a world point from the depth texture, which is 0..1 on the Compatibility renderer.
		var compat: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
		material.set_shader_parameter("compat_depth", 1.0 if compat else 0.0)
	material.render_priority = PRIORITY
	material.set_shader_parameter("tex", texture)
	material.set_shader_parameter("mode", mode)
	material.set_shader_parameter("gain", gain)
	# Yaw: the shift towards the camera along the floor; tag: the bottom edge's height above the floor point.
	material.set_shader_parameter("dy_m", dy_cells * WorldSpace.FIELD_METRES)
	material.set_shader_parameter("half_h", height_m * 0.5)
	return material
