extends TestSuite

## Oracle boundary: specification-only, against docs/31 section 4.4 and against
## the geometry the converter emitted.
##
## Two things the slice left open and this closes.
##
## **Triangulation.**  A triangle fan is only correct for a convex polygon, and
## `tools/prototyp_parse.py --check` counts 1572 reflex faces in the corpus, 81
## of them in `World_A00`.  The checks below build one deliberately reflex quad
## and require that the triangulation covers its area exactly -- a fan of the
## same quad covers a different region of the plane, which is why the naive
## version was silent rather than obviously wrong.
##
## **Coplanar overdraw.**  Two coplanar faces of one prototype z-fight in a
## depth buffer; the original shows one of them (`tools/inclib/overdraw.py`
## says which, from the tree and from what the retail game was seen to draw).
## The checks below require that a face the converter marks with `overdraw`
## is built one step behind its winner, along the direction the face is *not*
## seen from, and pin the marks the cached `World_A00` carries.
##
## **`draw_kind`.**  The eleven rasteriser kinds are recovered in docs/31 but
## the slice drew everything opaque.  The checks state the "consequences for a
## remake" table as properties of the material each kind produces, and pin
## which kinds the cached world sets actually contain, so a kind appearing for
## the first time is noticed rather than silently drawn as something else.

## A five-sided outline with one reflex corner, in Godot metres and in the XZ
## plane: (0,0) (4,0) (4,4) (2,1) (0,4).  The fourth vertex points **inwards**
## from the top edge, and it is not adjacent to vertex 0 -- which is what makes
## a fan from vertex 0 emit a triangle outside the outline.
## The scene shader's shared body, read as text by the sun's contract check.
const SCENE_INCLUDE: String = "res://game/shaders/scene.gdshaderinc"
const REFLEX: Array = [
	Vector3(0.0, 0.0, 0.0), Vector3(4.0, 0.0, 0.0), Vector3(4.0, 0.0, 4.0),
	Vector3(2.0, 0.0, 1.0), Vector3(0.0, 0.0, 4.0),
]

## Its area by the shoelace formula.  A fan of the same outline covers 14.
const REFLEX_AREA: float = 10.0
const AREA_EPSILON: float = 0.0001


func run(h: TestHarness) -> void:
	h.begin("mesh", TestHarness.ORACLE_SPEC)
	_check_triangulation(h)
	_check_winding(h)
	_check_draw_kinds(h)
	_check_colour_key(h)
	_check_sampling(h)
	_check_corpus_kinds(h)
	_check_overdraw(h)
	_check_palette_curve(h)
	_check_hd_override(h)
	_check_hd_art(h)
	_check_hd_sequence(h)
	_check_xxi_lighting(h)


## `--xxi-light` (Sprint 16 prototype): the switches, the lamp rule, the page
## mask, lamps found on the faces of a built scene (plain, tiled, additive),
## the clustering, and the flicker's range.
func _check_xxi_lighting(h: TestHarness) -> void:
	h.check("xxi.requested", XxiLighting.requested(PackedStringArray(["--xxi-light"])))
	h.check("xxi.not_requested", not XxiLighting.requested(PackedStringArray()))
	# Sprint 109: the lamps' 24-bit shadow maps, opt-in; the project keeps 16 bits; ORIGINAL (no shadows) and
	# `lampdepth` off keep them too.
	h.equal("xxi.lamp_depth", [XxiLighting.lamp_depth_requested(PackedStringArray([XxiLighting.LAMP_DEPTH_ARG])),
		XxiLighting.lamp_depth_requested(PackedStringArray(["--xxi-light"])),
		XxiLighting.lamp_atlas_16_bits(true, PackedStringArray()),
		XxiLighting.lamp_atlas_16_bits(false, PackedStringArray()),
		XxiLighting.lamp_atlas_16_bits(true, PackedStringArray([XxiLighting.OFF_LAMP_DEPTH])),
		XxiLighting.off_from_args(PackedStringArray([XxiLighting.OFF_ARG + XxiLighting.OFF_LAMP_DEPTH])),
		ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/atlas_16_bits", true)],
		[true, false, false, true, true, PackedStringArray([XxiLighting.OFF_LAMP_DEPTH]), true])
	var main_code: String = FileAccess.get_file_as_string("res://game/main.gd")
	h.check("xxi.lamp_depth_wiring", main_code.contains(
		"_xxi_lamp_depth = _xxi_requested and XxiLighting.lamp_depth_requested(args)")
		and main_code.contains("	if _xxi_lamp_depth:\n		get_viewport().positional_shadow_atlas_16_bits = "))
	# Off by default: the shader globals the project declares leave every
	# picture as it was until XxiLighting sets them.
	h.equal("xxi.default_switch_off", DictRead.as_dict(ProjectSettings.get_setting(
		"shader_globals/" + String(XxiLighting.GLOBAL_SWITCH), {})).get("value"), 0.0)
	h.equal("xxi.default_no_lamps", DictRead.as_dict(ProjectSettings.get_setting(
		"shader_globals/" + String(XxiLighting.GLOBAL_COUNT), {})).get("value"), 0)
	_check_xxi_off(h)
	_check_xxi_perf(h)
	_check_xxi_camera(h)
	_check_xxi_units(h)
	_check_xxi_cloak(h)
	var dark: Color = Color8(20, 20, 20)
	h.check("xxi.emissive_lamp", XxiLighting.emissive(Color8(255, 240, 200), dark) > 0.9)
	h.equal("xxi.emissive_flat_bright", XxiLighting.emissive(Color8(200, 200, 200),
		Color8(200, 200, 200)), 0.0, "a bright wall is not a lamp")
	h.equal("xxi.emissive_dim", XxiLighting.emissive(Color8(90, 90, 90), dark), 0.0)
	var low: float = 1.0
	var high: float = 0.0
	for step: int in range(2000):
		var level: float = XxiLighting.flicker(float(step) * 0.013, 3.0)
		low = minf(low, level)
		high = maxf(high, level)
	h.check("xxi.flicker_in_range", low >= XxiLighting.FLICKER_LOW - 1e-6 and high <= 1.0,
		"%.4f..%.4f" % [low, high])
	h.check("xxi.flicker_drops_out", low < 0.5, "lowest %.4f" % low)
	h.check("xxi.flicker_moves", XxiLighting.flicker(1.25, 3.0) != XxiLighting.flicker(2.5, 3.0))
	_check_pack_flicker(h)
	_check_xxi_geometry(h)
	_check_xxi_clustering(h)
	_check_xxi_design(h)
	_check_xxi_materials(h)
	_check_xxi_map_share(h)
	_check_xxi_scenery(h)
	_check_xxi_refusals(h)
	_check_xxi_packs(h)
	_check_xxi_props(h)
	_check_xxi_prop_materials(h)
	_check_xxi_sprint23(h)
	_check_xxi_caps(h)
	_check_xxi_generated_fields(h)
	_check_xxi_fixtures(h)
	_check_xxi_sprint63(h)
	_check_xxi_sprint64b(h)
	_check_xxi_sprint217(h)
	_check_xxi_sprint66(h)
	_check_xxi_sprint71(h)
	_check_xxi_sprint90(h)
	_check_xxi_sprint91(h)
	_check_xxi_sprint95(h)
	_check_xxi_sprint110(h)
	_check_xxi_sprint102(h)


## Sprint 90: the lines of shader `path` that use the enablers' names outside a branch their defines open
## (XXI_VARY, XXI_HAS_PAGE_HEIGHT, XXI_SCENERY_ALBEDO; an `#else` of one does not count): each such line would
## change the code of a draw without the new data. Comments are skipped. Empty when every use is guarded.
func _xxi90_unguarded(path: String) -> PackedStringArray:
	return _xxi90_unguarded_text(path.get_file(), FileAccess.get_file_as_string(path))


## Sprint 91: [method _xxi90_unguarded] over shader source `text`, its lines named `label:<line>`. The names
## are found anywhere in a line; the short local names of the variation (`va`, `vb`, `vbox`, `bay`) only as
## whole words, and none in a line's trailing comment.
func _xxi90_unguarded_text(label: String, text: String) -> PackedStringArray:
	var defines: Array[String] = ["XXI_VARY", "XXI_HAS_PAGE_HEIGHT", "XXI_SCENERY_ALBEDO"]
	var names: Array[String] = ["xxi_vary", "xxi_varies", "xxi_parallax", "xxi_scenery_albedo", "xxi_scenery_picture",
		"xxi_eye_at", "XxiAt", "xxi_grad_normal", "xxi_pgg_", "at_albedo", "at_normal", "at_surface", "at_grime",
		"at_masks", "xxi_page_height"]
	var words: RegEx = RegEx.create_from_string("\\b(va|vb|vbox|bay)\\b")
	var out: PackedStringArray = PackedStringArray()
	var stack: Array[Array] = []
	var number: int = 0
	for raw: String in text.split("\n"):
		number += 1
		var line: String = raw.strip_edges()
		if line.begins_with("#if"):
			stack.append([line, false])
			continue
		if line.begins_with("#elif"):
			stack[-1] = [line, false]
			continue
		if line.begins_with("#else"):
			stack[-1] = [DictRead.as_string(stack[-1][0]), true]
			continue
		if line.begins_with("#endif"):
			var _left: Array = stack.pop_back()
			continue
		if line.begins_with("//"):
			continue
		var cut: int = line.find("//")
		var code: String = line if cut < 0 else line.substr(0, cut)
		var used: bool = words.search(code) != null
		for known: String in names:
			used = used or code.contains(known)
		if not used:
			continue
		var guarded: bool = false
		for open: Array in stack:
			var condition: String = DictRead.as_string(open[0])
			if DictRead.as_bool(open[1]) or condition.begins_with("#ifndef"):
				continue
			for define: String in defines:
				guarded = guarded or condition.contains(define)
		if not guarded:
			out.append("%s:%d" % [label, number])
	return out


## Sprint 91: whether `template` declares `declaration` inside the branch `opening` begins (both present, the
## declaration after the opening and no `#endif` between them).
func _xxi91_declared_inside(template: String, opening: String, declaration: String) -> bool:
	var start: int = template.find(opening)
	var at: int = template.find(declaration)
	return start >= 0 and at > start and not template.substr(start, at - start).contains("#endif")


## Sprint 90: the three surface enablers of [XxiMaterials] -- the scenery form's own albedo (on its own uniform:
## `page` is never touched, on a bound scenery face or a unit's model, active or not), the per-bay `variation` and the
## floor's `height` + `parallax` -- read, refused by name, their defines, and each left out by its `--xxi-off=` part.
func _check_xxi_sprint90(h: TestHarness) -> void:
	var dir: String = "user://test_mesh_xxi90"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var grey: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	grey.fill(Color8(150, 120, 60))
	var _saved_a: Error = grey.save_png(dir + "/a.png")
	var _saved_n: Error = grey.save_png(dir + "/n.png")
	var big: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	big.fill(Color8(120, 200, 30, 128))
	var _saved_s: Error = big.save_png(dir + "/s.png")
	var height: Image = Image.create_empty(8, 8, false, Image.FORMAT_L8)
	height.fill(Color8(200, 200, 200))
	var _saved_h: Error = height.save_png(dir + "/h.png")
	# The parts.
	var parts: Array[String] = [XxiMaterials.OFF_VARY, XxiMaterials.OFF_PARALLAX, XxiMaterials.OFF_ALBEDO]
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=" + ",".join(parts)]))
	var parsed_off: PackedStringArray = parsed["off"]
	var parsed_unknown: PackedStringArray = parsed["unknown"]
	var known: bool = parsed_unknown.is_empty()
	for part: String in parts:
		known = known and XxiLighting.OFF_PARTS.has(part) and parsed_off.has(part)
	h.check("xxi90.off_parts_known", known)
	# 1. The scenery form's albedo: its own uniform and define; alone it is the scenery form; left out by its part.
	var albedo_entry: Dictionary = {"form": "scenery", "layers": {"page": {"files": {"albedo": "a.png"}}}}
	h.equal("xxi90.albedo.accepted", XxiMaterials.entry_problem(albedo_entry), "")
	var with_albedo: Dictionary = XxiMaterials.uniforms_for(albedo_entry, dir)
	h.check("xxi90.albedo.own_uniform", with_albedo.has("xxi_scenery_albedo") and not with_albedo.has("page")
		and not with_albedo.has("xxi_page_albedo") and XxiMaterials.form_scenery(with_albedo))
	h.equal("xxi90.albedo.defines", XxiMaterials.defines_for(with_albedo, false, true),
		PackedStringArray(["XXI_SCENERY", "XXI_SCENERY_ALBEDO"]))
	var albedo_off: Dictionary = XxiMaterials.uniforms_for(albedo_entry, dir, [],
		PackedStringArray([XxiMaterials.OFF_ALBEDO]))
	h.check("xxi90.albedo.off_is_the_page_form", not albedo_off.has("xxi_scenery_albedo")
		and not XxiMaterials.form_scenery(albedo_off))
	var both: Dictionary = {"form": "scenery", "layers": {"page": {"files": {"albedo": "a.png", "normal": "n.png"}}}}
	h.equal("xxi90.albedo.off_keeps_the_rest", XxiMaterials.defines_for(XxiMaterials.uniforms_for(both, dir, [],
		PackedStringArray([XxiMaterials.OFF_ALBEDO])), false, true),
		PackedStringArray(["XXI_SCENERY", "XXI_HAS_PAGE_NORMAL"]))
	# The layered form's albedo stays its own map (XXI_HAS_PAGE_ALBEDO), never the scenery's.
	var layered_albedo: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"albedo": "a.png"}}}},
		dir)
	var layered_defines: PackedStringArray = XxiMaterials.defines_for(layered_albedo, true)
	h.check("xxi90.albedo.layered_unchanged", layered_albedo.has("xxi_page_albedo")
		and not layered_albedo.has("xxi_scenery_albedo") and layered_defines.has("XXI_HAS_PAGE_ALBEDO")
		and not layered_defines.has("XXI_SCENERY_ALBEDO"))
	h.check("xxi90.vary.add_on_refuses_variation", not XxiMaterials.prop_problem({"layers": {"page": {"files":
		{"albedo": "a.png"}}}, "variation": {"maps": ["albedo"]}}).is_empty())
	# Bound to a unit's model and to the scenery: the face's own `page` never changes, on or off.
	var file: FileAccess = FileAccess.open(dir + "/materials.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"r9": {"textures/T00/crate.png": both}}))
	file.close()
	var picture: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	picture.fill(Color8(40, 50, 60))
	var textures: Dictionary = {MeshBuilder.PLAIN: {0: ImageTexture.create_from_image(picture)},
		MeshBuilder.KEYED: {}, MeshBuilder.SOURCES: {}, MeshBuilder.BY_NAME: {"crate": 0}, MeshBuilder.SAMPLING: 2}
	var root: Node3D = Node3D.new()
	var quad: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures, Vector3.ZERO)
	root.add_child(quad)
	var bound: XxiMaterials = XxiMaterials.create(dir, root, textures, "T00")
	var model: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures, Vector3.ZERO)
	var scene_face: ShaderMaterial = quad.get_active_material(0) as ShaderMaterial
	var model_face: ShaderMaterial = model.get_active_material(0) as ShaderMaterial
	var own_page: Texture2D = scene_face.get_shader_parameter(&"page")
	var model_page: Texture2D = model_face.get_shader_parameter(&"page")
	var own: Shader = scene_face.shader
	h.equal("xxi90.albedo.bound", [bound.bound_count(), bound.dress_model(model)], [1, 1])
	bound.set_active(true)
	var scene_albedo: Texture2D = scene_face.get_shader_parameter(&"xxi_scenery_albedo")
	var model_albedo: Texture2D = model_face.get_shader_parameter(&"xxi_scenery_albedo")
	h.check("xxi90.albedo.active", scene_face.shader.code.contains("#define XXI_SCENERY_ALBEDO")
		and model_face.shader.code.contains("#define XXI_SCENERY_ALBEDO") and scene_albedo != null
		and model_albedo != null and scene_albedo != own_page and model_albedo != model_page)
	var page_now: Texture2D = scene_face.get_shader_parameter(&"page")
	var model_page_now: Texture2D = model_face.get_shader_parameter(&"page")
	h.check("xxi90.albedo.page_kept_active", page_now == own_page and model_page_now == model_page
		and own_page != null)
	bound.set_active(false)
	page_now = scene_face.get_shader_parameter(&"page")
	model_page_now = model_face.get_shader_parameter(&"page")
	h.check("xxi90.albedo.page_kept_off", scene_face.shader == own and model_face.shader == own
		and page_now == own_page and model_page_now == model_page)
	var empty: Node3D = Node3D.new()
	var parts_off: XxiMaterials = XxiMaterials.create(dir, empty, textures, "T00",
		PackedStringArray([XxiMaterials.OFF_ALBEDO]))
	var spare: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures, Vector3.ZERO)
	var spare_face: ShaderMaterial = spare.get_active_material(0) as ShaderMaterial
	h.equal("xxi90.albedo.part_reaches_the_models", parts_off.dress_model(spare), 1)
	parts_off.set_active(true)
	h.check("xxi90.albedo.part_off_on_a_model", not spare_face.shader.code.contains("#define XXI_SCENERY_ALBEDO")
		and spare_face.shader.code.contains("#define XXI_HAS_PAGE_NORMAL"))
	parts_off.set_active(false)
	# 2. The per-bay variation.
	var vary_entry: Dictionary = {"layers": {"page": {"files": {"surface": "s.png", "albedo": "a.png"}}},
		"variation": {"bay_m": 4, "variants": 4, "maps": ["surface", "albedo"], "turn": "d4", "origin_m": [1, -3]}}
	h.equal("xxi90.vary.accepted", XxiMaterials.entry_problem(vary_entry), "")
	var varied: Dictionary = XxiMaterials.uniforms_for(vary_entry, dir)
	var vary_params: Vector4 = varied.get("xxi_vary", Vector4.ZERO)
	var vary_origin: Vector2 = varied.get("xxi_vary_origin", Vector2.ZERO)
	var vary_bits: int = DictRead.as_int(varied.get("xxi_vary_maps", 0))
	h.check("xxi90.vary.uniforms", vary_params == Vector4(4, 4, 2, 0) and vary_origin == Vector2(1, -3)
		and vary_bits == DictRead.as_int(XxiMaterials.VARY_LAYERED["surface"]) | DictRead.as_int(
			XxiMaterials.VARY_LAYERED["albedo"])
		and is_equal_approx(DictRead.as_float(varied.get("xxi_vary_texel")), 0.5 / 8.0), str(vary_params))
	h.check("xxi90.vary.define", XxiMaterials.defines_for(varied, true).has("XXI_VARY"))
	var scenery_vary: Dictionary = XxiMaterials.uniforms_for({"form": "scenery", "layers": {"page": {"files":
		{"albedo": "a.png"}}}, "variation": {"maps": ["albedo"], "turn": "flip"}}, dir)
	var scenery_params: Vector4 = scenery_vary.get("xxi_vary", Vector4.ZERO)
	var scenery_origin: Vector2 = scenery_vary.get("xxi_vary_origin", Vector2.ZERO)
	h.check("xxi90.vary.scenery_defaults", scenery_params == Vector4(2, 1, 1, 0)
		and scenery_origin == XxiMaterials.VARY_ORIGIN
		and DictRead.as_int(scenery_vary.get("xxi_vary_maps", 0)) == DictRead.as_int(XxiMaterials.VARY_SCENERY["albedo"])
		and XxiMaterials.defines_for(scenery_vary, false, true)
			== PackedStringArray(["XXI_SCENERY", "XXI_SCENERY_ALBEDO", "XXI_VARY"]))
	# Left out: an atlas is read as its first variant, unturned; one variant draws nothing.
	var vary_off: PackedStringArray = PackedStringArray([XxiMaterials.OFF_VARY])
	var fixed: Dictionary = XxiMaterials.uniforms_for(vary_entry, dir, [], vary_off)
	var fixed_params: Vector4 = fixed.get("xxi_vary", Vector4.ZERO)
	h.check("xxi90.vary.off_first_variant", fixed_params == Vector4(4, 4, 0, -1))
	h.check("xxi90.vary.off_single", not XxiMaterials.uniforms_for({"form": "scenery", "layers": {"page": {"files":
		{"albedo": "a.png"}}}, "variation": {"maps": ["albedo"], "turn": "d4"}}, dir, [], vary_off).has("xxi_vary"))
	# Nothing read, nothing varied; the same data, the same uniforms (no state between reads).
	h.check("xxi90.vary.unread_map", not XxiMaterials.uniforms_for({"layers": {"page": {"files": {"surface": "gone.png",
		"albedo": "a.png"}}}, "variation": {"maps": ["surface"]}}, dir).has("xxi_vary"))
	h.equal("xxi90.vary.stable", XxiMaterials.uniforms_for(vary_entry, dir).get("xxi_vary_maps"),
		varied.get("xxi_vary_maps"))
	var vary_refusals: Dictionary = {
		"not_object": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": 3},
		"page_form": {"form": "page", "variation": {"maps": ["albedo"]}},
		"unknown_key": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["albedo"], "seed": 1}},
		"no_maps": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": []}},
		"not_named": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["grime"]}},
		"layered_masks": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["masks"]}},
		"scenery_surface": {"form": "scenery", "layers": {"page": {"files": {"albedo": "a.png"}}},
			"variation": {"maps": ["surface"]}},
		"bay": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["albedo"], "bay_m": 0.1}},
		"variants": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["albedo"], "variants": 5}},
		"variants_whole": {"layers": {"page": {"files": {"albedo": "a.png"}}},
			"variation": {"maps": ["albedo"], "variants": 1.5}},
		"turn": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["albedo"], "turn": "spin"}},
		"offset_scenery": {"form": "scenery", "layers": {"page": {"files": {"albedo": "a.png"}}},
			"variation": {"maps": ["albedo"], "offset": true}},
		"offset_atlas": {"layers": {"page": {"files": {"albedo": "a.png"}}},
			"variation": {"maps": ["albedo"], "offset": true, "variants": 2}},
		"origin": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["albedo"], "origin_m": [1]}},
	}
	for name: String in vary_refusals:
		h.check("xxi90.vary.refuse_%s" % name, not XxiMaterials.entry_problem(
			DictRead.as_dict(vary_refusals[name])).is_empty())
	h.equal("xxi90.vary.offset_layered", XxiMaterials.entry_problem({"layers": {"page": {"files": {"albedo": "a.png"}}},
		"variation": {"maps": ["albedo"], "offset": true}}), "")
	# 3. The floor's parallax.
	var floor_entry: Dictionary = {"layers": {"page": {"files": {"surface": "s.png", "height": "h.png"}}},
		"parallax": {"depth_m": 0.02, "steps": 2, "fade_m": [3, 9]}}
	h.equal("xxi90.parallax.accepted", XxiMaterials.entry_problem(floor_entry), "")
	var raised: Dictionary = XxiMaterials.uniforms_for(floor_entry, dir)
	var tune: Vector4 = raised.get("xxi_parallax", Vector4.ZERO)
	h.check("xxi90.parallax.uniforms", raised.has("xxi_page_height") and tune.is_equal_approx(Vector4(0.02, 2, 3, 9))
		and XxiMaterials.defines_for(raised, true).has("XXI_HAS_PAGE_HEIGHT"))
	var default_tune: Vector4 = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"height": "h.png"}}}},
		dir).get("xxi_parallax", Vector4.ZERO)
	h.check("xxi90.parallax.defaults", default_tune == XxiMaterials.PARALLAX_DEFAULT)
	var flat: Dictionary = XxiMaterials.uniforms_for(floor_entry, dir, [],
		PackedStringArray([XxiMaterials.OFF_PARALLAX]))
	h.check("xxi90.parallax.off", not flat.has("xxi_page_height") and not flat.has("xxi_parallax")
		and not XxiMaterials.defines_for(flat, true).has("XXI_HAS_PAGE_HEIGHT") and flat.has("xxi_page_surface"))
	var parallax_refusals: Dictionary = {
		"no_height": {"layers": {"page": {"files": {"surface": "s.png"}}}, "parallax": {"depth_m": 0.01}},
		"not_object": {"layers": {"page": {"files": {"height": "h.png"}}}, "parallax": [1]},
		"depth_zero": {"layers": {"page": {"files": {"height": "h.png"}}}, "parallax": {"depth_m": 0}},
		"depth_high": {"layers": {"page": {"files": {"height": "h.png"}}}, "parallax": {"depth_m": 0.06}},
		"steps": {"layers": {"page": {"files": {"height": "h.png"}}}, "parallax": {"steps": 5}},
		"fade": {"layers": {"page": {"files": {"height": "h.png"}}}, "parallax": {"fade_m": [5, 5]}},
		"unknown_key": {"layers": {"page": {"files": {"height": "h.png"}}}, "parallax": {"scale": 1}},
		"scenery": {"form": "scenery", "layers": {"page": {"files": {"height": "h.png"}}}},
		"unpacked": {"layers": {"page": {"files": {"height": "h.png", "wear": "h.png"}}}},
	}
	for name: String in parallax_refusals:
		h.check("xxi90.parallax.refuse_%s" % name, not XxiMaterials.entry_problem(
			DictRead.as_dict(parallax_refusals[name])).is_empty())
	# A set without the new keys: no new uniform, no new define.
	var plain: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"surface": "s.png",
		"albedo": "a.png"}}}}, dir)
	var plain_defines: PackedStringArray = XxiMaterials.defines_for(plain, true)
	h.check("xxi90.absent_keys_add_nothing", not plain.has("xxi_vary") and not plain.has("xxi_parallax")
		and not plain.has("xxi_page_height") and not plain.has("xxi_scenery_albedo")
		and not plain_defines.has("XXI_VARY") and not plain_defines.has("XXI_HAS_PAGE_HEIGHT")
		and not plain_defines.has("XXI_SCENERY_ALBEDO"))
	# The shaders: every sprint 90 declaration sits behind its define, so a draw without them compiles the code before.
	var template: String = (load(XxiMaterials.SHADER) as Shader).code
	h.check("xxi90.template_guards",
		_xxi91_declared_inside(template, "#ifdef XXI_HAS_PAGE_HEIGHT", "xxi_page_height :")
		and _xxi91_declared_inside(template, "#ifdef XXI_SCENERY_ALBEDO", "xxi_scenery_albedo :")
		and _xxi91_declared_inside(template, "#ifdef XXI_VARY", "uniform vec4 xxi_vary "))
	# Sprint 91: and the check bites -- without its `#ifdef` (or with an `#endif` before it) a declaration fails.
	h.check("xxi91.template_guards_bite",
		not _xxi91_declared_inside(template.replace("#ifdef XXI_VARY", ""), "#ifdef XXI_VARY", "uniform vec4 xxi_vary ")
		and not _xxi91_declared_inside("#ifdef XXI_VARY\n#endif\nuniform vec4 xxi_vary = vec4(0.0);",
			"#ifdef XXI_VARY", "uniform vec4 xxi_vary ")
		and _xxi91_declared_inside("#ifdef XXI_VARY\nuniform vec4 xxi_vary = vec4(0.0);\n#endif",
			"#ifdef XXI_VARY", "uniform vec4 xxi_vary "))
	h.equal("xxi90.include_guards", _xxi90_unguarded("res://game/shaders/scene.gdshaderinc")
		+ _xxi90_unguarded(XxiMaterials.SHADER), PackedStringArray())
	# The combinations the shader would draw wrongly are refused: a moved read beside the (unvaried) height,
	# a varied albedo beside the (unvaried) emissive mask.
	h.check("xxi90.vary.refuse_turn_with_height", not XxiMaterials.entry_problem({"layers": {"page": {"files":
		{"albedo": "a.png", "height": "h.png"}}}, "variation": {"maps": ["albedo"], "turn": "flip"}}).is_empty()
		and XxiMaterials.entry_problem({"layers": {"page": {"files": {"albedo": "a.png", "height": "h.png"}}},
		"variation": {"maps": ["albedo"], "variants": 2}}).is_empty())
	h.check("xxi90.vary.refuse_albedo_with_emissive", not XxiMaterials.entry_problem({"form": "scenery", "layers":
		{"page": {"files": {"albedo": "a.png", "emissive": "h.png"}}}, "variation": {"maps": ["albedo"],
		"variants": 2}}).is_empty() and XxiMaterials.entry_problem({"form": "scenery", "layers": {"page": {"files":
		{"albedo": "a.png", "normal": "n.png", "emissive": "h.png"}}}, "variation": {"maps": ["normal"],
		"turn": "flip"}}).is_empty())
	for node: Node in [root, model, spare, empty]:
		node.free()
	for path: String in ["a.png", "n.png", "s.png", "h.png", "materials.json"]:
		var _gone: Error = DirAccess.remove_absolute(dir + "/" + path)
	var _dir_gone: Error = DirAccess.remove_absolute(dir)


## Sprint 91 (the sprint 90 audit's hygiene): the bay snap is pinned (its constant and its use in the bay's
## floor(), and the arithmetic that keeps the default grid's snap edges off every field centre and edge, and off
## the half-metre lines between them); the guard scan finds what it should (whole-word short names, `#else` and
## unguarded lines) and nothing in comments; a variation that does nothing is refused by name.
func _check_xxi_sprint91(h: TestHarness) -> void:
	var include: String = FileAccess.get_file_as_string("res://game/shaders/scene.gdshaderinc")
	var declared: RegExMatch = RegEx.create_from_string(
		"const float XXI_VARY_SNAP = ([0-9]*\\.[0-9]+);").search(include)
	var used: RegExMatch = RegEx.create_from_string(
		"(?s)ivec3 cell = ivec3\\(floor\\(\\(centre - [^;]*\\+ XXI_VARY_SNAP\\)\\);").search(include)
	h.check("xxi91.vary_snap_pinned", declared != null and used != null)
	var snap: float = declared.get_string(1).to_float() if declared != null else 0.0
	# The default grid: half a bay of 2 m (1 m steps) from VARY_ORIGIN. Every whole and half metre in either axis
	# must land at least 0.1 of a step inside a snap cell (0.637 gives 0.363 on whole metres, 0.137 on halves).
	var step: float = 0.5 * 2.0
	var worst: float = 1.0
	for twice: int in range(-200, 201):
		var metre: float = 0.5 * float(twice)
		for origin: float in [XxiMaterials.VARY_ORIGIN.x, XxiMaterials.VARY_ORIGIN.y]:
			var at: float = (metre - origin) / step + snap
			var into: float = at - floorf(at)
			worst = minf(worst, minf(into, 1.0 - into))
	h.check("xxi91.vary_snap_keeps_field_lines", declared != null and worst >= 0.1, str(worst))
	# The guard scan: what it must find, and what it must leave.
	var probe: String = "\n".join(PackedStringArray([
		"mat2 va;",
		"#ifdef XXI_VARY",
		"mat2 vb;",
		"#else",
		"vec4 vbox;",
		"#endif",
		"float bay = 1.0; // bay",
		"float bayx = 1.0;",
		"bool xxi_varies(int b);",
		"// vb in a comment",
		"float q = 0.0; // va in a trailing comment",
		"#ifndef XXI_HAS_PAGE_HEIGHT",
		"vec2 at_albedo;",
		"#endif",
	]))
	h.equal("xxi91.guard_scan_finds", _xxi90_unguarded_text("probe", probe),
		PackedStringArray(["probe:1", "probe:5", "probe:7", "probe:9", "probe:13"]))
	# A variation that does nothing: one variant, no turn, no offset -- refused by name, in both forms.
	var idle: Array[Dictionary] = [
		{"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["albedo"]}},
		{"layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["albedo"], "variants": 1,
			"turn": "none", "offset": false}},
		{"form": "scenery", "layers": {"page": {"files": {"albedo": "a.png"}}}, "variation": {"maps": ["albedo"]}},
	]
	var refused: bool = true
	for entry: Dictionary in idle:
		refused = refused and XxiMaterials.entry_problem(entry).contains("does nothing")
	h.check("xxi91.vary.refuse_does_nothing", refused)
	h.check("xxi91.vary.one_change_is_enough", XxiMaterials.entry_problem({"layers": {"page": {"files":
		{"albedo": "a.png"}}}, "variation": {"maps": ["albedo"], "turn": "flip"}}).is_empty()
		and XxiMaterials.entry_problem({"layers": {"page": {"files": {"albedo": "a.png"}}},
		"variation": {"maps": ["albedo"], "variants": 2}}).is_empty()
		and XxiMaterials.entry_problem({"layers": {"page": {"files": {"albedo": "a.png"}}},
		"variation": {"maps": ["albedo"], "offset": true}}).is_empty())


## Sprint 102, `--xxi-relief` ([XxiRelief]): the `relief` grid's refusals by name; a floor face's plates on its
## page grid, under the overlays' lift, facing up, wound as Godot's fronts, each vertex knowing its plate; a face
## its triangles do not cover keeps none; built end to end from a bound material set in the relief variant, with
## no collision body, and nothing from hidden or moving scenery; the switch's part is known to `--xxi-off=`.
func _check_xxi_sprint102(h: TestHarness) -> void:
	var page: Dictionary = {"page": {"files": {"albedo": "a.png"}}}
	h.check("xxi102.relief_accepted", XxiMaterials.entry_problem({"layers": page, "relief": {"plates": [10, 10],
		"height_m": 0.02, "bevel_m": 0.05, "sheen_m": 0.1, "sheen_rough": 0.12}}).is_empty())
	var refusals: Dictionary = {
		"not an object": {"layers": page, "relief": [10, 10]},
		"layered form": {"form": "scenery", "layers": page, "relief": {"plates": [10, 10]}},
		"unknown `relief` key": {"layers": page, "relief": {"plates": [10, 10], "lift": 0.01}},
		"relief.plates": {"layers": page, "relief": {"plates": [10, 0]}},
		"relief.height_m": {"layers": page, "relief": {"plates": [10, 10], "height_m": 0.03}},
		"relief.bevel_m": {"layers": page, "relief": {"plates": [10, 10], "bevel_m": 0.0}},
		"needs `sheen_m`": {"layers": page, "relief": {"plates": [10, 10], "spread": 0.3}},
		"relief.spread": {"layers": page, "relief": {"plates": [10, 10], "sheen_m": 0.1, "spread": 1.5}},
		"relief.seam_m": {"layers": page, "relief": {"plates": [10, 10], "sheen_m": 0.1, "seam_m": -0.01}},
	}
	for reason: String in refusals:
		var problem: String = XxiMaterials.entry_problem(DictRead.as_dict(refusals[reason]))
		h.check("xxi102.relief_refused.%s" % reason, problem.contains(reason), problem)
	h.check("xxi102.lift_under_overlays", XxiMaterials.RELIEF_HEIGHT_MAX < XxiMarkers.LIFT)
	# One 20 m floor quad, uv 0..1 (its rect), as two triangles in the scene's winding.
	var corners: Array[Vector3] = [Vector3(0, 0, 0), Vector3(20, 0, 0), Vector3(20, 0, -20), Vector3(0, 0, -20)]
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var rect: Color = Color(0, 0, 1, 1)
	var tris: Array = []
	for order: Array in [[0, 1, 2], [0, 2, 3]]:
		var p: PackedVector3Array = PackedVector3Array()
		var q: PackedVector2Array = PackedVector2Array()
		for at: Variant in order:
			p.append(corners[DictRead.as_int(at)])
			q.append(uvs[DictRead.as_int(at)])
		tris.append([p, q, rect, Color.WHITE])
	var spec: Dictionary = {"plates": Vector2i(10, 10), "height_m": 0.02, "bevel_m": 0.05}
	var tool: SurfaceTool = XxiRelief.begin()
	h.equal("xxi102.plates_count", XxiRelief.face_plates(tool, tris, spec), 100)
	var mesh: ArrayMesh = tool.commit()
	var box: AABB = mesh.get_aabb()
	h.check("xxi102.plates_cover_face", box.position.is_equal_approx(Vector3(0, 0, -20))
		and box.size.is_equal_approx(Vector3(20, 0.02, 20)), str(box))
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var on_plate: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM2]
	var fronts: bool = points.size() == 100 * 5 * 6
	var inside: bool = on_plate.size() == points.size() * 4
	var at: int = 0
	while at + 2 < points.size():
		var turn: Vector3 = (points[at + 1] - points[at]).cross(points[at + 2] - points[at])
		fronts = fronts and normals[at].y > 0.0 and turn.dot(normals[at]) < 0.0
		at += 3
	for v: int in range(points.size()):
		if on_plate.size() < (v + 1) * 4:
			break
		var s: float = on_plate[v * 4]
		var t: float = on_plate[v * 4 + 1]
		inside = inside and s > -1e-3 and t > -1e-3 and s < on_plate[v * 4 + 2] + 1e-3 \
			and t < on_plate[v * 4 + 3] + 1e-3 and is_equal_approx(on_plate[v * 4 + 2], 2.0)
	var draws: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
	var drawn: Dictionary = {}
	var steady: bool = draws.size() == points.size() * 4
	for v: int in range(0, mini(points.size(), draws.size() / 4), 30):
		var draw: float = draws[v * 4 + 3]
		steady = steady and draw >= 0.0 and draw < 1.0
		drawn[snappedf(draw, 0.001)] = true
	steady = steady and is_equal_approx(XxiRelief.plate_draw(Vector3(10, 0, -10), 3, 4),
		XxiRelief.plate_draw(Vector3(10, 0, -10), 3, 4)) and drawn.size() > 50
	h.check("xxi102.plates_draw_their_own_finish", steady, str(drawn.size()))
	h.check("xxi102.plates_face_up_as_fronts", fronts)
	h.check("xxi102.plates_know_their_plate", inside)
	h.equal("xxi102.uncovered_face_keeps_none", XxiRelief.face_plates(XxiRelief.begin(), [tris[0]], spec), -1)
	h.equal("xxi102.cuts_on_page_grid", XxiRelief.cuts(0.05, 0.35, 10),
		PackedFloat32Array([0.05, 0.1, 0.2, 0.3, 0.35]))
	# Built for real from a bound material set: one 20 m floor page with a 10 x 10 grid and a sheen, drawn with
	# the face's own material in its relief variant; drawn geometry only; nothing with the part off.
	var dir: String = "user://test_mesh_xxi102"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var grey: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	grey.fill(Color8(150, 120, 60))
	var _saved: Error = grey.save_png(dir + "/a.png")
	var file: FileAccess = FileAccess.open(dir + "/materials.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"r1": {"textures/T00/crate.png": {"layers": page, "relief": {
		"plates": [10, 10], "height_m": 0.02, "bevel_m": 0.05, "sheen_m": 0.08, "sheen_rough": 0.1, "seam_m": 0.0,
		"spread": 0.5}}}}))
	file.close()
	var picture: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	picture.fill(Color8(40, 50, 60))
	var textures: Dictionary = {MeshBuilder.PLAIN: {0: ImageTexture.create_from_image(picture)},
		MeshBuilder.KEYED: {}, MeshBuilder.SOURCES: {}, MeshBuilder.BY_NAME: {"crate": 0}, MeshBuilder.SAMPLING: 2}
	var holder: Node3D = Node3D.new()
	var scenery: Node3D = Node3D.new()
	var floor_face: MeshInstance3D = _xxi_quad(20.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures, Vector3.ZERO)
	scenery.add_child(floor_face)
	holder.add_child(scenery)
	var bound: XxiMaterials = XxiMaterials.create(dir, scenery, textures, "T00")
	var built: XxiRelief = XxiRelief.build(holder, scenery, bound, Vector2i(10, 10), PackedStringArray())
	var pieces: Array[Node] = built.find_children("*", "MeshInstance3D", true, false)
	var drawn_with: ShaderMaterial = null
	if pieces.size() == 1:
		var piece: MeshInstance3D = pieces[0]
		drawn_with = piece.material_override as ShaderMaterial
	h.check("xxi102.built_from_the_set", bound != null and built.plates == 100 and pieces.size() == 1,
		"%d %d" % [built.plates, pieces.size()])
	h.check("xxi102.built_in_the_relief_variant", drawn_with != null
		and drawn_with.shader.code.contains("#define XXI_RELIEF\n")
		and drawn_with.shader.code.contains("#define XXI_RELIEF_SHEEN")
		and drawn_with.get_shader_parameter(&"xxi_relief_sheen") is Vector4)
	h.equal("xxi102.no_collision", built.find_children("*", "CollisionObject3D", true, false).size(), 0)
	var none: XxiRelief = XxiRelief.build(holder, scenery, bound, Vector2i(10, 10),
		PackedStringArray([XxiRelief.OFF_PLATES]))
	h.check("xxi102.off_builds_none", none.plates == 0 and none.get_child_count() == 0)
	var bare: XxiRelief = XxiRelief.build(holder, scenery, null, Vector2i(10, 10), PackedStringArray())
	h.check("xxi102.no_set_builds_none", bare.plates == 0 and bare.get_child_count() == 0)
	# Hidden or moving scenery takes no part.
	floor_face.visible = false
	var hidden: XxiRelief = XxiRelief.build(holder, scenery, bound, Vector2i(10, 10), PackedStringArray())
	floor_face.visible = true
	var moving: Dictionary = {floor_face: true}
	h.check("xxi102.hidden_or_moving_left_out", hidden.plates == 0
		and not XxiRelief.fixed_and_shown(floor_face, scenery, moving)
		and XxiRelief.fixed_and_shown(floor_face, scenery, {})
		and XxiRelief.special_objects(scenery, Vector2i(10, 10)).is_empty())
	holder.free()
	for leaf: String in ["a.png", "materials.json"]:
		var _gone: Error = DirAccess.remove_absolute(dir + "/" + leaf)
	var _dir_gone: Error = DirAccess.remove_absolute(dir)
	h.check("xxi102.off_parts_known", XxiLighting.OFF_PARTS.has(XxiRelief.OFF_PLATES))
	h.check("xxi102.switch_off_by_default", not XxiRelief.requested(PackedStringArray(["--xxi-light"]))
		and XxiRelief.requested(PackedStringArray([XxiRelief.ARG])))


## Sprint 95: a glTF file at `path` holding one mesh node per box of `boxes` (Godot metres).
func _xxi95_glb(path: String, boxes: Array[AABB]) -> void:
	var root: Node3D = Node3D.new()
	for box: AABB in boxes:
		var cube: BoxMesh = BoxMesh.new()
		cube.size = box.size
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.mesh = cube
		instance.position = box.get_center()
		root.add_child(instance)
		instance.owner = root
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var _built: Error = document.append_from_scene(root, state)
	var _written: Error = document.write_to_filesystem(state, path)
	root.free()


## Sprint 95: [constant XxiMaterials.PROP_MODELS], a unit type's own model replaced: the record's refusals by name,
## the bounds check, the 1997 `model` kept and a `model_xxi` sibling switched with the look (built before or while
## it is active, and by [method UnitsView.set_xxi_materials]), the variant from the field, a refused record leaving
## the 1997 model alone, and the flying copy a death draws ([BlobModels]) taking the replacement only while active.
func _check_xxi_sprint95(h: TestHarness) -> void:
	var dir: String = "user://test_mesh_xxi95"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var grey: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	grey.fill(Color8(150, 120, 60))
	var _saved_a: Error = grey.save_png(dir + "/a.png")
	var _saved_n: Error = grey.save_png(dir + "/n.png")
	_xxi95_glb(dir + "/box.glb", [AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.8, 0.9, 0.8))])
	_xxi95_glb(dir + "/box_b.glb", [AABB(Vector3(-0.3, 0.0, -0.3), Vector3(0.6, 0.5, 0.6))])
	_xxi95_glb(dir + "/big.glb", [AABB(Vector3(-0.6, 0.0, -0.4), Vector3(1.2, 0.9, 0.8))])
	_xxi95_glb(dir + "/two.glb", [AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.3, 0.3, 0.3)),
		AABB(Vector3(0.1, 0.0, 0.1), Vector3(0.3, 0.3, 0.3))])
	# 1. The record's refusals, by name.
	var good: Dictionary = {"mesh": "box.glb", "variants": [{"albedo": "a.png"}, {"albedo": "a.png", "normal": "n.png",
		"mesh": "box_b.glb"}],
		"grade": {"value": 1.4, "lamp_lift": 0.5}, "emissive_gain": 2, "source": "test", "note": "test"}
	h.equal("xxi95.record_accepted", XxiMaterials.prop_model_problem(good), "")
	var refusals: Dictionary = {
		"not_object": 3,
		"unknown_key": {"mesh": "box.glb", "variants": [{"albedo": "a.png"}], "meshes": "x"},
		"no_mesh": {"variants": [{"albedo": "a.png"}]},
		"mesh_not_path": {"mesh": 4, "variants": [{"albedo": "a.png"}]},
		"no_variants": {"mesh": "box.glb", "variants": []},
		"five_variants": {"mesh": "box.glb", "variants": [{"albedo": "a.png"}, {"albedo": "a.png"},
			{"albedo": "a.png"}, {"albedo": "a.png"}, {"albedo": "a.png"}]},
		"variant_not_object": {"mesh": "box.glb", "variants": ["a.png"]},
		"unknown_map": {"mesh": "box.glb", "variants": [{"albedo": "a.png", "height": "n.png"}]},
		"map_not_path": {"mesh": "box.glb", "variants": [{"albedo": 1}]},
		"variant_mesh_empty": {"mesh": "box.glb", "variants": [{"albedo": "a.png", "mesh": ""}]},
		"no_albedo": {"mesh": "box.glb", "variants": [{"normal": "n.png"}]},
		"grade_key": {"mesh": "box.glb", "variants": [{"albedo": "a.png"}], "grade": {"edge_dark": 0.5}},
		"grade_value": {"mesh": "box.glb", "variants": [{"albedo": "a.png"}], "grade": {"value": 9}},
		"emissive": {"mesh": "box.glb", "variants": [{"albedo": "a.png"}], "emissive_gain": 99},
	}
	for name: String in refusals:
		h.check("xxi95.refuse_%s" % name, not XxiMaterials.prop_model_problem(refusals[name]).is_empty())
	# 2. The variant: the field's, stable, in range.
	var at: Vector3 = WorldSpace.cell_centre(3, 4, 0)
	h.check("xxi95.variant_stable", XxiMaterials.prop_model_variant(at, 3) == XxiMaterials.prop_model_variant(
		at + Vector3(0.3, 2.0, -0.4), 3) and XxiMaterials.prop_model_variant(at, 1) == 0
		and XxiMaterials.prop_model_variant(at, 4) == posmod(3 * 7 + 4 * 13 + posmod(12, 5), 4))
	var spread: Dictionary = {}
	for x: int in range(-3, 4):
		for y: int in range(-3, 4):
			var k: int = XxiMaterials.prop_model_variant(WorldSpace.cell_centre(x, y, 0), 2)
			spread[k] = true
	h.check("xxi95.variant_in_range", spread.size() == 2 and spread.has(0) and spread.has(1))
	# 3. The set: a good record, one outside the bounds, one with two meshes, one whose file is gone, one refused.
	var bad_mesh: Dictionary = good.duplicate(true)
	bad_mesh["mesh"] = "big.glb"
	var two_meshes: Dictionary = good.duplicate(true)
	two_meshes["mesh"] = "two.glb"
	var gone: Dictionary = good.duplicate(true)
	gone["mesh"] = "gone.glb"
	var gone_map: Dictionary = good.duplicate(true)
	gone_map["variants"] = [{"albedo": "gone.png"}]
	var variant_big: Dictionary = good.duplicate(true)
	variant_big["variants"] = [{"albedo": "a.png"}, {"albedo": "a.png", "mesh": "big.glb"}]
	var file: FileAccess = FileAccess.open(dir + "/materials.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"r9": {
		"textures/T00/crate.png": {"form": "scenery", "layers": {"page": {"files": {"normal": "n.png"}}}},
		XxiMaterials.PROP_MODELS: {"A_BOX.3DI": good, "A_BIG.3DI": bad_mesh, "A_TWO.3DI": two_meshes,
			"A_GONE.3DI": gone, "A_MAP.3DI": gone_map, "A_BAD.3DI": refusals["unknown_key"], "A_VBIG.3DI": variant_big,
			"A_PARTS.3DI": good}}}))
	file.close()
	var picture: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	picture.fill(Color8(40, 50, 60))
	var textures: Dictionary = {MeshBuilder.PLAIN: {0: ImageTexture.create_from_image(picture)},
		MeshBuilder.KEYED: {}, MeshBuilder.SOURCES: {}, MeshBuilder.BY_NAME: {"crate": 0}, MeshBuilder.SAMPLING: 2}
	# A 1997-like case: 1 m wide, 1 m tall, its sides and lid on page 0 (engine units, 1600 a metre).
	var uvs: Array = [[0, 0], [4096, 0], [4096, 4096], [0, 4096]]
	var proto: Dictionary = {
		"vertices": [[-800, -800, 0], [800, -800, 0], [800, 800, 0], [-800, 800, 0],
			[-800, -800, 1600], [800, -800, 1600], [800, 800, 1600], [-800, 800, 1600]],
		"faces": [{"draw_kind": MeshBuilder.KIND_TEXTURE, "texture": 0, "rgb": [0, 0, 0], "indices": [4, 5, 6, 7],
			"uvs": uvs}, {"draw_kind": MeshBuilder.KIND_TEXTURE, "texture": 0, "rgb": [0, 0, 0],
			"indices": [0, 1, 5, 4], "uvs": uvs}]}
	var scenery: Node3D = Node3D.new()
	var bound: XxiMaterials = XxiMaterials.create(dir, scenery, textures, "T00")
	var holder: Node3D = Node3D.new()
	holder.position = at
	var own: MeshInstance3D = MeshInstance3D.new()
	own.name = "model"
	own.mesh = MeshBuilder.build(proto, textures)
	holder.add_child(own)
	var own_mesh: Mesh = own.mesh
	var sibling: MeshInstance3D = bound.attach_prop_model(own, "A_BOX.3DI")
	h.check("xxi95.sibling_made_hidden", sibling != null and sibling.name == StringName(XxiMaterials.PROP_MODEL_NODE)
		and sibling.get_parent() == holder and not sibling.visible and own.visible and own.mesh == own_mesh)
	h.check("xxi95.sibling_once", bound.attach_prop_model(own, "A_BOX.3DI") == sibling
		and holder.get_child_count() == 2 and bound.prop_model_count() == 1)
	var parts: Array = bound.prop_model_parts("A_BOX.3DI", own.mesh)
	var k: int = XxiMaterials.prop_model_variant(at, 2)
	var mesh_a: ArrayMesh = parts[0] if parts.size() == 2 else null
	var mesh_b: ArrayMesh = parts[1] if parts.size() == 2 else null
	var mesh_k: ArrayMesh = mesh_a if k == 0 else mesh_b
	var mesh_other: ArrayMesh = mesh_b if k == 0 else mesh_a
	h.check("xxi95.variant_mesh", parts.size() == 2 and sibling != null and sibling.mesh == mesh_k
		and mesh_a != mesh_b)
	var drawn: ShaderMaterial = sibling.mesh.surface_get_material(0) as ShaderMaterial if sibling != null else null
	var face: ShaderMaterial = own_mesh.surface_get_material(0) as ShaderMaterial
	var face_page: Texture2D = face.get_shader_parameter(&"page")
	var drawn_page: Texture2D = drawn.get_shader_parameter(&"page") if drawn != null else null
	var drawn_albedo: Texture2D = drawn.get_shader_parameter(&"xxi_scenery_albedo") if drawn != null else null
	h.check("xxi95.draw_is_the_scenery_form", drawn != null and drawn.shader.code.contains("#define XXI_SCENERY\n")
		and drawn.shader.code.contains("#define XXI_SCENERY_ALBEDO") and drawn_albedo != null
		and drawn_page == face_page and drawn.has_meta(MeshBuilder.SMOOTHABLE_META)
		and is_equal_approx(DictRead.as_float(drawn.get_shader_parameter(&"xxi_grade_value")), 1.4)
		and is_equal_approx(DictRead.as_float(drawn.get_shader_parameter(&"xxi_grade_lamp_lift")), 0.5))
	# Sprint 99: every map the draw carries is block-compressed, with its mipmaps.
	var formats: Array[int] = []
	var compressed: bool = drawn_albedo != null
	for map: String in XxiMaterials.PROP_MODEL_MAPS:
		var uniform: String = DictRead.as_string(XxiMaterials.PROP_MODEL_MAPS[map])
		var held: Variant = drawn.get_shader_parameter(StringName(uniform)) if drawn != null else null
		if held is Texture2D:
			var texture: Texture2D = held
			var image: Image = texture.get_image()
			formats.append(image.get_format())
			compressed = compressed and image.is_compressed() and image.has_mipmaps()
	h.check("xxi99.maps_compressed", compressed, "formats %s" % [formats])
	var other: ShaderMaterial = mesh_other.surface_get_material(0) as ShaderMaterial
	h.check("xxi95.variant_maps", other != drawn and ((k == 0 and other.shader.code.contains("XXI_HAS_PAGE_NORMAL"))
		or (k == 1 and drawn.shader.code.contains("XXI_HAS_PAGE_NORMAL"))))
	var low: Vector3 = mesh_a.get_aabb().position
	var high: Vector3 = mesh_a.get_aabb().end
	h.check("xxi95.mesh_layout", low.is_equal_approx(Vector3(-0.4, 0.0, -0.4)) and high.is_equal_approx(Vector3(0.4, 0.9, 0.4))
		and mesh_a.get_surface_count() == 1
		and (mesh_a.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0
		and (mesh_a.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR) != 0, "%s %s" % [low, high])
	h.check("xxi95.variant_own_mesh", mesh_b != null and mesh_b.get_aabb().end.is_equal_approx(Vector3(0.3, 0.5, 0.3)))
	var own_shader: Shader = face.shader
	bound.set_active(true)
	h.check("xxi95.active_shows_the_new", sibling.visible and not own.visible and own.mesh == own_mesh)
	bound.set_active(false)
	h.check("xxi95.inactive_shows_the_1997", not sibling.visible and own.visible and own.mesh == own_mesh
		and face.shader == own_shader)
	# Built while active: shown at once.
	bound.set_active(true)
	var late_holder: Node3D = Node3D.new()
	var late: MeshInstance3D = MeshInstance3D.new()
	late.mesh = MeshBuilder.build(proto, textures)
	late_holder.add_child(late)
	var late_sibling: MeshInstance3D = bound.attach_prop_model(late, "A_BOX.3DI")
	h.check("xxi95.built_while_active", late_sibling != null and late_sibling.visible and not late.visible)
	late_holder.free()
	h.equal("xxi95.freed_pair_dropped", bound.prop_model_count(), 1)
	# Rebuilds free the unit nodes and attach again: the held pairs stay bounded.
	for i: int in range(5):
		var again_holder: Node3D = Node3D.new()
		var again: MeshInstance3D = MeshInstance3D.new()
		again.mesh = MeshBuilder.build(proto, textures)
		again_holder.add_child(again)
		var _again_sibling: MeshInstance3D = bound.attach_prop_model(again, "A_BOX.3DI")
		again_holder.free()
	h.check("xxi95.pairs_bounded", bound._prop_pairs.size() <= 2 and bound.prop_model_count() == 1,
		str(bound._prop_pairs.size()))
	bound.set_active(false)
	# Refused records: the 1997 model alone, warned once, and never asked again.
	var refused_ok: bool = true
	for model: String in ["A_BIG.3DI", "A_TWO.3DI", "A_GONE.3DI", "A_MAP.3DI", "A_BAD.3DI", "A_VBIG.3DI", "A_NONE.3DI"]:
		var spare_holder: Node3D = Node3D.new()
		var spare: MeshInstance3D = MeshInstance3D.new()
		spare.mesh = MeshBuilder.build(proto, textures)
		spare_holder.add_child(spare)
		var got: MeshInstance3D = bound.attach_prop_model(spare, model)
		refused_ok = refused_ok and got == null and spare_holder.get_child_count() == 1 and spare.visible \
			and not bound.lists_prop_model(model)
		spare_holder.free()
	h.check("xxi95.refused_left_alone", refused_ok)
	h.check("xxi95.bounds_refused", bound.prop_model_parts("A_BIG.3DI", own_mesh).is_empty()
		and bound.prop_model_parts("A_TWO.3DI", own_mesh).is_empty())
	# The units' view: a model built before the look gets its sibling; one built after, at once.
	var units: UnitsView = UnitsView.new()
	var node: Node3D = Node3D.new()
	node.name = "unit_0"
	var model_node: MeshInstance3D = MeshInstance3D.new()
	model_node.name = "model"
	model_node.mesh = MeshBuilder.build(proto, textures)
	model_node.set_meta(XxiMaterials.PROP_MODEL_META, "A_BOX.3DI")
	node.add_child(model_node)
	units.add_child(node)
	var _faces: int = units.set_xxi_materials(bound)
	h.check("xxi95.units_attach_built_models", node.get_node_or_null(NodePath(XxiMaterials.PROP_MODEL_NODE)) != null
		and model_node.visible)
	units.free()
	# 4. The flying copy: the replacement only while the look is active, for a root-only prototype.
	var models: BlobModels = BlobModels.new()
	var with_parts: Dictionary = proto.duplicate(true)
	with_parts["parts"] = [{"vertices": [], "translation": [0, 0, 0]}]
	models.setup({"A_BOX.3DI": proto, "A_PARTS.3DI": with_parts}, textures,
		{"A_BOX.3DI": 0, "A_PARTS.3DI": 1} as Dictionary[String, int])
	var triples: Array[Vector3i] = [Vector3i.ZERO, Vector3i.ZERO, Vector3i.ZERO]
	var engine_at: Vector3i = Vector3i(6400, 9600, 800)
	var _first: bool = models.place(0, "A_BOX.3DI", engine_at, triples)
	var blob_body: MeshInstance3D = models._nodes[0].get_node_or_null(MeshBuilder.BODY_NODE) as MeshInstance3D
	var old_mesh: Mesh = blob_body.mesh
	h.check("xxi95.blob_without_a_set", not models.replaces("A_BOX.3DI") and not parts.has(old_mesh))
	models.set_prop_models(bound)
	var _second: bool = models.place(0, "A_BOX.3DI", engine_at, triples)
	blob_body = models._nodes[0].get_node_or_null(MeshBuilder.BODY_NODE) as MeshInstance3D
	h.check("xxi95.blob_inactive_is_1997", not models.replaces("A_BOX.3DI") and blob_body.mesh == old_mesh)
	bound.set_active(true)
	var _third: bool = models.place(0, "A_BOX.3DI", engine_at, triples)
	var replaced_node: Node3D = models._nodes[0]
	var _again: bool = models.place(0, "A_BOX.3DI", engine_at, triples)
	h.check("xxi95.blob_node_kept", models._nodes[0] == replaced_node)
	blob_body = models._nodes[0].get_node_or_null(MeshBuilder.BODY_NODE) as MeshInstance3D
	var blob_k: int = XxiMaterials.prop_model_variant(WorldSpace.to_godot(engine_at.x, engine_at.y, engine_at.z), 2)
	var blob_mesh: ArrayMesh = mesh_a if blob_k == 0 else mesh_b
	var cached: ArrayMesh = models._meshes.get("A_BOX.3DI/%d" % MeshBuilder.ROOT_SCOPE, null)
	h.check("xxi95.blob_active_is_replaced", models.replaces("A_BOX.3DI") and blob_body.mesh == blob_mesh
		and cached == old_mesh and not models.replaces("A_PARTS.3DI")
		and models._nodes[0].transform.origin.is_equal_approx(WorldSpace.to_godot(engine_at.x, engine_at.y,
			engine_at.z)))
	bound.set_active(false)
	var _fourth: bool = models.place(0, "A_BOX.3DI", engine_at, triples)
	blob_body = models._nodes[0].get_node_or_null(MeshBuilder.BODY_NODE) as MeshInstance3D
	h.check("xxi95.blob_back_to_1997", blob_body.mesh == old_mesh)
	# The unit and its flying copy pick the same variant: the death's blob starts at the field's engine centre
	# (x * 3200, y * 3200, main.gd's flying unit), and a copy thrown up or drifting under a metre keeps it.
	var same: bool = true
	for fx: int in range(-4, 30, 3):
		for fy: int in range(-4, 30, 5):
			var unit_at: Vector3 = WorldSpace.cell_centre(fx, fy, 160)
			var blob_at: Vector3 = WorldSpace.to_godot(fx * WorldSpace.WORLD_UNITS_PER_FIELD,
				fy * WorldSpace.WORLD_UNITS_PER_FIELD, 800)
			for count: int in [2, 3, 4]:
				var unit_k: int = XxiMaterials.prop_model_variant(unit_at, count)
				same = same and unit_k == XxiMaterials.prop_model_variant(blob_at, count) \
					and unit_k == XxiMaterials.prop_model_variant(blob_at + Vector3(0.9, 3.0, -0.9), count)
	h.check("xxi95.unit_and_blob_same_variant", same)
	h.check("xxi95.names_listed", bound.prop_model_names().has("A_BOX.3DI") and bound.prop_model_names().has("A_TWO.3DI"))
	models.free()
	# The `--xxi-off=` part: the replacement models alone are left out (the page entries still dress the 1997 model).
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=" + XxiMaterials.OFF_PROP_MODELS]))
	var parsed_off: PackedStringArray = parsed["off"]
	var parsed_unknown: PackedStringArray = parsed["unknown"]
	var off_set: XxiMaterials = XxiMaterials.create(dir, scenery, textures, "T00", parsed_off)
	var off_holder: Node3D = Node3D.new()
	var off_model: MeshInstance3D = MeshInstance3D.new()
	off_model.mesh = MeshBuilder.build(proto, textures)
	off_holder.add_child(off_model)
	h.check("xxi95.off_part", parsed_unknown.is_empty() and XxiLighting.OFF_PARTS.has(XxiMaterials.OFF_PROP_MODELS)
		and not off_set.lists_prop_model("A_BOX.3DI") and off_set.attach_prop_model(off_model, "A_BOX.3DI") == null
		and off_holder.get_child_count() == 1 and off_set.dress_model(off_model) == 1)
	off_holder.free()
	# No set, no record.
	var none: XxiMaterials = XxiMaterials.create(dir + "/nothing", scenery, textures, "T00")
	h.check("xxi95.no_set_no_record", not none.lists_prop_model("A_BOX.3DI") and none.prop_model_record("A_BOX.3DI") == null)
	# A `prop_models` that is not an object replaces nothing (refused by name, once).
	var broken_file: FileAccess = FileAccess.open(dir + "/materials.json", FileAccess.WRITE)
	broken_file.store_string(JSON.stringify({"r9": {
		"textures/T00/crate.png": {"form": "scenery", "layers": {"page": {"files": {"normal": "n.png"}}}},
		XxiMaterials.PROP_MODELS: ["A_BOX.3DI"]}}))
	broken_file.close()
	var broken: XxiMaterials = XxiMaterials.create(dir, scenery, textures, "T00")
	h.check("xxi95.not_an_object_refused", not broken.lists_prop_model("A_BOX.3DI")
		and broken.prop_model_names().is_empty())
	holder.free()
	scenery.free()
	for path: String in ["a.png", "n.png", "box.glb", "box_b.glb", "big.glb", "two.glb", "materials.json"]:
		var _gone: Error = DirAccess.remove_absolute(dir + "/" + path)
	var _dir_gone: Error = DirAccess.remove_absolute(dir)


## Sprint 110: the map document [method _check_xxi_sprint110] builds a [Scenery] from, on a 20-wide map's row 4:
## a special object of a recorded prototype at column 3, a special object of a prototype with `parts` at 5 (it
## has a record too), a special object with no record at 7, a scene clone of the recorded prototype at 9 and a
## lattice marker of it at 11.
func _xxi110_document() -> Dictionary:
	var field: int = WorldSpace.WORLD_UNITS_PER_FIELD
	var row: int = 4 * field
	return {"width": 20,
		"scene_clones": [{"prototype": "A_BOX.3DI", "x": 9 * field, "y": row, "z": 0, "yaw": 0}],
		"special_objects": [
			{"prototype": "A_BOX.3DI", "x": 3 * field, "y": row, "z": 0, "yaw": 0},
			{"prototype": "A_PARTS.3DI", "x": 5 * field, "y": row, "z": 0, "yaw": 0},
			{"prototype": "A_NONE.3DI", "x": 7 * field, "y": row, "z": 0, "yaw": 0}],
		"land": {"prototype": "A_BOX.3DI", "x": [11 * field], "y": [row], "z": [0], "yaw": [0],
			"grid_x": [11], "grid_y": [4]}}


## Sprint 110: the first node of `nodes` (null when none), and its [constant MeshBuilder.BODY_NODE] child and
## [constant XxiMaterials.PROP_MODEL_NODE] sibling (null when none).
func _xxi110_first(nodes: Array) -> Node3D:
	if nodes.is_empty():
		return null
	var first: Node3D = nodes[0]
	return first


func _xxi110_body(node: Node3D) -> MeshInstance3D:
	if node == null:
		return null
	return node.get_node_or_null(NodePath(MeshBuilder.BODY_NODE)) as MeshInstance3D


func _xxi110_sibling(node: Node3D) -> MeshInstance3D:
	if node == null:
		return null
	return node.get_node_or_null(NodePath(XxiMaterials.PROP_MODEL_NODE)) as MeshInstance3D


## Sprint 110: [method Scenery._place] and [method Scenery.set_xxi_materials], a special object's replacement
## model ([method XxiMaterials.attach_prop_model]) on the scenery: only a root-only special object (not a scene
## clone, not a lattice marker, not a prototype with `parts`) is tagged and given a `model_xxi` sibling, shown with
## the look and the body hidden; handed over after the build, at an insertion and never; freed with its object;
## and `--xxi-off=propmdl` and no hand-over leave the 1997 model alone.
func _check_xxi_sprint110(h: TestHarness) -> void:
	var dir: String = "user://test_mesh_xxi110"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var grey: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	grey.fill(Color8(150, 120, 60))
	var _saved_a: Error = grey.save_png(dir + "/a.png")
	var _saved_n: Error = grey.save_png(dir + "/n.png")
	_xxi95_glb(dir + "/box.glb", [AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.8, 0.9, 0.8))])
	var record: Dictionary = {"mesh": "box.glb", "variants": [{"albedo": "a.png"}], "source": "test", "note": "test"}
	var file: FileAccess = FileAccess.open(dir + "/materials.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"r9": {
		"textures/T00/crate.png": {"form": "scenery", "layers": {"page": {"files": {"normal": "n.png"}}}},
		XxiMaterials.PROP_MODELS: {"A_BOX.3DI": record, "A_PARTS.3DI": record}}}))
	file.close()
	var picture: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	picture.fill(Color8(40, 50, 60))
	var textures: Dictionary = {MeshBuilder.PLAIN: {0: ImageTexture.create_from_image(picture)},
		MeshBuilder.KEYED: {}, MeshBuilder.SOURCES: {}, MeshBuilder.BY_NAME: {"crate": 0}, MeshBuilder.SAMPLING: 2}
	var uvs: Array = [[0, 0], [4096, 0], [4096, 4096], [0, 4096]]
	var proto: Dictionary = {
		"vertices": [[-800, -800, 0], [800, -800, 0], [800, 800, 0], [-800, 800, 0],
			[-800, -800, 1600], [800, -800, 1600], [800, 800, 1600], [-800, 800, 1600]],
		"faces": [{"draw_kind": MeshBuilder.KIND_TEXTURE, "texture": 0, "rgb": [0, 0, 0], "indices": [4, 5, 6, 7],
			"uvs": uvs}, {"draw_kind": MeshBuilder.KIND_TEXTURE, "texture": 0, "rgb": [0, 0, 0],
			"indices": [0, 1, 5, 4], "uvs": uvs}]}
	var with_parts: Dictionary = proto.duplicate(true)
	with_parts["parts"] = [{"vertices": [], "translation": [0, 0, 0]}]
	var geometry: Dictionary = {"prototypes": {"A_BOX.3DI": proto, "A_PARTS.3DI": with_parts, "A_NONE.3DI": proto}}
	var document: Dictionary = _xxi110_document()
	var field: int = WorldSpace.WORLD_UNITS_PER_FIELD
	var row: int = 4 * 20
	var bind_root: Node3D = Node3D.new()
	var bound: XxiMaterials = XxiMaterials.create(dir, bind_root, textures, "T00")
	h.check("xxi110.set_lists_the_records", bound.lists_prop_model("A_BOX.3DI") and bound.lists_prop_model("A_PARTS.3DI")
		and not bound.lists_prop_model("A_NONE.3DI"))
	# 1. The set handed over before the build: a root-only special object gets the sibling, switched with the look.
	var built: Scenery = Scenery.new()
	built.xxi_materials = bound
	built.build(document, geometry, textures)
	var box: Node3D = _xxi110_first(built.objects_on(row + 3))
	var box_body: MeshInstance3D = _xxi110_body(box)
	var box_sibling: MeshInstance3D = _xxi110_sibling(box)
	h.check("xxi110.special_gets_the_sibling", box_body != null and box_sibling != null and box_sibling.get_parent() == box
		and box_body.has_meta(XxiMaterials.PROP_MODEL_META)
		and str(box_body.get_meta(XxiMaterials.PROP_MODEL_META)) == "A_BOX.3DI" and box.get_child_count() == 2
		and bound.prop_model_count() == 1)
	h.check("xxi110.inactive_shows_the_1997", box_sibling != null and not box_sibling.visible and box_body.visible)
	var clone: Node3D = _xxi110_first(built.clones_on(row + 9))
	var marker: Node3D = _xxi110_first(built.instances_on(row + 11))
	var parted: Node3D = _xxi110_first(built.objects_on(row + 5))
	var bare: Node3D = _xxi110_first(built.objects_on(row + 7))
	# 2. Never a scene clone, a lattice marker or a prototype with parts; a special object without a record is tagged only.
	var untagged: bool = true
	for other: Node3D in [clone, marker, parted]:
		var other_body: MeshInstance3D = _xxi110_body(other)
		untagged = untagged and other != null and other_body != null and not other_body.has_meta(XxiMaterials.PROP_MODEL_META) \
			and _xxi110_sibling(other) == null
	h.check("xxi110.clone_marker_and_parts_never_tagged", untagged and marker.get_parent() != built
		and built.clones_on(row + 9).size() == 1 and parted.get_node_or_null(NodePath(MeshBuilder.PART_NODE % 0)) != null)
	var bare_body: MeshInstance3D = _xxi110_body(bare)
	h.check("xxi110.no_record_tagged_alone", bare_body != null and bare_body.has_meta(XxiMaterials.PROP_MODEL_META)
		and _xxi110_sibling(bare) == null and bare.get_child_count() == 1 and bare_body.visible)
	bound.set_active(true)
	h.check("xxi110.active_shows_the_new", box_sibling.visible and not box_body.visible)
	h.check("xxi110.active_leaves_the_others", _xxi110_body(clone).visible and _xxi110_body(marker).visible
		and _xxi110_body(parted).visible and bare_body.visible)
	bound.set_active(false)
	h.check("xxi110.inactive_again", not box_sibling.visible and box_body.visible)
	built.free()
	h.equal("xxi110.freed_with_the_scenery", bound.prop_model_count(), 0)
	# 3. Handed over after the build (the mission's first build comes before the look), then an insertion, then removals.
	var late: Scenery = Scenery.new()
	late.build(document, geometry, textures)
	box = _xxi110_first(late.objects_on(row + 3))
	box_body = _xxi110_body(box)
	bare = _xxi110_first(late.objects_on(row + 7))
	h.check("xxi110.no_set_only_the_tag", late.xxi_materials == null and box_body != null
		and box_body.has_meta(XxiMaterials.PROP_MODEL_META) and _xxi110_sibling(box) == null
		and box.get_child_count() == 1 and box_body.visible and _xxi110_body(bare).visible
		and _xxi110_sibling(bare) == null and bound.prop_model_count() == 0)
	bound.set_active(true)
	h.check("xxi110.no_set_active_look_changes_nothing", box_body.visible and _xxi110_sibling(box) == null)
	bound.set_active(false)
	h.equal("xxi110.handover_counts", late.set_xxi_materials(bound), 1)
	box_sibling = _xxi110_sibling(box)
	h.check("xxi110.handover_attaches", late.xxi_materials == bound and box_sibling != null and not box_sibling.visible
		and box_body.visible and bound.prop_model_count() == 1 and _xxi110_sibling(bare) == null)
	h.check("xxi110.handover_twice_keeps_one", late.set_xxi_materials(bound) == 1 and box.get_child_count() == 2
		and bound.prop_model_count() == 1)
	h.check("xxi110.insert_places", late.insert_object("A_BOX.3DI", Vector3i(13 * field, 4 * field, 0), 0))
	var inserted: Node3D = _xxi110_first(late.objects_on(row + 13))
	var inserted_body: MeshInstance3D = _xxi110_body(inserted)
	var inserted_sibling: MeshInstance3D = _xxi110_sibling(inserted)
	h.check("xxi110.place_after_handover_attaches", inserted_body != null and inserted_sibling != null
		and inserted_body.has_meta(XxiMaterials.PROP_MODEL_META) and not inserted_sibling.visible and inserted_body.visible
		and bound.prop_model_count() == 2)
	bound.set_active(true)
	h.check("xxi110.both_follow_the_look", box_sibling.visible and not box_body.visible and inserted_sibling.visible
		and not inserted_body.visible)
	bound.set_active(false)
	h.equal("xxi110.remove_frees_a_pair", [late.remove_objects(row + 3), bound.prop_model_count()], [1, 1])
	h.equal("xxi110.remove_frees_the_other", [late.remove_objects(row + 13), bound.prop_model_count()], [1, 0])
	h.equal("xxi110.removed_leave_the_rest", late.object_count(), 2)
	h.check("xxi110.handover_null_clears", late.set_xxi_materials(null) == 0 and late.xxi_materials == null)
	late.free()
	# 4. `--xxi-off=propmdl`: every special object stays the 1997 model.
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=" + XxiMaterials.OFF_PROP_MODELS]))
	var parsed_off: PackedStringArray = parsed["off"]
	var off_set: XxiMaterials = XxiMaterials.create(dir, bind_root, textures, "T00", parsed_off)
	var off_built: Scenery = Scenery.new()
	off_built.xxi_materials = off_set
	off_built.build(document, geometry, textures)
	off_set.set_active(true)
	var all_1997: bool = true
	for column: int in [3, 5, 7]:
		var special: Node3D = _xxi110_first(off_built.objects_on(row + column))
		var special_body: MeshInstance3D = _xxi110_body(special)
		all_1997 = all_1997 and special_body != null and special_body.visible and _xxi110_sibling(special) == null
	h.check("xxi110.off_leaves_the_1997", all_1997 and not off_set.lists_prop_model("A_BOX.3DI")
		and off_set.prop_model_count() == 0 and off_built.set_xxi_materials(off_set) == 0)
	off_built.free()
	_xxi110_state(h, bound, textures, geometry, document)
	bind_root.free()
	for path: String in ["a.png", "n.png", "box.glb", "materials.json"]:
		var _gone: Error = DirAccess.remove_absolute(dir + "/" + path)
	var _dir_gone: Error = DirAccess.remove_absolute(dir)


## Sprint 110, the bookkeeping the `model_xxi` sibling must not touch: the same document on a [Scenery] with the
## set and one without counts, poses, lists and saves identically; the sibling stays a child of the object a shift
## or a move carries; a rebuild of the same instance leaves one sibling per recorded object and no stale pair.
func _xxi110_state(h: TestHarness, bound: XxiMaterials, textures: Dictionary, geometry: Dictionary,
		document: Dictionary) -> void:
	var field: int = WorldSpace.WORLD_UNITS_PER_FIELD
	var row: int = 4 * 20
	var with_set: Scenery = Scenery.new()
	with_set.xxi_materials = bound
	with_set.build(document, geometry, textures)
	var plain: Scenery = Scenery.new()
	plain.build(document, geometry, textures)
	bound.set_active(true)
	var at: Vector3i = Vector3i(13 * field, 4 * field, 0)
	h.check("xxi110.state_insert_both", with_set.insert_object("A_BOX.3DI", at, 0) and plain.insert_object("A_BOX.3DI", at, 0))
	var same_lists: bool = true
	for column: int in range(0, 20):
		var with_names: Array[String] = []
		var plain_names: Array[String] = []
		for node: Variant in with_set.instances_on(row + column):
			var instance: Node3D = node
			with_names.append(str(instance.name))
		for node: Variant in plain.instances_on(row + column):
			var instance: Node3D = node
			plain_names.append(str(instance.name))
		same_lists = same_lists and with_names == plain_names \
			and with_set.objects_on(row + column).size() == plain.objects_on(row + column).size() \
			and with_set.clones_on(row + column).size() == plain.clones_on(row + column).size() \
			and with_set.object_origins(row + column) == plain.object_origins(row + column)
	h.check("xxi110.state_lists_equal", same_lists and bound.prop_model_count() == 2)
	h.check("xxi110.state_counts_equal", with_set.object_count() == plain.object_count()
		and with_set.built_count() == plain.built_count() and with_set.removed_count() == plain.removed_count()
		and with_set.get_child_count() == plain.get_child_count())
	h.equal("xxi110.state_pose_record_equal", JSON.stringify(with_set.pose_record()), JSON.stringify(plain.pose_record()))
	# The sibling goes with the object a shift and a move carry.
	var box: Node3D = _xxi110_first(with_set.objects_on(row + 3))
	var box_body: MeshInstance3D = _xxi110_body(box)
	var box_sibling: MeshInstance3D = _xxi110_sibling(box)
	var from: Vector3 = box.transform.origin
	var shifted: int = with_set.shift_objects(PackedInt32Array([row + 3]), Vector3i(0, field, 0))
	var by_shift: Vector3 = WorldSpace.to_godot(0, field, 0)
	h.check("xxi110.state_shift_carries_the_sibling", shifted == 1 and box_sibling.get_parent() == box
		and box.transform.origin.is_equal_approx(from + by_shift) and _xxi110_sibling(box) == box_sibling
		and (box.transform * box_sibling.transform).is_equal_approx(box.transform * box_body.transform)
		and box_sibling.visible and not box_body.visible, str(box.transform.origin))
	var moved: int = with_set.move_objects({}, PackedInt32Array([row + 3]), 2, 0)
	var by_move: Vector3 = WorldSpace.to_godot(2 * field, 0, 0)
	h.check("xxi110.state_move_carries_the_sibling", moved == 1 and with_set.objects_on(row + 5).has(box)
		and not with_set.objects_on(row + 3).has(box) and box_sibling.get_parent() == box
		and box.transform.origin.is_equal_approx(from + by_move)
		and (box.transform * box_sibling.transform).is_equal_approx(box.transform * box_body.transform)
		and bound.prop_model_count() == 2, str(box.transform.origin))
	var record_moves: Array = with_set.pose_record()["moves"]
	h.check("xxi110.state_move_is_in_the_record", JSON.stringify(with_set.pose_record()) != JSON.stringify(plain.pose_record())
		and record_moves == [[row + 3, 2, 0]], str(record_moves))
	bound.set_active(false)
	with_set.free()
	plain.free()
	h.equal("xxi110.state_freed_pairs_pruned", bound.prop_model_count(), 0)
	# A rebuild of the same instance: one sibling per recorded object, the old pairs pruned.
	var again: Scenery = Scenery.new()
	again.xxi_materials = bound
	var one_each: bool = true
	var counts: Array[int] = []
	for pass_index: int in range(3):
		again.build(document, geometry, textures)
		var siblings: int = 0
		for column: int in [3, 5, 7]:
			var special: Node3D = _xxi110_first(again.objects_on(row + column))
			var made: int = 0
			for child: Node in special.get_children():
				if child.name == StringName(XxiMaterials.PROP_MODEL_NODE):
					made += 1
			siblings += made
			one_each = one_each and made <= 1 and special.get_child_count() == (2 if made == 1 else (2 if column == 5 else 1))
		counts.append(siblings)
		one_each = one_each and again.object_count() == 3 and bound.prop_model_count() == 1
	h.check("xxi110.state_rebuild_one_sibling_each", one_each and counts == [1, 1, 1], str(counts))
	again.free()
	h.equal("xxi110.state_rebuild_freed", bound.prop_model_count(), 0)


## Sprint 71: [method XxiMaterials.dress_model], the material set on a unit type's own model (a barrel, the case):
## the page and scenery forms bound as the model is built, switched with the look, a layered entry and a page
## without an entry left alone, a dressed face dropped when its model is freed, [method UnitsView.set_xxi_materials]
## dressing the models already built, and the `--xxi-off=` part.
func _check_xxi_sprint71(h: TestHarness) -> void:
	var dir: String = "user://test_mesh_xxi71"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var masks: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	masks.fill(Color8(200, 230, 0, 100))
	var _saved_m: Error = masks.save_png(dir + "/m.png")
	var file: FileAccess = FileAccess.open(dir + "/materials.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"r9": {
		"textures/T00/crate.png": {"form": "scenery", "layers": {"page": {"files": {"masks": "m.png"}}},
			"grade": {"value": 0.6, "lamp_lift": 0.5}},
		"textures/T00/drum.png": {"grade": {"value": 0.5}},
		"textures/T00/floor.png": {"layers": {"page": {"files": {"normal": "m.png"}}}}}}))
	file.close()
	var picture: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	picture.fill(Color8(40, 50, 60))
	var plain: Dictionary = {}
	var names: Dictionary = {}
	for id: int in range(4):
		plain[id] = ImageTexture.create_from_image(picture)
		names[["crate", "drum", "floor", "other"][id]] = id
	var textures: Dictionary = {MeshBuilder.PLAIN: plain, MeshBuilder.KEYED: {}, MeshBuilder.SOURCES: {},
		MeshBuilder.BY_NAME: names, MeshBuilder.SAMPLING: 2}
	var scenery: Node3D = Node3D.new()
	var bound: XxiMaterials = XxiMaterials.create(dir, scenery, textures, "T00")
	h.equal("xxi71.scenery_binds_nothing_here", bound.bound_count(), 0)
	var crate: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures, Vector3.ZERO)
	var drum: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 1, textures, Vector3.ZERO)
	var floor_quad: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 2, textures, Vector3.ZERO)
	var other: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 3, textures, Vector3.ZERO)
	var crate_face: ShaderMaterial = crate.get_active_material(0) as ShaderMaterial
	var drum_face: ShaderMaterial = drum.get_active_material(0) as ShaderMaterial
	var floor_face: ShaderMaterial = floor_quad.get_active_material(0) as ShaderMaterial
	var other_face: ShaderMaterial = other.get_active_material(0) as ShaderMaterial
	var own: Shader = crate_face.shader
	h.equal("xxi71.dressed_counts", [bound.dress_model(crate), bound.dress_model(drum),
		bound.dress_model(floor_quad), bound.dress_model(other), bound.dress_model(null)], [1, 1, 0, 0, 0])
	h.check("xxi71.inactive_untouched", crate_face.shader == own and drum_face.shader == own
		and bound.model_face_count() == 2)
	bound.set_active(true)
	var crate_masks: Texture2D = crate_face.get_shader_parameter(&"xxi_page_masks")
	h.check("xxi71.active_scenery_form", crate_face.shader != own
		and crate_face.shader.code.contains("#define XXI_SCENERY")
		and crate_face.shader.code.contains("#define XXI_HAS_PAGE_MASKS")
		and crate_masks != null and is_equal_approx(DictRead.as_float(
			crate_face.get_shader_parameter(&"xxi_grade_lamp_lift")), 0.5)
		and crate_face.next_pass == null)
	h.check("xxi71.active_page_form", drum_face.shader != own
		and drum_face.shader.code.contains("#define XXI_GRADE") and drum_face.shader.code.contains(own.code)
		and is_equal_approx(DictRead.as_float(drum_face.get_shader_parameter(&"xxi_grade_value")), 0.5))
	h.check("xxi71.layered_and_unlisted_left_alone", floor_face.shader == own and other_face.shader == own)
	# A model built while the look is active is drawn with its entry at once, sharing the variant.
	var late: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures, Vector3.ZERO)
	var late_face: ShaderMaterial = late.get_active_material(0) as ShaderMaterial
	h.check("xxi71.built_while_active", bound.dress_model(late) == 1 and late_face.shader == crate_face.shader)
	bound.set_active(false)
	h.check("xxi71.inactive_own_shader", crate_face.shader == own and drum_face.shader == own
		and late_face.shader == own)
	# The rebuild frees the model: its face is dropped, the others stay switched.
	late.free()
	late_face = null
	h.equal("xxi71.freed_model_dropped", bound.model_face_count(), 2)
	bound.set_active(true)
	h.check("xxi71.switch_after_a_free", crate_face.shader != own)
	bound.set_active(false)
	# The units' view dresses the models it has already built (the mission's first build precedes the look).
	var units: UnitsView = UnitsView.new()
	var node: Node3D = Node3D.new()
	node.name = "unit_0"
	var model: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 1, textures, Vector3.ZERO)
	model.name = "model"
	node.add_child(model)
	units.add_child(node)
	h.equal("xxi71.units_dress_built_models", [units.set_xxi_materials(bound), units.set_xxi_materials(null)],
		[1, 0])
	units.free()
	# No readable set: nothing to bind.
	var none: XxiMaterials = XxiMaterials.create(dir + "/nothing", scenery, textures, "T00")
	var spare: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures, Vector3.ZERO)
	h.equal("xxi71.no_set_no_dress", none.dress_model(spare), 0)
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=" + XxiMaterials.OFF_MODELS]))
	var parsed_off: PackedStringArray = parsed["off"]
	var parsed_unknown: PackedStringArray = parsed["unknown"]
	h.check("xxi71.off_part_known", XxiLighting.OFF_PARTS.has(XxiMaterials.OFF_MODELS)
		and parsed_off.has(XxiMaterials.OFF_MODELS) and parsed_unknown.is_empty())
	# Main's hand-over: the set, unless the part is off or there is no set.
	h.check("xxi71.main_hands_the_set_over", SliceMain.xxi_model_materials(bound, PackedStringArray()) == bound
		and SliceMain.xxi_model_materials(bound, parsed_off) == null
		and SliceMain.xxi_model_materials(null, PackedStringArray()) == null)
	for instance: MeshInstance3D in [crate, drum, floor_quad, other, spare]:
		instance.free()
	scenery.free()
	for path: String in [dir + "/m.png", dir + "/materials.json"]:
		var _gone: Error = DirAccess.remove_absolute(path)
	var _dir_gone: Error = DirAccess.remove_absolute(dir)


## A found lamp for the caps' checks: `colour`, `intensity`, `reach`, at `at`.
func _xxi_found(at: Vector3, colour: Color, intensity: float, reach: float) -> XxiLighting.Lamp:
	var lamp: XxiLighting.Lamp = XxiLighting.Lamp.new()
	lamp.position = at
	lamp.colour = colour
	lamp.intensity = intensity
	lamp.radius = reach
	lamp.saturation = 0.3
	return lamp


## Sprint 24: the caps on the lamps found in the level data
## ([method XxiLighting.cap_found]): which lamps they take, the strength and
## reach limits, the shared budget at each lamp's own place, the dark rest,
## the fixed order; signals, cold lamps, high spills and added lamps untouched.
func _check_xxi_caps(h: TestHarness) -> void:
	var warm: Color = XxiLighting.PRACTICAL
	var cold: Color = XxiLighting.LIGHT_DESIGN["haldach"]
	h.equal("xxi.cap.falloff_at_the_lamp", XxiLighting.pool_falloff(0.0, 4.0), 1.0)
	h.equal("xxi.cap.falloff_at_the_reach", XxiLighting.pool_falloff(4.0, 4.0), 0.0)
	h.check("xxi.cap.falloff_halfway", is_equal_approx(XxiLighting.pool_falloff(2.0, 4.0), 0.5))
	var low: XxiLighting.Lamp = _xxi_found(Vector3(0.0, 2.0, 0.0), warm, 3.0, 6.0)
	h.check("xxi.cap.kind_warm_low", XxiLighting.capped_kind(low, 0.0))
	h.check("xxi.cap.kind_measured_from_the_floor", not XxiLighting.capped_kind(low, -2.0)
		and XxiLighting.capped_kind(low, 1.8))
	var added: XxiLighting.Lamp = _xxi_found(Vector3(0.0, 2.0, 0.0), warm, 3.0, 6.0)
	added.added = true
	var signal_lamp: XxiLighting.Lamp = _xxi_found(Vector3(0.0, 2.0, 0.0), Color(1.0, 0.05, 0.03), 3.0, 6.0)
	signal_lamp.saturation = 0.9
	var cold_lamp: XxiLighting.Lamp = _xxi_found(Vector3(0.0, 2.0, 0.0), cold, 3.0, 6.0)
	var high: XxiLighting.Lamp = _xxi_found(Vector3(0.0, 9.0, 0.0), warm, 3.0, 6.0)
	for pair: Array in [["added", added], ["signal", signal_lamp], ["cold", cold_lamp], ["high", high]]:
		var lamp: XxiLighting.Lamp = pair[1]
		h.check("xxi.cap.kind_not_%s" % str(pair[0]), not XxiLighting.capped_kind(lamp, 0.0))
	var lamps: Array[XxiLighting.Lamp] = [added, signal_lamp, cold_lamp, high, low]
	var darkened: int = XxiLighting.cap_found(lamps, 0.0)
	h.equal("xxi.cap.none_dark", darkened, 0)
	h.check("xxi.cap.strength_and_reach", is_equal_approx(low.intensity, XxiLighting.FOUND_WARM_MAX)
		and is_equal_approx(low.radius, XxiLighting.FOUND_WARM_REACH), "%s %s" % [low.intensity, low.radius])
	var untouched: bool = true
	for lamp: XxiLighting.Lamp in [added, signal_lamp, cold_lamp, high]:
		untouched = untouched and lamp.intensity == 3.0 and lamp.radius == 6.0 and not lamp.dark
	h.check("xxi.cap.others_untouched", untouched)
	# The budget: a second panel 1 m off the first takes what the first leaves of
	# FOUND_WARM_SUM there; one beyond the first's reach takes its full cap; one
	# on top of two others is left dark.
	var first: XxiLighting.Lamp = _xxi_found(Vector3(0.0, 2.0, 0.0), warm, 2.0, 5.0)
	var second: XxiLighting.Lamp = _xxi_found(Vector3(1.0, 2.0, 0.0), warm, 1.5, 5.0)
	var far: XxiLighting.Lamp = _xxi_found(Vector3(10.0, 2.0, 0.0), warm, 1.0, 5.0)
	var third: XxiLighting.Lamp = _xxi_found(Vector3(0.5, 2.0, 0.0), warm, 1.0, 5.0)
	var row: Array[XxiLighting.Lamp] = [third, far, second, first]
	var dark_count: int = XxiLighting.cap_found(row, 0.0)
	var left: float = XxiLighting.FOUND_WARM_SUM - XxiLighting.FOUND_WARM_MAX \
		* XxiLighting.pool_falloff(1.0, XxiLighting.FOUND_WARM_REACH)
	h.check("xxi.cap.budget_shared", is_equal_approx(first.intensity, XxiLighting.FOUND_WARM_MAX)
		and is_equal_approx(second.intensity, minf(XxiLighting.FOUND_WARM_MAX, left)),
		"%s %s (left %s)" % [first.intensity, second.intensity, left])
	h.check("xxi.cap.far_lamp_whole", is_equal_approx(far.intensity, 1.0))
	h.check("xxi.cap.crowded_lamp_dark", third.dark and third.intensity == 0.0 and dark_count == 1,
		"%s %s %d" % [third.dark, third.intensity, dark_count])
	# The same lamps in another order come out the same (strongest first, then by place).
	var again: Array[XxiLighting.Lamp] = [_xxi_found(Vector3(1.0, 2.0, 0.0), warm, 1.5, 5.0),
		_xxi_found(Vector3(0.0, 2.0, 0.0), warm, 2.0, 5.0)]
	var _none: int = XxiLighting.cap_found(again, 0.0)
	h.check("xxi.cap.order_is_fixed", is_equal_approx(again[0].intensity, second.intensity)
		and is_equal_approx(again[1].intensity, first.intensity))
	var tie: Array[XxiLighting.Lamp] = [_xxi_found(Vector3(0.0, 2.0, 0.0), warm, 1.0, 5.0),
		_xxi_found(Vector3(0.5, 2.0, 0.0), warm, 1.0, 5.0)]
	var _tied: int = XxiLighting.cap_found(tie, 0.0)
	h.check("xxi.cap.tie_by_place", is_equal_approx(tie[0].intensity, 1.0) and tie[1].intensity < 1.0)
	# What the caps mean downstream: a dark lamp leaves the table's candidates; a
	# capped (or dark, or signal) lamp never takes a real light; an added lamp
	# takes one only with its `shadow` flag; the ground is the map's floor.
	var lit: Array[XxiLighting.Lamp] = XxiLighting.lit_lamps(row)
	h.check("xxi.cap.dark_leaves_the_table", lit.size() == 3 and not lit.has(third) and lit[0] == far)
	var fill: XxiLighting.Lamp = _xxi_found(Vector3(0.0, 2.0, 0.0), warm, 1.0, 5.0)
	fill.added = true
	fill.shadow = false
	var practical: XxiLighting.Lamp = _xxi_found(Vector3(0.0, 2.0, 0.0), warm, 4.0, 5.0)
	practical.added = true
	h.check("xxi.cap.real_light_rule", not XxiLighting.takes_real_light(first, 0.0)
		and not XxiLighting.takes_real_light(third, 0.0) and not XxiLighting.takes_real_light(signal_lamp, 0.0)
		and XxiLighting.takes_real_light(high, 0.0) and XxiLighting.takes_real_light(cold_lamp, 0.0)
		and XxiLighting.takes_real_light(practical, 0.0) and not XxiLighting.takes_real_light(fill, 0.0))
	h.equal("xxi.cap.ground_is_the_floor", XxiLighting.ground_of(Vector3(3.0, 1.8, -2.0), {"floor_y": 0.0}),
		Vector3(3.0, 0.0, -2.0))
	h.equal("xxi.cap.ground_without_floor", XxiLighting.ground_of(Vector3(3.0, 1.8, -2.0), {"floor_y": null}),
		Vector3(3.0, 1.8, -2.0))


## Sprint 63: a lamp's `shape` and `pool`, the file's `select`, the shape row,
## the shaders' matching numbers, and the `select: view` table (footprint,
## choice, hysteresis, fades).
func _check_xxi_sprint63(h: TestHarness) -> void:
	# The shape: defaults are today's values; given keys are kept; refusals by name.
	var today: Vector4 = Vector4(0.0, XxiLighting.REAL_DECAY, XxiLighting.SHAPE_SPILL_RADIUS,
		XxiLighting.SHAPE_WASH_SPREAD)
	var plain: Dictionary = DictRead.as_dict(XxiLighting.read_shape({}))
	var plain_shape: Vector4 = plain.get("shape", Vector4.ONE)
	h.check("xxi63.shape.empty_is_today", plain_shape == today and not DictRead.as_bool(plain.get("shaped", true))
		and is_equal_approx(DictRead.as_float(plain.get("spill_gain", 0.0)), 1.0), str(plain))
	var given: Dictionary = DictRead.as_dict(XxiLighting.read_shape({"falloff": 2, "decay": 0.8, "spill_radius": 0.7,
		"spill_gain": 0.5, "wash_spread": 0.1}))
	var given_shape: Vector4 = given.get("shape", Vector4.ZERO)
	h.check("xxi63.shape.given", given_shape == Vector4(2.0, 0.8, 0.7, 0.1)
		and DictRead.as_bool(given.get("shaped", false))
		and is_equal_approx(DictRead.as_float(given.get("spill_gain", 0.0)), 0.5), str(given))
	var gain_only: Dictionary = DictRead.as_dict(XxiLighting.read_shape({"spill_gain": 0.5}))
	h.check("xxi63.shape.gain_alone_is_not_shaped", gain_only.has("shaped")
		and not DictRead.as_bool(gain_only["shaped"]))
	var refused: Dictionary = {"not_object": 3, "unknown_key": {"soft": 1.0}, "falloff_low": {"falloff": 0.1},
		"decay_high": {"decay": 9.0}, "radius_text": {"spill_radius": "far"}, "gain_nan": {"spill_gain": NAN},
		"spread_bool": {"wash_spread": true}}
	for name: String in refused:
		h.check("xxi63.shape.refuse_%s" % name, XxiLighting.read_shape(refused[name]) is String)
	var lamp: Dictionary = {"name": "s", "at": [1.0, 3.2, 0.7], "out": [0.0, 0.0, -1.0], "intensity": 2.6,
		"reach": 4.5, "size": 0.09}
	var file: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA, "select": "view",
		"lamps": [_merged(lamp, {"shape": {"falloff": 2.0, "spill_gain": 0.25}, "pool": true}),
			_merged(lamp, {"name": "plain"}), _merged(lamp, {"name": "bad pool", "pool": "yes"}),
			_merged(lamp, {"name": "bad", "shape": {"decay": -1.0}})]})
	var read: Array = DictRead.as_array(file["lamps"])
	# The file's reason is its last refusal's (as for every refusal of read_light_file).
	h.check("xxi63.file.kept_and_told", read.size() == 2 and DictRead.as_string(file["select"]) == "view"
		and DictRead.as_string(file["reason"]).contains("lamp `bad`: `shape.decay`"), str(file["reason"]))
	var bad_pool: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"lamps": [_merged(lamp, {"pool": 1})]})
	var spill_no_fixture: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"lamps": [_merged(lamp, {"fixture": false, "shape": {"spill_gain": 0.5}})]})
	h.check("xxi63.file.spill_without_fixture_told", DictRead.as_array(spill_no_fixture["lamps"]).size() == 1
		and DictRead.as_string(spill_no_fixture["reason"]).contains("without a fixture"), str(spill_no_fixture["reason"]))
	var zones_broken: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"select": "view", "lamps": [lamp], "wet_zones": 3})
	h.equal("xxi63.select.kept_when_zones_refused", DictRead.as_string(zones_broken.get("select", "")), "view")
	h.check("xxi63.file.pool_not_boolean", DictRead.as_array(bad_pool["lamps"]).is_empty()
		and DictRead.as_string(bad_pool["reason"]).contains("`pool` must be true or false"), str(bad_pool["reason"]))
	if read.size() == 2:
		var shaped: XxiLighting.Lamp = read[0]
		var other: XxiLighting.Lamp = read[1]
		h.check("xxi63.file.shape_and_pool", shaped.shaped and shaped.pool_kind and shaped.shape.x == 2.0
			and is_equal_approx(shaped.spill_gain, 0.25) and not other.shaped and not other.pool_kind
			and other.shape == today)
		# The rows: a shaped lamp's radiance is negative and its shape fills row SHAPE_ROW; a plain lamp's rows
		# are what they were.
		var lighting: XxiLighting = XxiLighting.new()
		lighting._table = Image.create_empty(XxiLighting.TABLE_LIMIT, XxiLighting.TABLE_ROWS, false,
			Image.FORMAT_RGBAF)
		lighting._write_row(0, shaped)
		lighting._write_row(1, other, 0.5)
		var radiance: float = XxiLighting.LAMP_RADIANCE / (0.09 * 0.09)
		h.check("xxi63.row.shaped", is_equal_approx(lighting._table.get_pixel(0, 2).g, -radiance)
			and lighting._table.get_pixel(0, XxiLighting.SHAPE_ROW) == Color(2.0, XxiLighting.REAL_DECAY,
				XxiLighting.SHAPE_SPILL_RADIUS, XxiLighting.SHAPE_WASH_SPREAD), str(lighting._table.get_pixel(0, 2)))
		h.check("xxi63.row.plain", is_equal_approx(lighting._table.get_pixel(1, 2).g, radiance)
			and lighting._table.get_pixel(1, XxiLighting.SHAPE_ROW) == Color(0, 0, 0, 0))
		h.check("xxi63.row.fade_scales_the_colour", is_equal_approx(lighting._table.get_pixel(1, 1).r,
			other.colour.r * other.intensity * 0.5) and is_equal_approx(lighting._table.get_pixel(1, 1).a, 1.0))
		lighting.free()
	var no_select: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [lamp]})
	h.equal("xxi63.select.default_nearest", DictRead.as_string(no_select["select"]), XxiLighting.SELECT_NEAREST)
	var bad_select: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA, "select": "all",
		"lamps": [lamp]})
	h.check("xxi63.select.refused_kept_nearest", DictRead.as_string(bad_select["select"]) == XxiLighting.SELECT_NEAREST
		and DictRead.as_string(bad_select["reason"]).contains("`select`")
		and DictRead.as_array(bad_select["lamps"]).size() == 1)
	h.check("xxi63.shape.row_in_the_table", XxiLighting.SHAPE_ROW < XxiLighting.TABLE_ROWS
		and XxiLighting.SHAPE_ROW > XxiLighting.SPILL_EDGE_ROW)
	# The shaders read the same row and start from the same defaults.
	var scene: String = FileAccess.get_file_as_string("res://game/shaders/scene.gdshaderinc")
	var fx: String = FileAccess.get_file_as_string("res://game/fx/shaders/xxi_fx_light.gdshaderinc")
	var units: String = FileAccess.get_file_as_string("res://game/charisma/xxi_unit_lamps.gdshader")
	h.check("xxi63.shader.scene_row_and_defaults",
		scene.contains("const int XXI_SHAPE_ROW = %d;" % XxiLighting.SHAPE_ROW)
		and scene.contains("const float XXI_SPILL_RADIUS = %s;" % str(XxiLighting.SHAPE_SPILL_RADIUS))
		and scene.contains("const float XXI_WASH_SPREAD = %s;" % str(XxiLighting.SHAPE_WASH_SPREAD)))
	h.check("xxi63.shader.fx_and_units_row", fx.contains("ivec2(i, %d)" % XxiLighting.SHAPE_ROW)
		and units.contains("ivec2(i, %d)" % XxiLighting.SHAPE_ROW)
		and units.contains("const float REAL_DECAY = %s;" % str(XxiLighting.REAL_DECAY)))
	# The footprint: a camera 10 m up looking straight down through four corner rays 45 degrees off: +-10 m.
	var down: PackedVector3Array = PackedVector3Array([Vector3(-1.0, -1.0, -1.0).normalized(),
		Vector3(1.0, -1.0, -1.0).normalized(), Vector3(1.0, -1.0, 1.0).normalized(), Vector3(-1.0, -1.0, 1.0).normalized()])
	var square: PackedVector2Array = XxiLighting.floor_footprint(Vector3(0.0, 10.0, 0.0), down, 0.0)
	var corners_ok: bool = square.size() == 4
	for corner: Vector2 in square:
		corners_ok = corners_ok and is_equal_approx(absf(corner.x), 10.0) and is_equal_approx(absf(corner.y), 10.0)
	h.check("xxi63.view.footprint_straight_down", corners_ok, str(square))
	var level: PackedVector2Array = XxiLighting.floor_footprint(Vector3(0.0, 10.0, 0.0), PackedVector3Array([
		Vector3(-0.5, 0.0, -1.0).normalized(), Vector3(0.5, 0.0, -1.0).normalized(), Vector3(0.5, 0.2, -1.0).normalized(),
		Vector3(-0.5, -0.01, -1.0).normalized()]), 0.0)
	var far_ok: bool = true
	for corner: Vector2 in level:
		far_ok = far_ok and Vector2(corner.x, corner.y).length() <= XxiLighting.SELECT_FAR + 1e-3
	h.check("xxi63.view.footprint_level_ends_far", far_ok, str(level))
	h.equal("xxi63.view.gap_inside", XxiLighting.footprint_gap(Vector2(3.0, -4.0), square), 0.0)
	h.check("xxi63.view.gap_outside", is_equal_approx(XxiLighting.footprint_gap(Vector2(13.0, 0.0), square), 3.0))
	h.equal("xxi63.view.gap_no_footprint", XxiLighting.footprint_gap(Vector2.ZERO, PackedVector2Array()), INF)
	# The choice: the real light's lamp first, then by weight (a file's lamp counts SELECT_ADDED times), then
	# the lamps whose reach falls short of the floor seen; the limit holds; the same answer every time.
	var eye: Vector3 = Vector3(0.0, 10.0, 0.0)
	var drawn: XxiLighting.Lamp = _xxi_found(Vector3(30.0, 3.0, 0.0), XxiLighting.PRACTICAL, 1.0, 3.0)
	drawn.folded = true
	var strong: XxiLighting.Lamp = _xxi_found(Vector3(2.0, 3.0, 0.0), XxiLighting.PRACTICAL, 1.2, 3.5)
	var weak: XxiLighting.Lamp = _xxi_found(Vector3(-2.0, 3.0, 0.0), XxiLighting.PRACTICAL, 0.5, 3.5)
	var file_lamp: XxiLighting.Lamp = _xxi_found(Vector3(0.0, 3.0, 3.0), XxiLighting.PRACTICAL, 0.5, 3.5)
	file_lamp.added = true
	var outside: XxiLighting.Lamp = _xxi_found(Vector3(20.0, 3.0, 0.0), XxiLighting.PRACTICAL, 5.0, 3.0)
	var further: XxiLighting.Lamp = _xxi_found(Vector3(40.0, 3.0, 0.0), XxiLighting.PRACTICAL, 5.0, 3.0)
	var lit: Array[XxiLighting.Lamp] = [further, outside, weak, file_lamp, strong, drawn]
	var chosen: Array[XxiLighting.Lamp] = XxiLighting.choose_table(lit, square, eye, {}, 8)
	h.check("xxi63.view.order", _same_lamps(chosen, [drawn, file_lamp, strong, weak, outside, further]),
		str(chosen.map(func(l: XxiLighting.Lamp) -> int: return lit.find(l))))
	var three: Array[XxiLighting.Lamp] = XxiLighting.choose_table(lit, square, eye, {}, 3)
	h.check("xxi63.view.limit", _same_lamps(three, [drawn, file_lamp, strong]))
	var twin: XxiLighting.Lamp = _xxi_found(Vector3(-2.0, 3.0, 0.0), XxiLighting.PRACTICAL, 0.55, 3.5)
	var pair: Array[XxiLighting.Lamp] = [weak, twin]
	h.check("xxi63.view.hysteresis", _same_lamps(XxiLighting.choose_table(pair, square, eye, {}, 1), [twin])
		and _same_lamps(XxiLighting.choose_table(pair, square, eye, {weak: true}, 1), [weak]))
	var again: Array[XxiLighting.Lamp] = XxiLighting.choose_table(lit, square, eye, {}, 8)
	h.check("xxi63.view.same_every_time", _same_lamps(again, chosen))
	# The fades: a leaving lamp fades out and frees its slot; a chosen lamp waits only while the table is full,
	# then takes the freed slot and fades in.
	var table: XxiLighting = XxiLighting.new()
	table._select = XxiLighting.SELECT_VIEW
	table._table = Image.create_empty(XxiLighting.TABLE_LIMIT, XxiLighting.TABLE_ROWS, false, Image.FORMAT_RGBAF)
	table._table_lamps.assign([strong])
	table._fades = {strong: [1.0, 0.0]}
	for i: int in range(XxiLighting.TABLE_LIMIT - 1):
		var filler: XxiLighting.Lamp = _xxi_found(Vector3(float(i), 3.0, 0.0), XxiLighting.PRACTICAL, 1.0, 3.0)
		table._table_lamps.append(filler)
		table._fades[filler] = [1.0, 1.0]
	table._queue.assign([file_lamp])
	var moved: bool = table._step_fades(XxiLighting.SELECT_FADE * 0.5)
	h.check("xxi63.fade.half_way_full_table_waits", moved and is_equal_approx(table._fade_of(strong), 0.5)
		and table._table_lamps.size() == XxiLighting.TABLE_LIMIT and table._queue.size() == 1
		and not table._fades.has(file_lamp))
	var _rest: bool = table._step_fades(XxiLighting.SELECT_FADE * 0.5)
	h.check("xxi63.fade.out_leaves_and_waiting_enters", table._table_lamps.size() == XxiLighting.TABLE_LIMIT
		and table._table_lamps[XxiLighting.TABLE_LIMIT - 1] == file_lamp and is_zero_approx(table._fade_of(file_lamp))
		and table._queue.is_empty() and not table._fades.has(strong))
	h.check("xxi63.fade.then_settles", table._step_fades(XxiLighting.SELECT_FADE)
		and is_equal_approx(table._fade_of(file_lamp), 1.0) and not table._step_fades(XxiLighting.SELECT_FADE))
	table.free()
	_check_xxi_sprint63_admit(h)


## Sprint 217: the light file's `haze` ([method XxiLighting.read_haze]), the `poolx` pool sizes, the far-field map's
## bake/release round trip and the shader globals the map and the haze need. Defaults change nothing.
func _check_xxi_sprint217(h: TestHarness) -> void:
	var absent: Array = XxiLighting.read_haze({})
	h.check("xxi217.haze.absent_is_default", bool(absent[0] == null) and str(absent[1]).is_empty(), str(absent))
	var given: Array = XxiLighting.read_haze({"haze": [0.02, 0.026, 0.02]})
	var given_haze: Vector3 = given[0]
	h.check("xxi217.haze.given", given_haze == Vector3(0.02, 0.026, 0.02) and str(given[1]).is_empty(), str(given))
	var refused: Dictionary = {"four": [0.1, 0.1, 0.1, 0.1], "nan": [NAN, 0.1, 0.1], "high": [1.5, 0.1, 0.1],
		"negative": [-0.1, 0.1, 0.1], "text": "grey", "word": [0.1, "a", 0.1]}
	for name: String in refused:
		var read: Array = XxiLighting.read_haze({"haze": refused[name]})
		h.check("xxi217.haze.refuse_%s" % name, bool(read[0] == null) and str(read[1]).contains("`haze`"), str(read))
	var file: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [],
		"haze": [0.02, 0.026, 0.02]})
	var file_haze: Vector3 = file["haze"]
	h.check("xxi217.haze.in_file", file_haze == Vector3(0.02, 0.026, 0.02), str(file))
	var plain: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": []})
	h.check("xxi217.haze.file_without_is_null", plain.has("haze") and bool(plain["haze"] == null), str(plain))
	var base: PackedStringArray = PackedStringArray()
	var extra: PackedStringArray = PackedStringArray([XxiLighting.PERF_POOL_EXTRA])
	h.check("xxi217.poolx.sizes", XxiLighting.pool_size(extra) == XxiLighting.SHADOWED + XxiLighting.POOL_EXTRA
		and XxiLighting.shadowed_size(extra) == XxiLighting.SHADOWED
		and XxiLighting.pool_size(base) == XxiLighting.SHADOWED, "%d %d" % [XxiLighting.pool_size(extra), XxiLighting.shadowed_size(extra)])
	# The map: a lamp put in, then taken out, leaves the data at zero; put in it lights floor texels and not beyond its reach.
	var table: XxiLighting = XxiLighting.new()
	table._map_lo = Vector2(0.0, 0.0)
	table._map_step = 0.5
	table._map_size = Vector2i(40, 40)
	table._map_data.resize(40 * 40 * 4)
	table._floor_y = 0.0
	var lamp: XxiLighting.Lamp = XxiLighting.Lamp.new()
	lamp.position = Vector3(10.0, 3.0, 10.0)
	lamp.colour = Color(1.0, 0.5, 0.25)
	lamp.radius = 4.0
	lamp.intensity = 2.0
	table._map_toggle(lamp, true)
	var lit: float = 0.0
	for value: float in table._map_data:
		lit += value
	var centre: int = (20 * 40 + 20) * 4
	h.check("xxi217.map.lamp_lights_floor", lit > 0.0 and table._map_data[centre] > table._map_data[centre + 2] * 1.9
		and table._map_data[0] == 0.0, "%f" % lit)
	table._map_toggle(lamp, true)
	var again: float = 0.0
	for value: float in table._map_data:
		again += value
	h.check("xxi217.map.toggle_is_idempotent", is_equal_approx(again, lit))
	var full: float = table._map_data[centre]
	table._map_pixels = table._map_image()
	table._map_texture = ImageTexture.create_from_image(table._map_pixels)
	table._map_lamps.append(lamp)
	table._table_lamps.append(lamp)
	table._fades[lamp] = [0.5, 1.0]
	table._map_sync()
	h.check("xxi217.map.half_fade", is_equal_approx(table._map_data[centre], full * 0.5)
		and absf(table._map_pixels.get_pixel(20, 20).r - full * 0.5) < 0.001)
	table._fades[lamp] = [0.0, 0.0]
	table._map_sync()
	h.check("xxi217.map.zero_fade_restores_pool", is_equal_approx(table._map_data[centre], full))
	table._map_toggle(lamp, false)
	var left: float = 0.0
	for value: float in table._map_data:
		left += absf(value)
	h.check("xxi217.map.round_trip_zero", left < 1e-3, "%f" % left)
	table.free()
	var shader: String = FileAccess.get_file_as_string("res://game/shaders/scene.gdshaderinc")
	var prop_shader: String = FileAccess.get_file_as_string("res://game/shaders/xxi_prop_table.gdshader")
	for global: String in ["xxi_lightmap", "xxi_lightmap_rect", "xxi_lightmap_height", "xxi_haze_colour"]:
		h.check("xxi217.global_" + global, ProjectSettings.has_setting("shader_globals/" + global)
			and shader.contains("global uniform") and shader.contains(global))
	h.check("xxi217.prop_pass_reads_map", prop_shader.contains("global uniform sampler2D xxi_lightmap;")
		and prop_shader.contains("global uniform sampler2D xxi_lamps;"))
	# Sprint 223: the per-world switch.
	h.check("xxi223.far_light.absent_is_off", XxiLighting.read_far_light({}) == [false, ""])
	h.check("xxi223.far_light.true", XxiLighting.read_far_light({"far_light": true}) == [true, ""])
	h.check("xxi223.far_light.false", XxiLighting.read_far_light({"far_light": false}) == [false, ""])
	for bad: Variant in [1, "yes", [true], null]:
		var told: Array = XxiLighting.read_far_light({"far_light": bad})
		h.check("xxi223.far_light.refuse_%s" % str(bad), not DictRead.as_bool(told[0]) and str(told[1]).contains("`far_light`"), str(told))
	var with_far: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [], "far_light": true})
	h.check("xxi223.far_light.in_file", DictRead.as_bool(with_far["far_light"]) and str(with_far["reason"]).is_empty(), str(with_far))
	h.check("xxi223.far_light.file_without_is_off", not DictRead.as_bool(plain["far_light"]))
	var shared_perf: PackedStringArray = PackedStringArray(["pool2u"])
	var with_map: PackedStringArray = XxiLighting.perf_with_far_light(shared_perf)
	h.check("xxi223.far_light.perf_copy", with_map.has(XxiLighting.PERF_LIGHTMAP) and shared_perf.size() == 1
		and not shared_perf.has(XxiLighting.PERF_LIGHTMAP) and XxiLighting.perf_with_far_light(with_map).size() == 2, str(with_map))
	var broken_dir: String = "user://far_light_test"
	DirAccess.make_dir_recursive_absolute(broken_dir)
	var broken_file: FileAccess = FileAccess.open(broken_dir.path_join("_T_BROKEN.json"), FileAccess.WRITE)
	broken_file.store_string("{ not json")
	broken_file.close()
	var list_file: FileAccess = FileAccess.open(broken_dir.path_join("_T_LIST.json"), FileAccess.WRITE)
	list_file.store_string("[1, 2]")
	list_file.close()
	var asked_file: FileAccess = FileAccess.open(broken_dir.path_join("_T_ASKED.json"), FileAccess.WRITE)
	asked_file.store_string('{"schema": "%s", "lamps": [], "far_light": true}' % XxiLighting.LIGHTS_SCHEMA)
	asked_file.close()
	h.check("xxi223.far_light.broken_file_is_off", not XxiLighting.far_light_asked("_T_BROKEN", broken_dir, "")
		and not XxiLighting.far_light_asked("_T_LIST", broken_dir, ""))
	h.check("xxi223.far_light.asked_file_is_on", XxiLighting.far_light_asked("_T_ASKED", broken_dir, ""))
	for leftover: String in ["_T_BROKEN", "_T_LIST", "_T_ASKED"]:
		DirAccess.remove_absolute(broken_dir.path_join(leftover + ".json"))
	DirAccess.remove_absolute(broken_dir)
	h.check("xxi223.table_limit.absent_is_full", XxiLighting.read_table_limit({}) == [XxiLighting.TABLE_LIMIT, ""])
	h.check("xxi223.table_limit.given", XxiLighting.read_table_limit({"table_limit": 12}) == [12, ""]
		and XxiLighting.read_table_limit({"table_limit": 12.0}) == [12, ""] and XxiLighting.read_table_limit({"table_limit": 1}) == [1, ""])
	for bad_limit: Variant in [0, 33, -4, 12.5, "12", [12], null, NAN]:
		var told_limit: Array = XxiLighting.read_table_limit({"table_limit": bad_limit})
		h.check("xxi223.table_limit.refuse_%s" % str(bad_limit), DictRead.as_int(told_limit[0]) == XxiLighting.TABLE_LIMIT
			and str(told_limit[1]).contains("`table_limit`"), str(told_limit))
	var with_limit: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [], "table_limit": 10})
	h.check("xxi223.table_limit.in_file", DictRead.as_int(with_limit["table_limit"]) == 10 and DictRead.as_int(plain["table_limit"]) == XxiLighting.TABLE_LIMIT, str(with_limit))
	# Sprint 223: a table limit below the shader's rows is kept by the hand-over and the fades (a fourth lamp waits).
	var small: XxiLighting = XxiLighting.new()
	small._select = XxiLighting.SELECT_VIEW
	small._table_limit = 3
	small._table = Image.create_empty(XxiLighting.TABLE_LIMIT, XxiLighting.TABLE_ROWS, false, Image.FORMAT_RGBAF)
	var five: Array[XxiLighting.Lamp] = []
	for i: int in range(5):
		five.append(_xxi_found(Vector3(float(i), 3.0, 0.0), XxiLighting.PRACTICAL, 1.0, 3.0))
	small._admit(five.slice(0, 3), true)
	small._admit(five.slice(1, 4), false)
	h.check("xxi223.table_limit.admit_keeps_the_limit", small._table_lamps.size() == 3 and small._queue.size() == 1
		and small._queue[0] == five[3] and small._fade_target(five[0]) == 0.0, "%d %d" % [small._table_lamps.size(), small._queue.size()])
	var _moved: bool = small._step_fades(XxiLighting.SELECT_FADE * 2.0)
	h.check("xxi223.table_limit.fades_keep_the_limit", small._table_lamps.size() == 3 and small._queue.is_empty()
		and small._table_lamps.has(five[3]) and not small._table_lamps.has(five[0]), str(small._table_lamps.size()))
	small.free()
	h.check("xxi223.far_light.no_file_is_off", not XxiLighting.far_light_asked("", "", "") and not XxiLighting.far_light_asked("_C_NONE", "res://nowhere", ""))


## Sprint 64b: the light file's `found` gains ([method XxiLighting.read_found],
## [method XxiLighting.apply_found]) and a lamp's `shadow_first` ([method
## XxiLighting.shadow_order]): defaults change nothing, keys and refusals, which
## lamps are scaled, the order of the real shadowed lights.
func _check_xxi_sprint64b(h: TestHarness) -> void:
	var absent: Array = XxiLighting.read_found({})
	var absent_gains: Vector3 = absent[0]
	h.check("xxi64b.found.absent_is_one", absent_gains == Vector3.ONE and str(absent[1]).is_empty(), str(absent))
	var given: Array = XxiLighting.read_found({"found": {"gain": 0.5, "cold": 0.2}})
	var given_gains: Vector3 = given[0]
	h.check("xxi64b.found.given", given_gains == Vector3(0.5, 0.2, 1.0) and str(given[1]).is_empty(), str(given))
	var empty: Array = XxiLighting.read_found({"found": {}})
	var empty_gains: Vector3 = empty[0]
	h.check("xxi64b.found.empty_object_is_one", empty_gains == Vector3.ONE and str(empty[1]).is_empty(), str(empty))
	var whole: Array = XxiLighting.read_found({"found": {"gain": 2, "warm": 0}})
	var whole_gains: Vector3 = whole[0]
	h.check("xxi64b.found.integers", whole_gains == Vector3(2.0, 1.0, 0.0) and str(whole[1]).is_empty(), str(whole))
	var refused: Dictionary = {"not_object": 3, "unknown_key": {"dim": 0.5}, "negative": {"gain": -0.1},
		"too_high": {"warm": 2.5}, "text": {"cold": "low"}, "nan": {"gain": NAN}, "bool": {"gain": true}}
	for name: String in refused:
		var read: Array = XxiLighting.read_found({"found": refused[name]})
		var read_gains: Vector3 = read[0]
		h.check("xxi64b.found.refuse_%s" % name, read_gains == Vector3.ONE and str(read[1]).contains("`found"),
			str(read))
	var lamp: Dictionary = {"name": "k", "at": [1.0, 12.0, 0.7], "out": [0.0, 0.0, 1.0], "intensity": 9.0,
		"reach": 4.5, "size": 0.3, "fixture": false, "pool": true}
	var file: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"found": {"gain": 0.6, "cold": 0.5},
		"lamps": [_merged(lamp, {"shadow_first": true}), _merged(lamp, {"name": "plain"}),
			_merged(lamp, {"name": "bad", "shadow_first": "yes"})]})
	var read_lamps: Array = DictRead.as_array(file["lamps"])
	var file_gains: Vector3 = file.get("found", Vector3.ZERO)
	h.check("xxi64b.file.found_and_shadow_first", file_gains == Vector3(0.6, 0.5, 1.0)
		and read_lamps.size() == 2 and DictRead.as_string(file["reason"]).contains("`shadow_first` must be"),
		str(file["reason"]))
	if read_lamps.size() == 2:
		var first: XxiLighting.Lamp = read_lamps[0]
		var plain: XxiLighting.Lamp = read_lamps[1]
		h.check("xxi64b.file.shadow_first_kept", first.shadow_first and not plain.shadow_first)
	var unshadowed: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"lamps": [_merged(lamp, {"shadow": false, "shadow_first": true})]})
	h.check("xxi64b.file.shadow_first_without_shadow_told", DictRead.as_array(unshadowed["lamps"]).size() == 1
		and DictRead.as_string(unshadowed["reason"]).contains("does nothing"), str(unshadowed["reason"]))
	var bad_found: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"found": {"gain": 9.0}, "lamps": [lamp]})
	var bad_gains: Vector3 = bad_found.get("found", Vector3.ZERO)
	h.check("xxi64b.file.found_refused_kept_one", bad_gains == Vector3.ONE
		and DictRead.as_array(bad_found["lamps"]).size() == 1
		and DictRead.as_string(bad_found["reason"]).contains("`found.gain`"), str(bad_found["reason"]))
	var zones_broken: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"found": {"gain": 0.5}, "lamps": [lamp], "wet_zones": 3})
	var zones_gains: Vector3 = zones_broken.get("found", Vector3.ZERO)
	h.check("xxi64b.found.kept_when_zones_refused", zones_gains == Vector3(0.5, 1.0, 1.0))
	# apply_found: found lamps only, not signals; cold and warm on top of the gain; ONE touches nothing.
	var cold: XxiLighting.Lamp = _xxi_found(Vector3(0, 15, 0), Color(0.72, 0.84, 1.0), 2.0, 4.5)
	var warm: XxiLighting.Lamp = _xxi_found(Vector3(1, 2, 0), Color(1.0, 0.66, 0.36), 1.0, 3.5)
	var beacon_like: XxiLighting.Lamp = _xxi_found(Vector3(2, 2, 0), Color(1.0, 0.05, 0.05), 1.0, 3.0)
	beacon_like.saturation = 0.95
	var added: XxiLighting.Lamp = _xxi_found(Vector3(3, 2, 0), Color(1.0, 0.6, 0.3), 5.0, 5.0)
	added.added = true
	var all: Array[XxiLighting.Lamp] = [cold, warm, beacon_like, added]
	h.equal("xxi64b.apply.one_is_nothing", XxiLighting.apply_found(all, Vector3.ONE, 0.0), 0)
	h.check("xxi64b.apply.one_untouched", cold.intensity == 2.0 and warm.intensity == 1.0
		and beacon_like.intensity == 1.0 and added.intensity == 5.0)
	h.equal("xxi64b.apply.count", XxiLighting.apply_found(all, Vector3(0.5, 0.2, 1.5), 0.0), 2)
	h.check("xxi64b.apply.values", is_equal_approx(cold.intensity, 0.2) and is_equal_approx(warm.intensity, 0.75)
		and beacon_like.intensity == 1.0 and added.intensity == 5.0,
		"%f %f %f %f" % [cold.intensity, warm.intensity, beacon_like.intensity, added.intensity])
	# The cap still holds a capped kind (found, warm, low) over a gain; a lamp scaled to nothing goes dark.
	var low_warm: XxiLighting.Lamp = _xxi_found(Vector3(0, 2, 0), Color(1.0, 0.66, 0.36), 1.0, 3.5)
	var high_cold: XxiLighting.Lamp = _xxi_found(Vector3(0, 15, 0), Color(0.72, 0.84, 1.0), 2.0, 4.5)
	var pair: Array[XxiLighting.Lamp] = [low_warm, high_cold]
	var _two: int = XxiLighting.apply_found(pair, Vector3(2.0, 0.0, 2.0), 0.0)
	h.check("xxi64b.apply.cap_and_dark", is_equal_approx(low_warm.intensity, XxiLighting.FOUND_WARM_MAX)
		and not low_warm.dark and high_cold.dark and high_cold.intensity == 0.0,
		"%f %s %f %s" % [low_warm.intensity, low_warm.dark, high_cold.intensity, high_cold.dark])
	h.equal("xxi64b.apply.dark_left_alone", XxiLighting.apply_found(pair, Vector3(0.5, 1.0, 1.0), 0.0), 1)
	# shadow_order: today's nearest-first without the flag; a flagged lamp within SHADOW_FIRST_METRES first,
	# beyond it in its plain place.
	var near: XxiLighting.Lamp = _xxi_found(Vector3(1, 10, 0), Color(1, 0.66, 0.36), 1.0, 3.0)
	var mid: XxiLighting.Lamp = _xxi_found(Vector3(5, 10, 0), Color(1, 0.66, 0.36), 1.0, 3.0)
	var far: XxiLighting.Lamp = _xxi_found(Vector3(12, 10, 0), Color(1, 0.66, 0.36), 1.0, 3.0)
	var fixtures: Array[XxiLighting.Lamp] = [far, mid, near]
	var plain_order: Array[XxiLighting.Lamp] = XxiLighting.shadow_order(fixtures, Vector3.ZERO, 3)
	var want_today: Array[XxiLighting.Lamp] = [near, mid, far]
	h.check("xxi64b.order.today", plain_order == want_today)
	mid.shadow_first = true
	var want_first: Array[XxiLighting.Lamp] = [mid, near]
	h.check("xxi64b.order.first_within", XxiLighting.shadow_order(fixtures, Vector3.ZERO, 2) == want_first)
	mid.shadow_first = false
	far.shadow_first = true
	var want_beyond: Array[XxiLighting.Lamp] = [near, mid]
	var want_input: Array[XxiLighting.Lamp] = [far, mid, near]
	h.check("xxi64b.order.first_beyond_ignored", XxiLighting.shadow_order(fixtures, Vector3.ZERO, 2) == want_beyond)
	h.check("xxi64b.order.input_kept", fixtures == want_input)
	near.shadow_first = true
	mid.shadow_first = true
	var want_both: Array[XxiLighting.Lamp] = [near, mid]
	h.check("xxi64b.order.two_flagged_nearest_first", XxiLighting.shadow_order(fixtures, Vector3.ZERO, 2) == want_both)


## Sprint 66: [method XxiMaterials.set_for_mission], a mission's own material
## set under the `--xxi-mat` root (`missions/<mission>/materials.json`), the
## shared set for a mission without one, and the root unchanged where no mission
## set may be looked up.
func _check_xxi_sprint66(h: TestHarness) -> void:
	var root: String = "user://test_mesh_xxi_mat66"
	var own: String = root + "/missions/_C_140"
	var _made: Error = DirAccess.make_dir_recursive_absolute(own)
	var _made_empty: Error = DirAccess.make_dir_recursive_absolute(root + "/missions/_C_142")
	var shared: FileAccess = FileAccess.open(root + "/materials.json", FileAccess.WRITE)
	shared.store_string(JSON.stringify({"r11": {"textures/A00/shared.png": {"layers": {}}}}))
	shared.close()
	var mission: FileAccess = FileAccess.open(own + "/materials.json", FileAccess.WRITE)
	mission.store_string(JSON.stringify({"r14": {"textures/A00/own.png": {"layers": {}}}}))
	mission.close()
	h.equal("xxi66.mission_set", XxiMaterials.set_for_mission(root, "_C_140"), own)
	h.equal("xxi66.no_mission_set_shared", XxiMaterials.set_for_mission(root, "_C_141"), root)
	h.equal("xxi66.folder_without_index_shared", XxiMaterials.set_for_mission(root, "_C_142"), root)
	h.equal("xxi66.empty_mission_shared", XxiMaterials.set_for_mission(root, ""), root)
	h.equal("xxi66.json_path_unchanged", XxiMaterials.set_for_mission(root + "/materials.json", "_C_140"),
		root + "/materials.json")
	h.equal("xxi66.empty_root_unchanged", XxiMaterials.set_for_mission("", "_C_140"), "")
	h.equal("xxi66.separator_refused", XxiMaterials.set_for_mission(root, "x/_C_140"), root)
	h.equal("xxi66.dotdot_refused", XxiMaterials.set_for_mission(root, ".."), root)
	var read_own: Dictionary = XxiMaterials.read_index(XxiMaterials.set_for_mission(root, "_C_140"))
	h.check("xxi66.mission_index_read", DictRead.as_bool(read_own["ok"])
		and DictRead.as_string(read_own["round"]) == "r14"
		and DictRead.as_dict(read_own["entries"]).has("textures/A00/own.png")
		and DictRead.as_string(read_own["base"]) == own, str(read_own.get("reason", "")))
	var read_shared: Dictionary = XxiMaterials.read_index(XxiMaterials.set_for_mission(root, "_C_141"))
	h.check("xxi66.shared_index_read", DictRead.as_bool(read_shared["ok"])
		and DictRead.as_string(read_shared["round"]) == "r11"
		and DictRead.as_string(read_shared["base"]) == root, str(read_shared.get("reason", "")))
	for file: String in [own + "/materials.json", root + "/materials.json"]:
		var _gone: Error = DirAccess.remove_absolute(file)
	for folder: String in [own, root + "/missions/_C_142", root + "/missions", root]:
		var _gone_dir: Error = DirAccess.remove_absolute(folder)


## Sprint 63: [method XxiLighting._admit], the table's hand-over without a
## camera: a cut, the targets, a wanted lamp waiting while the table is full, a
## real light's lamp taking the faintest leaving slot and coming in at full.
func _check_xxi_sprint63_admit(h: TestHarness) -> void:
	var made: Array[XxiLighting.Lamp] = []
	for i: int in range(XxiLighting.TABLE_LIMIT + 3):
		made.append(_xxi_found(Vector3(float(i), 3.0, 0.0), XxiLighting.PRACTICAL, 1.0, 3.0))
	var table: XxiLighting = XxiLighting.new()
	table._select = XxiLighting.SELECT_VIEW
	table._table = Image.create_empty(XxiLighting.TABLE_LIMIT, XxiLighting.TABLE_ROWS, false, Image.FORMAT_RGBAF)
	var first: Array[XxiLighting.Lamp] = made.slice(0, XxiLighting.TABLE_LIMIT)
	table._admit(first, true)
	var all_full: bool = _same_lamps(table._table_lamps, first)
	for lamp: XxiLighting.Lamp in first:
		all_full = all_full and table._fade_of(lamp) == 1.0 and table._fade_target(lamp) == 1.0
	h.check("xxi63.admit.cut_at_once", all_full and table._queue.is_empty())
	# The view moves on: lamp 0 is no longer wanted, lamp 32 is; the table is full, so it waits.
	var second: Array[XxiLighting.Lamp] = made.slice(1, XxiLighting.TABLE_LIMIT + 1)
	table._admit(second, false)
	h.check("xxi63.admit.leaving_and_waiting", table._fade_target(made[0]) == 0.0
		and table._fade_target(made[1]) == 1.0 and table._queue.size() == 1
		and table._queue[0] == made[XxiLighting.TABLE_LIMIT] and not table._table_lamps.has(made[XxiLighting.TABLE_LIMIT]))
	# A real light's lamp (folded: drawn by another's light) may not wait: it takes lamp 0's leaving slot.
	var forced: XxiLighting.Lamp = made[XxiLighting.TABLE_LIMIT + 1]
	forced.folded = true
	var third: Array[XxiLighting.Lamp] = [forced]
	third.append_array(made.slice(1, XxiLighting.TABLE_LIMIT))
	table._admit(third, false)
	h.check("xxi63.admit.forced_takes_the_leaving_slot", table._table_lamps[0] == forced
		and table._fade_of(forced) == 1.0 and not table._fades.has(made[0])
		and table._table_lamps.size() == XxiLighting.TABLE_LIMIT)
	# A lamp fading in that takes a real light is at full at once.
	var late: XxiLighting.Lamp = made[XxiLighting.TABLE_LIMIT + 2]
	table._table_lamps[1] = late
	var _gone: bool = table._fades.erase(made[1])
	table._fades[late] = [0.2, 1.0]
	late.folded = true
	third[1] = late
	table._admit(third, false)
	h.check("xxi63.admit.forced_fading_in_is_full", table._fade_of(late) == 1.0)
	table.free()


## Whether `got` holds exactly the lamps of `want`, in that order.
func _same_lamps(got: Array[XxiLighting.Lamp], want: Array) -> bool:
	if got.size() != want.size():
		return false
	for i: int in range(got.size()):
		if got[i] != want[i]:
			return false
	return true


## Sprint 24: the light file's fields a generated file writes, validated
## (xxi_lightgen.py writes `generated`, the lamps' `intensity`, `colour`, `at`,
## zones anywhere on a 30 x 30 map); and every generated file in the tracked
## light folder read whole.
func _check_xxi_generated_fields(h: TestHarness) -> void:
	var lamp: Dictionary = {"name": "p", "at": [1.0, 3.2, 0.7], "colour": [1.0, 0.64, 0.33],
		"intensity": 2.6, "reach": 4.5, "size": 0.09, "out": [0.0, 0.0, -1.0],
		"wash": {"gain": 3.0, "reach": 2.6, "width": 0.3}, "note": "carried by a housing"}
	var whole: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"generated": "drafted by xxi_lightgen.py", "lamps": [lamp],
		"wet_zones": [{"name": "far half", "at": [58.0, -58.0], "size": [2.8, 2.2], "strength": 0.45,
			"soft": 0.7}]})
	h.check("xxi.gen.whole_file", DictRead.as_string(whole["reason"]).is_empty()
		and DictRead.as_array(whole["lamps"]).size() == 1 and DictRead.as_array(whole["zones"]).size() == 1,
		str(whole["reason"]))
	h.equal("xxi.gen.intensity_max_accepted", DictRead.as_array(XxiLighting.read_light_file(
		{"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [_merged(lamp, {"intensity": XxiLighting.INTENSITY_MAX})]}
		)["lamps"]).size(), 1)
	var wrong_generated: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"generated": 1, "lamps": [lamp]})
	h.check("xxi.gen.generated_not_text_told", DictRead.as_string(wrong_generated["reason"]).contains("generated")
		and DictRead.as_array(wrong_generated["lamps"]).size() == 1)
	var bad: Dictionary = {"intensity_zero": {"intensity": 0.0}, "intensity_negative": {"intensity": -1.0},
		"intensity_huge": {"intensity": XxiLighting.INTENSITY_MAX + 1.0}, "intensity_text": {"intensity": "hot"},
		"intensity_bool": {"intensity": true}, "intensity_nan": {"intensity": NAN},
		"colour_negative": {"colour": [1.0, -0.1, 0.3]}, "colour_huge": {"colour": [9.0, 0.6, 0.3]},
		"colour_nan": {"colour": [NAN, 0.6, 0.3]}, "colour_text": {"colour": ["red", 0.6, 0.3]},
		"at_far": {"at": [1.0, 3.2, XxiProps.COORD_MAX + 1.0]}, "at_inf": {"at": [INF, 3.2, 0.7]},
		"at_text": {"at": ["x", 3.2, 0.7]}}
	for name: String in bad:
		var result: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
			"lamps": [_merged(lamp, DictRead.as_dict(bad[name])), lamp]})
		h.check("xxi.gen.refuse_%s" % name, DictRead.as_array(result["lamps"]).size() == 1
			and not DictRead.as_string(result["reason"]).is_empty(), str(result["reason"]))
	h.check("xxi.gen.zone_centre_limit", XxiLighting.read_zone({"at": [XxiLighting.ZONE_CENTRE_MAX, 0.0],
		"size": [1.0, 1.0]}) != null and XxiLighting.read_zone({"at": [XxiLighting.ZONE_CENTRE_MAX + 1.0, 0.0],
		"size": [1.0, 1.0]}) == null)
	# The tracked folder's generated files (XXI_Century_Mod_Build/xxi_lights, next to the remake), when this
	# checkout has them: each read whole, every lamp, zone and add-on kept.
	var folder: String = ProjectSettings.globalize_path("res://").path_join("../../XXI_Century_Mod_Build/xxi_lights")
	var names: PackedStringArray = DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) \
		else PackedStringArray()
	var generated: int = 0
	for file: String in names:
		if not file.ends_with(".json"):
			continue
		var parsed: Variant = XxiMaterials.parse_json(FileAccess.get_file_as_string(folder.path_join(file)))
		if not (parsed is Dictionary and DictRead.as_dict(parsed).has(XxiLighting.GENERATED_KEY)):
			continue
		generated += 1
		var document: Dictionary = DictRead.as_dict(parsed)
		var read: Dictionary = XxiLighting.read_light_file(document)
		h.check("xxi.gen.tracked_%s_whole" % file.get_basename(), DictRead.as_string(read["reason"]).is_empty()
			and DictRead.as_array(read["lamps"]).size() == DictRead.as_array(document.get("lamps", [])).size()
			and DictRead.as_array(read["zones"]).size() == DictRead.as_array(document.get("wet_zones", [])).size()
			and DictRead.as_array(read["props"]).size() == DictRead.as_array(document.get("props", [])).size(),
			str(read["reason"]))
	h.check("xxi.gen.tracked_files_seen", generated > 0 or names.is_empty(),
		"%d generated files in %s" % [generated, folder])


## `base` with `changes` laid over it (a copy).
func _merged(base: Dictionary, changes: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	out.merge(changes, true)
	return out


## Sprint 17's light design: only a red lamp is a signal; a practical's colour
## comes from the design table by its page; a mission's light file adds lamps
## and refuses what is not one.
func _check_xxi_design(h: TestHarness) -> void:
	h.check("xxi.design.red_is_a_signal", XxiLighting.is_signal(Color(1.0, 0.05, 0.03)))
	h.check("xxi.design.cyan_is_a_practical", not XxiLighting.is_signal(Color(0.27, 1.0, 1.0)))
	h.check("xxi.design.pale_is_a_practical", not XxiLighting.is_signal(Color(1.0, 0.9, 0.8)))
	h.equal("xxi.design.table", XxiLighting.design_colour("haldach"),
		XxiLighting.LIGHT_DESIGN["haldach"])
	h.equal("xxi.design.default", XxiLighting.design_colour("no_such_page"),
		XxiLighting.PRACTICAL)
	var read: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"lamps": [{"at": [1.0, 3.2, -2.0], "colour": [1.0, 0.6, 0.3], "intensity": 2.0,
			"reach": 7.0, "size": 0.2, "out": [0.0, 0.0, -2.0]}, {"at": [1.0]}]})
	var added: Array = DictRead.as_array(read["lamps"])
	h.equal("xxi.lights.one_whole_lamp", added.size(), 1)
	h.check("xxi.lights.broken_entry_reported", not DictRead.as_string(read["reason"]).is_empty())
	if added.size() == 1:
		var lamp: XxiLighting.Lamp = added[0]
		h.check("xxi.lights.lamp_read", lamp.added and lamp.position == Vector3(1.0, 3.2, -2.0)
			and is_equal_approx(lamp.radius, 7.0) and is_equal_approx(lamp.size, 0.2)
			and lamp.out.is_equal_approx(Vector3(0.0, 0.0, -1.0)) and lamp.saturation == 0.0)
	h.equal("xxi.lights.wrong_schema", DictRead.as_array(XxiLighting.read_light_file(
		{"schema": "other", "lamps": [{"at": [0, 0, 0], "colour": [1, 1, 1]}]})["lamps"]).size(), 0)


## Sprint 17's material sets ([XxiMaterials]): the newest round that carries
## layers is the one read, maps resolve against the index's folder, a missing
## map is reported and stood in for, a normal map's tilt is measured, and a
## bound face draws with the layered variant and the reflection pass only
## while active -- its own shader and next pass come back after.
func _check_xxi_materials(h: TestHarness) -> void:
	h.equal("xxi.mat.arg", XxiMaterials.path_from_args(PackedStringArray(
		["--xxi-light", "--xxi-mat=C:/set"])), "C:/set")
	h.equal("xxi.mat.no_arg", XxiMaterials.path_from_args(PackedStringArray()), "")
	var document: Dictionary = {"r2": {"textures/T00/lamp.png": {"maps": {}}},
		"r4": {"textures/T00/lamp.png": {"layers": {}}}, "r3": {"x": {"layers": {}}},
		"rx": {"y": {"layers": {}}}}
	h.equal("xxi.mat.newest_layered_round", XxiMaterials.pick_round(document), "r4")
	h.equal("xxi.mat.no_layered_round", XxiMaterials.pick_round({"r2": {"a": {"maps": {}}}}), "")
	var dir: String = "user://test_mesh_xxi_mat"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir + "/r4")
	var normal: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	normal.fill(Color8(140, 128, 255))
	var _saved: Error = normal.save_png(dir + "/r4/n.png")
	var albedo: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	albedo.fill(Color8(40, 50, 60))
	var _saved_albedo: Error = albedo.save_png(dir + "/r4/a.png")
	var entry: Dictionary = {"layers": {
		"page": {"files": {"albedo": "r4/a.png", "normal": "r4/n.png", "wet": "r4/a.png",
			"rim": "r4/gone.png"}},
		"detail": {"period_m": 4.0, "files": {"normal": "r4/n.png"}}}}
	var file: FileAccess = FileAccess.open(dir + "/materials.json", FileAccess.WRITE)
	# A wall page with only an emissive mask and a grade (Sprint 18).
	var mask: Image = Image.create_empty(4, 4, false, Image.FORMAT_L8)
	mask.fill(Color(1, 1, 1))
	var _saved_mask: Error = mask.save_png(dir + "/r4/e.png")
	var glow_entry: Dictionary = {"layers": {"page": {"files": {"emissive": "r4/e.png"}}},
		"grade": {"value": 0.5, "cold": 0.4, "tint": [0.8, 1.0, 1.2]},
		"emissive_color": [0.8, 0.9, 1.0], "emissive_gain": 6.0, "emissive_hue": 0.25}
	# A layered entry whose only map cannot be read, and an emissive mask that cannot.
	var lost_entry: Dictionary = {"layers": {"page": {"files": {"albedo": "r4/gone.png"}}},
		"grade": {"value": 0.5, "edge_dark": 0.5}, "emissive_gain": 3.0}
	var blind_entry: Dictionary = {"layers": {"page": {"files": {"emissive": "r4/gone.png"}}},
		"grade": {"value": 0.5}, "emissive_gain": 3.0}
	file.store_string(JSON.stringify({"r4": {"textures/T00/lamp.png": entry,
		"textures/T00/glow.png": glow_entry, "textures/T00/lost.png": lost_entry}}))
	file.close()
	var index: Dictionary = XxiMaterials.read_index(dir)
	h.check("xxi.mat.index_read", DictRead.as_bool(index["ok"])
		and DictRead.as_string(index["round"]) == "r4", str(index.get("reason", "")))
	h.check("xxi.mat.index_missing_refused", not DictRead.as_bool(
		XxiMaterials.read_index(dir + "/nothing")["ok"]))
	var missing: Array[String] = []
	var uniforms: Dictionary = XxiMaterials.uniforms_for(entry, dir, missing)
	h.equal("xxi.mat.missing_reported", missing, ["r4/gone.png"])
	# Sprint 18: only the maps the entry names, read, are uniforms: no stand-in
	# texture (and so no sampler) for the rest.
	h.check("xxi.mat.only_named_maps", uniforms.has("xxi_page_wet")
		and uniforms.has("xxi_page_albedo") and uniforms.has("xxi_detail_normal")
		and not uniforms.has("xxi_detail_metal") and not uniforms.has("xxi_page_ao")
		and not uniforms.has("xxi_page_rim") and not uniforms.has("xxi_page_emissive"))
	var defines: PackedStringArray = XxiMaterials.defines_for(uniforms, true)
	h.equal("xxi.mat.defines_follow_maps", defines, PackedStringArray(["XXI_HAS_PAGE_ALBEDO",
		"XXI_HAS_PAGE_NORMAL", "XXI_HAS_PAGE_WET", "XXI_HAS_DETAIL_NORMAL"]))
	# No grade in the entry: the neutral one, the albedo untouched.
	h.equal("xxi.grade.neutral_value", uniforms["xxi_grade_value"], 1.0)
	h.equal("xxi.grade.neutral_cold", uniforms["xxi_grade_cold"], 0.0)
	h.equal("xxi.grade.neutral_tint", uniforms["xxi_grade_tint"], Vector3(1, 1, 1))
	h.equal("xxi.grade.neutral_lamp_lift", uniforms["xxi_grade_lamp_lift"], 1.0)
	h.equal("xxi.grade.neutral_rough_dry", uniforms["xxi_grade_rough_dry"], Vector2(0, 1))
	h.equal("xxi.grade.neutral_ambient", uniforms["xxi_grade_ambient"],
		Vector3(0.70, 0.72, 0.80))
	h.check("xxi.grade.no_emission_uniforms_without_mask", not uniforms.has("xxi_emis_gain"))
	# A grade overrides what it names and leaves the rest neutral.
	var graded: Dictionary = XxiMaterials.grade_uniforms({"grade": {"value": 0.42,
		"rough_wet": [0.08, 0.15], "env_low": [0.05, 0.06, 0.075]}}, false)
	var graded_wet: Vector2 = graded["xxi_grade_rough_wet"]
	var graded_env: Vector3 = graded["xxi_grade_env_low"]
	h.check("xxi.grade.named_values", is_equal_approx(DictRead.as_float(graded["xxi_grade_value"]), 0.42)
		and graded_wet == Vector2(0.08, 0.15) and graded_env == Vector3(0.05, 0.06, 0.075)
		and DictRead.as_float(graded["xxi_grade_cold"]) == 0.0)
	# An emissive-only entry: the page's own picture, graded, plus the emission.
	h.check("xxi.mat.layered_by_maps", XxiMaterials.is_layered(entry)
		and not XxiMaterials.is_layered(glow_entry) and not XxiMaterials.is_layered({}))
	var glow: Dictionary = XxiMaterials.uniforms_for(glow_entry, dir)
	h.check("xxi.emissive.mask_and_nothing_else", glow.has("xxi_page_emissive")
		and not glow.has("xxi_page_albedo") and not glow.has("xxi_detail_period")
		and not glow.has("xxi_detail_origin") and not glow.has("xxi_page_normal_bias"))
	var glow_colour: Vector3 = glow["xxi_emis_color"]
	var glow_tint: Vector3 = glow["xxi_grade_tint"]
	h.check("xxi.emissive.parameters", glow_colour == Vector3(0.8, 0.9, 1.0)
		and is_equal_approx(DictRead.as_float(glow["xxi_emis_gain"]), 6.0)
		and is_equal_approx(DictRead.as_float(glow["xxi_emis_hue"]), 0.25))
	h.check("xxi.emissive.grade_read", is_equal_approx(DictRead.as_float(glow["xxi_grade_value"]), 0.5)
		and glow_tint == Vector3(0.8, 1.0, 1.2))
	h.equal("xxi.emissive.defines", XxiMaterials.defines_for(glow, false),
		PackedStringArray(["XXI_GRADE", "XXI_HAS_PAGE_EMISSIVE"]))
	var plain: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files":
		{"emissive": "r4/e.png"}}}}, dir)
	# Audit fixes (item 4, 6, 9): nothing of the layers readable is the page form;
	# an emissive mask that cannot be read is no emission; ignored keys are named.
	var lost_missing: Array[String] = []
	var lost: Dictionary = XxiMaterials.uniforms_for(lost_entry, dir, lost_missing)
	h.check("xxi.mat.unreadable_layers_fall_back", XxiMaterials.is_layered(lost_entry)
		and not XxiMaterials.form_layered(lost) and not lost.has("xxi_detail_period")
		and not lost.has("xxi_page_normal_bias") and not lost.has("xxi_page_albedo")
		and lost_missing == ["r4/gone.png"], str(lost.keys()))
	h.equal("xxi.mat.lost_defines", XxiMaterials.defines_for(lost, XxiMaterials.form_layered(lost)),
		PackedStringArray(["XXI_GRADE"]))
	h.equal("xxi.mat.ignored_in_the_page_form", XxiMaterials.ignored_keys(lost_entry, lost),
		PackedStringArray(["grade.edge_dark", "emissive_gain"]))
	h.equal("xxi.mat.ignored_none_when_layered", XxiMaterials.ignored_keys(entry,
		uniforms), PackedStringArray())
	var blind_missing: Array[String] = []
	var blind: Dictionary = XxiMaterials.uniforms_for(blind_entry, dir, blind_missing)
	h.check("xxi.emissive.unreadable_mask_is_no_emission", not blind.has("xxi_page_emissive")
		and not blind.has("xxi_emis_gain") and blind_missing == ["r4/gone.png"]
		and XxiMaterials.defines_for(blind, false) == PackedStringArray(["XXI_GRADE"]))
	h.equal("xxi.emissive.ignored_without_a_mask", XxiMaterials.ignored_keys(blind_entry, blind),
		PackedStringArray(["emissive_gain"]))
	h.equal("xxi.mat.ignored_none_for_the_glow", XxiMaterials.ignored_keys(glow_entry, glow),
		PackedStringArray())
	var plain_colour: Vector3 = plain["xxi_emis_color"]
	h.check("xxi.emissive.defaults", plain_colour == Vector3(1, 1, 1)
		and is_equal_approx(DictRead.as_float(plain["xxi_emis_gain"]), 1.0)
		and DictRead.as_float(plain["xxi_emis_hue"]) == 0.0)
	var bias: Vector2 = uniforms["xxi_page_normal_bias"]
	h.check("xxi.mat.normal_tilt_measured", absf(bias.x - (140.0 / 255.0 - 0.5)) < 0.01
		and absf(bias.y) < 0.01, str(bias))
	h.equal("xxi.mat.period", uniforms["xxi_detail_period"], 4.0)
	# A face of page `lamp` in world set T00, bound and switched.
	var page: ImageTexture = ImageTexture.create_from_image(albedo)
	var textures: Dictionary = {MeshBuilder.PLAIN: {0: page}, MeshBuilder.KEYED: {},
		MeshBuilder.SOURCES: {}, MeshBuilder.BY_NAME: {"lamp": 0}, MeshBuilder.SAMPLING: 2}
	var root: Node3D = Node3D.new()
	var quad: MeshInstance3D = _xxi_quad(4.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures,
		Vector3(3.0, 0.0, -5.0))
	root.add_child(quad)
	var wall: ImageTexture = ImageTexture.create_from_image(normal)
	var other: MeshInstance3D = _xxi_quad(4.0, 1.0, MeshBuilder.KIND_TEXTURE, 1, {
		MeshBuilder.PLAIN: {1: wall}, MeshBuilder.KEYED: {}, MeshBuilder.BY_NAME: {"wall": 1}},
		Vector3.ZERO)
	root.add_child(other)
	var lit: ImageTexture = ImageTexture.create_from_image(albedo)
	textures[MeshBuilder.PLAIN][2] = lit
	textures[MeshBuilder.BY_NAME]["glow"] = 2
	var glow_quad: MeshInstance3D = _xxi_quad(4.0, 1.0, MeshBuilder.KIND_TEXTURE, 2, textures,
		Vector3(9.0, 0.0, -5.0))
	root.add_child(glow_quad)
	# A texture of its own: the pages are told apart by it.
	textures[MeshBuilder.PLAIN][3] = ImageTexture.create_from_image(albedo)
	textures[MeshBuilder.BY_NAME]["lost"] = 3
	var lost_quad: MeshInstance3D = _xxi_quad(4.0, 1.0, MeshBuilder.KIND_TEXTURE, 3, textures,
		Vector3(15.0, 0.0, -5.0))
	root.add_child(lost_quad)
	var bound: XxiMaterials = XxiMaterials.create(dir, root, textures, "T00")
	h.equal("xxi.mat.binds_the_named_pages", bound.bound_count(), 3)
	var material: ShaderMaterial = quad.get_active_material(0) as ShaderMaterial
	var own: Shader = material.shader
	var glow_material: ShaderMaterial = glow_quad.get_active_material(0) as ShaderMaterial
	var glow_own: Shader = glow_material.shader
	bound.set_active(true)
	h.check("xxi.mat.active_layered", material.shader != own
		and material.shader.code.contains("#define XXI_HAS_PAGE_ALBEDO")
		and material.shader.code.contains("#define XXI_MAT")
		and not material.shader.code.contains("#define XXI_HAS_PAGE_AO")
		and not material.shader.code.contains("#define XXI_HAS_DETAIL_METALNESS")
		and material.next_pass != null)
	h.check("xxi.emissive.keeps_the_pages_own_shader", glow_material.shader != glow_own
		and glow_material.shader.code.contains("#define XXI_GRADE")
		and glow_material.shader.code.contains("#define XXI_HAS_PAGE_EMISSIVE")
		and not glow_material.shader.code.contains("XXI_HAS_PAGE_ALBEDO")
		and glow_material.shader.code.contains(own.code)
		and glow_material.next_pass == null)
	var bound_mask: Texture2D = glow_material.get_shader_parameter(&"xxi_page_emissive")
	h.equal("xxi.emissive.mask_bound", bound_mask.get_width(), 4)
	var lost_material: ShaderMaterial = lost_quad.get_active_material(0) as ShaderMaterial
	h.check("xxi.mat.lost_layers_keep_the_pages_shader", lost_material.shader.code.contains(own.code)
		and not lost_material.shader.code.contains("#define XXI_MAT")
		and lost_material.next_pass == null)
	var made_twice: Shader = bound.variant_shader(own, PackedStringArray(["XXI_GRADE"]))
	h.check("xxi.mat.variants_shared", made_twice == bound.variant_shader(own,
		PackedStringArray(["XXI_GRADE"])))
	h.equal("xxi.mat.origin_is_the_faces_corner", material.get_shader_parameter(
		&"xxi_detail_origin"), Vector2(1.0, -7.0))
	bound.set_active(false)
	h.check("xxi.mat.inactive_own_shader", material.shader == own and material.next_pass == null
		and glow_material.shader == glow_own)
	h.check("xxi.mat.unread_page_untouched", MeshBuilder.variant_of(
		other.get_active_material(0)) == MeshBuilder.VARIANT_OPAQUE)
	h.equal("xxi.mat.no_path_no_set", XxiMaterials.create("", root, textures, "T00"), null)
	root.free()
	for path: String in [dir + "/r4/n.png", dir + "/r4/a.png", dir + "/r4/e.png",
			dir + "/materials.json"]:
		var _gone: Error = DirAccess.remove_absolute(path)
	var _r4_gone: Error = DirAccess.remove_absolute(dir + "/r4")
	var _dir_gone: Error = DirAccess.remove_absolute(dir)


## Sprint 21: the scenery form (a crate page): its maps, defines, grade keys,
## refusals, the fall-back when nothing can be read, and the binding through the
## layered template with XXI_SCENERY.
func _check_xxi_scenery(h: TestHarness) -> void:
	var dir: String = "user://test_mesh_xxi_scenery"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var normal: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	normal.fill(Color8(128, 150, 240))
	var _saved_n: Error = normal.save_png(dir + "/n.png")
	var masks: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	masks.fill(Color8(170, 230, 20, 100))
	var _saved_m: Error = masks.save_png(dir + "/m.png")
	var entry: Dictionary = {"form": "scenery", "layers": {"page": {"files":
		{"normal": "n.png", "masks": "m.png"}}},
		"grade": {"value": 0.9, "spec_cold": 0.2, "spec_gain": 0.8, "metal_f0": [0.5, 0.5, 0.5],
			"env_low": [0.03, 0.035, 0.045], "edge_dark": 0.5}}
	h.equal("xxi.scenery.form", XxiMaterials.form_of(entry), XxiMaterials.FORM_SCENERY)
	h.check("xxi.scenery.not_layered", not XxiMaterials.is_layered(entry))
	h.equal("xxi.scenery.form_inferred", [XxiMaterials.form_of({"layers": {"page": {"files":
		{"normal": "n.png"}}}}), XxiMaterials.form_of({}), XxiMaterials.form_of({"form": "page",
		"layers": {"page": {"files": {"normal": "n.png"}}}})],
		[XxiMaterials.FORM_LAYERED, XxiMaterials.FORM_PAGE, XxiMaterials.FORM_PAGE])
	h.equal("xxi.scenery.accepted", XxiMaterials.entry_problem(entry), "")
	var missing: Array[String] = []
	var uniforms: Dictionary = XxiMaterials.uniforms_for(entry, dir, missing)
	h.check("xxi.scenery.maps_read", uniforms.has("xxi_page_normal") and uniforms.has("xxi_page_masks")
		and missing.is_empty() and not uniforms.has("xxi_detail_period")
		and not uniforms.has("xxi_page_wet") and not uniforms.has("xxi_detail_normal_bias"),
		str(uniforms.keys()))
	h.check("xxi.scenery.form_of_uniforms", XxiMaterials.form_scenery(uniforms)
		and not XxiMaterials.form_layered(uniforms))
	var bias: Vector2 = uniforms["xxi_page_normal_bias"]
	h.check("xxi.scenery.normal_tilt_measured", absf(bias.y - (150.0 / 255.0 - 0.5)) < 0.01
		and absf(bias.x) < 0.01, str(bias))
	h.equal("xxi.scenery.defines", XxiMaterials.defines_for(uniforms, false, true),
		PackedStringArray(["XXI_SCENERY", "XXI_HAS_PAGE_NORMAL", "XXI_HAS_PAGE_MASKS"]))
	var f0: Vector3 = uniforms["xxi_grade_metal_f0"]
	h.check("xxi.scenery.grade", f0 == Vector3(0.5, 0.5, 0.5)
		and is_equal_approx(DictRead.as_float(uniforms["xxi_grade_spec_cold"]), 0.2)
		and is_equal_approx(DictRead.as_float(uniforms["xxi_grade_spec_gain"]), 0.8)
		and is_equal_approx(DictRead.as_float(uniforms["xxi_grade_value"]), 0.9))
	h.equal("xxi.scenery.ignored", XxiMaterials.ignored_keys(entry, uniforms),
		PackedStringArray(["grade.edge_dark"]))
	# The scenery-only keys are neither set on nor accepted silently by the other forms.
	var floor_grade: Dictionary = XxiMaterials.grade_uniforms({"grade": {"value": 0.42}}, false)
	h.check("xxi.scenery.keys_only_for_scenery", not floor_grade.has("xxi_grade_metal_f0")
		and not floor_grade.has("xxi_grade_spec_cold") and not floor_grade.has("xxi_grade_spec_gain"))
	h.equal("xxi.scenery.keys_ignored_elsewhere", XxiMaterials.ignored_keys({"grade":
		{"spec_cold": 0.5, "value": 0.5}}, {}), PackedStringArray(["grade.spec_cold"]))
	# Refused by name: an unknown form, a detail layer, a floor map, `masks` outside the form.
	var refusals: Dictionary = {
		"form": {"form": "wall"},
		"form_kind": {"form": 3},
		"detail": {"form": "scenery", "layers": {"detail": {"files": {"normal": "n.png"}}}},
		"floor_map": {"form": "scenery", "layers": {"page": {"files": {"wet": "n.png"}}}},
		"masks_outside": {"layers": {"page": {"files": {"masks": "m.png"}}}},
		"spec_gain": {"form": "scenery", "grade": {"spec_gain": 9.0}},
		"spec_cold": {"form": "scenery", "grade": {"spec_cold": -0.1}},
		"metal_f0": {"form": "scenery", "grade": {"metal_f0": [0.5, 0.5]}},
	}
	for name: String in refusals:
		h.check("xxi.refuse.scenery_%s" % name, not XxiMaterials.entry_problem(
			DictRead.as_dict(refusals[name])).is_empty())
	h.check("xxi.refuse.masks_hint", XxiMaterials.entry_problem(DictRead.as_dict(
		refusals["masks_outside"])).contains("scenery"))
	h.check("xxi.refuse.page_form_with_maps", not XxiMaterials.entry_problem({"form": "page",
		"layers": {"page": {"files": {"normal": "n.png"}}}}).is_empty()
		and XxiMaterials.entry_problem({"form": "page", "layers": {"page": {"files":
		{"emissive": "e.png"}}}}).is_empty())
	# One map is enough for the form; an emissive mask alone is the page form.
	var only_masks: Dictionary = XxiMaterials.uniforms_for({"form": "scenery", "layers": {"page":
		{"files": {"masks": "m.png"}}}}, dir)
	var only_normal: Dictionary = XxiMaterials.uniforms_for({"form": "scenery", "layers": {"page":
		{"files": {"normal": "n.png"}}}}, dir)
	h.check("xxi.scenery.one_map_is_enough", XxiMaterials.form_scenery(only_masks)
		and XxiMaterials.form_scenery(only_normal)
		and XxiMaterials.defines_for(only_masks, false, true)
			== PackedStringArray(["XXI_SCENERY", "XXI_HAS_PAGE_MASKS"])
		and XxiMaterials.defines_for(only_normal, false, true)
			== PackedStringArray(["XXI_SCENERY", "XXI_HAS_PAGE_NORMAL"]))
	var glow_only: Dictionary = XxiMaterials.uniforms_for({"form": "scenery", "layers": {"page":
		{"files": {"emissive": "m.png"}}}}, dir)
	h.check("xxi.scenery.emissive_alone_is_the_page_form", not XxiMaterials.form_scenery(glow_only)
		and glow_only.has("xxi_page_emissive")
		and XxiMaterials.defines_for(glow_only, false, false)
			== PackedStringArray(["XXI_GRADE", "XXI_HAS_PAGE_EMISSIVE"]))
	# The layered form names the scenery keys it ignores, and only those.
	h.equal("xxi.scenery.keys_ignored_when_layered", XxiMaterials.ignored_keys({"grade":
		{"spec_gain": 0.5, "water_f0": 0.1, "metal_f0": [0.5, 0.5, 0.5]}},
		{"xxi_detail_period": 4.0}), PackedStringArray(["grade.spec_gain", "grade.metal_f0"]))
	# Nothing readable: the page form (its own shader, graded), no scenery define.
	var lost_missing: Array[String] = []
	var lost: Dictionary = XxiMaterials.uniforms_for({"form": "scenery", "layers": {"page":
		{"files": {"normal": "gone.png"}}}, "grade": {"spec_cold": 0.3}}, dir, lost_missing)
	h.check("xxi.scenery.unreadable_falls_back", not XxiMaterials.form_scenery(lost)
		and not lost.has("xxi_grade_spec_cold") and lost_missing == ["gone.png"]
		and XxiMaterials.defines_for(lost, false, false) == PackedStringArray(["XXI_GRADE"]))
	# Bound: the layered template with XXI_SCENERY and the two maps, no reflection pass.
	var file: FileAccess = FileAccess.open(dir + "/materials.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"r9": {"textures/T00/crate.png": entry}}))
	file.close()
	var picture: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	picture.fill(Color8(40, 50, 60))
	var textures: Dictionary = {MeshBuilder.PLAIN: {0: ImageTexture.create_from_image(picture)},
		MeshBuilder.KEYED: {}, MeshBuilder.SOURCES: {}, MeshBuilder.BY_NAME: {"crate": 0},
		MeshBuilder.SAMPLING: 2}
	var root: Node3D = Node3D.new()
	var quad: MeshInstance3D = _xxi_quad(2.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures, Vector3.ZERO)
	root.add_child(quad)
	var bound: XxiMaterials = XxiMaterials.create(dir, root, textures, "T00")
	h.equal("xxi.scenery.bound", bound.bound_count(), 1)
	var material: ShaderMaterial = quad.get_active_material(0) as ShaderMaterial
	var own: Shader = material.shader
	bound.set_active(true)
	h.check("xxi.scenery.active", material.shader != own
		and material.shader.code.contains("#define XXI_SCENERY")
		and material.shader.code.contains("#define XXI_HAS_PAGE_MASKS")
		and material.shader.code.contains("#define XXI_MAT")
		and not material.shader.code.contains("#define XXI_HAS_PAGE_WET")
		and material.next_pass == null)
	var bound_masks: Texture2D = material.get_shader_parameter(&"xxi_page_masks")
	h.check("xxi.scenery.masks_bound", bound_masks != null and bound_masks.get_width() == 4)
	bound.set_active(false)
	h.check("xxi.scenery.inactive_own_shader", material.shader == own)
	root.free()
	for path: String in [dir + "/n.png", dir + "/m.png", dir + "/materials.json"]:
		var _gone: Error = DirAccess.remove_absolute(path)
	var _dir_gone: Error = DirAccess.remove_absolute(dir)


## Sprint 17 close-out: what the loaders refuse by name (a file that is not an
## object, a lamp or a material entry that would divide by zero, a zero `out`),
## the tracked light file's precedence, `--xxi-off=materials`, and the layout of
## a table row.
func _check_xxi_refusals(h: TestHarness) -> void:
	var dir: String = "user://test_mesh_xxi_refuse"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir + "/tracked")
	var _made_hd: Error = DirAccess.make_dir_recursive_absolute(dir + "/hd/lights")
	# A material index that is broken, empty or not an object.
	for body: String in ["{not json", "", "[1, 2]", "3"]:
		var broken: FileAccess = FileAccess.open(dir + "/materials.json", FileAccess.WRITE)
		broken.store_string(body)
		broken.close()
		var read: Dictionary = XxiMaterials.read_index(dir)
		h.check("xxi.refuse.index_%s" % body.md5_text().substr(0, 6),
			not DictRead.as_bool(read["ok"])
			and DictRead.as_string(read["reason"]).contains("not a JSON object"), str(read))
	# The same for a light file: no lamps, a reason, no script error.
	for parsed: Variant in [null, [1, 2], "text", 3.0]:
		var refused: Dictionary = XxiLighting.read_light_file(parsed)
		h.check("xxi.refuse.lights_%s" % var_to_str(parsed).md5_text().substr(0, 6),
			DictRead.as_array(refused["lamps"]).is_empty()
			and not DictRead.as_string(refused["reason"]).is_empty())
	# A light entry that is not positive in reach or size, or whose `out` is zero
	# or not three numbers, is refused with a reason; a vertical `out` is kept.
	var entry: Dictionary = {"at": [0.0, 3.0, 0.0], "colour": [1.0, 0.6, 0.3],
		"reach": 5.0, "size": 0.1, "out": [0.0, 0.0, 1.0]}
	var cases: Dictionary = {"reach_zero": {"reach": 0.0}, "reach_negative": {"reach": -2.0},
		"size_zero": {"size": 0.0}, "out_zero": {"out": [0.0, 0.0, 0.0]},
		"out_short": {"out": [0.0, 1.0]}}
	for name: String in cases:
		var bad: Dictionary = entry.duplicate()
		bad.merge(DictRead.as_dict(cases[name]), true)
		var result: Dictionary = XxiLighting.read_light_file(
			{"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [bad]})
		h.check("xxi.refuse.lamp_%s" % name, DictRead.as_array(result["lamps"]).is_empty()
			and not DictRead.as_string(result["reason"]).is_empty(), str(result))
	var vertical: Dictionary = entry.duplicate()
	vertical["out"] = [0.0, -2.0, 0.0]
	var kept: Dictionary = XxiLighting.read_light_file(
		{"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [vertical]})
	h.equal("xxi.refuse.vertical_out_kept", DictRead.as_array(kept["lamps"]).size(), 1)
	# Sprint 19: `fixture` and `shadow` are two flags of their own (default true);
	# a fill light is neither, and is no signal; a flag that is not a boolean is
	# refused with a reason, whatever the other says.
	var fill: Dictionary = entry.duplicate()
	fill["fixture"] = false
	fill["shadow"] = false
	var filled: Dictionary = XxiLighting.read_light_file(
		{"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [fill, entry]})
	var filled_lamps: Array = DictRead.as_array(filled["lamps"])
	h.equal("xxi.flags.both_lamps_read", filled_lamps.size(), 2)
	if filled_lamps.size() == 2:
		var fill_lamp: XxiLighting.Lamp = filled_lamps[0]
		var plain_lamp: XxiLighting.Lamp = filled_lamps[1]
		h.check("xxi.flags.fill_has_neither_and_is_no_signal", not fill_lamp.fixture
			and not fill_lamp.shadow and fill_lamp.saturation == 0.0)
		h.check("xxi.flags.default_both_true", plain_lamp.fixture and plain_lamp.shadow
			and plain_lamp.saturation == 0.0)
	for flag: String in ["fixture", "shadow"]:
		for wrong: Variant in ["yes", 1, 0.0, null, [true]]:
			var flagged: Dictionary = entry.duplicate()
			flagged[flag] = wrong
			var refused_flag: Dictionary = XxiLighting.read_light_file(
				{"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [flagged]})
			h.check("xxi.refuse.flag_%s_%s" % [flag, var_to_str(wrong).md5_text().substr(0, 6)],
				DictRead.as_array(refused_flag["lamps"]).is_empty()
				and DictRead.as_string(refused_flag["reason"]).contains("`fixture` and `shadow`"),
				str(refused_flag))
	# Wet zones: a whole one is read, a broken one is refused with a reason (and
	# the others kept), more than ZONE_LIMIT keep the first ZONE_LIMIT.
	var zone: Dictionary = {"at": [5.0, -1.0], "size": [4.0, 3.0], "strength": 0.8, "soft": 0.5}
	var zoned: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"lamps": [], "wet_zones": [zone]})
	var zone_list: Array = DictRead.as_array(zoned["zones"])
	h.check("xxi.zones.read", zone_list.size() == 1 and DictRead.as_string(zoned["reason"]).is_empty())
	if zone_list.size() == 1:
		var zone_pair: Array = DictRead.as_array(zone_list[0])
		var zone_box: Vector4 = zone_pair[0]
		var zone_share: Vector2 = zone_pair[1]
		h.check("xxi.zones.values", zone_box == Vector4(5.0, -1.0, 4.0, 3.0)
			and zone_share == Vector2(0.8, 0.5))
	var defaults: Variant = XxiLighting.read_zone({"at": [0, 0], "size": [1, 1]})
	var default_share: Vector2 = Vector2.ZERO
	if defaults != null:
		var default_pair: Array = DictRead.as_array(defaults)
		default_share = default_pair[1]
	h.check("xxi.zones.default_strength_and_soft", defaults != null
		and default_share == Vector2(1.0, 0.5))
	var bad_zones: Dictionary = {"at_three": {"at": [1.0, 2.0, 3.0]}, "at_text": {"at": ["a", 1.0]},
		"at_far": {"at": [401.0, 0.0]}, "size_zero": {"size": [0.0, 3.0]},
		"size_negative": {"size": [-1.0, 3.0]}, "size_huge": {"size": [41.0, 3.0]},
		"size_one": {"size": [3.0]}, "strength_zero": {"strength": 0.0},
		"strength_over": {"strength": 1.5}, "strength_text": {"strength": "wet"},
		"strength_bool": {"strength": true}, "strength_nan": {"strength": NAN},
		"strength_inf": {"strength": INF}, "soft_zero": {"soft": 0.0},
		"soft_over": {"soft": 2.0}, "soft_null": {"soft": null},
		"at_nan": {"at": [NAN, 0.0]}, "at_inf": {"at": [0.0, INF]},
		"size_nan": {"size": [3.0, NAN]}, "size_inf": {"size": [INF, 3.0]}}
	for name: String in bad_zones:
		var broken_zone: Dictionary = zone.duplicate()
		broken_zone.merge(DictRead.as_dict(bad_zones[name]), true)
		var parsed_zone: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
			"lamps": [], "wet_zones": [broken_zone, zone]})
		h.check("xxi.refuse.zone_%s" % name, DictRead.as_array(parsed_zone["zones"]).size() == 1
			and DictRead.as_string(parsed_zone["reason"]).contains("wet zone"), str(parsed_zone))
	for not_a_zone: Variant in [3, "zone", [1, 2]]:
		h.check("xxi.refuse.zone_not_object_%s" % var_to_str(not_a_zone).md5_text().substr(0, 6),
			XxiLighting.read_zone(not_a_zone) == null)
	# The accepted limits: a size of exactly 40, a strength and a soft edge of exactly 1,
	# a centre on the floor's edge.
	var at_limits: Variant = XxiLighting.read_zone({"at": [-40.0, 40.0], "size": [40.0, 40.0],
		"strength": 1.0, "soft": 1.0})
	h.check("xxi.zones.limits_are_accepted", at_limits != null)
	# An invalid ninth zone leaves the eight valid ones.
	var eight: Array = []
	for i: int in range(XxiLighting.ZONE_LIMIT):
		eight.append(zone)
	eight.append({"at": [1.0], "size": [1.0, 1.0]})
	var nine: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"lamps": [], "wet_zones": eight})
	h.check("xxi.refuse.invalid_ninth_leaves_eight", DictRead.as_array(nine["zones"]).size()
		== XxiLighting.ZONE_LIMIT and DictRead.as_string(nine["reason"]).contains("wet zone"))
	var crowd: Array = []
	for i: int in range(XxiLighting.ZONE_LIMIT + 3):
		crowd.append(zone)
	var crowded: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"lamps": [], "wet_zones": crowd})
	h.check("xxi.refuse.zones_over_the_limit", DictRead.as_array(crowded["zones"]).size()
		== XxiLighting.ZONE_LIMIT and DictRead.as_string(crowded["reason"]).contains("wet zones"))
	h.check("xxi.refuse.zones_not_a_list", DictRead.as_string(XxiLighting.read_light_file(
		{"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [], "wet_zones": {"at": [0, 0]}})["reason"]
		).contains("`wet_zones`"))
	h.equal("xxi.zones.none_by_default", DictRead.as_array(XxiLighting.read_light_file(
		{"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": []})["zones"]).size(), 0)
	# A material entry with a period that is not positive is named; a good one is not.
	for period: Variant in [0.0, -4.0, "wide"]:
		var layers: Dictionary = {"layers": {"detail": {"period_m": period}}}
		h.check("xxi.refuse.period_%s" % str(period), not XxiMaterials.entry_problem(layers).is_empty())
	h.equal("xxi.refuse.period_ok", XxiMaterials.entry_problem(
		{"layers": {"detail": {"period_m": 4.0}}}), "")
	# Sprint 18: a grade or emissive value that is not what its parameter asks is
	# named; so is a grade key nobody reads.
	var bad_grades: Dictionary = {"unknown_key": {"grade": {"shininess": 1.0}},
		"grade_not_object": {"grade": 3}, "value_negative": {"grade": {"value": -1.0}},
		"cold_over_one": {"grade": {"cold": 1.5}}, "tint_short": {"grade": {"tint": [1.0, 1.0]}},
		"tint_text": {"grade": {"tint": [1.0, "a", 1.0]}},
		"rough_dry_scalar": {"grade": {"rough_dry": 0.5}},
		"value_text": {"grade": {"value": "dark"}},
		"gain_negative": {"emissive_gain": -2.0},
		"color_short": {"emissive_color": [1.0, 1.0]},
		"hue_over_one": {"emissive_hue": 2.0}}
	for name: String in bad_grades:
		var problem: String = XxiMaterials.entry_problem(DictRead.as_dict(bad_grades[name]))
		h.check("xxi.refuse.grade_%s" % name, not problem.is_empty(), problem)
	# Audit fixes (item 3, 5, 9): an unknown map name, the emissive mask under
	# `detail`, a layer that is not an object, a bool or non-finite number, and a
	# value over the documented limit.
	var bad_layers: Dictionary = {"misspelt_map": {"layers": {"page": {"files": {"albdo": "a.png"}}}},
		"emissive_under_detail": {"layers": {"detail": {"files": {"emissive": "e.png"}}}},
		"page_map_under_detail": {"layers": {"detail": {"files": {"wet": "w.png"}}}},
		"files_not_object": {"layers": {"page": {"files": ["a.png"]}}},
		"page_not_object": {"layers": {"page": 3}},
		"bool_value": {"grade": {"value": true}}, "inf_value": {"grade": {"value": INF}},
		"nan_cold": {"grade": {"cold": NAN}}, "inf_gain": {"emissive_gain": INF},
		"bool_gain": {"emissive_gain": true}, "lamp_lift_over": {"grade": {"lamp_lift": 17.0}},
		"gain_over": {"emissive_gain": 33.0}, "color_over": {"emissive_color": [1.0, 5.0, 1.0]}}
	for name: String in bad_layers:
		var problem: String = XxiMaterials.entry_problem(DictRead.as_dict(bad_layers[name]))
		h.check("xxi.refuse.%s" % name, not problem.is_empty(), problem)
	h.check("xxi.refuse.misspelt_map_named", XxiMaterials.entry_problem(
		{"layers": {"page": {"files": {"albdo": "a.png"}}}}).contains("albdo"))
	h.equal("xxi.refuse.limits_ok", XxiMaterials.entry_problem({"grade": {"lamp_lift": 16.0},
		"emissive_gain": 32.0, "emissive_color": [4.0, 4.0, 4.0]}), "")
	h.check("xxi.refuse.grade_key_named", XxiMaterials.entry_problem(
		{"grade": {"shininess": 1.0}}).contains("shininess"))
	h.equal("xxi.refuse.grade_ok", XxiMaterials.entry_problem({"grade": {"value": 0.42,
		"tint": [0.72, 1.0, 1.18], "rough_wet": [0.08, 0.15]}, "emissive_gain": 4,
		"emissive_color": [1, 1, 1]}), "")
	# `create()` over a missing index: an object, nothing bound, no script error.
	var empty_root: Node3D = Node3D.new()
	var missing: XxiMaterials = XxiMaterials.create(dir + "/nothing", empty_root, {}, "T00")
	h.check("xxi.refuse.create_missing_index", missing != null and missing.bound_count() == 0
		and not DictRead.as_bool(missing.index["ok"]))
	empty_root.free()
	# The tracked light file wins over the override folder's, which is the fallback.
	var tracked: FileAccess = FileAccess.open(dir + "/tracked/_X.json", FileAccess.WRITE)
	tracked.store_string("{}")
	tracked.close()
	var shipped: FileAccess = FileAccess.open(dir + "/hd/lights/_X.json", FileAccess.WRITE)
	shipped.store_string("{}")
	shipped.close()
	h.equal("xxi.lights.tracked_first", XxiLighting.light_file_path("_X", dir + "/tracked",
		dir + "/hd"), dir + "/tracked/_X.json")
	h.equal("xxi.lights.fallback_to_hd", XxiLighting.light_file_path("_X", dir + "/none",
		dir + "/hd"), dir + "/hd/lights/_X.json")
	h.equal("xxi.lights.none_found", XxiLighting.light_file_path("_Y", dir + "/tracked",
		dir + "/hd"), "")
	h.equal("xxi.lights.dir_arg", XxiLighting.lights_dir_from_args(PackedStringArray(
		["--xxi-light", "--xxi-lights=C:/lights"])), "C:/lights")
	h.equal("xxi.off_materials", XxiLighting.parse_off(PackedStringArray(
		["--xxi-off=materials"]))["off"], PackedStringArray(["materials"]))
	# A table row: position and reach (negative for a pool), colour times strength
	# with the level, then size, radiance, the share the table draws and the
	# specular's reach.
	var lighting: XxiLighting = XxiLighting.new()
	lighting._table = Image.create_empty(XxiLighting.TABLE_LIMIT, XxiLighting.TABLE_ROWS,
		false, Image.FORMAT_RGBAF)
	var lamp: XxiLighting.Lamp = XxiLighting.Lamp.new()
	lamp.position = Vector3(1.0, 2.0, 3.0)
	lamp.radius = 4.0
	lamp.pool = true
	lamp.colour = Color(1.0, 0.5, 0.25)
	lamp.intensity = 2.0
	lamp.level = 0.5
	lamp.size = 0.1
	lighting._write_row(2, lamp)
	var row0: Color = lighting._table.get_pixel(2, 0)
	var row1: Color = lighting._table.get_pixel(2, 1)
	var row2: Color = lighting._table.get_pixel(2, 2)
	h.check("xxi.row.position_and_pool_reach", Vector3(row0.r, row0.g, row0.b) == Vector3(1.0, 2.0, 3.0)
		and is_equal_approx(row0.a, -4.0), str(row0))
	h.check("xxi.row.colour_times_strength_and_level", is_equal_approx(row1.r, 1.0)
		and is_equal_approx(row1.g, 0.5) and is_equal_approx(row1.b, 0.25)
		and is_equal_approx(row1.a, 0.5), str(row1))
	h.check("xxi.row.size_radiance_share_spec_reach", is_equal_approx(row2.r, 0.1)
		and is_equal_approx(row2.g, XxiLighting.LAMP_RADIANCE / 0.01) and row2.b == 1.0
		and is_equal_approx(row2.a, 4.0 * XxiLighting.SPEC_REACH), str(row2))
	# The zones' rows: centre and size, strength and soft edge; unused columns empty.
	lighting.zones = [[Vector4(5.0, -1.0, 4.0, 3.0), Vector2(0.8, 0.5)]]
	lighting._write_zones()
	h.equal("xxi.row.table_has_the_zone_rows", lighting._table.get_height(), XxiLighting.TABLE_ROWS)
	h.equal("xxi.row.zone_box", lighting._table.get_pixel(0, XxiLighting.ZONE_ROW),
		Color(5.0, -1.0, 4.0, 3.0))
	h.equal("xxi.row.zone_share", lighting._table.get_pixel(0, XxiLighting.ZONE_ROW + 1),
		Color(0.8, 0.5, 0.0, 0.0))
	h.equal("xxi.row.zone_count_for_the_shader", lighting._table.get_pixel(
		XxiLighting.ZONE_COUNT_COLUMN, XxiLighting.ZONE_ROW + 1).r, 1.0)
	h.equal("xxi.row.unused_zone_column_is_empty",
		lighting._table.get_pixel(1, XxiLighting.ZONE_ROW + 1).r, 0.0)
	lamp.colour = Color(0.7, 0.8, 1.0)
	lighting._write_row(0, lamp)
	h.equal("xxi.row.cold_spec_reach", lighting._table.get_pixel(0, 2).a,
		XxiLighting.COLD_SPEC_METRES)
	lighting.free()
	for path: String in [dir + "/materials.json", dir + "/tracked/_X.json",
			dir + "/hd/lights/_X.json"]:
		var _gone: Error = DirAccess.remove_absolute(path)
	for path: String in [dir + "/tracked", dir + "/hd/lights", dir + "/hd", dir]:
		var _dir_gone: Error = DirAccess.remove_absolute(path)


## Sprint 22: the layered form's packed masks -- a pack takes its maps' place
## (its sampler and define, no other), a pack beside one of its own maps is
## refused by name, a grey or three-channel file is no four-map pack, and the
## reflection pass of a packed page reads the water pack.
func _check_xxi_packs(h: TestHarness) -> void:
	var dir: String = "user://test_mesh_xxi_packs"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var rgba: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	rgba.fill(Color8(120, 10, 200, 30))
	var _s1: Error = rgba.save_png(dir + "/surface.png")
	var _s2: Error = rgba.save_png(dir + "/water.png")
	var rgb: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	rgb.fill(Color8(140, 230, 0))
	var _s3: Error = rgb.save_png(dir + "/grime.png")
	var grey: Image = Image.create_empty(4, 4, false, Image.FORMAT_L8)
	grey.fill(Color8(90, 90, 90))
	var _s4: Error = grey.save_png(dir + "/grey.png")
	var entry: Dictionary = {"layers": {"page": {"files": {"surface": "surface.png",
		"water": "water.png", "grime": "grime.png"}}}}
	h.equal("xxi.packs.accepted", XxiMaterials.entry_problem(entry), "")
	h.equal("xxi.packs.layered", XxiMaterials.form_of(entry), XxiMaterials.FORM_LAYERED)
	var missing: Array[String] = []
	var uniforms: Dictionary = XxiMaterials.uniforms_for(entry, dir, missing)
	h.check("xxi.packs.read", uniforms.has("xxi_page_surface") and uniforms.has("xxi_page_water")
		and uniforms.has("xxi_page_grime") and missing.is_empty()
		and XxiMaterials.form_layered(uniforms), str(uniforms.keys()))
	var defines: PackedStringArray = XxiMaterials.defines_for(uniforms, true)
	h.check("xxi.packs.defines", defines.has("XXI_HAS_PAGE_SURFACE") and defines.has("XXI_HAS_PAGE_WATER")
		and defines.has("XXI_HAS_PAGE_GRIME") and not defines.has("XXI_HAS_PAGE_WET")
		and not defines.has("XXI_HAS_PAGE_ROUGHNESS_OFFSET"), str(defines))
	for pack: String in XxiMaterials.PACKS:
		for member: Variant in DictRead.as_array(XxiMaterials.PACKS[pack]):
			var both: Dictionary = {"layers": {"page": {"files": {pack: "x.png", str(member): "y.png"}}}}
			h.check("xxi.refuse.pack_and_%s" % str(member),
				XxiMaterials.entry_problem(both).contains("name the pack or its maps"))
	h.check("xxi.refuse.pack_in_scenery_form", not XxiMaterials.entry_problem({"form": "scenery",
		"layers": {"page": {"files": {"surface": "surface.png"}}}}).is_empty())
	h.check("xxi.refuse.pack_in_page_form", not XxiMaterials.entry_problem({"form": "page",
		"layers": {"page": {"files": {"water": "water.png"}}}}).is_empty())
	h.check("xxi.refuse.pack_on_detail", not XxiMaterials.entry_problem({"layers": {"detail":
		{"files": {"grime": "grime.png"}}}}).is_empty())
	h.equal("xxi.packs.rgba_is_a_pack", XxiMaterials.pack_problem("surface", rgba), "")
	h.equal("xxi.packs.rgb_grime_is_a_pack", XxiMaterials.pack_problem("grime", rgb), "")
	h.check("xxi.refuse.pack_rgb_for_four", not XxiMaterials.pack_problem("water", rgb).is_empty())
	h.check("xxi.refuse.pack_grey", not XxiMaterials.pack_problem("grime", grey).is_empty()
		and not XxiMaterials.pack_problem("surface", grey).is_empty())
	h.equal("xxi.packs.grey_map_is_no_pack_question", XxiMaterials.pack_problem("wet", grey), "")
	var grey_missing: Array[String] = []
	var greyed: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files":
		{"surface": "grey.png", "normal": "surface.png"}}}}, dir, grey_missing)
	h.check("xxi.refuse.grey_pack_left_unbound", not greyed.has("xxi_page_surface")
		and grey_missing.size() == 1 and grey_missing[0].begins_with("grey.png ("), str(grey_missing))
	# The reflection pass: the water pack bound as the wet mask, no damp sampler.
	var pass_shader: Shader = XxiMaterials.new().variant_shader(load(XxiMaterials.WET_SHADER) as Shader,
		PackedStringArray(["XXI_PACKED_WATER"]))
	var pass_material: ShaderMaterial = XxiMaterials.reflection_for(uniforms, pass_shader)
	var bound_wet: Texture2D = pass_material.get_shader_parameter(&"xxi_page_wet")
	var water_pack: Texture2D = uniforms["xxi_page_water"]
	h.check("xxi.packs.reflection_reads_the_pack", bound_wet == water_pack
		and pass_material.get_shader_parameter(&"xxi_page_damp") == null
		and pass_material.shader.code.begins_with("#define XXI_PACKED_WATER"))
	var plain: ShaderMaterial = XxiMaterials.reflection_for({"xxi_page_wet": uniforms["xxi_page_water"]})
	h.check("xxi.packs.reflection_unpacked_unchanged", not plain.shader.code.contains("#define XXI_PACKED_WATER")
		and plain.get_shader_parameter(&"xxi_page_damp") != null)
	for name: String in ["surface.png", "water.png", "grime.png", "grey.png"]:
		var _gone: Error = DirAccess.remove_absolute(dir + "/" + name)
	var _dir_gone: Error = DirAccess.remove_absolute(dir)


## Sprint 22: the wall add-ons of a light file -- what is read, every refusal by
## name, the cell clearance, the lamp housing, and the built meshes (no body to
## collide with or pick, white vertex colour, front faces wound clockwise as
## Godot draws them, inside their envelope, no shadow, the scenery form).
func _check_xxi_props(h: TestHarness) -> void:
	var names: Dictionary = {"door lamp": true}
	var good: Array = [
		{"type": "pillar", "name": "p", "at": [4.0, 0.0, 1.0], "out": [0, 0, -1],
			"size": [0.5, 8.0, 0.2], "lamp": "door lamp"},
		{"type": "pipe", "at": [4.0, 3.0, 1.0], "out": [0, 0, -1], "size": [6.0, 0.2, 0.25]},
		{"type": "plinth", "at": [4.0, 0.0, 1.0], "out": [0, 0, -2], "size": [0.8, 0.5, 0.3],
			"material": "steel"},
	]
	var read: Dictionary = XxiProps.read_props(good, names)
	var props: Array = DictRead.as_array(read["props"])
	var reasons: PackedStringArray = read["reasons"]
	h.check("xxi.props.read", props.size() == 3 and reasons.is_empty(), str(reasons))
	if props.size() == 3:
		var pillar: XxiProps.Prop = props[0]
		var pipe: XxiProps.Prop = props[1]
		var plinth: XxiProps.Prop = props[2]
		h.check("xxi.props.values", pillar.type == "pillar" and pillar.at == Vector3(4, 0, 1)
			and pillar.size == Vector3(0.5, 8, 0.2) and pillar.lamp == "door lamp"
			and plinth.out == Vector3(0, 0, -1) and plinth.material == "steel")
		h.check("xxi.props.default_materials", pillar.material == "steel" and pipe.material == "steel"
			and DictRead.as_string(XxiProps.DEFAULT_MATERIAL["plinth"]) == "hazard")
		# The frame: x along the wall, y up, z out of it.
		h.check("xxi.props.frame", pillar.point(Vector3(0, 0, 0.2)).is_equal_approx(Vector3(4, 0, 0.8))
			and pillar.point(Vector3(0, 2, 0)).is_equal_approx(Vector3(4, 2, 1)))
		# The footprint and the cells: a cell centred 0.8 m in front of the wall
		# face is clear of a 0.15 m deep body and not of a 0.2 m one.
		h.check("xxi.props.footprint", XxiProps.footprint(pillar).is_equal_approx(
			Rect2(Vector2(3.75, 0.8), Vector2(0.5, 0.2))), str(XxiProps.footprint(pillar)))
		# The body reaches from z 0.8 to 1.0; a cell's inner square 0.65 m about its centre.
		var cells: PackedVector2Array = PackedVector2Array([Vector2(20, 20), Vector2(4.0, 0.8 - 0.65)])
		h.equal("xxi.props.touching_the_clearance_is_allowed", XxiProps.blocked_cell(pillar, cells), -1)
		cells[1] = Vector2(4.0, 0.8 - 0.6)
		h.equal("xxi.props.reaching_into_a_cell_is_refused", XxiProps.blocked_cell(pillar, cells), 1)
		h.equal("xxi.props.cells_beside_are_clear", XxiProps.blocked_cell(pillar,
			PackedVector2Array([Vector2(5.0, 0.0), Vector2(2.9, 0.0)])), -1)
		h.equal("xxi.props.no_cells_no_refusal", XxiProps.blocked_cell(pillar, PackedVector2Array()), -1)
		h.equal("xxi.props.overlap_within_the_slack_is_allowed", XxiProps.blocked_cell(pillar,
			PackedVector2Array([Vector2(4.0, 0.8 - 0.65 + 0.0005)])), -1)
		# The housing: the glass in front of the pillar, above head height.
		h.equal("xxi.props.housing_ok", XxiProps.housing_problem(pillar, Vector3(4.0, 3.2, 0.7)), "")
		for wrong: Vector3 in [Vector3(4.0, 1.5, 0.7), Vector3(4.4, 3.2, 0.7), Vector3(4.0, 3.2, 0.79),
				Vector3(4.0, 3.2, 0.2), Vector3(4.0, 9.0, 0.7)]:
			h.check("xxi.refuse.housing_%s" % str(wrong), not XxiProps.housing_problem(pillar, wrong).is_empty())
		# Built: a fallback material (no set), a carried lamp's housing.
		var parent: Node3D = Node3D.new()
		var built: XxiProps = XxiProps.build(parent, props, null, {"door lamp": Vector3(4.0, 3.2, 0.7)})
		var pieces: Array[MeshInstance3D] = []
		for child: Node in built.get_children():
			if child is MeshInstance3D:
				pieces.append(child as MeshInstance3D)
		var bodies: int = 0
		var stack: Array[Node] = [built]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			stack.append_array(node.get_children())
			if node is CollisionObject3D or node is CollisionShape3D:
				bodies += 1
		h.check("xxi.props.built", pieces.size() == 4 and built.get_child_count() == 4
			and built.get_parent() == parent, str(pieces.size()))
		h.equal("xxi.props.no_collision_body", bodies, 0)
		var shadowless: bool = true
		var scenery_form: bool = true
		var white: bool = true
		var clockwise: bool = true
		var inside: bool = true
		for at: int in range(pieces.size()):
			var piece: MeshInstance3D = pieces[at]
			shadowless = shadowless and piece.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var material: ShaderMaterial = piece.material_override as ShaderMaterial
			scenery_form = (scenery_form and material != null
				and material.shader.code.contains("#define XXI_PROP")
				and material.shader.code.contains("#define XXI_SCENERY"))
			var arrays: Array = piece.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null \
				else PackedInt32Array()
			if index.is_empty():
				index = PackedInt32Array(range(points.size()))
			for colour: Color in colours:
				white = white and colour == Color(1, 1, 1, 1)
			for t: int in range(0, index.size(), 3):
				var a: Vector3 = points[index[t]]
				var newell: Vector3 = (points[index[t + 1]] - a).cross(points[index[t + 2]] - a)
				# Godot's front face is clockwise: the stored winding's normal points away.
				if newell.length() > 1e-9:
					clockwise = clockwise and newell.dot(normals[index[t]]) < 0.0
			# Every body vertex inside its prop's envelope (the housing reaches past it).
			if at != 1:
				var owner: XxiProps.Prop = props[0 if at == 0 else at - 1]
				for p: Vector3 in points:
					var local: Vector3 = owner.frame().inverse() * (p - owner.at)
					inside = inside and absf(local.x) <= owner.size.x * 0.5 + 1e-4 \
						and local.y >= -1e-4 and local.y <= owner.size.y + 1e-4 \
						and local.z >= -1e-4 and local.z <= owner.size.z + 1e-4
		h.check("xxi.props.cast_no_shadow", shadowless)
		h.check("xxi.props.scenery_form_material", scenery_form)
		h.check("xxi.props.white_vertex_colour", white)
		h.check("xxi.props.front_faces_clockwise", clockwise)
		h.check("xxi.props.bodies_inside_their_envelope", inside)
		h.check("xxi.props.map_view_hides", not XxiProps.shown_from(Vector3(0.0, -0.99, -0.14))
			and XxiProps.shown_from(Vector3(-0.74, -0.53, 0.42)) and XxiProps.shown_from(Vector3.ZERO))
		parent.free()
	# Refusals: each bad prop by itself, the rest kept.
	var bad: Dictionary = {
		"not_object": 5, "unknown_key": {"type": "pipe", "at": [0, 0, 0], "out": [1, 0, 0],
			"size": [1, 0.1, 0.2], "colour": 1},
		"type": {"type": "beam", "at": [0, 0, 0], "out": [1, 0, 0], "size": [1, 1, 0.2]},
		"at_count": {"type": "plinth", "at": [0, 0], "out": [1, 0, 0], "size": [1, 1, 0.2]},
		"at_text": {"type": "plinth", "at": [0, "a", 0], "out": [1, 0, 0], "size": [1, 1, 0.2]},
		"at_far": {"type": "plinth", "at": [0, 0, 1000], "out": [1, 0, 0], "size": [1, 1, 0.2]},
		"out_up": {"type": "plinth", "at": [0, 0, 0], "out": [0, 1, 0], "size": [1, 1, 0.2]},
		"out_tilted": {"type": "plinth", "at": [0, 0, 0], "out": [1, 0.2, 0], "size": [1, 1, 0.2]},
		"out_zero": {"type": "plinth", "at": [0, 0, 0], "out": [0, 0, 0], "size": [1, 1, 0.2]},
		"size_small": {"type": "plinth", "at": [0, 0, 0], "out": [1, 0, 0], "size": [1, 0.01, 0.2]},
		"size_deep": {"type": "plinth", "at": [0, 0, 0], "out": [1, 0, 0], "size": [1, 1, 0.7]},
		"size_long": {"type": "pipe", "at": [0, 0, 0], "out": [1, 0, 0], "size": [41, 0.1, 0.2]},
		"size_tall": {"type": "pillar", "at": [0, 0, 0], "out": [1, 0, 0], "size": [1, 21, 0.2]},
		"pipe_fat": {"type": "pipe", "at": [0, 0, 0], "out": [1, 0, 0], "size": [3, 0.3, 0.2]},
		"lamp_on_pipe": {"type": "pipe", "at": [0, 0, 0], "out": [1, 0, 0], "size": [3, 0.1, 0.2],
			"lamp": "door lamp"},
		"lamp_unknown": {"type": "pillar", "at": [0, 0, 0], "out": [1, 0, 0], "size": [1, 5, 0.2],
			"lamp": "no such"},
		"lamp_not_string": {"type": "pillar", "at": [0, 0, 0], "out": [1, 0, 0], "size": [1, 5, 0.2],
			"lamp": 3},
		"material_not_string": {"type": "plinth", "at": [0, 0, 0], "out": [1, 0, 0],
			"size": [1, 1, 0.2], "material": ["steel"]},
	}
	for name: String in bad:
		var one: Dictionary = XxiProps.read_props([bad[name], good[2]], names)
		var why: PackedStringArray = one["reasons"]
		h.check("xxi.refuse.prop_%s" % name, DictRead.as_array(one["props"]).size() == 1
			and why.size() == 1 and why[0].begins_with("prop 0: "), str(why))
	var not_list: PackedStringArray = XxiProps.read_props({"a": 1}, names)["reasons"]
	h.check("xxi.refuse.props_not_a_list", not_list == PackedStringArray(["`props` is not a list"]))
	var none_reasons: PackedStringArray = XxiProps.read_props(null, names)["reasons"]
	h.check("xxi.props.none_by_default", DictRead.as_array(XxiProps.read_props(null, names)["props"]).is_empty()
		and none_reasons.is_empty())
	var twice: Dictionary = XxiProps.read_props([good[0], good[0]], names)
	var twice_reasons: PackedStringArray = twice["reasons"]
	h.check("xxi.refuse.lamp_carried_twice", DictRead.as_array(twice["props"]).size() == 1
		and twice_reasons.size() == 1)
	var crowd: Array = []
	for i: int in range(XxiProps.LIMIT + 3):
		crowd.append(good[2])
	var crowded: Dictionary = XxiProps.read_props(crowd, names)
	var crowded_reasons: PackedStringArray = crowded["reasons"]
	h.check("xxi.refuse.props_over_the_limit", DictRead.as_array(crowded["props"]).size() == XxiProps.LIMIT
		and crowded_reasons.size() == 1)
	# Through the light file: lamp names, the props, a carried lamp loses its bracket.
	var file: Dictionary = {"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [{"name": "door lamp",
		"at": [4.0, 3.2, 0.7], "out": [0, 0, -1]}, {"name": 7, "at": [0, 3, 0]}], "props": good}
	var twin: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA,
		"lamps": [{"name": "a", "at": [0, 3, 0]}, {"name": "a", "at": [1, 3, 0]}]})
	h.check("xxi.refuse.lamp_name_twice", DictRead.as_array(twin["lamps"]).size() == 1
		and DictRead.as_string(twin["reason"]).contains("used twice"))
	var parsed: Dictionary = XxiLighting.read_light_file(file)
	var lamps: Array = DictRead.as_array(parsed["lamps"])
	h.check("xxi.props.light_file", lamps.size() == 1 and DictRead.as_array(parsed["props"]).size() == 3
		and DictRead.as_string(parsed["reason"]).contains("`name` must be a string"),
		DictRead.as_string(parsed["reason"]))
	if lamps.size() == 1:
		var lighting: XxiLighting = XxiLighting.new()
		var door: XxiLighting.Lamp = lamps[0]
		h.equal("xxi.props.lamp_name", door.name, "door lamp")
		lighting.lamps.append(door)
		# The plinth reaches into the cell centred 0.7 m in front of it; the others clear it.
		lighting._place_props(DictRead.as_array(parsed["props"]),
			PackedVector2Array([Vector2(4.0, 1.0 - 0.3 - 0.6)]))
		h.check("xxi.props.placed", lighting._kept_props.size() == 2 and door.housed
			and lighting._housings.has("door lamp"), str(lighting._kept_props.size()))
		lighting._build_props()
		h.check("xxi.props.built_under_the_lighting", lighting.props != null
			and lighting.props.get_parent() == lighting and lighting._kept_props.is_empty())
		lighting._add_fixture(door)
		var fixture: Node = lighting.get_node_or_null("Fixture")
		h.check("xxi.props.housed_lamp_keeps_glass_only", fixture != null
			and fixture.get_child_count() == 3, str(fixture.get_child_count() if fixture != null else -1))
		lighting.free()


## Sprint 22: the round's add-on materials -- what [method XxiMaterials.prop_problem]
## refuses by name, the uniforms of a whole one, and the dark stand-in.
func _check_xxi_prop_materials(h: TestHarness) -> void:
	var dir: String = "user://test_mesh_xxi_propmat"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var picture: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	picture.fill(Color8(60, 64, 70))
	var _s: Error = picture.save_png(dir + "/a.png")
	var whole: Dictionary = {"form": "scenery", "period_m": 2.0, "layers": {"page": {"files":
		{"albedo": "a.png", "normal": "a.png", "masks": "gone.png"}}}, "grade": {"value": 0.3, "spec_cold": 0.1}}
	h.equal("xxi.propmat.accepted", XxiMaterials.prop_problem(whole), "")
	var missing: Array[String] = []
	var uniforms: Dictionary = XxiMaterials.prop_uniforms(whole, dir, missing)
	h.check("xxi.propmat.uniforms", uniforms.get("page") is Texture2D and uniforms.has("xxi_page_normal")
		and not uniforms.has("xxi_page_masks") and missing == ["gone.png"]
		and is_equal_approx(DictRead.as_float(uniforms["xxi_grade_value"]), 0.3)
		and uniforms.has("xxi_grade_spec_cold"), str(uniforms.keys()))
	var bad: Dictionary = {
		"not_object": [], "unknown_key": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "maps": {}},
		"form": {"form": "layered", "layers": {"page": {"files": {"albedo": "a.png"}}}},
		"period_zero": {"period_m": 0, "layers": {"page": {"files": {"albedo": "a.png"}}}},
		"period_big": {"period_m": 17, "layers": {"page": {"files": {"albedo": "a.png"}}}},
		"period_text": {"period_m": "2", "layers": {"page": {"files": {"albedo": "a.png"}}}},
		"period_tiny": {"period_m": 0.01, "layers": {"page": {"files": {"albedo": "a.png"}}}},
		"detail_layer": {"layers": {"page": {"files": {"albedo": "a.png"}}, "detail": {}}},
		"unknown_map": {"layers": {"page": {"files": {"albedo": "a.png", "wet": "a.png"}}}},
		"map_not_path": {"layers": {"page": {"files": {"albedo": 3}}}},
		"no_albedo": {"layers": {"page": {"files": {"normal": "a.png"}}}},
		"grade_floor_key": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "grade": {"edge_dark": 0.2}},
		"grade_range": {"layers": {"page": {"files": {"albedo": "a.png"}}}, "grade": {"value": 9.0}},
	}
	for name: String in bad:
		h.check("xxi.refuse.propmat_%s" % name, not XxiMaterials.prop_problem(bad[name]).is_empty())
	# A set without the material: the dark stand-in, period 1, the scenery form.
	var empty: XxiMaterials = XxiMaterials.new()
	var look: Array = empty.prop_material("steel")
	var material: ShaderMaterial = look[0]
	var page: Texture2D = material.get_shader_parameter(&"page")
	h.check("xxi.propmat.stand_in", material != null and is_equal_approx(DictRead.as_float(look[1]), 1.0)
		and page != null and page.get_width() == 1 and material.shader.code.contains("#define XXI_PROP"))
	var broken: XxiMaterials = XxiMaterials.new()
	broken.index = {"base": dir, "entries": {XxiMaterials.PROPS: {"broken": {
		"layers": {"page": {"files": {"albedo": "missing.png"}}}, "period_m": 2.0}}}}
	var fallback: Array = broken.prop_material("broken")
	h.check("xxi.propmat.unreadable_is_neutral", DictRead.as_float(fallback[1]) == 1.0)
	var again: ShaderMaterial = empty.prop_material("steel")[0]
	h.check("xxi.propmat.made_once", again == material)
	for name: String in ["a.png"]:
		var _gone: Error = DirAccess.remove_absolute(dir + "/" + name)
	var _dir_gone: Error = DirAccess.remove_absolute(dir)


## Sprint 23: a lamp's wall wash (read, refused by name, through the light file,
## into the table), the wall housing and the add-ons' height over the floor, the
## add-on grime grade, and the effect pages the load builds ahead.
func _check_xxi_sprint23(h: TestHarness) -> void:
	var wall: Vector3 = Vector3(0, 0, -1)
	h.equal("xxi.wash.read", XxiLighting.read_wash({"gain": 4.6, "reach": 3.2, "width": 0.3}, wall),
		Vector3(4.6, 3.2, 0.3))
	var bad_wash: Dictionary = {
		"not_object": [1, 2, 3], "unknown_key": {"gain": 1, "reach": 2, "width": 0.3, "colour": 1},
		"gain_zero": {"gain": 0, "reach": 2, "width": 0.3},
		"gain_big": {"gain": XxiLighting.WASH_GAIN_MAX + 1.0, "reach": 2, "width": 0.3},
		"reach_short": {"gain": 1, "reach": 0.1, "width": 0.3},
		"reach_long": {"gain": 1, "reach": 13, "width": 0.3},
		"width_thin": {"gain": 1, "reach": 2, "width": 0.01},
		"width_wide": {"gain": 1, "reach": 2, "width": 5},
		"text": {"gain": "1", "reach": 2, "width": 0.3}, "missing": {"gain": 1, "reach": 2},
	}
	for name: String in bad_wash:
		h.check("xxi.refuse.wash_%s" % name, XxiLighting.read_wash(bad_wash[name], wall) is String)
	h.check("xxi.refuse.wash_on_a_ceiling", XxiLighting.read_wash({"gain": 1, "reach": 2, "width": 0.3},
		Vector3(0, -1, 0)) is String)
	var file: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [
		{"name": "washed", "at": [4.0, 3.5, 0.65], "out": [0, 0, -1], "wash": {"gain": 2, "reach": 3, "width": 0.4}},
		{"name": "broken", "at": [6.0, 3.5, 0.65], "out": [0, 0, -1], "wash": {"gain": -1, "reach": 3, "width": 0.4}},
		{"name": "plain", "at": [8.0, 3.5, 0.65], "out": [0, 0, -1]}]})
	var lamps: Array = DictRead.as_array(file["lamps"])
	h.check("xxi.wash.light_file", lamps.size() == 2
		and DictRead.as_string(file["reason"]).contains("lamp `broken`: `wash.gain`"), DictRead.as_string(file["reason"]))
	if lamps.size() == 2:
		var washed: XxiLighting.Lamp = lamps[0]
		var plain: XxiLighting.Lamp = lamps[1]
		h.check("xxi.wash.lamp", washed.wash == Vector3(2, 3, 0.4) and plain.wash == Vector3.ZERO)
		var lighting: XxiLighting = XxiLighting.new()
		lighting._table = Image.create_empty(XxiLighting.TABLE_LIMIT, XxiLighting.TABLE_ROWS, false,
			Image.FORMAT_RGBAF)
		washed.size = 0.09
		plain.size = 0.09
		lighting._write_row(0, washed)
		lighting._write_row(1, plain)
		var mark: Color = lighting._table.get_pixel(0, 2)
		var row: Color = lighting._table.get_pixel(0, XxiLighting.WASH_ROW)
		h.check("xxi.wash.row_marks_the_size_negative", is_equal_approx(mark.r, -0.09)
			and is_equal_approx(mark.g, XxiLighting.LAMP_RADIANCE / (0.09 * 0.09)), str(mark))
		h.check("xxi.wash.row", is_equal_approx(row.r, PI) and is_equal_approx(row.g, 2.0)
			and is_equal_approx(row.b, 3.0) and is_equal_approx(row.a, 0.4), str(row))
		h.check("xxi.wash.no_wash_row_empty", is_equal_approx(lighting._table.get_pixel(1, 2).r, 0.09)
			and lighting._table.get_pixel(1, XxiLighting.WASH_ROW) == Color(0, 0, 0, 0))
		# Sprint 30: a modelled fixture's spill marks the size negative too; its
		# wash row keeps no gain (a lamp without a wash), the spill row holds it.
		h.check("xxi.spill.no_spill_row_empty",
			lighting._table.get_pixel(1, XxiLighting.SPILL_ROW) == Color(0, 0, 0, 0))
		plain.spill = Vector4(PI, 2.5, 0.0, 0.15)
		lighting._write_row(1, plain)
		var spill_row: Color = lighting._table.get_pixel(1, XxiLighting.SPILL_ROW)
		h.check("xxi.spill.edge_row_empty", lighting._table.get_pixel(1, XxiLighting.SPILL_EDGE_ROW).r == 0.0)
		plain.spill_edge = 0.175
		lighting._write_row(1, plain)
		h.check("xxi.spill.edge_row", is_equal_approx(lighting._table.get_pixel(1, XxiLighting.SPILL_EDGE_ROW).r,
			0.175))
		h.check("xxi.spill.row", is_equal_approx(lighting._table.get_pixel(1, 2).r, -0.09)
			and is_zero_approx(lighting._table.get_pixel(1, XxiLighting.WASH_ROW).g)
			and is_equal_approx(spill_row.r, PI) and is_equal_approx(spill_row.g, 2.5)
			and is_equal_approx(spill_row.a, 0.15), str(spill_row))
		lighting.free()
	# The wall housing: carries its lamp inside its envelope; refusals by name.
	var names: Dictionary = {"crate lamp": true}
	var housing_entry: Dictionary = {"type": "housing", "name": "h", "at": [11.9, 6.25, 0.95], "out": [0, 0, -1],
		"size": [0.7, 0.62, 0.3], "lamp": "crate lamp"}
	var read: Dictionary = XxiProps.read_props([housing_entry], names)
	var props: Array = DictRead.as_array(read["props"])
	var housing_reasons: PackedStringArray = read["reasons"]
	h.check("xxi.housing.read", props.size() == 1 and housing_reasons.is_empty())
	var bad_housing: Dictionary = {
		"no_lamp": {"type": "housing", "at": [0, 0, 0], "out": [1, 0, 0], "size": [0.7, 0.6, 0.3]},
		"narrow": {"type": "housing", "at": [0, 0, 0], "out": [1, 0, 0], "size": [0.08, 0.6, 0.3],
			"lamp": "crate lamp"},
		"flat": {"type": "housing", "at": [0, 0, 0], "out": [1, 0, 0], "size": [0.7, 0.1, 0.3],
			"lamp": "crate lamp"},
	}
	for name: String in bad_housing:
		h.check("xxi.refuse.housing_%s" % name, DictRead.as_array(XxiProps.read_props([bad_housing[name]],
			names)["props"]).is_empty())
	if props.size() == 1:
		var housing: XxiProps.Prop = props[0]
		h.equal("xxi.housing.glass_inside", XxiProps.housing_problem(housing, Vector3(11.9, 6.6, 0.74)), "")
		for wrong: Vector3 in [Vector3(12.3, 6.6, 0.74), Vector3(11.9, 6.2, 0.74), Vector3(11.9, 6.8, 0.74),
				Vector3(11.9, 6.6, 0.93), Vector3(11.9, 6.6, 0.6)]:
			h.check("xxi.refuse.housing_glass_%s" % str(wrong),
				not XxiProps.housing_problem(housing, wrong).is_empty())
		var parent: Node3D = Node3D.new()
		var built: XxiProps = XxiProps.build(parent, props, null, {"crate lamp": Vector3(11.9, 6.6, 0.74)}, 0.5)
		var piece: MeshInstance3D = built.get_child(0) as MeshInstance3D
		var arrays: Array = piece.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var heights: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var inside: bool = true
		var measured: bool = heights.size() == points.size()
		for i: int in range(points.size()):
			var local: Vector3 = housing.frame().inverse() * (points[i] - housing.at)
			inside = inside and absf(local.x) <= 0.35 + 1e-4 and local.y >= -1e-4 and local.y <= 0.62 + 1e-4 \
				and local.z >= -1e-4 and local.z <= 0.3 + 1e-4
			if measured:
				measured = is_equal_approx(heights[i].y, points[i].y - 0.5)
		h.check("xxi.housing.built_inside_its_envelope", built.get_child_count() == 1 and inside)
		h.check("xxi.props.uv2_is_the_height_over_the_floor", measured, str(heights.size()))
		parent.free()
	# The add-on grime grade: accepted with the scenery keys, refused out of range,
	# neutral by default.
	var grimy: Dictionary = {"layers": {"page": {"files": {"albedo": "a.png"}}},
		"grade": {"value": 0.2, "grime_height": 4.8, "grime_dark": 0.7, "grime_rough": 0.6}}
	h.equal("xxi.propmat.grime_accepted", XxiMaterials.prop_problem(grimy), "")
	for name: String in ["grime_height", "grime_dark", "grime_rough"]:
		var wrong: Dictionary = grimy.duplicate(true)
		DictRead.as_dict(wrong["grade"])[name] = 25.0
		h.check("xxi.refuse.propmat_%s_range" % name, not XxiMaterials.prop_problem(wrong).is_empty())
	var none: Array[String] = []
	var uniforms: Dictionary = XxiMaterials.prop_uniforms(grimy, "", none)
	var neutral: Dictionary = XxiMaterials.prop_uniforms({}, "", none)
	h.check("xxi.propmat.grime_uniforms", is_equal_approx(DictRead.as_float(uniforms["xxi_prop_grime_height"]), 4.8)
		and is_equal_approx(DictRead.as_float(uniforms["xxi_prop_grime_dark"]), 0.7)
		and DictRead.as_float(neutral["xxi_prop_grime_height"]) == 0.0)
	# The effect pages built at load: the colour-keyed pages of the A_ models only.
	var protos: Dictionary = {
		"A_BLUT4.3DI": {"faces": [{"draw_kind": MeshBuilder.KIND_TEXTURE_MASKED, "texture": 9},
			{"draw_kind": MeshBuilder.KIND_TEXTURE_MASKED, "texture": 9}]},
		"A_CASE.3DI": {"faces": [{"draw_kind": MeshBuilder.KIND_TEXTURE_ADD, "texture": 4},
			{"draw_kind": MeshBuilder.KIND_TEXTURE_MASKED, "texture": 2},
			{"draw_kind": MeshBuilder.KIND_TEXTURE_MASKED, "texture": MeshBuilder.NO_TEXTURE}]},
		"LEVEL01E.000": {"faces": [{"draw_kind": MeshBuilder.KIND_TEXTURE_MASKED, "texture": 5}]},
	}
	h.equal("xxi.warm.effect_pages", XxiLighting.effect_pages(protos), PackedInt32Array([2, 9]))
	h.equal("xxi.warm.nothing_to_build", XxiLighting.warm_pages({}, protos), 0)
	# The build path: page 9 has a picture, page 2 none; a second load builds nothing more,
	# and a page the bank already holds is not counted.
	var dir: String = "user://test_mesh_xxi_warm"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var tile: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	tile.fill(Color8(90, 20, 20))
	var _saved: Error = tile.save_png(dir + "/p.png")
	var bank: Dictionary = {MeshBuilder.SOURCES: {9: dir + "/p.png"}}
	h.equal("xxi.warm.builds_the_keyed_page", XxiLighting.warm_pages(bank, protos), 1)
	h.check("xxi.warm.into_the_bank", DictRead.as_dict(bank.get(MeshBuilder.KEYED, {})).get(9) is Texture2D)
	h.equal("xxi.warm.second_load_builds_nothing", XxiLighting.warm_pages(bank, protos), 0)
	var seeded: Dictionary = {MeshBuilder.SOURCES: {9: dir + "/p.png"},
		MeshBuilder.KEYED: {9: ImageTexture.create_from_image(tile)}}
	h.equal("xxi.warm.held_page_not_counted", XxiLighting.warm_pages(seeded, protos), 0)
	var _gone: Error = DirAccess.remove_absolute(dir + "/p.png")
	var _dir_gone: Error = DirAccess.remove_absolute(dir)
	h.check("xxi.off_warmup", XxiLighting.OFF_PARTS.has("warmup"))


## `--xxi-off=`: every occurrence counts, a name once; an unknown name is
## reported, never taken.
func _check_xxi_off(h: TestHarness) -> void:
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray([
		"--mission=_C_141", "--xxi-off=ao,bogus", "--xxi-off=fire,ao,"]))
	h.equal("xxi.off_parts", parsed["off"], PackedStringArray(["ao", "fire"]))
	h.equal("xxi.off_unknown_reported", parsed["unknown"], PackedStringArray(["bogus"]))
	var none: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-light"]))
	h.equal("xxi.off_none", none["off"], PackedStringArray())
	h.equal("xxi.off_none_unknown", none["unknown"], PackedStringArray())


## Sprint 57, `--xxi-perf=`: read as `--xxi-off=` is, every part OFF unless
## named (no flag, no part); the names main and the sun read are known parts;
## the pool's size follows `pool2` / `pool1`; `lampunits` does nothing unless
## named.
func _check_xxi_perf(h: TestHarness) -> void:
	var parsed: Dictionary = XxiLighting.parse_perf(PackedStringArray([
		"--xxi-off=ao", "--xxi-perf=pool2,bogus", "--xxi-perf=msaa2,pool2,"]))
	h.equal("xxi.perf_parts", parsed["off"], PackedStringArray(["pool2", "msaa2"]))
	h.equal("xxi.perf_unknown_reported", parsed["unknown"], PackedStringArray(["bogus"]))
	h.equal("xxi.perf_none", XxiLighting.parse_perf(PackedStringArray(["--xxi-light", "--xxi-off=ao"]))["off"],
		PackedStringArray())
	h.equal("xxi.perf_not_off", XxiLighting.parse_off(PackedStringArray(["--xxi-perf=pool2"]))["off"],
		PackedStringArray())
	var named: Array[String] = [XxiLighting.PERF_POOL, XxiLighting.PERF_POOL_ONE,
		XxiLighting.PERF_POOL_UNSHADOWED, XxiLighting.PERF_POOL_ONE_UNSHADOWED, XxiLighting.PERF_POOL_MERGE,
		XxiLighting.PERF_LAMP_UNITS,
		XxiLighting.PERF_LAMP_BODIES, XxiLighting.PERF_FIRE_NO_SHADOW, XxiLighting.PERF_SUN,
		XxiLighting.PERF_MSAA, XxiLighting.PERF_FXAA, XxiLighting.PERF_MSAA_OFF, XxiLighting.PERF_POST_AA,
		XxiLighting.PERF_LIGHTMAP, XxiLighting.PERF_POOL_EXTRA]
	var known: bool = true
	for name: String in named:
		known = known and XxiLighting.PERF_PARTS.has(name) and not XxiLighting.OFF_PARTS.has(name)
	h.check("xxi.perf_names_known", known and named.size() == XxiLighting.PERF_PARTS.size())
	var sizes: Array[int] = []
	for perf: PackedStringArray in [PackedStringArray(), PackedStringArray(["pool2"]),
			PackedStringArray(["pool1"]), PackedStringArray(["pool2", "pool1"])]:
		sizes.append(XxiLighting.pool_size(perf))
	h.equal("xxi.perf_pool_sizes", sizes, [XxiLighting.SHADOWED, XxiLighting.SHADOWED - 1, 1, 1])
	# Sprint 57b: `pool2u` / `pool1u` keep the pool's size and shadow only its first 2 / 1 lights.
	var kept_pool: Array[int] = []
	var shadowed: Array[int] = []
	for perf: PackedStringArray in [PackedStringArray(), PackedStringArray(["pool2u"]),
			PackedStringArray(["pool1u"]), PackedStringArray(["pool1", "pool2u"])]:
		kept_pool.append(XxiLighting.pool_size(perf))
		shadowed.append(XxiLighting.shadowed_size(perf))
	h.equal("xxi.perf_pool_unshadowed", [kept_pool, shadowed], [[XxiLighting.SHADOWED, XxiLighting.SHADOWED,
		XxiLighting.SHADOWED, 1], [XxiLighting.SHADOWED, XxiLighting.SHADOWED - 1, 1, 1]])
	# With `lampunits`, only the shadowed lights are switched: the pool's unshadowed third is left alone.
	var trio: XxiLighting = XxiLighting.new()
	for at: int in range(XxiLighting.SHADOWED):
		var trio_cone: SpotLight3D = SpotLight3D.new()
		trio_cone.shadow_enabled = true
		trio.add_child(trio_cone)
		trio._cones.append(trio_cone)
		var trio_omni: OmniLight3D = OmniLight3D.new()
		trio_omni.visible = false
		trio.add_child(trio_omni)
		trio._omnis.append(trio_omni)
	trio._active = true
	trio._perf = PackedStringArray([XxiLighting.PERF_LAMP_UNITS, XxiLighting.PERF_POOL_UNSHADOWED])
	trio.follow_units([])
	h.equal("xxi.perf_pool2u_lampunits", [trio._cones[0].shadow_enabled, trio._cones[1].shadow_enabled,
		trio._cones[2].shadow_enabled], [false, false, true])
	trio.free()
	# `lampunits`: a shown cone keeps its map unless the part is named; named, it keeps it only with a
	# drawn body inside its reach.
	var idle: XxiLighting = XxiLighting.new()
	var cone: SpotLight3D = SpotLight3D.new()
	cone.shadow_enabled = true
	idle.add_child(cone)
	var omni: OmniLight3D = OmniLight3D.new()
	omni.shadow_enabled = true
	idle.add_child(omni)
	idle._cones.append(cone)
	idle._omnis.append(omni)
	idle._active = true
	idle.follow_units([])
	var kept: bool = cone.shadow_enabled
	idle._perf = PackedStringArray([XxiLighting.PERF_LAMP_UNITS])
	idle.follow_units([])
	h.check("xxi.perf_lampunits_only_named", kept and not cone.shadow_enabled and not omni.shadow_enabled)
	idle.free()
	# Sprint 133, `lampunits` off and gated: without the part, or with it but no look (`_active`) or no shadows
	# (`--xxi-off=shadows`), `follow_units` changes no light and records nothing, and never reads a body (a node
	# outside the tree would fail a global read); a shadowless light is not switched on either.
	var stray: Node3D = Node3D.new()
	for gate: Array in [[PackedStringArray(), PackedStringArray(), true], [PackedStringArray(["pool2", "sun1", "lampbodies"]),
			PackedStringArray(), true], [PackedStringArray([XxiLighting.PERF_LAMP_UNITS]), PackedStringArray(), false],
			[PackedStringArray([XxiLighting.PERF_LAMP_UNITS]), PackedStringArray(["shadows"]), true]]:
		var gated: XxiLighting = XxiLighting.new()
		var gated_cone: SpotLight3D = SpotLight3D.new()
		gated_cone.shadow_enabled = true
		var gated_dark: OmniLight3D = OmniLight3D.new()
		gated_dark.shadow_enabled = false
		gated.add_child(gated_cone)
		gated.add_child(gated_dark)
		gated._cones.append(gated_cone)
		gated._omnis.append(gated_dark)
		var gate_perf: PackedStringArray = gate[0]
		var gate_off: PackedStringArray = gate[1]
		var gate_active: bool = gate[2]
		gated._perf = gate_perf
		gated._off = gate_off
		gated._active = gate_active
		gated.follow_units([stray])
		h.check("xxi.perf_lampunits_gated_%s_%s_%s" % [",".join(gate_perf), ",".join(gate_off), gate_active],
			gated_cone.shadow_enabled and not gated_dark.shadow_enabled and gated._unit_points.is_empty())
		gated.free()
	stray.free()
	# `lampunits` on with no unit drawn: a shown shadowed light goes without its map, a light not shown is left as
	# it is, a shadowless one stays shadowless; with `pool1u` only the first light is switched.
	var mixed: XxiLighting = XxiLighting.new()
	var mixed_lights: Array[SpotLight3D] = []
	for mixed_state: Array in [[true, true], [true, false], [false, true], [true, true]]:
		var mixed_cone: SpotLight3D = SpotLight3D.new()
		mixed_cone.shadow_enabled = mixed_state[0]
		mixed_cone.visible = mixed_state[1]
		mixed.add_child(mixed_cone)
		mixed._cones.append(mixed_cone)
		mixed_lights.append(mixed_cone)
		var mixed_omni: OmniLight3D = OmniLight3D.new()
		mixed_omni.visible = false
		mixed.add_child(mixed_omni)
		mixed._omnis.append(mixed_omni)
	mixed._active = true
	mixed._perf = PackedStringArray([XxiLighting.PERF_LAMP_UNITS])
	mixed.follow_units([])
	h.equal("xxi.perf_lampunits_shown_only", mixed_lights.map(func(l: SpotLight3D) -> bool: return l.shadow_enabled),
		[false, true, false, true], "a hidden light keeps its map, one past the shadowed pool is left alone (SHADOWED is 3); no unit is in reach, so none is switched on")
	for mixed_light: SpotLight3D in mixed_lights:
		mixed_light.shadow_enabled = true
		mixed_light.visible = true
	mixed._perf = PackedStringArray([XxiLighting.PERF_LAMP_UNITS, XxiLighting.PERF_POOL_ONE_UNSHADOWED])
	mixed.follow_units([])
	h.equal("xxi.perf_lampunits_pool1u", mixed_lights.map(func(l: SpotLight3D) -> bool: return l.shadow_enabled),
		[false, true, true, true], "only the first (shadowed) light is switched with pool1u")
	mixed.free()
	# The reach: across the floor for a cone (height ignored), in space for an omni.
	var lamp: Vector3 = Vector3(0.0, 10.0, 0.0)
	var reach: float = XxiLighting.POOL_METRES * 1.3 + XxiLighting.UNIT_SHADOW_MARGIN
	h.check("xxi.perf_reach_cone", XxiLighting.in_reach(lamp, true, reach,
		PackedVector3Array([Vector3(reach + 1.0, 0.0, 0.0), Vector3(reach - 0.1, 0.0, 0.0)]))
		and not XxiLighting.in_reach(lamp, true, reach, PackedVector3Array([Vector3(reach, 0.0, 1.0)])))
	h.check("xxi.perf_reach_omni", not XxiLighting.in_reach(lamp, false, 9.0,
		PackedVector3Array([Vector3(0.5, 0.0, 0.0)])) and XxiLighting.in_reach(lamp, false, 11.0,
		PackedVector3Array([Vector3(0.5, 0.0, 0.0)])))
	# The reach is inclusive at its edge, any one point of several is enough, a cone ignores height and an omni
	# does not; the margin past a light's reach is the documented 2 m.
	h.check("xxi.perf_reach_edge", XxiLighting.in_reach(lamp, true, 10.0, PackedVector3Array([Vector3(0.0, 500.0, 10.0)]))
		and XxiLighting.in_reach(lamp, true, 10.0, PackedVector3Array([Vector3(99.0, 0.0, 0.0), Vector3(0.0, 0.0, -10.0)]))
		and not XxiLighting.in_reach(lamp, true, 10.0, PackedVector3Array([Vector3(99.0, 0.0, 0.0), Vector3(10.01, 0.0, 0.0)]))
		and XxiLighting.in_reach(lamp, false, 10.0, PackedVector3Array([Vector3.ZERO]))
		and not XxiLighting.in_reach(lamp, false, 9.99, PackedVector3Array([Vector3.ZERO]))
		and is_equal_approx(XxiLighting.UNIT_SHADOW_MARGIN, 2.0))
	h.check("xxi.perf_reach_none", not XxiLighting.in_reach(lamp, true, reach, PackedVector3Array()))
	var none: PackedStringArray = PackedStringArray()
	var every: PackedStringArray = PackedStringArray(XxiLighting.PERF_PARTS)
	var plain: OmniLight3D = OmniLight3D.new()
	var default_mask: int = plain.shadow_caster_mask
	plain.free()
	h.check("xxi.perf_casters", XxiLighting.lamp_casters(none) == default_mask
		and XxiLighting.lamp_casters(every) == XxiLighting.BODY_CASTERS)
	h.check("xxi.perf_fire", XxiLighting.fire_shadowed(none, none)
		and not XxiLighting.fire_shadowed(none, every)
		and not XxiLighting.fire_shadowed(PackedStringArray(["shadows"]), none))
	var two: PackedStringArray = PackedStringArray([XxiLighting.PERF_MSAA])
	h.equal("xxi.perf_msaa", [XxiLighting.msaa_mode(true, none), XxiLighting.msaa_mode(true, two),
		XxiLighting.msaa_mode(false, two)], [Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED])
	# Sprint 58: `msaa0` turns MSAA off, and wins over `msaa2`.
	h.equal("xxi.perf_msaa_off", [XxiLighting.msaa_mode(true, every),
		XxiLighting.msaa_mode(true, PackedStringArray([XxiLighting.PERF_MSAA_OFF]))],
		[Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED])
	# Sprint 58: `postaa` shows the pass only where the preset wants anti-aliasing; the layer sits below
	# every 2D layer the game makes, is hidden until shown and never takes the mouse.
	h.equal("xxi.perf_post_aa", [XxiLighting.post_aa(true, none), XxiLighting.post_aa(true, every),
		XxiLighting.post_aa(false, every)], [false, true, false])
	var pass_layer: XxiPostAa = XxiPostAa.create()
	var pass_rect: ColorRect = pass_layer.get_child(0) as ColorRect
	var pass_material: ShaderMaterial = pass_rect.material as ShaderMaterial if pass_rect != null else null
	# Below the default canvas (0) and the lowest CanvasLayer the game makes (the debug overlay, 1).
	h.check("xxi.post_aa_layer", pass_layer.layer < 0 and pass_layer.layer < MissionHud.HUD_LAYER
		and not pass_layer.visible and pass_rect != null
		and pass_rect.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and pass_material != null and pass_material.shader != null
		and pass_material.shader.get_mode() == Shader.MODE_CANVAS_ITEM)
	pass_layer.show_for(true)
	var shown: bool = pass_layer.visible
	pass_layer.show_for(false)
	h.check("xxi.post_aa_show", shown and not pass_layer.visible)
	pass_layer.free()
	# The edge mask: a spatial quad, last of the transparent pass, casting nothing.
	var mask: MeshInstance3D = XxiPostAa.mask_quad()
	var mask_material: ShaderMaterial = mask.material_override as ShaderMaterial
	h.check("xxi.post_aa_mask", mask_material != null and mask_material.shader != null
		and mask_material.shader.get_mode() == Shader.MODE_SPATIAL
		and mask_material.render_priority == Material.RENDER_PRIORITY_MAX
		and mask.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	mask.free()
	# The look hangs the mask under the camera only with `postaa`, and hides it with the look.
	var hung: Array[bool] = []
	var hidden_with_look: bool = false
	for perf: PackedStringArray in [none, PackedStringArray([XxiLighting.PERF_POST_AA])]:
		var look: XxiLighting = XxiLighting.new()
		look._perf = perf
		var eye: Camera3D = Camera3D.new()
		look._add_post_mask(eye)
		hung.append(eye.get_node_or_null(NodePath(XxiPostAa.MASK_NAME)) != null and look._post_mask != null)
		if look._post_mask != null:
			look.set_active(false)
			hidden_with_look = not look._post_mask.visible
		eye.free()
		look.free()
	h.equal("xxi.post_aa_mask_hung", hung, [false, true])
	h.check("xxi.post_aa_mask_hidden", hidden_with_look)
	h.equal("xxi.perf_fxaa", [XxiLighting.screen_aa_mode(true, none), XxiLighting.screen_aa_mode(true, every),
		XxiLighting.screen_aa_mode(false, every)], [Viewport.SCREEN_SPACE_AA_DISABLED,
		Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_DISABLED])
	# `poolmerge`: two overhead lamps stacked over one spot share the nearer one's light, a third farther off
	# keeps its own; an omni lamp is never folded; the weight carries the folded cone's floor light.
	var merging: XxiLighting = XxiLighting.new()
	var stacked: Array[XxiLighting.Lamp] = []
	for at: Vector3 in [Vector3(0.0, 8.0, 0.0), Vector3(0.5, 13.0, 0.0), Vector3(6.0, 8.0, 0.0),
			Vector3(0.2, 3.0, 0.0)]:
		var stack_lamp: XxiLighting.Lamp = XxiLighting.Lamp.new()
		stack_lamp.position = at
		stack_lamp.height = at.y
		stack_lamp.pool = at.y > XxiLighting.CEILING_METRES
		stack_lamp.colour = Color(0.8, 0.9, 1.0)
		stacked.append(stack_lamp)
	var kept_lamps: Array[XxiLighting.Lamp] = merging._fold(stacked)
	var host_list: Array = DictRead.as_array(merging._folds.get(stacked[0], []))
	var pair: Array = host_list[0] if host_list.size() == 1 else []
	h.check("xxi.perf_poolmerge", kept_lamps.size() == 3 and kept_lamps[0] == stacked[0]
		and kept_lamps[1] == stacked[2] and kept_lamps[2] == stacked[3] and stacked[1].folded
		and not stacked[3].folded and pair.size() == 2 and is_equal_approx(DictRead.as_float(pair[1]),
		XxiLighting.cone_window(13.0) / XxiLighting.cone_window(8.0)), str(kept_lamps.size()))
	h.check("xxi.perf_cone_window", XxiLighting.cone_window(13.0) < XxiLighting.cone_window(8.0)
		and XxiLighting.cone_window(0.0) == 1.0)
	merging.free()
	# The fold drawn: the host's light carries the folded lamp's energy times its weight, and the table draws
	# no pool of its own for a folded lamp (row 2's third channel 0, as for a lamp with a real light).
	var drawn: XxiLighting = XxiLighting.new()
	var host: XxiLighting.Lamp = XxiLighting.Lamp.new()
	var guest: XxiLighting.Lamp = XxiLighting.Lamp.new()
	for each: XxiLighting.Lamp in [host, guest]:
		each.intensity = 2.0
		each.size = 0.1
		drawn.lamps.append(each)
	var host_light: SpotLight3D = SpotLight3D.new()
	drawn.add_child(host_light)
	host.light = host_light
	guest.folded = true
	drawn._folds = {host: [[guest, 0.5]]}
	drawn._shadow_focus = Vector3.ZERO
	drawn._animate(0.0)
	h.check("xxi.perf_poolmerge_energy", is_equal_approx(host_light.light_energy,
		2.0 * XxiLighting.LIGHT_ENERGY * 1.5), str(host_light.light_energy))
	drawn._table = Image.create_empty(XxiLighting.TABLE_LIMIT, XxiLighting.TABLE_ROWS, false, Image.FORMAT_RGBAF)
	drawn._write_row(0, guest)
	var folded_row: float = drawn._table.get_pixel(0, 2).b
	guest.folded = false
	drawn._write_row(1, guest)
	h.check("xxi.perf_poolmerge_table", folded_row == 0.0 and drawn._table.get_pixel(1, 2).b == 1.0,
		"%f %f" % [folded_row, drawn._table.get_pixel(1, 2).b])
	drawn.free()
	# `sun1`: the body light loses its map, the scene light keeps its own.
	var sun: SunShadow = SunShadow.new()
	var on_bodies: DirectionalLight3D = sun.get_node("SunOnBodies") as DirectionalLight3D
	var before: bool = on_bodies.shadow_enabled
	sun.single_map()
	h.check("xxi.perf_sun1", before and not on_bodies.shadow_enabled and sun.shadow_enabled)
	sun.free()


## Sprint 46, `--xxi-camera` ([XxiCamera]): asked for by the flag alone, left
## out by `--xxi-off=camera`; the start goes two of the rig's own notches in,
## and two notches out land on the start placement to the unit -- also where it
## stands on the box's ceiling, which a plain rounded round trip can overshoot
## and so refuse. The memory survives a pan, is forgotten by anything else and
## never enters the rig's saved state.
func _check_xxi_camera(h: TestHarness) -> void:
	h.check("xxi_camera.no_flag", not XxiCamera.requested(PackedStringArray(["--xxi-light", "--xxi-units"])))
	h.check("xxi_camera.flag", XxiCamera.requested(PackedStringArray([XxiCamera.ARG])))
	h.check("xxi_camera.off", not XxiCamera.requested(PackedStringArray([XxiCamera.ARG, "--xxi-off=ao,camera"])))
	var unknown: PackedStringArray = XxiLighting.parse_off(PackedStringArray(["--xxi-off=camera"]))["unknown"]
	h.check("xxi_camera.off_name_known", XxiLighting.OFF_PARTS.has(XxiCamera.OFF_PART) and unknown.is_empty())
	h.equal("xxi_camera.notches", XxiCamera.START_NOTCHES, 2)
	h.equal("xxi_camera.null_rig", XxiCamera.start_nearer(null), 0)
	# A flat 40 x 30 map under a 12 m ceiling (19200, `_C_141`'s), the eye on it.
	var ceiling: int = 19200
	var heights: PackedInt32Array = PackedInt32Array()
	heights.resize(40 * 30)
	heights.fill(0)
	var rig: CameraRig = CameraRig.new()
	rig.setup(40, 30, heights, ceiling)
	var target: Vector3i = Vector3i(48000, 40000, 2880)
	var start: Vector3i = Vector3i(48000 + 22401, 40000 + 12799, ceiling)
	rig.set_now(start, target)
	var state_before: Dictionary = rig.state()
	h.equal("xxi_camera.taken", XxiCamera.start_nearer(rig), 2)
	h.equal("xxi_camera.remembered", rig.remembered_notches(), 2)
	var near: float = Vector3(rig.eye_goal() - target).length()
	var far: float = Vector3(start - target).length()
	h.check("xxi_camera.two_notches_in", absf(near - far / pow(CameraRig.ZOOM_STEP, 2.0)) < 2.0,
		"%.1f from %.1f" % [near, far])
	h.equal("xxi_camera.target_kept", rig.target_goal(), target)
	h.equal("xxi_camera.no_state_added", rig.state().keys(), state_before.keys())
	# The notches are the plain zoom's own: two wheel notches in, the same eye.
	var plain: CameraRig = CameraRig.new()
	plain.setup(40, 30, heights, ceiling)
	plain.set_now(start, target)
	plain.zoom_by(-1.0)
	plain.zoom_by(-1.0)
	h.equal("xxi_camera.same_notches_as_the_wheel", rig.eye_goal(), plain.eye_goal())
	rig.zoom_by(1.0)
	rig.zoom_by(1.0)
	h.equal("xxi_camera.two_out_is_the_start", rig.eye_goal(), start)
	rig.zoom_by(1.0)
	h.equal("xxi_camera.ceiling_still_holds", rig.eye_goal(), start)
	# Why the memory: from this start the plain zoom's rounding lands one unit
	# off on the way back (y 52799 -> 52800), measured in sprint 46.
	plain.zoom_by(1.0)
	plain.zoom_by(1.0)
	h.check("xxi_camera.plain_round_trip_drifts", plain.eye_goal() != start, str(plain.eye_goal()))
	# In and out again within the start's own notches stays exact.
	rig.set_now(start, target)
	var _in: int = XxiCamera.start_nearer(rig)
	rig.zoom_by(1.0)
	rig.zoom_by(-1.0)
	h.equal("xxi_camera.in_again_remembered", rig.remembered_notches(), 2)
	rig.zoom_by(1.0)
	rig.zoom_by(1.0)
	h.equal("xxi_camera.out_in_out_is_the_start", rig.eye_goal(), start)
	# A pan keeps the memory, relative to the new target.
	rig.set_now(start, target)
	_in = XxiCamera.start_nearer(rig)
	h.check("xxi_camera.pan", rig.pan_units(Vector2i(3200, 0)))
	rig.zoom_by(1.0)
	rig.zoom_by(1.0)
	h.equal("xxi_camera.pan_keeps_it", rig.eye_goal() - rig.target_goal(), start - target)
	# A settled flight stops short of its goal: the start is that view, goals and all.
	rig.set_now(target + Vector3i(9000, 5000, 15000), target + Vector3i(1600, 800, 0))
	var _frames: int = rig.fly(start, target)
	rig.settle()
	var four: Array[Vector3i] = [rig.eye(), rig.target(), rig.eye_goal(), rig.target_goal()]
	h.check("xxi_camera.settled_short_of_goal", four[0] != four[2] or four[1] != four[3], str(four))
	_in = XxiCamera.start_nearer(rig)
	rig.zoom_by(1.0)
	rig.zoom_by(1.0)
	var back: Array[Vector3i] = [rig.eye(), rig.target(), rig.eye_goal(), rig.target_goal()]
	h.equal("xxi_camera.settled_start_restored", back, four)
	# A further notch in, then out, is the plain zoom from there on.
	rig.set_now(start, target)
	_in = XxiCamera.start_nearer(rig)
	plain.set_now(rig.eye_goal(), target)
	rig.zoom_by(-1.0)
	plain.zoom_by(-1.0)
	rig.zoom_by(1.0)
	plain.zoom_by(1.0)
	rig.zoom_by(1.0)
	plain.zoom_by(1.0)
	h.equal("xxi_camera.forgotten_after_other_zoom", rig.eye_goal(), plain.eye_goal())
	h.equal("xxi_camera.forgotten_count", rig.remembered_notches(), 0)
	# A load forgets it.
	rig.set_now(start, target)
	_in = XxiCamera.start_nearer(rig)
	var nearer: Vector3i = rig.eye_goal()
	rig.apply_state(rig.state())
	h.equal("xxi_camera.forgotten_on_load", rig.remembered_notches(), 0)
	plain.set_now(nearer, target)
	rig.zoom_by(1.0)
	plain.zoom_by(1.0)
	h.equal("xxi_camera.plain_after_load", rig.eye_goal(), plain.eye_goal())
	rig.free()
	plain.free()
	_check_xxi_camera_views(h)


## Sprint 70, `--xxi-camera-views=` ([method XxiCamera.open_view]): the file's
## checks refuse anything but whole moves in bounds; an entry is the player's
## own moves in the player's order -- turns as the arrow keys, notches as the
## wheel's (and as undoable as the plain start's), the pan as a drag -- a
## refused turn or pan is not made, and no key joins the rig's saved state.
func _check_xxi_camera_views(h: TestHarness) -> void:
	h.equal("xxi_camera_views.no_arg", XxiCamera.views_path_from_args(PackedStringArray([XxiCamera.ARG])), "")
	h.equal("xxi_camera_views.arg", XxiCamera.views_path_from_args(
		PackedStringArray([XxiCamera.ARG, XxiCamera.VIEWS_ARG + "C:/v.json"])), "C:/v.json")
	h.equal("xxi_camera_views.defaults", XxiCamera.entry_from({}),
		{"turn": 0, "notches": XxiCamera.START_NOTCHES, "pan": Vector2i.ZERO})
	h.equal("xxi_camera_views.parsed", XxiCamera.entry_from(
		XxiMaterials.parse_json('{"turn": -1, "notches": 3, "pan": [2, -8]}')),
		{"turn": -1, "notches": 3, "pan": Vector2i(2, -8)})
	var bad: Array = [[], {"zoom": 1}, {"turn": 3}, {"turn": 0.5}, {"notches": -1},
		{"notches": XxiCamera.NOTCH_LIMIT + 1}, {"pan": [1]}, {"pan": [0, XxiCamera.PAN_LIMIT + 1]},
		{"pan": "0,0"}, {"turn": "1"}, {"notches": true}]
	var refused: int = 0
	for raw: Variant in bad:
		if XxiCamera.entry_from(raw).has("error"):
			refused += 1
	h.equal("xxi_camera_views.refused", refused, bad.size())
	var wrong: Dictionary = XxiCamera.views_from({"missions": {"_C_140": {}}})
	var wrong_errors: PackedStringArray = wrong["errors"]
	h.check("xxi_camera_views.schema", DictRead.as_dict(wrong["views"]).is_empty() and wrong_errors.size() == 1)
	var mixed: Dictionary = XxiCamera.views_from(XxiMaterials.parse_json(
		'{"schema": "%s", "missions": {"_C_140": {"turn": 1}, "_C_142": {"turn": 9}}}' % XxiCamera.VIEWS_SCHEMA))
	var views: Dictionary = DictRead.as_dict(mixed["views"])
	var errors: PackedStringArray = mixed["errors"]
	h.check("xxi_camera_views.mixed", views.keys() == ["_C_140"] and errors.size() == 1
		and errors[0].begins_with("_C_142"), "%s %s" % [views, errors])
	h.check("xxi_camera_views.missing_file",
		DictRead.as_dict(XxiCamera.load_views("res://no/such/views.json")["views"]).is_empty())
	var typo: Dictionary = XxiCamera.views_from({"schema": XxiCamera.VIEWS_SCHEMA,
		"missions": {"C_140": {}, "_c_140": {}, "_S_03": {}}})
	var typo_errors: PackedStringArray = typo["errors"]
	h.check("xxi_camera_views.mission_names", DictRead.as_dict(typo["views"]).keys() == ["_S_03"]
		and typo_errors.size() == 2, str(typo))
	# A real file, read back.
	var file_path: String = "user://test_mesh_xxi_camera_views.json"
	var file: FileAccess = FileAccess.open(file_path, FileAccess.WRITE)
	file.store_string('{"schema": "%s", "missions": {"_C_142": {"turn": -1, "notches": 4, "pan": [3, -4]}}}'
		% XxiCamera.VIEWS_SCHEMA)
	file.close()
	var read: Dictionary = XxiCamera.load_views(file_path)
	var _removed: Error = DirAccess.remove_absolute(file_path)
	h.equal("xxi_camera_views.file", DictRead.as_dict(read["views"]),
		{"_C_142": {"turn": -1, "notches": 4, "pan": Vector2i(3, -4)}})
	h.check("xxi_camera_views.made_as_asked",
		XxiCamera.made_as_asked({"turn": 1, "notches": 2, "pan": Vector2i(1, 0)},
			{"turned": 1, "notches": 2, "panned": true})
		and not XxiCamera.made_as_asked({"turn": 2, "notches": 2, "pan": Vector2i.ZERO},
			{"turned": 1, "notches": 2, "panned": false}))
	h.equal("xxi_camera_views.null_rig", XxiCamera.open_view(null, {"turn": 1}),
		{"turned": 0, "notches": 0, "panned": false})
	# The same flat map and start as [method _check_xxi_camera].
	var ceiling: int = 19200
	var heights: PackedInt32Array = PackedInt32Array()
	heights.resize(40 * 30)
	heights.fill(0)
	var target: Vector3i = Vector3i(48000, 40000, 2880)
	var start: Vector3i = Vector3i(48000 + 22401, 40000 + 12799, ceiling)
	var rig: CameraRig = CameraRig.new()
	rig.setup(40, 30, heights, ceiling)
	var plain: CameraRig = CameraRig.new()
	plain.setup(40, 30, heights, ceiling)
	# No turn, no pan: the plain start, to the unit.
	rig.set_now(start, target)
	var state_before: Dictionary = rig.state()
	h.equal("xxi_camera_views.plain_entry", XxiCamera.open_view(rig, XxiCamera.entry_from({})),
		{"turned": 0, "notches": 2, "panned": false})
	plain.set_now(start, target)
	var _two: int = XxiCamera.start_nearer(plain)
	h.equal("xxi_camera_views.plain_entry_is_the_start", [rig.eye(), rig.eye_goal(), rig.target_goal()],
		[plain.eye(), plain.eye_goal(), plain.target_goal()])
	h.equal("xxi_camera_views.no_state_added", rig.state().keys(), state_before.keys())
	h.equal("xxi_camera_views.state_is_the_plain_start", rig.state(), plain.state())
	# A turn is the arrow key's, flown and settled; the notches after it are
	# undoable back onto the turned placement.
	rig.set_now(start, target)
	plain.set_now(start, target)
	var made: Dictionary = XxiCamera.open_view(rig, XxiCamera.entry_from({"turn": -1, "notches": 3}))
	h.equal("xxi_camera_views.turned", [made["turned"], made["notches"], rig.quadrant()], [-1, 3, 3])
	plain.rotate_step(-1)
	plain.settle()
	var turned: Vector3i = plain.eye_goal()
	plain.zoom_by(-1.0)
	plain.zoom_by(-1.0)
	plain.zoom_by(-1.0)
	h.equal("xxi_camera_views.turn_is_the_key", rig.eye_goal(), plain.eye_goal())
	rig.zoom_by(1.0)
	rig.zoom_by(1.0)
	rig.zoom_by(1.0)
	h.equal("xxi_camera_views.out_is_the_turned_placement", rig.eye_goal(), turned)
	# The pan is the drag's: eighths of a field at the 640-pixel width, ahead
	# along the view.
	rig.set_now(start, target)
	plain.set_now(start, target)
	made = XxiCamera.open_view(rig, XxiCamera.entry_from({"notches": 0, "pan": [0, 8]}))
	plain.pan(Vector2(0.0, -8.0), XxiCamera.PAN_WIDTH)
	h.check("xxi_camera_views.panned", DictRead.as_bool(made["panned"])
		and rig.target_goal() == plain.target_goal() and rig.eye_goal() == plain.eye_goal())
	var moved: Vector3i = rig.target_goal() - target
	var ahead: Vector2 = -Vector2(float(start.x - target.x), float(start.y - target.y)).normalized()
	h.check("xxi_camera_views.pan_ahead", moved.z == 0 and absf(Vector2(moved.x, moved.y).length() - 3200.0) < 2.0
		and Vector2(moved.x, moved.y).normalized().dot(ahead) > 0.999, str(moved))
	# A pan off the map is refused, as the drag's is.
	rig.set_now(Vector3i(4000 + 22401, 4000 + 12799, ceiling), Vector3i(4000, 4000, 2880))
	made = XxiCamera.open_view(rig, XxiCamera.entry_from({"notches": 0, "pan": [0, 32]}))
	h.check("xxi_camera_views.pan_refused", not DictRead.as_bool(made["panned"])
		and rig.target_goal() == Vector3i(4000, 4000, 2880), str(rig.target_goal()))
	# A turn the map refuses (the eye would stand in a wall) is not made.
	var walled: PackedInt32Array = heights.duplicate()
	walled[9 * 40 + 22] = ceiling
	var boxed: CameraRig = CameraRig.new()
	boxed.setup(40, 30, walled, ceiling)
	boxed.set_now(start, target)
	made = XxiCamera.open_view(boxed, XxiCamera.entry_from({"turn": 1, "notches": 0}))
	h.check("xxi_camera_views.turn_refused", DictRead.as_int(made["turned"]) == 0 and boxed.quadrant() == 0
		and boxed.eye_goal() == start, "%s %s" % [made, boxed.eye_goal()])
	# Two turns right where the second would stand in a wall: one is made.
	var half: PackedInt32Array = heights.duplicate()
	half[9 * 40 + 8] = ceiling
	var stopped: CameraRig = CameraRig.new()
	stopped.setup(40, 30, half, ceiling)
	stopped.set_now(start, target)
	made = XxiCamera.open_view(stopped, XxiCamera.entry_from({"turn": 2, "notches": 0}))
	h.check("xxi_camera_views.second_turn_refused", DictRead.as_int(made["turned"]) == 1
		and stopped.quadrant() == 1 and stopped.eye_goal() == Vector3i(start.x, target.y - 12799, ceiling),
		"%s %s" % [made, stopped.eye_goal()])
	# The pan's right is SHIFT+RIGHT's (+x pixels): from this start, looking
	# along (-x, -y), it moves the target by (-, +) in x, y, a quarter off ahead.
	stopped.free()
	rig.set_now(start, target)
	made = XxiCamera.open_view(rig, XxiCamera.entry_from({"notches": 0, "pan": [8, 0]}))
	var side: Vector3i = rig.target_goal() - target
	h.check("xxi_camera_views.pan_right", side.x < 0 and side.y > 0 and side.z == 0
		and absf(Vector2(side.x, side.y).dot(ahead)) < 2.0, str(side))
	rig.free()
	plain.free()
	boxed.free()


## The cloaked body (PC_003, [constant HdModels.CLOAK_META]): its twin is the cloak with one rim pass per shift
## after it, its parts cast no shadow and it gets no contact disc, also when dressed twice.
func _check_xxi_cloak(h: TestHarness) -> void:
	var units: XxiUnits = XxiUnits.create(PackedStringArray([XxiUnits.ARG]))
	units.set_active(true)
	var hd: ShaderMaterial = ShaderMaterial.new()
	hd.shader = load(HdModels.SHADER) as Shader
	hd.set_meta(HdModels.CLOAK_META, true)
	var node: Node3D = Node3D.new()
	var body: CharismaBody = CharismaBody.new()
	node.add_child(body)
	var part: MeshInstance3D = MeshInstance3D.new()
	part.material_override = hd
	body.add_child(part)
	units.dress(node, body, 1.8)
	units.dress(node, body, 1.8)
	var twin: ShaderMaterial = part.material_override as ShaderMaterial
	var lines: int = 0
	var line: ShaderMaterial = twin.next_pass as ShaderMaterial
	while line != null:
		if line.shader.resource_path == XxiUnits.CLOAK_RIM_SHADER and line.render_priority == XxiUnits.CLOAK_RIM_PRIORITY:
			lines += 1
		line = line.next_pass as ShaderMaterial
	h.check("xxi_units.cloak_twin", twin.shader.resource_path == XxiUnits.CLOAK_SHADER
		and lines == XxiUnits.CLOAK_RIM_SHIFTS.size())
	h.check("xxi_units.cloak_no_shadow", part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and node.get_child_count() == 1)
	node.free()


## Sprint 26, `--xxi-units` ([XxiUnits]): nothing without the flag or outside
## the enhanced preset; dressed, a 1997 part gets the stencil overlay, a
## replaced part its twin material with the same maps, the node one contact
## shadow sized by the height; `--xxi-off=` leaves each part out; the
## occlusion pass gets the stencil test and its draw order. Off by default in
## the project's globals.
func _check_xxi_units(h: TestHarness) -> void:
	h.equal("xxi_units.default_off", DictRead.as_dict(ProjectSettings.get_setting(
		"shader_globals/" + String(XxiUnits.GLOBAL_SWITCH), {})).get("value"), 0.0)
	h.check("xxi_units.no_flag", XxiUnits.create(PackedStringArray(["--xxi-light"])) == null)
	h.check("xxi_units.off_names_known", XxiLighting.OFF_PARTS.has(XxiUnits.OFF_MASK)
		and XxiLighting.OFF_PARTS.has(XxiUnits.OFF_LIGHT) and XxiLighting.OFF_PARTS.has(XxiUnits.OFF_CONTACT)
		and XxiLighting.OFF_PARTS.has(XxiUnits.OFF_LAMPS))
	var units: XxiUnits = XxiUnits.create(PackedStringArray([XxiUnits.ARG]))
	var hd: ShaderMaterial = ShaderMaterial.new()
	hd.shader = load(HdModels.SHADER) as Shader
	var page: ImageTexture = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGB8))
	hd.set_shader_parameter(&"albedo_map", page)
	var node: Node3D = Node3D.new()
	var body: CharismaBody = CharismaBody.new()
	node.add_child(body)
	var old: MeshInstance3D = MeshInstance3D.new()
	var new: MeshInstance3D = MeshInstance3D.new()
	new.material_override = hd
	body.add_child(old)
	body.add_child(new)
	units.dress(node, body, 1.8)
	h.check("xxi_units.inactive_dresses_nothing", old.material_overlay == null
		and new.material_override == hd and node.get_child_count() == 1)
	h.check("xxi_units.parts_off", XxiUnits.parts_off(PackedStringArray(["--xxi-off=ao,contact"]))
		and not XxiUnits.parts_off(PackedStringArray(["--xxi-off=ao"])))
	units.set_active(true)
	h.check("xxi_units.contact_shown", is_equal_approx(DictRead.as_float(units._contact.get_shader_parameter(
		&"strength")), XxiUnits.LAMPS_CONTACT_STRENGTH))
	units.dress(node, body, 1.8)
	units.dress(node, body, 1.8)
	h.check("xxi_units.mark_on_1997_part", old.material_overlay != null
		and (old.material_overlay as ShaderMaterial).render_priority == XxiUnits.PRIORITY_MARK)
	var twin: ShaderMaterial = new.material_override as ShaderMaterial
	# Sprint 39: by default the replaced part is drawn under the hall's lamps (unitlamps).
	h.check("xxi_units.twin_on_replaced_part", twin != hd and twin.shader.resource_path == XxiUnits.LAMPS_SHADER
		and is_same(twin.get_shader_parameter(&"albedo_map"), page) and units.lamps_on())
	# The unit/floor separation (`--xxi-unit-sep[=GAIN]`): off without the flag, the bare flag the default gain, a bad number
	# refused (off); the twin carries the gain and a unit made without it carries 0, so the shader runs as it was.
	var sep_args: PackedStringArray = PackedStringArray([XxiUnits.ARG])
	h.equal("xxi_units.sep_off_without_flag", XxiUnits.separation_from_args(sep_args), 0.0)
	h.equal("xxi_units.sep_bare_flag", XxiUnits.separation_from_args(PackedStringArray([XxiUnits.SEP_ARG])), XxiUnits.SEP_DEFAULT)
	h.equal("xxi_units.sep_gain_value", XxiUnits.separation_from_args(PackedStringArray([XxiUnits.SEP_ARG + "=0.5"])), 0.5)
	h.equal("xxi_units.sep_bad_number_off", XxiUnits.separation_from_args(PackedStringArray([XxiUnits.SEP_ARG + "=lots"])), 0.0)
	h.equal("xxi_units.sep_too_high_off", XxiUnits.separation_from_args(PackedStringArray([XxiUnits.SEP_ARG + "=9"])), 0.0)
	h.equal("xxi_units.twin_sep_default_off", DictRead.as_float(twin.get_shader_parameter(&"sep_gain")), 0.0)
	var sep_units: XxiUnits = XxiUnits.create(PackedStringArray([XxiUnits.ARG, XxiUnits.SEP_ARG + "=1.5"]))
	h.equal("xxi_units.sep_units_gain", sep_units.separation, 1.5)
	sep_units.set_active(true)
	var sep_node: Node3D = Node3D.new()
	var sep_body: CharismaBody = CharismaBody.new()
	sep_node.add_child(sep_body)
	var sep_part: MeshInstance3D = MeshInstance3D.new()
	sep_part.material_override = hd
	sep_body.add_child(sep_part)
	sep_units.dress(sep_node, sep_body, 1.8)
	h.equal("xxi_units.twin_sep_gain", DictRead.as_float((sep_part.material_override as ShaderMaterial).get_shader_parameter(&"sep_gain")), 1.5)
	var disc: MeshInstance3D = node.get_node_or_null(NodePath(XxiUnits.CONTACT_NAME)) as MeshInstance3D
	h.check("xxi_units.one_contact_shadow", disc != null and node.get_child_count() == 2)
	h.check("xxi_units.contact_size", disc != null and is_equal_approx(disc.scale.x,
		clampf(1.8 * XxiUnits.LAMPS_CONTACT_PER_HEIGHT, XxiUnits.CONTACT_MIN, XxiUnits.LAMPS_CONTACT_MAX)))
	var lighting: XxiLighting = XxiLighting.new()
	var ao: MeshInstance3D = MeshInstance3D.new()
	var ao_material: ShaderMaterial = ShaderMaterial.new()
	ao_material.shader = load(XxiLighting.AO_SHADER) as Shader
	ao_material.render_priority = Material.RENDER_PRIORITY_MIN
	ao.material_override = ao_material
	lighting._ao = ao
	units.mask_contact(lighting)
	h.check("xxi_units.ao_masked", ao_material.shader.code.contains("stencil_mode read, compare_not_equal, 64")
		and ao_material.render_priority == XxiUnits.PRIORITY_AO)
	units.set_active(false)
	h.equal("xxi_units.contact_hidden", DictRead.as_float(units._contact.get_shader_parameter(&"strength")), 0.0)
	var off: XxiUnits = XxiUnits.create(PackedStringArray([XxiUnits.ARG, "--xxi-off=unitmask,contact,unitlight"]))
	off.set_active(true)
	var node2: Node3D = Node3D.new()
	var body2: CharismaBody = CharismaBody.new()
	node2.add_child(body2)
	var old2: MeshInstance3D = MeshInstance3D.new()
	var new2: MeshInstance3D = MeshInstance3D.new()
	new2.material_override = hd
	body2.add_child(old2)
	body2.add_child(new2)
	off.dress(node2, body2, 1.8)
	var off_light: float = DictRead.as_float((new2.material_override as ShaderMaterial).get_shader_parameter(
		&"light_on"))
	h.check("xxi_units.off_parts", old2.material_overlay == null and node2.get_child_count() == 1
		and off_light == 0.0 and is_equal_approx(off.fill_energy(0.9), 0.9))
	off.set_active(false)
	_check_xxi_unit_lamps(h, hd, page)
	ao.free()
	lighting.free()
	node.free()
	node2.free()


## Sprint 39, `unitlamps`: the replaced bodies under the hall's lamps -- the twin's shader by the parts that are
## off, the camera fill taken off the body, the load-time warm-up's materials, and the shader's own contract
## (the lamp table, the stencil mark, its light pass).
func _check_xxi_unit_lamps(h: TestHarness, hd: ShaderMaterial, page: ImageTexture) -> void:
	h.check("xxi_units.lamps.parts_off", XxiUnits.parts_off(PackedStringArray(["--xxi-off=unitlamps"])))
	var cases: Array[Array] = [[PackedStringArray([XxiUnits.ARG]), XxiUnits.LAMPS_SHADER, true],
		[PackedStringArray([XxiUnits.ARG, "--xxi-off=unitlamps"]), XxiUnits.BODY_SHADER, false],
		[PackedStringArray([XxiUnits.ARG, "--xxi-off=unitlight"]), XxiUnits.BODY_SHADER, false]]
	for case: Array in cases:
		var args: PackedStringArray = case[0]
		var path: String = case[1]
		var lamps_expected: bool = case[2]
		var units: XxiUnits = XxiUnits.create(args)
		units.set_active(true)
		var node: Node3D = Node3D.new()
		var body: CharismaBody = CharismaBody.new()
		node.add_child(body)
		var part: MeshInstance3D = MeshInstance3D.new()
		part.material_override = hd
		body.add_child(part)
		units.dress(node, body, 1.8)
		var twin: ShaderMaterial = part.material_override as ShaderMaterial
		var tag: String = " ".join(args)
		h.check("xxi_units.lamps.twin_shader " + tag, twin != null and twin.shader != null
			and twin.shader.resource_path == path and is_same(twin.get_shader_parameter(&"albedo_map"), page))
		h.check("xxi_units.lamps.on " + tag, units.lamps_on() == lamps_expected)
		var fill: DirectionalLight3D = HdModels.fill_light()
		units.dress_fill(fill)
		var energy: float = HdModels.FILL_ENERGY if args.has("--xxi-off=unitlight") else XxiUnits.FILL_ENERGY
		h.check("xxi_units.lamps.fill " + tag, is_equal_approx(fill.light_energy, energy)
			and fill.light_cull_mask == (0 if lamps_expected else HdModels.LAYER))
		# Sprint 39b: the contact pool wider and darker under the lamps only.
		var per: float = XxiUnits.LAMPS_CONTACT_PER_HEIGHT if lamps_expected else XxiUnits.CONTACT_PER_HEIGHT
		var most: float = XxiUnits.LAMPS_CONTACT_MAX if lamps_expected else XxiUnits.CONTACT_MAX
		var disc: MeshInstance3D = node.get_node_or_null(NodePath(XxiUnits.CONTACT_NAME)) as MeshInstance3D
		h.check("xxi_units.lamps.contact " + tag, disc != null and is_equal_approx(disc.scale.x,
			clampf(1.8 * per, XxiUnits.CONTACT_MIN, most)) and is_equal_approx(units.contact_strength(),
			XxiUnits.LAMPS_CONTACT_STRENGTH if lamps_expected else XxiUnits.CONTACT_STRENGTH))
		var skirt: Variant = units._contact.get_shader_parameter(&"skirt")
		h.check("xxi_units.lamps.contact_core " + tag, (skirt != null and is_equal_approx(DictRead.as_float(skirt),
			XxiUnits.LAMPS_CONTACT_SKIRT)) if lamps_expected else skirt == null)
		var warm: Array[Material] = units.warm_materials()
		if lamps_expected:
			h.check("xxi_units.lamps.warm " + tag, warm.size() == 3 and (warm[0] as ShaderMaterial) != null
				and (warm[0] as ShaderMaterial).shader.resource_path == XxiUnits.LAMPS_SHADER
				and (warm[1] as ShaderMaterial).shader.resource_path == XxiUnits.CLOAK_SHADER
				and (warm[2] as ShaderMaterial).shader.resource_path == XxiUnits.CLOAK_RIM_SHADER)
			h.check("xxi_units.lamps.twin_unlit_params_left_out", twin.get_shader_parameter(&"light_on") == null)
		else:
			# Sprint 26's twin exactly: its light switch by `unitlight`, and nothing new warmed.
			var light_on: float = DictRead.as_float(twin.get_shader_parameter(&"light_on"))
			h.check("xxi_units.lamps.off_is_sprint26 " + tag, warm.is_empty()
				and light_on == (0.0 if args.has("--xxi-off=unitlight") else 1.0))
		units.set_active(false)
		fill.free()
		node.free()
	var lamps: Shader = load(XxiUnits.LAMPS_SHADER) as Shader
	var code: String = lamps.code if lamps != null else ""
	h.check("xxi_units.lamps.shader_reads_the_table", code.contains("global uniform sampler2D xxi_lamps;")
		and code.contains("global uniform int xxi_lamp_count;") and code.contains("global uniform float shadow_strength;"))
	h.check("xxi_units.lamps.shader_marks_the_stencil", code.contains("stencil_mode write, compare_always, 64;")
		and code.contains("render_mode ambient_light_disabled;"))
	h.check("xxi_units.lamps.shader_light_pass", code.contains("void light()") and code.contains("LIGHT_IS_DIRECTIONAL"))
	h.equal("xxi_units.lamps.table_limit", code.contains("const int LAMP_LIMIT = %d;" % XxiLighting.TABLE_LIMIT), true)
	var contact: Shader = load(XxiUnits.CONTACT_SHADER) as Shader
	h.check("xxi_units.lamps.contact_default_is_sprint26", contact != null
		and contact.code.contains("uniform float skirt = 0.8;"))
	h.check("xxi_units.lamps.key_is_unit", code.contains("const vec3 KEY_TO = vec3(0.43941, 0.64279, 0.62755);")
		and absf(Vector3(0.43941, 0.64279, 0.62755).length() - 1.0) < 1e-3)
	h.check("xxi_units.lamps.shader_reads_effects", code.contains("global uniform sampler2D fx_lights;")
		and code.contains("const int FX_LIGHT_LIMIT = %d;" % EffectLights.LIMIT))
	for global: String in ["xxi_lamps", "xxi_lamp_count", "shadow_strength", "fx_lights", "fx_light_count"]:
		h.check("xxi_units.lamps.global_" + global, ProjectSettings.has_setting("shader_globals/" + global))
	var main_code: String = FileAccess.get_file_as_string("res://game/main.gd")
	h.check("xxi_units.lamps.main_wiring", main_code.contains("_xxi_units.dress_fill(fill)")
		and main_code.contains("_xxi.warm_extra(_xxi_units.warm_materials())"))
	_check_xxi_unit_paint(h, hd, page, code)


## Sprint 49c, `unitpaint`: the painted material is opt-in per model -- the twin's `paint_on` is 1 only for a model
## whose material carries [constant HdModels.PAINT_META] (its record's `xxi_paint`), and `--xxi-off=unitpaint` keeps it
## 0 everywhere; the shader declares the switch off by default.
func _check_xxi_unit_paint(h: TestHarness, hd: ShaderMaterial, page: ImageTexture, code: String) -> void:
	h.check("xxi_units.paint.off_name_known", XxiLighting.OFF_PARTS.has(XxiUnits.OFF_PAINT)
		and XxiUnits.parts_off(PackedStringArray(["--xxi-off=" + XxiUnits.OFF_PAINT])))
	h.check("xxi_units.paint.shader_default_off", code.contains("uniform float paint_on = 0.0;"))
	# The four parts by their gates: the ceiling's shoulder and its varyings, the roughness fade, the value gate, the
	# finer normal fade.
	h.check("xxi_units.paint.shader_parts", code.contains("float real_shoulder(float x)")
		and code.contains("varying float base_peak;") and code.contains("varying vec3 real_total;")
		and code.contains("smoothstep(gloss_from, gloss_to, sqrt(alpha))")
		and code.contains("smoothstep(value_gate.x, value_gate.y,")
		and code.contains("smoothstep(PAINT_NORMAL_FULL, PAINT_NORMAL_FLAT, texels)"))
	var opted: ShaderMaterial = ShaderMaterial.new()
	opted.shader = hd.shader
	opted.set_shader_parameter(&"albedo_map", page)
	opted.set_meta(HdModels.PAINT_META, true)
	for asks: bool in [false, true]:
		for off: bool in [false, true]:
			var args: PackedStringArray = PackedStringArray([XxiUnits.ARG])
			if off:
				args.append("--xxi-off=" + XxiUnits.OFF_PAINT)
			var units: XxiUnits = XxiUnits.create(args)
			units.set_active(true)
			var node: Node3D = Node3D.new()
			var body: CharismaBody = CharismaBody.new()
			node.add_child(body)
			var part: MeshInstance3D = MeshInstance3D.new()
			part.material_override = opted if asks else hd
			body.add_child(part)
			units.dress(node, body, 1.8)
			var twin: ShaderMaterial = part.material_override as ShaderMaterial
			var paint: Variant = twin.get_shader_parameter(&"paint_on") if twin != null else null
			var want: float = 1.0 if asks and not off else 0.0
			h.check("xxi_units.paint.twin %s %s" % ["opted-in" if asks else "plain", " ".join(args)], twin != null
				and twin.shader != null and twin.shader.resource_path == XxiUnits.LAMPS_SHADER and units.lamps_on()
				and is_same(twin.get_shader_parameter(&"albedo_map"), page)
				and paint != null and DictRead.as_float(paint) == want)
			units.set_active(false)
			node.free()
	_check_xxi_unit_cast(h, hd, page, code)


## Sprint 106, `unitcast` and `unitveil`: a replaced part casts through a shadows-only back-face child (a shadow
## stand-in takes the caster material, a part that casts nothing is left alone, a second dressing adds nothing, a
## skinned part's child keeps its skeleton), and every twin carries the veil gate; both parts off leave the
## parts exactly as sprint 49c did. The shader declares the gate off by default.
func _check_xxi_unit_cast(h: TestHarness, hd: ShaderMaterial, page: ImageTexture, code: String) -> void:
	h.check("xxi_units.cast.off_names_known", XxiLighting.OFF_PARTS.has(XxiUnits.OFF_CAST)
		and XxiLighting.OFF_PARTS.has(XxiUnits.OFF_VEIL)
		and XxiUnits.parts_off(PackedStringArray(["--xxi-off=" + XxiUnits.OFF_CAST]))
		and XxiUnits.parts_off(PackedStringArray(["--xxi-off=" + XxiUnits.OFF_VEIL])))
	h.check("xxi_units.cast.shader_gate", code.contains("uniform float veil_gate = 0.0;")
		and code.contains("bool veil = !paint && veil_gate > 0.5;") and code.contains("if (paint || veil) {")
		and code.contains("smoothstep(WARM_MASK.x, WARM_MASK.y, chroma)")
		and XxiUnits.CASTER_CODE.contains("render_mode unshaded, cull_front;")
		and XxiUnits.CASTER_CODE.contains("VERTEX = VERTEX;"))
	var box: BoxMesh = BoxMesh.new()
	for off: bool in [false, true]:
		var args: PackedStringArray = PackedStringArray([XxiUnits.ARG])
		if off:
			args.append("--xxi-off=%s,%s" % [XxiUnits.OFF_CAST, XxiUnits.OFF_VEIL])
		var tag: String = " ".join(args)
		var units: XxiUnits = XxiUnits.create(args)
		units.set_active(true)
		var node: Node3D = Node3D.new()
		var body: CharismaBody = CharismaBody.new()
		node.add_child(body)
		var part: MeshInstance3D = MeshInstance3D.new()
		part.mesh = box
		part.material_override = hd
		part.layers = HdModels.LAYER
		body.add_child(part)
		var stand_in: MeshInstance3D = MeshInstance3D.new()
		stand_in.mesh = box
		stand_in.material_override = hd
		stand_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		part.add_child(stand_in)
		var quiet: MeshInstance3D = MeshInstance3D.new()
		quiet.mesh = box
		quiet.material_override = hd
		quiet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(quiet)
		var skinned: MeshInstance3D = MeshInstance3D.new()
		skinned.mesh = box
		skinned.material_override = hd
		skinned.skin = Skin.new()
		skinned.skeleton = NodePath("../Bones")
		body.add_child(skinned)
		# A part showing its light mesh (`box`): its caster draws it, and the full one once the body is near
		# (sprint 109).
		var full: BoxMesh = BoxMesh.new()
		var light: MeshInstance3D = MeshInstance3D.new()
		light.mesh = box
		light.material_override = hd
		body.add_child(light)
		body._full_meshes[light] = full
		body._light_meshes[light] = box
		body._light_shown = true
		var unboned: MeshInstance3D = MeshInstance3D.new()
		unboned.mesh = box
		unboned.material_override = hd
		unboned.skin = Skin.new()
		unboned.skeleton = NodePath("")
		body.add_child(unboned)
		units.dress(node, body, 1.8)
		units.dress(node, body, 1.8)
		var twin: ShaderMaterial = part.material_override as ShaderMaterial
		var gate: Variant = twin.get_shader_parameter(&"veil_gate") if twin != null else null
		h.check("xxi_units.cast.veil_gate " + tag, gate != null and DictRead.as_float(gate) == (0.0 if off else 1.0))
		var casters: Array[Node] = part.find_children(XxiUnits.CASTER_NAME, "MeshInstance3D", false, false)
		if off:
			h.check("xxi_units.cast.off_untouched " + tag, casters.is_empty()
				and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				and stand_in.material_override == twin and skinned.get_child_count() == 0)
		else:
			var caster: MeshInstance3D = (casters[0] as MeshInstance3D) if casters.size() == 1 else null
			var made: ShaderMaterial = caster.material_override as ShaderMaterial if caster != null else null
			h.check("xxi_units.cast.back_face_child " + tag, caster != null and caster.mesh == box
				and caster.layers == HdModels.LAYER
				and caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				and made != null and made.shader.code == XxiUnits.CASTER_CODE)
			h.check("xxi_units.cast.stand_in_back_faces " + tag, stand_in.material_override == made
				and stand_in.get_child_count() == 0)
			h.check("xxi_units.cast.quiet_part_left " + tag, quiet.get_child_count() == 0
				and quiet.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			var bones: MeshInstance3D = skinned.get_child(0) as MeshInstance3D if skinned.get_child_count() == 1 else null
			h.check("xxi_units.cast.skinned_child " + tag, bones != null and bones.skin == skinned.skin
				and bones.skeleton == NodePath("../../Bones"))
			var light_caster: MeshInstance3D = light.get_child(0) as MeshInstance3D if light.get_child_count() == 1 \
				else null
			var far_mesh: Mesh = light_caster.mesh if light_caster != null else null
			body.show_light(false)
			var near_mesh: Mesh = light_caster.mesh if light_caster != null else null
			body.show_light(true)
			h.check("xxi_units.cast.follows_light_mesh " + tag, light_caster != null and far_mesh == box
				and near_mesh == full and light_caster.mesh == box and body.full_mesh(part) == box
				and body.light_mesh(light) == box and body.light_mesh(part) == null)
			var unboned_caster: MeshInstance3D = unboned.get_child(0) as MeshInstance3D \
				if unboned.get_child_count() == 1 else null
			h.check("xxi_units.cast.empty_skeleton " + tag, unboned_caster != null
				and unboned_caster.skeleton.is_empty())
		units.set_active(false)
		node.free()
	_check_xxi_unit_closed(h, hd)
	_check_xxi_unit_stand_in_cast(h, hd)
	_check_xxi_unit_veil(h, hd, page, code)


## Sprint 109: [method XxiUnits.open_edges] counts a hole's edges (corners welded by position), and dressing checks
## each casting mesh once: two parts sharing an open mesh leave one entry, a closed one is checked too.
func _check_xxi_unit_closed(h: TestHarness, hd: ShaderMaterial) -> void:
	var sphere: SphereMesh = SphereMesh.new()
	var quad: QuadMesh = QuadMesh.new()
	var lid: ArrayMesh = ArrayMesh.new()
	var arrays: Array = BoxMesh.new().get_mesh_arrays()
	# The box without its last face (two triangles): the four edges round the hole are open.
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	arrays[Mesh.ARRAY_INDEX] = order.slice(0, order.size() - 6)
	lid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	h.equal("xxi_units.closed.open_edges", [XxiUnits.open_edges(BoxMesh.new()), XxiUnits.open_edges(sphere),
		XxiUnits.open_edges(quad), XxiUnits.open_edges(lid)], [0, 0, 4, 4],
		"box and sphere closed; a quad's rim and a box's missing face open")
	var units: XxiUnits = XxiUnits.create(PackedStringArray([XxiUnits.ARG]))
	units.set_active(true)
	var node: Node3D = Node3D.new()
	var body: CharismaBody = CharismaBody.new()
	body.name = "body_T"
	node.add_child(body)
	var names: PackedStringArray = PackedStringArray(["Lid", "Lid2", "Ball"])
	var meshes: Array[Mesh] = [quad, quad, sphere]
	for at: int in 3:
		var part: MeshInstance3D = MeshInstance3D.new()
		part.name = names[at]
		part.mesh = meshes[at]
		part.material_override = hd
		body.add_child(part)
	units.dress(node, body, 1.8)
	h.check("xxi_units.closed.checked_once", units._checked.size() == 2
		and units._checked.has(quad.get_instance_id()) and units._checked.has(sphere.get_instance_id()))
	# Sprint 111: dressing only queues the two counts (the worker pool counts them); collected, they are one line
	# naming the open mesh, and each count stays on its mesh.
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	h.equal("xxi_units.closed.queued", [units._counting.size(), tree.process_frame.is_connected(units._poll),
		units.summary_lines], [2, true, 0], "both counts left the dressing to the worker pool, collected each frame")
	units.finish_checks()
	h.equal("xxi_units.closed.found", [units._counting.size(), units._found.size(), units._found.get("T/Lid", -1),
		units._found.get("T/Ball", -1), quad.get_meta(XxiUnits.OPEN_META, -1), sphere.get_meta(XxiUnits.OPEN_META, -1)],
		[0, 2, 4, 0, 4, 0], "the quad (shared by two parts, named by the first) open, the sphere closed")
	h.check("xxi_units.closed.one_line", units.last_summary.begins_with(
		"xxi units: 1 of 2 back-face casting meshes are not closed (most open edges: T/Lid 4)")
		and units.summary_lines == 1 and not tree.process_frame.is_connected(units._poll), units.last_summary)
	# A second layer (another mission) dressing the same mesh resource counts nothing again.
	var again: XxiUnits = XxiUnits.create(PackedStringArray([XxiUnits.ARG]))
	again.set_active(true)
	var node2: Node3D = Node3D.new()
	var body2: CharismaBody = CharismaBody.new()
	body2.name = "body_U"
	node2.add_child(body2)
	var part2: MeshInstance3D = MeshInstance3D.new()
	part2.name = "Lid"
	part2.mesh = quad
	part2.material_override = hd
	body2.add_child(part2)
	# A second open mesh whose count is known too (the value only the meta can give: the lid's real count is 4).
	var part3: MeshInstance3D = MeshInstance3D.new()
	part3.name = "Box"
	part3.mesh = lid
	part3.material_override = hd
	body2.add_child(part3)
	lid.set_meta(XxiUnits.OPEN_META, 6)
	again.dress(node2, body2, 1.8)
	h.equal("xxi_units.closed.cached", [again._counting.size(), again._found.get("U/Lid", -1),
		again._found.get("U/Box", -1), again.summary_lines, tree.process_frame.is_connected(again._poll)],
		[0, 4, 6, 0, true], "the counts read from the meshes, no task; the line waits for the frame")
	again.finish_checks()
	h.check("xxi_units.closed.cached_line", again.summary_lines == 1 and again.last_summary.begins_with(
		"xxi units: 2 of 2 back-face casting meshes are not closed (most open edges: U/Box 6, U/Lid 4)")
		and not tree.process_frame.is_connected(again._poll), again.last_summary)
	# Another mesh under a taken name is its own entry; a closed one adds no line.
	var other: BoxMesh = BoxMesh.new()
	other.set_meta(XxiUnits.OPEN_META, 0)
	again._check_closed(other, "U/Lid")
	again.finish_checks()
	h.equal("xxi_units.closed.same_name", [again._found.get("U/Lid #2", -1), again._found.size(), again.summary_lines],
		[0, 3, 1])
	again.set_active(false)
	node2.free()
	# The summary: open meshes of all checked, the three with the most open edges, ties by name; nothing when closed.
	var found: Dictionary[String, int] = {"a": 3, "b": 7, "c": 0, "d": 7, "e": 1}
	var closed: Dictionary[String, int] = {"c": 0}
	h.check("xxi_units.closed.summary", XxiUnits.summary_line(found).begins_with(
		"xxi units: 4 of 5 back-face casting meshes are not closed (most open edges: b 7, d 7, a 3)")
		and XxiUnits.summary_line(closed).is_empty(), XxiUnits.summary_line(found))
	h.equal("xxi_units.closed.label", [XxiUnits.mesh_label(body, body.get_child(0) as MeshInstance3D, ""),
		XxiUnits.mesh_label(body, body.get_child(0) as MeshInstance3D, "light")], ["T/Lid", "T/Lid light"])
	units.set_active(false)
	node.free()


## Sprint 109: the stand-in plus caster combination the game builds ([method CharismaBody._stand_ins] with
## [method HdModels.light_mesh] and [method HdModels.shadow_mesh] meshes, the body far, then dressed): a part with a
## stand-in casts only through it, with the back-face material, and gets no caster of its own; a part with a light
## mesh and no stand-in (`bodyproxy` off, or nothing to gain) casts through a child that draws the light mesh while
## far and the full one near; no mesh of the body casts its front faces. `unitcast` off leaves sprint 56's body.
func _check_xxi_unit_stand_in_cast(h: TestHarness, hd: ShaderMaterial) -> void:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radial_segments = 96
	sphere.rings = 48
	var dense: ArrayMesh = ArrayMesh.new()
	dense.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sphere.get_mesh_arrays())
	var light: ArrayMesh = HdModels.light_mesh(dense)
	var shadow: ArrayMesh = HdModels.shadow_mesh(dense)
	h.check("xxi_units.stand_in_cast.meshes", light != null and shadow != null)
	if light == null or shadow == null:
		return
	for off: bool in [false, true]:
		var args: PackedStringArray = PackedStringArray([XxiUnits.ARG])
		if off:
			args.append("--xxi-off=" + XxiUnits.OFF_CAST)
		var tag: String = " ".join(args)
		var units: XxiUnits = XxiUnits.create(args)
		units.set_active(true)
		var node: Node3D = Node3D.new()
		var body: CharismaBody = CharismaBody.new()
		node.add_child(body)
		for name: String in ["Kopf", "Arm"]:
			var part: MeshInstance3D = MeshInstance3D.new()
			part.name = name
			part.mesh = dense
			part.material_override = hd
			part.layers = HdModels.LAYER
			body.add_child(part)
			body._nodes[name] = part
		body._stand_ins({"Kopf": light, "Arm": light}, {"Kopf": shadow}, hd)
		body.show_light(true)
		units.dress(node, body, 1.8)
		var kopf: MeshInstance3D = body.get_node(^"Kopf") as MeshInstance3D
		var arm: MeshInstance3D = body.get_node(^"Arm") as MeshInstance3D
		var stand_in: MeshInstance3D = kopf.get_node_or_null(NodePath(HdModels.PROXY_NAME)) as MeshInstance3D
		var kopf_casters: Array[Node] = kopf.find_children(XxiUnits.CASTER_NAME, "MeshInstance3D", false, false)
		var arm_casters: Array[Node] = arm.find_children(XxiUnits.CASTER_NAME, "MeshInstance3D", false, false)
		var twin: ShaderMaterial = kopf.material_override as ShaderMaterial
		if off:
			h.check("xxi_units.stand_in_cast.off " + tag, stand_in != null and stand_in.mesh == shadow
				and stand_in.material_override == twin and kopf_casters.is_empty() and arm_casters.is_empty()
				and arm.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				and kopf.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		else:
			var made: Material = stand_in.material_override if stand_in != null else null
			var made_shader: ShaderMaterial = made as ShaderMaterial
			h.check("xxi_units.stand_in_cast.stand_in_only " + tag, stand_in != null and stand_in.mesh == shadow
				and made_shader != null and made_shader.shader.code == XxiUnits.CASTER_CODE
				and kopf_casters.is_empty() and stand_in.get_child_count() == 0
				and kopf.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			var caster: MeshInstance3D = (arm_casters[0] as MeshInstance3D) if arm_casters.size() == 1 else null
			var far_mesh: Mesh = caster.mesh if caster != null else null
			body.show_light(false)
			var near_mesh: Mesh = caster.mesh if caster != null else null
			h.check("xxi_units.stand_in_cast.caster_follows " + tag, caster != null and far_mesh == light
				and near_mesh == dense and arm.mesh == dense and kopf.mesh == dense and stand_in.mesh == shadow
				and caster.material_override == made
				and arm.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			var front: int = 0
			for child: Node in body.find_children("*", "MeshInstance3D", true, false):
				var mesh_node: MeshInstance3D = child as MeshInstance3D
				if mesh_node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
						and mesh_node.material_override != made:
					front += 1
			h.equal("xxi_units.stand_in_cast.no_front_caster " + tag, front, 0)
		units.set_active(false)
		node.free()


## Sprint 109, the veil gate's maths (`xxi_unit_lamps.gdshader`'s cool add-on share, read with its own constants and
## defaults) on the twins dressing really makes: a painted model's twin is never gated by the veil (its share is the
## same with `unitveil` on and off, on any albedo); an unpainted one's is on a dark saturated albedo (well under the
## ungated share) and not on a bright neutral one.
func _check_xxi_unit_veil(h: TestHarness, hd: ShaderMaterial, page: ImageTexture, code: String) -> void:
	var numbers: Dictionary = _veil_numbers(code)
	h.check("xxi_units.veil.shader_numbers", numbers.size() == 6, str(numbers))
	if numbers.size() != 6:
		return
	var painted: ShaderMaterial = ShaderMaterial.new()
	painted.shader = hd.shader
	painted.set_shader_parameter(&"albedo_map", page)
	painted.set_meta(HdModels.PAINT_META, true)
	# "<painted> <gate on>" -> the share for each albedo.
	var albedos: Array[Vector3] = [Vector3(0.01, 0.02, 0.06), Vector3(0.06, 0.008, 0.005),
		Vector3(0.02, 0.5, 0.45), Vector3(0.5, 0.5, 0.5)]
	var shares: Dictionary = {}
	for asks: bool in [false, true]:
		for gate: bool in [false, true]:
			var args: PackedStringArray = PackedStringArray([XxiUnits.ARG])
			if not gate:
				args.append("--xxi-off=" + XxiUnits.OFF_VEIL)
			var units: XxiUnits = XxiUnits.create(args)
			units.set_active(true)
			var node: Node3D = Node3D.new()
			var body: CharismaBody = CharismaBody.new()
			node.add_child(body)
			var part: MeshInstance3D = MeshInstance3D.new()
			part.material_override = painted if asks else hd
			body.add_child(part)
			units.dress(node, body, 1.8)
			var twin: ShaderMaterial = part.material_override as ShaderMaterial
			var row: Array[float] = []
			for albedo: Vector3 in albedos:
				row.append(_veil_share(numbers, twin, albedo))
			shares["%s %s" % [asks, gate]] = row
			units.set_active(false)
			node.free()
	h.equal("xxi_units.veil.painted_never_gated", shares["true true"], shares["true false"])
	var plain_on: Array = shares["false true"]
	var plain_off: Array = shares["false false"]
	# The dark blue and the teal had no hold before the gate; the dark red had the warm one and loses more.
	h.check("xxi_units.veil.plain_dark_saturated_gated", DictRead.as_float(plain_on[0]) < 0.5 * DictRead.as_float(
		plain_off[0]) and DictRead.as_float(plain_on[2]) < 0.5 * DictRead.as_float(plain_off[2])
		and DictRead.as_float(plain_on[1]) < DictRead.as_float(plain_off[1]), str(shares))
	h.check("xxi_units.veil.plain_bright_grey_kept", is_equal_approx(DictRead.as_float(plain_on[3]), 1.0)
		and is_equal_approx(DictRead.as_float(plain_off[3]), 1.0), str(shares))


## The veil gate's numbers in the shader's source: WARM_MASK, WARM_KEEP and the defaults of value_gate and dark_keep.
func _veil_numbers(code: String) -> Dictionary:
	var found: Dictionary = {}
	var patterns: Dictionary = {
		"warm": "const vec2 WARM_MASK = vec2\\(([0-9.]+), ([0-9.]+)\\);",
		"keep": "const float WARM_KEEP = ([0-9.]+);",
		"value": "uniform vec2 value_gate = vec2\\(([0-9.]+), ([0-9.]+)\\);",
		"dark": "uniform float dark_keep = ([0-9.]+);"}
	for key: String in patterns:
		var expression: RegEx = RegEx.create_from_string(DictRead.as_string(patterns[key]))
		var hit: RegExMatch = expression.search(code)
		if hit == null:
			continue
		for group: int in range(1, hit.get_group_count() + 1):
			found["%s%d" % [key, group]] = hit.get_string(group).to_float()
	return found


## The cool add-ons' share the shader gives linear `albedo` under `twin`'s `paint_on` and `veil_gate` (the same
## steps as `xxi_unit_lamps.gdshader`, the lines `shader_gate` checks), with the shader's own numbers.
func _veil_share(numbers: Dictionary, twin: ShaderMaterial, albedo: Vector3) -> float:
	var warm_from: float = DictRead.as_float(numbers["warm1"])
	var warm_to: float = DictRead.as_float(numbers["warm2"])
	var keep: float = DictRead.as_float(numbers["keep1"])
	var paint_value: Variant = twin.get_shader_parameter(&"paint_on")
	var gate_value: Variant = twin.get_shader_parameter(&"veil_gate")
	var paint: bool = paint_value != null and DictRead.as_float(paint_value) > 0.5
	var veil: bool = not paint and gate_value != null and DictRead.as_float(gate_value) > 0.5
	var top: float = maxf(albedo.x, maxf(albedo.y, albedo.z))
	var warm: float = clampf((albedo.x - albedo.z) / maxf(albedo.x, 1e-3), 0.0, 1.0)
	var share: float = lerpf(1.0, keep, smoothstep(warm_from, warm_to, warm))
	if paint or veil:
		share *= lerpf(DictRead.as_float(numbers["dark1"]), 1.0, smoothstep(DictRead.as_float(numbers["value1"]),
			DictRead.as_float(numbers["value2"]), top))
	if veil:
		var chroma: float = (top - minf(albedo.x, minf(albedo.y, albedo.z))) / maxf(top, 1e-3)
		share = minf(share, lerpf(1.0, keep, smoothstep(warm_from, warm_to, chroma)))
	return share


## Sprint 263: a pack's `flicker` ([method XxiLighting.read_flicker], [method XxiLighting.pack_flicker]) and a light file's lamp
## carrying one: refusals by name, a level that stays in 1 - amp .. 1, is a pure function of (t, seed) and moves, and a lamp
## without the key flickers as before (not at all, for an added lamp).
func _check_pack_flicker(h: TestHarness) -> void:
	var off: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=scenery,props,lights"]))
	h.equal("xxi263.off.lights_named", [off["off"], off["unknown"]],
		[PackedStringArray(["scenery", "props", "lights"]), PackedStringArray()])
	var good: Variant = XxiLighting.read_flicker({"amp": 0.4, "rate": 6, "seed": 12})
	h.equal("xxi263.flicker.read", good, Vector3(0.4, 6.0, 12.0))
	h.equal("xxi263.flicker.seed_optional", XxiLighting.read_flicker({"amp": 1.0, "rate": 0.5}), Vector3(1.0, 0.5, 0.0))
	var refused: Dictionary = {"not_object": 3, "no_amp": {"rate": 4}, "amp_zero": {"amp": 0.0, "rate": 4},
		"amp_high": {"amp": 1.5, "rate": 4}, "rate_zero": {"amp": 0.5, "rate": 0}, "rate_high": {"amp": 0.5, "rate": 99},
		"seed_fraction": {"amp": 0.5, "rate": 4, "seed": 1.5}, "seed_text": {"amp": 0.5, "rate": 4, "seed": "a"},
		"unknown_key": {"amp": 0.5, "rate": 4, "gain": 2}, "amp_nan": {"amp": NAN, "rate": 4}}
	for name: String in refused:
		h.check("xxi263.flicker.refuse_%s" % name, XxiLighting.read_flicker(refused[name]) is String)
	var low: float = 1.0
	var high: float = 0.0
	var moved: int = 0
	var differs: int = 0
	for step: int in range(3000):
		var t: float = float(step) * 0.0173
		var level: float = XxiLighting.pack_flicker(t, 0.6, 7.0, 5)
		low = minf(low, level)
		high = maxf(high, level)
		if level != XxiLighting.pack_flicker(t + 0.05, 0.6, 7.0, 5):
			moved += 1
		if level != XxiLighting.pack_flicker(t, 0.6, 7.0, 6):
			differs += 1
	h.check("xxi263.flicker.in_range", low >= 0.4 - 1e-6 and high <= 1.0, "%.4f..%.4f" % [low, high])
	h.check("xxi263.flicker.spans", low < 0.55 and high > 0.9, "%.4f..%.4f" % [low, high])
	h.check("xxi263.flicker.moves_and_seeds", moved > 2900 and differs > 2900, "%d %d" % [moved, differs])
	h.equal("xxi263.flicker.pure", XxiLighting.pack_flicker(3.21, 0.5, 9.0, 77), XxiLighting.pack_flicker(3.21, 0.5, 9.0, 77),
		"the same arguments, the same level")
	var lamp: Dictionary = {"name": "arc", "at": [1.0, 3.2, 0.7], "out": [0.0, 0.0, -1.0], "intensity": 2.6, "reach": 4.5,
		"size": 0.09}
	var file: Dictionary = XxiLighting.read_light_file({"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [
		_merged(lamp, {"flicker": {"amp": 0.5, "rate": 10, "seed": 4}}), _merged(lamp, {"name": "steady"}),
		_merged(lamp, {"name": "bad", "flicker": {"amp": 3.0, "rate": 10}})]})
	var read: Array = DictRead.as_array(file["lamps"])
	h.check("xxi263.file.kept_and_told", read.size() == 2 and DictRead.as_string(file["reason"]).contains("lamp `bad`: `flicker.amp`"),
		str(file["reason"]))
	if read.size() == 2:
		var flickering: XxiLighting.Lamp = read[0]
		var steady: XxiLighting.Lamp = read[1]
		h.equal("xxi263.file.lamp_fields", [flickering.flick_amp, flickering.flick_rate, flickering.flick_seed,
			steady.flick_amp, steady.flick_rate, steady.flick_seed], [0.5, 10.0, 4, 0.0, 0.0, 0])


## A page dark but for a 16-texel lamp at (96, 96), a flat grey page, and
## floor quads drawn with them: the lamp found where its texels lie, once per
## tile of a tiled face, and an additive face a lamp by its own brightness.
func _check_xxi_geometry(h: TestHarness) -> void:
	h.equal("xxi.barycentric_vertex", XxiLighting.barycentric(Vector2(1, 0),
		Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)), Vector3(0, 1, 0))
	h.check("xxi.barycentric_centre", XxiLighting.barycentric(Vector2(1, 1) / 3.0,
		Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)).is_equal_approx(Vector3.ONE / 3.0))
	h.check("xxi.barycentric_outside", XxiLighting.barycentric(Vector2(1, 1),
		Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)).x < 0.0)
	h.check("xxi.barycentric_degenerate", XxiLighting.barycentric(Vector2(5, 5),
		Vector2(0, 0), Vector2(1, 1), Vector2(2, 2)).is_equal_approx(Vector3.ONE / 3.0))
	var page: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	page.fill(Color8(10, 12, 14))
	page.fill_rect(Rect2i(96, 96, 16, 16), Color8(255, 230, 180))
	var mask: PackedFloat32Array = XxiLighting.emissive_mask(page)
	h.check("xxi.mask_finds_the_lamp", XxiLighting.mask_sum(mask, Vector2(0.37, 0.37),
		Vector2(0.43, 0.43))[0] > 1.0)
	h.equal("xxi.mask_dark_elsewhere", XxiLighting.mask_sum(mask, Vector2(0.0, 0.0),
		Vector2(0.3, 0.3))[0], 0.0)
	var grey: Image = Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
	grey.fill(Color8(120, 120, 120))
	var dir: String = "user://test_mesh_xxi"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var paths: Array[String] = [dir + "/0.png", dir + "/1.png"]
	var _saved: Error = page.save_png(paths[0])
	var _saved_grey: Error = grey.save_png(paths[1])
	var textures: Dictionary = {
		MeshBuilder.PLAIN: {0: ImageTexture.create_from_image(page),
			1: ImageTexture.create_from_image(grey)},
		MeshBuilder.KEYED: {}, MeshBuilder.SOURCES: {0: paths[0], 1: paths[1]},
		MeshBuilder.BY_NAME: {"lamp": 0, "grey": 1}, MeshBuilder.SAMPLING: 2}
	# A 4 m quad, uv the whole page, at x = 10: the lamp's texels cover uv
	# 0.375..0.4375, so it stands near x = z = -2 + 4 * 0.406 = -0.375.
	var root: Node3D = Node3D.new()
	root.add_child(_xxi_quad(4.0, 1.0, MeshBuilder.KIND_TEXTURE, 0, textures,
		Vector3(10.0, 0.0, 0.0)))
	var lamps: Array[XxiLighting.Lamp] = XxiLighting.find_lamps(root, textures)
	h.equal("xxi.one_lamp_on_the_face", lamps.size(), 1)
	if lamps.size() == 1:
		h.check("xxi.lamp_stands_off_the_visible_side", lamps[0].position.y > 0.2)
		h.check("xxi.lamp_on_the_face", absf(lamps[0].position.x - 9.625) < 0.5
			and absf(lamps[0].position.z + 0.375) < 0.5, str(lamps[0].position))
	root.free()
	# The same page tiled twice each way on an 8 m quad: the engine wraps it,
	# so the lamp is there once per tile, 4 m apart.
	root = Node3D.new()
	root.add_child(_xxi_quad(8.0, 2.0, MeshBuilder.KIND_TEXTURE, 0, textures, Vector3.ZERO))
	lamps = XxiLighting.find_lamps(root, textures)
	h.equal("xxi.tiled_face_lamp_per_tile", lamps.size(), 4)
	var xs: Array[float] = []
	for lamp: XxiLighting.Lamp in lamps:
		xs.append(snappedf(lamp.position.x, 0.5))
	xs.sort()
	h.check("xxi.tiled_face_lamps_a_tile_apart", lamps.size() == 4
		and absf(xs[2] - xs[0] - 4.0) < 0.6, str(xs))
	root.free()
	# A flat grey page is no lamp on an opaque face, and a 1 m additive face
	# with it is one (the original's light cones and glows).
	root = Node3D.new()
	root.add_child(_xxi_quad(1.0, 1.0, MeshBuilder.KIND_TEXTURE, 1, textures, Vector3.ZERO))
	h.equal("xxi.flat_page_no_lamp", XxiLighting.find_lamps(root, textures).size(), 0)
	root.free()
	root = Node3D.new()
	root.add_child(_xxi_quad(1.0, 1.0, MeshBuilder.KIND_TEXTURE_ADD, 1, textures,
		Vector3(0.0, 3.0, 0.0)))
	lamps = XxiLighting.find_lamps(root, textures)
	h.equal("xxi.additive_face_lamp", lamps.size(), 1)
	if lamps.size() == 1:
		# Its brightness times its area (1 m^2), give or take the 32 blocks
		# on the diagonal both triangles take (+3 %).
		var want: float = 120.0 / 255.0 * XxiLighting.ADD_WEIGHT
		h.check("xxi.additive_lamp_power", lamps[0].power >= want
			and lamps[0].power < want * 1.05, "power %.4f" % lamps[0].power)
	root.free()
	for path: String in paths:
		var _gone: Error = DirAccess.remove_absolute(path)
	var _dir_gone: Error = DirAccess.remove_absolute(dir)


## A `size` m floor quad at `at`, facing up (clockwise from above in Godot),
## its uv `0..tiles` on page `page` drawn as `kind`.
func _xxi_quad(size: float, tiles: float, kind: int, page: int,
		textures: Dictionary, at: Vector3) -> MeshInstance3D:
	var half: float = size * 0.5
	var corners: Array[Vector3] = [Vector3(-half, 0, -half), Vector3(half, 0, -half),
		Vector3(half, 0, half), Vector3(-half, 0, half)]
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(tiles, 0), Vector2(tiles, tiles),
		Vector2(0, tiles)]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: int in [0, 1, 2, 0, 2, 3]:
		tool.set_uv(uvs[corner])
		tool.add_vertex(corners[corner])
	tool.set_material(MeshBuilder.material_for(kind, page, textures))
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	floor_mesh.mesh = tool.commit()
	floor_mesh.position = at
	return floor_mesh


## Emitters within CLUSTER_METRES merge, power-weighted; a speck under
## MIN_POWER is dropped; a saturated lamp is a signal at half the reach and
## under a third of the gain of a fixture its size.
func _check_xxi_clustering(h: TestHarness) -> void:
	var white: Color = Color(1.0, 1.0, 1.0)
	var emitters: Array[XxiLighting.Lamp] = [
		_xxi_emitter(Vector3(0, 0, 0), 0.3, white),
		_xxi_emitter(Vector3(1, 0, 0), 0.1, white),
		_xxi_emitter(Vector3(10, 0, 0), XxiLighting.MIN_POWER * 0.5, white),
		_xxi_emitter(Vector3(20, 0, 0), 0.4, Color(1.0, 0.0, 0.0)),
		_xxi_emitter(Vector3(30, 0, 0), 0.4, white)]
	var lamps: Array[XxiLighting.Lamp] = XxiLighting._clustered(emitters)
	h.equal("xxi.cluster_count", lamps.size(), 3, "merged pair, signal, fixture; speck gone")
	if lamps.size() != 3:
		return
	var merged: XxiLighting.Lamp = null
	var signal_lamp: XxiLighting.Lamp = null
	var fixture: XxiLighting.Lamp = null
	for lamp: XxiLighting.Lamp in lamps:
		if lamp.position.x < 5.0:
			merged = lamp
		elif lamp.position.x < 25.0:
			signal_lamp = lamp
		else:
			fixture = lamp
	h.check("xxi.cluster_merges", merged != null and is_equal_approx(merged.power, 0.4)
		and merged.position.is_equal_approx(Vector3(0.25, 0, 0)),
		"" if merged == null else "%s power %.3f" % [merged.position, merged.power])
	h.check("xxi.cluster_signal_halved", signal_lamp != null and fixture != null
		and is_equal_approx(signal_lamp.radius, fixture.radius * 0.5)
		and is_equal_approx(signal_lamp.intensity, fixture.intensity * 0.3))
	h.check("xxi.cluster_fixture_warmed", fixture != null and fixture.colour.b < fixture.colour.r)


func _xxi_emitter(at: Vector3, power: float, colour: Color) -> XxiLighting.Lamp:
	var lamp: XxiLighting.Lamp = XxiLighting.Lamp.new()
	lamp.position = at
	lamp.power = power
	lamp.colour = colour
	return lamp


func _check_triangulation(h: TestHarness) -> void:
	var square: PackedVector3Array = PackedVector3Array([
		Vector3(0.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0),
		Vector3(2.0, 0.0, 2.0), Vector3(0.0, 0.0, 2.0)])
	h.equal("fan.triangle", str(MeshBuilder.triangulate(
		PackedVector3Array(REFLEX.slice(0, 3)))), str(PackedInt32Array([0, 1, 2])),
		"a triangle needs no work")
	var convex: PackedInt32Array = MeshBuilder.triangulate(square)
	h.equal("convex.corner_count", convex.size(), 6, "two triangles")
	h.check("convex.area",
		absf(_area(square, convex) - 4.0) < AREA_EPSILON,
		"a convex quad is covered exactly")

	var reflex: PackedVector3Array = PackedVector3Array(REFLEX)
	var ears: PackedInt32Array = MeshBuilder.triangulate(reflex)
	h.equal("reflex.corner_count", ears.size(), 9, "three triangles")
	h.check("reflex.is_reflex", not _is_convex(reflex),
		"the fixture really does have a reflex corner")
	h.check("reflex.area",
		absf(_area(reflex, ears) - REFLEX_AREA) < AREA_EPSILON,
		"the reflex corner is respected: area %f, want %f"
			% [_area(reflex, ears), REFLEX_AREA])
	# The check that makes the one above mean something: the old behaviour
	# fails it, so this is a test of the triangulation and not of the area sum.
	var fanned: PackedInt32Array = MeshBuilder.fan(reflex.size())
	h.check("reflex.fan_is_wrong",
		absf(_area(reflex, fanned) - REFLEX_AREA) > AREA_EPSILON,
		"a fan of the same polygon covers %f, not %f"
			% [_area(reflex, fanned), REFLEX_AREA])

	# A degenerate outline has no triangulation; the fan is the fallback and
	# must still produce a well-formed index array rather than nothing.
	var collinear: PackedVector3Array = PackedVector3Array([
		Vector3.ZERO, Vector3(1.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0),
		Vector3(3.0, 0.0, 0.0)])
	h.equal("degenerate.falls_back",
		MeshBuilder.triangulate(collinear).size(), 6,
		"a zero-area outline still yields a fan rather than nothing")
	h.check("newell.zero_on_degenerate",
		MeshBuilder.newell(collinear).is_zero_approx())


## docs/31 section 4.2: a face is drawn from one side, the one its plane
## normal points to, and the stored winding puts that side in front under
## Godot's convention -- so the material culls the back face and every
## triangle the builder emits has to be wound as its polygon is.
## `Geometry2D.triangulate_polygon` normalises its output's orientation, and
## dropping an axis mirrors the outline for half the normals, so without
## [method MeshBuilder.oriented] an ear-clipped face can vanish. The reflex
## outline is laid in all three planes, facing both ways, wound both ways.
func _check_winding(h: TestHarness) -> void:
	var textures: Dictionary = {MeshBuilder.PLAIN: {}, MeshBuilder.KEYED: {}}
	h.check("side.back_face_culled", _render_mode(MeshBuilder.material_for(
		MeshBuilder.KIND_TEXTURE_PERSP, 0, textures)).has("cull_back"),
		"Eng3d.dll 0x405203..0x405230 draws a face from one side only")
	var flips: int = 0
	for axis: int in range(3):
		for way: int in [1, -1]:
			for backwards: bool in [false, true]:
				var poly: PackedVector3Array = _outline_in(axis, way, backwards)
				var normal: Vector3 = MeshBuilder.newell(poly)
				var ears: PackedInt32Array = MeshBuilder.triangulate(poly)
				var label: String = "%d%s%s" % [axis, "+" if way > 0 else "-",
					"r" if backwards else "f"]
				h.check("side.ears_follow_the_face." + label,
					ears.size() == 9 and _all_with(poly, ears, normal),
					"%d corners; a triangle runs against the Newell normal"
						% ears.size())
				var raw: PackedInt32Array = Geometry2D.triangulate_polygon(
					MeshBuilder.project(poly, normal))
				if not _all_with(poly, raw, normal):
					flips += 1
	# The check above has to bite: the un-oriented ears really do run against
	# the face for some of the twelve, or the orientation pass tests nothing.
	h.check("side.raw_ears_do_flip", flips > 0,
		"%d of 12 raw triangulations run against the face" % flips)
	# The fan on a **convex** outline: a fan is only a triangulation of one,
	# and on the reflex fixture its third triangle is wound the other way,
	# which is the defect `reflex.fan_is_wrong` already pins.
	var plain: PackedVector3Array = PackedVector3Array([
		Vector3(0.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0),
		Vector3(2.0, 0.0, 2.0), Vector3(0.0, 0.0, 2.0)])
	h.check("side.fan_follows_the_face", _all_with(plain,
		MeshBuilder.fan(plain.size()), MeshBuilder.newell(plain)),
		"the fallback fan keeps a convex polygon's winding")
	var triangle: PackedVector3Array = PackedVector3Array(plain.slice(0, 3))
	h.check("side.triangle_untouched", _all_with(triangle,
		MeshBuilder.triangulate(triangle), MeshBuilder.newell(triangle)))


## The reflex outline in the plane normal to `axis`, mirrored when `way` is
## negative and wound the other way when `backwards`.
static func _outline_in(axis: int, way: int, backwards: bool) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for entry: Variant in REFLEX:
		var flat: Vector3 = entry
		var u: float = flat.x
		var v: float = flat.z * float(way)
		if axis == 0:
			out.append(Vector3(0.0, u, v))
		elif axis == 1:
			out.append(Vector3(u, 0.0, v))
		else:
			out.append(Vector3(u, v, 0.0))
	if backwards:
		out.reverse()
	return out


## Whether every triangle's cross product runs with `normal`.
static func _all_with(points: PackedVector3Array, triangles: PackedInt32Array,
		normal: Vector3) -> bool:
	if triangles.size() < 3:
		return false
	for t: int in range(0, triangles.size() - 2, 3):
		var a: Vector3 = points[triangles[t]]
		var b: Vector3 = points[triangles[t + 1]]
		var c: Vector3 = points[triangles[t + 2]]
		if (b - a).cross(c - a).dot(normal) <= 0.0:
			return false
	return true


func _check_draw_kinds(h: TestHarness) -> void:
	var textures: Dictionary = {MeshBuilder.PLAIN: {}, MeshBuilder.KEYED: {}}
	# docs/92 section 7.29: each kind is a `scene_*.gdshader` variant, and
	# what Godot fixes at compile time is on its `render_mode` line.
	var opaque: ShaderMaterial = MeshBuilder.material_for(
		MeshBuilder.KIND_TEXTURE_PERSP, 0, textures)
	h.equal("kind.10.variant", MeshBuilder.variant_of(opaque),
		MeshBuilder.VARIANT_OPAQUE, "the dominant kind is opaque")
	h.check("kind.10.depth", _render_mode(opaque).has("depth_draw_opaque")
		and not _defines(opaque).has("TRANSLUCENT"))
	# The original bakes its light in, so no variant takes Godot's light as
	# light: the blended ones are unshaded, and the lit ones read only the
	# sun's shadow map (SunShadow) -- no ambient, no specular.
	var unlit: Array[String] = []
	var shadowed: Array[String] = []
	for variant: String in [MeshBuilder.VARIANT_OPAQUE,
			MeshBuilder.VARIANT_MASKED, MeshBuilder.VARIANT_MASKED_DOUBLE,
			MeshBuilder.VARIANT_ADD, MeshBuilder.VARIANT_SUB,
			MeshBuilder.VARIANT_FLAT, MeshBuilder.VARIANT_FLAT_BLEND]:
		var shader: Shader = load(MeshBuilder.SHADER_DIR + variant
			+ MeshBuilder.SHADER_SUFFIX)
		if shader == null:
			continue
		var mode: PackedStringArray = _mode_of(shader.code)
		if mode.has("unshaded"):
			unlit.append(variant)
		elif shader.code.contains("#define LIT") \
				and mode.has("ambient_light_disabled") \
				and mode.has("specular_disabled"):
			shadowed.append(variant)
	h.equal("kind.blended.unshaded", unlit, [MeshBuilder.VARIANT_ADD,
		MeshBuilder.VARIANT_SUB, MeshBuilder.VARIANT_FLAT_BLEND])
	h.equal("kind.lit.shadow_only", shadowed, [MeshBuilder.VARIANT_OPAQUE,
		MeshBuilder.VARIANT_MASKED, MeshBuilder.VARIANT_MASKED_DOUBLE,
		MeshBuilder.VARIANT_FLAT],
		"lit for the shadow map alone: no ambient, no specular")
	# docs/31 section 4.4 lists the textured kinds' shading as "none (decal)":
	# the face colour is not read for them.  Multiplying it in darkened every
	# textured surface -- `World_A00` carries (123,125,123) on its textured
	# faces, which is 0.48x -- and blacked out the ones whose colour is 0.
	h.check("kind.textured.ignores_face_colour",
		_defines(opaque).has("TEXTURED"), "TEXTURED paints the page alone")
	var flat: ShaderMaterial = MeshBuilder.material_for(
		MeshBuilder.KIND_FLAT, MeshBuilder.NO_TEXTURE, textures)
	h.check("kind.flat.uses_face_colour",
		MeshBuilder.variant_of(flat) == MeshBuilder.VARIANT_FLAT
		and not _defines(flat).has("TEXTURED"),
		"the flat kinds are the only ones that paint it")

	var blend: ShaderMaterial = MeshBuilder.material_for(
		MeshBuilder.KIND_FLAT_BLEND, -1, textures)
	h.check("kind.0c.blend", _render_mode(blend).has("blend_mix")
		and _defines(blend).has("TRANSLUCENT"),
		"dst/2 + colour/2 is alpha one half")
	h.check("kind.0c.depth", _render_mode(blend).has("depth_draw_never"),
		"deferred, and grDepthMask(0)")

	var masked: ShaderMaterial = MeshBuilder.material_for(
		MeshBuilder.KIND_TEXTURE_MASKED, 0, textures)
	h.check("kind.14.scissor", _defines(masked).has("MASKED")
		and not _defines(masked).has("TRANSLUCENT"),
		"a colour key is a scissor, not a blend")

	h.check("kind.1c.blend", _render_mode(MeshBuilder.material_for(
		MeshBuilder.KIND_TEXTURE_ADD, 0, textures)).has("blend_add"))
	h.check("kind.20.blend", _render_mode(MeshBuilder.material_for(
		MeshBuilder.KIND_TEXTURE_SUB, 0, textures)).has("blend_sub"))
	h.check("kind.14.two_sided_on_request",
		MeshBuilder.double_sided(masked)
		and _render_mode(masked).has("cull_disabled")
		and not MeshBuilder.double_sided(opaque),
		"only the colour-keyed kind has the splats' two-sided variant")

	# The half-dead kind: its textured branch calls a filler pointer the DLL
	# never sets, so only the flat fallback paints -- which means it must not
	# receive a texture here either.
	h.check("kind.18.is_flat",
		MeshBuilder.FLAT_KINDS.has(MeshBuilder.KIND_TEXTURE_SWITCHED),
		"0x18's textured branch is a bare ret in the shipped DLL")
	h.check("kind.28.draws_nothing",
		MeshBuilder.DRAWS_NOTHING.has(MeshBuilder.KIND_NONE))

	# And a prototype made only of kind 0x28 produces an empty mesh, which is
	# what "bare ret" has to mean once it reaches a mesh builder.
	var nothing: Dictionary = {
		"vertices": [[0, 0, 0], [1600, 0, 0], [0, 1600, 0]],
		"faces": [{"draw_kind": MeshBuilder.KIND_NONE, "texture": -1,
			"rgb": [255, 255, 255], "indices": [0, 1, 2], "uvs": []}],
	}
	h.equal("kind.28.no_surface",
		MeshBuilder.build(nothing, textures).get_surface_count(), 0)


func _check_colour_key(h: TestHarness) -> void:
	var image: Image = Image.create_empty(2, 1, false, Image.FORMAT_RGB8)
	image.set_pixel(0, 0, Color8(0, 0, 0))
	image.set_pixel(1, 0, Color8(0, 0, 9))
	var keyed: Image = MeshBuilder.colour_key(image)
	h.equal("key.black_is_a_hole", keyed.get_pixel(0, 0).a, 0.0)
	h.equal("key.near_black_is_opaque", keyed.get_pixel(1, 0).a, 1.0,
		"the key is RGB565 0x0000 exactly, not a darkness threshold")
	# The cache holds the exact 24-bit page, and the engine keys on the
	# quantised texel: (8, 4, 8) is RGB565 0x0000, so it is a hole in either
	# colour depth -- solid in one and a hole in the other was the bug.
	var quantised_zero: Image = Image.create_empty(2, 1, false,
		Image.FORMAT_RGB8)
	quantised_zero.set_pixel(0, 0, Color8(8, 4, 8))
	quantised_zero.set_pixel(1, 0, Color8(8, 5, 8))
	var keyed_zero: Image = MeshBuilder.colour_key(quantised_zero)
	h.equal("key.decided_on_the_quantised_texel",
		[keyed_zero.get_pixel(0, 0).a8, keyed_zero.get_pixel(1, 0).a8], [0, 255],
		"(4 * 63) // 255 is 0 and (5 * 63) // 255 is 1")
	# A hole takes the mean of its opaque neighbours, so a smoothed sample at
	# its edge does not pull black in; a hole with none stays black.
	var grille: Image = Image.create_empty(3, 1, false, Image.FORMAT_RGB8)
	grille.set_pixel(0, 0, Color8(200, 100, 0))
	grille.set_pixel(1, 0, Color8(0, 0, 0))
	grille.set_pixel(2, 0, Color8(100, 0, 200))
	var filled: Color = MeshBuilder.colour_key(grille).get_pixel(1, 0)
	h.equal("key.hole_takes_its_neighbours_colour",
		[filled.r8, filled.g8, filled.b8, filled.a8], [150, 50, 100, 0],
		"still a hole, coloured like its edge")
	var lone: Image = Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	lone.set_pixel(0, 0, Color8(0, 0, 0))
	h.equal("key.lone_hole_stays_black",
		MeshBuilder.colour_key(lone).get_pixel(0, 0), Color(0.0, 0.0, 0.0, 0.0))

	# The keyed copy is made from the page's PNG the first time a masked face
	# asks, and kept: the bank does not build one per page up front.
	var path: String = "user://test_mesh_keyed.png"
	h.equal("key.lazy.fixture_written", grille.save_png(path), OK)
	var bank: Dictionary = {MeshBuilder.PLAIN: {}, MeshBuilder.KEYED: {},
		MeshBuilder.SOURCES: {7: path}}
	var first: Texture2D = MeshBuilder.keyed_texture(bank, 7)
	var hole: Color = first.get_image().get_pixel(1, 0) if first != null \
		else Color(1.0, 1.0, 1.0, 1.0)
	h.equal("key.lazy.built_from_the_source", [hole.a8, hole.r8], [0, 150])
	h.check("key.lazy.kept_in_the_bank",
		first != null and MeshBuilder.keyed_texture(bank, 7) == first)
	h.check("key.lazy.unknown_page_is_null",
		MeshBuilder.keyed_texture(bank, 8) == null)
	var _gone: Error = DirAccess.remove_absolute(
		ProjectSettings.globalize_path(path))


## docs/92 sections 7.28 and 7.29: texel by texel unless the bank's preset says
## otherwise, and the switch reaches a material already in a tree without
## touching any other.
func _check_sampling(h: TestHarness) -> void:
	var page: ImageTexture = ImageTexture.create_from_image(
		Image.create_empty(2, 2, false, Image.FORMAT_RGB8))
	var sharp_bank: Dictionary = {MeshBuilder.PLAIN: {0: page},
		MeshBuilder.KEYED: {0: page}}
	var sharp: ShaderMaterial = MeshBuilder.material_for(
		MeshBuilder.KIND_TEXTURE_PERSP, 0, sharp_bank)
	h.equal("sampling.nearest_by_default",
		[sharp.get_shader_parameter(&"sampling"),
		sharp.get_shader_parameter(&"page") == page],
		[GraphicsMode.SAMPLING_NEAREST, true],
		"the software renderer's nearest texel")
	var smooth_bank: Dictionary = sharp_bank.duplicate()
	smooth_bank[MeshBuilder.SAMPLING] = GraphicsMode.SAMPLING_LINEAR
	var smooth: ShaderMaterial = MeshBuilder.material_for(
		MeshBuilder.KIND_TEXTURE_MASKED, 0, smooth_bank)
	h.equal("sampling.bank_decides_new_materials",
		smooth.get_shader_parameter(&"sampling"), GraphicsMode.SAMPLING_LINEAR)
	# **One sampler.** The Compatibility renderer keeps the filter on the
	# texture object, so a page bound to two differently filtered uniforms is
	# filtered in both; the texel-by-texel read is `texelFetch` instead.
	var include: String = FileAccess.get_file_as_string(SCENE_INCLUDE)
	h.check("sampling.one_sampler_state",
		include.contains("uniform sampler2D page : hint_default_white, "
			+ "filter_linear_mipmap_anisotropic, repeat_disable;")
		and include.count("\nuniform sampler2D") == 1
		and include.contains("texelFetch(page"))

	var root: Node3D = Node3D.new()
	var built: MeshInstance3D = MeshInstance3D.new()
	var mesh: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO,
		Vector3.RIGHT, Vector3.UP])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, sharp)
	var foreign: ShaderMaterial = MeshBuilder.material_for(
		MeshBuilder.KIND_FLAT, MeshBuilder.NO_TEXTURE, sharp_bank)
	mesh.surface_set_material(1, foreign)
	built.mesh = mesh
	root.add_child(built)
	h.equal("sampling.switch_reaches_only_bank_materials",
		[MeshBuilder.set_sampling(root, GraphicsMode.SAMPLING_MIPMAPPED),
		sharp.get_shader_parameter(&"sampling"),
		foreign.get_shader_parameter(&"sampling")],
		[1, GraphicsMode.SAMPLING_MIPMAPPED, GraphicsMode.SAMPLING_NEAREST],
		"an untextured face has nothing to sample")
	var _back: int = MeshBuilder.set_sampling(root,
		GraphicsMode.SAMPLING_NEAREST)
	h.equal("sampling.switch_back", sharp.get_shader_parameter(&"sampling"),
		GraphicsMode.SAMPLING_NEAREST)
	root.free()

	# Each face carries its own rectangle of the atlas, which the mipmapped
	# read stays inside.
	h.equal("rect.of_a_face", MeshBuilder.face_rect(PackedVector2Array([
		Vector2(0.25, 0.5), Vector2(0.75, 0.125), Vector2(0.5, 0.625)])),
		Color(0.25, 0.125, 0.75, 0.625))
	h.equal("rect.of_no_coordinates", MeshBuilder.face_rect(
		PackedVector2Array()), Color(0.0, 0.0, 1.0, 1.0))
	var quad: Dictionary = {
		"vertices": [[0, 0, 0], [1600, 0, 0], [1600, 1600, 0], [0, 1600, 0]],
		"faces": [{"draw_kind": MeshBuilder.KIND_TEXTURE_PERSP, "texture": 0,
			"rgb": [0, 0, 0], "indices": [0, 1, 2, 3],
			"uvs": [[0, 0], [4096, 0], [4096, 8192], [0, 8192]]}],
	}
	var quad_mesh: ArrayMesh = MeshBuilder.build(quad, sharp_bank)
	var custom: PackedFloat32Array = PackedFloat32Array()
	if quad_mesh.get_surface_count() > 0:
		custom = quad_mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	h.equal("rect.reaches_the_vertices",
		Array(custom.slice(0, 4)) if custom.size() >= 4 else [],
		[0.0, 0.0, 0.125, 0.25], "u up to 4096 of 32768, v up to 8192")

	# docs/92 section 7.29: a body's lit faces carry the every-face switch in
	# their vertex alpha; a blended face keeps its blend.
	var mixed: Dictionary = quad.duplicate(true)
	DictRead.as_array(mixed["faces"]).append({
		"draw_kind": MeshBuilder.KIND_FLAT_BLEND, "rgb": [0, 0, 0],
		"indices": [0, 1, 2], "uvs": []})
	var alphas: Array = []
	for body: bool in [false, true]:
		var built_mesh: ArrayMesh = MeshBuilder.build(mixed, sharp_bank, body)
		for surface: int in range(built_mesh.get_surface_count()):
			var colours: PackedColorArray = \
				built_mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
			# Vertex colours are stored in 8 bits: 0.5 comes back as 127/255.
			alphas.append([MeshBuilder.variant_of(
				built_mesh.surface_get_material(surface)),
				roundi(colours[0].a * 255.0) if colours.size() > 0 else -1])
	h.equal("sun.body_faces_take_every_face", alphas, [
		[MeshBuilder.VARIANT_FLAT_BLEND, 127],
		[MeshBuilder.VARIANT_OPAQUE, 255],
		[MeshBuilder.VARIANT_FLAT_BLEND, 127],
		[MeshBuilder.VARIANT_OPAQUE, roundi(MeshBuilder.SUN_ALL_FACES * 255.0)]])

	# Faceted normals: a floor and a wall sharing an edge keep one normal
	# each. Smoothed across the shared corners, the wall's bent towards the
	# floor and its top took the sun's shadow (docs/92 section 7.29).
	var corner: Dictionary = {
		"vertices": [[0, 0, 0], [1600, 0, 0], [1600, 1600, 0], [0, 1600, 0],
			[1600, 0, 1600], [0, 0, 1600]],
		"faces": [
			{"draw_kind": MeshBuilder.KIND_FLAT, "rgb": [9, 9, 9],
				"indices": [0, 1, 2, 3], "uvs": []},
			{"draw_kind": MeshBuilder.KIND_FLAT, "rgb": [9, 9, 9],
				"indices": [0, 5, 4, 1], "uvs": []}],
	}
	var corner_mesh: ArrayMesh = MeshBuilder.build(corner, sharp_bank)
	var normals: Array[Vector3] = []
	if corner_mesh.get_surface_count() > 0:
		var packed: PackedVector3Array = \
			corner_mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		for normal: Vector3 in packed:
			var rounded: Vector3 = normal.snappedf(0.001)
			if not normals.has(rounded):
				normals.append(rounded)
	h.equal("normals.faceted", normals.size(), 2,
		"one per face, none bent across the shared edge")

	# The sun's contract with the lit variants (docs/92 section 7.29): with
	# no sun up the colour is EMISSION, so light() must add nothing -- the
	# upgrade screen's fill light drew its soldier a fifth brighter when it
	# did. The suites draw no frame, so the contract is read off the source.
	var light_at: int = include.find("void light() {")
	var light_head: String = include.substr(light_at, 160) \
		if light_at >= 0 else ""
	h.check("sun.light_adds_nothing_without_a_sun",
		light_head.contains("void light() {\n\tif (shadow_strength > 0.0) {"),
		"light() is one branch on shadow_strength")
	# Godot refuses `return` in the light processor, and the variant then
	# fails to compile -- a broken picture no headless suite would notice.
	var light_body: String = include.substr(light_at) if light_at >= 0 else ""
	h.check("sun.light_has_no_return", light_at >= 0
		and not light_body.contains("return"),
		"a `return` in light() is a shader compile error")
	h.check("sun.emission_only_without_a_sun", include.contains(
		"EMISSION = shadow_strength > 0.0 ? vec3(0.0) : ALBEDO;"))

	# The presets, as the named questions every consumer asks.
	h.equal("graphics.presets",
		[GraphicsMode.sampling(GraphicsMode.ORIGINAL),
		GraphicsMode.exact_colour(GraphicsMode.ORIGINAL),
		GraphicsMode.sampling(GraphicsMode.SMOOTH),
		GraphicsMode.exact_colour(GraphicsMode.SMOOTH),
		GraphicsMode.effect_lights(GraphicsMode.SMOOTH),
		GraphicsMode.sampling(GraphicsMode.ENHANCED),
		GraphicsMode.effect_lights(GraphicsMode.ENHANCED)],
		[GraphicsMode.SAMPLING_NEAREST, false, GraphicsMode.SAMPLING_LINEAR,
		true, false, GraphicsMode.SAMPLING_MIPMAPPED, true])
	_check_colour_depth(h)


## The `render_mode` line of a scene material's variant.
func _render_mode(material: ShaderMaterial) -> PackedStringArray:
	return _mode_of(material.shader.code) if material != null \
		and material.shader != null else PackedStringArray()


func _mode_of(code: String) -> PackedStringArray:
	for line: String in code.split("\n"):
		if line.begins_with("render_mode "):
			var out: PackedStringArray = PackedStringArray()
			for word: String in line.trim_prefix("render_mode ") \
					.trim_suffix(";").split(","):
				out.append(word.strip_edges())
			return out
	return PackedStringArray()


## The `#define`s in front of a variant's include.
func _defines(material: ShaderMaterial) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if material == null or material.shader == null:
		return out
	for line: String in material.shader.code.split("\n"):
		if line.begins_with("#define "):
			out.append(line.trim_prefix("#define ").strip_edges())
	return out


## docs/92 section 7.29: the cache's page is the exact 24-bit decode, and the
## original's RGB565 picture is one table away.
func _check_colour_depth(h: TestHarness) -> void:
	var quantised: Array[PackedByteArray] = MeshBuilder.channel_tables(
		PackedByteArray(), true)
	# Red/blue: (128 * 31) // 255 = 15, replicated (15 << 3) | (15 >> 2) = 123;
	# green: (128 * 63) // 255 = 31, (31 << 2) | (31 >> 4) = 125. The ends stay.
	h.equal("depth.quantised_tables",
		[quantised[0][128], quantised[1][128], quantised[2][128],
		quantised[0][0], quantised[1][255], quantised[0][8], quantised[0][9]],
		[123, 125, 123, 0, 255, 0, 8],
		"the engine's field scaling, then bit replication as the old cache had")
	var exact: Array[PackedByteArray] = MeshBuilder.channel_tables(
		PackedByteArray(), false)
	h.equal("depth.exact_is_identity", [exact[0][37], exact[1][200]], [37, 200])

	# A bank switched between the two rewrites its pages in place, so a
	# material that already holds one follows.
	var path: String = "user://test_mesh_depth.png"
	var page: Image = Image.create_empty(2, 1, false, Image.FORMAT_RGB8)
	page.set_pixel(0, 0, Color8(128, 128, 128))
	page.set_pixel(1, 0, Color8(3, 2, 3))
	h.equal("depth.fixture_written", page.save_png(path), OK)
	var index: Dictionary = {"precision": MeshBuilder.PRECISION_EXACT,
		"textures": [{"id": 0, "name": "probe", "file": "depth.png"}]}
	var dir: String = "user://test_mesh_depth_cache"
	var _made: Error = DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(dir + "/textures/T00"))
	var _copied: Error = DirAccess.copy_absolute(
		ProjectSettings.globalize_path(path),
		ProjectSettings.globalize_path(dir + "/textures/T00/depth.png"))
	var bank: Dictionary = MeshBuilder.load_textures(dir, "T00", index,
		GraphicsMode.ORIGINAL)
	var held: Texture2D = MeshBuilder.plain_texture(bank, 0)
	var before: int = held.get_image().get_pixel(0, 0).r8 if held != null else -1
	var rewritten: int = MeshBuilder.set_graphics(bank, GraphicsMode.SMOOTH)
	var after: int = held.get_image().get_pixel(0, 0).r8 if held != null else -1
	var curve: PackedByteArray = DictRead.as_dict(bank).get(MeshBuilder.CURVE,
		PackedByteArray())
	var expect_exact: int = curve[128] if not curve.is_empty() else 128
	var expect_quantised: int = curve[123] if not curve.is_empty() else 123
	h.equal("depth.bank_switches_in_place",
		[before, rewritten, MeshBuilder.plain_texture(bank, 0) == held],
		[expect_quantised, 1, true],
		"the same texture object, rewritten from the exact page")
	# The headless run's renderer keeps a texture's first image whatever
	# `update` hands it, so the rewritten pixels are only observable where a
	# real one draws -- the windowed and exported runs.
	if DisplayServer.get_name() != "headless":
		h.equal("depth.bank_rewrites_the_pixels", after, expect_exact)
	h.equal("depth.same_preset_rewrites_nothing",
		MeshBuilder.set_graphics(bank, GraphicsMode.ENHANCED), 0,
		"smooth and enhanced share the colour depth")
	for gone: String in [path, dir + "/textures/T00/depth.png"]:
		var _removed: Error = DirAccess.remove_absolute(
			ProjectSettings.globalize_path(gone))


## Which kinds the slice's own geometry contains.  Pinned so that a kind
## turning up for the first time is a visible change rather than a surface
## quietly drawn as something else.
func _check_corpus_kinds(h: TestHarness) -> void:
	var found: Dictionary = {}
	var faces: int = 0
	var polygons: Dictionary = {}
	for world_set: String in ["A00", "D00"]:
		var geometry: Dictionary = CacheFixture.geometry(world_set)
		if geometry.is_empty():
			continue
		var prototypes: Dictionary = DictRead.as_dict(geometry["prototypes"])
		for name: Variant in prototypes:
			var proto: Dictionary = DictRead.as_dict(prototypes[name])
			for entry: Variant in DictRead.as_array(proto["faces"]):
				var face: Dictionary = DictRead.as_dict(entry)
				var kind: int = DictRead.as_int(face["draw_kind"])
				found[kind] = DictRead.as_int(found.get(kind, 0)) + 1
				var corners: int = DictRead.as_array(face["indices"]).size()
				polygons[corners] = DictRead.as_int(
					polygons.get(corners, 0)) + 1
				faces += 1
	h.check("corpus.faces", faces > 0, "%d faces in the cached world sets"
		% faces)
	var kinds: Array = found.keys()
	kinds.sort()
	h.equal("corpus.kinds", str(kinds), str([0, 8, 12, 16, 20, 28]),
		"flat, affine texture, half-blended flat (the heal flash's three "
		+ "crosses, carried since 2026-09-03), perspective texture, masked "
		+ "and additive")
	var sizes: Array = polygons.keys()
	sizes.sort()
	h.check("corpus.polygon_sizes", DictRead.as_int(sizes[sizes.size() - 1]) > 4,
		"faces with more than four corners exist here: %s" % str(sizes))


## Whether every turn around the outline has the same sign, in the XZ plane.
func _is_convex(points: PackedVector3Array) -> bool:
	var sign_seen: int = 0
	var n: int = points.size()
	for i: int in range(n):
		var a: Vector3 = points[i]
		var b: Vector3 = points[(i + 1) % n]
		var c: Vector3 = points[(i + 2) % n]
		var cross: float = (b.x - a.x) * (c.z - a.z) \
			- (b.z - a.z) * (c.x - a.x)
		if is_zero_approx(cross):
			continue
		var here: int = 1 if cross > 0.0 else -1
		if sign_seen != 0 and here != sign_seen:
			return false
		sign_seen = here
	return true


## Twice the area of a triangulation, halved -- in the XZ plane, which is where
## the fixtures above lie.
func _area(points: PackedVector3Array, indices: PackedInt32Array) -> float:
	var total: float = 0.0
	var i: int = 0
	while i + 2 < indices.size():
		var a: Vector3 = points[indices[i]]
		var b: Vector3 = points[indices[i + 1]]
		var c: Vector3 = points[indices[i + 2]]
		total += absf((b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x))
		i += 3
	return total * 0.5


## The A00 cache's overdraw marks: `prototyp_parse.py --check`'s corpus line
## gives the whole world set 41 faces over 15 prototypes, none deeper than two
## layers.  A published cache carries the prototypes its missions name, so
## the face count differs between the campaign cache and the development one
## and only the depth is pinned.
const A00_OVERDRAW_DEEPEST: int = 2
## `LEVEL01A.004`: two faces one layer down and one two layers down.
const LEVEL01A_004_OVERDRAW: Array = [1, 1, 2]


func _check_overdraw(h: TestHarness) -> void:
	# A square wall in the engine's XZ plane.  Which side it is seen from is
	# not the point; that the recession runs along its Newell normal -- the
	# direction the material's back-face cull hides -- is.
	var square: Array = [[0, 0, 0], [1600, 0, 0], [1600, 0, 1600], [0, 0, 1600]]
	var points: PackedVector3Array = PackedVector3Array()
	for corner: Variant in square:
		var c: Array = DictRead.as_array(corner)
		points.append(WorldSpace.to_godot(DictRead.as_int(c[0]),
			DictRead.as_int(c[1]), DictRead.as_int(c[2])))
	var normal: Vector3 = MeshBuilder.newell(points)
	var one: PackedVector3Array = MeshBuilder.receded(points, 1)
	var two: PackedVector3Array = MeshBuilder.receded(points, 2)
	h.equal("overdraw.count_kept", one.size(), points.size())
	h.check("overdraw.step_is_sixteen_units",
		is_equal_approx(MeshBuilder.OVERDRAW_STEP, 16.0 / 1600.0),
		"1 cm per layer: over the 24-bit depth resolution at 64 m")
	var moved: Vector3 = one[0] - points[0]
	h.check("overdraw.along_the_newell_normal",
		moved.normalized().is_equal_approx(normal.normalized())
			and is_equal_approx(moved.length(), MeshBuilder.OVERDRAW_STEP),
		"moved %s, Newell %s" % [str(moved), str(normal.normalized())])
	h.check("overdraw.linear_in_layers",
		(two[2] - points[2]).is_equal_approx(moved * 2.0))
	h.equal("overdraw.zero_area_untouched", str(MeshBuilder.receded(
		PackedVector3Array([Vector3.ZERO, Vector3.ONE, Vector3.ONE * 2.0]), 1)),
		str(PackedVector3Array([Vector3.ZERO, Vector3.ONE, Vector3.ONE * 2.0])),
		"a face with no normal has no side to recede from")

	# Through the builder: the same square twice, the second marked, comes
	# out as two quads whose vertices differ by exactly one step.
	var textures: Dictionary = {MeshBuilder.PLAIN: {}, MeshBuilder.KEYED: {}}
	var proto: Dictionary = {
		"vertices": square,
		"faces": [
			{"draw_kind": MeshBuilder.KIND_FLAT, "texture": -1,
				"rgb": [255, 255, 255], "indices": [0, 1, 2, 3], "uvs": []},
			{"draw_kind": MeshBuilder.KIND_FLAT, "texture": -1,
				"rgb": [255, 255, 255], "indices": [0, 1, 2, 3], "uvs": [],
				MeshBuilder.OVERDRAW: 1},
		],
	}
	var mesh: ArrayMesh = MeshBuilder.build(proto, textures)
	h.equal("overdraw.one_surface", mesh.get_surface_count(), 1)
	var arrays: Array = mesh.surface_get_arrays(0)
	var built: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	h.equal("overdraw.corner_count", built.size(), 12, "two quads, six corners each")
	var receded: int = 0
	var in_place: int = 0
	for corner: Vector3 in built:
		var d: float = (corner - points[0]).dot(normal.normalized())
		if is_zero_approx(d):
			in_place += 1
		elif is_equal_approx(d, MeshBuilder.OVERDRAW_STEP):
			receded += 1
	h.equal("overdraw.first_in_place", in_place, 6, "the winner stays put")
	h.equal("overdraw.second_one_step_back", receded, 6)

	# The fixture: the marks the converter wrote for World_A00.
	var geometry: Dictionary = CacheFixture.geometry("A00")
	if geometry.is_empty():
		return
	var prototypes: Dictionary = DictRead.as_dict(geometry["prototypes"])
	var marked: int = 0
	var deepest: int = 0
	var sample: Array = []
	for name: Variant in prototypes:
		var faces: Array = DictRead.as_array(
			DictRead.as_dict(prototypes[name])["faces"])
		for entry: Variant in faces:
			var face: Dictionary = DictRead.as_dict(entry)
			var layers: int = DictRead.as_int(face.get(MeshBuilder.OVERDRAW, 0))
			if layers <= 0:
				continue
			marked += 1
			deepest = maxi(deepest, layers)
			if DictRead.as_string(name) == "LEVEL01A.004":
				sample.append(layers)
	h.check("overdraw.a00.marked_faces", marked > 0,
		"%d faces marked in the cached World_A00" % marked)
	h.equal("overdraw.a00.deepest", deepest, A00_OVERDRAW_DEEPEST)
	sample.sort()
	h.equal("overdraw.a00.level01a_004", str(sample), str(LEVEL01A_004_OVERDRAW))


## What Godot 4.7.2's Compatibility renderer drew for an unshaded texel of
## 0..63 on 2026-09-22 (identity from 62 up), measured through the windowed
## probe docs/92 section 7.25 names.  The model in [PaletteCurve] has to
## reproduce it to within a level, and its table has to undo it.
const GL_OUTPUT_HEAD: PackedInt32Array = [
	0, 0, 0, 0, 0, 0, 0, 0, 1, 3, 4, 5, 6, 8, 9, 10,
	11, 12, 14, 15, 16, 17, 18, 19, 21, 22, 23, 24, 25, 26, 27, 29,
	30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 42, 43, 44, 45, 46,
	47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 62, 63,
]
const GL_OUTPUT_IDENTITY_FROM: int = 62
## The RGB565 expansions the converter writes for red and blue.
const RGB565_FIVE_BIT: PackedInt32Array = [0, 8, 16, 24, 33, 41, 49, 57, 66,
	74, 82, 90, 99, 107, 115, 123, 132, 140, 148, 156, 165, 173, 181, 189, 198,
	206, 214, 222, 231, 239, 247, 255]


func _measured(v: int) -> int:
	return GL_OUTPUT_HEAD[v] if v < GL_OUTPUT_HEAD.size() else v


func _check_palette_curve(h: TestHarness) -> void:
	var worst_model: int = 0
	for v: int in range(256):
		var drawn: int = roundi(PaletteCurve.forward(float(v) / 255.0) * 255.0)
		worst_model = maxi(worst_model, absi(drawn - _measured(v)))
	h.check("curve.model_matches_measured_within_one", worst_model <= 1,
		"worst |model - measured| = %d" % worst_model)
	var identity_from: int = 0
	for v: int in range(GL_OUTPUT_HEAD.size()):
		if GL_OUTPUT_HEAD[v] != v:
			identity_from = v + 1
	h.equal("curve.measured_identity_from", identity_from, GL_OUTPUT_IDENTITY_FROM)
	var curve: PackedByteArray = PaletteCurve.table()
	h.equal("curve.table_size", curve.size(), 256)
	h.equal("curve.black_stays_black", curve[0], 0,
		"the colour key reads exactly zero")
	h.equal("curve.white_stays_white", curve[255], 255)
	var worst_round_trip: int = 0
	var exact: int = 0
	var monotonic: bool = true
	for v: int in range(256):
		var err: int = absi(_measured(curve[v]) - v)
		worst_round_trip = maxi(worst_round_trip, err)
		if err == 0:
			exact += 1
		if v > 0 and curve[v] < curve[v - 1]:
			monotonic = false
	h.equal("curve.round_trip_worst", worst_round_trip, 1,
		"one level, below the original's RGB565 quantisation")
	# 234 on the measuring host; the last few sit on near-ties of `pow`, which
	# another libm may round the other way.
	h.check("curve.round_trip_mostly_exact", exact >= 230,
		"%d of 256 exact" % exact)
	h.check("curve.monotonic", monotonic)
	var off: int = 0
	for v: int in RGB565_FIVE_BIT:
		if _measured(curve[v]) != v:
			off += 1
	h.check("curve.rgb565_red_blue_nearly_all_exact", off <= 3,
		"%d of %d expansions one level off (41 and 57 on the measuring host)"
		% [off, RGB565_FIVE_BIT.size()])
	h.check("curve.dark_texel_lifted", curve[11] >= 15 and curve[11] <= 16,
		"11 drew as 5 and 16 drew as 11; the model's boundary may pick 15 (got %d)"
		% curve[11])
	var image: Image = Image.create_empty(2, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color8(0, 0, 0, 0))
	image.set_pixel(1, 0, Color8(11, 21, 200, 255))
	var remapped: Image = PaletteCurve.remap(image, curve)
	h.equal("curve.remap_keeps_hole", remapped.get_pixel(0, 0).a8, 0)
	h.equal("curve.remap_keeps_black", remapped.get_pixel(0, 0).r8, 0)
	h.equal("curve.remap_channels", str([remapped.get_pixel(1, 0).r8,
		remapped.get_pixel(1, 0).g8, remapped.get_pixel(1, 0).b8,
		remapped.get_pixel(1, 0).a8]),
		str([curve[11], curve[21], curve[200], 255]))
	var rgb: Image = Image.create_empty(1, 1, false, Image.FORMAT_RGB8)
	rgb.set_pixel(0, 0, Color8(16, 16, 16))
	h.equal("curve.remap_rgb8_format",
		PaletteCurve.remap(rgb, curve).get_format(), Image.FORMAT_RGB8,
		"a three-byte image stays three bytes")
	h.equal("curve.colour", PaletteCurve.colour(Color8(11, 0, 255, 128), curve),
		Color8(curve[11], 0, 255, 128))
	h.equal("curve.active_follows_the_rendering_method", PaletteCurve.is_active(),
		RenderingServer.get_current_rendering_method() == "gl_compatibility")


## `--hd=DIR`: a page the folder holds is read from it at any size of the
## same aspect, and its keyed copy is made from it too; a page it lacks
## stays the cache's; the `anim` atlas is drawn from the folder too (a whole
## multiple only), but the lights still read the cache's.
func _check_hd_override(h: TestHarness) -> void:
	var cache: String = "user://test_mesh_hd_cache"
	var hd: String = "user://test_mesh_hd_override"
	var made: PackedStringArray = []
	for at: String in [cache + "/textures/T00", hd + "/textures/T00"]:
		var _dir: Error = DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path(at))
	var pages: Array = [[cache + "/textures/T00/0.png", 4, 128],
		[cache + "/textures/T00/1.png", 4, 128],
		[cache + "/textures/T00/2.png", 4, 128],
		[hd + "/textures/T00/wall.png", 16, 0],
		[hd + "/textures/T00/anim.png", 16, 200]]
	for page: Array in pages:
		var side: int = DictRead.as_int(page[1])
		var image: Image = Image.create_empty(side, side, false,
			Image.FORMAT_RGB8)
		var grey: int = DictRead.as_int(page[2])
		image.fill(Color8(grey, grey, grey))
		var path: String = DictRead.as_string(page[0])
		h.equal("hd.fixture_written", image.save_png(path), OK)
		made.append(path)
	var index: Dictionary = {"precision": MeshBuilder.PRECISION_EXACT,
		"textures": [{"id": 0, "name": "wall", "file": "0.png"},
			{"id": 1, "name": "floor", "file": "1.png"},
			{"id": 2, "name": "anim", "file": "2.png"}]}
	var bank: Dictionary = MeshBuilder.load_textures(cache, "T00", index,
		GraphicsMode.ENHANCED, hd)
	var sizes: Array = []
	for id: int in range(3):
		var page: Texture2D = MeshBuilder.plain_texture(bank, id)
		sizes.append(page.get_width() if page != null else -1)
	h.equal("hd.pages_by_name", [sizes, bank[MeshBuilder.HD_PAGES]],
		[[16, 4, 16], 2], "wall and anim from the folder at 4x; floor missing")
	var lit: Image = MeshBuilder.atlas_image(bank)
	h.equal("hd.lights_read_the_cache_atlas",
		[lit.get_width(), lit.get_pixel(0, 0).r8] if lit != null else [],
		[4, 128], "the effect lights' tile colours stay the original's")
	var keyed: Texture2D = MeshBuilder.keyed_texture(bank, 0)
	var key: Image = keyed.get_image() if keyed != null else null
	h.equal("hd.keyed_from_the_override",
		[key.get_width(), key.get_pixel(3, 3).a8] if key != null else [],
		[16, 0], "the HD page's black is the hole, at the HD size")
	h.equal("hd.source_is_the_override",
		MeshBuilder.source_image(bank, 0).get_width(), 16)
	var plain: Dictionary = MeshBuilder.load_textures(cache, "T00", index,
		GraphicsMode.ENHANCED)
	h.equal("hd.none_without_the_flag",
		[MeshBuilder.plain_texture(plain, 0).get_width(),
		plain[MeshBuilder.HD_PAGES]], [4, 0])
	h.equal("hd.flag_parsed", [
		CacheLoader.hd_dir(PackedStringArray(["--cache=x", "--hd=/a b"])),
		CacheLoader.hd_dir(PackedStringArray(["--cache=x"]))], ["/a b", ""])
	# The launcher's two modes: ORIGINAL never carries --hd, and each mode
	# has its own settings file under user://.
	var launcher: GDScript = load("res://game/launcher.gd") as GDScript
	var original_args: PackedStringArray = launcher.call("mode_args", "original",
		"/h", "")
	var hd_args: PackedStringArray = launcher.call("mode_args", "hd", "/h",
		"--cache=/c")
	var hd_missing: PackedStringArray = launcher.call("hd_problems",
		"user://no_such_hd")
	h.equal("launcher.mode_args", [original_args, hd_args], [
		PackedStringArray(["--profile=original"]),
		PackedStringArray(["--profile=hd", "--hd=/h", "--cache=/c"])])
	h.equal("launcher.original_reads_no_hd", CacheLoader.hd_dir(original_args), "")
	h.equal("launcher.profiles", [
		CacheLoader.profile(hd_args),
		GameSettings.path_for_profile("original"),
		GameSettings.path_for_profile("hd"),
		GameSettings.path_for_profile("../x"),
		GameSettings.path_for_profile("")], ["hd",
		"user://profiles/original/settings.json",
		"user://profiles/hd/settings.json", "", ""])
	h.check("launcher.hd_problems_named", not hd_missing.is_empty())
	_check_runtime_problems(h, launcher)
	# Reuse the synthetic override after its rendering assertions.
	var manifest_path: String = hd + "/hd_manifest.json"
	made.append(manifest_path)
	var wall: Dictionary = {"path": "textures/T00/wall.png"}
	var cases: Array = [{}, [null], [{"path": 1}], [wall, {"path": "missing.png"}], [wall]]
	for i: int in range(cases.size()):
		var manifest_file: FileAccess = FileAccess.open(manifest_path, FileAccess.WRITE)
		if manifest_file == null:
			h.check("launcher.manifest_written", false)
			break
		manifest_file.store_string(JSON.stringify({"files": cases[i]}))
		manifest_file.close()
		var issues: PackedStringArray = launcher.call("hd_problems", hd)
		h.equal("launcher.manifest_%d" % i, issues.is_empty(), i == cases.size() - 1)
	var empty: FileAccess = FileAccess.open(hd + "/textures/T00/wall.png", FileAccess.WRITE)
	h.check("launcher.truncated_fixture", empty != null)
	if empty != null:
		empty.close()
		var after: PackedStringArray = launcher.call("hd_problems", hd)
		h.check("launcher.reject_empty_override", not after.is_empty())
	for gone: String in made:
		var _removed: Error = DirAccess.remove_absolute(
			ProjectSettings.globalize_path(gone))


## `--hd=DIR` for plates and briefing pictures: a whole multiple of the
## cache's picture is drawn at the cache's size; a missing one, or one of
## another shape, leaves the cache's; without the flag nothing changes. The
## plate layout's tiled bands are cut from the HD pixels at layout size.
func _check_hd_art(h: TestHarness) -> void:
	var hd: String = ProjectSettings.globalize_path("user://test_mesh_hd_art")
	var paths: CachePaths = CacheFixture.paths()
	var plain: Art = Art.open(paths)
	var native: Texture2D = plain.plate("plate_1")
	if native == null or plain.briefing_picture("barrel") == null:
		h.check("hd.art", false, CacheFixture.missing_hint())
		return
	var made: PackedStringArray = []
	for at: String in [hd + "/art/plates", hd + "/art/briefing"]:
		var _dir: Error = DirAccess.make_dir_recursive_absolute(at)
	var big: Image = native.get_image().duplicate() as Image
	big.resize(big.get_width() * 4, big.get_height() * 4,
		Image.INTERPOLATE_NEAREST)
	var odd: Image = Image.create_empty(70, 61, false, Image.FORMAT_RGB8)
	for row: Array in [[hd + "/art/plates/plate_1.png", big],
			[hd + "/art/briefing/barrel.png", odd]]:
		var path: String = DictRead.as_string(row[0])
		var image: Image = row[1]
		h.equal("hd.art_fixture_written", image.save_png(path), OK)
		made.append(path)
	var art: Art = Art.open(paths, hd)
	var plate: Texture2D = art.plate("plate_1")
	h.equal("hd.plate_replaced",
		[plate.get_size(), plate.get_image().get_width()],
		[native.get_size(), native.get_width() * 4],
		"layout size is the cache's; the pixels are the override's")
	h.equal("hd.plate_missing_keeps_cache",
		art.plate("plate_5").get_image().get_width(),
		plain.plate("plate_5").get_width())
	h.equal("hd.wrong_shape_keeps_cache",
		art.briefing_picture("barrel").get_image().get_size(),
		plain.briefing_picture("barrel").get_image().get_size())
	h.equal("hd.none_without_the_flag",
		plain.plate("plate_1").get_image().get_width(), native.get_width())
	var band: TextureRect = PlateLayout._piece(plate, plate.get_image(),
		Rect2i(8, 4, 16, 8), "band") as TextureRect
	var tile: Texture2D = band.texture
	h.equal("hd.band_tile_at_layout_size",
		[tile.get_size(), tile.get_image().get_size(),
		tile.get_image().get_pixel(0, 0)],
		[Vector2(16, 8), Vector2i(64, 32), big.get_pixel(32, 16)])
	band.free()
	# `ui/` sprites: the same rule, and a button face composed from HD
	# pieces keeps the native span while carrying the HD pixels.
	var _ui: Error = DirAccess.make_dir_recursive_absolute(hd + "/ui/buttons")
	for index: int in range(3):
		var piece: Image = plain.sprite(Art.BUTTON_LIBRARY,
			index).get_image().duplicate() as Image
		piece.resize(piece.get_width() * 4, piece.get_height() * 4,
			Image.INTERPOLATE_NEAREST)
		var path: String = "%s/ui/buttons/%03d.png" % [hd, index]
		h.equal("hd.ui_fixture_written", piece.save_png(path), OK)
		made.append(path)
	var hd_art: Art = Art.open(paths, hd)
	var sprite: Texture2D = hd_art.sprite(Art.BUTTON_LIBRARY, 0)
	var cache_sprite: Texture2D = plain.sprite(Art.BUTTON_LIBRARY, 0)
	h.equal("hd.ui_sprite_replaced",
		[sprite.get_size(), sprite.get_image().get_width()],
		[cache_sprite.get_size(), cache_sprite.get_width() * 4])
	var face: Texture2D = hd_art.button_face(Art.BUTTON_BASE_ACTION, 6)
	var cache_face: Texture2D = plain.button_face(Art.BUTTON_BASE_ACTION, 6)
	var small: Image = face.get_image().duplicate() as Image
	small.resize(cache_face.get_width(), cache_face.get_height(),
		Image.INTERPOLATE_NEAREST)
	h.equal("hd.ui_face_native_span",
		[face.get_size(), face.get_image().get_width(),
		small.get_data() == cache_face.get_image().get_data()],
		[cache_face.get_size(), cache_face.get_width() * 4, true],
		"the 4x face samples back to the cache's face exactly")
	for gone: String in made:
		var _removed: Error = DirAccess.remove_absolute(gone)


## `--hd=DIR` for cutscenes: a `Video/<dir>/` bank is a world bank under the
## set `video_<dir>`, so `textures/video_<dir>/<name>.png` replaces its page;
## without one the bank is the cache's, and the cache's files are not touched.
func _check_hd_sequence(h: TestHarness) -> void:
	var cache: String = CacheFixture.cache_dir()
	var listing: Dictionary = CacheFixture.read_json(
		cache + "/sequences/Seq_1/index.json")
	var set_name: String = DictRead.as_string(listing.get("texture_set", ""))
	var index: Dictionary = CacheFixture.read_json(
		"%s/textures/%s/index.json" % [cache, set_name])
	var pages: Array = DictRead.as_array(index.get("textures", []))
	if pages.is_empty():
		h.check("hd.sequence", false, CacheFixture.missing_hint())
		return
	var first: Dictionary = pages[0]
	var page: String = "%s/textures/%s/%s" % [cache, set_name,
		DictRead.as_string(first["file"])]
	var before: String = FileAccess.get_sha256(page)
	var hd: String = ProjectSettings.globalize_path("user://test_mesh_hd_seq")
	var _dir: Error = DirAccess.make_dir_recursive_absolute(
		"%s/textures/%s" % [hd, set_name])
	var override: String = "%s/textures/%s/%s.png" % [hd, set_name,
		DictRead.as_string(first["name"])]
	var image: Image = Image.create_empty(1024, 1024, false, Image.FORMAT_RGB8)
	image.fill(Color8(200, 0, 0))
	h.equal("hd.sequence_fixture_written", image.save_png(override), OK)
	var with_hd: SequenceLibrary = SequenceLibrary.open_directory(cache, "Seq_1",
		GraphicsMode.ENHANCED, hd)
	var without: SequenceLibrary = SequenceLibrary.open_directory(cache, "Seq_1",
		GraphicsMode.ENHANCED)
	var id: int = DictRead.as_int(first["id"])
	h.equal("hd.sequence_page_replaced",
		[with_hd._textures[MeshBuilder.HD_PAGES],
		MeshBuilder.plain_texture(with_hd._textures, id).get_width(),
		without._textures[MeshBuilder.HD_PAGES],
		MeshBuilder.plain_texture(without._textures, id).get_width()],
		[1, 1024, 0, DictRead.as_int(first["width"])])
	h.equal("hd.sequence_cache_untouched", FileAccess.get_sha256(page), before)
	var _removed: Error = DirAccess.remove_absolute(override)


## The launcher's ORIGINAL gate on a scratch game folder: an empty folder
## names Launcher.exe, the start script and Incubation.exe; a stand-in exe that
## is not the known-working one is refused by hash.
func _check_runtime_problems(h: TestHarness, launcher: GDScript) -> void:
	var dir: String = ProjectSettings.globalize_path("user://test_original_game")
	var made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var empty: PackedStringArray = launcher.call("original_problems", dir)
	h.check("launcher.original_unset", made == OK and empty.size() == 3
		and "
".join(empty).contains("Launcher.exe"), "
".join(empty))
	var exe: String = dir.path_join("Incubation.exe")
	var file: FileAccess = FileAccess.open(exe, FileAccess.WRITE)
	file.store_string("not the game")
	file.close()
	var wrong: PackedStringArray = launcher.call("original_problems", dir)
	h.check("launcher.original_exe_hash",
		"
".join(wrong).contains("not the known-working one"), "
".join(wrong))
	for gone: String in [exe, dir]:
		var _removed: Error = DirAccess.remove_absolute(gone)


## Sprint 29: the modelled lamp fixtures ([XxiFixtures]) -- the switch, the
## manifest's refusals, the light file's `model`, the default model, where a
## model stands, when a tripod may, and the scenery probes.
func _check_xxi_fixtures(h: TestHarness) -> void:
	h.check("xxi.fix.off_part", XxiLighting.OFF_PARTS.has("fixtures"))
	h.equal("xxi.fix.off_parsed", XxiLighting.parse_off(PackedStringArray(
		["--xxi-off=fixtures"]))["off"], PackedStringArray(["fixtures"]))
	var good: Dictionary = {"schema": XxiFixtures.SCHEMA, "models": {
		"bulkhead": {"file": "bulkhead.glb", "kind": "wall", "lens": [0, 0, 0.09], "size": [0.3, 0.7, 0.13]},
		"tripod": {"file": "tripod.glb", "kind": "floor", "lens": [0, 1.68, 0.09], "size": [1.0, 1.9, 0.9],
			"foot_radius": 0.6}}}
	var read: Dictionary = XxiFixtures.read_manifest(good)
	var models: Dictionary = DictRead.as_dict(read["models"])
	h.check("xxi.fix.manifest_read", models.size() == 2 and DictRead.as_string(read["reason"]).is_empty(),
		DictRead.as_string(read["reason"]))
	if models.has("tripod"):
		var tripod: Dictionary = DictRead.as_dict(models["tripod"])
		var lens: Vector3 = tripod["lens"]
		h.check("xxi.fix.manifest_values", lens.is_equal_approx(Vector3(0, 1.68, 0.09))
			and is_equal_approx(DictRead.as_float(tripod["foot_radius"]), 0.6)
			and is_equal_approx(DictRead.as_float(tripod["height"]), 1.9))
	h.check("xxi.fix.refuse_not_object", not DictRead.as_string(
		XxiFixtures.read_manifest([])["reason"]).is_empty())
	h.check("xxi.fix.refuse_schema", not DictRead.as_string(XxiFixtures.read_manifest(
		{"schema": "other", "models": {}})["reason"]).is_empty())
	var wrong: Dictionary = {
		"lantern": {"file": "l.glb", "kind": "wall", "lens": [0, 0, 0], "size": [1, 1, 1]},
		"strip": {"file": "../strip.glb", "kind": "wall", "lens": [0, 0, 0], "size": [1, 1, 1]},
		"bulkhead": {"file": "b.glb", "kind": "floor", "lens": [0, 0, 0], "size": [1, 1, 1]},
		"tripod": {"file": "t.glb", "kind": "floor", "lens": [0, 1.7, 0], "size": [1, 2, 1]}}
	var refused: Dictionary = XxiFixtures.read_manifest({"schema": XxiFixtures.SCHEMA, "models": wrong})
	h.check("xxi.fix.refuse_each", DictRead.as_dict(refused["models"]).is_empty(),
		str(DictRead.as_dict(refused["models"]).keys()))
	h.check("xxi.fix.refuse_names_all", DictRead.as_string(refused["reason"]).split("; ").size() == 4,
		DictRead.as_string(refused["reason"]))
	var lensless: Dictionary = {"bulkhead": {"file": "b.glb", "kind": "wall", "lens": [0, 0, 9.0],
		"size": [1, 1, 1]}}
	h.check("xxi.fix.refuse_lens", DictRead.as_dict(XxiFixtures.read_manifest(
		{"schema": XxiFixtures.SCHEMA, "models": lensless})["models"]).is_empty())
	# The light file's `model`: known names only, the lamp refused otherwise.
	var lamp_file: Dictionary = {"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [
		{"at": [1, 1.68, 1], "model": "tripod"}, {"at": [2, 3, 1], "model": "lantern"},
		{"at": [3, 3, 1], "model": 4}, {"at": [4, 3, 1]}]}
	var lamps_read: Dictionary = XxiLighting.read_light_file(lamp_file)
	var lamps: Array = DictRead.as_array(lamps_read["lamps"])
	h.check("xxi.fix.model_read", lamps.size() == 2
		and not DictRead.as_string(lamps_read["reason"]).is_empty())
	if lamps.size() == 2:
		var first: XxiLighting.Lamp = lamps[0]
		var plain: XxiLighting.Lamp = lamps[1]
		h.check("xxi.fix.model_values", first.model == "tripod" and plain.model == "")
	# The default model: a wall housing's lamp a strip, any other a bulkhead.
	h.equal("xxi.fix.default_bare", XxiFixtures.model_for("", ""), "bulkhead")
	h.equal("xxi.fix.default_pillar", XxiFixtures.model_for("", "pillar"), "bulkhead")
	h.equal("xxi.fix.default_housing", XxiFixtures.model_for("", "housing"), "strip")
	h.equal("xxi.fix.named_wins", XxiFixtures.model_for("tripod", "housing"), "tripod")
	# The mounting surface: a pillar's shaft face, a wall housing's wall, else
	# the bare offset.
	var props: Array = DictRead.as_array(XxiProps.read_props([
		{"type": "pillar", "at": [4.0, 0.0, 1.0], "out": [0, 0, -1], "size": [0.45, 14.0, 0.2],
			"lamp": "a"},
		{"type": "housing", "at": [8.0, 3.0, 1.0], "out": [0, 0, -1], "size": [0.5, 0.46, 0.26],
			"lamp": "b"}], {"a": true, "b": true})["props"])
	h.equal("xxi.fix.props_read", props.size(), 2)
	if props.size() == 2:
		var pillar: XxiProps.Prop = props[0]
		var housing: XxiProps.Prop = props[1]
		h.check("xxi.fix.mount_pillar", is_equal_approx(XxiFixtures.mount_depth(Vector3(4.0, 3.5, 0.7),
			pillar, 0.21), 1.0 - 0.7 - XxiProps.shaft_depth(pillar)))
		h.check("xxi.fix.mount_housing", is_equal_approx(XxiFixtures.mount_depth(
			Vector3(8.0, 3.2, 0.79), housing, 0.21), 0.21))
	h.check("xxi.fix.mount_bare", is_equal_approx(XxiFixtures.mount_depth(Vector3.ZERO, null, 0.21), 0.21))
	# Where a model stands: a wall model on the surface behind its lamp, facing
	# out, its lens level with the lamp; a floor model on the floor under it.
	var wall: Transform3D = XxiFixtures.placement("wall", Vector3(0, 0, 0.09), Vector3(5, 3.5, 0.65),
		Vector3(0, 0, -1), 0.15, 0.0)
	h.check("xxi.fix.wall_place", wall.origin.is_equal_approx(Vector3(5, 3.5, 0.8))
		and wall.basis.z.is_equal_approx(Vector3(0, 0, -1)) and wall.basis.y.is_equal_approx(Vector3.UP),
		str(wall))
	h.check("xxi.fix.wall_lens", (wall * Vector3(0, 0, 0.09)).is_equal_approx(Vector3(5, 3.5, 0.71)))
	var floor_at: Transform3D = XxiFixtures.placement("floor", Vector3(0, 1.68, 0.09),
		Vector3(26, 1.7, -4), Vector3(1, 0, 0), 0.0, 0.0)
	h.check("xxi.fix.floor_place", is_zero_approx(floor_at.origin.y)
		and Vector2((floor_at * Vector3(0, 1.68, 0.09)).x, (floor_at * Vector3(0, 1.68, 0.09)).z)
			.is_equal_approx(Vector2(26, -4)), str(floor_at))
	h.check("xxi.fix.facing_vertical", XxiFixtures.facing(Vector3.UP).z.is_equal_approx(Vector3(0, 0, 1)))
	h.equal("xxi.fix.tripod_fits", XxiFixtures.tripod_problem(Vector3(0, 1.7, 0), Vector3(0, 1.68, 0), 0.0),
		"")
	h.check("xxi.fix.tripod_floats", not XxiFixtures.tripod_problem(Vector3(0, 3.5, 0),
		Vector3(0, 1.68, 0), 0.0).is_empty())
	h.check("xxi.fix.foot_rect", XxiFixtures.foot_rect(Vector3(2, 0, 3), 0.5).is_equal_approx(
		Rect2(Vector2(1.5, 2.5), Vector2(1, 1))))
	h.equal("xxi.fix.feet_in_a_cell", XxiProps.rect_blocks(XxiFixtures.foot_rect(Vector3(2, 0, 3), 0.6),
		PackedVector2Array([Vector2(10, 10), Vector2(2, 4.2)])), 1)
	h.equal("xxi.fix.feet_clear", XxiProps.rect_blocks(XxiFixtures.foot_rect(Vector3(2, 0, 3), 0.6),
		PackedVector2Array([Vector2(2, 5)])), -1)
	h.check("xxi.fix.lens_energy_bounded", XxiFixtures.lens_energy(100.0) <= XxiFixtures.LENS_GAIN
		* XxiFixtures.STRENGTH_HIGH + 1e-6 and XxiFixtures.lens_energy(0.01) >= XxiFixtures.LENS_GAIN
		* XxiFixtures.STRENGTH_LOW - 1e-6)
	# The scenery probes on built meshes (no tree needed): a wall 0.2 m behind a
	# lamp, a crate in a tripod's place.
	var root: Node3D = Node3D.new()
	var face: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2, 2)
	face.mesh = quad
	face.position = Vector3(0, 3, 1.0)
	root.add_child(face)
	var box: MeshInstance3D = MeshInstance3D.new()
	var crate: BoxMesh = BoxMesh.new()
	crate.size = Vector3(1, 1, 1)
	box.mesh = crate
	box.position = Vector3(10, 0.5, 0)
	root.add_child(box)
	h.check("xxi.fix.wall_found", is_equal_approx(XxiFixtures.surface_behind(root, Vector3(0.1, 3.1, 0.8),
		Vector3(0, 0, -1), 0.6, {}), 0.2), str(XxiFixtures.surface_behind(root, Vector3(0.1, 3.1, 0.8),
		Vector3(0, 0, -1), 0.6, {})))
	h.check("xxi.fix.wall_none", XxiFixtures.surface_behind(root, Vector3(5, 3, 0.8), Vector3(0, 0, -1),
		0.6, {}) == INF)
	h.check("xxi.fix.place_taken", XxiFixtures.occupied(root, Vector3(10.4, 0, 0.3), 0.6, 0.0, 1.9, {}))
	h.check("xxi.fix.place_free", not XxiFixtures.occupied(root, Vector3(14, 0, 0), 0.6, 0.0, 1.9, {}))
	crate.size = Vector3(1, 4, 1)
	box.position.y = 2.0
	h.check("xxi.fix.head_inside", XxiFixtures.occupied(root, Vector3(10, 0, 0), 0.2, 0.0, 1.9, {}))
	box.position.y = 4.1
	h.check("xxi.fix.overhead_clear", not XxiFixtures.occupied(root, Vector3(10, 0, 0), 0.2, 0.0, 1.9, {}))
	crate.size = Vector3.ONE
	box.position.y = 0.5
	# An additive glow in front of the wall is not the wall: the probe passes it.
	var glow: MeshInstance3D = MeshInstance3D.new()
	var sheet: QuadMesh = QuadMesh.new()
	sheet.size = Vector2(2, 2)
	glow.mesh = sheet
	var additive: ShaderMaterial = ShaderMaterial.new()
	additive.shader = load(MeshBuilder.SHADER_DIR + MeshBuilder.VARIANT_ADD + MeshBuilder.SHADER_SUFFIX)
	glow.material_override = additive
	glow.position = Vector3(0, 3, 0.9)
	root.add_child(glow)
	h.check("xxi.fix.glow_is_not_a_wall", not XxiFixtures.solid(glow, 0) and is_equal_approx(
		XxiFixtures.surface_behind(root, Vector3(0.1, 3.1, 0.8), Vector3(0, 0, -1), 0.6, {}), 0.2))
	_check_xxi_fixture_dressing(h, root)
	root.free()


## Sprint 30: a wall fixture's spill row, its turn to an oblique wall, the wall
## probe under it and its grime film. `root` holds a 2 x 2 m wall at z 1 (x -1..1,
## y 2..4) and a crate (see [method _check_xxi_fixtures]).
func _check_xxi_fixture_dressing(h: TestHarness, root: Node3D) -> void:
	h.check("xxi.warm.parts", XxiLighting.OFF_PARTS.has("warmup") and XxiLighting.WARM_FRAMES > 0
		and XxiLighting.WARM_VARIANTS.has(MeshBuilder.VARIANT_MASKED_DOUBLE) and XxiLighting.FIRE_WARM_ENERGY < 0.01)
	# Sprint 31: the warm-up's board -- one speck per distinct material and scene
	# variant, four faint lights -- and its drop when the look goes off.
	var warm: XxiLighting = XxiLighting.new()
	warm._warm_scenery = root
	var board: Node3D = warm._warm_build()
	var specks: int = board.get_child_count() - 4
	h.check("xxi.warm.board", specks >= XxiLighting.WARM_VARIANTS.size()
		and specks <= XxiLighting.WARM_VARIANTS.size() + 3
		and board.position.is_equal_approx(Vector3(0, 0, -XxiLighting.WARM_AHEAD)), str(specks))
	# The board is shown under one set of local lights at a time: none, then the unshadowed omni and the shadowed spot.
	var shown: Array[int] = []
	for kinds: int in [0, 9]:
		XxiLighting._warm_lights(board, kinds)
		var on: int = 0
		for node: Node in board.get_children():
			if node is Light3D and (node as Light3D).visible:
				on += 1
		shown.append(on)
	h.check("xxi.warm.light_sets", shown == ([0, 2] as Array[int]) and XxiLighting.WARM_LIGHT_SETS.has(0), str(shown))
	warm._warm_board = board
	warm._warm_cover = XxiLighting.sweep_cover()
	warm.add_child(warm._warm_cover)
	warm.set_active(false)
	h.check("xxi.warm.dropped", warm._warm_board == null and warm._warm_scenery == null)
	h.check("xxi.warm.cover_dropped", warm._warm_cover == null)
	warm.cover_caption("Please wait", null)
	var captioned: CanvasLayer = warm._captioned_cover()
	var words: Label = captioned.get_node_or_null("Caption") as Label
	h.check("xxi.warm.cover_caption", words != null and words.text == "Please wait")
	captioned.free()
	# The loading bar: one speck a frame, the far plane pulled in meanwhile and given back at the end or on a drop.
	for finish: bool in [true, false]:
		var bar: XxiLighting = XxiLighting.new()
		bar._warm_scenery = root
		var eye: Camera3D = Camera3D.new()
		eye.far = 500.0
		bar._camera = eye
		bar._warm_board = bar._warm_build()
		bar._warm_cover = XxiLighting.sweep_cover()
		bar.add_child(bar._warm_cover)
		bar._warm_split()
		var pulled: bool = is_equal_approx(eye.far, XxiLighting.WARM_FAR)
		var frames: int = 0
		while bar._warm_speck >= 0 and frames < (200 if finish else 2):
			bar._warm_reveal()
			frames += 1
		if finish:
			h.check("xxi.warm.bar_steps", pulled and is_equal_approx(eye.far, 500.0)
				and bar._load_done == bar._load_steps - XxiLighting.WARM_LIGHT_SETS.size(),
				"%d/%d" % [bar._load_done, bar._load_steps])
		bar._warm_board.free()
		bar._warm_board = null
		if not finish:
			bar._warm_board = bar._warm_build()
			bar.set_active(false)
			h.check("xxi.warm.bar_dropped", pulled and is_equal_approx(eye.far, 500.0), str(eye.far))
		eye.free()
		bar.free()
	if is_instance_valid(board):
		board.free()
	warm.free()
	# Sprint 34: the effects' materials ride the board too -- one speck each, a material handed twice once.
	var extra: XxiLighting = XxiLighting.new()
	extra._warm_scenery = root
	var plain: StandardMaterial3D = StandardMaterial3D.new()
	var halo: ShaderMaterial = ShaderMaterial.new()
	halo.shader = load(MeshBuilder.SHADER_DIR + MeshBuilder.VARIANT_ADD + MeshBuilder.SHADER_SUFFIX)
	var own_shader: Shader = Shader.new()
	own_shader.code = "shader_type spatial;
void fragment() { ALBEDO = vec3(1.0); }
"
	var own: ShaderMaterial = ShaderMaterial.new()
	own.shader = own_shader
	extra.warm_extra([plain, halo, plain, own] as Array[Material])
	var extra_board: Node3D = extra._warm_build()
	# The add variant's shader is on the board already (the scene variants): the halo adds nothing; the plain material
	# and a shader of its own a speck each.
	h.equal("xxi.warm.extra_specks", extra_board.get_child_count() - 4, specks + 2)
	extra_board.free()
	extra.free()
	h.check("xxi.spill.off_parts", XxiLighting.OFF_PARTS.has("spill") and XxiLighting.OFF_PARTS.has("grime"))
	h.check("xxi.spill.table_row", XxiLighting.SPILL_EDGE_ROW < XxiLighting.TABLE_ROWS
		and XxiLighting.SPILL_EDGE_ROW != XxiLighting.SPILL_ROW and XxiLighting.SPILL_ROW < XxiLighting.TABLE_ROWS
		and XxiLighting.SPILL_ROW != XxiLighting.WASH_ROW)
	var strong: Vector4 = XxiFixtures.spill("bulkhead", 5.6, Vector3(0, 0, -1), 0.15)
	var weak: Vector4 = XxiFixtures.spill("bulkhead", 2.6, Vector3(1, 0, 0), -0.05)
	var ref: float = XxiFixtures.WALL_SPILL_GAIN * XxiFixtures.STRENGTH_REF
	h.check("xxi.spill.gain_bounded", is_equal_approx(strong.y * 5.6, ref * XxiFixtures.WALL_SPILL_HIGH)
		and is_equal_approx(weak.y * 2.6, ref * XxiFixtures.WALL_SPILL_LOW), "%s %s" % [strong, weak])
	h.check("xxi.spill.heading_and_mount", is_equal_approx(absf(strong.x), PI)
		and is_equal_approx(weak.x, PI / 2.0) and is_equal_approx(strong.w, 0.15)
		and is_equal_approx(weak.w, -0.05))
	h.check("xxi.spill.strip_is_a_line", XxiFixtures.spill("strip", 2.6, Vector3(0, 0, 1), 0.2).z > 0.0
		and is_zero_approx(strong.z))
	h.check("xxi.spill.none_for_tripod", XxiFixtures.spill("tripod", 4.0, Vector3(0, 0, 1), 0.0) == Vector4.ZERO
		and XxiFixtures.spill("bulkhead", 0.0, Vector3(0, 0, 1), 0.0) == Vector4.ZERO)
	# A wall square to the lamp keeps its `out`; an oblique one (the _C_141 left
	# wall: 72 degrees off) turns the model to it, whichever way its face winds.
	h.check("xxi.turn.square_kept", XxiFixtures.wall_facing(Vector3(0, 0, 1), Vector3(0, 0, -1)) == Vector3.ZERO
		and XxiFixtures.wall_facing(Vector3(0.2, 0, 0.98), Vector3(0, 0, 1)) == Vector3.ZERO)
	var oblique: Vector3 = Vector3(0.311, 0, 0.950).normalized()
	h.check("xxi.turn.oblique", XxiFixtures.wall_facing(oblique, Vector3(1, 0, 0)).is_equal_approx(oblique)
		and XxiFixtures.wall_facing(-oblique, Vector3(1, 0, 0)).is_equal_approx(oblique))
	h.check("xxi.turn.floor_face_ignored", XxiFixtures.wall_facing(Vector3(0.3, 0.95, 0), Vector3(1, 0, 0))
		== Vector3.ZERO)
	h.check("xxi.turn.jamb_ignored", XxiFixtures.wall_facing(Vector3(0.05, 0, 1.0).normalized(),
		Vector3(1, 0, 0)) == Vector3.ZERO)
	var wall: Dictionary = XxiFixtures.wall_behind(root, Vector3(0.1, 3.1, 0.8), Vector3(0, 0, -1), 0.6, {})
	var normal: Vector3 = wall["normal"]
	h.check("xxi.turn.face_normal", is_equal_approx(DictRead.as_float(wall["distance"]), 0.2)
		and is_equal_approx(absf(normal.z), 1.0), str(wall))
	# The grime's wall: one plane 0.1 m behind the lens, flat to the wall's edge
	# (x 0.98 from a lens at x 0.02: the half-width stops at 0.95), running down
	# to its foot (1.45 m under a lens at y 3.45: the run stops at 1.4).
	var found: Vector3 = XxiFixtures.wall_run(root, Vector3(0.02, 3.45, 0.9), Vector3(0, 0, -1), 1.5, 2.0, {})
	h.check("xxi.grime.run", is_equal_approx(found.x, 1.4) and is_equal_approx(found.y, 0.1)
		and is_equal_approx(found.z, 0.95), str(found))
	# A crate standing in front of the wall's foot ends the run above it.
	var crate: MeshInstance3D = MeshInstance3D.new()
	var block: BoxMesh = BoxMesh.new()
	block.size = Vector3(0.6, 0.6, 0.25)
	crate.mesh = block
	crate.position = Vector3(0, 2.3, 0.875)
	root.add_child(crate)
	h.check("xxi.grime.crate_ends_run", is_equal_approx(XxiFixtures.wall_run(root, Vector3(0.02, 3.45, 0.9),
		Vector3(0, 0, -1), 0.2, 2.0, {}).x, 0.8), str(XxiFixtures.wall_run(root, Vector3(0.02, 3.45, 0.9),
		Vector3(0, 0, -1), 0.2, 2.0, {})))
	crate.free()
	h.check("xxi.grime.longest", is_equal_approx(XxiFixtures.wall_run(root, Vector3(0.02, 3.45, 0.9),
		Vector3(0, 0, -1), 0.2, 0.6, {}).x, 0.6))
	h.check("xxi.grime.no_wall", XxiFixtures.wall_run(root, Vector3(5, 3, 0.9), Vector3(0, 0, -1), 0.2, 1.0,
		{}).y == INF)
	var frame: Transform3D = Transform3D(XxiFixtures.facing(Vector3(0, 0, -1)), Vector3(0, 3.45, 1.0))
	var film: MeshInstance3D = XxiFixtures.grime(frame, 0.4, 1.0, 3.0)
	var quad: QuadMesh = film.mesh as QuadMesh
	h.check("xxi.grime.film", quad != null and quad.size.is_equal_approx(Vector2(0.4, 1.0 + XxiFixtures.GRIME_ABOVE))
		and film.transform.origin.is_equal_approx(Vector3(0, 3.45 + XxiFixtures.GRIME_ABOVE
			- (1.0 + XxiFixtures.GRIME_ABOVE) * 0.5, 1.0 - XxiFixtures.GRIME_LIFT))
		and film.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, str(film.transform))
	film.free()
	# Sprint 31: the drips run from the model's fixings, handed to the shader.
	h.check("xxi.grime.fixings", XxiFixtures.fixings("bulkhead").size() == 2
		and XxiFixtures.fixings("strip").size() == 3 and XxiFixtures.fixings("tripod").is_empty())
	film = XxiFixtures.grime(frame, 0.4, 1.0, 3.0, XxiFixtures.fixings("bulkhead"))
	var stain: ShaderMaterial = film.material_override as ShaderMaterial
	var corners: Vector4 = stain.get_shader_parameter(&"fixings_a") if stain != null else Vector4.ZERO
	h.check("xxi.grime.fixings_set", stain != null
		and DictRead.as_int(stain.get_shader_parameter(&"fixing_count")) == 2
		and corners.is_equal_approx(Vector4(-0.115, -0.165, 0.115, -0.165)), str(corners))
	h.check("xxi.grime.material", stain != null and stain.shader != null
		and stain.shader.resource_path == XxiFixtures.GRIME_SHADER
		and stain.render_priority == Material.RENDER_PRIORITY_MIN and film.layers == XxiFixtures.LAYER)
	film.free()


## Audit phase 3b: the maps of a set are read through a [XxiMaterials.MapShare]: one file's content once (a copy under another
## name shares the texture), a different content on its own, the policy's maps block-compressed with the normal map's tilt taken
## before, the others (height, a grey map) as read, a missing map still reported, and the readers without a share unchanged.
func _check_xxi_map_share(h: TestHarness) -> void:
	var dir: String = "user://test_mesh_xxi_share"
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var flat: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	flat.fill(Color8(140, 128, 255))
	var _a: Error = flat.save_png(dir + "/n.png")
	var _b: Error = flat.save_png(dir + "/n_copy.png")
	var other: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	other.fill(Color8(10, 20, 30))
	var _c: Error = other.save_png(dir + "/o.png")
	var height: Image = Image.create_empty(8, 8, false, Image.FORMAT_L8)
	height.fill(Color8(90, 90, 90))
	var _d: Error = height.save_png(dir + "/h.png")
	var share: XxiMaterials.MapShare = XxiMaterials.MapShare.new()
	var one: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"normal": "n.png"}}}}, dir, [], PackedStringArray(), share)
	var again: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"normal": "n_copy.png"}}}}, dir, [], PackedStringArray(), share)
	var tex_one: Texture2D = _map_of(one)
	h.check("xxi.share.same_content_one_texture", tex_one != null and tex_one == (_map_of(again))
		and share.loads == 1 and share.hits == 1,
		"%d loads, %d hits" % [share.loads, share.hits])
	var third: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"normal": "o.png"}}}}, dir, [], PackedStringArray(), share)
	h.check("xxi.share.other_content_own_texture", (_map_of(third)) != tex_one and share.loads == 2)
	h.equal("xxi.share.compressed_per_policy", share.compressed, 2)
	var tilt: Vector2 = one.get("xxi_page_normal_bias", Vector2(9, 9))
	h.check("xxi.share.tilt_before_compress", tilt.is_equal_approx(Vector2(140.0 / 255.0 - 0.5, 128.0 / 255.0 - 0.5)), str(tilt))
	var plain: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"normal": "n.png"}}}}, dir)
	var plain_tilt: Vector2 = plain.get("xxi_page_normal_bias", Vector2(9, 9))
	h.check("xxi.share.no_share_unchanged", plain.has("xxi_page_normal") and plain_tilt.is_equal_approx(tilt)
		and (_map_of(plain)) != tex_one)
	var grey_share: XxiMaterials.MapShare = XxiMaterials.MapShare.new()
	var raised: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"height": "h.png"}}}}, dir, [],
		PackedStringArray(), grey_share)
	h.check("xxi.share.height_kept_as_read", raised.has("xxi_page_height") and grey_share.compressed == 0)
	var missing: Array[String] = []
	var gone: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"normal": "gone.png"}}}}, dir, missing,
		PackedStringArray(), share)
	h.check("xxi.share.missing_reported", not gone.has("xxi_page_normal") and missing == ["gone.png"], str(missing))
	h.equal("xxi.share.policy", [XxiMaterials.compress_for("xxi_page_albedo", share), XxiMaterials.compress_for("xxi_page_normal", share),
		XxiMaterials.compress_for("xxi_page_height", share), XxiMaterials.compress_for("xxi_page_surface", share),
		XxiMaterials.compress_for("xxi_page_normal", null)],
		[Image.COMPRESS_SOURCE_SRGB, Image.COMPRESS_SOURCE_GENERIC, -1, -1, -1])
	h.check("xxi.share.map_texture_refuses_missing", XxiMaterials.map_texture(dir, "gone.png", -1, false, share) == null
		and XxiMaterials.map_texture(dir, "gone.png", -1, false, null) == null)
	# audit R1: the same bytes under a different treatment (compression source, the mean colour) are different entries, the same
	# treatment again is the one entry; the format of the held picture really changes when it is compressed
	var treat: XxiMaterials.MapShare = XxiMaterials.MapShare.new()
	var as_read: XxiMaterials.MapEntry = XxiMaterials.map_texture(dir, "n.png", -1, false, treat)
	var as_srgb: XxiMaterials.MapEntry = XxiMaterials.map_texture(dir, "n.png", Image.COMPRESS_SOURCE_SRGB, false, treat)
	var as_gen: XxiMaterials.MapEntry = XxiMaterials.map_texture(dir, "n.png", Image.COMPRESS_SOURCE_GENERIC, false, treat)
	var as_gen_mean: XxiMaterials.MapEntry = XxiMaterials.map_texture(dir, "n.png", Image.COMPRESS_SOURCE_GENERIC, true, treat)
	var as_read_again: XxiMaterials.MapEntry = XxiMaterials.map_texture(dir, "n.png", -1, false, treat)
	h.check("xxi.share.treatment_in_key", as_read != null and as_srgb != null and as_gen != null and as_gen_mean != null
		and as_read != as_srgb and as_srgb != as_gen and as_gen != as_gen_mean and as_read_again == as_read
		and treat.loads == 4 and treat.hits == 1, "%d loads, %d hits" % [treat.loads, treat.hits])
	var fmt_read: int = as_read.texture.get_image().get_format() if as_read != null else -1
	var fmt_gen: int = as_gen.texture.get_image().get_format() if as_gen != null else -1
	h.check("xxi.share.compressed_format_changed", as_read != null and as_gen != null and not as_read.compressed and as_gen.compressed
		and fmt_read == Image.FORMAT_RGB8 and fmt_gen != Image.FORMAT_RGB8 and as_gen.format == Image.FORMAT_RGB8,
		"%d vs %d" % [fmt_read, fmt_gen])
	# a shared RGB entry is refused for a four-channel pack and kept for a three-channel one
	h.equal("xxi.share.pack_format_refusals", [XxiMaterials.pack_format_problem("surface", Image.FORMAT_RGB8).is_empty(),
		XxiMaterials.pack_format_problem("surface", Image.FORMAT_RGBA8).is_empty(),
		XxiMaterials.pack_format_problem("grime", Image.FORMAT_RGB8).is_empty(),
		XxiMaterials.pack_format_problem("water", Image.FORMAT_L8).is_empty(),
		XxiMaterials.pack_format_problem("height", Image.FORMAT_L8).is_empty()], [false, true, true, false, true])
	var bad_pack: Dictionary = XxiMaterials.uniforms_for({"layers": {"page": {"files": {"surface": "n.png"}}}}, dir, [],
		PackedStringArray(), share)
	h.check("xxi.share.rgb_pack_refused", not bad_pack.has("xxi_page_surface"), str(bad_pack.keys()))
	for leaf: String in ["n.png", "n_copy.png", "o.png", "h.png"]:
		var _gone: Error = DirAccess.remove_absolute(dir + "/" + leaf)
	var _removed: Error = DirAccess.remove_absolute(dir)


## The `xxi_page_normal` texture of an uniform set, or null.
func _map_of(uniforms: Dictionary) -> Texture2D:
	var held: Variant = uniforms.get("xxi_page_normal")
	if held is Texture2D:
		var texture: Texture2D = held
		return texture
	return null
