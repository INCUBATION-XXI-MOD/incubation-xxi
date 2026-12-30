class_name XxiTone
extends RefCounted

## Phase 4b (look part `tone`, `--xxi-tone=<name>` with `--xxi-light`, off by default): the XXI picture under ONE named
## tone curve instead of "Linear tonemapper + the unit shader's real_knee / real_ceiling shoulder + the pack's per-mission
## exposure / ACES overrides". With the switch the curve alone owns the highlights:
##  * every mission's Environment gets the table's mode, exposure and white ([method apply]);
##  * the scenery pack's `exposure` and `tonemap_*` env_set keys are ignored ([XxiScenery.tone_locked]);
##  * the unit shader's real_knee / real_ceiling shoulder is put out of reach ([method unit_overrides]), so a pixel
##    is compressed once, by the curve, not twice.
## Presentation only (the Environment and shader parameters of the XXI look; nothing reaches a save, the hash or the
## RNG). Without the switch nothing here runs and the picture is the one before it. The curves' numbers were fitted on
## the reference frames of the live look (qa/audit_recovery/NOTES_TONE.md).

const ARG: String = "--xxi-tone="

## What [method apply] puts back when the look goes off: the Environment's own defaults (Linear, exposure 1, white 1).
const OFF_CURVE: String = "off"

## The named curves: `mode` is Environment.ToneMapper (Compatibility applies Linear, Filmic, ACES and AgX with glow on:
## qa/audit_recovery/proof_tone/probe.txt), `exposure`, `white` (Filmic and ACES read it; AgX ignores it) and, for AgX,
## `contrast` (Godot's own default is 1.25). "agx": fitted on the opening frames of eight missions of the live look
## (proof_tone/calibration.txt): AgX holds the highlights without the red channel clipping first, the contrast brings the
## midtones back to where the pack's ACES (white 4, exposure 0.84-0.9) had them. The fills and the toe: round R7 of
## proof_tone/fill/calibration.txt, taken by the owner on 2026-12-15 (known shortfall: the shadows of a _C_178 fight).
const CURVES: Dictionary[String, Dictionary] = {
	"agx": {"mode": 4, "exposure": 0.95, "white": 1.0, "contrast": 1.55, "fill": 0.08, "flat": 0.09, "toe": 0.06, "toe_k": 0.05},
}

## The global shader parameter the fill rides on ([method fill_of]): linear radiance every lit surface adds once.
const FILL_GLOBAL: StringName = &"xxi_tone_fill"
## The same for the pack's unshaded surfaces ([method flat_of]), whose colour was baked against the Linear curve's own toe.
const FLAT_GLOBAL: StringName = &"xxi_tone_fill_flat"
## The toe lift on the same surfaces: a vec2 (amount, width) -- `amount * exp(-L / width)` is added to the unshaded colour, L its
## linear luminance, so only the deepest shadows of the pack's baked light are lifted out of the curve's toe ([method toe_of]).
const TOE_GLOBAL: StringName = &"xxi_tone_toe"

## What the Environment has without a look: Linear, exposure 1, white 1, and AgX's own default contrast.
const OFF_ROW: Dictionary = {"mode": 0, "exposure": 1.0, "white": 1.0, "contrast": 1.25}

## The unit shader's shoulder (xxi_unit_lamps.gdshader real_knee / real_ceiling), put out of reach: a pixel's brightest
## channel of albedo x light is far below the knee, so real_shoulder() returns it unchanged.
const SHADER_KNEE: float = 1000.0
const SHADER_CEILING: float = 1001.0
## The real lights' gain on a body (xxi_unit_lamps.gdshader real_gain 1.5 and, on a painted body, paint_real_scale 1.333): they
## were turned up to carry past the old shoulder under the Linear tonemapper. With the curve owning the highlights they are
## the lights as set, gain 1 (project rule: no real_gain above 1 to make up for a tonemapper).
const SHADER_REAL_GAIN: float = 1.0
const SHADER_REAL_SCALE: float = 1.0


## The curve names, sorted, for the refusal message and the tests.
static func names() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(CURVES.keys())
	out.sort()
	return out


## What `args` ask for: `{"name": the curve ("" without the switch or with a refused name), "unknown": the refused name
## ("" when none), "refused": true when the switch is there with a name that is not in [constant CURVES] -- an empty value
## included}`. The last `--xxi-tone=` wins.
static func parse(args: PackedStringArray) -> Dictionary:
	var asked: String = ""
	var seen: bool = false
	for arg: String in args:
		if arg.begins_with(ARG):
			asked = arg.trim_prefix(ARG).strip_edges()
			seen = true
	if not seen:
		return {"name": "", "unknown": "", "refused": false}
	if not CURVES.has(asked):
		return {"name": "", "unknown": asked, "refused": true}
	return {"name": asked, "unknown": "", "refused": false}


## The curve `args` ask for ("" without the switch). A name that is not in [constant CURVES], an empty one too, is refused
## by name and the part left out ("" and one error line).
static func name_from_args(args: PackedStringArray) -> String:
	var parsed: Dictionary = parse(args)
	if DictRead.as_bool(parsed["refused"]):
		var unknown: String = parsed["unknown"]
		push_error("xxi: %s%s is not a tone curve (%s); the part is left out" % [ARG, unknown, ", ".join(names())])
	return parsed["name"]


## Put curve `curve` on `env` (mode, exposure, white, AgX contrast); [constant OFF_CURVE] puts the Environment's own
## defaults back. An empty or unknown `curve` changes nothing.
static func apply(env: Environment, curve: String) -> void:
	if env == null:
		return
	var row: Dictionary = OFF_ROW
	if curve != OFF_CURVE:
		if not CURVES.has(curve):
			return
		row = CURVES[curve]
	var mode: int = row["mode"]
	var exposure: float = row["exposure"]
	var white: float = row["white"]
	var contrast: float = row["contrast"]
	env.tonemap_mode = mode as Environment.ToneMapper
	env.tonemap_exposure = exposure
	env.tonemap_white = white
	env.tonemap_agx_contrast = contrast


## The unit shader's parameters that make its own shoulder inert, for [method XxiUnits._twin].
static func unit_overrides() -> Dictionary[StringName, float]:
	return {&"real_knee": SHADER_KNEE, &"real_ceiling": SHADER_CEILING, &"real_gain": SHADER_REAL_GAIN,
		&"paint_real_scale": SHADER_REAL_SCALE}


## The fill [constant FILL_GLOBAL] carries for `curve`: the row's `fill`, 0 for [constant OFF_CURVE] and for a name that is not
## in the table (nothing is added, the picture is the one before the part).
static func fill_of(curve: String) -> float:
	if curve == OFF_CURVE or not CURVES.has(curve):
		return 0.0
	return DictRead.as_float(CURVES[curve]["fill"])


## The fill [constant FLAT_GLOBAL] carries for `curve` (see [method fill_of]).
static func flat_of(curve: String) -> float:
	if curve == OFF_CURVE or not CURVES.has(curve):
		return 0.0
	return DictRead.as_float(CURVES[curve]["flat"])


## The toe lift [constant TOE_GLOBAL] carries for `curve`: (amount, width); (0, 1) when nothing is added.
static func toe_of(curve: String) -> Vector2:
	if curve == OFF_CURVE or not CURVES.has(curve):
		return Vector2(0.0, 1.0)
	var row: Dictionary = CURVES[curve]
	return Vector2(DictRead.as_float(row["toe"]), maxf(DictRead.as_float(row["toe_k"]), 1e-4))



## The scenery pack's own surface shaders (unshaded baked-light ground, deck and wall shaders, lit deck shaders) never see
## scene.gdshaderinc, so the fill reaches them as one source edit made when the pack is loaded ([method patch_pack_shader]):
## the global [constant FILL_GLOBAL] declared and added once at the end of `fragment()` -- to ALBEDO in an unshaded shader,
## which is its colour, to EMISSION in a lit one. Left alone: anything that is not a spatial shader (canvas passes), any
## blend but the plain mix ([method _additive]: rays, halos, beams) and a shader that reads the screen.
const PACK_DECLARE: String = "global uniform float xxi_tone_fill;"
const PACK_DECLARE_FLAT: String = "global uniform float xxi_tone_fill_flat;\nglobal uniform vec2 xxi_tone_toe;"
const PACK_FLAT_ADD: String = "\tALBEDO += vec3(xxi_tone_fill_flat + xxi_tone_toe.x * exp(-dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722)) / xxi_tone_toe.y));\n"
const PACK_FRAGMENT: String = "void fragment()"


## Whether render modes `modes` blend by anything but the plain mix (`blend_add`, `blend_sub`, `blend_mul`, premultiplied): such
## a pass adds light or darkens by itself, and a fill added in it would be counted again. A plain mix (`blend_mix`, the default)
## keeps the fill whole: the surface under it holds the fill already, so (colour + fill) x alpha + under x (1 - alpha) is the
## fill once.
static func _additive(modes: String) -> bool:
	return modes.contains("blend_add") or modes.contains("blend_sub") or modes.contains("blend_mul") \
		or modes.contains("blend_premul_alpha")


## `code` with the fill added (see above), or `code` as it is where the rule leaves it alone. A shader that should take the edit
## and cannot (no closing brace of `fragment()`) is refused by name: an error line naming `name`, the code returned as it is.
static func patch_pack_shader(code: String, name: String) -> String:
	if not code.contains("shader_type spatial;") or code.contains(PACK_DECLARE) or code.contains(PACK_DECLARE_FLAT):
		return code
	var render: RegEx = RegEx.create_from_string("render_mode\\s+([^;]*);")
	var mode: RegExMatch = render.search(code)
	var modes: String = mode.get_string(1) if mode != null else ""
	if _additive(modes) or code.contains("hint_screen_texture"):
		return code
	var start: int = code.find(PACK_FRAGMENT)
	if start < 0:
		return code
	var close: int = _closing_brace(code, code.find("{", start))
	if close < 0:
		push_error("xxi: %s: no closing brace of fragment(); the tone fill is left out of this shader" % name)
		return code
	var flat: bool = modes.contains("unshaded")
	var edited: String = code.substr(0, close) + (PACK_FLAT_ADD if flat else "\tEMISSION += vec3(xxi_tone_fill);\n") \
		+ code.substr(close)
	var head: int = edited.find("shader_type spatial;") + "shader_type spatial;".length()
	return edited.substr(0, head) + "\n" + (PACK_DECLARE_FLAT if flat else PACK_DECLARE) + edited.substr(head)


## The index of the `}` that closes the `{` at `open` (-1: none, or `open` is not a brace). Comments are skipped.
static func _closing_brace(code: String, open: int) -> int:
	if open < 0 or code[open] != "{":
		return -1
	var depth: int = 0
	var i: int = open
	var n: int = code.length()
	while i < n:
		var c: String = code[i]
		if c == "/" and i + 1 < n and code[i + 1] == "/":
			var eol: int = code.find("\n", i)
			if eol < 0:
				return -1
			i = eol
		elif c == "/" and i + 1 < n and code[i + 1] == "*":
			var end: int = code.find("*/", i + 2)
			if end < 0:
				return -1
			i = end + 1
		elif c == "{":
			depth += 1
		elif c == "}":
			depth -= 1
			if depth == 0:
				return i
		i += 1
	return -1
