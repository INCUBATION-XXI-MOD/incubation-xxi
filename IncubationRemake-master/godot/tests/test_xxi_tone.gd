extends TestSuite

## Oracle boundary: specification-only. Phase 4b's `--xxi-tone=<name>` ([XxiTone]): one named tone curve instead of "Linear +
## the unit shader's shoulder + the pack's per-mission exposure". What is checked is the contract that lets the part ride dark:
## * **The flag.** Without it the name is "" and nothing is touched; a known name is read (the last one wins); an unknown name
##   is refused by name ("" back), never a silent fallback to another curve.
## * **The Environment.** [method XxiTone.apply] puts the table's mode, exposure and white (and AgX's contrast and white) on it;
##   the off curve puts back Linear, exposure 1, white 1 (the Environment's own defaults); an empty or unknown name touches nothing.
## * **The pack's override.** A scenery with `tone_locked` leaves the Environment's exposure and `tonemap_*` keys as the curve
##   set them while its other keys (ambient) still apply; without the lock it sets them as before.
## * **The unit shader.** The overrides put real_knee / real_ceiling far above 1 (a pixel's brightest channel never reaches them)
##   and the real lights' gain back to 1; [method XxiUnits._twin] hands them to the lamps shader's material only under a curve.
## * **The fill.** The curve's `fill` is published as the global `xxi_tone_fill` while the look is on and 0 when it is off or has no
##   curve; the pack's surface shaders take it through one source edit ([method XxiTone.patch_pack_shader]) that leaves blends,
##   canvas passes and screen readers alone.
## * **The look going on and off.** [method XxiLighting.set_active] puts the curve on the Environment and the Linear defaults back
##   (AgX contrast included), and a pre-draw pass cut short by the look going off ends (cover and camera given back).

const SceneryScript: GDScript = preload("res://game/xxi_scenery.gd")


func _env_with(tone_locked: bool, spec: Dictionary) -> Environment:
	var root: Node3D = Node3D.new()
	var holder: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	holder.environment = env
	root.add_child(holder)
	var scenery: Node3D = SceneryScript.new()
	scenery.set("_scene_root", root)
	scenery.set("tone_locked", tone_locked)
	scenery.call("_env", spec)
	scenery.free()
	root.free()
	return env


func run(h: TestHarness) -> void:
	h.begin("xxi_tone", TestHarness.ORACLE_SPEC)
	# The flag.
	h.equal("flag.none", XxiTone.parse(PackedStringArray(["--xxi-light"]))["name"], "")
	h.equal("flag.known", XxiTone.parse(PackedStringArray(["--xxi-tone=agx"]))["name"], "agx")
	h.equal("flag.last_wins", XxiTone.parse(PackedStringArray(["--xxi-tone=nope", "--xxi-tone=agx"]))["name"], "agx")
	var bad: Dictionary = XxiTone.parse(PackedStringArray(["--xxi-tone=reinhardish"]))
	h.equal("flag.unknown_refused", bad["name"], "")
	h.equal("flag.unknown_named", bad["unknown"], "reinhardish")
	h.equal("flag.off_is_not_a_name", XxiTone.parse(PackedStringArray(["--xxi-tone=off"]))["name"], "")
	# Audit R1 finding 6: an empty value is refused by name like any unknown curve, not silently ignored.
	var empty: Dictionary = XxiTone.parse(PackedStringArray(["--xxi-tone="]))
	h.equal("flag.empty_refused_name", empty["name"], "")
	h.check("flag.empty_is_refused", DictRead.as_bool(empty["refused"]), "an empty value is a refusal")
	h.check("flag.blank_is_refused", DictRead.as_bool(XxiTone.parse(PackedStringArray(["--xxi-tone=  "]))["refused"]), "blank")
	h.check("flag.unknown_is_refused", DictRead.as_bool(bad["refused"]), "unknown name refused")
	h.check("flag.known_not_refused", not DictRead.as_bool(XxiTone.parse(PackedStringArray(["--xxi-tone=agx"]))["refused"]))
	h.check("flag.absent_not_refused", not DictRead.as_bool(XxiTone.parse(PackedStringArray(["--xxi-light"]))["refused"]))
	h.check("flag.table_not_empty", not XxiTone.names().is_empty(), "at least one curve")
	# The Environment.
	for curve: String in XxiTone.names():
		var env: Environment = Environment.new()
		XxiTone.apply(env, curve)
		var row: Dictionary = XxiTone.CURVES[curve]
		var row_mode: int = row["mode"]
		var row_exposure: float = row["exposure"]
		var row_white: float = row["white"]
		h.equal("apply.%s.mode" % curve, int(env.tonemap_mode), row_mode)
		h.check("apply.%s.exposure" % curve, is_equal_approx(env.tonemap_exposure, row_exposure), "exposure")
		h.check("apply.%s.white" % curve, is_equal_approx(env.tonemap_white, row_white), "white")
		var row_contrast: float = row["contrast"]
		h.check("apply.%s.contrast" % curve, is_equal_approx(env.tonemap_agx_contrast, row_contrast), "AgX contrast")
		h.check("apply.%s.not_linear" % curve, env.tonemap_mode != Environment.TONE_MAPPER_LINEAR,
			"a named curve is never the Linear tonemapper")
		XxiTone.apply(env, XxiTone.OFF_CURVE)
		h.equal("off.%s.mode" % curve, int(env.tonemap_mode), int(Environment.TONE_MAPPER_LINEAR))
		h.check("off.%s.exposure" % curve, is_equal_approx(env.tonemap_exposure, 1.0), "exposure back to 1")
		h.check("off.%s.contrast" % curve, is_equal_approx(env.tonemap_agx_contrast, 1.25), "AgX contrast back to its default")
		h.check("off.%s.white" % curve, is_equal_approx(env.tonemap_white, 1.0), "white back to 1")
	var untouched: Environment = Environment.new()
	untouched.tonemap_exposure = 0.77
	XxiTone.apply(untouched, "")
	XxiTone.apply(untouched, "not_a_curve")
	h.check("apply.unknown_touches_nothing", is_equal_approx(untouched.tonemap_exposure, 0.77), "left as it was")
	# The pack's override.
	var spec: Dictionary = {"exposure": 0.5, "ambient": [0.1, 0.2, 0.3], "env_set": {"tonemap_mode": 3, "tonemap_white": 4.0}}
	var plain: Environment = _env_with(false, spec)
	h.check("pack.unlocked_exposure", is_equal_approx(plain.tonemap_exposure, 0.5), "the pack's exposure applies")
	h.equal("pack.unlocked_mode", int(plain.tonemap_mode), 3)
	var locked: Environment = Environment.new()
	XxiTone.apply(locked, XxiTone.names()[0])
	var want_exposure: float = locked.tonemap_exposure
	var want_mode: int = locked.tonemap_mode
	var root: Node3D = Node3D.new()
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = locked
	root.add_child(holder)
	var scenery: Node3D = SceneryScript.new()
	scenery.set("_scene_root", root)
	scenery.set("tone_locked", true)
	scenery.call("_env", spec)
	h.check("pack.locked_exposure", is_equal_approx(locked.tonemap_exposure, want_exposure), "the curve's exposure stays")
	h.equal("pack.locked_mode", int(locked.tonemap_mode), want_mode)
	h.check("pack.locked_ambient_still_applies", locked.ambient_light_color.is_equal_approx(Color(0.1, 0.2, 0.3)),
		"the pack's other keys still apply")
	scenery.free()
	root.free()
	# The unit shader.
	var inert: Dictionary[StringName, float] = XxiTone.unit_overrides()
	h.check("shader.knee_out_of_reach", inert.has(&"real_knee") and inert[&"real_knee"] >= 100.0, "real_knee far above 1")
	h.check("shader.ceiling_above_knee", inert.has(&"real_ceiling") and inert[&"real_ceiling"] > inert[&"real_knee"],
		"real_ceiling above real_knee (the shoulder's span stays positive)")
	h.check("shader.real_gain_back_to_one", inert.has(&"real_gain") and is_equal_approx(inert[&"real_gain"], 1.0),
		"no real_gain above 1 under a curve")
	h.check("shader.paint_scale_back_to_one", inert.has(&"paint_real_scale") and is_equal_approx(inert[&"paint_real_scale"], 1.0),
		"the painted body's extra real-light scale is off too")
	_twin(h)
	_fill(h)
	_pack_patch(h)
	_lighting(h)
	_pack_tonemap(h)


## XxiScenery.pack_tonemap: set only by a `tonemap_mode` key in env_set under tone_locked (the key is skipped and noted).
func _pack_tonemap(h: TestHarness) -> void:
	var toned: Dictionary = {"env_set": {"tonemap_mode": 3, "tonemap_white": 4.0}}
	var plain: Dictionary = {"exposure": 0.8, "env_set": {"glow_enabled": true}}
	var white_only: Dictionary = {"env_set": {"tonemap_white": 4.0}}
	h.check("pack.toned_pack_noted", _pack_flag(true, toned), "a tonemap_mode in env_set is noted")
	h.check("pack.plain_pack_not_noted", not _pack_flag(true, plain), "no tonemap key: lit for the Linear curve")
	h.check("pack.white_alone_not_noted", not _pack_flag(true, white_only), "only tonemap_mode names a curve")
	h.check("pack.not_locked_not_noted", not _pack_flag(false, toned), "without the switch nothing is read")


func _pack_flag(tone_locked: bool, spec: Dictionary) -> bool:
	var root: Node3D = Node3D.new()
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = Environment.new()
	root.add_child(holder)
	var scenery: Node3D = SceneryScript.new()
	scenery.set("_scene_root", root)
	scenery.set("tone_locked", tone_locked)
	scenery.call("_env", spec)
	var noted: bool = DictRead.as_bool(scenery.get("pack_tonemap"))
	scenery.free()
	root.free()
	return noted


## XxiUnits._twin: the overrides reach the lamps shader's twin only when the curve is on.
func _twin(h: TestHarness) -> void:
	var shader: Shader = Shader.new()
	shader.code = "shader_type spatial;\nuniform float real_knee = 0.8;\nuniform float real_ceiling = 0.94;\nuniform float real_gain = 1.5;\n" \
		+ "uniform float paint_real_scale = 1.333;\nuniform float paint_on = 0.0;\nuniform float veil_gate = 0.0;\nvoid fragment() {}\n"
	var own: ShaderMaterial = ShaderMaterial.new()
	var plain: XxiUnits = XxiUnits.new()
	plain._lamps_shader = shader
	var plain_twin: ShaderMaterial = plain._twin(own)
	h.check("twin.without_curve_untouched", plain_twin != null and plain_twin.get_shader_parameter(&"real_knee") == null
		and plain_twin.get_shader_parameter(&"real_gain") == null, "no override without a curve")
	var curved: XxiUnits = XxiUnits.new()
	curved._lamps_shader = shader
	curved.tone_curve = true
	var twin: ShaderMaterial = curved._twin(own)
	var inert: Dictionary[StringName, float] = XxiTone.unit_overrides()
	var all_set: bool = twin != null
	for pname: StringName in inert:
		all_set = all_set and twin != null and is_equal_approx(DictRead.as_float(twin.get_shader_parameter(pname)), inert[pname])
	h.check("twin.curve_applies_every_override", all_set, "every unit_overrides() key is on the twin")
	h.check("twin.curve_real_gain_one", twin != null and is_equal_approx(DictRead.as_float(twin.get_shader_parameter(&"real_gain")), 1.0),
		"real_gain 1 under a curve")


## The fill: published per curve, 0 for none, and the row has it.
func _fill(h: TestHarness) -> void:
	h.check("fill.off_curve_zero", XxiTone.fill_of(XxiTone.OFF_CURVE) == 0.0, "no fill without a curve")
	h.check("fill.unknown_zero", XxiTone.fill_of("not_a_curve") == 0.0 and XxiTone.fill_of("") == 0.0, "no fill for a refused name")
	for curve: String in XxiTone.names():
		var row: Dictionary = XxiTone.CURVES[curve]
		var want: float = row["fill"]
		h.check("fill.%s.row" % curve, want >= 0.0 and want < 0.5, "a small fill: %f" % want)
		h.check("fill.%s.published" % curve, is_equal_approx(XxiTone.fill_of(curve), want), "fill_of() reads the row")
		var want_flat: float = row["flat"]
		h.check("fill.%s.flat_published" % curve, is_equal_approx(XxiTone.flat_of(curve), want_flat), "flat_of() reads the row")
		var want_toe: Vector2 = Vector2(DictRead.as_float(row["toe"]), DictRead.as_float(row["toe_k"]))
		h.check("toe.%s.published" % curve, XxiTone.toe_of(curve).is_equal_approx(want_toe), "toe_of() reads the row")
		h.check("toe.%s.width" % curve, want_toe.x >= 0.0 and want_toe.x < 0.5 and want_toe.y > 0.0, "a small lift with a real width: %s" % want_toe)
	h.check("toe.off_curve_none", XxiTone.toe_of(XxiTone.OFF_CURVE) == Vector2(0.0, 1.0) and XxiTone.toe_of("nope") == Vector2(0.0, 1.0), "none without a curve")
	h.check("fill.flat_off_curve_zero", XxiTone.flat_of(XxiTone.OFF_CURVE) == 0.0 and XxiTone.flat_of("nope") == 0.0, "none without a curve")


const LIT: String = "shader_type spatial;\nrender_mode cull_back;\nuniform float a = 1.0;\nvoid fragment() {\n\tif (a > 0.5) {\n\t\tEMISSION = vec3(a);\n\t}\n}\n"
const UNSHADED: String = "shader_type spatial;\nrender_mode unshaded, cull_back;\nvoid fragment() {\n\t// a } in a comment\n\tALBEDO = vec3(0.1);\n}\n"


func _pack_patch(h: TestHarness) -> void:
	var lit: String = XxiTone.patch_pack_shader(LIT, "lit")
	h.check("patch.lit_declares", lit.contains(XxiTone.PACK_DECLARE), "the global is declared")
	h.check("patch.lit_adds_to_emission_last", lit.contains("EMISSION += vec3(xxi_tone_fill);\n}\n"), "added at the end of fragment()")
	var unshaded: String = XxiTone.patch_pack_shader(UNSHADED, "unshaded")
	h.check("patch.unshaded_adds_to_albedo", unshaded.contains(XxiTone.PACK_FLAT_ADD + "}\n"),
		"an unshaded shader's colour is ALBEDO, and it takes the unshaded fill")
	h.check("patch.unshaded_declares_flat", unshaded.contains(XxiTone.PACK_DECLARE_FLAT) and not unshaded.contains(XxiTone.PACK_DECLARE),
		"the unshaded global only")
	h.check("patch.lit_does_not_declare_flat", not lit.contains(XxiTone.PACK_DECLARE_FLAT), "the lit global only")
	h.check("patch.comment_brace_skipped", unshaded.find("ALBEDO += vec3(xxi_tone_fill_flat") > unshaded.find("ALBEDO = vec3(0.1)"),
		"a brace inside a comment does not close fragment()")
	h.equal("patch.idempotent", XxiTone.patch_pack_shader(unshaded, "again"), unshaded)
	var add: String = "shader_type spatial;\nrender_mode unshaded, blend_add;\nvoid fragment() {\n\tALBEDO = vec3(0.1);\n}\n"
	h.equal("patch.blend_add_untouched", XxiTone.patch_pack_shader(add, "add"), add)
	var mix_code: String = "shader_type spatial;\nrender_mode unshaded, blend_mix;\nvoid fragment() {\n\tALBEDO = vec3(0.1);\n\tALPHA = 0.5;\n}\n"
	h.check("patch.blend_mix_takes_the_fill", XxiTone.patch_pack_shader(mix_code, "mix").contains("ALBEDO += vec3(xxi_tone_fill_flat"),
		"a plain mix keeps the fill whole")
	var canvas: String = "shader_type canvas_item;\nvoid fragment() {\n\tCOLOR = vec4(1.0);\n}\n"
	h.equal("patch.canvas_untouched", XxiTone.patch_pack_shader(canvas, "canvas"), canvas)
	var screen: String = "shader_type spatial;\nuniform sampler2D s : hint_screen_texture;\nvoid fragment() {\n\tALBEDO = texture(s, SCREEN_UV).rgb;\n}\n"
	h.equal("patch.screen_reader_untouched", XxiTone.patch_pack_shader(screen, "screen"), screen)
	var vertex_only: String = "shader_type spatial;\nvoid vertex() {\n\tVERTEX.y += 1.0;\n}\n"
	h.equal("patch.no_fragment_untouched", XxiTone.patch_pack_shader(vertex_only, "vertex"), vertex_only)
	h.equal("patch.closing_brace_found", XxiTone._closing_brace("{ { } /* } */ // }\n }", 0), 20)
	h.equal("patch.closing_brace_missing", XxiTone._closing_brace("{ { }", 0), -1)


## XxiLighting.set_active puts the curve on the Environment and the defaults back; it also ends a pre-draw pass.
func _lighting(h: TestHarness) -> void:
	var made: XxiLighting = XxiLighting.new()
	var env: Environment = Environment.new()
	made._environment = env
	made._tone = "agx"
	var row: Dictionary = XxiTone.CURVES["agx"]
	var want_mode: int = row["mode"]
	var want_exposure: float = row["exposure"]
	var want_contrast: float = row["contrast"]
	made.set_active(true)
	h.equal("lighting.on_mode", int(env.tonemap_mode), want_mode)
	h.check("lighting.on_exposure", is_equal_approx(env.tonemap_exposure, want_exposure), "the curve's exposure")
	h.check("lighting.on_contrast", is_equal_approx(env.tonemap_agx_contrast, want_contrast), "the curve's AgX contrast")
	var on: Dictionary = made.published_fill()
	h.check("lighting.on_fill_published", is_equal_approx(DictRead.as_float(on["fill"]), XxiTone.fill_of("agx")), "the fill goes to the shaders")
	h.check("lighting.on_flat_published", is_equal_approx(DictRead.as_float(on["flat"]), XxiTone.flat_of("agx")),
		"the unshaded fill goes to the shaders")
	var toe_on: Vector2 = on["toe"]
	h.check("lighting.on_toe_published", toe_on.is_equal_approx(XxiTone.toe_of("agx")), "the toe lift goes to the shaders")
	# A pack that names a tonemap curve of its own was lit for a curve with a toe: no fill for it (and back with a plain pack).
	made.set_pack_toned(true)
	var toned: Dictionary = made.published_fill()
	var toned_toe: Vector2 = toned["toe"]
	h.check("lighting.pack_toned_publishes_zero", DictRead.as_float(toned["fill"]) == 0.0 and DictRead.as_float(toned["flat"]) == 0.0
		and toned_toe == Vector2(0.0, 1.0), "both fills and the toe are 0 for a toned pack")
	h.check("lighting.pack_toned_keeps_the_curve", int(env.tonemap_mode) == want_mode, "the curve itself stays")
	made.set_pack_toned(false)
	h.check("lighting.pack_plain_publishes_fill", is_equal_approx(DictRead.as_float(made.published_fill()["fill"]), XxiTone.fill_of("agx")),
		"a plain pack takes the fill again")
	# A lower preset attached the hall without reading its environment.
	# Skip mesh construction but run the actual activation and environment pass.
	var host: SliceMain = SliceMain.new()
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = env
	host.add_child(holder)
	host._xxi = made
	host._xxi_scenery = SliceMain.XxiScenery.new()
	host._xxi_scenery.attach(host, null, Callable())
	host._xxi_scenery.tone_locked = true
	host._xxi_scenery._built = true
	host._xxi_scenery._spec = {"env": {"env_set": {"tonemap_mode": 3}}}
	host._apply_scenery_graphics(true)
	h.equal("lighting.live_enhanced_matches_toned_start", made.published_fill(), toned)
	host._apply_scenery_graphics(false)
	host.free()
	made.set_active(false)
	h.equal("lighting.off_mode", int(env.tonemap_mode), int(Environment.TONE_MAPPER_LINEAR))
	h.check("lighting.off_exposure", is_equal_approx(env.tonemap_exposure, 1.0), "exposure back to 1")
	h.check("lighting.off_contrast", is_equal_approx(env.tonemap_agx_contrast, 1.25), "AgX contrast back to its default")
	var off: Dictionary = made.published_fill()
	h.check("lighting.off_fill_zero", DictRead.as_float(off["fill"]) == 0.0 and DictRead.as_float(off["flat"]) == 0.0,
		"no fill while the look is off")
	var off_toe: Vector2 = off["toe"]
	h.check("lighting.off_toe_none", off_toe == Vector2(0.0, 1.0), "no toe lift while the look is off")
	made.free()
	# Without a curve the Environment is left as it was (and the fill stays 0).
	var plain_env: Environment = Environment.new()
	plain_env.tonemap_exposure = 0.61
	var plain: XxiLighting = XxiLighting.new()
	plain._environment = plain_env
	plain.set_active(true)
	h.check("lighting.no_curve_untouched", is_equal_approx(plain_env.tonemap_exposure, 0.61), "no curve, no change")
	plain.set_active(false)
	plain.free()
	# Audit R1 finding 1: the look going off during a pre-draw pass ends it.
	var sweeping: XxiLighting = XxiLighting.new()
	var cover: CanvasLayer = XxiLighting.sweep_cover()
	sweeping._sweep_cover = cover
	sweeping._sweep_views = [Transform3D.IDENTITY, Transform3D.IDENTITY]
	sweeping._sweep_at = 1
	sweeping.set_active(false)
	h.equal("lighting.off_ends_the_sweep", sweeping._sweep_at, -1)
	h.equal("lighting.off_drops_the_cover_reference", sweeping._sweep_cover, null)
	h.check("lighting.off_frees_the_cover", cover.is_queued_for_deletion(), "the black cover is taken off")
	h.check("lighting.off_clears_the_views", sweeping._sweep_views.is_empty(), "no views left")
	sweeping.free()
