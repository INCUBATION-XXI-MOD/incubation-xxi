extends TestSuite

## Oracle boundary: specification-only. Sprint 146's turn-on of the block-out hall look ([XxiScenery], `--xxi-scenery=DIR`) is the
## remake's own presentation; what is checked is the contract that lets it ride dark and put the 1997 scene back exactly:
## * **The flags.** `--xxi-scenery=` is taken only with `--hd`, only from a pack whose `scenery.json` is an `xxi.scenery/1` object
##   with a `missions` object, and not with `--xxi-off=scenery`; `scenery` is one of [constant XxiLighting.OFF_PARTS].
## * **The refusals.** A mission the pack does not list gives no layer (silently); a folder that escapes the pack, a spec that is
##   not JSON, a file the spec names that is missing, a shader or `tex:` path outside the mission's folder give no layer and a
##   warning, never a half-built hall.
## * **The build.** The first switch on extrudes the shapes (counts of shapes, meshes, vertices, lights, hidden scenery nodes and
##   old lamps put out), names the nodes as the harness did, and puts the look on (ambient, exposure, fog, the sun, hidden nodes).
## * **The switch.** Off puts back every property it changed exactly (even with a hidden node freed meanwhile) and hides the
##   meshes, the rain and the mirror; on again re-applies without building twice; a second `true` changes nothing.
## * **The frame.** The mirror camera follows the game camera under the deck; the shown units' places inside the deck's rectangle
##   reach the deck shader (at most [constant XxiScenery.MAX_UNITS]); a scene hidden behind a menu does neither.
## * **No reach into the game.** Nothing here touches a world, a save or the hash: the layer reads a camera, a Callable's points,
##   and the nodes under the scene root it is given.
##
## The pack is a synthetic one written under `user://` at test time and removed at the end.

const XxiScenery = preload("res://game/xxi_scenery.gd")

const MISSION: String = "_T_1"
## Sprint 156 (`restyle`): the three synthetic missions (replace mode, overlay mode, no restyle key at all).
const RS_MISSION: String = "_T_RS"
const RS_OVERLAY: String = "_T_RSO"
const RS_NONE: String = "_T_RSN"
## `masked_mat` with its own params (mat and masked_mat set `page` and `form_weight` differently).
const RS_MASKED: String = "_T_RSM"
## Sprint 169 (restyle `only` / `skip` / `band`): only the RSA nodes; only RS* but not RSA (and a bad skip entry); the height
## bands on the band stage ([method _bd_stage]).
const RS_ONLY: String = "_T_RSY"
const RS_SKIP: String = "_T_RSK"
const RS_BAND: String = "_T_RSBD"
## ... `only` naming no prefix (nothing restyled), unreadable bands (their nodes keep their own), the bands with `frost`.
const RS_BAD_ONLY: String = "_T_RSBO"
const RS_BAD_BAND: String = "_T_RSBB"
const RS_BAND_FROST: String = "_T_RSBF"
## Sprint 174 (Z11, restyle `rect`): one synthetic mission per rect value ([constant RR_RECTS]), named RR_PREFIX + tag.
const RR_PREFIX: String = "_T_RR_"
## ... and the masked-only restyle: only `masked_mat`; only `mat`; neither material named.
const RM_MASKED_ONLY: String = "_T_RMO"
const RM_BASE_ONLY: String = "_T_RMB"
const RM_NONE: String = "_T_RMN"
## sweep3: the `beams` key and a material `priority`.
const BM_MISSION: String = "_T_BM"
## Sprint 156 (env `env_set`): the synthetic mission whose env sets properties by name.
const ES_MISSION: String = "_T_ES"
## Sprint 156 r7 (`frost`, `ao_edge`): the world-normal frost with a param and a skip prefix; the occlusion pass's edge variant.
const FR_MISSION: String = "_T_FR"
const AE_MISSION: String = "_T_AE"
## ... `no_pass` and `xxi_frost_lip` (one copy per mesh top).
const FRL_MISSION: String = "_T_FRL"
## Sprint 156 r9 (`meshes`): a .glb with a standard material (`GL`), one with a shader material, casts off and layers 6 (`GL2`),
## the same shapes without the key (`GLN`), an entry with an unknown material (`GLU`), and the three refused file names.
const GL_MISSION: String = "_T_GL"
const GL2_MISSION: String = "_T_GL2"
const GLN_MISSION: String = "_T_GLN"
const GLU_MISSION: String = "_T_GLU"
const GL_OBJ: String = "_T_GLO"
const GL_GLTF: String = "_T_GLG"
const GL_GONE: String = "_T_GLM"
## ... entries skipped with a warning (`GLX`: not objects, no material, a file that is no glTF, a file without a mesh)
## and a .glb outside the mission's folder (`GLE`, refused).
const GLX_MISSION: String = "_T_GLX"
const GLE_MISSION: String = "_T_GLE"
## Sprint 263: `instances` on one entry (`GLI`: valid, malformed and out-of-range items), an entry whose list holds nothing usable
## (`GLI0`), the same file named by two entries (`GLD`), and the lights' `flicker` and `shaft` type (`LF`).
const GLI_MISSION: String = "_T_GLI"
const GLI0_MISSION: String = "_T_GLI0"
const GLD_MISSION: String = "_T_GLD"
const LF_MISSION: String = "_T_LF"
## Sprint 266 (`wet`): lamps listed, a spec light marked `"wet": true`, one lamp under its floor, one that flickers (`WT`); the
## same spec without the key (`WTN`).
const WT_MISSION: String = "_T_WT"
const WTN_MISSION: String = "_T_WTN"
## Sprint 280: `wet` with `on: false` (`WTO`), 20 lamps (`WTC`, the cap), a shimmer (`WTS`) and a still one (`WTQ`), numbers given as
## text (`WTB`); the lights' text numbers and a `pool` that is not an object (`LB`); a light file for `--xxi-off=lights`.
const WTO_MISSION: String = "_T_WTO"
const WTC_MISSION: String = "_T_WTC"
const WTS_MISSION: String = "_T_WTS"
const WTQ_MISSION: String = "_T_WTQ"
const WTB_MISSION: String = "_T_WTB"
const LB_MISSION: String = "_T_LB"
const OFFL_MISSION: String = "_T_OFFL"
## The test .glb: a box at (1, 0, 0) and a box at (0, 0, 3) under a parent at (0, 2, 0) scaled by 2, so the composed
## place of the second is (0, 2, 6) with a scale of 2.
const GL_PLACE_A: Vector3 = Vector3(1.0, 0.0, 0.0)
const GL_PLACE_B: Vector3 = Vector3(0.0, 2.0, 6.0)
## The look's own shader: the uniforms the layer sets by name (`untextured`, `box_min`, `box_max`), `page` and `form_weight`
## (shared by name with a panel's own material), and `frost` (the spec's `params` and `per` set it).
const RS_LOOK: String = "shader_type spatial;\nrender_mode unshaded;\nuniform float untextured = 0.0;\nuniform vec3 box_min;\nuniform vec3 box_max;\nuniform float page = 0.0;\nuniform float form_weight = 0.0;\nuniform float frost = 0.0;\nvoid fragment() { ALBEDO = vec3(frost + 0.0 * (untextured + page + form_weight + box_min.x + box_max.x)); }\n"
const SUB: String = "m1"
## One wall box: a ring [y, [[x, z] x4]] twice (floor and top), the side quads and both caps: 4 x 2 + 4 + 4 triangles.
const BOX_VERTS: int = 48
## A decal: one ring, a top cap only: 4 triangles.
const DECAL_VERTS: int = 12

## Z11: the restyle `rect` values. The first two are valid (a one-cell rect; extra entries after the first four are ignored),
## every other one must restyle nothing and say why. Reversed X by one cell makes a zero-width area, by two a negative one;
## 1e308 cells is an area that is not finite; a string is not a list.
const RR_RECTS: Dictionary = {
	"ok": [0, 0, 0, 0],
	"ok5": [0, 0, 0, 0, "ignored", 9],
	"short": [0, 0, 1],
	"text": [0, "0", 1, 1],
	"rev_x": [2, 0, 0, 0],
	"rev_y": [0, 2, 0, 0],
	"zero_w": [1, 0, 0, 0],
	"huge": [0, 0, 1e308, 1e308],
	"string": "0,0,1,1",
}
const RR_VALID: PackedStringArray = ["ok", "ok5"]

var _root: String = ""


## The scene a layer is given: environment, a shadowed sun and a body sun, two old lamps, a scenery with three props, a camera.
class Stage extends RefCounted:
	var scene_root: Node3D = null
	var scenery: Node3D = null
	var env: Environment = null
	var sun: DirectionalLight3D = null
	var body: DirectionalLight3D = null
	var cones: Array[SpotLight3D] = []
	var camera: Camera3D = null
	var near: Node3D = null
	var far: Node3D = null
	var lattice: Node3D = null
	var level: Node3D = null
	## W8: a 1997 sky panel (its material's form_weight set to 0, as MeshBuilder does for the sky pages) and a wall (unset)
	var sky: MeshInstance3D = null
	var plain: MeshInstance3D = null
	var points: PackedVector2Array = PackedVector2Array()

	func unit_points() -> PackedVector2Array:
		return points

	func release() -> void:
		if is_instance_valid(camera):
			camera.free()
		if is_instance_valid(scene_root):
			scene_root.free()


func run(h: TestHarness) -> void:
	h.begin("xxi_scenery", TestHarness.ORACLE_SPEC)
	_root = "user://xxi_scenery_t146_%d" % OS.get_process_id()
	_remove_tree(_root)
	_write_packs()
	_flags(h)
	_refusals(h)
	_switch(h)
	_restyle(h)
	_restyle_subset(h)
	_restyle_rect(h)
	_restyle_masked_only(h)
	_beams_and_priority(h)
	_unit_updates(h)
	_texture_sharing(h)
	_env_set(h)
	_frost(h)
	_frost_lip(h)
	_ao_edge(h)
	_meshes(h)
	_instancing(h)
	_light_flicker(h)
	_wet_floor(h)
	_wet_more(h)
	_flicker_sequences(h)
	_light_warnings(h)
	_lights_off(h)
	_remove_tree(_root)
	h.check("pack.removed_at_the_end", not DirAccess.dir_exists_absolute(_root), _root)


# --- the synthetic pack ---------------------------------------------------------------------------------------------

static func _text(path: String, text: String) -> void:
	var made: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if made != OK:
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	var _stored: bool = file.store_string(text)
	file.close()


static func _png(path: String) -> void:
	var made: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if made != OK:
		return
	var image: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.4, 0.5, 0.6, 1.0))
	var _saved: Error = image.save_png(path)


static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	for file: String in DirAccess.get_files_at(path):
		var _gone: Error = DirAccess.remove_absolute(path.path_join(file))
	var _removed: Error = DirAccess.remove_absolute(path)


static func _square(x0: float, z0: float, x1: float, z1: float) -> Array:
	return [[x0, z0], [x1, z0], [x1, z1], [x0, z1]]


## The spec of a good mission: two wall boxes in two chunks, a mirrored floor decal, a bad shape, two lights, the whole env.
static func _good_spec() -> Dictionary:
	var box_a: Array = _square(1.0, 1.0, 3.0, 3.0)
	var box_b: Array = _square(11.0, 1.0, 13.0, 3.0)
	return {
		"chunk_m": 8.0,
		"materials": {
			"wall": {"albedo": [0.5, 0.5, 0.55], "rough": 0.8},
			"floor": {"shader": "floor.gdshader", "layers": 1024, "params": {
				"rect": [0.0, 0.0, 10.0, 10.0], "light_tex": "tex:tex.png", "gain": 1.5, "kpos": [1.0, 2.0, 3.0]}}},
		"shapes": [
			{"m": "wall", "rings": [[0.0, box_a], [2.0, box_a]]},
			{"m": "wall", "rings": [[0.0, box_b], [2.0, box_b]]},
			{"m": "floor", "mirror": true, "rings": [[0.01, _square(2.0, 2.0, 6.0, 6.0)]]},
			{"m": "nowhere", "rings": [[0.0, box_a], [1.0, box_a]]}],
		"lights": [
			{"type": "spot", "pos": [2.0, 5.0, 2.0], "dir": [0.0, -1.0, 0.0], "e": 10.0, "range": 8.0, "shadow": true},
			{"type": "omni", "pos": [6.0, 3.0, 6.0], "e": 2.0, "range": 6.0}],
		"env": {"ambient": [0.4, 0.5, 0.6], "ambient_e": 0.5, "exposure": 0.8, "fog_density": 0.01,
			"fog_color": [0.1, 0.2, 0.3], "sun_shadow_scale": 0.5, "sun_col": [0.5, 0.6, 0.9], "kill_old_lights": true,
			"sky_unfog": {"value": 0.5, "tint": [0.6, 0.7, 1.0], "cold": 0.4},
			"rain": {"alpha": 0.1, "shader": "rain.gdshader"}},
		"hide": {"rect": [0, 0, 5, 5]},
		"mirror": {"div": 2, "plane_y": 0.006, "cull": 2054, "env": {"glow": false, "bg": "clear"}, "mats": ["floor"],
			"every": 2, "static_every": 6},
		"units": {"mats": ["floor"]}}


static func _spec_with(file: String) -> Dictionary:
	var spec: Dictionary = _good_spec()
	spec["materials"] = {"floor": {"shader": file, "params": {}}}
	spec["shapes"] = [{"m": "floor", "rings": [[0.0, _square(0.0, 0.0, 1.0, 1.0)]]}]
	return spec


func _write_mission(pack: String, sub: String, spec: Dictionary) -> void:
	var dir: String = pack.path_join(sub)
	_text(dir.path_join("blockout.json"), JSON.stringify(spec))
	_text(dir.path_join("floor.gdshader"), "shader_type spatial;\nuniform vec4 rect;\nuniform vec4 unit_p[8];\nuniform float unit_n = 0.0;\nvoid fragment() { ALBEDO = vec3(0.3); }\n")
	_text(dir.path_join("rain.gdshader"), "shader_type canvas_item;\nuniform float alpha = 0.1;\nvoid fragment() { COLOR = vec4(0.0); }\n")
	_png(dir.path_join("tex.png"))


func _write_packs() -> void:
	var good: String = _root.path_join("good")
	var lists: Dictionary = {MISSION: SUB, "_T_NOFILE": "nofile", "_T_ESC": "../outside", "_T_ABS": "C:/elsewhere",
		"_T_JSON": "badjson", "_T_TEX": "textesc", "_T_SHADER": "shaderesc", "_T_GONE": "gonetex", "_T_NUM": 7,
		RS_MISSION: "rs", RS_OVERLAY: "rso", RS_NONE: "rsn", RS_MASKED: "rsm", ES_MISSION: "es",
		RM_MASKED_ONLY: "rmo", RM_BASE_ONLY: "rmb", RM_NONE: "rmn", BM_MISSION: "bm",
		RS_ONLY: "rsy", RS_SKIP: "rsk", RS_BAND: "rsbd", RS_BAD_ONLY: "rsbo", RS_BAD_BAND: "rsbb", RS_BAND_FROST: "rsbf",
		FR_MISSION: "fr", AE_MISSION: "ae", FRL_MISSION: "frl",
		GL_MISSION: "gl", GL2_MISSION: "gl2", GLN_MISSION: "gln", GLU_MISSION: "glu", GL_OBJ: "glo", GL_GLTF: "glg",
		GL_GONE: "glm", GLX_MISSION: "glx", GLE_MISSION: "gle",
		GLI_MISSION: "gli", GLI0_MISSION: "gli0", GLD_MISSION: "gld", LF_MISSION: "lf", WT_MISSION: "wt", WTN_MISSION: "wtn",
		WTO_MISSION: "wto", WTC_MISSION: "wtc", WTS_MISSION: "wts", WTQ_MISSION: "wtq", WTB_MISSION: "wtb", LB_MISSION: "lb"}
	for tag: String in RR_RECTS:
		lists[RR_PREFIX + tag] = "rr_" + tag
	_text(good.path_join("scenery.json"), JSON.stringify({"schema": "xxi.scenery/1", "missions": lists, "note": "synthetic"}))
	_write_mission(good, SUB, _good_spec())
	_text(good.path_join("nofile/readme.txt"), "no blockout.json here")
	_text(good.path_join("badjson/blockout.json"), "[1, 2")
	var tex_escape: Dictionary = _good_spec()
	var floor_mat: Dictionary = {"shader": "floor.gdshader", "params": {"light_tex": "tex:../" + SUB + "/tex.png"}}
	tex_escape["materials"] = {"wall": {"albedo": [0.5, 0.5, 0.5]}, "floor": floor_mat}
	_write_mission(good, "textesc", tex_escape)
	_write_mission(good, "shaderesc", _spec_with("../" + SUB + "/floor.gdshader"))
	var gone: Dictionary = _good_spec()
	gone["materials"] = {"wall": {"albedo": [0.5, 0.5, 0.5]}, "floor": {"shader": "floor.gdshader", "params": {"light_tex": "tex:gone.png"}}}
	_write_mission(good, "gonetex", gone)
	var rs_replace: Dictionary = {"mat": "look", "masked_mat": "look_masked", "per": {"RSB": {"frost": 0.9}}}
	var rs_overlay: Dictionary = {"mat": "look", "overlay": true, "grade": {"xxi_grade_value": 0.25}}
	for entry: Array in [["rs", rs_replace], ["rso", rs_overlay], ["rsn", {}]]:
		var sub: String = str(entry[0])
		_write_mission(good, sub, _rs_spec(DictRead.as_dict(entry[1])))
		_text(good.path_join(sub).path_join("look.gdshader"), RS_LOOK)
	var rs_masked: Dictionary = {"materials": {
		"look": {"shader": "look.gdshader", "params": {"frost": 0.5, "page": 11.0, "form_weight": 0.7}},
		"look_masked": {"shader": "look.gdshader", "params": {"frost": 0.25, "page": 99.0}}}, "shapes": [],
		"restyle": {"mat": "look", "masked_mat": "look_masked"}}
	_write_mission(good, "rsm", rs_masked)
	_text(good.path_join("rsm").path_join("look.gdshader"), RS_LOOK)
	# Z11: a restyle that names only one of its two materials, or neither.
	for entry: Array in [["rmo", {"masked_mat": "look_masked"}], ["rmb", {"mat": "look"}], ["rmn", {"only": ["RSA"]}]]:
		var sub: String = str(entry[0])
		_write_mission(good, sub, _rs_spec(DictRead.as_dict(entry[1])))
		_text(good.path_join(sub).path_join("look.gdshader"), RS_LOOK)
	var beam_spec: Dictionary = _rs_spec({})
	beam_spec["materials"] = {"look": {"shader": "look.gdshader", "params": {}, "priority": 3}}
	beam_spec["beams"] = {"mat": "look", "only": ["RSA"]}
	_write_mission(good, "bm", beam_spec)
	_text(good.path_join("bm").path_join("look.gdshader"), RS_LOOK)
	for tag: String in RR_RECTS:
		var sub: String = "rr_" + tag
		_write_mission(good, sub, _rs_spec({"mat": "look", "masked_mat": "look_masked", "rect": RR_RECTS[tag]}))
		_text(good.path_join(sub).path_join("look.gdshader"), RS_LOOK)
	var rs_band: Dictionary = {"mat": "look", "only": ["LV"], "band": {"LVA": [-100.0, -2.0],
		"LVM": {"y": [-100.0, -2.0], "by": "mid"}, "LVS": {"y": [-100.0, -2.0]}, "LVW": [0.0, 8.0], "LVX": [1.0],
		"LVQ": [-100.0, 100.0]}}
	var rs_bad_band: Dictionary = {"mat": "look", "only": ["LV"], "band": {"LVA": {"y": [-2.0, -100.0]},
		"LVM": {"y": [-100.0, -2.0], "by": "top"}, "LVS": "x", "LVW": [0.0, "8"], "NOPE": [0.0, 1.0]}}
	var rs_band_frost: Dictionary = _rs_spec(rs_band)
	rs_band_frost["frost"] = {"params": {"xxi_frost_floor": 0.5}}
	for entry: Array in [["rsy", {"mat": "look", "masked_mat": "look_masked", "only": ["RSA"]}],
			["rsk", {"mat": "look", "masked_mat": "look_masked", "only": ["RS"], "skip": ["RSA", 5]}], ["rsbd", rs_band],
			["rsbo", {"mat": "look", "only": [5]}], ["rsbb", rs_bad_band]]:
		var sub: String = str(entry[0])
		_write_mission(good, sub, _rs_spec(DictRead.as_dict(entry[1])))
		_text(good.path_join(sub).path_join("look.gdshader"), RS_LOOK)
	_write_mission(good, "rsbf", rs_band_frost)
	_text(good.path_join("rsbf").path_join("look.gdshader"), RS_LOOK)
	var env_set: Dictionary = {"glow_enabled": true, "glow_blend_mode": 3, "fog_height_density": 0.05,
		"fog_light_color": [0.1, 0.4, 0.7], "no_such_prop": 1.0, "sky_rotation": [1.0, 2.0, 3.0]}
	_write_mission(good, "es", {"materials": {}, "shapes": [], "env": {"fog_density": 0.01, "env_set": env_set}})
	_write_mission(good, "fr", {"materials": {}, "shapes": [],
		"frost": {"params": {"xxi_frost_floor": 0.5}, "skip": ["RSB"]}})
	_write_mission(good, "frl", {"materials": {}, "shapes": [],
		"frost": {"params": {"xxi_frost_lip": [0.3, 0.0]}, "no_pass": true}})
	_write_mission(good, "ae", {"materials": {}, "shapes": [], "ao_edge": {"params": {"radius": 0.75}}})
	_write_mission(good, "gl", _gl_spec([{"file": "a.glb", "m": "wall"}], false))
	_write_mission(good, "gl2", _gl_spec([{"file": "a.glb", "m": "floor", "casts": false, "layers": 6}], true))
	_write_mission(good, "gln", _gl_spec([], false))
	_write_mission(good, "glu", _gl_spec([{"file": "a.glb", "m": "nowhere"}], false))
	_write_mission(good, "glo", _gl_spec([{"file": "a.obj", "m": "wall"}], false))
	_write_mission(good, "glg", _gl_spec([{"file": "a.gltf", "m": "wall"}], false))
	_write_mission(good, "glm", _gl_spec([{"file": "gone.glb", "m": "wall"}], false))
	_write_mission(good, "glx", _gl_spec([1, "x", {"file": "a.glb"}, {"file": "bad.glb", "m": "wall"},
		{"file": "empty.glb", "m": "wall"}, {"file": "stub.glb", "m": "wall"}, {"file": "stub.glb", "m": "wall"},
		{"file": "bad.glb", "m": "wall"}], false))
	_write_mission(good, "gle", _gl_spec([{"file": "../gl/a.glb", "m": "wall"}], false))
	_write_mission(good, "gli", _gl_spec([{"file": "a.glb", "m": "wall", "instances": [[0, 0, 0], [10, 0, 0, 90.0], [0, 5, 0, 0, 2.0],
		[1, 2], "x", [0, 0, 0, 0, -1.0], [1, 2, 3, 4, 5, 6], [1.0e9, 0, 0]]}], false))
	_write_mission(good, "gli0", _gl_spec([{"file": "a.glb", "m": "wall", "instances": []},
		{"file": "a.glb", "m": "wall", "instances": 5}], false))
	_write_mission(good, "gld", _gl_spec([{"file": "a.glb", "m": "wall"}, {"file": "a.glb", "m": "wall", "casts": false}], false))
	var lf_spec: Dictionary = _gl_spec([], false)
	lf_spec["lights"] = [
		{"type": "omni", "pos": [1, 2, 3], "e": 4.0, "range": 6.0, "flicker": {"amp": 0.5, "rate": 8, "seed": 3}},
		{"type": "shaft", "pos": [2, 6, 2], "dir": [0, -1, 0], "col": [1.0, 0.8, 0.5], "e": 9.0, "range": 12.0, "angle": 25.0,
			"soft": 1.0, "pool": {"floor": 0.0, "e": 3.0, "lift": 0.5}, "flicker": {"amp": 0.2, "rate": 4, "seed": 9}},
		{"type": "shaft", "pos": [2, 6, 2], "dir": [0, 1, 0], "e": 2.0},
		{"type": "spot", "pos": [0, 4, 0], "dir": [0, -1, 0], "e": 5.0, "flicker": {"amp": 2.0, "rate": 4}},
		{"type": "omni", "pos": [5, 1, 5], "e": 1.0}]
	_write_mission(good, "lf", lf_spec)
	var wt_spec: Dictionary = _gl_spec([], false)
	wt_spec["lights"] = [{"type": "omni", "pos": [4, 2.5, 6], "e": 1.0, "col": [0.2, 0.8, 1.0], "wet": true},
		{"type": "omni", "pos": [9, 2, 9], "e": 1.0}]
	_write_mission(good, "wtn", wt_spec.duplicate(true))
	wt_spec["wet"] = {"gain": 1.2, "reach": 4.0, "ay": 0.7, "floor": 0.5, "lamps": [
		{"pos": [1, 3, 2], "col": [1.0, 0.6, 0.3]},
		{"pos": [3, 0.4, 3]},
		{"pos": [5, 3, 5], "gain": 0.8, "flicker": {"amp": 0.5, "rate": 6, "seed": 2}},
		"x", {"col": [1, 1, 1]}]}
	_write_mission(good, "wt", wt_spec)
	# Sprint 280: the other `wet` cases. `wto`: switched off in the pack (lamps and a marked light given all the same); `wtc`: 20 lamps
	# for a cap of 16; `wts` / `wtq`: with and without `shimmer`, no flicker; `wtb`: numbers given as text, pack-wide and per lamp
	var wet_lights: Array = [{"type": "omni", "pos": [4, 2.5, 6], "e": 1.0, "wet": true}]
	var wto_spec: Dictionary = _gl_spec([], false)
	wto_spec["lights"] = wet_lights.duplicate(true)
	wto_spec["wet"] = {"on": false, "lamps": [{"pos": [1, 3, 2]}]}
	_write_mission(good, "wto", wto_spec)
	var wtc_spec: Dictionary = _gl_spec([], false)
	var many: Array = []
	for k: int in 20:
		many.append({"pos": [float(k), 3.0, float(k)]})
	wtc_spec["wet"] = {"lamps": many}
	_write_mission(good, "wtc", wtc_spec)
	var wts_spec: Dictionary = _gl_spec([], false)
	wts_spec["wet"] = {"shimmer": 2.0, "lamps": [{"pos": [1, 3, 2]}, {"pos": [3, 3, 3]}]}
	_write_mission(good, "wts", wts_spec)
	var wtq_spec: Dictionary = _gl_spec([], false)
	wtq_spec["wet"] = {"lamps": [{"pos": [1, 3, 2]}]}
	_write_mission(good, "wtq", wtq_spec)
	var wtb_spec: Dictionary = _gl_spec([], false)
	wtb_spec["wet"] = {"gain": "loud", "reach": 4.0, "shimmer": "fast", "lamps": [{"pos": [1, 3, 2], "ay": "long", "floor": "low"},
		{"pos": [3, 3, 3], "gain": 0.5}]}
	_write_mission(good, "wtb", wtb_spec)
	var lb_spec: Dictionary = _gl_spec([], false)
	lb_spec["lights"] = [{"type": "shaft", "pos": [2, 6, 2], "dir": [0, -1, 0], "soft": "very", "range": "far", "pool": 5},
		{"type": "shaft", "pos": [4, 6, 4], "dir": [0, -1, 0], "pool": {"e": "bright", "lift": 0.3}},
		{"type": "shaft", "pos": [6, 6, 6], "dir": [0, -1, 0], "soft": 0.5, "pool": {"e": 2.0}}]
	_write_mission(good, "lb", lb_spec)
	for sub: String in ["gl", "gl2", "glu", "glx", "gli", "gli0", "gld"]:
		_write_glb(good.path_join(sub).path_join("a.glb"))
	_text(good.path_join("glx/bad.glb"), "not a glTF binary")
	_write_empty_glb(good.path_join("glx/empty.glb"))
	_write_stub_glb(good.path_join("glx/stub.glb"))
	# the refused names exist, so it is the name that is refused, not the missing file
	_text(good.path_join("glo/a.obj"), "o box\n")
	_text(good.path_join("glg/a.gltf"), "{}")
	_text(_root.path_join("badschema/scenery.json"), JSON.stringify({"schema": "xxi.scenery/2", "missions": {MISSION: SUB}}))
	_text(_root.path_join("notobject/scenery.json"), "[1, 2, 3]")
	_text(_root.path_join("nomissions/scenery.json"), JSON.stringify({"schema": "xxi.scenery/1"}))
	_text(_root.path_join("badjson/scenery.json"), "{\"schema\": ")


# --- 1 flags --------------------------------------------------------------------------------------------------------

func _flags(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var arg: PackedStringArray = PackedStringArray(["--xxi-scenery=" + good])
	h.equal("flags.taken_with_hd", XxiScenery.pack_from_args(arg, "C:/hd"), good, "a readable pack with --hd")
	h.equal("flags.no_argument", XxiScenery.pack_from_args(PackedStringArray(["--hd=x"]), "C:/hd"), "")
	h.equal("flags.empty_argument", XxiScenery.pack_from_args(PackedStringArray(["--xxi-scenery="]), "C:/hd"), "")
	h.equal("flags.no_hd_no_layer", XxiScenery.pack_from_args(arg, ""), "", "hd_dir empty: ignored")
	h.equal("flags.last_wins", XxiScenery.pack_from_args(
		PackedStringArray(["--xxi-scenery=" + _root.path_join("none"), "--xxi-scenery=" + good]), "C:/hd"), good)
	h.equal("flags.off_scenery", XxiScenery.pack_from_args(
		PackedStringArray(["--xxi-scenery=" + good, "--xxi-off=scenery"]), "C:/hd"), "", "--xxi-off=scenery leaves it out")
	h.equal("flags.off_among_others", XxiScenery.pack_from_args(
		PackedStringArray(["--xxi-scenery=" + good, "--xxi-off=ao,scenery,glow"]), "C:/hd"), "")
	h.equal("flags.other_off_parts_keep_it", XxiScenery.pack_from_args(
		PackedStringArray(["--xxi-scenery=" + good, "--xxi-off=ao,glow"]), "C:/hd"), good)
	for pack: String in ["none", "badschema", "notobject", "nomissions", "badjson"]:
		h.equal("flags.refused_" + pack, XxiScenery.pack_from_args(
			PackedStringArray(["--xxi-scenery=" + _root.path_join(pack)]), "C:/hd"), "", "no readable scenery.json of that kind")
	var parsed: Dictionary = XxiLighting.parse_off(PackedStringArray(["--xxi-off=scenery"]))
	h.equal("flags.lighting_knows_scenery", [DictRead.to_strings(parsed["unknown"]), DictRead.to_strings(parsed["off"])],
		[PackedStringArray(), PackedStringArray(["scenery"])], "--xxi-off=scenery names nothing unknown")
	h.check("flags.listed_in_off_parts", XxiLighting.OFF_PARTS.has("scenery") and XxiScenery.OFF_NAME == "scenery")


# --- 2 refusals -----------------------------------------------------------------------------------------------------

func _refusals(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var stage: Stage = _stage()
	var staged: int = stage.scene_root.get_child_count()
	h.check("refuse.mission_not_in_pack", _create(good, "_T_OTHER", stage) == null, "silently null")
	for mission: String in ["_T_NOFILE", "_T_ESC", "_T_ABS", "_T_JSON", "_T_TEX", "_T_SHADER", "_T_GONE", "_T_NUM"]:
		h.check("refuse." + mission, _create(good, mission, stage) == null,
			"a folder, spec or file that is not the pack's own gives no layer")
	h.equal("refuse.nothing_attached", stage.scene_root.get_child_count(), staged, "no refusal left a node under the scene root")
	h.check("refuse.pack_without_scenery_json", _create(_root.path_join("none"), MISSION, stage) == null)
	var made: XxiScenery = _create(good, MISSION, stage)
	if h.check("create.good", made != null, "the synthetic mission"):
		h.equal("create.under_the_scene_root", [made.get_parent() == stage.scene_root, made.active, made.get_child_count()],
			[true, false, 0], "attached, not drawn, nothing built until the first switch on")
		made.set_active(false)
		h.equal("create.off_never_builds", [made.get_child_count(), made.summary()["meshes"]], [0, 0],
			"preset 0: set_active(false) builds nothing")
	stage.release()
	h.check("create.freed_with_the_scene_root", not is_instance_valid(made), "the layer is a child of the scene root")


func _create(pack: String, mission: String, stage: Stage) -> XxiScenery:
	return XxiScenery.create(pack, mission, stage.scene_root, stage.scenery, stage.unit_points)


# --- 3 the build and the switch -------------------------------------------------------------------------------------

## A scene root with the nodes the look changes. Not in the tree: the suites run before the root enters it, and the layer
## builds and switches without one ([method XxiScenery.follow] takes the camera and its transform).
func _stage() -> Stage:
	var s: Stage = Stage.new()
	s.camera = Camera3D.new()
	s.camera.position = Vector3(5.0, 10.0, 5.0)
	s.scene_root = Node3D.new()
	var world: WorldEnvironment = WorldEnvironment.new()
	s.env = Environment.new()
	s.env.background_mode = Environment.BG_COLOR
	s.env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	s.env.ambient_light_color = Color(0.9, 0.8, 0.7)
	s.env.ambient_light_energy = 1.25
	s.env.tonemap_exposure = 1.1
	s.env.fog_enabled = false
	s.env.fog_density = 0.002
	s.env.fog_light_color = Color(0.5, 0.5, 0.5)
	world.environment = s.env
	s.scene_root.add_child(world)
	s.sun = DirectionalLight3D.new()
	s.sun.name = "SunShadow"
	s.sun.light_energy = 2.0
	s.sun.light_color = Color(1.0, 0.9, 0.8)
	s.sun.shadow_enabled = true
	s.scene_root.add_child(s.sun)
	s.body = DirectionalLight3D.new()
	s.body.name = "SunBody"
	s.body.light_energy = 1.0
	s.scene_root.add_child(s.body)
	for i: int in 2:
		var cone: SpotLight3D = SpotLight3D.new()
		cone.name = "ShadowCone%d" % i
		s.scene_root.add_child(cone)
		s.cones.append(cone)
	s.scenery = Node3D.new()
	s.scene_root.add_child(s.scenery)
	s.near = _node("PROP@3200_3200", s.scenery)
	s.far = _node("FAR@64000_64000", s.scenery)
	s.lattice = _node("Lattice", s.scenery)
	s.level = _node("LEVEL1@3200_3200", s.scenery)
	s.sky = _panel("SkyPanel", s.scenery, true)
	s.plain = _panel("WallPanel", s.scenery, false)
	return s


## W8: a quad with a scene-like shader material; `sky`: form_weight set to 0 (a sky page), else left unset.
func _panel(node_name: String, parent: Node3D, sky: bool) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = QuadMesh.new()
	var sh: Shader = Shader.new()
	sh.code = "shader_type spatial;
render_mode unshaded, cull_back;
uniform float form_weight = 1.0;
" 		+ "uniform float xxi_grade_value = 1.0;
uniform vec3 xxi_grade_tint = vec3(1.0);
uniform float xxi_grade_cold = 0.0;
" 		+ "void fragment() {
	ALBEDO = vec3(form_weight) * xxi_grade_value;
}
"
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	if sky:
		sm.set_shader_parameter(&"form_weight", 0.0)
	mi.mesh.surface_set_material(0, sm)
	parent.add_child(mi)
	return mi


func _node(node_name: String, parent: Node3D) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = node_name
	parent.add_child(node)
	return node


## Every property the look changes, as a flat list for an exact comparison.
func _look(s: Stage) -> Array:
	return [s.env.ambient_light_source, s.env.ambient_light_color, s.env.ambient_light_energy, s.env.tonemap_exposure,
		s.env.fog_enabled, s.env.fog_density, s.env.fog_light_color, s.sun.light_energy, s.sun.light_color,
		s.sun.shadow_enabled, s.body.light_energy, s.body.light_color, s.cones[0].visible, s.cones[1].visible,
		s.near.visible if is_instance_valid(s.near) else true, s.far.visible, s.lattice.visible, s.level.visible,
		s.sky.get_surface_override_material(0), s.plain.get_surface_override_material(0)]


func _switch(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var stage: Stage = _stage()
	var scene: XxiScenery = _create(good, MISSION, stage)
	if not h.check("switch.layer_made", scene != null):
		stage.release()
		return
	var before: Array = _look(stage)
	scene.set_active(true)
	var built: Dictionary = scene.summary()
	h.equal("build.counts", [built["shapes"], built["meshes"], built["verts"], built["lights"], built["hid"], built["lamps_off"]],
		[3, 4, 2 * BOX_VERTS + 2 * DECAL_VERTS, 2, 1, 2],
		"three shapes built (the fourth names no material), two wall chunks, the decal and its mirror")
	for node_name: String in ["bo146_wall_0_0", "bo146_wall_1_0", "bo146_floor_0_0", "bo146m_floor_0_0", "bo146_light_0",
			"bo146_light_1", "Rain146", "Mirror146"]:
		h.check("build.node_" + node_name, scene.find_child(node_name, true, false) != null, "a node the harness named so")
	var wall: MeshInstance3D = scene.get_node_or_null("bo146_wall_0_0") as MeshInstance3D
	var floor_mesh: MeshInstance3D = scene.get_node_or_null("bo146_floor_0_0") as MeshInstance3D
	if wall != null and floor_mesh != null:
		h.equal("build.wall_casts_and_is_standard", [wall.cast_shadow, wall.mesh.surface_get_material(0) is StandardMaterial3D,
			wall.layers], [GeometryInstance3D.SHADOW_CASTING_SETTING_ON, true, 1])
		h.equal("build.floor_is_a_shader_off_the_shadow_map", [floor_mesh.cast_shadow, floor_mesh.layers,
			floor_mesh.mesh.surface_get_material(0) is ShaderMaterial],
			[GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 1024, true], "a shader material casts no shadow; layers from the spec")
		var wall_mesh: ArrayMesh = wall.mesh as ArrayMesh
		h.equal("build.vertex_count_of_a_wall_chunk", wall_mesh.surface_get_array_len(0), BOX_VERTS)
	h.equal("look.environment", [stage.env.ambient_light_source, stage.env.ambient_light_color, stage.env.ambient_light_energy,
		snappedf(stage.env.tonemap_exposure, 0.001), stage.env.fog_enabled, snappedf(stage.env.fog_density, 0.0001),
		stage.env.fog_light_color],
		[Environment.AMBIENT_SOURCE_COLOR, Color(0.4, 0.5, 0.6), 0.5, 0.8, true, 0.01, Color(0.1, 0.2, 0.3)],
		"ambient, exposure and fog as the spec says")
	h.equal("look.sun", [stage.sun.light_energy, stage.sun.light_color, stage.sun.shadow_enabled, stage.body.light_energy],
		[1.0, Color(0.5, 0.6, 0.9), true, 1.0], "the shadowed sun scaled and tinted, the body sun as it was")
	h.equal("look.old_lamps_out_and_the_hall_hidden", [stage.cones[0].visible, stage.cones[1].visible, stage.near.visible,
		stage.far.visible, stage.lattice.visible, stage.level.visible], [false, false, false, true, true, true],
		"the Shadow* lamps out, the prop inside the rect hidden; Lattice, LEVEL* and the far prop stay")
	var sky_mat: ShaderMaterial = stage.sky.get_surface_override_material(0) as ShaderMaterial
	h.check("look.sky_panel_unfogged", sky_mat != null and sky_mat.shader != null
		and sky_mat.shader.code.contains("render_mode fog_disabled, unshaded"), "the sky page drawn by a fog-free copy")
	if sky_mat != null:
		h.equal("look.sky_panel_graded", [snappedf(XxiScenery._num(sky_mat.get_shader_parameter(&"xxi_grade_value")), 0.001),
			sky_mat.get_shader_parameter(&"xxi_grade_tint"), snappedf(XxiScenery._num(sky_mat.get_shader_parameter(&"xxi_grade_cold")), 0.001),
			snappedf(XxiScenery._num(sky_mat.get_shader_parameter(&"form_weight")), 0.001)], [0.5, Vector3(0.6, 0.7, 1.0), 0.4, 0.0],
			"the haze grade from sky_unfog; the copy keeps the original's own parameters")
	h.equal("look.other_surfaces_untouched", [stage.plain.get_surface_override_material(0) == null, scene.sky_unfogged], [true, 1],
		"only the form_weight-0 surface")
	scene.set_active(true)
	h.equal("look.second_true_changes_nothing", [stage.sun.light_energy, stage.env.ambient_light_energy, scene.get_child_count()],
		[1.0, 0.5, scene.get_child_count()], "idempotent")
	var children: int = scene.get_child_count()
	_frame(h, scene, stage)
	# off: every property back, exactly; the meshes, rain and mirror out.
	stage.near.free()
	scene.set_active(false)
	h.equal("off.every_property_back", _look(stage), before, "exact, with a hidden node freed meanwhile (the near prop)")
	h.equal("off.hides_the_layer", [scene.active, scene.visible, (scene.get_node("Rain146") as CanvasLayer).visible,
		(scene.get_node("Mirror146") as SubViewport).render_target_update_mode], [false, false, false, SubViewport.UPDATE_DISABLED])
	h.equal("off.nothing_rebuilt_nothing_lost", scene.get_child_count(), children)
	scene.set_active(false)
	h.equal("off.idempotent", _look(stage), before, "a second false changes nothing")
	# on again: re-applied, not rebuilt.
	scene.set_active(true)
	h.equal("on_again.reapplied", [stage.sun.light_energy, stage.env.ambient_light_energy, stage.env.fog_enabled,
		stage.cones[0].visible, scene.visible, scene.summary()["hid"], scene.summary()["lamps_off"]],
		[1.0, 0.5, true, false, true, 0, 2], "the look is on again (the freed prop is not there to hide)")
	h.equal("on_again.not_built_twice", [scene.get_child_count(), scene.summary()["meshes"]], [children, 4])
	h.check("on_again.mirror_updating", (scene.get_node("Mirror146") as SubViewport).render_target_update_mode
		== SubViewport.UPDATE_ONCE, "every = 2: redrawn on request")
	# W8 far switch (env far_off_h): the camera crossing up puts the 1997 picture back exactly, crossing down re-applies.
	var far_up: bool = scene._far_switch(true)
	h.equal("far.up_shows_1997", [far_up, scene.active, scene.visible, (scene.get_node("Rain146") as CanvasLayer).visible,
		(scene.get_node("Mirror146") as SubViewport).render_target_update_mode], [true, true, false, false, SubViewport.UPDATE_DISABLED])
	h.equal("far.up_exact", _look(stage), before, "the same picture as the switch off")
	h.equal("far.up_idempotent", [scene._far_switch(true), _look(stage) == before], [true, true])
	h.equal("far.down_reapplied", [scene._far_switch(false), stage.sun.light_energy, stage.env.ambient_light_energy,
		stage.cones[0].visible, scene.visible, scene.get_child_count()], [false, 1.0, 0.5, false, true, children])
	var saved_n: int = scene._saved.size()
	scene._far_switch(true)
	scene._far_switch(false)
	h.equal("far.round_trip_stable", [scene._saved.size(), scene.sky_unfogged, scene._sky_copies.size()], [saved_n, 1, 1],
		"no growth: the same fog-free copy reused, the saved list rebuilt to the same size")
	scene.set_active(false)
	h.equal("on_again.off_puts_back_again", _look(stage), before, "a second round trip is exact too")
	stage.release()


## The per-frame part: the mirror camera under the deck, the units' places in the deck's rectangle.
func _frame(h: TestHarness, scene: XxiScenery, stage: Stage) -> void:
	stage.points = PackedVector2Array([Vector2(2.0, 3.0), Vector2(40.0, 40.0), Vector2(4.0, 5.0)])
	scene.follow(stage.camera, stage.camera.transform)
	var floor_mesh: MeshInstance3D = scene.get_node("bo146_floor_0_0") as MeshInstance3D
	var deck: ShaderMaterial = floor_mesh.mesh.surface_get_material(0) as ShaderMaterial
	var packed: PackedVector4Array = deck.get_shader_parameter("unit_p")
	h.equal("frame.units_inside_the_rect", [deck.get_shader_parameter("unit_n"), packed[0], packed[1], packed.size()],
		[2.0, Vector4(2.0, 3.0, 1.0, 0.0), Vector4(4.0, 5.0, 1.0, 0.0), XxiScenery.MAX_UNITS],
		"(40, 40) is outside the rect plus its margin; eight slots as the shader has")
	var mirror_cam: Camera3D = scene.find_child("MirrorCam146", true, false) as Camera3D
	h.check("frame.mirror_camera_under_the_deck", mirror_cam != null
		and is_equal_approx(mirror_cam.position.y, 2.0 * 0.006 - stage.camera.position.y)
		and is_equal_approx(mirror_cam.position.x, stage.camera.position.x),
		"y = 2 plane_y - y, x and z the game camera's")
	h.equal("frame.mirror_plane_given", [deck.get_shader_parameter("plane_y"), deck.get_shader_parameter("mir_on")], [0.006, 1.0],
		"the deck knows the plane and that the mirror is on (mir_vp needs a camera in the tree)")
	var many: PackedVector2Array = PackedVector2Array()
	for i: int in range(12):
		many.append(Vector2(float(i) * 0.5, 1.0))
	stage.points = many
	scene.follow(stage.camera, stage.camera.transform)
	h.equal("frame.at_most_eight_units", deck.get_shader_parameter("unit_n"), float(XxiScenery.MAX_UNITS),
		"twelve units inside, the shader's eight taken")
	var rain: CanvasLayer = scene.get_node("Rain146") as CanvasLayer
	stage.scene_root.visible = false
	scene._process(1.0 / 60.0)
	h.equal("frame.hidden_scene_draws_no_rain", rain.visible, false, "behind a menu: the rain layer is off")
	stage.scene_root.visible = true
	scene._process(1.0 / 60.0)
	h.equal("frame.shown_again", rain.visible, true, "the scene is back: the rain with it")
	var mir: SubViewport = scene.get_node("Mirror146") as SubViewport
	stage.scene_root.visible = false
	scene._process(1.0 / 60.0)
	var hidden_mode: SubViewport.UpdateMode = mir.render_target_update_mode
	stage.scene_root.visible = true
	scene._process(1.0 / 60.0)
	h.equal("frame.hidden_scene_stops_the_mirror", [hidden_mode, mir.render_target_update_mode],
		[SubViewport.UPDATE_DISABLED, SubViewport.UPDATE_ONCE], "behind a menu the mirror draws nothing; back: redrawn on request")
	# XxiLighting hands its pool out anew (visible = true): the lamp in the hall goes dark again, one moved away stays lit.
	stage.cones[0].visible = true
	stage.cones[1].position = Vector3(40.0, 0.0, 40.0)
	stage.cones[1].visible = true
	scene._process(1.0 / 60.0)
	h.equal("frame.lamps_in_the_hall_kept_dark", [stage.cones[0].visible, stage.cones[1].visible], [false, true],
		"the hall's rect plus 2 m: (0, 0) inside, (40, 40) outside")
	stage.cones[1].position = Vector3.ZERO
	var view: Vector2 = scene._window().get_visible_rect().size
	scene._render_size = Vector2.ONE
	mir.size = Vector2i(16, 16)
	scene._process(1.0 / 60.0)
	h.equal("frame.mirror_follows_the_view_size", mir.size,
		Vector2i(maxi(16, roundi(view.x / 2.0)), maxi(16, roundi(view.y / 2.0))), "div 2 of the window's view, after a resize")


# --- 4 sprint 156: the `restyle` key ---------------------------------------------------------------------------------

## The spec of a restyle mission: two look materials (one for the colour-keyed kind) and, when given, the `restyle` key.
static func _rs_spec(restyle: Dictionary) -> Dictionary:
	var spec: Dictionary = {"materials": {
		"look": {"shader": "look.gdshader", "params": {"frost": 0.5}},
		"look_masked": {"shader": "look.gdshader", "params": {"frost": 0.25}}}, "shapes": []}
	if not restyle.is_empty():
		spec["restyle"] = restyle
	return spec


## A quad whose shader says what the layer reads of a scene shader: the marker of scene.gdshaderinc, `#define TEXTURED`,
## `#define MASKED` or `#define TRANSLUCENT`, and the uniforms `form_weight`, `page` and the grade. Both are set on the
## material (the layer copies only values a material has set).
func _rs_panel(node_name: String, parent: Node3D, size: Vector2, defines: PackedStringArray, form_weight: float,
		page: float) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	mi.mesh = quad
	var sh: Shader = Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded;\n// scene.gdshaderinc stands in here\n" + "\n".join(defines) \
		+ "\nuniform float form_weight = 1.0;\nuniform float page = 0.0;\nuniform float xxi_grade_value = 1.0;\n" \
		+ "void fragment() { ALBEDO = vec3(form_weight * xxi_grade_value + 0.0 * page); }\n"
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter(&"form_weight", form_weight)
	sm.set_shader_parameter(&"page", page)
	quad.surface_set_material(0, sm)
	parent.add_child(mi)
	return mi


## The stage plus two containers under its scenery (the layer walks the meshes below a scenery node, as MeshBuilder's):
## RSA holds wall (textured), bare (untextured), keyed (masked, textured), sky (form_weight 0), glass (translucent) and std
## (not a shader); RSB (the `per` prefix) holds wall2.
func _rs_stage(panels: Dictionary[String, MeshInstance3D]) -> Stage:
	var s: Stage = _stage()
	var a: Node3D = _node("RSA@1_1", s.scenery)
	var b: Node3D = _node("RSB@2_2", s.scenery)
	panels["wall"] = _rs_panel("wall", a, Vector2(2.0, 1.0), PackedStringArray(["#define TEXTURED"]), 1.0, 7.0)
	panels["bare"] = _rs_panel("bare", a, Vector2(1.0, 3.0), PackedStringArray(), 1.0, 0.0)
	panels["keyed"] = _rs_panel("keyed", a, Vector2(4.0, 4.0), PackedStringArray(["#define MASKED", "#define TEXTURED"]), 1.0, 5.0)
	panels["sky"] = _rs_panel("sky", a, Vector2(3.0, 3.0), PackedStringArray(["#define TEXTURED"]), 0.0, 2.0)
	panels["glass"] = _rs_panel("glass", a, Vector2(1.0, 1.0), PackedStringArray(["#define TRANSLUCENT", "#define TEXTURED"]), 1.0, 3.0)
	panels["wall2"] = _rs_panel("wall2", b, Vector2(1.5, 1.5), PackedStringArray(["#define TEXTURED"]), 1.0, 9.0)
	var std: MeshInstance3D = MeshInstance3D.new()
	std.name = "std"
	var std_quad: QuadMesh = QuadMesh.new()
	std_quad.surface_set_material(0, StandardMaterial3D.new())
	std.mesh = std_quad
	a.add_child(std)
	panels["std"] = std
	return s


static func _rs_ov(panels: Dictionary[String, MeshInstance3D], key: String) -> ShaderMaterial:
	return panels[key].get_surface_override_material(0) as ShaderMaterial


static func _rs_f(sm: ShaderMaterial, uniform: String) -> float:
	return snappedf(XxiScenery._num(sm.get_shader_parameter(StringName(uniform))), 0.001)


## Each panel's override as the test sees it: -1 when it has none, else the instance id.
static func _rs_ids(panels: Dictionary[String, MeshInstance3D], keys: Array[String]) -> Array:
	var out: Array = []
	for k: String in keys:
		var ov: Material = panels[k].get_surface_override_material(0)
		out.append(-1 if ov == null else ov.get_instance_id())
	return out


## The look's own material the layer drew for a panel: the override (replace mode) or its `next_pass` (overlay mode).
static func _rs_look(panels: Dictionary[String, MeshInstance3D], key: String, overlay: bool) -> ShaderMaterial:
	var ov: ShaderMaterial = _rs_ov(panels, key)
	if ov == null:
		return null
	return (ov.next_pass as ShaderMaterial) if overlay else ov


## Shader, box and untextured as the layer sets them, for the panels `keys` (every one must carry the look).
func _rs_prepared(h: TestHarness, tag: String, panels: Dictionary[String, MeshInstance3D], keys: Array[String],
		overlay: bool) -> void:
	var shaders: Array = []
	var boxes: Array = []
	var untextured: Array = []
	var yes: Array = []
	var unt: Array = []
	for k: String in keys:
		yes.append(true)
		unt.append(1.0 if k == "bare" else 0.0)
		var look: ShaderMaterial = _rs_look(panels, k, overlay)
		if look == null or look.shader == null:
			shaders.append(false)
			boxes.append(false)
			untextured.append(-1.0)
			continue
		var aabb: AABB = panels[k].mesh.get_aabb()
		shaders.append(look.shader.code == RS_LOOK)
		boxes.append(look.get_shader_parameter(&"box_min") == aabb.position and look.get_shader_parameter(&"box_max") == aabb.end)
		untextured.append(_rs_f(look, "untextured"))
	h.equal("restyle.%s_shader_is_the_looks" % tag, shaders, yes, "every eligible surface draws the look's shader")
	h.equal("restyle.%s_box_is_the_mesh_aabb" % tag, boxes, yes, "box_min / box_max = the mesh's own box")
	h.equal("restyle.%s_untextured_flag" % tag, untextured, unt, "1 only for the kind without #define TEXTURED")


func _restyle(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	_rs_replace(h, good)
	_rs_overlay(h, good)
	_rs_none(h, good)
	_rs_masked(h, good)


## sweep3: `beams` swaps only the blended additive faces of the named nodes, hands them their page and puts them back; a
## material `priority` is taken as a whole number from 1 to PRIORITY_MAX on a shader material and refused otherwise.
func _beams_and_priority(h: TestHarness) -> void:
	var panels: Dictionary[String, MeshInstance3D] = {}
	var stage: Stage = _rs_stage(panels)
	panels["card"] = _rs_panel("card", panels["wall"].get_parent() as Node3D, Vector2(2.0, 2.0),
		PackedStringArray(["#define TRANSLUCENT", "#define TEXTURED", "// blend_add"]), 1.0, 4.0)
	var scene: XxiScenery = _create(_root.path_join("good"), BM_MISSION, stage)
	if not h.check("beams.layer_made", scene != null):
		stage.release()
		return
	scene.set_active(true)
	var card: ShaderMaterial = _rs_ov(panels, "card")
	if h.check("beams.card_overridden", card != null):
		h.equal("beams.card_takes_the_pack_shader_with_its_page", [scene.beamed, card.shader.code == RS_LOOK, _rs_f(card, "page")],
			[1, true, 4.0])
		h.equal("priority.taken", card.render_priority, 3)
	h.equal("beams.other_faces_kept", _rs_ids(panels, ["wall", "glass"]), [-1, -1], "opaque and alpha-blended faces stay")
	h.equal("priority.refused", [scene._priority({"shader": "a", "priority": 40}), scene._priority({"priority": 3}),
		scene._priority({"shader": "a", "priority": 1.5}), scene._priority({"shader": "a"})], [0, 0, 0, 0],
		"out of range, not a shader material, not whole, absent")
	scene.set_active(false)
	h.equal("beams.off_restores", _rs_ids(panels, ["card"]), [-1])
	stage.release()


func _rs_replace(h: TestHarness, good: String) -> void:
	var panels: Dictionary[String, MeshInstance3D] = {}
	var stage: Stage = _rs_stage(panels)
	var own: Dictionary[String, Material] = {}
	for k: String in panels:
		own[k] = panels[k].mesh.surface_get_material(0)
	# a surface that already has an override: the switch off puts that one back, not null
	var prior: ShaderMaterial = (own["bare"] as ShaderMaterial).duplicate() as ShaderMaterial
	panels["bare"].set_surface_override_material(0, prior)
	var scene: XxiScenery = _create(good, RS_MISSION, stage)
	if not h.check("restyle.replace_layer_made", scene != null):
		stage.release()
		return
	var eligible: Array[String] = ["wall", "bare", "keyed", "wall2"]
	var untouched: Array[String] = ["sky", "glass", "std"]
	scene.set_active(true)
	h.equal("restyle.replace_count", [scene.restyled, scene._restyle_copies.size()], [4, 4],
		"wall, bare, keyed and wall2; not the sky page, the translucent one or the standard material")
	_rs_prepared(h, "replace", panels, eligible, false)
	h.equal("restyle.replace_untouched", _rs_ids(panels, untouched), [-1, -1, -1], "sky (form_weight 0), glass (translucent), std: no override")
	var frost: Array = []
	for k: String in eligible:
		frost.append(_rs_f(_rs_ov(panels, k), "frost"))
	h.equal("restyle.replace_per_only_on_the_prefix", frost, [0.5, 0.5, 0.25, 0.9],
		"per RSB sets frost on wall2 only; the colour-keyed kind takes masked_mat's own 0.25")
	h.equal("restyle.replace_shared_uniforms_copied", [_rs_f(_rs_ov(panels, "wall"), "page"), _rs_f(_rs_ov(panels, "keyed"), "page"),
		_rs_f(_rs_ov(panels, "wall2"), "page"), _rs_f(_rs_ov(panels, "wall"), "form_weight"),
		_rs_ov(panels, "bare").get_shader_parameter(&"page")], [7.0, 5.0, 9.0, 1.0, null],
		"page and form_weight come from the face's own material; an untextured kind keeps no page")
	var first: Array = _rs_ids(panels, eligible)
	h.check("restyle.replace_own_material_kept", own["wall"] == panels["wall"].mesh.surface_get_material(0)
		and _rs_f(own["wall"] as ShaderMaterial, "page") == 7.0, "the mesh's own material is not touched, only the override")
	# off: every override back exactly (null where it was null, the prior one on bare)
	scene.set_active(false)
	h.equal("restyle.replace_off_restores", _rs_ids(panels, ["wall", "keyed", "wall2", "sky", "glass", "std"]),
		[-1, -1, -1, -1, -1, -1], "null where it was null")
	h.check("restyle.replace_off_restores_the_prior_override", panels["bare"].get_surface_override_material(0) == prior,
		"the override the surface had before is put back")
	# on again: the same copies, no growth
	scene.set_active(true)
	h.equal("restyle.replace_on_again_same_copies", _rs_ids(panels, eligible), first, "the cached copies reused")
	h.equal("restyle.replace_on_again_count", [scene.restyled, scene._restyle_copies.size()], [4, 4],
		"restyled does not grow beyond the count, no new copies")
	scene.set_active(false)
	scene.set_active(true)
	scene.set_active(false)
	h.check("restyle.replace_second_round_trip_exact", _rs_ids(panels, ["wall", "keyed", "wall2"]) == [-1, -1, -1]
		and panels["bare"].get_surface_override_material(0) == prior and scene._restyle_copies.size() == 4)
	stage.release()


func _rs_overlay(h: TestHarness, good: String) -> void:
	var panels: Dictionary[String, MeshInstance3D] = {}
	var stage: Stage = _rs_stage(panels)
	var own: Dictionary[String, ShaderMaterial] = {}
	for k: String in ["wall", "bare", "wall2"]:
		own[k] = panels[k].mesh.surface_get_material(0) as ShaderMaterial
	var scene: XxiScenery = _create(good, RS_OVERLAY, stage)
	if not h.check("restyle.overlay_layer_made", scene != null):
		stage.release()
		return
	var eligible: Array[String] = ["wall", "bare", "wall2"]
	scene.set_active(true)
	h.equal("restyle.overlay_count", [scene.restyled, scene._restyle_copies.size()], [3, 3],
		"no masked_mat named: the colour-keyed surface is left as it is")
	var copies: Array = []
	var grades: Array = []
	var passes: Array = []
	var pages: Array = []
	for k: String in eligible:
		var ov: ShaderMaterial = _rs_ov(panels, k)
		copies.append(ov != null and ov != own[k] and ov.shader == own[k].shader)
		grades.append(_rs_f(ov, "xxi_grade_value"))
		var np: ShaderMaterial = ov.next_pass as ShaderMaterial
		passes.append(np != null and np.shader != null and np.shader.code == RS_LOOK and _rs_f(np, "frost") == 0.5)
		pages.append(_rs_f(ov, "page"))
	h.equal("restyle.overlay_is_a_copy_of_the_own_material", copies, [true, true, true], "same shader, another instance")
	h.equal("restyle.overlay_grade_set", grades, [0.25, 0.25, 0.25], "the grade uniform of the panel's own material")
	h.equal("restyle.overlay_next_pass_is_the_look", passes, [true, true, true], "the look's shader, its params, as the next pass")
	h.equal("restyle.overlay_keeps_own_values", pages, [7.0, 0.0, 9.0], "the copy keeps the face's own uniforms")
	_rs_prepared(h, "overlay", panels, eligible, true)
	h.equal("restyle.overlay_own_untouched", [own["wall"].get_shader_parameter(&"xxi_grade_value"),
		own["wall"].next_pass == null], [null, true], "the original material gets neither the grade nor the pass")
	h.equal("restyle.overlay_untouched", _rs_ids(panels, ["keyed", "sky", "glass", "std"]), [-1, -1, -1, -1])
	var first: Array = _rs_ids(panels, eligible)
	scene.set_active(false)
	h.equal("restyle.overlay_off_restores", _rs_ids(panels, ["wall", "bare", "wall2", "keyed"]), [-1, -1, -1, -1])
	scene.set_active(true)
	h.equal("restyle.overlay_on_again_same_copies", [_rs_ids(panels, eligible), scene.restyled, scene._restyle_copies.size()],
		[first, 3, 3], "the same copies, no growth")
	stage.release()


func _rs_none(h: TestHarness, good: String) -> void:
	var panels: Dictionary[String, MeshInstance3D] = {}
	var stage: Stage = _rs_stage(panels)
	var prior: ShaderMaterial = (panels["bare"].mesh.surface_get_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
	panels["bare"].set_surface_override_material(0, prior)
	var scene: XxiScenery = _create(good, RS_NONE, stage)
	if not h.check("restyle.none_layer_made", scene != null):
		stage.release()
		return
	scene.set_active(true)
	h.equal("restyle.none_count", [scene.restyled, scene._restyle_copies.size()], [0, 0], "a spec without restyle changes no surface")
	h.equal("restyle.none_overrides_as_they_were", _rs_ids(panels, ["wall", "keyed", "wall2", "sky", "glass", "std"]),
		[-1, -1, -1, -1, -1, -1])
	h.check("restyle.none_prior_override_kept", panels["bare"].get_surface_override_material(0) == prior)
	scene.set_active(false)
	h.check("restyle.none_off_leaves_them", panels["bare"].get_surface_override_material(0) == prior
		and _rs_ids(panels, ["wall", "keyed", "wall2"]) == [-1, -1, -1])
	stage.release()


## Sprint 156 (restyle): `masked_mat` has its own params. A face whose shader says `#define MASKED` gets masked_mat's look (its
## frost 0.25, not mat's 0.5); a uniform masked_mat's params list (`page`) keeps the spec value instead of the face's own, and
## one only mat's params list (`form_weight` 0.7) does not decide for the masked face: it takes the face's own 1.0.
func _rs_masked(h: TestHarness, good: String) -> void:
	var panels: Dictionary[String, MeshInstance3D] = {}
	var stage: Stage = _rs_stage(panels)
	var scene: XxiScenery = _create(good, RS_MASKED, stage)
	if not h.check("restyle.masked_layer_made", scene != null):
		stage.release()
		return
	scene.set_active(true)
	h.equal("restyle.masked_count", [scene.restyled, scene._restyle_copies.size()], [4, 4], "wall, bare, keyed and wall2")
	var wall: ShaderMaterial = _rs_ov(panels, "wall")
	var keyed: ShaderMaterial = _rs_ov(panels, "keyed")
	var wall2: ShaderMaterial = _rs_ov(panels, "wall2")
	if not h.check("restyle.masked_overrides_made", wall != null and keyed != null and wall2 != null):
		stage.release()
		return
	h.equal("restyle.masked_face_gets_masked_mat", [_rs_f(keyed, "frost"), _rs_f(wall, "frost"), _rs_f(wall2, "frost")],
		[0.25, 0.5, 0.5], "the MASKED face draws masked_mat (frost 0.25), the others mat (0.5)")
	h.equal("restyle.masked_spec_uniform_kept", [_rs_f(keyed, "page"), _rs_f(wall, "page"), _rs_f(wall2, "page")],
		[99.0, 11.0, 11.0], "a uniform the chosen material's params list keeps the spec value, not the face's own (5, 7, 9)")
	h.equal("restyle.masked_mat_params_do_not_decide_for_masked", [_rs_f(keyed, "form_weight"), _rs_f(wall, "form_weight")],
		[1.0, snappedf(0.7, 0.001)], "form_weight is in mat's params only: the masked face takes its own 1.0, the plain face keeps 0.7")
	scene.set_active(false)
	h.equal("restyle.masked_off_restores", _rs_ids(panels, ["wall", "bare", "keyed", "wall2"]), [-1, -1, -1, -1])
	stage.release()


# --- 4b sprint 169: restyle `only`, `skip` and `band` -------------------------------------------------------------------

func _restyle_subset(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	_rs_only_skip(h, good)
	_rs_band(h, good)
	_rs_band_bad(h, good)
	_rs_band_frost(h, good)


## `only` lists RSA: wall, bare and keyed take the look, wall2 (RSB) keeps its own. `only` RS* with `skip` RSA (its bad entry 5
## warned and left out): wall2 alone. No mesh is split without a band.
func _rs_only_skip(h: TestHarness, good: String) -> void:
	for entry: Array in [[RS_ONLY, ["wall", "bare", "keyed"], ["wall2", "sky", "glass", "std"]],
			[RS_SKIP, ["wall2"], ["wall", "bare", "keyed", "sky", "glass", "std"]]]:
		var mission: String = str(entry[0])
		var taken: Array[String] = []
		taken.assign(DictRead.as_array(entry[1]))
		var kept: Array[String] = []
		kept.assign(DictRead.as_array(entry[2]))
		var panels: Dictionary[String, MeshInstance3D] = {}
		var stage: Stage = _rs_stage(panels)
		var meshes: Array = []
		for k: String in panels:
			meshes.append(panels[k].mesh)
		var scene: XxiScenery = _create(good, mission, stage)
		if not h.check("restyle.%s_layer_made" % mission, scene != null):
			stage.release()
			continue
		scene.set_active(true)
		h.equal("restyle.%s_count" % mission, [scene.restyled, scene.band_split], [taken.size(), 0], "only the listed nodes")
		var looks: Array = []
		var yes: Array = []
		for k: String in taken:
			var ov: ShaderMaterial = _rs_ov(panels, k)
			looks.append(ov != null and ov.shader != null and ov.shader.code == RS_LOOK)
			yes.append(true)
		h.equal("restyle.%s_taken_draw_the_look" % mission, looks, yes)
		var none: Array = []
		for k: String in kept:
			none.append(-1)
		h.equal("restyle.%s_others_keep_their_own" % mission, _rs_ids(panels, kept), none, "no override on a node left out")
		var same: Array = []
		for k: String in panels:
			same.append(panels[k].mesh)
		h.check("restyle.%s_no_mesh_split" % mission, same == meshes, "without a band every mesh stays the 1997 one")
		scene.set_active(false)
		var all_none: Array = []
		var all_keys: Array[String] = []
		for k: String in panels:
			all_keys.append(k)
			all_none.append(-1)
		h.equal("restyle.%s_off_restores" % mission, _rs_ids(panels, all_keys), all_none)
		stage.release()


## A scene-like material (the marker of scene.gdshaderinc, `#define TEXTURED`) whose `page` tells the surfaces apart.
static func _bd_mat(page: float) -> ShaderMaterial:
	var sh: Shader = Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded;\n// scene.gdshaderinc stands in here\n#define TEXTURED\n#define LIT\n" \
		+ "uniform float form_weight = 1.0;\nuniform float page = 0.0;\nvoid fragment() { ALBEDO = vec3(form_weight + 0.0 * page); }\n"
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter(&"page", page)
	return sm


## One triangle whose corners stand at the local heights `ys` (x, z: (0, 0), (1, 0), (0, 1)).
static func _bd_tri(ys: Array) -> PackedVector3Array:
	return PackedVector3Array([Vector3(0.0, _rs_num(ys[0]), 0.0), Vector3(1.0, _rs_num(ys[1]), 0.0),
		Vector3(0.0, _rs_num(ys[2]), 1.0)])


static func _rs_num(v: Variant) -> float:
	return XxiScenery._num(v)


## A mesh node under a scenery node `node_name` (at height `y`): surface 0 = the triangles `first` then `second` (not indexed,
## with an ARRAY_CUSTOM0 RGBA float channel like the HD relief's), surface 1 = `first` again (indexed), surface 2 = `second`
## again; each surface its own material (page 0, 1, 2).
func _bd_panel(node_name: String, parent: Node3D, y: float, first: Array, second: Array) -> MeshInstance3D:
	var holder: Node3D = _node(node_name, parent)
	holder.position = Vector3(0.0, y, 0.0)
	var am: ArrayMesh = ArrayMesh.new()
	var pts: PackedVector3Array = _bd_tri(first)
	pts.append_array(_bd_tri(second))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	var custom: PackedFloat32Array = PackedFloat32Array()
	custom.resize(pts.size() * 4)
	custom.fill(0.5)
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var one: Array = []
	one.resize(Mesh.ARRAY_MAX)
	one[Mesh.ARRAY_VERTEX] = _bd_tri(first)
	one[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, one)
	var two: Array = []
	two.resize(Mesh.ARRAY_MAX)
	two[Mesh.ARRAY_VERTEX] = _bd_tri(second)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, two)
	for i: int in 3:
		am.surface_set_material(i, _bd_mat(float(i)))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "mesh"
	mi.mesh = am
	holder.add_child(mi)
	return mi


## The band stage: low = corners at -5, high = at +1, span = -5, -5, +1 (centre -3).
## LVA (band [-100, -2], "all"): low + high -> surface 0 split (low takes the look), 1 whole, 2 none.
## LVM ("mid"): span + high -> 0 split (span takes it: centre -3), 1 whole. LVS ("all"): span + high -> nothing (span
## reaches +1). LVW (band [0, 8], the node at y 10): low + high -> world 5 and 11: 0 split (low), 1 whole: world metres.
## LVX (band [1]: unreadable): nothing. LVN (no band): every surface whole. OTHER (not in `only`): nothing. LVQ (a band
## around everything, but a QuadMesh, not an ArrayMesh): nothing, warned.
func _bd_stage(panels: Dictionary[String, MeshInstance3D]) -> Stage:
	var s: Stage = _stage()
	var low: Array = [-5.0, -5.0, -5.0]
	var high: Array = [1.0, 1.0, 1.0]
	var span: Array = [-5.0, -5.0, 1.0]
	panels["LVA"] = _bd_panel("LVA@1_1", s.scenery, 0.0, low, high)
	panels["LVM"] = _bd_panel("LVM@1_1", s.scenery, 0.0, span, high)
	panels["LVS"] = _bd_panel("LVS@1_1", s.scenery, 0.0, span, high)
	panels["LVW"] = _bd_panel("LVW@1_1", s.scenery, 10.0, low, high)
	panels["LVX"] = _bd_panel("LVX@1_1", s.scenery, 0.0, low, high)
	panels["LVN"] = _bd_panel("LVN@1_1", s.scenery, 0.0, low, high)
	panels["OTHER"] = _bd_panel("OTHER@1_1", s.scenery, 0.0, low, high)
	var quad: MeshInstance3D = MeshInstance3D.new()
	quad.name = "mesh"
	quad.mesh = QuadMesh.new()
	quad.mesh.surface_set_material(0, _bd_mat(5.0))
	_node("LVQ@1_1", s.scenery).add_child(quad)
	panels["LVQ"] = quad
	return s


## A mesh node's override per surface: "look" (the look's shader), "-" none, "own" any other.
static func _bd_ovs(mi: MeshInstance3D) -> Array:
	var out: Array = []
	for i: int in mi.mesh.get_surface_count():
		var ov: ShaderMaterial = mi.get_surface_override_material(i) as ShaderMaterial
		if mi.get_surface_override_material(i) == null:
			out.append("-")
		elif ov != null and ov.shader != null and ov.shader.code == RS_LOOK:
			out.append("look")
		else:
			out.append("own")
	return out


static func _bd_index(mesh: Mesh, surface: int) -> Array:
	var arrays: Array = mesh.surface_get_arrays(surface)
	var raw: Variant = arrays[Mesh.ARRAY_INDEX]
	if not raw is PackedInt32Array:
		return []
	var ids: PackedInt32Array = raw
	return Array(ids)


func _rs_band(h: TestHarness, good: String) -> void:
	var panels: Dictionary[String, MeshInstance3D] = {}
	var stage: Stage = _bd_stage(panels)
	var own: Dictionary[String, Mesh] = {}
	for k: String in panels:
		own[k] = panels[k].mesh
	# a surface that already has an override: the part outside the band keeps it, the switch off puts it back
	var prior: ShaderMaterial = _bd_mat(42.0)
	panels["LVA"].set_surface_override_material(0, prior)
	var scene: XxiScenery = _create(good, RS_BAND, stage)
	if not h.check("restyle.band_layer_made", scene != null):
		stage.release()
		return
	scene.set_active(true)
	h.equal("restyle.band_count", [scene.restyled, scene.band_split, scene._band_meshes.size()], [9, 3, 4],
		"LVA, LVM, LVW 2 slots each and LVN 3; three meshes split; LVS asked but nothing in its band")
	var swapped: Array = []
	for k: String in ["LVA", "LVM", "LVW", "LVS", "LVX", "LVN", "OTHER", "LVQ"]:
		swapped.append(panels[k].mesh != own[k])
	h.equal("restyle.band_split_meshes", swapped, [true, true, true, false, false, false, false, false],
		"only a node whose band cuts a surface draws a split copy")
	var a: MeshInstance3D = panels["LVA"]
	h.equal("restyle.band_slots", [_bd_ovs(a), _bd_ovs(panels["LVM"]), _bd_ovs(panels["LVW"])],
		[["own", "look", "-", "look"], ["-", "look", "-", "look"], ["-", "look", "-", "look"]],
		"surface 0 keeps its faces outside the band (and its prior override), the added surface 3 takes the look; 1 whole, 2 none")
	h.check("restyle.band_prior_kept_outside", a.get_surface_override_material(0) == prior)
	h.equal("restyle.band_faces", [_bd_index(a.mesh, 0), _bd_index(a.mesh, 3), _bd_index(panels["LVM"].mesh, 3),
		_bd_index(panels["LVW"].mesh, 3)], [[3, 4, 5], [0, 1, 2], [0, 1, 2], [0, 1, 2]],
		"the high triangle stays, the low one (LVM: the span by its centre; LVW: world 5) moves to the look's surface")
	var am: ArrayMesh = a.mesh as ArrayMesh
	var mask: int = Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	h.equal("restyle.band_copy_keeps_the_surface", [am.surface_get_material(0) == own["LVA"].surface_get_material(0),
		am.surface_get_material(3) == own["LVA"].surface_get_material(0), am.surface_get_material(1) == own["LVA"].surface_get_material(1),
		am.surface_get_format(3) & mask, am.get_aabb() == own["LVA"].get_aabb()],
		[true, true, true, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, true],
		"own materials on both parts, the custom channel's format and the box kept")
	var look3: ShaderMaterial = a.get_surface_override_material(3) as ShaderMaterial
	h.equal("restyle.band_look_prepared", [_rs_f(look3, "page"), look3.get_shader_parameter(&"box_min") == own["LVA"].get_aabb().position],
		[42.0, true], "the look takes the page of surface 0's active material (the prior override) and the original mesh's box")
	h.equal("restyle.band_untouched", [_bd_ovs(panels["LVS"]), _bd_ovs(panels["LVX"]), _bd_ovs(panels["OTHER"]),
		_bd_ovs(panels["LVQ"])], [["-", "-", "-"], ["-", "-", "-"], ["-", "-", "-"], ["-"]],
		"all-corners band missed, unreadable band, not in `only`, not an ArrayMesh")
	h.equal("restyle.band_none_whole", _bd_ovs(panels["LVN"]), ["look", "look", "look"], "no band: every surface whole")
	var first: Mesh = a.mesh
	scene.set_active(false)
	var back: Array = []
	for k: String in panels:
		back.append(panels[k].mesh == own[k] and panels[k].mesh.get_surface_count() == own[k].get_surface_count())
	h.equal("restyle.band_off_meshes_back", back, [true, true, true, true, true, true, true, true], "the 1997 mesh on every node")
	h.equal("restyle.band_off_overrides_back", [_bd_ovs(a), _bd_ovs(panels["LVM"]), _bd_ovs(panels["LVN"])],
		[["own", "-", "-"], ["-", "-", "-"], ["-", "-", "-"]], "the prior override on LVA, none elsewhere")
	h.check("restyle.band_off_prior_exact", a.get_surface_override_material(0) == prior)
	scene.set_active(true)
	h.equal("restyle.band_on_again", [a.mesh == first, scene.restyled, scene.band_split, scene._band_meshes.size(), _bd_ovs(a)],
		[true, 9, 3, 4, ["own", "look", "-", "look"]], "the cached split copy, no growth")
	scene.set_active(false)
	h.check("restyle.band_second_round_trip_exact", a.mesh == own["LVA"] and _bd_ovs(a) == ["own", "-", "-"]
		and a.get_surface_override_material(0) == prior)
	stage.release()


## `only` [5] names no prefix: nothing is restyled (a typo never puts the look on the walkable decks). Unreadable bands
## (y reversed, `by` unknown, not a list, a string bound) leave their nodes as they are; LVN, LVX (no band here) and LVQ
## take the look whole; the band NOPE meets no node (warned).
func _rs_band_bad(h: TestHarness, good: String) -> void:
	for entry: Array in [[RS_BAD_ONLY, 0, ["LVA", "LVM", "LVS", "LVW", "LVX", "LVN", "OTHER", "LVQ"]],
			[RS_BAD_BAND, 7, ["LVA", "LVM", "LVS", "LVW", "OTHER"]]]:
		var mission: String = str(entry[0])
		var panels: Dictionary[String, MeshInstance3D] = {}
		var stage: Stage = _bd_stage(panels)
		var scene: XxiScenery = _create(good, mission, stage)
		if not h.check("restyle.%s_layer_made" % mission, scene != null):
			stage.release()
			continue
		scene.set_active(true)
		h.equal("restyle.%s_count" % mission, [scene.restyled, scene.band_split], [entry[1], 0])
		var kept: Array = []
		var none: Array = []
		for k: Variant in DictRead.as_array(entry[2]):
			kept.append(_bd_ovs(panels[str(k)]))
			none.append(["-", "-", "-"] if str(k) != "LVQ" else ["-"])
		h.equal("restyle.%s_kept_their_own" % mission, kept, none, "no override where the spec cannot be read")
		scene.set_active(false)
		stage.release()


## The bands with `frost` (it runs after restyle on the same meshes: the parts outside the band, the surfaces no band takes):
## off puts back every 1997 mesh and every override exactly, on again makes the same count, a second round trip too.
func _rs_band_frost(h: TestHarness, good: String) -> void:
	var panels: Dictionary[String, MeshInstance3D] = {}
	var stage: Stage = _bd_stage(panels)
	var own: Dictionary[String, Mesh] = {}
	for k: String in panels:
		own[k] = panels[k].mesh
	var prior: ShaderMaterial = _bd_mat(42.0)
	panels["LVA"].set_surface_override_material(0, prior)
	var scene: XxiScenery = _create(good, RS_BAND_FROST, stage)
	if not h.check("restyle.band_frost_layer_made", scene != null):
		stage.release()
		return
	scene.set_active(true)
	var a: MeshInstance3D = panels["LVA"]
	var counts: Array = [scene.restyled, scene.band_split, scene.frosted]
	h.equal("restyle.band_frost_counts", [counts[0], counts[1], scene.frosted > 0], [9, 3, true], "restyle as without frost; frost on the rest")
	h.equal("restyle.band_frost_slots", [_bd_ovs(a)[1], _bd_ovs(a)[2], _bd_ovs(a)[3], a.get_surface_override_material(0) == prior],
		["look", "own", "look", true], "frost on surface 2 (no band face), the look's slots and the prior override kept")
	for trip: int in 2:
		scene.set_active(false)
		var back: Array = []
		var want: Array = []
		for k: String in panels:
			back.append([panels[k].mesh == own[k], _bd_ovs(panels[k])])
			var ovs: Array = []
			for i: int in own[k].get_surface_count():
				ovs.append("own" if k == "LVA" and i == 0 else "-")
			want.append([true, ovs])
		h.equal("restyle.band_frost_off_exact_%d" % trip, back, want, "every 1997 mesh and override back (the prior one on LVA)")
		h.check("restyle.band_frost_prior_%d" % trip, a.get_surface_override_material(0) == prior)
		scene.set_active(true)
		h.equal("restyle.band_frost_on_again_%d" % trip, [scene.restyled, scene.band_split, scene.frosted], counts)
	scene.set_active(false)
	stage.release()


# --- 4c sprint 174 (Z11): the restyle `rect`, `masked_mat` alone and the unit points' update ------------------------------

## Collects the engine's warnings while a case runs ([method OS.add_logger]); a warning still reaches stderr as usual.
class WarnLog extends Logger:
	var texts: PackedStringArray = PackedStringArray()

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			texts.append(code + " " + rationale)

	## How many collected warnings mention `needle`.
	func count(needle: String) -> int:
		var n: int = 0
		for t: String in texts:
			if t.contains(needle):
				n += 1
		return n


## The restyle stage with its second container (RSB, `wall2`) 100 m away, so a one-cell rect round the origin meets the
## panels of RSA (they sit at the origin) and not `wall2`. A surface's box is placed by its global transform, which a scene that
## is not in the tree cannot answer: the effect of a valid rect is checked by `tests/xxi_z11_integration.gd`, in the tree.
func _rr_stage(panels: Dictionary[String, MeshInstance3D]) -> Stage:
	var stage: Stage = _rs_stage(panels)
	panels["wall2"].position = Vector3(100.0, 0.0, -100.0)
	return stage


## Z11, restyle `rect`, refusals. A rect that is not four numbers, is reversed (a zero or negative width or depth) or is not finite
## restyles nothing, leaves every override as it was, and warns once (the first switch on, not the second). A valid one (a
## one-cell rect; entries after the first four are not read) is not refused and says nothing: on a scene with no mesh to place, so
## that no global transform is asked for (see [method _rr_stage]).
func _restyle_rect(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var all_keys: Array[String] = ["wall", "bare", "keyed", "wall2", "sky", "glass", "std"]
	for tag: String in RR_RECTS:
		var valid: bool = RR_VALID.has(tag)
		var panels: Dictionary[String, MeshInstance3D] = {}
		var stage: Stage = _stage() if valid else _rs_stage(panels)
		var before: Array = [] if valid else _rs_ids(panels, all_keys)
		var log: WarnLog = WarnLog.new()
		OS.add_logger(log)
		var scene: XxiScenery = _create(good, RR_PREFIX + tag, stage)
		if not h.check("restyle.rect_%s_layer_made" % tag, scene != null):
			OS.remove_logger(log)
			stage.release()
			continue
		scene.set_active(true)
		var first_warnings: int = log.count("`rect`")
		if valid:
			h.equal("restyle.rect_%s_is_not_refused" % tag, [first_warnings, scene.restyled], [0, 0],
				"no rect warning; the scene has no mesh to restyle")
		else:
			h.equal("restyle.rect_%s_restyles_nothing" % tag, [scene.restyled, scene._restyle_copies.size(),
				_rs_ids(panels, all_keys) == before], [0, 0, true], "a bad rect leaves every override as it was")
			h.equal("restyle.rect_%s_warns_once_on_the_first_switch_on" % tag, first_warnings, 1)
			scene.set_active(false)
			scene.set_active(true)
			h.equal("restyle.rect_%s_reactivation_is_silent" % tag, [log.count("`rect`"), scene.restyled,
				_rs_ids(panels, all_keys) == before], [1, 0, true], "no second warning, still nothing restyled")
		OS.remove_logger(log)
		stage.release()


## Z11, `masked_mat` without `mat`: the colour-keyed surface takes the masked look, an opaque one keeps exactly the override it
## had; off puts both previous overrides back. `mat` without `masked_mat` is the mirror image. Neither: nothing, warned.
func _restyle_masked_only(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var panels: Dictionary[String, MeshInstance3D] = {}
	var stage: Stage = _rs_stage(panels)
	var prior_bare: ShaderMaterial = (panels["bare"].mesh.surface_get_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
	var prior_keyed: ShaderMaterial = (panels["keyed"].mesh.surface_get_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
	panels["bare"].set_surface_override_material(0, prior_bare)
	panels["keyed"].set_surface_override_material(0, prior_keyed)
	var scene: XxiScenery = _create(good, RM_MASKED_ONLY, stage)
	if not h.check("restyle.masked_only_layer_made", scene != null):
		stage.release()
		return
	scene.set_active(true)
	var keyed: ShaderMaterial = _rs_ov(panels, "keyed")
	h.equal("restyle.masked_only_one_replacement", [scene.restyled, scene._restyle_copies.size(),
		keyed != null and keyed != prior_keyed and keyed.shader != null and keyed.shader.code == RS_LOOK],
		[1, 1, true], "only the colour-keyed surface, drawn with the look's shader")
	if keyed != null:
		h.equal("restyle.masked_only_uses_masked_mat", _rs_f(keyed, "frost"), 0.25, "masked_mat's frost, there is no mat")
	h.check("restyle.masked_only_opaque_override_exact", panels["bare"].get_surface_override_material(0) == prior_bare,
		"the opaque surface keeps its own override")
	h.equal("restyle.masked_only_others_untouched", _rs_ids(panels, ["wall", "wall2", "sky", "glass", "std"]), [-1, -1, -1, -1, -1])
	scene.set_active(false)
	h.check("restyle.masked_only_off_restores_both", panels["keyed"].get_surface_override_material(0) == prior_keyed
		and panels["bare"].get_surface_override_material(0) == prior_bare, "both previous overrides are back")
	stage.release()
	# `mat` alone: the keyed one is left as it is, the other three take the look
	panels = {}
	stage = _rs_stage(panels)
	scene = _create(good, RM_BASE_ONLY, stage)
	if h.check("restyle.base_only_layer_made", scene != null):
		scene.set_active(true)
		h.equal("restyle.base_only_leaves_the_keyed_surface", [scene.restyled, _rs_ids(panels, ["keyed"]),
			_rs_ids(panels, ["wall", "bare", "wall2"]).has(-1)], [3, [-1], false])
	stage.release()
	# neither: nothing changes and the existing warning is given
	panels = {}
	stage = _rs_stage(panels)
	var before: Array = _rs_ids(panels, ["wall", "bare", "keyed", "wall2", "sky", "glass", "std"])
	var log: WarnLog = WarnLog.new()
	OS.add_logger(log)
	scene = _create(good, RM_NONE, stage)
	if h.check("restyle.no_material_layer_made", scene != null):
		scene.set_active(true)
		h.equal("restyle.no_material_changes_nothing", [scene.restyled, scene._restyle_copies.size(),
			_rs_ids(panels, ["wall", "bare", "keyed", "wall2", "sky", "glass", "std"]) == before], [0, 0, true])
		h.check("restyle.no_material_warns", log.count("restyle names no shader material") >= 1)
	OS.remove_logger(log)
	stage.release()


## What a unit-points callback answers: the points to take, or null for "unchanged" ([method XxiScenery.create]).
class UnitReplies extends RefCounted:
	var next: Variant = null
	var asked: int = 0

	func ask() -> Variant:
		asked += 1
		return next


## Z11, the update protocol of the unit points: a null answer keeps the uniforms as they are (but the layer still asks every
## frame), a new array replaces them at most eight inside the deck's rectangle plus its margin, in order, and a count that
## falls zeroes the trailing entries.
static func _unit_p(deck: ShaderMaterial) -> PackedVector4Array:
	var packed: PackedVector4Array = deck.get_shader_parameter("unit_p")
	return packed


func _unit_updates(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var stage: Stage = _stage()
	var replies: UnitReplies = UnitReplies.new()
	var scene: XxiScenery = XxiScenery.create(good, MISSION, stage.scene_root, stage.scenery, replies.ask)
	if not h.check("units.layer_made", scene != null):
		stage.release()
		return
	scene.set_active(true)
	var deck: ShaderMaterial = (scene.get_node("bo146_floor_0_0") as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
	scene.follow(stage.camera, stage.camera.transform)
	h.equal("units.first_null_answer_is_an_empty_set", [replies.asked, deck.get_shader_parameter("unit_n"),
		_unit_p(deck).size()], [1, 0.0, XxiScenery.MAX_UNITS],
		"asked once; nothing to draw, the eight slots zero")
	replies.next = PackedVector2Array([Vector2(2.0, 3.0), Vector2(4.0, 5.0)])
	scene.follow(stage.camera, stage.camera.transform)
	var two: PackedVector4Array = deck.get_shader_parameter("unit_p")
	h.equal("units.new_points_taken", [deck.get_shader_parameter("unit_n"), two[0], two[1], two[2]],
		[2.0, Vector4(2.0, 3.0, 1.0, 0.0), Vector4(4.0, 5.0, 1.0, 0.0), Vector4.ZERO])
	replies.next = null
	replies.asked = 0
	for _frame_no: int in 3:
		scene.follow(stage.camera, stage.camera.transform)
	h.equal("units.null_keeps_the_uniforms", [replies.asked, deck.get_shader_parameter("unit_n"),
		deck.get_shader_parameter("unit_p") == two], [3, 2.0, true], "asked every frame, nothing replaced")
	replies.next = PackedVector2Array([Vector2(2.0, 3.0)])
	scene.follow(stage.camera, stage.camera.transform)
	var one: PackedVector4Array = deck.get_shader_parameter("unit_p")
	h.equal("units.count_falls_trailing_entry_zeroed", [deck.get_shader_parameter("unit_n"), one[0], one[1]],
		[1.0, Vector4(2.0, 3.0, 1.0, 0.0), Vector4.ZERO])
	replies.next = PackedVector2Array()
	scene.follow(stage.camera, stage.camera.transform)
	var none: PackedVector4Array = deck.get_shader_parameter("unit_p")
	h.equal("units.empty_set_zeroes_all", [deck.get_shader_parameter("unit_n"), none[0]], [0.0, Vector4.ZERO],
		"an empty array (not null) is 'no units'")
	replies.next = null
	scene.follow(stage.camera, stage.camera.transform)
	h.equal("units.null_after_empty_stays_empty", deck.get_shader_parameter("unit_n"), 0.0)
	var many: PackedVector2Array = PackedVector2Array([Vector2(40.0, 40.0), Vector2(-30.0, 5.0)])
	for i: int in range(10):
		many.append(Vector2(float(i) * 0.5, 1.0))
	replies.next = many
	scene.follow(stage.camera, stage.camera.transform)
	var capped: PackedVector4Array = deck.get_shader_parameter("unit_p")
	h.equal("units.outside_skipped_and_capped_at_eight_in_order", [deck.get_shader_parameter("unit_n"), capped[0], capped[7]],
		[float(XxiScenery.MAX_UNITS), Vector4(0.0, 1.0, 1.0, 0.0), Vector4(3.5, 1.0, 1.0, 0.0)],
		"two points outside the deck's rectangle plus its margin are skipped; of the ten inside, the first eight")
	stage.release()



# --- 5 sprint 156: the env `env_set` key -------------------------------------------------------------------------------------

## The properties env_set touches, as a flat list for an exact comparison (floats snapped: the properties are 32-bit).
func _es_look(env: Environment) -> Array:
	return [env.glow_enabled, env.glow_blend_mode, snappedf(env.fog_height_density, 0.0001), env.fog_light_color,
		snappedf(env.fog_density, 0.0001), env.fog_enabled, env.sky_rotation]


## Spec env {fog_density, env_set: {glow_enabled, glow_blend_mode, fog_height_density, fog_light_color, no_such_prop,
## sky_rotation}}: the bool, int, float and Color are set (env_set's fog_light_color after fog_density's own), the unknown key
## and the Vector3 are left out (a warning, not an error); off puts every property back to its value before the first switch on
## (fog_light_color included: saved once, before fog_density changed it); on again re-applies; cycles are stable.
func _env_set(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var stage: Stage = _stage()
	stage.env.glow_enabled = false
	stage.env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	stage.env.fog_height_density = 0.01
	stage.env.sky_rotation = Vector3(0.1, 0.0, 0.0)
	var scene: XxiScenery = _create(good, ES_MISSION, stage)
	if not h.check("env_set.layer_made", scene != null):
		stage.release()
		return
	var original: Array = _es_look(stage.env)
	var applied: Array = [true, Environment.GLOW_BLEND_MODE_REPLACE, snappedf(0.05, 0.0001), Color(0.1, 0.4, 0.7),
		snappedf(0.01, 0.0001), true, Vector3(0.1, 0.0, 0.0)]
	scene.set_active(true)
	h.equal("env_set.applied", _es_look(stage.env), applied,
		"bool, int, float and Color set; fog_density's own keys too; the Vector3 sky_rotation left out")
	h.check("env_set.unknown_key_skipped", stage.env.get("no_such_prop") == null,
		"no_such_prop names no property: nothing set, nothing saved")
	h.check("env_set.color_wins_over_fog_color", stage.env.fog_light_color != Color(0.2, 0.17, 0.3),
		"env_set's fog_light_color is applied after fog_density's default colour")
	scene.set_active(false)
	h.equal("env_set.off_restores_every_property", _es_look(stage.env), original,
		"every property back to its original value, fog_light_color included")
	scene.set_active(true)
	h.equal("env_set.on_again_reapplies", _es_look(stage.env), applied)
	var stable: bool = true
	for cycle: int in 3:
		scene.set_active(false)
		stable = stable and _es_look(stage.env) == original
		scene.set_active(true)
		stable = stable and _es_look(stage.env) == applied
	h.check("env_set.cycles_stable", stable, "three more off / on cycles: original and applied each time")
	scene.set_active(false)
	h.equal("env_set.final_off_original", _es_look(stage.env), original)
	stage.release()


# --- 6 sprint 156 r7: the world-normal frost and the occlusion pass's depth-edge normal ---------------------------------

## A lit scene-like panel for `frost`: its shader carries `xxi_frost_floor` (so the param lands on a real uniform).
func _fr_panel(node_name: String, parent: Node3D, defines: PackedStringArray, form_weight: float) -> MeshInstance3D:
	var mi: MeshInstance3D = _rs_panel(node_name, parent, Vector2(1.0, 1.0), defines, form_weight, 4.0)
	var sm: ShaderMaterial = mi.mesh.surface_get_material(0) as ShaderMaterial
	var sh: Shader = Shader.new()
	sh.code = sm.shader.code.replace("uniform float page = 0.0;\n", "uniform float page = 0.0;\nuniform int sampling = 0;\nuniform float xxi_frost_floor = 1.0;\n"
		+ "uniform vec2 xxi_frost_lip = vec2(0.0);\nuniform float xxi_frost_top = 0.0;\n")
	sm.shader = sh
	return mi


## RSA: lit (textured), lit2 (shares lit's material), keyed (masked, lit), unlit (no LIT), sky (form_weight 0), glass
## (translucent), prior (has an override already), std; RSB (a `skip` prefix): skipped (lit).
func _frost(h: TestHarness) -> void:
	var s: Stage = _stage()
	var a: Node3D = _node("RSA@1_1", s.scenery)
	var b: Node3D = _node("RSB@2_2", s.scenery)
	var p: Dictionary[String, MeshInstance3D] = {}
	p["lit"] = _fr_panel("lit", a, PackedStringArray(["#define TEXTURED", "#define LIT"]), 1.0)
	p["lit2"] = MeshInstance3D.new()
	p["lit2"].name = "lit2"
	var q2: QuadMesh = QuadMesh.new()
	q2.surface_set_material(0, p["lit"].mesh.surface_get_material(0))
	p["lit2"].mesh = q2
	a.add_child(p["lit2"])
	p["keyed"] = _fr_panel("keyed", a, PackedStringArray(["#define MASKED", "#define TEXTURED", "#define LIT"]), 1.0)
	p["unlit"] = _fr_panel("unlit", a, PackedStringArray(["#define TEXTURED"]), 1.0)
	p["sky"] = _fr_panel("sky", a, PackedStringArray(["#define TEXTURED", "#define LIT"]), 0.0)
	p["glass"] = _fr_panel("glass", a, PackedStringArray(["#define TRANSLUCENT", "#define LIT"]), 1.0)
	p["prior"] = _fr_panel("prior", a, PackedStringArray(["#define LIT"]), 1.0)
	var prior: ShaderMaterial = (p["prior"].mesh.surface_get_material(0) as ShaderMaterial).duplicate() as ShaderMaterial
	p["prior"].set_surface_override_material(0, prior)
	p["skipped"] = _fr_panel("skipped", b, PackedStringArray(["#define TEXTURED", "#define LIT"]), 1.0)
	var scene: XxiScenery = _create(_root.path_join("good"), FR_MISSION, s)
	if not h.check("frost.layer_made", scene != null):
		s.release()
		return
	scene.set_active(true)
	h.equal("frost.count", [scene.frosted, scene._frost_copies.size(), scene._frost_shaders.size()], [3, 2, 2],
		"lit, lit2 (one copy with lit: one material) and keyed; two face shaders -> two variants")
	var own: ShaderMaterial = p["lit"].mesh.surface_get_material(0) as ShaderMaterial
	var lit: ShaderMaterial = _rs_ov(p, "lit")
	var keyed: ShaderMaterial = _rs_ov(p, "keyed")
	if not h.check("frost.overrides_made", lit != null and keyed != null):
		s.release()
		return
	h.equal("frost.variant_is_own_code_with_the_define", [lit.shader.code == "#define XXI_FROST\n" + own.shader.code,
		keyed.shader.code.begins_with("#define XXI_FROST\n"), own.shader.code.contains("#define XXI_FROST")], [true, true, false],
		"the face's own source with XXI_FROST in front; the own shader untouched")
	h.equal("frost.params_and_own_uniforms", [_rs_f(lit, "xxi_frost_floor"), _rs_f(lit, "page"),
		own.get_shader_parameter(&"xxi_frost_floor") == null], [0.5, 4.0, true],
		"the spec's param on the copy, the face's own page kept, the own material never given the param")
	h.check("frost.shared_material_shares_the_copy", _rs_ov(p, "lit2") == lit, "lit2 draws lit's material: the same copy")
	h.equal("frost.untouched", _rs_ids(p, ["unlit", "sky", "glass", "skipped"]), [-1, -1, -1, -1],
		"not lit, a sky page, translucent, a skip prefix: no override")
	h.check("frost.prior_override_kept", p["prior"].get_surface_override_material(0) == prior,
		"a surface with an override already (a restyle) keeps it")
	var first: Array = _rs_ids(p, ["lit", "lit2", "keyed"])
	scene.set_active(false)
	h.equal("frost.off_restores", _rs_ids(p, ["lit", "lit2", "keyed", "unlit", "skipped"]), [-1, -1, -1, -1, -1])
	h.check("frost.off_keeps_prior", p["prior"].get_surface_override_material(0) == prior)
	own.set_shader_parameter(&"sampling", 2)
	scene.set_active(true)
	h.equal("frost.cached_sampling", lit.get_shader_parameter(&"sampling"), 2)
	h.equal("frost.on_again_same_copies", [_rs_ids(p, ["lit", "lit2", "keyed"]), scene.frosted, scene._frost_copies.size()],
		[first, 3, 2], "the cached copies, no growth")
	scene.set_active(false)
	s.release()
	# a spec without the key: nothing
	var s2: Stage = _stage()
	var a2: Node3D = _node("RSA@1_1", s2.scenery)
	var lone: MeshInstance3D = _fr_panel("lit", a2, PackedStringArray(["#define TEXTURED", "#define LIT"]), 1.0)
	var none: XxiScenery = _create(_root.path_join("good"), ES_MISSION, s2)
	if h.check("frost.none_layer_made", none != null):
		none.set_active(true)
		h.equal("frost.none_count", [none.frosted, lone.get_surface_override_material(0) == null], [0, true],
			"a spec without frost changes no surface")
		none.set_active(false)
	s2.release()


## `no_pass` and `xxi_frost_lip`: low (a 1 x 1 quad, top 0.5 m), high (1 x 2, top 1 m) and wide (2 x 1, top 0.5 m) draw one
## material that has a next pass; hidden (not visible) and grid (under the Lattice) are lit faces never taken.
func _frost_lip(h: TestHarness) -> void:
	var s: Stage = _stage()
	var a: Node3D = _node("RSA@1_1", s.scenery)
	var lit: PackedStringArray = PackedStringArray(["#define TEXTURED", "#define LIT"])
	var p: Dictionary[String, MeshInstance3D] = {}
	p["low"] = _fr_panel("low", a, lit, 1.0)
	var own: ShaderMaterial = p["low"].mesh.surface_get_material(0) as ShaderMaterial
	var pass_mat: ShaderMaterial = ShaderMaterial.new()
	own.next_pass = pass_mat
	for k: String in ["high", "wide"]:
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(1.0, 2.0) if k == "high" else Vector2(2.0, 1.0)
		quad.surface_set_material(0, own)
		p[k] = MeshInstance3D.new()
		p[k].name = k
		p[k].mesh = quad
		a.add_child(p[k])
	p["hidden"] = _fr_panel("hidden", a, lit, 1.0)
	p["hidden"].visible = false
	p["grid"] = _fr_panel("grid", s.lattice, lit, 1.0)
	var scene: XxiScenery = _create(_root.path_join("good"), FRL_MISSION, s)
	if not h.check("frost.lip_layer_made", scene != null):
		s.release()
		return
	scene.set_active(true)
	h.equal("frost.lip_count", [scene.frosted, scene._frost_copies.size()], [3, 2],
		"low and wide share a top (0.5 m): one copy; high (1 m) its own")
	var low: ShaderMaterial = _rs_ov(p, "low")
	var high: ShaderMaterial = _rs_ov(p, "high")
	if not h.check("frost.lip_overrides_made", low != null and high != null):
		scene.set_active(false)
		s.release()
		return
	h.equal("frost.lip_tops", [_rs_f(low, "xxi_frost_top"), _rs_f(high, "xxi_frost_top"), _rs_ov(p, "wide") == low,
		low != high], [0.5, 1.0, true, true], "xxi_frost_top = the mesh's box top; a copy per top")
	h.equal("frost.no_pass", [low.next_pass == null, high.next_pass == null, own.next_pass == pass_mat], [true, true, true],
		"the copies drop the next pass; the own material keeps it")
	h.equal("frost.lip_skips", _rs_ids(p, ["hidden", "grid"]), [-1, -1], "a hidden mesh, a mesh under the Lattice: untouched")
	scene.set_active(false)
	h.equal("frost.lip_off_restores", _rs_ids(p, ["low", "high", "wide"]), [-1, -1, -1])
	s.release()


## The occlusion pass stands in as a quad named XxiContact under the scene root, its shader a copy of the real one.
func _ao_edge(h: TestHarness) -> void:
	var s: Stage = _stage()
	var quad: MeshInstance3D = MeshInstance3D.new()
	quad.name = "XxiContact"
	var mat: ShaderMaterial = ShaderMaterial.new()
	var own: Shader = load("res://game/shaders/xxi_ao.gdshader") as Shader
	mat.shader = own
	quad.material_override = mat
	s.scene_root.add_child(quad)
	var scene: XxiScenery = _create(_root.path_join("good"), AE_MISSION, s)
	if not h.check("ao_edge.layer_made", scene != null):
		s.release()
		return
	scene.set_active(true)
	h.equal("ao_edge.on", [scene.ao_edged, mat.shader != own, mat.shader.code == "#define XXI_AO_EDGE\n" + own.code,
		_rs_f(mat, "radius")], [true, true, true, 0.75], "the variant with the define in front, the param set")
	var variant: Shader = mat.shader
	var saved_n: int = scene._saved.size()
	h.equal("ao_edge.second_call_inert", [scene._ao_edge({}), mat.shader == variant, scene._saved.size()],
		[false, true, saved_n], "the variant already drawn: no second variant, nothing saved twice")
	scene.set_active(false)
	h.equal("ao_edge.off_restores", [mat.shader == own, mat.get_shader_parameter(&"radius")], [true, null],
		"the own shader back, the param back to unset (the shader default)")
	scene.set_active(true)
	h.check("ao_edge.on_again_same_variant", mat.shader == variant and scene.ao_edged, "the cached variant, no recompile")
	scene.set_active(false)
	h.check("ao_edge.real_shader_has_the_block", own.code.contains("#ifdef XXI_AO_EDGE"), "xxi_ao.gdshader carries the edge block")
	s.release()
	# no quad (--xxi-off=ao): nothing, no error
	var s2: Stage = _stage()
	var none: XxiScenery = _create(_root.path_join("good"), AE_MISSION, s2)
	if h.check("ao_edge.no_quad_layer_made", none != null):
		none.set_active(true)
		h.check("ao_edge.no_quad_is_false", not none.ao_edged)
		none.set_active(false)
	s2.release()


# --- 7 sprint 156 r9: offline meshes (`meshes`, glTF binaries) -----------------------------------------------------------

## A spec with one wall box (or a floor-shader decal, `shaded`) and the given `meshes` entries; an empty list leaves the key out.
static func _gl_spec(entries: Array, shaded: bool) -> Dictionary:
	var spec: Dictionary = _good_spec()
	spec["materials"] = {"wall": {"albedo": [0.5, 0.5, 0.55], "rough": 0.8}, "floor": {"shader": "floor.gdshader", "params": {}}}
	if shaded:
		spec["shapes"] = [{"m": "floor", "rings": [[0.01, _square(2.0, 2.0, 6.0, 6.0)]]}]
	else:
		spec["shapes"] = [{"m": "wall", "rings": [[0.0, _square(1.0, 1.0, 3.0, 3.0)], [2.0, _square(1.0, 1.0, 3.0, 3.0)]]}]
	for key: String in ["lights", "env", "hide", "mirror", "units"]:
		var _gone: bool = spec.erase(key)
	if not entries.is_empty():
		spec["meshes"] = entries
	return spec


## The test .glb: [constant GL_PLACE_A] and [constant GL_PLACE_B] (see there), two BoxMesh nodes.
static func _write_glb(path: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = "GlbRoot"
	var a: MeshInstance3D = MeshInstance3D.new()
	a.name = "BoxA"
	a.mesh = BoxMesh.new()
	a.position = GL_PLACE_A
	root.add_child(a)
	var parent: Node3D = Node3D.new()
	parent.name = "Parent"
	parent.position = Vector3(0.0, 2.0, 0.0)
	parent.scale = Vector3(2.0, 2.0, 2.0)
	root.add_child(parent)
	var b: MeshInstance3D = MeshInstance3D.new()
	b.name = "BoxB"
	b.mesh = BoxMesh.new()
	b.position = Vector3(0.0, 0.0, 3.0)
	parent.add_child(b)
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var made: Error = doc.append_from_scene(root, state)
	var _written: Error = doc.write_to_filesystem(state, path) if made == OK else made
	root.free()


## A .glb whose only node is an empty Node3D (no mesh).
static func _write_empty_glb(path: String) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Empty"
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var made: Error = doc.append_from_scene(root, state)
	var _written: Error = doc.write_to_filesystem(state, path) if made == OK else made
	root.free()


## The refusal reason of a mission of the pack (`_missing_file` on its blockout.json).
func _gl_reason(pack: String, sub: String) -> String:
	var dir: String = pack.path_join(sub)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("blockout.json")))
	return XxiScenery._missing_file(DictRead.as_dict(parsed), dir)


## Audit phase 3b: the pack's `*_in.glb` stub: a valid glTF binary with no node and no mesh and a buffer of length 0 (the
## importer refuses it with "Buffer 0 has no data"), made byte by byte.
static func _write_stub_glb(path: String) -> void:
	var made: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if made != OK:
		return
	var json: PackedByteArray = ('{"asset":{"generator":"test","version":"2.0"},"scene":0,"scenes":[{"nodes":[]}],"nodes":[],'
		+ '"meshes":[],"accessors":[],"bufferViews":[],"buffers":[{"byteLength":0}]}').to_utf8_buffer()
	while json.size() % 4 != 0:
		json.append(0x20)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_32(XxiScenery.GLB_MAGIC)
	file.store_32(2)
	file.store_32(12 + 8 + json.size() + 8)
	file.store_32(json.size())
	file.store_32(XxiScenery.GLB_CHUNK_JSON)
	var _stored: bool = file.store_buffer(json)
	file.store_32(0)
	file.store_32(0x004E4942)
	file.close()


## The layer's children made from a glTF file, in name order.
static func _gl_nodes(scene: XxiScenery) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for child: Node in scene.get_children():
		if String(child.name).begins_with("glb156_") and child is MeshInstance3D:
			out.append(child as MeshInstance3D)
	out.sort_custom(func(l: MeshInstance3D, r: MeshInstance3D) -> bool: return String(l.name) < String(r.name))
	return out


## The glTF child standing at `place` (its origin), or null.
static func _gl_at(nodes: Array[MeshInstance3D], place: Vector3) -> MeshInstance3D:
	for mi: MeshInstance3D in nodes:
		if mi.transform.origin.distance_to(place) < 0.0001:
			return mi
	return null


## The layer's own box child (`bo146_`), whose mesh material is the spec's cached one.
static func _bo_material(scene: XxiScenery) -> Material:
	for child: Node in scene.get_children():
		if String(child.name).begins_with("bo146_") and child is MeshInstance3D:
			return (child as MeshInstance3D).mesh.surface_get_material(0)
	return null


func _meshes(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	h.check("meshes.glb_written", FileAccess.file_exists(good.path_join("gl/a.glb")), "the test's own .glb in the pack")
	# refusals: a name that is not .glb (the file is there) and a .glb the pack lacks
	var s0: Stage = _stage()
	var staged: int = s0.scene_root.get_child_count()
	for mission: String in [GL_OBJ, GL_GLTF, GL_GONE]:
		h.check("meshes.refuse" + mission, _create(good, mission, s0) == null, "a .obj, a .gltf and a missing .glb give no layer")
	h.check("meshes.refuse_escape", _create(good, GLE_MISSION, s0) == null, "a .glb outside the mission's folder gives no layer")
	h.equal("meshes.refuse_nothing_attached", s0.scene_root.get_child_count(), staged)
	h.equal("meshes.refuse_reasons", [_gl_reason(good, "glo").contains("'a.obj' is not a .glb"),
		_gl_reason(good, "glg").contains("'a.gltf' is not a .glb"), _gl_reason(good, "glm").contains("gone.glb is missing"),
		_gl_reason(good, "gle").contains("../gl/a.glb is not a relative path"), _gl_reason(good, "gl")], [true, true, true, true, ""],
		"each refusal names its file and why")
	s0.release()
	# a mission without the key: the reference for the same shapes
	var sn: Stage = _stage()
	var none: XxiScenery = _create(good, GLN_MISSION, sn)
	if not h.check("meshes.none_layer_made", none != null):
		sn.release()
		return
	none.set_active(true)
	var base: Dictionary = none.summary()
	h.equal("meshes.none_unchanged", [none.glb_built, _gl_nodes(none).size()], [0, 0],
		"no key: no glb child, glb_built 0")
	h.check("meshes.none_has_its_shape", DictRead.as_int(base["meshes"]) > 0 and none.get_child_count() == DictRead.as_int(base["meshes"]),
		"the box is the only child")
	none.set_active(false)
	sn.release()
	# the standard-material file
	var s: Stage = _stage()
	var scene: XxiScenery = _create(good, GL_MISSION, s)
	if not h.check("meshes.layer_made", scene != null):
		s.release()
		return
	h.equal("meshes.nothing_before_on", [scene.glb_built, _gl_nodes(scene).size()], [0, 0], "built by the first switch on only")
	scene.set_active(true)
	var nodes: Array[MeshInstance3D] = _gl_nodes(scene)
	h.equal("meshes.count", [scene.glb_built, nodes.size()], [2, 2], "two mesh nodes in the file, two children")
	h.equal("meshes.names", [String(nodes[0].name), String(nodes[1].name)] if nodes.size() == 2 else [], ["glb156_0_0", "glb156_0_1"],
		"glb156_<entry>_<n>")
	var a: MeshInstance3D = _gl_at(nodes, GL_PLACE_A)
	var b: MeshInstance3D = _gl_at(nodes, GL_PLACE_B)
	if h.check("meshes.places", a != null and b != null, "the node's own place, and the parent's translation and scale composed"):
		h.check("meshes.composed_scale", b.transform.basis.get_scale().distance_to(Vector3(2.0, 2.0, 2.0)) < 0.0001
			and a.transform.basis.get_scale().distance_to(Vector3.ONE) < 0.0001, "the parent's scale reaches the nested child")
	var wall: Material = _bo_material(scene)
	var sm: Dictionary = scene.summary()
	h.equal("meshes.material_is_the_specs", [wall is StandardMaterial3D, nodes.size() == 2 and nodes[0].material_override == wall
		and nodes[1].material_override == wall], [true, true], "the pack's cached material, shared with the spec's own meshes")
	h.equal("meshes.defaults", [nodes[0].cast_shadow, nodes[0].layers, nodes[1].cast_shadow, nodes[1].layers] if nodes.size() == 2 else [],
		[GeometryInstance3D.SHADOW_CASTING_SETTING_ON, 1, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, 1], "casts and layers default")
	var glb_verts: int = 0
	for mi: MeshInstance3D in nodes:
		var am: ArrayMesh = mi.mesh as ArrayMesh
		if am != null:
			for k: int in am.get_surface_count():
				glb_verts += am.surface_get_array_len(k)
	h.equal("meshes.counted", [DictRead.as_int(sm["meshes"]) - DictRead.as_int(base["meshes"]), DictRead.as_int(sm["verts"]) - DictRead.as_int(base["verts"]) == glb_verts and glb_verts > 0,
		DictRead.as_int(sm["shapes"]) == DictRead.as_int(base["shapes"])], [2, true, true], "meshes_built and verts_built grow by the file's meshes")
	# switch off and on
	var child_count: int = scene.get_child_count()
	scene.set_active(false)
	h.equal("meshes.off_hides", [scene.visible, scene.get_child_count()], [false, child_count], "the layer is hidden, children stay")
	scene.set_active(true)
	h.equal("meshes.on_again_no_rebuild", [scene.visible, scene.glb_built, scene.get_child_count(), _gl_nodes(scene).size(),
		DictRead.as_int(scene.summary()["meshes"])], [true, 2, child_count, 2, DictRead.as_int(sm["meshes"])], "no second build")
	scene.set_active(false)
	s.release()
	# a shader material, casts off, layers 6
	var s2: Stage = _stage()
	var sh: XxiScenery = _create(good, GL2_MISSION, s2)
	if h.check("meshes.shader_layer_made", sh != null):
		sh.set_active(true)
		var sn2: Array[MeshInstance3D] = _gl_nodes(sh)
		var shaded: Material = _bo_material(sh)
		h.equal("meshes.shader_count", [sh.glb_built, sn2.size()], [2, 2])
		h.equal("meshes.shader_material", [shaded is ShaderMaterial, sn2.size() == 2 and sn2[0].material_override == shaded
			and sn2[1].material_override == shaded], [true, true], "a ShaderMaterial from the spec")
		h.equal("meshes.casts_false_and_layers", [sn2[0].cast_shadow, sn2[0].layers, sn2[1].cast_shadow, sn2[1].layers] if sn2.size() == 2 else [],
			[GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 6, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 6], "casts false, layers 6")
		sh.set_active(false)
	s2.release()
	# an entry with an unknown material is skipped
	var s3: Stage = _stage()
	var unknown: XxiScenery = _create(good, GLU_MISSION, s3)
	if h.check("meshes.unknown_layer_made", unknown != null):
		unknown.set_active(true)
		h.equal("meshes.unknown_material_skipped", [unknown.glb_built, _gl_nodes(unknown).size(), unknown.get_child_count()],
			[0, 0, DictRead.as_int(base["meshes"])], "warned, skipped: only the box is there")
		unknown.set_active(false)
	s3.release()
	# entries skipped with a warning: not objects, no material, a file that is no glTF, a file without a mesh
	var s4: Stage = _stage()
	var skipped: XxiScenery = _create(good, GLX_MISSION, s4)
	if h.check("meshes.skipped_layer_made", skipped != null, "bad entries do not refuse the pack"):
		var glx_log: WarnLog = WarnLog.new()
		OS.add_logger(glx_log)
		skipped.set_active(true)
		OS.remove_logger(glx_log)
		# audit R1: the stub is named twice and never warned about (before the fix the second entry said "holds no mesh"); empty.glb
		# (no mesh either) is silent too; bad.glb is named twice and warned about twice (one read, two entries)
		h.equal("meshes.stub_twice_no_warning", [glx_log.count("stub.glb"), glx_log.count("holds no mesh"),
			glx_log.count("empty.glb"), glx_log.count("bad.glb")], [0, 0, 0, 2],
			"stub.glb twice and empty.glb: no warning; bad.glb: two 'cannot be read'")
		h.equal("meshes.skipped_all", [skipped.glb_built, _gl_nodes(skipped).size(), skipped.get_child_count()],
			[0, 0, DictRead.as_int(base["meshes"])], "1, 'x', no m, bad.glb, empty.glb: warned, skipped, only the box")
		# phase 3b: the stub is no error (no importer call, no "Buffer 0 has no data"), read once and kept; a file the importer
		# refuses is remembered with its error and not given to it again
		h.equal("meshes.stub_is_empty_not_failed", [skipped._glb_cache.has("stub.glb"), skipped._glb_failed.has("stub.glb"),
			skipped._glb_failed.has("bad.glb"), skipped._glb_failed.size()], [true, false, true, 1],
			"stub.glb: cached empty; bad.glb: cached failure; nothing else failed")
		h.equal("meshes.stub_answer", [XxiScenery.glb_has_no_mesh(good.path_join("glx/stub.glb")),
			XxiScenery.glb_has_no_mesh(good.path_join("glx/bad.glb")), XxiScenery.glb_has_no_mesh(good.path_join("gl/a.glb")),
			XxiScenery.glb_has_no_mesh(good.path_join("glx/not_there.glb"))], [true, false, false, false],
			"a stub is empty; not a glTF, a file with meshes and a missing file are left to the importer")
		skipped.set_active(false)
	s4.release()


# --- 8 sprint 263: `instances` on a `meshes` entry ------------------------------------------------------------------------

## The layer's MultiMesh children (`glb263_`), in name order.
static func _gl_multis(scene: XxiScenery) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	for child: Node in scene.get_children():
		if String(child.name).begins_with("glb263_") and child is MultiMeshInstance3D:
			out.append(child as MultiMeshInstance3D)
	out.sort_custom(func(l: MultiMeshInstance3D, r: MultiMeshInstance3D) -> bool: return String(l.name) < String(r.name))
	return out


func _instancing(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var s: Stage = _stage()
	var scene: XxiScenery = _create(good, GLI_MISSION, s)
	if not h.check("instances.layer_made", scene != null):
		s.release()
		return
	scene.set_active(true)
	var multis: Array[MultiMeshInstance3D] = _gl_multis(scene)
	h.equal("instances.one_multimesh_per_mesh_node", [scene.glb_built, multis.size(), _gl_nodes(scene).size(), scene.instanced],
		[2, 2, 0, 6], "two mesh nodes in the file: two MultiMeshInstance3D, three usable placements each, no plain copy")
	if multis.size() == 2:
		var counts: Array[int] = [multis[0].multimesh.instance_count, multis[1].multimesh.instance_count]
		h.equal("instances.counts", counts, [3, 3], "the five malformed or out-of-range items are left out")
		var wall: Material = _bo_material(scene)
		h.equal("instances.drawn_like_a_plain_entry", [multis[0].material_override == wall, multis[0].cast_shadow, multis[0].layers,
			multis[0].multimesh.mesh is BoxMesh or multis[0].multimesh.mesh is ArrayMesh],
			[true, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, 1, true])
		# the placements as transforms (the headless renderer keeps no instance buffer, so the layer's own list is read): yaw 90
		# turns (1, 0, 0) to (0, 0, -1); the scale is uniform about the placement
		var places: Array[Transform3D] = scene._instances([[0, 0, 0], [10, 0, 0, 90.0], [0, 5, 0, 0, 2.0]], 0)
		h.check("instances.yaw_and_place", places.size() == 3 and places[0].is_equal_approx(Transform3D.IDENTITY)
			and (places[1] * GL_PLACE_A).distance_to(Vector3(10.0, 0.0, -1.0)) < 0.0001, "yaw 90 about +y, then + (10, 0, 0)")
		h.check("instances.scale", places.size() == 3 and places[2].basis.get_scale().distance_to(Vector3(2.0, 2.0, 2.0)) < 0.0001
			and places[2].origin.distance_to(Vector3(0.0, 5.0, 0.0)) < 0.0001, "uniform scale 2 about the placement")
	var before_children: int = scene.get_child_count()
	scene.set_active(false)
	scene.set_active(true)
	h.equal("instances.not_rebuilt", [scene.get_child_count(), scene.instanced], [before_children, 6])
	scene.set_active(false)
	s.release()
	# a list with nothing usable (or not a list) skips the entry
	var s0: Stage = _stage()
	var empty: XxiScenery = _create(good, GLI0_MISSION, s0)
	if h.check("instances.empty_layer_made", empty != null):
		empty.set_active(true)
		h.equal("instances.nothing_usable", [empty.glb_built, empty.instanced, _gl_nodes(empty).size(), _gl_multis(empty).size()],
			[0, 0, 0, 0], "an empty `instances` and one that is not a list: warned, skipped")
		empty.set_active(false)
	s0.release()
	# the same file named twice is read once: the meshes are shared
	var s1: Stage = _stage()
	var twice: XxiScenery = _create(good, GLD_MISSION, s1)
	if h.check("instances.shared_layer_made", twice != null):
		twice.set_active(true)
		var plain: Array[MeshInstance3D] = _gl_nodes(twice)
		h.equal("instances.shared_count", [twice.glb_built, plain.size(), twice._glb_cache.size()], [4, 4, 1], "four nodes, one file read")
		var by_name: Dictionary[String, MeshInstance3D] = {}
		for mi: MeshInstance3D in plain:
			by_name[String(mi.name)] = mi
		h.check("instances.shared_mesh", by_name.has("glb156_0_0") and by_name.has("glb156_1_2") and by_name["glb156_0_0"].mesh == by_name["glb156_1_2"].mesh
			and by_name["glb156_0_0"].cast_shadow != by_name["glb156_1_2"].cast_shadow, "one mesh resource, each entry's own casts")
		twice.set_active(false)
	s1.release()


# --- 10 sprint 266: the `wet` key ------------------------------------------------------------------------------------------

func _wet_floor(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var s0: Stage = _stage()
	var none: XxiScenery = _create(good, WTN_MISSION, s0)
	none.set_active(true)
	h.check("wet266.off_without_the_key", none.wet_built == 0 and none.get_node_or_null("bo266_wet_0") == null,
		"a spec without `wet` builds no quad, even with a light marked wet")
	none.set_active(false)
	s0.release()
	var s: Stage = _stage()
	var scene: XxiScenery = _create(good, WT_MISSION, s)
	if not h.check("wet266.layer_made", scene != null):
		s.release()
		return
	scene.set_active(true)
	h.equal("wet266.quads", scene.wet_built, 3, "two good listed lamps and the marked light; the one under its floor and the two bad entries left out")
	var q0: MeshInstance3D = scene.get_node_or_null("bo266_wet_0") as MeshInstance3D
	var q2: MeshInstance3D = scene.get_node_or_null("bo266_wet_2") as MeshInstance3D
	if not h.check("wet266.nodes", q0 != null and q2 != null and scene.get_node_or_null("bo266_wet_3") == null):
		scene.set_active(false)
		s.release()
		return
	h.check("wet266.quad_on_the_floor", q0.position.distance_to(Vector3(1.0, 0.52, 2.0)) < 0.0001
		and q2.position.distance_to(Vector3(4.0, 0.52, 6.0)) < 0.0001 and (q0.mesh as PlaneMesh).size == Vector2(8.0, 8.0),
		"%s %s" % [str(q0.position), str(q2.position)])
	var m0: ShaderMaterial = q0.material_override as ShaderMaterial
	var m1: ShaderMaterial = (scene.get_node("bo266_wet_1") as MeshInstance3D).material_override as ShaderMaterial
	var m2: ShaderMaterial = q2.material_override as ShaderMaterial
	var lamp0: Vector3 = m0.get_shader_parameter("lamp")
	var col2: Color = m2.get_shader_parameter("col")
	h.check("wet266.shader_params", lamp0 == Vector3(1.0, 3.0, 2.0)
		and is_equal_approx(DictRead.as_float(m0.get_shader_parameter("gain")), 1.2) and is_equal_approx(DictRead.as_float(m0.get_shader_parameter("ay")), 0.7)
		and is_equal_approx(DictRead.as_float(m2.get_shader_parameter("gain")), 1.2) and col2.is_equal_approx(Color(0.2, 0.8, 1.0)),
		"pack numbers, a lamp's own win; the marked light's position and colour come from the light")
	h.check("wet266.layer_one_no_shadow", q0.layers == 1 and q0.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "drawn by the game camera only")
	h.equal("wet266.flickering", scene._wet_flicks.size(), 1, "only the lamp that names a flicker")
	h.check("wet266.gain_at_t0", is_equal_approx(DictRead.as_float(m1.get_shader_parameter("gain")), 0.8 * XxiLighting.pack_flicker(0.0, 0.5, 6.0, 2)),
		"base x level(0)")
	for _i: int in 60:
		scene._process(1.0 / 60.0)
	h.check("wet266.gain_follows_the_clock", is_equal_approx(DictRead.as_float(m1.get_shader_parameter("gain")),
		0.8 * XxiLighting.pack_flicker(scene._wet_t, 0.5, 6.0, 2)) and absf(scene._wet_t - 1.0) < 0.0001, "t = %.4f" % scene._wet_t)
	scene.set_active(false)
	h.check("wet266.layer_hidden_when_off", not scene.visible, "the quads are children of the layer")
	s.release()


# --- 11 sprint 280: the `wet` cases the first tests missed -------------------------------------------------------------------

## `on: false` leaves the whole key out (a light marked wet too), 20 lamps are cut to [constant XxiScenery.WET_LAMPS_MAX] with one
## warning, `shimmer` drifts the ripple by the render clock (and without it nothing advances), `pos.y` is the ABSOLUTE height (the
## quad is at floor + lift, the shader gets `pos` as given), and numbers given as text are warned about, once each.
func _wet_more(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var so: Stage = _stage()
	var off: XxiScenery = _create(good, WTO_MISSION, so)
	off.set_active(true)
	h.check("wet280.on_false_builds_nothing", off.wet_built == 0 and off.get_node_or_null("bo266_wet_0") == null
		and off._wet_marked.is_empty() and off._wet_mats.is_empty(), "the lamp and the marked light are both left out")
	off.set_active(false)
	so.release()

	var sc: Stage = _stage()
	var log: WarnLog = WarnLog.new()
	OS.add_logger(log)
	var cap: XxiScenery = _create(good, WTC_MISSION, sc)
	cap.set_active(true)
	OS.remove_logger(log)
	h.equal("wet280.cap_built", cap.wet_built, XxiScenery.WET_LAMPS_MAX, "20 lamps given")
	h.check("wet280.cap_nodes", cap.get_node_or_null("bo266_wet_15") != null and cap.get_node_or_null("bo266_wet_16") == null
		and cap._wet_mats.size() == XxiScenery.WET_LAMPS_MAX)
	h.equal("wet280.cap_warns_once", log.count("wet takes at most 16 lamps; 4 left out"), 1)
	cap.set_active(false)
	sc.release()

	var ss: Stage = _stage()
	var shim: XxiScenery = _create(good, WTS_MISSION, ss)
	shim.set_active(true)
	h.check("wet280.shimmer_starts_still", shim._wet_shimmer == 2.0 and shim._wet_flicks.is_empty() and shim._wet_t == 0.0)
	for _i: int in 30:
		shim._process(1.0 / 30.0)
	var ph0: float = DictRead.as_float(shim._wet_mats[0].get_shader_parameter("phase"))
	var ph1: float = DictRead.as_float(shim._wet_mats[1].get_shader_parameter("phase"))
	h.check("wet280.shimmer_follows_the_clock", absf(shim._wet_t - 1.0) < 0.0001 and absf(ph0 - 2.0) < 0.001 and ph0 == ph1,
		"t %.4f, phase %.4f %.4f" % [shim._wet_t, ph0, ph1])
	shim.set_active(false)
	ss.release()

	var sq: Stage = _stage()
	var still: XxiScenery = _create(good, WTQ_MISSION, sq)
	still.set_active(true)
	for _i: int in 30:
		still._process(1.0 / 30.0)
	h.check("wet280.no_shimmer_no_flicker_nothing_moves", still.wet_built == 1 and still._wet_t == 0.0
		and still._wet_mats[0].get_shader_parameter("phase") == null, "the clock is not even advanced")
	still.set_active(false)
	sq.release()

	# pos.y is absolute: floor 0.5 in the WT pack puts the quad at 0.52 and the shader's lamp at the y that was given
	var sa: Stage = _stage()
	var abs_scene: XxiScenery = _create(good, WT_MISSION, sa)
	abs_scene.set_active(true)
	var quad: MeshInstance3D = abs_scene.get_node("bo266_wet_0") as MeshInstance3D
	var lamp_param: Vector3 = (quad.material_override as ShaderMaterial).get_shader_parameter("lamp")
	h.check("wet280.pos_y_is_absolute", is_equal_approx(lamp_param.y, 3.0) and is_equal_approx(quad.position.y, 0.52),
		"lamp y %.3f, quad y %.3f" % [lamp_param.y, quad.position.y])
	abs_scene.set_active(false)
	sa.release()

	var sb: Stage = _stage()
	var wlog: WarnLog = WarnLog.new()
	OS.add_logger(wlog)
	var bad: XxiScenery = _create(good, WTB_MISSION, sb)
	bad.set_active(true)
	OS.remove_logger(wlog)
	h.equal("wet280.text_numbers_warned_once_each", [wlog.count("wet: `gain` is not a number"), wlog.count("wet: `shimmer` is not a number"),
		wlog.count("wet lamp 0: `ay` is not a number"), wlog.count("wet lamp 0: `floor` is not a number"),
		wlog.count("wet lamp 1: ")], [1, 1, 1, 1, 0])
	h.check("wet280.text_numbers_still_build", bad.wet_built == 2 and bad._wet_shimmer == 0.0,
		"the lamps are kept; the number is the pack's or the default, as before")
	bad.set_active(false)
	sb.release()


# --- 12 sprint 280: the flicker is a function of the render clock and the seed, nothing else ---------------------------------

## The energy sequence of a flickering light is the same in two layers fed the same frame deltas (whatever else ran between
## them), and the sequences of two lights differ: by seed alone (the same amp and rate), and as the scene's own lights do.
func _flicker_sequences(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var runs: Array = []
	for pass_no: int in 2:
		var s: Stage = _stage()
		var scene: XxiScenery = _create(good, LF_MISSION, s)
		scene.set_active(true)
		var lamp: OmniLight3D = scene.get_node("bo146_light_0") as OmniLight3D
		var cone: SpotLight3D = scene.get_node("bo146_light_1") as SpotLight3D
		var seq_lamp: Array[float] = [lamp.light_energy / 4.0]
		var seq_cone: Array[float] = [cone.light_energy / 9.0]
		for _i: int in 240:
			scene._process(1.0 / 60.0)
			seq_lamp.append(lamp.light_energy / 4.0)
			seq_cone.append(cone.light_energy / 9.0)
		runs.append([seq_lamp, seq_cone])
		scene.set_active(false)
		s.release()
	var first: Array = runs[0]
	var second: Array = runs[1]
	var lamp_seq: Array = first[0]
	var cone_seq: Array = first[1]
	var same: bool = lamp_seq == DictRead.as_array(second[0]) and cone_seq == DictRead.as_array(second[1])
	h.check("flicker280.same_frames_same_sequence", same, "240 frames, two layers, bit-equal")
	var distinct: int = 0
	var moving: int = 0
	for k: int in lamp_seq.size():
		if lamp_seq[k] != cone_seq[k]:
			distinct += 1
		if k > 0 and lamp_seq[k] != lamp_seq[k - 1]:
			moving += 1
	h.check("flicker280.lights_differ_and_move", distinct > 200 and moving > 200, "differ %d, move %d of %d" % [distinct, moving, lamp_seq.size()])
	# the seed alone: the same amp and rate, interleaved with another lamp's calls, repeats per seed and differs between seeds
	var a_first: Array[float] = []
	var b_seq: Array[float] = []
	for k: int in 300:
		var t: float = float(k) / 60.0
		a_first.append(XxiLighting.pack_flicker(t, 0.5, 8.0, 3))
		b_seq.append(XxiLighting.pack_flicker(t, 0.5, 8.0, 4))
	var a_again: Array[float] = []
	var seed_differs: int = 0
	for k: int in 300:
		a_again.append(XxiLighting.pack_flicker(float(k) / 60.0, 0.5, 8.0, 3))
		if a_first[k] != b_seq[k]:
			seed_differs += 1
	h.check("flicker280.seed_repeats_and_separates", a_again == a_first and seed_differs > 270, "%d of 300 differ by seed" % seed_differs)


# --- 13 sprint 280: warnings for the shaft's silent fallbacks --------------------------------------------------------------------

func _light_warnings(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var s: Stage = _stage()
	var log: WarnLog = WarnLog.new()
	OS.add_logger(log)
	var scene: XxiScenery = _create(good, LB_MISSION, s)
	scene.set_active(true)
	OS.remove_logger(log)
	h.equal("lights280.text_and_pool_warned_once_each", [log.count("shaft 0: `soft` is not a number"), log.count("shaft 0: `range` is not a number"),
		log.count("shaft 0: `pool` is not an object"), log.count("shaft 1 pool: `e` is not a number"), log.count("shaft 2")],
		[1, 1, 1, 1, 0])
	h.check("lights280.fallbacks_unchanged", scene.lights_built == 3 and scene.get_node_or_null("bo263_pool_0") != null
		and scene.get_node_or_null("bo263_pool_1") != null and scene.get_node_or_null("bo263_pool_2") != null,
		"all three shafts still get cone and pool: the warning does not change what is built")
	scene.set_active(false)
	s.release()


# --- 14 sprint 280: `--xxi-off=lights` does not read the mission's light file -----------------------------------------------------

## [method XxiLighting.create] with the same mission and light file: the lamp of the file is added unless `lights` is named in
## `off` (then the file is not found, not read, and adds no lamp, zone or prop).
func _lights_off(h: TestHarness) -> void:
	var dir: String = _root.path_join("lights_off")
	var doc: Dictionary = {"schema": XxiLighting.LIGHTS_SCHEMA, "lamps": [{"name": "arc", "at": [1.0, 3.2, 0.7], "out": [0.0, 0.0, -1.0],
		"intensity": 2.6, "reach": 4.5, "size": 0.09}]}
	_text(dir.path_join(OFFL_MISSION + ".json"), JSON.stringify(doc))
	h.check("off280.file_is_found", XxiLighting.light_file_path(OFFL_MISSION, dir, "") == dir.path_join(OFFL_MISSION + ".json"))
	var quiet: PackedStringArray = PackedStringArray(["materials", "warmup", "fixtures"])
	var counts: Array = []
	for named: bool in [false, true]:
		var off: PackedStringArray = quiet.duplicate()
		if named:
			off.append(XxiLighting.OFF_LIGHTS)
		var parent: Node3D = Node3D.new()
		var scenery: Node3D = Node3D.new()
		var camera: Camera3D = Camera3D.new()
		parent.add_child(scenery)
		parent.add_child(camera)
		var made: XxiLighting = XxiLighting.create(parent, scenery, {}, camera, Environment.new(), Vector3.ZERO, off,
			{"mission": OFFL_MISSION, "lights_dir": dir, "hd_dir": ""})
		counts.append([made.lamps.size(), made.lamps.size() > 0 and made.lamps[0].name == "arc"])
		parent.free()
	h.equal("off280.lights_named_skips_the_file", counts, [[1, true], [0, false]],
		"the file's one lamp is built without `lights` in off, not with it")


# --- 9 sprint 263: a light's `flicker`, the `shaft` type --------------------------------------------------------------------

func _light_flicker(h: TestHarness) -> void:
	var good: String = _root.path_join("good")
	var s: Stage = _stage()
	var scene: XxiScenery = _create(good, LF_MISSION, s)
	if not h.check("lights263.layer_made", scene != null):
		s.release()
		return
	scene.set_active(true)
	h.equal("lights263.entries_built", scene.lights_built, 5, "a shaft that points up still gives its cone; a bad flicker does not refuse the light")
	var lamp: OmniLight3D = scene.get_node("bo146_light_0") as OmniLight3D
	var cone: SpotLight3D = scene.get_node("bo146_light_1") as SpotLight3D
	var pool: OmniLight3D = scene.get_node_or_null("bo263_pool_1") as OmniLight3D
	h.check("lights263.shaft_nodes", lamp != null and cone != null and pool != null
		and scene.get_node_or_null("bo263_pool_2") == null, "the shaft has its pool; the one pointing up has none")
	if lamp == null or cone == null or pool == null:
		s.release()
		return
	h.equal("lights263.shaft_cone", [cone.spot_range, cone.spot_angle, is_equal_approx(cone.spot_angle_attenuation, 0.7)],
		[12.0, 25.0, true], "range and angle as given; soft 1 is the longest fall-off")
	h.check("lights263.shaft_pool_lands_on_the_floor", pool.position.distance_to(Vector3(2.0, 0.5, 2.0)) < 0.0001
		and is_equal_approx(pool.omni_range, maxf(1.5, 6.0 * tan(deg_to_rad(25.0)))), str(pool.position))
	h.equal("lights263.shaft_pool_colour", pool.light_color, Color(1.0, 0.8, 0.5), "the shaft's colour unless the pool names its own")
	h.equal("lights263.flickering_lights", scene._flicks.size(), 3, "the omni, the shaft and its pool; the bad flicker is steady")
	var steady: SpotLight3D = scene.get_node("bo146_light_3") as SpotLight3D
	h.equal("lights263.steady_untouched", steady.light_energy, 5.0, "no flicker, or a refused one: the energy as given")
	# the energy follows the render clock: the level at t = 0 now, at the summed deltas after _process
	h.check("lights263.energy_at_t0", is_equal_approx(lamp.light_energy, 4.0 * XxiLighting.pack_flicker(0.0, 0.5, 8.0, 3))
		and is_equal_approx(cone.light_energy, 9.0 * XxiLighting.pack_flicker(0.0, 0.2, 4.0, 9))
		and is_equal_approx(pool.light_energy, 3.0 * XxiLighting.pack_flicker(0.0, 0.2, 4.0, 9)), "base x level(0)")
	var t: float = 0.0
	for _i: int in 90:
		scene._process(1.0 / 60.0)
		t += 1.0 / 60.0
	h.check("lights263.energy_follows_the_clock", is_equal_approx(lamp.light_energy, 4.0 * XxiLighting.pack_flicker(scene._flick_t, 0.5, 8.0, 3))
		and absf(scene._flick_t - t) < 0.0001 and steady.light_energy == 5.0, "t = %.4f" % scene._flick_t)
	# the same frames give the same energies (no random generator, no wall clock)
	var s2: Stage = _stage()
	var again: XxiScenery = _create(good, LF_MISSION, s2)
	again.set_active(true)
	for _i: int in 90:
		again._process(1.0 / 60.0)
	var lamp2: OmniLight3D = again.get_node("bo146_light_0") as OmniLight3D
	h.check("lights263.repeatable", lamp2.light_energy == lamp.light_energy, "same deltas, same energy")
	again.set_active(false)
	s2.release()
	scene.set_active(false)
	s.release()


## Audit phase 3b: the pack's pictures are read once per path and treatment (R1: no whole-file hash), the policy's uniforms are block-compressed
## (the colour maps with the sRGB source), a bounce or grey map is kept as read, a missing file is refused by name.
func _texture_sharing(h: TestHarness) -> void:
	var dir: String = _root.path_join("share")
	var _made: Error = DirAccess.make_dir_recursive_absolute(dir)
	var paint: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
	paint.fill(Color8(90, 60, 30))
	var _a: Error = paint.save_png(dir.path_join("t_paint.png"))
	var _b: Error = paint.save_png(dir.path_join("t_paint_copy.png"))
	var scene: XxiScenery = XxiScenery.new()
	var first: Texture2D = scene._texture(dir.path_join("t_paint.png"), XxiScenery.compress_for("t_paint"))
	var again: Texture2D = scene._texture(dir.path_join("t_paint.png"), XxiScenery.compress_for("t_paint"))
	var copy: Texture2D = scene._texture(dir.path_join("t_paint_copy.png"), XxiScenery.compress_for("t_paint"))
	var raw: Texture2D = scene._texture(dir.path_join("t_paint.png"), XxiScenery.compress_for("bnc"))
	var stats: Dictionary = scene.texture_stats()
	h.check("share.same_path_one_texture", first != null and first == again and copy != null and copy != first
		and raw != null and raw != first, "%s" % str(stats))
	h.equal("share.counts", [stats.get("loads"), stats.get("hits"), stats.get("compressed")], [3, 1, 2])
	# a grey picture asked to be compressed is kept as read, with a named warning (audit R1)
	var grey: Image = Image.create_empty(8, 8, false, Image.FORMAT_L8)
	var _g: Error = grey.save_png(dir.path_join("msk_grey.png"))
	var warn_log: WarnLog = WarnLog.new()
	OS.add_logger(warn_log)
	var grey_tex: Texture2D = scene._texture(dir.path_join("msk_grey.png"), XxiScenery.compress_for("msk"))
	OS.remove_logger(warn_log)
	h.check("share.grey_kept_with_named_warning", grey_tex != null and warn_log.count("msk_grey.png") == 1
		and DictRead.as_int(scene.texture_stats().get("compressed")) == 2, str(warn_log.texts))
	h.equal("share.policy", [XxiScenery.compress_for("t_paint"), XxiScenery.compress_for("t_paint_n"),
		XxiScenery.compress_for("msk"), XxiScenery.compress_for("bnc"), XxiScenery.compress_for("baked_mul"),
		XxiScenery.compress_for("")], [Image.COMPRESS_SOURCE_SRGB, Image.COMPRESS_SOURCE_GENERIC,
		Image.COMPRESS_SOURCE_GENERIC, -1, -1, -1])
	h.check("share.missing_refused", scene._texture(dir.path_join("gone.png")) == null)
	scene.free()
	_prebuilt_pictures(h, dir)


## Audit phase 3c: a picture the pack holds as its prebuilt `<name>.dds` is found when the descriptor still names `<name>.png`, draws the very
## texels the loader's own compression of the PNG makes, counts as prebuilt, and an unusable DDS (not block-compressed, no mipmaps, wrong
## treatment) is refused or loudly decompressed by name. A pack without DDS files behaves as before (the tests above).
func _prebuilt_pictures(h: TestHarness, dir: String) -> void:
	var wave: Image = Image.create_empty(32, 16, false, Image.FORMAT_RGBA8)
	for y: int in 16:
		for x: int in 32:
			wave.set_pixel(x, y, Color8(x * 8, y * 15, (x + y) * 5, 255 - x * 3))
	var _w: Error = wave.save_png(dir.path_join("pre_a.png"))
	var _w2: Error = wave.save_png(dir.path_join("pre_b.png"))
	var problems: PackedStringArray = PackedStringArray()
	var made: Image = XxiScenery.texture_image(dir.path_join("pre_a.png"), Image.COMPRESS_SOURCE_SRGB, problems)
	h.check("prebuilt.image_is_the_loaders_compression", made != null and made.is_compressed() and made.has_mipmaps() and problems.is_empty(),
		"%s" % str(problems))
	var saved: Error = made.save_dds(dir.path_join("pre_a.dds"))
	var _remove: Error = DirAccess.remove_absolute(dir.path_join("pre_a.png"))
	h.check("prebuilt.file_found_by_the_png_name", saved == OK and XxiScenery.picture_file(dir.path_join("pre_a.png")) == dir.path_join("pre_a.dds")
		and XxiScenery.picture_file(dir.path_join("pre_b.png")) == dir.path_join("pre_b.png")
		and XxiScenery.picture_file(dir.path_join("pre_none.png")).is_empty())
	var scene: XxiScenery = XxiScenery.new()
	var warn_log: WarnLog = WarnLog.new()
	OS.add_logger(warn_log)
	var prebuilt: Texture2D = scene._texture(dir.path_join("pre_a.png"), Image.COMPRESS_SOURCE_SRGB)
	var runtime: Texture2D = scene._texture(dir.path_join("pre_b.png"), Image.COMPRESS_SOURCE_SRGB)
	OS.remove_logger(warn_log)
	h.check("prebuilt.texels_identical_to_runtime_compression", prebuilt != null and runtime != null
		and prebuilt.get_image().get_data() == runtime.get_image().get_data()
		and prebuilt.get_image().get_format() == runtime.get_image().get_format()
		and prebuilt.get_image().get_mipmap_count() == runtime.get_image().get_mipmap_count() and warn_log.texts.is_empty(), str(warn_log.texts))
	h.equal("prebuilt.counts", [scene.texture_stats().get("loads"), scene.texture_stats().get("compressed"), scene.texture_stats().get("prebuilt")],
		[2, 1, 1])
	# a DDS asked for as read (an uncompressed uniform) is decompressed with a named warning; one without mipmaps or uncompressed is refused
	var warn_log2: WarnLog = WarnLog.new()
	OS.add_logger(warn_log2)
	var as_read: Texture2D = scene._texture(dir.path_join("pre_a.png"), -1)
	OS.remove_logger(warn_log2)
	h.check("prebuilt.read_as_read_is_loud", as_read != null and not as_read.get_image().is_compressed() and warn_log2.count("pre_a.dds") == 1,
		str(warn_log2.texts))
	var flat: Image = wave.duplicate()
	var _s: Error = flat.save_dds(dir.path_join("pre_flat.dds"))
	var no_mips: Image = wave.duplicate()
	var _c: Error = no_mips.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)
	var _s2: Error = no_mips.save_dds(dir.path_join("pre_nomips.dds"))
	var bad_log: PackedStringArray = PackedStringArray()
	h.check("prebuilt.refused_by_name", XxiScenery.texture_image(dir.path_join("pre_flat.dds"), 0, bad_log) == null and not bad_log.is_empty()
		and bad_log[0].contains("pre_flat.dds") and XxiScenery.texture_image(dir.path_join("pre_nomips.dds"), 0, bad_log) == null,
		str(bad_log))
	# the pack's pre-check of a mission's files accepts a `tex:` picture the pack holds as its prebuilt .dds, still refuses a missing one and a missing shader
	var shader_file: FileAccess = FileAccess.open(dir.path_join("pre.gdshader"), FileAccess.WRITE)
	shader_file.store_string("shader_type spatial;\n")
	shader_file.close()
	var spec: Dictionary = {"materials": {"m": {"shader": "pre.gdshader", "params": {"t": "tex:pre_a.png"}}}}
	h.equal("prebuilt.precheck_accepts_the_dds", XxiScenery._missing_file(spec, dir), "")
	spec["materials"]["m"]["params"]["t"] = "tex:pre_none.png"
	h.check("prebuilt.precheck_refuses_a_missing_picture", XxiScenery._missing_file(spec, dir).contains("pre_none.png is missing"))
	spec["materials"]["m"] = {"shader": "pre_gone.gdshader", "params": {}}
	h.check("prebuilt.precheck_refuses_a_missing_shader_even_with_a_dds_name", XxiScenery._missing_file(spec, dir).contains("pre_gone.gdshader is missing"))
	scene.free()
