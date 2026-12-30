extends Node3D

## Sprint 146 turn-on: a mission's hall dressed as a block-out scene -- the Mokra "wet night hall" look -- drawn over the
## 1997 mission as presentation only. The harness `cap146.gd --blockout146=<spec>` proved the look in qa/sprint146; this
## is the same code as runtime. A pack (`--xxi-scenery=DIR`) names, per mission, a folder with one `blockout.json` (the
## harness format of qa/sprint146/SPEC.md) and every file it names (shaders, `tex:` pictures). The spec's shapes are
## extruded rings (walls, crates, decals), grouped per material and per chunk, plus its lights, its environment
## (ambient, exposure, fog, the sun's weight and colour), the scenery nodes it hides, a rain layer and a planar mirror
## for the wet floor.
##
## Rules this layer keeps (qa/sprint146/turnon/DESIGN.md):
## * Taken only with `--hd` and only while the preset draws shadows (ENHANCED); `--xxi-off=scenery` leaves it out. At
##   any other preset it is never built, so the picture is the 1997 one by construction.
## * Presentation only: nothing here reaches the world, a save, the RNG or the canonical hash. The only reads of the
##   game are the camera, the shown units' node positions (a [Callable] main hands over) and the environment, sun and
##   scenery nodes under the scene root it is given.
## * Switching off puts back every property it changed (ambient, exposure, fog, the sun, hidden nodes and lamps) and
##   hides its meshes, rain and mirror; switching on again re-applies. The first switch on builds.
## * Port fidelity: the same shapes, materials, lights, environment and mirror as the harness's `_blockout146`, so the
##   same pixels. The differences are the scene root limiting every search, textures and shaders loaded once per file,
##   and one summary line. A spec key only the harness understands (`seg_ss`) is warned about and ignored.
##
## No `class_name`: main preloads it ([code]const XxiScenery = preload("res://game/xxi_scenery.gd")[/code]), so a
## build needs no class cache refresh.

const Self: GDScript = preload("res://game/xxi_scenery.gd")

const ARG: String = "--xxi-scenery="
## The part of `--xxi-off=` that leaves this layer out (also in [constant XxiLighting.OFF_PARTS]).
const OFF_NAME: String = "scenery"
const PACK_FILE: String = "scenery.json"
## Audit phase 3b: the glTF binary container ([method glb_has_no_mesh]): magic "glTF", the JSON chunk type "JSON", and the
## most JSON bytes read to decide a file holds no mesh.
const GLB_MAGIC: int = 0x46546C67
const GLB_CHUNK_JSON: int = 0x4E4F534A
const GLB_JSON_MAX: int = 1048576
## The extension of a prebuilt mesh file ([method _prebuilt_nodes]).
const PREBUILT_MESH: String = "res"
const SPEC_FILE: String = "blockout.json"
const SCHEMA: String = "xxi.scenery/1"
## Sprint 177: the optional `scenery.json` object `world_sets`: world set name (A00..I00) -> a folder of the pack, for a mission
## of that world set the pack's `missions` does not list. One folder then restyles every such mission of the world; a
## mission's own entry always wins, and a pack without the key behaves exactly as before.
const WORLD_SETS_KEY: String = "world_sets"
## The units the deck shader draws key shadows and contact occlusion for: `uniform vec4 unit_p[8]` in the floor shader
## (qa/sprint146 `floor146_w5.gdshader`). A ninth unit inside the hall is left out of it.
const MAX_UNITS: int = 8
## How far outside the deck's rectangle (metres) a unit still counts for the shader's key shadow, as the harness had it.
const UNIT_MARGIN_M: float = 3.0
## Sprint 263: the most placements one `meshes` entry's `instances` may list.
const INSTANCES_MAX: int = 100000
## Sprint 266: the wet-floor lamp streaks of the optional `wet` key ([method _wet]): the shader, the most lamps one mission may
## give it (each is one floor quad), and the quad's default lift over the floor plane (metres).
const WET_SHADER: String = "res://game/shaders/xxi_wet_streak.gdshader"
const WET_LAMPS_MAX: int = 16
const WET_LIFT_M: float = 0.02
## The float uniforms of the streak shader a pack may set in `wet` (a lamp entry may override each): key = uniform name.
const WET_KEYS: Array[String] = ["gain", "reach", "d0", "ax", "ay", "core", "sheen", "dash", "rip", "rip_f", "rip_l", "wet_s", "wet_lo",
	"wet_hi", "wet_base", "pool", "pool_r", "sat", "tile", "tile_k", "tile_gap", "tile_ox", "tile_oz"]


## One mesh's vertex arrays while the shapes are extruded.
class Acc extends RefCounted:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	## UV = edge-distance coordinates in metres (side quad: across, up; cap: distance to the ring edge),
	## UV2 = the quad's (width, height) or (-1, -1) on a cap (UV.x is then the edge distance itself); a soft edge
	## (faces within 25 degrees) is pushed 1000 m away. COLOR.r = the shape's random value (`srand`).
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var col: PackedColorArray = PackedColorArray()
	var cur_srand: float = 0.5


## Sprint 263: one light of the spec whose energy follows a pack's `flicker` ([method XxiLighting.pack_flicker]).
class Flick extends RefCounted:
	var light: Light3D = null
	var base: float = 0.0
	var amp: float = 0.0
	var rate: float = 0.0
	var seed_value: int = 0


## Sprint 266: one wet-floor streak whose gain follows a pack's `flicker` (the light file's lamp rule, [method XxiLighting.pack_flicker]).
class WetFlick extends RefCounted:
	var mat: ShaderMaterial = null
	var base: float = 0.0
	var amp: float = 0.0
	var rate: float = 0.0
	var seed_value: int = 0


## Whether the layer is drawn now (the preset's answer, [method set_active]).
var active: bool = false
## What the first switch on built: shapes extruded, meshes, vertices, lights, scenery nodes hidden, old lamps put out.
var shapes_built: int = 0
var meshes_built: int = 0
var verts_built: int = 0
var lights_built: int = 0
var hidden_nodes: int = 0
var lamps_off: int = 0
## Phase 4b (`--xxi-tone`): true while a named tone curve owns the Environment's tonemap ([XxiTone]); the pack's
## `exposure` and `tonemap_*` env_set keys are then left alone. Set by the caller before [method set_active].
var tone_locked: bool = false
## Phase 4b: true when this mission's pack names a `tonemap_*` curve of its own in an `env_set` (the A00 packs: ACES, white 4),
## which is the sign it was lit for a curve with a toe of its own. Read only under [member tone_locked], where those keys are
## skipped; a pack without one was lit for the plain Linear curve, which has no toe, and takes the tone fill ([XxiLighting]).
var pack_tonemap: bool = false

var _spec: Dictionary = {}
var _dir: String = ""
var _mission: String = ""
var _scene_root: Node3D = null
var _scenery: Node3D = null
var _unit_points: Callable = Callable()
var _built: bool = false
var _tex_cache: Dictionary[String, Texture2D] = {}  ## by `path|compress`
## The pictures [method _decode_textures] read ahead on the worker threads, by the same key: [Image or null, PackedStringArray of
## problems]. Emptied as [method _texture] takes them.
var _decoded: Dictionary[String, Array] = {}
## The reading [method read_ahead] started: the picture jobs [file, compress, Image, problems], their keys, the task.
var _reading: bool = false
var _jobs: Array[Array] = []
var _job_keys: PackedStringArray = PackedStringArray()
var _decode_task: int = -1
## The prebuilt mesh files [method _request_prebuilt] asked of the loader threads and nobody has taken yet.
var _requested: Dictionary[String, bool] = {}
var _shader_cache: Dictionary[String, Shader] = {}
## Entries {"obj": Object, <property>: <original value>}: what [method _restore] puts back.
var _saved: Array[Dictionary] = []
var _rain_layer: CanvasLayer = null
var _rain_rect: ColorRect = null
## W8: the rain fades out with the camera's height (env rain fade_h0/fade_h1 in m; the overview camera sees no streaks).
var _rain_fade: bool = false
## The old lamps switched off (env `kill_old_lights`): XxiLighting hands its `Shadow*` light pool to the lamps nearest
## the camera's focus and sets their `visible` anew when the focus moves, so [method _lamps_keep_dark] darkens, every
## frame, the pool lights standing inside the hall (`hide.rect` plus 2 m; no rect: all of them) and [method _restore]
## lights again the ones it darkened that still stand there.
var _kill_lamps: bool = false
var _lamp_rect: Rect2 = Rect2()
var _shadow_lights: Array = []
var _lamps_dark: Array = []
## The window and view sizes the rain and the mirror viewports were sized for ([method _follow_window_size]).
var _win_size: Vector2i = Vector2i.ZERO
var _render_size: Vector2 = Vector2.ZERO
var _mir_div: float = 2.0
var _mire_div: float = 4.0
var _mirb_div: float = 2.0
var _mirb_rect: ColorRect = null

# The planar mirror of the puddles (`mirror`): a SubViewport at 1/div of the game view whose camera is the game camera
# mirrored under the deck (y = plane_y; basis (M x, -M y, M z) keeps it a rotation, so the frustum's vertical offset
# flips); the deck shader samples it at the mirror camera's projection of the deck point (`mir_vp`, per frame).
var _mir: SubViewport = null
var _mircam: Camera3D = null
var _mir_mats: Array[ShaderMaterial] = []
var _mir_y: float = 0.0
var _mir_every: int = 1
var _mir_static: int = 0
var _mir_since: int = 0
var _mir_was_moving: bool = true
var _mir_last: Transform3D = Transform3D()
var _mir_lastfov: float = 0.0
var _mir_lastsize: float = 0.0
var _frame_n: int = 0
var _redraw_now: bool = false
var _was_hidden: bool = false
## The wet sheen's streaks: `mirror.blur`, a small SubViewport drawing a canvas shader over the mirror's texture; the
## mirror viewport is its child, so the RenderingServer draws the mirror first and the blur after it in the same frame.
var _mirb: SubViewport = null
## The streaks' emitter-only mirror (`mirror.emit`) and its camera (follows the mirror camera).
var _mire: SubViewport = null
var _mirecam: Camera3D = null
## Materials that draw the units' key shadows and contact occlusion: unit_p[8] = (x, z, 1, 0), unit_n.
var _unit_mats: Array[ShaderMaterial] = []
var _unit_shader_points: PackedVector4Array = PackedVector4Array()
var _unit_rect: Rect2 = Rect2()
## W8 (env `sky_unfog`): the fog-free copies of the 1997 sky / skyline panel materials, by the original's instance id
## (made once, reused when the look is switched on again).
var _sky_copies: Dictionary[int, ShaderMaterial] = {}
## How many panel surfaces [method _sky_unfog] gave a fog-free copy (0 without `sky_unfog`).
var sky_unfogged: int = 0
## W8 (env `far_off_h`, m): at or above this camera height the 1997 picture is put back (the look restored, its meshes,
## rain and mirror off) and the look comes back below it: the overview keeps today's plan. 0 = never.
var far_off_h: float = 0.0
## Back down only this far below far_off_h: a camera gliding at the threshold does not flip the look every frame (one zoom
## notch is 15 % of the distance, ~9 m at 60 m, so a single notch still crosses both ways).
const FAR_HYST_M: float = 5.0
var _far_off: bool = false
## Sprint 156 (spec `restyle`): how many 1997 scenery surfaces draw with the look's material ([method _restyle]), and the
## copies made for them, by the original material and the mesh's own box (made once, reused when the look comes back).
var restyled: int = 0
var _restyle_copies: Dictionary[String, ShaderMaterial] = {}
## How many 1997 additive card surfaces [method _beams] replaced.
var beamed: int = 0
## Sprint 156 r7 (spec `frost`): how many scenery surfaces draw with the world-normal frost ([method _frost]); the
## variants of the scene shaders (XXI_FROST defined; the occlusion pass's XXI_AO_EDGE one too) by the own shader's id,
## and the copies by the face material's id (and the mesh's top, with `xxi_frost_lip`).
var frosted: int = 0
var _frost_shaders: Dictionary[int, Shader] = {}
var _frost_copies: Dictionary[String, ShaderMaterial] = {}
## Sprint 156 r7 (spec `ao_edge`): whether the XXI occlusion pass draws with its depth-edge normal ([method _ao_edge]).
var ao_edged: bool = false
## Sprint 156 r9 (spec `meshes`): how many mesh nodes the pack's glTF binaries gave the layer ([method _glb_meshes]).
var glb_built: int = 0
## How many .glb files the layer took from their prebuilt mesh file ([method _prebuilt_nodes]).
var prebuilt_meshes: int = 0
## Sprint 263: the instances the `meshes` entries with `instances` drew (one MultiMesh per mesh node of the file), the .glb
## files read so far (as [Mesh], [Transform3D] pairs per file: a file listed twice is read once) and the lights that flicker.
var instanced: int = 0
var _glb_cache: Dictionary[String, Array] = {}
## Audit phase 3b: the files whose read failed, with Godot's error code: a failure is read once, not on every entry that
## names the file (the importer prints an error each time).
var _glb_failed: Dictionary[String, int] = {}
## Audit R1: the files that are a valid glTF with no mesh (the stubs): a second entry naming one answers `empty` again, so the
## "holds no mesh" warning is given for a file that is not a stub only.
var _glb_empty: Dictionary[String, bool] = {}
var _flicks: Array[Flick] = []
var _flick_t: float = 0.0
## Sprint 266 (spec `wet`): how many wet-floor streak quads were built, the spec lights marked `"wet": true` (collected while
## [method _lights] runs), the streaks that flicker, their shared materials' shimmer speed and the layer's render clock for both.
var wet_built: int = 0
var _wet_marked: Array[Dictionary] = []
var _wet_flicks: Array[WetFlick] = []
var _wet_mats: Array[ShaderMaterial] = []
var _wet_shimmer: float = 0.0
var _wet_t: float = 0.0
## Sprint 169 (restyle `band`): how many 1997 scenery meshes draw split in two by the height band ([method _band_slots]):
## the faces in the band take the look, the rest keep their own material. The split meshes and the surface each look
## surface went to, by the original mesh, its place, the band and the surfaces asked for (made once, reused when the look
## comes back).
var band_split: int = 0
var _band_meshes: Dictionary[String, Dictionary] = {}


# --- the switch and the pack ----------------------------------------------------------------------------------------

## The validated pack folder of `--xxi-scenery=DIR`, or "": no argument, no `--hd` (warned), `--xxi-off=scenery`, or a
## pack whose `scenery.json` cannot be read (warned). One `print` line when it is taken.
static func pack_from_args(args: PackedStringArray, hd_dir: String) -> String:
	var dir: String = ""
	for arg: String in args:
		if arg.begins_with(ARG):
			dir = arg.substr(ARG.length())
	if dir.is_empty():
		return ""
	if hd_dir.is_empty():
		push_warning("xxi: --xxi-scenery needs --hd; ignored")
		return ""
	if DictRead.to_strings(XxiLighting.parse_off(args)["off"]).has(OFF_NAME):
		return ""
	var read: Dictionary = _read_json(dir.path_join(PACK_FILE))
	if not DictRead.as_string(read["error"]).is_empty():
		push_warning("xxi: --xxi-scenery=%s: %s; ignored" % [dir, DictRead.as_string(read["error"])])
		return ""
	var doc: Dictionary = DictRead.as_dict(read["data"])
	if _str(doc.get("schema", ""), "") != SCHEMA:
		push_warning("xxi: --xxi-scenery=%s: %s schema is not %s; ignored" % [dir, PACK_FILE, SCHEMA])
		return ""
	if typeof(doc.get("missions", null)) != TYPE_DICTIONARY:
		push_warning("xxi: --xxi-scenery=%s: %s has no missions object; ignored" % [dir, PACK_FILE])
		return ""
	var missions: Dictionary = DictRead.as_dict(doc["missions"])
	print("xxi: --xxi-scenery: the block-out hall look of %d mission(s) from %s" % [missions.size(), dir])
	var worlds: Dictionary = DictRead.as_dict(doc.get(WORLD_SETS_KEY, {}))
	if not worlds.is_empty():
		print("xxi: --xxi-scenery: and of every other mission of %d world set(s): %s" % [worlds.size(), ", ".join(PackedStringArray(worlds.keys()))])
	return dir


## The scenery of `mission` from the pack at `pack_dir`, under `scene_root` (not yet drawn: [method set_active] builds
## it), or null: silently when the mission is not in the pack, with a warning naming the cause when its spec cannot be
## read or names a file the pack lacks. `scenery` is the 1997 mission's scenery node (some of its nodes are hidden
## while the look is on); `unit_points` answers the shown units' (x, z) as a PackedVector2Array, or null when unchanged.
static func create(pack_dir: String, mission: String, scene_root: Node3D, scenery: Node3D,
		unit_points: Callable, world_set: String = "") -> Self:
	var scene: Self = open(pack_dir, mission, world_set)
	if scene != null:
		scene.attach(scene_root, scenery, unit_points)
	return scene


## The first half of [method create]: the mission's spec read and checked, the node not yet in any tree. The caller must
## [method attach] it (or free it).
static func open(pack_dir: String, mission: String, world_set: String = "") -> Self:
	var read: Dictionary = _read_json(pack_dir.path_join(PACK_FILE))
	if not DictRead.as_string(read["error"]).is_empty():
		push_warning("xxi: --xxi-scenery: %s" % DictRead.as_string(read["error"]))
		return null
	var missions: Dictionary = _dict(DictRead.as_dict(read["data"]), "missions")
	var sub: Variant = null
	if missions.has(mission):
		sub = missions[mission]
	else:
		# Sprint 177: no entry of its own -- the folder of the mission's world set, if the pack names one.
		var worlds: Dictionary = _dict(DictRead.as_dict(read["data"]), WORLD_SETS_KEY)
		if world_set.is_empty() or not worlds.has(world_set):
			return null
		sub = worlds[world_set]
	if typeof(sub) != TYPE_STRING or not _safe_relative(DictRead.as_string(sub)):
		push_warning("xxi: --xxi-scenery: %s names the folder %s, which is not a relative folder of the pack; refused" % [
			mission, str(sub)])
		return null
	var dir: String = pack_dir.path_join(DictRead.as_string(sub))
	var spec_read: Dictionary = _read_json(dir.path_join(SPEC_FILE))
	if not DictRead.as_string(spec_read["error"]).is_empty():
		push_warning("xxi: --xxi-scenery: %s: %s; refused" % [mission, DictRead.as_string(spec_read["error"])])
		return null
	var spec: Dictionary = DictRead.as_dict(spec_read["data"])
	var why: String = _missing_file(spec, dir)
	if not why.is_empty():
		push_warning("xxi: --xxi-scenery: %s: %s; refused" % [mission, why])
		return null
	var scene: Self = new()
	scene.name = "XxiScenery"
	scene._spec = spec
	scene._dir = dir
	scene._mission = mission
	return scene


## The second half of [method create]: the opened node put under `scene_root`.
func attach(scene_root: Node3D, scenery: Node3D, unit_points: Callable) -> void:
	_scene_root = scene_root
	_scenery = scenery
	_unit_points = unit_points
	scene_root.add_child(self)


## Starts reading the prebuilt meshes and the pictures on the worker threads, so that the first [method set_active] finds
## them read: called by main.gd before it builds the 1997 scene (about 1 s on one thread). Only for a caller that goes on
## to draw the layer: [method _build] takes what was started.
func read_ahead() -> void:
	if _reading or _built:
		return
	_reading = true
	_request_prebuilt(_arr(_spec, "meshes"))
	_start_decode(_dict(_spec, "materials"))


## Draw the layer (the first `true` builds it and puts the look on) or put the 1997 picture back exactly (every saved
## property, the meshes, rain and mirror off). Idempotent.
func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	if on:
		if not _built:
			_build()
		else:
			_apply_look()
			if _mir != null:
				_set_mirror_updating(true)
		visible = true
		if _rain_layer != null:
			_rain_layer.visible = _scene_root.is_visible_in_tree()
	else:
		_restore()
		_far_off = false
		visible = false
		if _rain_layer != null:
			_rain_layer.visible = false
		if _mir != null:
			_set_mirror_updating(false)


## What the first switch on built, for the log and the tests.
func summary() -> Dictionary:
	return {"shapes": shapes_built, "meshes": meshes_built, "verts": verts_built, "lights": lights_built,
		"hid": hidden_nodes, "lamps_off": lamps_off}


## Per frame while drawn: the rain layer follows the scene's visibility, the mirror follows the camera, the units'
## places go to the deck. A scene hidden behind a menu does none of it.
func _process(delta: float) -> void:
	if not active or _scene_root == null:
		return
	var shown_now: bool = _scene_root.is_visible_in_tree()
	if _rain_layer != null:
		_rain_layer.visible = shown_now and not _far_off
	if not shown_now:
		# behind a menu the mirror viewports draw nothing
		if _mir != null and _mir.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_set_mirror_updating(false)
		_was_hidden = true
		return
	if _was_hidden:
		_was_hidden = false
		_redraw_now = true
		if _mir != null and not _far_off:
			_set_mirror_updating(true)
	var mc: Camera3D = _window().get_camera_3d()
	if far_off_h > 0.0 and mc != null and _far_switch(mc.global_position.y >= far_off_h - (FAR_HYST_M if _far_off else 0.0)):
		return
	if _kill_lamps:
		_lamps_keep_dark(false)
	if not _flicks.is_empty():
		_flick_t += delta
		for fl: Flick in _flicks:
			fl.light.light_energy = fl.base * XxiLighting.pack_flicker(_flick_t, fl.amp, fl.rate, fl.seed_value)
	if wet_built > 0:
		_wet_follow(delta)
	_follow_window_size()
	if mc != null:
		follow(mc, mc.global_transform)
		if _rain_fade and _rain_rect != null:
			(_rain_rect.material as ShaderMaterial).set_shader_parameter("cam_h", mc.global_position.y)


## W8: the far switch (env `far_off_h`). `far`: the camera is at or above it. Crossing up puts the 1997 picture back
## (the switch-off's [method _restore], meshes, rain and mirror off); crossing down applies the look again. True while
## the 1997 picture is shown (the frame's look work is skipped). `active` stays true throughout.
func _far_switch(far: bool) -> bool:
	if far != _far_off:
		_far_off = far
		if far:
			_restore()
			visible = false
			if _rain_layer != null:
				_rain_layer.visible = false
			if _mir != null:
				_set_mirror_updating(false)
		else:
			_apply_look()
			visible = true
			if _rain_layer != null:
				_rain_layer.visible = true
			if _mir != null:
				_set_mirror_updating(true)
			_redraw_now = true
	return _far_off


## The game's window: the viewport the 3D scene is drawn in (the harness read it as `root`). Not `get_viewport()`: the layer
## must build before its scene root is in the tree too (the test suites run before the root enters it).
func _window() -> Window:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root


func _set_mirror_updating(on: bool) -> void:
	var mode: SubViewport.UpdateMode = SubViewport.UPDATE_DISABLED
	if on:
		_redraw_now = true
		mode = SubViewport.UPDATE_ONCE if _mir_every > 1 else SubViewport.UPDATE_ALWAYS
	_mir.render_target_update_mode = mode
	if _mirb != null:
		_mirb.render_target_update_mode = mode
	if _mire != null:
		_mire.render_target_update_mode = mode


## The rain covers the window and the mirror viewports keep their share of the view when the window changes size.
func _follow_window_size() -> void:
	var win: Window = _window()
	if _rain_rect != null and win.size != _win_size:
		_win_size = win.size
		_rain_rect.size = Vector2(_win_size)
	if _mir == null:
		return
	var render: Vector2 = win.get_visible_rect().size
	if render == _render_size:
		return
	_render_size = render
	_mir.size = Vector2i(maxi(16, roundi(render.x / _mir_div)), maxi(16, roundi(render.y / _mir_div)))
	if _mire != null:
		_mire.size = Vector2i(maxi(16, roundi(render.x / _mire_div)), maxi(16, roundi(render.y / _mire_div)))
	if _mirb != null:
		_mirb.size = Vector2i(maxi(8, roundi(_mir.size.x / _mirb_div)), maxi(8, roundi(_mir.size.y / _mirb_div)))
		if _mirb_rect != null:
			_mirb_rect.size = Vector2(_mirb.size)
	_redraw_now = true


## The old lamps' pool lights inside the hall go dark (again, after XxiLighting handed them out anew). `report`: the
## first switch on counts them in [member lamps_off] and prints where they stand.
func _lamps_keep_dark(report: bool) -> void:
	var spots: PackedStringArray = PackedStringArray()
	for raw: Variant in _shadow_lights:
		if not is_instance_valid(raw):
			continue
		var l3: Light3D = raw
		if not l3.visible or not _in_lamp_rect(l3):
			continue
		l3.visible = false
		if not _lamps_dark.has(l3):
			_lamps_dark.append(l3)
		if report:
			lamps_off += 1
			spots.append("%s@%s" % [l3.name, _lamp_at(l3)])
	if report and lamps_off > 0:
		print("xxi: --xxi-scenery: old lamps off=%d %s" % [lamps_off, ", ".join(spots)])


static func _lamp_at(l3: Light3D) -> Vector3:
	return l3.global_position if l3.is_inside_tree() else l3.position


func _in_lamp_rect(l3: Light3D) -> bool:
	if not _lamp_rect.has_area():
		return true
	var p: Vector3 = _lamp_at(l3)
	return _lamp_rect.has_point(Vector2(p.x, p.z))


# --- reading the pack -----------------------------------------------------------------------------------------------

## `{"error": "" or why, "data": Dictionary}` of the JSON object in the file at `path`.
static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "%s is missing" % path, "data": {}}
	var json: JSON = JSON.new()
	var err: Error = json.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		return {"error": "%s: JSON line %d: %s" % [path, json.get_error_line(), json.get_error_message()], "data": {}}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {"error": "%s: the top level is not an object" % path, "data": {}}
	return {"error": "", "data": DictRead.as_dict(json.data)}


## A path a pack may name: relative, inside its folder -- no `..`, no drive, no `res://` or `user://`, no leading slash.
static func _safe_relative(path: String) -> bool:
	if path.is_empty() or not path.is_relative_path() or path.begins_with("/") or path.begins_with("\\"):
		return false
	if path.contains(":"):
		return false
	for part: String in path.replace("\\", "/").split("/"):
		if part == "..":
			return false
	return true


## "" when every file the spec names (shaders, `tex:` pictures, the rain's and the blur's shaders) is a safe relative path
## of `dir` that exists, else why not, naming it.
static func _missing_file(spec: Dictionary, dir: String) -> String:
	var wanted: PackedStringArray = PackedStringArray()
	var mats: Dictionary = _dict(spec, "materials")
	for mat_name: Variant in mats:
		var md: Dictionary = _dict(mats, str(mat_name))
		wanted.append_array(_files_of(md))
	var mirror: Dictionary = _dict(spec, "mirror")
	wanted.append_array(_files_of(_dict(mirror, "blur")))
	var rain: Dictionary = _dict(_dict(spec, "env"), "rain")
	if not rain.is_empty():
		wanted.append(_str(rain.get("shader", "rain146.gdshader"), "rain146.gdshader"))
	for entry: Variant in _arr(spec, "meshes"):
		if typeof(entry) == TYPE_DICTIONARY:
			var file: String = _str(DictRead.as_dict(entry).get("file", ""), "")
			if not file.to_lower().ends_with(".glb"):
				return "the mesh file '%s' is not a .glb" % file
			wanted.append(file)
	for file: String in wanted:
		if not _safe_relative(file):
			return "%s is not a relative path inside the pack" % file
		if picture_file(dir.path_join(file)).is_empty():
			return "%s is missing from %s" % [file, dir]
	return ""


## The files one material (or blur) entry names: its shader and every `tex:` parameter.
static func _files_of(md: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if md.has("shader"):
		out.append(_str(md["shader"], ""))
	var params: Dictionary = _dict(md, "params")
	for key: Variant in params:
		var v: Variant = params[key]
		if typeof(v) == TYPE_STRING and DictRead.as_string(v).begins_with("tex:"):
			out.append(DictRead.as_string(v).substr(4))
	return out


static func _arr(d: Dictionary, key: String) -> Array:
	var v: Variant = d.get(key, [])
	return DictRead.as_array(v) if typeof(v) == TYPE_ARRAY else []


static func _dict(d: Dictionary, key: String) -> Dictionary:
	var v: Variant = d.get(key, {})
	return DictRead.as_dict(v) if typeof(v) == TYPE_DICTIONARY else {}


static func _as_arr(v: Variant) -> Array:
	return DictRead.as_array(v) if typeof(v) == TYPE_ARRAY else []


static func _str(v: Variant, fallback: String) -> String:
	return DictRead.as_string(v) if typeof(v) == TYPE_STRING else fallback


static func _f(d: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = d.get(key, fallback)
	return DictRead.as_float(v) if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT else fallback


static func _b(d: Dictionary, key: String, fallback: bool) -> bool:
	var v: Variant = d.get(key, fallback)
	if typeof(v) == TYPE_BOOL:
		return DictRead.as_bool(v)
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return DictRead.as_float(v) != 0.0
	return fallback


static func _num(v: Variant) -> float:
	return DictRead.as_float(v) if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT else 0.0


static func _col(v: Variant, fallback: Color) -> Color:
	var a: Array = _as_arr(v)
	if a.size() >= 3:
		return Color(_num(a[0]), _num(a[1]), _num(a[2]))
	return fallback


static func _vec(v: Variant, fallback: Vector3) -> Vector3:
	var a: Array = _as_arr(v)
	if a.size() >= 3:
		return Vector3(_num(a[0]), _num(a[1]), _num(a[2]))
	return fallback


## Sprint 280: the readers above fall back silently, so a key that is there but is not a number (a typo, a string) would pass
## unnoticed. Warns once for each of `keys` that `d` holds as something else than a number; `outcome` says what the layer does
## instead. Presentation only: it never changes what is read.
func _warn_not_numbers(d: Dictionary, keys: Array, where: String, outcome: String) -> void:
	for key: Variant in keys:
		var k: String = str(key)
		if d.has(k) and typeof(d[k]) != TYPE_FLOAT and typeof(d[k]) != TYPE_INT:
			push_warning("xxi: --xxi-scenery: %s: %s: `%s` is not a number; %s" % [_mission, where, k, outcome])


# --- the build ------------------------------------------------------------------------------------------------------

func _build() -> void:
	var spec: Dictionary = _spec
	if _b(spec, "seg_ss", false):
		push_warning("xxi: --xxi-scenery: %s: seg_ss is a harness-only key; ignored" % _mission)
	var mats: Dictionary = _dict(spec, "materials")
	var accs: Dictionary[String, Acc] = {}
	var maccs: Dictionary[String, Acc] = {}
	read_ahead()
	# "chunk_m" > 0: shapes grouped per material AND per square of that size (by the first ring's centre), so a
	# shadowed light's extra pass (gl_compatibility draws one per shadowed light per object) only redraws the chunks
	# inside its volume; 0 = one mesh per material
	var chunk_m: float = _f(spec, "chunk_m", 0.0)
	var shape_list: Array = _arr(spec, "shapes")
	for i: int in shape_list.size():
		var sh: Variant = shape_list[i]
		if typeof(sh) != TYPE_DICTIONARY:
			push_warning("xxi: --xxi-scenery: shape %d is not an object" % i)
			continue
		var shape: Dictionary = DictRead.as_dict(sh)
		var mname: String = str(shape.get("m", ""))
		if not mats.has(mname):
			push_warning("xxi: --xxi-scenery: shape %d names the unknown material '%s'" % [i, mname])
			continue
		var akey: String = mname
		# a material with "nochunk" stays one mesh (unshaded walls need no per-chunk light culling; fewer draw calls)
		var nochunk: bool = typeof(mats[mname]) == TYPE_DICTIONARY and _b(_dict(mats, mname), "nochunk", false)
		if chunk_m > 0.0 and not nochunk:
			var c0: Vector2 = Vector2.ZERO
			var rl: Array = _arr(shape, "rings")
			if rl.size() > 0:
				var first: Array = _as_arr(rl[0])
				if first.size() > 1:
					var pts: Array = _as_arr(first[1])
					for pt: Variant in pts:
						var pa: Array = _as_arr(pt)
						if pa.size() >= 2:
							c0 += Vector2(_num(pa[0]), _num(pa[1]))
					c0 /= maxf(1.0, float(pts.size()))
			akey = "%s|%d_%d" % [mname, floori(c0.x / chunk_m), floori(c0.y / chunk_m)]
		if not accs.has(akey):
			accs[akey] = Acc.new()
			maccs[akey] = Acc.new()
		var main_acc: Acc = accs[akey]
		var mir: Acc = maccs[akey] if _b(shape, "mirror", false) else null
		var sr: float = _f(shape, "srand", fposmod(float(i) * 0.6180339887, 1.0))
		main_acc.cur_srand = sr
		if mir != null:
			mir.cur_srand = sr
		var reason: String = _shape(shape, main_acc, mir)
		if reason != "":
			push_warning("xxi: --xxi-scenery: shape %d %s" % [i, reason])
			continue
		shapes_built += 1
	_finish_decode()
	var mat_cache: Dictionary[String, Material] = {}
	for akey2: String in accs:
		var mname2: String = akey2.get_slice("|", 0)
		var md: Dictionary = _dict(mats, mname2)
		if not mat_cache.has(mname2):
			mat_cache[mname2] = _material(md, false, _dir)
		var mat: Material = mat_cache[mname2]
		var acc: Acc = accs[akey2]
		var alpha_or_emit: bool = _f(md, "emit_e", 0.0) > 0.0 or _f(md, "alpha", 1.0) < 1.0 or md.has("shader")
		if acc.v.size() > 0:
			_mesh("bo146_" + akey2.replace("|", "_"), acc, mat, not alpha_or_emit, int(_f(md, "layers", 1.0)))
			meshes_built += 1
			verts_built += acc.v.size()
		var m_acc: Acc = maccs[akey2]
		if m_acc.v.size() > 0:
			_mesh("bo146m_" + akey2.replace("|", "_"), m_acc, _material(md, true, _dir), false)
			meshes_built += 1
			verts_built += m_acc.v.size()
	glb_built = _glb_meshes(_arr(spec, "meshes"), mats, mat_cache)
	lights_built = _lights(_arr(spec, "lights"))
	wet_built = _wet(_dict(spec, "wet"))
	_apply_look()
	_rain(_dict(_dict(spec, "env"), "rain"), _dir)
	_mirror(_dict(spec, "mirror"), mat_cache, _dir)
	var ud: Dictionary = _dict(spec, "units")
	for un: Variant in _arr(ud, "mats"):
		var uname: String = str(un)
		if mat_cache.has(uname) and mat_cache[uname] is ShaderMaterial:
			var um: ShaderMaterial = mat_cache[uname] as ShaderMaterial
			_unit_mats.append(um)
			var ur: Variant = um.get_shader_parameter("rect")
			if ur is Vector4:
				var urv: Vector4 = ur
				_unit_rect = Rect2(urv.x, urv.y, urv.z - urv.x, urv.w - urv.y)
	_decoded.clear()
	for file: String in _requested:                  # asked for, but its entry was refused: the loader is emptied
		var _unused: Resource = ResourceLoader.load_threaded_get(file)
	_requested.clear()
	_reading = false
	_built = true
	if not _unit_mats.is_empty() or _mir != null:
		var first: Camera3D = _window().get_camera_3d()
		if first != null:
			follow(first, first.global_transform)
	print("xxi: --xxi-scenery: %s shapes=%d meshes=%d verts=%d lights=%d hid=%d lamps_off=%d sky_unfog=%d%s%s%s%s" % [
		_mission, shapes_built, meshes_built, verts_built, lights_built, hidden_nodes, lamps_off, sky_unfogged,
		((" restyled=%d" % restyled) + ((" split=%d" % band_split) if _dict(_spec, "restyle").has("band") else ""))
			if _spec.has("restyle") else "",
		(" frosted=%d" % frosted) if _spec.has("frost") else "",
		(" ao_edge=%s" % ao_edged) if _spec.has("ao_edge") else "",
		((" glb=%d" % glb_built) if _spec.has("meshes") else "") + ((" prebuilt=%d" % prebuilt_meshes) if prebuilt_meshes > 0 else "") + ((" inst=%d" % instanced) if instanced > 0 else "")
			+ ((" wet=%d" % wet_built) if _spec.has("wet") else "")])


## The environment, the sun, the old lamps and the hidden scenery: the look's changes to the 1997 scene, each saved
## in `_saved` first so [method _restore] can put it back. A second call (switch on again) applies them anew.
func _apply_look() -> void:
	_env(_dict(_spec, "env"))
	hidden_nodes = _hide(_dict(_spec, "hide"))
	restyled = _restyle(_dict(_spec, "restyle"))
	beamed = _beams(_dict(_spec, "beams"))
	for key: String in ["beams", "frost", "ao_edge"]:
		if _spec.has(key) and not _spec[key] is Dictionary:
			push_warning("xxi: --xxi-scenery: %s: `%s` is not an object; ignored" % [_mission, key])
	frosted = _frost(_dict(_spec, "frost"))
	ao_edged = _ao_edge(_dict(_spec, "ao_edge"))


## The switch off: the saved ambient, exposure, fog, sun, lamps and hidden nodes put back.
func _restore() -> void:
	for entry: Dictionary in _saved:
		var raw: Variant = entry["obj"]
		if not is_instance_valid(raw):
			continue
		var obj: Object = raw
		for key: Variant in entry.keys():
			if str(key) != "obj":
				obj.set(str(key), entry[key])
	_saved.clear()
	for raw: Variant in _lamps_dark:
		if is_instance_valid(raw):
			var l3: Light3D = raw
			if not l3.visible and _in_lamp_rect(l3):
				l3.visible = true
	_lamps_dark.clear()
	_kill_lamps = false


func _env(ed: Dictionary) -> void:
	lamps_off = 0
	sky_unfogged = 0
	far_off_h = _f(ed, "far_off_h", 0.0)
	if ed.is_empty():
		return
	for node: Node in _scene_root.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (node as WorldEnvironment).environment
		if env == null:
			continue
		var saved: Dictionary = {"obj": env}
		if ed.has("ambient"):
			saved["ambient_light_source"] = env.ambient_light_source
			saved["ambient_light_color"] = env.ambient_light_color
			if env.ambient_light_source == Environment.AMBIENT_SOURCE_SKY:
				env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = _col(ed["ambient"], env.ambient_light_color)
		if ed.has("ambient_e"):
			saved["ambient_light_energy"] = env.ambient_light_energy
			env.ambient_light_energy = _f(ed, "ambient_e", env.ambient_light_energy)
		if ed.has("exposure") and not tone_locked:
			saved["tonemap_exposure"] = env.tonemap_exposure
			env.tonemap_exposure = _f(ed, "exposure", env.tonemap_exposure)
		if ed.has("fog_density"):
			saved["fog_enabled"] = env.fog_enabled
			saved["fog_density"] = env.fog_density
			saved["fog_light_color"] = env.fog_light_color
			env.fog_enabled = true
			env.fog_density = _f(ed, "fog_density", 0.003)
			env.fog_light_color = _col(ed.get("fog_color", null), Color(0.2, 0.17, 0.3))
		# Sprint 156 (env `env_set`: {<Environment property>: value}): any other bool / int / float / Color property of
		# the environment (height fog, sun scatter, glow), its old value saved once like the ones above
		var es: Dictionary = _dict(ed, "env_set")
		for k: Variant in es:
			var pname: String = str(k)
			if tone_locked and pname.begins_with("tonemap_"):
				pack_tonemap = pack_tonemap or pname == "tonemap_mode"
				continue
			var cur: Variant = env.get(pname)
			var kind: int = typeof(cur)
			if kind != TYPE_BOOL and kind != TYPE_INT and kind != TYPE_FLOAT and kind != TYPE_COLOR:
				push_warning("xxi: --xxi-scenery: %s: env_set %s is not a bool / int / float / Color property; left out"
					% [_mission, pname])
				continue
			if not saved.has(pname):
				saved[pname] = cur
			var v: Variant = es[k]
			if kind == TYPE_COLOR:
				var was: Color = cur
				env.set(pname, _col(v, was))
			elif kind == TYPE_BOOL:
				env.set(pname, v == true)
			elif kind == TYPE_INT:
				env.set(pname, int(_num(v)))
			else:
				env.set(pname, _num(v))
		_saved.append(saved)
	var sun_scale: float = _f(ed, "sun_scale", 1.0)
	var shadow_scale: float = _f(ed, "sun_shadow_scale", sun_scale)
	var body_scale: float = _f(ed, "body_scale", 1.0)
	var has_col: bool = typeof(ed.get("sun_col", null)) == TYPE_ARRAY
	for node: Node in _scene_root.find_children("*", "DirectionalLight3D", true, false):
		var sun: DirectionalLight3D = node as DirectionalLight3D
		if sun.get_parent() == self:
			continue
		_saved.append({"obj": sun, "light_energy": sun.light_energy, "light_color": sun.light_color})
		if String(sun.name) == "SunShadow":
			sun.light_energy *= shadow_scale
			if _b(ed, "sun_shadow_off", false):
				_saved.append({"obj": sun, "shadow_enabled": sun.shadow_enabled})
				sun.shadow_enabled = false
			if has_col:
				sun.light_color = _col(ed["sun_col"], sun.light_color)
		else:
			sun.light_energy *= body_scale
	if _b(ed, "kill_old_lights", false):
		_kill_lamps = true
		_lamp_rect = _hall_rect()
		_shadow_lights.clear()
		for node: Node in _scene_root.find_children("Shadow*", "Light3D", true, false):
			_shadow_lights.append(node)
		_lamps_keep_dark(true)
	if ed.has("sky_unfog"):
		sky_unfogged = _sky_unfog(_dict(ed, "sky_unfog"))


## W8 (env `sky_unfog`: {"value", "tint", "cold"}): the hall's fog (tuned for the hall, tens of metres) drowned the far
## 1997 sky and skyline panels (hundreds of metres away) in flat fog colour, so the unit's-eye view lost its skyline. Every
## scene surface whose material is a sky page ([constant MeshBuilder.SKY_PAGES]: the builder sets `form_weight` 0 on them
## and on nothing else) draws with a copy whose shader is the same code with `fog_disabled`, its grade set to the given
## value / tint / cold (a hazed, dimmed skyline instead of the fog's flat colour). The surface override each had is saved
## for [method _restore]. Returns the surfaces changed.
func _sky_unfog(sd: Dictionary) -> int:
	var changed: int = 0
	var code_cache: Dictionary[String, Shader] = {}
	for node: Node in _scene_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null or is_ancestor_of(mi):
			continue
		for i: int in mi.mesh.get_surface_count():
			var raw: Material = mi.get_active_material(i)
			if not (raw is ShaderMaterial):
				continue
			var sm: ShaderMaterial = raw as ShaderMaterial
			var fw: Variant = sm.get_shader_parameter(&"form_weight")
			if sm.shader == null or fw == null or _num(fw) != 0.0:
				continue
			var copy: ShaderMaterial = _sky_copies.get(sm.get_instance_id(), null)
			if copy == null:
				var code: String = sm.shader.code
				if not code.contains("fog_disabled"):
					if not code.contains("render_mode "):
						push_warning("xxi: --xxi-scenery: sky_unfog: %s surface %d has no render_mode line; left fogged" % [mi.name, i])
						continue
					code = code.replace("render_mode ", "render_mode fog_disabled, ")
				var sh: Shader = code_cache.get(code, null)
				if sh == null:
					sh = Shader.new()
					sh.code = code
					code_cache[code] = sh
				copy = sm.duplicate() as ShaderMaterial
				copy.shader = sh
				copy.set_shader_parameter(&"xxi_grade_value", _f(sd, "value", 1.0))
				var t: Color = _col(sd.get("tint", null), Color(1.0, 1.0, 1.0))
				copy.set_shader_parameter(&"xxi_grade_tint", Vector3(t.r, t.g, t.b))
				copy.set_shader_parameter(&"xxi_grade_cold", _f(sd, "cold", 0.0))
				_sky_copies[sm.get_instance_id()] = copy
			var smp: Variant = sm.get_shader_parameter(&"sampling")
			if smp != null:
				copy.set_shader_parameter(&"sampling", smp)   # the copy follows a sampling change made while the look was off
			var key: String = "surface_material_override/%d" % i
			_saved.append({"obj": mi, key: mi.get_surface_override_material(i)})
			mi.set_surface_override_material(i, copy)
			changed += 1
	return changed


## The hall's `hide.rect` in cells as an (x, z) rectangle in Godot metres (cell c at 2c m in x, -2c m in z), 2 m wider
## on every side; an empty rect when the spec has none.
func _hall_rect() -> Rect2:
	var rect: Array = _arr(_dict(_spec, "hide"), "rect")
	if rect.size() < 4:
		return Rect2()
	var x0: float = 2.0 * _num(rect[0]) - 2.0
	var x1: float = 2.0 * _num(rect[2]) + 2.0
	var z0: float = -2.0 * _num(rect[3]) - 2.0
	var z1: float = -2.0 * _num(rect[1]) + 2.0
	return Rect2(x0, z0, x1 - x0, z1 - z0)


## Scenery nodes `<PROTO>@<ex>_<ey>` (engine units) whose cell round(e/3200) lies in the rect get visible = false;
## the Lattice and the LEVEL* scene clones stay. Returns how many were hidden.
func _hide(hd: Dictionary) -> int:
	var rect: Array = _arr(hd, "rect")
	if rect.size() < 4 or _scenery == null or not is_instance_valid(_scenery):
		return 0
	var rx0: int = roundi(_num(rect[0]))
	var ry0: int = roundi(_num(rect[1]))
	var rx1: int = roundi(_num(rect[2]))
	var ry1: int = roundi(_num(rect[3]))
	var re: RegEx = RegEx.new()
	var _compiled: Error = re.compile("^(.+)[@_](-?\\d+)_(-?\\d+)$")
	var hid: int = 0
	for c: Node in _scenery.get_children():
		var nm: String = str(c.name)
		if nm == "Lattice" or nm.begins_with("LEVEL"):
			continue
		var n3: Node3D = c as Node3D
		if n3 == null:
			continue
		var m: RegExMatch = re.search(nm)
		if m == null:
			continue
		var cx: int = roundi(float(m.get_string(2).to_int()) / 3200.0)
		var cy: int = roundi(float(m.get_string(3).to_int()) / 3200.0)
		if cx >= rx0 and cx <= rx1 and cy >= ry0 and cy <= ry1:
			_saved.append({"obj": n3, "visible": n3.visible})
			n3.visible = false
			hid += 1
	return hid


## Sprint 156 (spec `restyle`: {"mat": <material>, "masked_mat": <material>, "rect": [x0, y0, x1, y1] cells, "per":
## {<node name prefix>: {<uniform>: value}}}): the 1997 scenery's own faces drawn with the look's material instead of their
## own -- the same meshes, face coordinates and pages, a new surface (qa/sprint156: the A00 hoarfrost). Every opaque or
## colour-keyed surface of a scene shader (its code includes scene.gdshaderinc; not translucent, not a sky page) of a
## mesh under the scenery node (not the Lattice, not a node the look hides) whose world box meets the rect (no rect: the
## whole scene) gets a copy of `mat` (`masked_mat` for a keyed kind; none named: the surface is left as it is) with
## the uniforms its shader shares by name with the face's own material (the page, the material set's maps) set to the
## face's values unless the spec's params set them, `untextured` = 1 for an untextured kind (its colour is the vertex
## colour), `box_min` / `box_max` = the mesh's own box in its local metres, and the uniforms `per` gives the first prefix
## its node's name begins with. The surface override each had is saved for [method _restore]. Returns the surfaces
## changed. With "overlay": true the face keeps its own material (a copy, its uniforms `grade` gives set) and the look's
## material, prepared the same way, is drawn over it as the copy's next pass (a layer such as frost over the face).
## Sprint 169 -- a subset of the scene (every key inert when absent):
## * "only": [<node name prefix>, ...]: only the scenery nodes whose name begins with one of them take the look (an `only`
##   that names no prefix, a typo such as [5], restyles nothing, warned);
## * "skip": [<node name prefix>, ...]: the nodes whose name begins with one of them keep their own (over `only`);
##   a prefix of `only` or `band` that meets no node is warned about (once, on the first switch on, like every warning here);
## * "band": {<node name prefix>: [y_min, y_max] or {"y": [y_min, y_max], "by": "all" | "mid"}}: of a node whose name
##   begins with the prefix (the first that matches), only the faces in the height band take the look (world metres;
##   "all", the default: all three corners inside, so a face reaching out of the band, a deck's edge or a wall up to it,
##   keeps its own; "mid": the face's centre inside). A surface with every face in the band takes the look as above, one
##   with none keeps its own, one with both is split ([method _band_slots]). A band that is not two numbers leaves its
##   nodes out, with a warning: a walkable deck is never redrawn by a mistyped band.
func _restyle(rd: Dictionary) -> int:
	if rd.is_empty() or _scenery == null or not is_instance_valid(_scenery):
		return 0
	var mats: Dictionary = _dict(_spec, "materials")
	var base: ShaderMaterial = _restyle_base(mats, _str(rd.get("mat", ""), ""))
	var base_masked: ShaderMaterial = _restyle_base(mats, _str(rd.get("masked_mat", ""), ""))
	if base == null and base_masked == null:
		push_warning("xxi: --xxi-scenery: %s: restyle names no shader material; left out" % _mission)
		return 0
	var area: Rect2 = Rect2()
	if rd.has("rect"):
		var cells: Array = _arr(rd, "rect")
		var valid: bool = cells.size() >= 4
		for i: int in mini(cells.size(), 4):
			valid = valid and (cells[i] is int or cells[i] is float)
		if not valid:
			_rs_warn("restyle `rect` needs four numeric cell coordinates; nothing restyled")
			return 0
		var x0: float = _num(cells[0])
		var y0: float = _num(cells[1])
		var x1: float = _num(cells[2])
		var y1: float = _num(cells[3])
		area = Rect2(2.0 * x0 - 1.0, -2.0 * y1 - 1.0, 2.0 * (x1 - x0) + 2.0, 2.0 * (y1 - y0) + 2.0)
		if x1 < x0 or y1 < y0 or not area.is_finite() or not area.has_area():
			_rs_warn("restyle `rect` has invalid cell bounds; nothing restyled")
			return 0
	var per: Dictionary = _dict(rd, "per")
	var overlay: bool = rd.get("overlay", false) == true
	var grade: Dictionary = _dict(rd, "grade")
	var spec_params: Dictionary = _dict(_dict(mats, _str(rd.get("mat", ""), "")), "params")
	var spec_params_masked: Dictionary = _dict(_dict(mats, _str(rd.get("masked_mat", ""), "")), "params")
	var only: PackedStringArray = _prefixes(rd, "only")
	var skip: PackedStringArray = _prefixes(rd, "skip")
	var bands: Dictionary = _bands(rd)
	var changed: int = 0
	band_split = 0
	if rd.has("only") and only.is_empty():
		_rs_warn("restyle `only` names no node name prefix; nothing restyled")
		return 0
	var met: Dictionary = {}
	for c: Node in _scenery.get_children():
		var n3: Node3D = c as Node3D
		if n3 == null or str(n3.name) == "Lattice" or not n3.visible:
			continue
		for prefix: String in only:
			if str(n3.name).begins_with(prefix):
				met["only " + prefix] = true
		if not _prefix_takes(str(n3.name), only, skip):
			continue
		var band: PackedFloat32Array = PackedFloat32Array()
		for prefix: Variant in bands:
			if str(n3.name).begins_with(str(prefix)):
				band = bands[prefix]
				met["band " + str(prefix)] = true
				break
		if band.size() == 1:
			continue   # a band that is not two numbers (warned): the node keeps its own
		var extra: Dictionary = {}
		var extra_key: String = ""
		for prefix: Variant in per:
			if str(n3.name).begins_with(str(prefix)):
				extra = _dict(per, str(prefix))
				extra_key = str(prefix)
				break
		for m: Node in n3.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = m as MeshInstance3D
			if mi.mesh == null or not mi.visible:
				continue
			var box: AABB = mi.mesh.get_aabb()
			var own_surfaces: int = mi.mesh.get_surface_count()
			if area.has_area():
				var wa: AABB = mi.global_transform * box
				if not area.intersects(Rect2(wa.position.x, wa.position.z, wa.size.x, wa.size.z), true):
					continue
			# the surfaces that take the look, then (with a band) the slot each one's look goes to
			var takes: Array[ShaderMaterial] = []
			var surfaces: PackedInt32Array = PackedInt32Array()
			for i: int in own_surfaces:
				var raw: Material = mi.get_active_material(i)
				if not (raw is ShaderMaterial):
					continue
				var sm: ShaderMaterial = raw as ShaderMaterial
				if sm.shader == null:
					continue
				var code: String = sm.shader.code
				if not code.contains("scene.gdshaderinc") or code.contains("#define TRANSLUCENT"):
					continue
				var fw: Variant = sm.get_shader_parameter(&"form_weight")
				if fw != null and _num(fw) == 0.0:
					continue
				if (base_masked if code.contains("#define MASKED") else base) == null:
					continue
				takes.append(sm)
				surfaces.append(i)
			var slots: Dictionary = {}
			if band.size() == 3 and not surfaces.is_empty():
				slots = _band_slots(mi, surfaces, band)
			for si: int in surfaces.size():
				var i: int = surfaces[si]
				var slot: int = i
				if band.size() == 3:
					if not slots.has(i):
						continue   # no face of this surface in the band: it keeps its own
					slot = slots[i]
				var sm: ShaderMaterial = takes[si]
				var code: String = sm.shader.code
				var masked: bool = code.contains("#define MASKED")
				var src: ShaderMaterial = base_masked if masked else base
				var key: String = "%d|%s|%s|%s" % [sm.get_instance_id(), box.position, box.size, extra_key]
				var copy: ShaderMaterial = _restyle_copies.get(key, null)
				if copy == null:
					var look: ShaderMaterial = src.duplicate() as ShaderMaterial
					copy = look
					if overlay:
						copy = sm.duplicate() as ShaderMaterial
						for gk: Variant in grade:
							copy.set_shader_parameter(str(gk), _param(grade[gk], _dir, str(gk)))
						look.next_pass = sm.next_pass
						copy.next_pass = look
					var textured: bool = code.contains("#define TEXTURED")
					# the uniforms the look's shader shares by name with the face's own (its page, its material set's
					# maps) take the face's values, unless the spec sets them
					for u: Dictionary in look.shader.get_shader_uniform_list():
						var un: StringName = StringName(str(u.get("name", "")))
						var own: Variant = sm.get_shader_parameter(un)
						var sp: Dictionary = spec_params_masked if masked else spec_params
						if own != null and not sp.has(str(un)) and (textured or str(un) != "page"):
							look.set_shader_parameter(un, own)
					look.set_shader_parameter(&"untextured", 0.0 if textured else 1.0)
					look.set_shader_parameter(&"box_min", box.position)
					look.set_shader_parameter(&"box_max", box.end)
					for pk: Variant in extra:
						look.set_shader_parameter(str(pk), _param(extra[pk], _dir, str(pk)))
					_restyle_copies[key] = copy
				# a slot the split mesh added (past the original's surfaces) goes away with it on the switch off
				if slot < own_surfaces:
					var skey: String = "surface_material_override/%d" % slot
					_saved.append({"obj": mi, skey: mi.get_surface_override_material(slot)})
				mi.set_surface_override_material(slot, copy)
				changed += 1
	# a prefix that names no scenery node is most likely a typo: said once
	for prefix: String in only:
		if not met.has("only " + prefix):
			_rs_warn("restyle `only` %s matches no scenery node" % prefix)
	for prefix: Variant in bands:
		if not met.has("band " + str(prefix)):
			_rs_warn("restyle band %s matches no node it restyles" % str(prefix))
	return changed


## Spec `beams` {"mat", "only"}: a 1997 floodlight draws its cone as a flat additive card (scene_add.gdshader), which the
## XXI night shows as a hard white quad. Every blended additive face of the scenery nodes whose name begins with a prefix
## in `only` draws with a copy of the pack's shader material `mat`, given the face's own `page`. No key = the 1997 card.
## The overrides are saved for [method _restore]. Returns the surfaces changed.
func _beams(bd: Dictionary) -> int:
	if bd.is_empty() or _scenery == null or not is_instance_valid(_scenery):
		return 0
	var base: ShaderMaterial = _restyle_base(_dict(_spec, "materials"), _str(bd.get("mat", ""), ""))
	var only: PackedStringArray = PackedStringArray()
	for v: Variant in _arr(bd, "only"):
		if typeof(v) == TYPE_STRING and not DictRead.as_string(v).is_empty():
			only.append(DictRead.as_string(v))
	if base == null or only.is_empty():
		_rs_warn("`beams` wants a shader material `mat` and node name prefixes `only`; the 1997 cards stay")
		return 0
	var changed: int = 0
	for c: Node in _scenery.get_children():
		if not _prefix_takes(str(c.name), only, PackedStringArray()):
			continue
		for m: Node in c.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = m as MeshInstance3D
			if mi.mesh == null:
				continue
			for i: int in mi.mesh.get_surface_count():
				var sm: ShaderMaterial = mi.get_active_material(i) as ShaderMaterial
				if sm == null or sm.shader == null:
					continue
				var code: String = sm.shader.code
				if not code.contains("blend_add") or not code.contains("#define TRANSLUCENT"):
					continue
				var copy: ShaderMaterial = base.duplicate() as ShaderMaterial
				copy.set_shader_parameter(&"page", sm.get_shader_parameter(&"page"))
				var key: String = "surface_material_override/%d" % i
				_saved.append({"obj": mi, key: mi.get_surface_override_material(i)})
				mi.set_surface_override_material(i, copy)
				changed += 1
	if changed == 0:
		_rs_warn("`beams` matches no blended additive face under %s" % ", ".join(only))
	return changed


## The spec's material `mat_name` when it is a shader material (built once per look switch-on; the copies are cached).
func _restyle_base(mats: Dictionary, mat_name: String) -> ShaderMaterial:
	if mat_name.is_empty() or not mats.has(mat_name):
		return null
	var md: Dictionary = _dict(mats, mat_name)
	if not md.has("shader"):
		return null
	return _material(md, false, _dir) as ShaderMaterial


## Sprint 169 (restyle `only` / `skip`): the node name prefixes a key lists (strings only); a key that is there but no list
## of strings is warned about and its other entries kept.
func _prefixes(rd: Dictionary, key: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not rd.has(key):
		return out
	if typeof(rd[key]) != TYPE_ARRAY:
		_rs_warn("restyle `%s` is not a list of node name prefixes; ignored" % key)
		return out
	for v: Variant in _arr(rd, key):
		if typeof(v) == TYPE_STRING and not DictRead.as_string(v).is_empty():
			out.append(DictRead.as_string(v))
		else:
			_rs_warn("restyle `%s` entry %s is not a node name prefix; left out" % [key, str(v)])
	return out


## A restyle warning, once: on the first switch on (the far switch and a switch on again re-apply the look silently).
func _rs_warn(text: String) -> void:
	if not _built:
		push_warning("xxi: --xxi-scenery: %s: %s" % [_mission, text])


## Whether the node `node_name` takes the look: it begins with an `only` prefix (or `only` lists none) and with no `skip` one.
static func _prefix_takes(node_name: String, only: PackedStringArray, skip: PackedStringArray) -> bool:
	for prefix: String in skip:
		if node_name.begins_with(prefix):
			return false
	if only.is_empty():
		return true
	for prefix: String in only:
		if node_name.begins_with(prefix):
			return true
	return false


## Sprint 169 (restyle `band`): {<prefix>: [y_min, y_max, by]} with by 0 = "all" (every corner inside), 1 = "mid" (the
## face's centre inside), in the spec's order; a band that cannot be read is [0] (its nodes keep their own) and warned about.
func _bands(rd: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if not rd.has("band"):
		return out
	if typeof(rd["band"]) != TYPE_DICTIONARY:
		_rs_warn("restyle `band` is not an object; ignored")
		return out
	var bd: Dictionary = _dict(rd, "band")
	for k: Variant in bd:
		var v: Variant = bd[k]
		var by: String = "all"
		if typeof(v) == TYPE_DICTIONARY:
			var vd: Dictionary = DictRead.as_dict(v)
			by = _str(vd.get("by", "all"), "")
			v = vd.get("y", null)
		var ys: Array = _as_arr(v)
		var ok: bool = ys.size() == 2 and (by == "all" or by == "mid")
		for y: Variant in ys:
			ok = ok and (typeof(y) == TYPE_FLOAT or typeof(y) == TYPE_INT)
		if ok and _num(ys[0]) > _num(ys[1]):
			ok = false
		if not ok:
			_rs_warn("restyle band %s is not {\"y\": [y_min, y_max], \"by\": \"all\" | \"mid\"}; its nodes keep their own" % str(k))
			out[str(k)] = PackedFloat32Array([0.0])
			continue
		out[str(k)] = PackedFloat32Array([_num(ys[0]), _num(ys[1]), 1.0 if by == "mid" else 0.0])
	return out


## Sprint 169 (restyle `band`): of `mi`'s surfaces `surfaces` (triangle lists), the faces in the height `band` (world
## metres, [method _bands]); returns {surface: slot}, the slot that takes the look: the surface itself when every face is in
## the band, absent when none is. A surface with both is split: `mi` draws a copy of its mesh whose surface keeps the faces
## outside the band (its own material, its own override) and whose added surface (the same vertices and material) holds
## the faces in it -- that one is the slot. The copy is made once per mesh, place, band and surfaces; the original mesh is
## saved for [method _restore]. Not an ArrayMesh, a blend shape, another primitive: the surface keeps its own.
func _band_slots(mi: MeshInstance3D, surfaces: PackedInt32Array, band: PackedFloat32Array) -> Dictionary:
	var am: ArrayMesh = mi.mesh as ArrayMesh
	if am == null or am.get_blend_shape_count() > 0:
		_rs_warn("restyle band: %s is not an ArrayMesh without blend shapes; it keeps its own" % [str(mi.get_parent().name) + "/" + str(mi.name)])
		return {}
	var place: Transform3D = XxiLighting.placement(mi)
	var key: String = "%d|%s|%s|%s" % [am.get_instance_id(), place, band, surfaces]
	var made: Dictionary = _band_meshes.get(key, {})
	if made.is_empty():
		made = _band_split(am, surfaces, place, band)
		_band_meshes[key] = made
	var raw: Variant = made.get("mesh", null)
	if raw is ArrayMesh:
		var split: ArrayMesh = raw
		_saved.append({"obj": mi, "mesh": am})
		mi.mesh = split
		band_split += 1
	return DictRead.as_dict(made["slots"])


## [method _band_slots]' work: {"slots": {surface: slot}, "mesh": the split copy or null when no surface needs one}.
static func _band_split(am: ArrayMesh, surfaces: PackedInt32Array, place: Transform3D, band: PackedFloat32Array) -> Dictionary:
	var slots: Dictionary = {}
	var parts: Dictionary = {}
	var mid: bool = band[2] > 0.5
	for i: int in surfaces:
		if am.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays: Array = am.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
			order = arrays[Mesh.ARRAY_INDEX]
		if order.is_empty():
			for k: int in points.size():
				order.append(k)
		var ys: PackedFloat32Array = PackedFloat32Array()
		ys.resize(points.size())
		for k: int in points.size():
			ys[k] = (place * points[k]).y
		var inside: PackedInt32Array = PackedInt32Array()
		var outside: PackedInt32Array = PackedInt32Array()
		for t: int in range(0, order.size() - 2, 3):
			var a: float = ys[order[t]]
			var b: float = ys[order[t + 1]]
			var c: float = ys[order[t + 2]]
			var hit: bool = false
			if mid:
				var m: float = (a + b + c) / 3.0
				hit = m >= band[0] and m <= band[1]
			else:
				hit = minf(a, minf(b, c)) >= band[0] and maxf(a, maxf(b, c)) <= band[1]
			if hit:
				inside.append_array(order.slice(t, t + 3))
			else:
				outside.append_array(order.slice(t, t + 3))
		if inside.is_empty():
			continue
		if outside.is_empty():
			slots[i] = i
			continue
		parts[i] = [inside, outside]
	if parts.is_empty():
		return {"slots": slots, "mesh": null}
	var split: ArrayMesh = ArrayMesh.new()
	for k: int in am.get_surface_count():
		var arrays: Array = am.surface_get_arrays(k)
		if parts.has(k):
			arrays[Mesh.ARRAY_INDEX] = DictRead.as_array(parts[k])[1]
		split.add_surface_from_arrays(am.surface_get_primitive_type(k), arrays, [], {}, _custom_formats(am.surface_get_format(k)))
		split.surface_set_material(k, am.surface_get_material(k))
	for k: Variant in parts:
		var i: int = int(_num(k))
		var arrays: Array = am.surface_get_arrays(i)
		arrays[Mesh.ARRAY_INDEX] = DictRead.as_array(parts[k])[0]
		split.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _custom_formats(am.surface_get_format(i)))
		var slot: int = split.get_surface_count() - 1
		slots[i] = slot
		split.surface_set_material(slot, am.surface_get_material(i))
	split.custom_aabb = am.custom_aabb
	return {"slots": slots, "mesh": split}


## The custom channels' formats (ARRAY_CUSTOM0..3, e.g. the HD relief's rects) of a surface format, for its copy.
static func _custom_formats(format: int) -> int:
	var out: int = 0
	for c: int in 4:
		var shift: int = Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS
		out |= format & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << shift)
	return out


## Sprint 156 r7 (spec `frost`: {"params": {<uniform>: value}, "skip": [<node name prefix>, ...], "no_pass": bool}):
## hoarfrost by the world normal on the 1997 scenery's own faces (scene.gdshaderinc, XXI_FROST: a thick matte rime on
## what faces up, the sides as they are). Every opaque or colour-keyed lit surface of a scene shader (not translucent, not
## a sky page) of a visible mesh under the scenery node (not the Lattice, not a node whose name begins with a `skip`
## prefix) that has no surface override yet (a `restyle` surface keeps its own) gets a copy of its active material -- the
## same uniforms, so the material set's maps and grade stay -- whose shader is its own with XXI_FROST defined in front,
## the `params` set on it. `no_pass`: the copy drops the face's next pass (the wet floor's mirror pass: frozen over).
## With `xxi_frost_lip` among the params, one copy per mesh top: `xxi_frost_top` = the mesh's world box top in metres,
## for the rime hanging over its top edges. The units are not under the scenery node: they never take it. The override
## each had is saved for [method _restore]. Returns the surfaces changed.
func _frost(fd: Dictionary) -> int:
	if fd.is_empty() or _scenery == null or not is_instance_valid(_scenery):
		return 0
	var params: Dictionary = _dict(fd, "params")
	var skip: Array = _arr(fd, "skip")
	var lip: bool = params.has("xxi_frost_lip")
	var no_pass: bool = fd.get("no_pass", false) == true
	var changed: int = 0
	for c: Node in _scenery.get_children():
		var n3: Node3D = c as Node3D
		if n3 == null or str(n3.name) == "Lattice" or not n3.visible:
			continue
		var skipped: bool = false
		for prefix: Variant in skip:
			if str(n3.name).begins_with(str(prefix)):
				skipped = true
				break
		if skipped:
			continue
		for m: Node in n3.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = m as MeshInstance3D
			if mi.mesh == null or not mi.visible:
				continue
			# the mesh's top in world metres (outside the tree: its own box, as the tests build it)
			var top: float = 0.0
			if lip:
				var wa: AABB = (mi.global_transform * mi.mesh.get_aabb()) if mi.is_inside_tree() else mi.mesh.get_aabb()
				top = snappedf(wa.end.y, 0.01)
			for i: int in mi.mesh.get_surface_count():
				if mi.get_surface_override_material(i) != null:
					continue
				var sm: ShaderMaterial = mi.get_active_material(i) as ShaderMaterial
				if sm == null or sm.shader == null:
					continue
				var code: String = sm.shader.code
				if not code.contains("scene.gdshaderinc"):
					continue
				if not code.contains("#define LIT") or code.contains("#define TRANSLUCENT"):
					continue
				var fw: Variant = sm.get_shader_parameter(&"form_weight")
				if fw != null and _num(fw) == 0.0:
					continue
				var ckey: String = "%d|%s" % [sm.get_instance_id(), str(top) if lip else ""]
				var copy: ShaderMaterial = _frost_copies.get(ckey, null)
				if copy == null:
					var sid: int = sm.shader.get_instance_id()
					var variant: Shader = _frost_shaders.get(sid, null)
					if variant == null:
						variant = Shader.new()
						variant.code = "#define XXI_FROST\n" + code
						_frost_shaders[sid] = variant
					copy = sm.duplicate() as ShaderMaterial
					copy.shader = variant
					if no_pass:
						copy.next_pass = null
					for pk: Variant in params:
						copy.set_shader_parameter(str(pk), _param(params[pk], _dir, str(pk)))
					if lip:
						copy.set_shader_parameter(&"xxi_frost_top", top)
					_frost_copies[ckey] = copy
				if not params.has("sampling"):
					var sampling: Variant = sm.get_shader_parameter(&"sampling")
					if sampling != null:
						copy.set_shader_parameter(&"sampling", sampling)
				var skey: String = "surface_material_override/%d" % i
				_saved.append({"obj": mi, skey: null})
				mi.set_surface_override_material(i, copy)
				changed += 1
	return changed


## Sprint 156 r7 (spec `ao_edge`: {} or {"params": {<uniform>: value}}): the XXI occlusion pass (the camera's
## XxiContact quad, XxiLighting; under this mission’s scene root) drawn with its own shader with XXI_AO_EDGE defined in front (xxi_ao.gdshader: the
## normal from the smaller one-sided depth difference, so a depth edge is not occluded by itself). The shader and any
## param it sets are saved for [method _restore]. False when there is no such pass (`--xxi-off=ao`) or no key.
func _ao_edge(ad: Dictionary) -> bool:
	if not _spec.get("ao_edge") is Dictionary:
		return false
	# XxiLighting hangs the quad under the game's camera, which need not be the current one yet while the mission builds:
	# the mission's CameraRig is a descendant of its scene root.
	var quad: MeshInstance3D = _scene_root.find_child("XxiContact", true, false) as MeshInstance3D
	if quad == null:
		push_warning("xxi: --xxi-scenery: %s: `ao_edge` finds no XXI occlusion pass (--xxi-off=ao?); ignored" % _mission)
		return false
	var mat: ShaderMaterial = quad.material_override as ShaderMaterial
	if mat == null or mat.shader == null or mat.shader.code.begins_with("#define XXI_AO_EDGE"):
		return false
	var entry: Dictionary = {"obj": mat, "shader": mat.shader}
	var params: Dictionary = _dict(ad, "params")
	for pk: Variant in params:
		entry["shader_parameter/%s" % str(pk)] = mat.get_shader_parameter(str(pk))
	_saved.append(entry)
	var variant: Shader = _frost_shaders.get(mat.shader.get_instance_id(), null)
	if variant == null:
		variant = Shader.new()
		variant.code = "#define XXI_AO_EDGE\n" + mat.shader.code
		_frost_shaders[mat.shader.get_instance_id()] = variant
	mat.shader = variant
	for pk: Variant in params:
		mat.set_shader_parameter(str(pk), _param(params[pk], _dir, str(pk)))
	return true


# --- materials ------------------------------------------------------------------------------------------------------

## A material entry with "shader": "<file in the pack folder>" is a ShaderMaterial; "params" are its uniforms
## (a nested array of 4-arrays = PackedVector4Array, [2|3|4] numbers = Vector2|3|4, a number stays a float, "tex:<path>"
## is an ImageTexture with mipmaps).
func _param(v: Variant, dir: String, uniform: String = "") -> Variant:
	if typeof(v) == TYPE_STRING:
		var sv: String = DictRead.as_string(v)
		if sv.begins_with("tex:"):
			return _texture(dir.path_join(sv.substr(4)), compress_for(uniform))
		return v
	if typeof(v) == TYPE_ARRAY:
		var a: Array = DictRead.as_array(v)
		if a.size() > 0 and typeof(a[0]) == TYPE_ARRAY:
			var pv: PackedVector4Array = PackedVector4Array()
			for e: Variant in a:
				var ea: Array = _as_arr(e)
				if ea.size() >= 4:
					pv.append(Vector4(_num(ea[0]), _num(ea[1]), _num(ea[2]), _num(ea[3])))
			return pv
		if a.size() == 2:
			return Vector2(_num(a[0]), _num(a[1]))
		if a.size() == 3:
			return Vector3(_num(a[0]), _num(a[1]), _num(a[2]))
		if a.size() == 4:
			return Vector4(_num(a[0]), _num(a[1]), _num(a[2]), _num(a[3]))
	return v


## Audit phase 3b: the shader uniforms of the pack whose picture is block-compressed (S3TC), by the picture difference measured on
## the reference frames (qa/audit_recovery/proof_world/NOTES_WORLD.md): the paint and rime colour maps (sRGB source), their normal
## maps and the packed `msk` masks. Everything else (bounce and transfer maps a shader reads as a value, grey maps, sprites with
## an alpha edge) is kept as read.
const COMPRESS_SRGB: Array[String] = ["t_paint", "t_rime"]
const COMPRESS_GENERIC: Array[String] = ["t_paint_n", "t_rime_n", "msk", "d_msk"]

## The picture's mipmapped texture, from `_tex_cache` (a file read once per treatment). Audit R1: the pack's files are keyed by
## path alone; a whole-file content hash (the first form) found no two files of the same bytes in the 82 scenery folders of the
## build, so it only cost a read of every file. No `static var`: the cache is this layer's.
var _tex_loads: int = 0
var _tex_hits: int = 0
var _tex_compressed: int = 0
var _tex_prebuilt: int = 0


## The `Image.CompressSource` the pack's uniform `uniform` is compressed with, or -1 to keep it as read.
static func compress_for(uniform: String) -> int:
	if uniform.is_empty():
		return -1
	if COMPRESS_SRGB.has(uniform):
		return Image.COMPRESS_SOURCE_SRGB
	if COMPRESS_GENERIC.has(uniform):
		return Image.COMPRESS_SOURCE_GENERIC
	return -1


## The pack's file for the picture the descriptor names at `path`: `path` itself, else (audit phase 3c) the prebuilt block-compressed
## `<same name>.dds` that the pack builder makes for the pictures it compresses at build time ([constant PREBUILT]), else "".
static func picture_file(path: String) -> String:
	if FileAccess.file_exists(path):
		return path
	if not PICTURE_EXTENSIONS.has(path.get_extension().to_lower()):
		return ""
	var prebuilt: String = "%s.%s" % [path.get_basename(), PREBUILT]
	return prebuilt if FileAccess.file_exists(prebuilt) else ""


## The extension of a prebuilt picture: a DDS holding exactly what [method texture_image] makes of the named picture (block-compressed, with
## its mipmaps), saved by the pack builder's xxi_convert_maps.py through this same function.
const PREBUILT: String = "dds"
## The picture file types a descriptor may name and the builder may replace by a prebuilt [constant PREBUILT] file.
const PICTURE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]


## The mipmapped image of the picture file `path`, as the loader draws it: decoded, mipmaps, and block-compressed (S3TC) when `compress` (an
## `Image.CompressSource`, or -1 for as read) asks and the picture is RGB8 or RGBA8. A prebuilt DDS is read as it is (its compression was done
## at build time, by this function). Null when the file cannot be read; a picture that could not be treated as asked is returned as read with a
## sentence naming it appended to `problems` (the loader warns with it, the pack builder's converter keeps the picture with it).
static func texture_image(path: String, compress: int, problems: PackedStringArray) -> Image:
	var im: Image = Image.new()
	if path.get_extension().to_lower() == PREBUILT:
		if im.load_dds_from_buffer(FileAccess.get_file_as_bytes(path)) != OK or im.is_empty():
			problems.append("the texture %s cannot be read as DDS" % path)
			return null
		if not im.is_compressed() or not im.has_mipmaps():
			problems.append("the prebuilt texture %s is not block-compressed with mipmaps" % path)
			return null
		if compress < 0:
			# The descriptor reads it as read (a value map) yet the pack holds the compressed file: draw it decompressed, loudly.
			var failed_here: Error = im.decompress()
			if failed_here != OK:
				problems.append("the prebuilt texture %s could not be decompressed for an uncompressed use (error %d)" % [path, failed_here])
				return null
			var _mips: Error = im.generate_mipmaps()
			problems.append("the prebuilt texture %s is block-compressed but the descriptor reads it as read; decompressed" % path)
		return im
	im = Image.load_from_file(path)
	if im == null or im.is_empty():
		problems.append("the texture %s cannot be read" % path)
		return null
	im.generate_mipmaps()
	if compress >= 0:
		if not [Image.FORMAT_RGB8, Image.FORMAT_RGBA8].has(im.get_format()):
			problems.append("the texture %s is not RGB8 or RGBA8 (format %d); kept as read" % [path, im.get_format()])
		else:
			var source: Image.CompressSource = compress as Image.CompressSource
			var failed: Error = im.compress(Image.COMPRESS_S3TC, source)
			if failed != OK:
				problems.append("the texture %s could not be block-compressed (error %d); kept as read" % [path, failed])
	return im


## The mipmapped texture of the picture at `path`, loaded once per file and treatment (`compress` is an
## `Image.CompressSource` or -1 for as read; only RGB8 and RGBA8 pictures are compressed). A picture the pack holds as its prebuilt
## `<name>.dds` instead ([method picture_file]) is read from that.
func _texture(path: String, compress: int = -1) -> Texture2D:
	var key: String = "%s|%d" % [path, compress]
	if _tex_cache.has(key):
		_tex_hits += 1
		return _tex_cache[key]
	var file: String = picture_file(path)
	if file.is_empty():
		push_warning("xxi: --xxi-scenery: %s: the texture %s cannot be read" % [_mission, path])
		return null
	var problems: PackedStringArray = PackedStringArray()
	var im: Image = null
	if _decoded.has(key):
		im = _decoded[key][0]
		problems = _decoded[key][1]
		var _taken: bool = _decoded.erase(key)
	else:
		im = texture_image(file, compress, problems)
	for problem: String in problems:
		push_warning("xxi: --xxi-scenery: %s: %s" % [_mission, problem])
	if im == null:
		return null
	if im.is_compressed():
		if file == path:
			_tex_compressed += 1
		else:
			_tex_prebuilt += 1
	var tex: ImageTexture = ImageTexture.create_from_image(im)
	_tex_loads += 1
	_tex_cache[key] = tex
	return tex


## Every `tex:` picture the materials `mats` name, given to the worker threads to read by [method texture_image], one task
## per picture and treatment: an H00 kit names 36 pictures of 1024 x 1024, about 0.5 s of WebP decode and mipmaps on one
## thread. Only [Image] work runs there; [method _finish_decode] takes the results and the textures are made on the main
## thread by [method _texture], which warns about the problems. The pictures are those of a one-at-a-time read.
func _start_decode(mats: Dictionary) -> void:
	for mat_name: Variant in mats:
		var params: Dictionary = _dict(_dict(mats, str(mat_name)), "params")
		for uniform: Variant in params:
			var v: Variant = params[uniform]
			if typeof(v) != TYPE_STRING or not DictRead.as_string(v).begins_with("tex:"):
				continue
			var path: String = _dir.path_join(DictRead.as_string(v).substr(4))
			var compress: int = compress_for(str(uniform))
			var key: String = "%s|%d" % [path, compress]
			var file: String = picture_file(path)
			if file.is_empty() or _job_keys.has(key) or _tex_cache.has(key):
				continue
			var _added: bool = _job_keys.append(key)
			_jobs.append([file, compress, null, PackedStringArray()])
	if _jobs.is_empty():
		return
	var jobs: Array[Array] = _jobs
	var read_one: Callable = func(i: int) -> void:
		var problems: PackedStringArray = PackedStringArray()
		jobs[i][2] = texture_image(DictRead.as_string(jobs[i][0]), DictRead.as_int(jobs[i][1]), problems)
		jobs[i][3] = problems
	_decode_task = WorkerThreadPool.add_group_task(read_one, jobs.size(), -1, true)


## Waits for [method _start_decode] and puts what it read into `_decoded`.
func _finish_decode() -> void:
	if _decode_task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_decode_task)
		_decode_task = -1
	for i: int in _jobs.size():
		_decoded[_job_keys[i]] = [_jobs[i][2], _jobs[i][3]]
	_jobs = []
	_job_keys.clear()


## What the texture reads did so far: files decoded, reads answered by a file read before (same path and treatment), textures compressed.
func texture_stats() -> Dictionary:
	return {"loads": _tex_loads, "hits": _tex_hits, "compressed": _tex_compressed, "prebuilt": _tex_prebuilt}


## The shader of the file at `path`, compiled once per file.
func _shader(path: String) -> Shader:
	if _shader_cache.has(path):
		return _shader_cache[path]
	var sh: Shader = Shader.new()
	sh.code = FileAccess.get_file_as_string(path)
	if tone_locked:
		# Phase 4b: the pack's surface shaders take the tone fill ([method XxiTone.patch_pack_shader]).
		sh.code = XxiTone.patch_pack_shader(sh.code, path)
	_shader_cache[path] = sh
	return sh


## A shader material's optional `priority`: its render priority among the transparent surfaces. The restyle overlay (a
## `next_pass` at 0) sorts over a flat sheet laid under the units, so the sheet's contact patch never showed (_C_165).
## A whole number 1..[constant PRIORITY_MAX]; 39 keeps it under XxiDeck's 40. No key = 0, as before.
const PRIORITY_MAX: int = 39


func _priority(md: Dictionary) -> int:
	if not md.has("priority"):
		return 0
	var v: float = _f(md, "priority", 0.0)
	if not md.has("shader") or v != floorf(v) or v < 1.0 or v > float(PRIORITY_MAX):
		push_warning("xxi: --xxi-scenery: %s: material priority %s wants a shader material and a whole number 1..%d; ignored"
				% [_mission, str(md["priority"]), PRIORITY_MAX])
		return 0
	return int(v)


func _material(md: Dictionary, cull_off: bool, dir: String) -> Material:
	var priority: int = _priority(md)
	if md.has("shader"):
		var sm: ShaderMaterial = ShaderMaterial.new()
		sm.render_priority = priority
		sm.shader = _shader(dir.path_join(str(md["shader"])))
		var params: Dictionary = _dict(md, "params")
		for key: Variant in params:
			sm.set_shader_parameter(str(key), _param(params[key], dir, str(key)))
		return sm
	var m: StandardMaterial3D = StandardMaterial3D.new()
	var alpha: float = _f(md, "alpha", 1.0)
	var c: Color = _col(md.get("albedo", null), Color(0.5, 0.5, 0.5))
	c.a = alpha
	m.albedo_color = c
	m.roughness = _f(md, "rough", 0.5)
	m.metallic = _f(md, "metal", 0.0)
	m.metallic_specular = _f(md, "spec", 0.5)
	var emit_e: float = _f(md, "emit_e", 0.0)
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = _col(md.get("emit", null), Color.WHITE)
		m.emission_energy_multiplier = emit_e
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if _b(md, "unshaded", false):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if _b(md, "blend_add", false):
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.no_depth_test = false
	if cull_off or _b(md, "cull_off", false):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mesh(node_name: String, acc: Acc, mat: Material, casts: bool, layers: int = 1) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = acc.v
	arrays[Mesh.ARRAY_NORMAL] = acc.n
	arrays[Mesh.ARRAY_TEX_UV] = acc.uv
	arrays[Mesh.ARRAY_TEX_UV2] = acc.uv2
	arrays[Mesh.ARRAY_COLOR] = acc.col
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = layers
	add_child(mi)


# --- the shapes -----------------------------------------------------------------------------------------------------

## One triangle in Godot's front order (clockwise seen from the front) with its outward normal `n`;
## a degenerate one (area ~0, a ring collapsed to a point) is dropped. `mir`: also its y-mirrored copy
## (y -> -y, order reversed so it stays a front face, normal y negated).
static func _tri(acc: Acc, mir: Acc, a: Vector3, b: Vector3, c: Vector3, n: Vector3,
		ua: Vector2 = Vector2(1000.0, 1000.0), ub: Vector2 = Vector2(1000.0, 1000.0), uc: Vector2 = Vector2(1000.0, 1000.0),
		wh: Vector2 = Vector2(-2.0, -2.0)) -> void:
	if (b - a).cross(c - a).length_squared() < 1e-12:
		return
	acc.v.append(a)
	acc.v.append(b)
	acc.v.append(c)
	acc.uv.append(ua)
	acc.uv.append(ub)
	acc.uv.append(uc)
	for k: int in 3:
		acc.n.append(n)
		acc.uv2.append(wh)
		acc.col.append(Color(acc.cur_srand, 0.0, 0.0, 1.0))
	if mir != null:
		var mn: Vector3 = Vector3(n.x, -n.y, n.z)
		mir.v.append(Vector3(a.x, -a.y, a.z))
		mir.v.append(Vector3(c.x, -c.y, c.z))
		mir.v.append(Vector3(b.x, -b.y, b.z))
		mir.uv.append(ua)
		mir.uv.append(uc)
		mir.uv.append(ub)
		for k: int in 3:
			mir.n.append(mn)
			mir.uv2.append(wh)
			mir.col.append(Color(mir.cur_srand, 0.0, 0.0, 1.0))


## Builds one shape into `acc` (and `mir`); returns "" or the reason it was refused.
static func _shape(shape: Dictionary, acc: Acc, mir: Acc) -> String:
	var ring_list: Array = _arr(shape, "rings")
	if ring_list.is_empty():
		return "has no rings"
	var rings: Array[PackedVector3Array] = []
	for r: Variant in ring_list:
		var ra: Array = _as_arr(r)
		if ra.size() < 2 or typeof(ra[1]) != TYPE_ARRAY:
			return "ring is not [y, [[x,z],..]]"
		var y: float = _num(ra[0])
		var pts: Array = _as_arr(ra[1])
		if pts.size() < 3:
			return "ring has fewer than 3 points"
		var ring: PackedVector3Array = PackedVector3Array()
		for p: Variant in pts:
			var pa: Array = _as_arr(p)
			if pa.size() < 2:
				return "ring point is not [x,z]"
			ring.append(Vector3(_num(pa[0]), y, _num(pa[1])))
		if not rings.is_empty() and ring.size() != rings[0].size():
			return "rings differ in vertex count"
		rings.append(ring)
	var count: int = rings[0].size()
	# Signed area of the first ring in (x,z): > 0 = the ring runs x -> z; the wall and cap orders follow it.
	var area: float = 0.0
	for i: int in count:
		var p0: Vector3 = rings[0][i]
		var p1: Vector3 = rings[0][(i + 1) % count]
		area += p0.x * p1.z - p1.x * p0.z
	if absf(area) < 1e-9:
		return "first ring has no area"
	var caps: String = str(shape.get("caps", "both"))
	# Outward normals of every side quad first (an edge is worn only where two faces meet at > 25 degrees).
	var nrm: Array[PackedVector3Array] = []
	for s: int in range(rings.size() - 1):
		var low0: PackedVector3Array = rings[s]
		var up0: PackedVector3Array = rings[s + 1]
		var flip0: bool = (area < 0.0) != (up0[0].y < low0[0].y)
		var row: PackedVector3Array = PackedVector3Array()
		for i: int in count:
			var j: int = (i + 1) % count
			var geo: Vector3 = (up0[j] - low0[i]).cross(up0[i] - low0[j])
			if geo.length_squared() < 1e-14:
				geo = (low0[j] - low0[i]).cross(up0[j] - low0[i])
			if geo.length_squared() < 1e-14:
				geo = (up0[j] - low0[i]).cross(up0[i] - low0[i])
			# Front order a,b,c,d (Godot: clockwise from the front) has the outward normal -(c-a)x(d-b).
			row.append((-geo).normalized() if not flip0 else geo.normalized())
		nrm.append(row)
	var cos_soft: float = cos(deg_to_rad(25.0))
	var last: int = rings.size() - 2
	for s: int in range(rings.size() - 1):
		var low: PackedVector3Array = rings[s]
		var up: PackedVector3Array = rings[s + 1]
		var flip: bool = (area < 0.0) != (up[0].y < low[0].y)
		for i: int in count:
			var j: int = (i + 1) % count
			var a: Vector3 = low[i]
			var b: Vector3 = low[j]
			var c: Vector3 = up[j]
			var d: Vector3 = up[i]
			var n: Vector3 = nrm[s][i]
			var w: float = maxf(((b - a).length() + (c - d).length()) * 0.5, 1e-4)
			var h: float = maxf(((d - a).length() + (c - b).length()) * 0.5, 1e-4)
			var soft_l: bool = n.dot(nrm[s][(i - 1 + count) % count]) > cos_soft
			var soft_r: bool = n.dot(nrm[s][j]) > cos_soft
			var soft_b: bool = (s == 0 and caps != "both") or (s > 0 and n.dot(nrm[s - 1][i]) > cos_soft)
			var soft_t: bool = (s == last and caps == "none") or (s < last and n.dot(nrm[s + 1][i]) > cos_soft)
			var ox: float = 1000.0 if soft_l else 0.0
			var oy: float = 1000.0 if soft_b else 0.0
			var wh: Vector2 = Vector2(ox + w + (1000.0 if soft_r else 0.0), oy + h + (1000.0 if soft_t else 0.0))
			var ua: Vector2 = Vector2(ox, oy)
			var ub: Vector2 = Vector2(ox + w, oy)
			var uc: Vector2 = Vector2(ox + w, oy + h)
			var ud: Vector2 = Vector2(ox, oy + h)
			if not flip:
				_tri(acc, mir, a, b, c, n, ua, ub, uc, wh)
				_tri(acc, mir, a, c, d, n, ua, uc, ud, wh)
			else:
				_tri(acc, mir, a, c, b, n, ua, uc, ub, wh)
				_tri(acc, mir, a, d, c, n, ua, ud, uc, wh)
	var top: PackedVector3Array = rings[rings.size() - 1]
	if rings.size() == 1 or caps == "top" or caps == "both":
		_cap(acc, mir, top, area > 0.0, Vector3.UP, rings.size() > 1)
	if rings.size() > 1 and caps == "both":
		_cap(acc, mir, rings[0], area < 0.0, Vector3.DOWN, true)
	return ""


## A fan from the centroid; `positive`: (centroid, p[i], p[i+1]) is the front order, else it is reversed.
static func _cap(acc: Acc, mir: Acc, ring: PackedVector3Array, positive: bool, n: Vector3, edged: bool = true) -> void:
	var cen: Vector3 = Vector3.ZERO
	for p: Vector3 in ring:
		cen += p
	cen /= float(ring.size())
	for i: int in ring.size():
		var p0: Vector3 = ring[i]
		var p1: Vector3 = ring[(i + 1) % ring.size()]
		# UV.x = the distance to the ring edge p0-p1 (linear over the fan triangle); a flat decal has no worn edge.
		var e: Vector3 = p1 - p0
		var hgt: float = (cen - p0).cross(e).length() / maxf(e.length(), 1e-6) if edged else 1000.0
		var u0: Vector2 = Vector2(0.0 if edged else 1000.0, 0.0)
		var uc: Vector2 = Vector2(hgt, 0.0)
		if positive:
			_tri(acc, mir, cen, p0, p1, n, uc, u0, u0, Vector2(-1.0, -1.0))
		else:
			_tri(acc, mir, cen, p1, p0, n, uc, u0, u0, Vector2(-1.0, -1.0))


# --- offline meshes -------------------------------------------------------------------------------------------------

## Sprint 156 r9 (spec `meshes`): meshes made offline with their own UVs (Blender bakes), each entry
## {"file": "<a .glb in the pack>", "m": "<a material of the spec>", "casts": bool (default true), "layers": int}. Every
## mesh node of the file becomes one MeshInstance3D under the layer, at the node's place in the file, drawn with the
## pack's material (the file's own materials, cameras and lights are not used). `casts` defaults to true even for a
## shader material, unlike the spec's own shapes (whose shader, emissive and alpha materials cast none): an offline mesh
## is a solid prop. Returns how many mesh nodes it built; an entry that names no known material, cannot be read or holds
## no mesh is warned about and skipped.
## Sprint 263: a file is read once however many entries name it (the entries share its meshes), and an entry may carry
## `"instances": [[x, y, z], [x, y, z, yaw_deg], [x, y, z, yaw_deg, scale], ...]` (placements in the pack's space: the
## scale is uniform, the yaw about +y): each mesh node of the file is then one MultiMeshInstance3D drawing every
## placement of it (the node's own place in the file is kept under the placement), so a pack lists one prop and its
## placements instead of a copy of the prop per place. An entry without `instances` is built as before.
func _glb_meshes(list: Array, mats: Dictionary, mat_cache: Dictionary[String, Material]) -> int:
	var built: int = 0
	for i: int in list.size():
		if typeof(list[i]) != TYPE_DICTIONARY:
			push_warning("xxi: --xxi-scenery: %s: meshes entry %d is not an object; ignored" % [_mission, i])
			continue
		var ed: Dictionary = DictRead.as_dict(list[i])
		var file: String = _str(ed.get("file", ""), "")
		var mname: String = _str(ed.get("m", ""), "")
		if not mats.has(mname):
			push_warning("xxi: --xxi-scenery: %s: meshes entry %d names the unknown material '%s'; ignored" % [
				_mission, i, mname])
			continue
		if not mat_cache.has(mname):
			mat_cache[mname] = _material(_dict(mats, mname), false, _dir)
		var mat: Material = mat_cache[mname]
		var read: Dictionary = _glb_nodes(file)
		if DictRead.as_bool(read.get("empty", false)):
			continue
		if not DictRead.as_bool(read["ok"]):
			push_warning("xxi: --xxi-scenery: %s: the mesh file %s cannot be read (error %d); ignored" % [
				_mission, file, DictRead.as_int(read["err"])])
			continue
		var casts: bool = _b(ed, "casts", true)
		var before: int = built
		var layers: int = int(_f(ed, "layers", 1.0))
		var places: Array[Transform3D] = []
		if ed.has("instances"):
			places = _instances(ed["instances"], i)
			if places.is_empty():
				continue
		for pair: Array in DictRead.as_array(read["nodes"]):
			var mesh: Mesh = pair[0]
			var xf: Transform3D = pair[1]
			var mi: GeometryInstance3D = null
			var count: int = 1
			if places.is_empty():
				var plain: MeshInstance3D = MeshInstance3D.new()
				plain.name = "glb156_%d_%d" % [i, built]
				plain.mesh = mesh
				plain.transform = xf
				mi = plain
			else:
				var mm: MultiMesh = MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh
				mm.instance_count = places.size()
				for k: int in places.size():
					mm.set_instance_transform(k, places[k] * xf)
				var multi: MultiMeshInstance3D = MultiMeshInstance3D.new()
				multi.name = "glb263_%d_%d" % [i, built]
				multi.multimesh = mm
				mi = multi
				count = places.size()
				instanced += count
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.layers = layers
			add_child(mi)
			built += 1
			meshes_built += 1
			if mesh is ArrayMesh:
				var am: ArrayMesh = mesh as ArrayMesh
				for s: int in am.get_surface_count():
					verts_built += am.surface_get_array_len(s) * count
		if built == before:
			push_warning("xxi: --xxi-scenery: %s: the mesh file %s holds no mesh; ignored" % [_mission, file])
	return built


## Sprint 263: the mesh nodes of one .glb of the pack, as {"ok": bool, "err": int, "nodes": Array of [Mesh, Transform3D]
## (the node's place in the file)} in the order the layer builds them. Read once per file: the answer is kept, so entries
## naming the same file share its meshes. Audit phase 3b: a failed read is kept too (`_glb_failed`), and a file that is a
## valid glTF binary with no mesh at all (the empty `*_in.glb` stubs of a pack: a zero-length buffer, which the importer
## reports as an error) answers `{"ok": true, "empty": true, "nodes": []}` without being given to the importer.
func _glb_nodes(file: String) -> Dictionary:
	if _glb_cache.has(file):
		return {"ok": true, "err": OK, "empty": _glb_empty.has(file), "nodes": _glb_cache[file]}
	if _glb_failed.has(file):
		return {"ok": false, "err": _glb_failed[file], "nodes": []}
	var path: String = _dir.path_join(file)
	if glb_has_no_mesh(path):
		_glb_cache[file] = []
		_glb_empty[file] = true
		return {"ok": true, "err": OK, "empty": true, "nodes": []}
	var ready: Array = _prebuilt_nodes(path)
	if not ready.is_empty():
		_glb_cache[file] = ready
		prebuilt_meshes += 1
		return {"ok": true, "err": OK, "nodes": ready}
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var err: Error = doc.append_from_file(path, state)
	var root: Node = doc.generate_scene(state) if err == OK else null
	if root == null:
		_glb_failed[file] = err
		return {"ok": false, "err": err, "nodes": []}
	var found: Array = []
	var nodes: Array[Node] = [root]
	var xforms: Array[Transform3D] = [Transform3D.IDENTITY]
	while not nodes.is_empty():
		var node: Node = nodes.pop_back()
		var xf: Transform3D = xforms.pop_back()
		if node is Node3D:
			var n3: Node3D = node as Node3D
			xf = xf * n3.transform
		var mesh: Mesh = null
		if node is ImporterMeshInstance3D:
			var imi: ImporterMeshInstance3D = node as ImporterMeshInstance3D
			if imi.mesh != null:
				mesh = imi.mesh.get_mesh()
		elif node is MeshInstance3D:
			var mi0: MeshInstance3D = node as MeshInstance3D
			mesh = mi0.mesh
		if mesh != null:
			found.append([mesh, xf])
		for child: Node in node.get_children():
			nodes.append(child)
			xforms.append(xf)
	root.free()
	_glb_cache[file] = found
	return {"ok": true, "err": OK, "nodes": found}


## Asks the loader threads for the prebuilt mesh files of the `meshes` entries `list`, so that they are read while the
## pictures are decoded and one beside the other; [method _prebuilt_nodes] waits for each where it needs it. Not headless:
## the dummy server's storage is not made for meshes and materials created on loader threads (measured: "Parameter
## material is null" in 3 of 4 starts), the real renderers' storage is; headless reads each file where it needs it.
func _request_prebuilt(list: Array) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for item: Variant in list:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var glb_name: String = _str(DictRead.as_dict(item).get("file", ""), "")
		if glb_name.is_empty():
			continue
		var file: String = "%s.%s" % [_dir.path_join(glb_name).get_basename(), PREBUILT_MESH]
		if _requested.has(file) or not FileAccess.file_exists(file):
			continue
		if ResourceLoader.load_threaded_request(file, "", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
			_requested[file] = true


## The mesh nodes of the .glb at `path` as the pack's prebuilt `<same name>.res` holds them (qa/loadh00_1218: the importer
## costs about 0.55 us per vertex, 1.1 s for an H00 kit of 2 million; the saved meshes load as they are uploaded), or [] when
## there is none. The file is a [Resource] with the meta `glb_bytes` (the size of the .glb it was made from) and `nodes`,
## [[Mesh, Transform3D], ...] in the importer's order. One made from another .glb, or not of this form, is warned about by
## name and the .glb is read instead.
func _prebuilt_nodes(path: String) -> Array:
	var file: String = "%s.%s" % [path.get_basename(), PREBUILT_MESH]
	if not FileAccess.file_exists(file):
		return []
	var glb: FileAccess = FileAccess.open(path, FileAccess.READ)
	var res: Resource = ResourceLoader.load_threaded_get(file) if _requested.erase(file) \
		else ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE)
	if glb == null or res == null or DictRead.as_int(res.get_meta("glb_bytes", 0)) != glb.get_length():
		push_warning("xxi: --xxi-scenery: %s: the prebuilt mesh %s is not of the .glb beside it; reading the .glb" % [_mission, file])
		return []
	var nodes: Array = _as_arr(res.get_meta("nodes", []))
	for item: Variant in nodes:
		var pair: Array = _as_arr(item)
		if pair.size() != 2 or not pair[0] is Mesh or not pair[1] is Transform3D:
			push_warning("xxi: --xxi-scenery: %s: the prebuilt mesh %s holds something else than [Mesh, Transform3D]; reading the .glb" % [_mission, file])
			return []
	return nodes


## Audit phase 3b: true when `path` is a glTF 2 binary whose JSON chunk (read alone, at most [constant GLB_JSON_MAX] bytes)
## parses and lists no mesh: `meshes` absent or an empty array. A file that cannot be opened, is not a glTF binary, has a
## larger or unreadable JSON chunk or lists any mesh answers false and is left to the importer, which names the fault.
static func glb_has_no_mesh(path: String) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 20:
		return false
	if f.get_32() != GLB_MAGIC or f.get_32() != 2:
		return false
	var _declared: int = f.get_32()
	var size: int = f.get_32()
	if f.get_32() != GLB_CHUNK_JSON or size <= 0 or size > GLB_JSON_MAX or size > f.get_length() - f.get_position():
		return false
	var json: JSON = JSON.new()
	if json.parse(f.get_buffer(size).get_string_from_utf8()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return false
	var doc: Dictionary = DictRead.as_dict(json.data)
	if not doc.has("meshes"):
		return true
	return typeof(doc["meshes"]) == TYPE_ARRAY and DictRead.as_array(doc["meshes"]).is_empty()


## Sprint 263: the placements of a `meshes` entry's `instances` as transforms: each item three to five finite numbers
## (x, y, z, yaw in degrees, uniform scale over 0). At most [constant INSTANCES_MAX]; an item that is not that is warned
## about and left out.
func _instances(raw: Variant, entry: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if typeof(raw) != TYPE_ARRAY:
		push_warning("xxi: --xxi-scenery: %s: meshes entry %d: `instances` is not a list; ignored" % [_mission, entry])
		return out
	var list: Array = DictRead.as_array(raw)
	var bad: int = 0
	for item: Variant in list:
		var a: Array = _as_arr(item)
		var ok: bool = a.size() >= 3 and a.size() <= 5 and out.size() < INSTANCES_MAX
		var v: PackedFloat64Array = PackedFloat64Array()
		for n: Variant in a:
			ok = ok and (typeof(n) == TYPE_FLOAT or typeof(n) == TYPE_INT) and is_finite(DictRead.as_float(n)) \
				and absf(DictRead.as_float(n)) <= 1.0e5
			v.append(DictRead.as_float(n) if ok else 0.0)
		if ok and a.size() == 5 and not v[4] > 0.0:
			ok = false
		if not ok:
			bad += 1
			continue
		var uniform: float = v[4] if v.size() == 5 else 1.0
		var yaw: float = deg_to_rad(v[3]) if v.size() >= 4 else 0.0
		out.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(uniform, uniform, uniform)), Vector3(v[0], v[1], v[2])))
	if bad > 0:
		push_warning("xxi: --xxi-scenery: %s: meshes entry %d: %d of %d `instances` are not 3 to 5 finite numbers (or beyond %d); left out" % [
			_mission, entry, bad, list.size(), INSTANCES_MAX])
	if out.is_empty():
		push_warning("xxi: --xxi-scenery: %s: meshes entry %d: no usable `instances`; ignored" % [_mission, entry])
	return out


# --- lights, rain, mirror -------------------------------------------------------------------------------------------

## The spec's lights: `omni`, `spot` and `dir` as the harness had them.
## Sprint 263 (both optional, a spec without them builds exactly as before):
## * `"flicker": {"amp": 0..1, "rate": Hz, "seed": n}` on any light: its energy is the given one times
##   [method XxiLighting.pack_flicker] of the layer's render clock (the summed frame deltas while it is drawn) -- never
##   game state or a random generator.
## * `"type": "shaft"`: a soft tinted shaft, a spot cone plus a pool on the floor where its axis lands. Keys as a `spot`
##   (`pos`, `dir` pointing down, `col`, `e`, `range` default 14, `angle` default 30, `atten` the fall-off along the
##   axis) and `soft` 0..1 (default 0.7; the cone's edge from hard to a long fall-off, unless `aatten` is given), and
##   `pool` {"e" (default a third of the shaft's), "range" (default the cone's footprint), "col" (default the shaft's),
##   "floor" (the floor's y, default 0), "lift" (default 0.4), "atten" (default 2)}: an omni light over the landing
##   point. A shaft whose axis does not point down has no pool (warned).
func _lights(list: Array) -> int:
	var built: int = 0
	for i: int in list.size():
		if typeof(list[i]) != TYPE_DICTIONARY:
			push_warning("xxi: --xxi-scenery: light %d is not an object" % i)
			continue
		var ld: Dictionary = DictRead.as_dict(list[i])
		var kind: String = str(ld.get("type", "omni"))
		var pos: Vector3 = _vec(ld.get("pos", null), Vector3.ZERO)
		var light: Light3D = null
		var cone: SpotLight3D = null
		if kind == "spot" or kind == "shaft":
			var shaft: bool = kind == "shaft"
			if shaft:
				_warn_not_numbers(ld, ["soft", "range", "angle", "atten", "aatten"], "shaft %d" % i, "its default is used")
			var sp: SpotLight3D = SpotLight3D.new()
			sp.spot_range = _f(ld, "range", 14.0 if shaft else 10.0)
			sp.spot_angle = _f(ld, "angle", 30.0 if shaft else 45.0)
			sp.spot_attenuation = _f(ld, "atten", 1.0)
			sp.spot_angle_attenuation = _f(ld, "aatten", lerpf(6.0, 0.7, clampf(_f(ld, "soft", 0.7), 0.0, 1.0)) if shaft else 1.0)
			light = sp
			cone = sp
		elif kind == "dir":
			var dl: DirectionalLight3D = DirectionalLight3D.new()
			dl.light_cull_mask = int(_f(ld, "mask", 1.0))
			light = dl
		elif kind == "omni":
			var om: OmniLight3D = OmniLight3D.new()
			om.omni_range = _f(ld, "range", 10.0)
			om.omni_attenuation = _f(ld, "atten", 1.0)
			light = om
		else:
			push_warning("xxi: --xxi-scenery: light %d has the unknown type '%s'" % [i, kind])
			continue
		if _b(ld, "wet", false):
			_wet_marked.append(ld)
		light.name = "bo146_light_%d" % i
		light.light_color = _col(ld.get("col", null), Color.WHITE)
		light.light_energy = _f(ld, "e", 1.0)
		light.light_specular = _f(ld, "spec", 1.0)
		light.shadow_enabled = _b(ld, "shadow", false)
		light.shadow_blur = _f(ld, "blur", 1.0)
		light.shadow_bias = _f(ld, "bias", light.shadow_bias)
		light.shadow_normal_bias = _f(ld, "nbias", light.shadow_normal_bias)
		light.light_cull_mask = int(_f(ld, "cull", float(light.light_cull_mask)))
		add_child(light)
		var flick: Variant = null
		if ld.has("flicker"):
			flick = XxiLighting.read_flicker(ld["flicker"])
			if flick is String:
				push_warning("xxi: --xxi-scenery: %s: light %d: %s; steady" % [_mission, i, str(flick)])
				flick = null
		if kind == "spot" or kind == "dir" or kind == "shaft":
			var dir: Vector3 = _vec(ld.get("dir", null), Vector3.DOWN)
			if dir.length_squared() < 1e-9:
				dir = Vector3.DOWN
			var up: Vector3 = Vector3.UP if absf(dir.normalized().dot(Vector3.UP)) < 0.999 else Vector3.RIGHT
			# what `look_at_from_position(pos, pos + dir, up)` sets, as a local transform (the layer and the scene root stand at
			# the world's origin; this needs no tree). It ends with `set_scale(original_scale)`, which rebuilds the basis from
			# its Euler angles: the same round trip here, so the basis is the same to the last bit (qa/sprint146/turnon: 1-px diffs)
			light.transform = Transform3D(Basis.looking_at((pos + dir) - pos, up), pos)
			light.scale = Vector3.ONE
			if kind == "shaft":
				_shaft_pool(ld, cone, pos, dir, i, flick)
		else:
			light.position = pos
		_add_flick(light, flick)
		built += 1
	return built


## Sprint 266: the spec's `wet` key, a wet floor under the lamps without a screen-space reflection (gl_compatibility has none).
## Each lamp gets one additive floor quad (shaders/xxi_wet_streak.gdshader): an anisotropic lobe of the lamp's reflection, wide along
## the view's ground direction (the long vertical smear of a lamp on a wet road), broken into lines by a ripple and gated by a
## procedural wet mask. One extra draw and a few dozen thousand cheap fragments per lamp; nothing else is touched, so a spec
## without `wet` builds exactly as before. Keys of `wet`:
## * `lamps`: [{"pos": [x, y, z] (the lamp's centre, y absolute: see below), "col": [r, g, b], "flicker": {amp, rate, seed},
##   "floor": y, plus any of the numbers below}]; spec lights with `"wet": true` join them (pos, col and flicker from the light).
##   `pos.y` is the lamp's ABSOLUTE height in the pack's world space, not an offset from `floor`: the lamp is left out unless it
##   is above `floor` + `lift`, and the shader reads the lamp's world position as given (the quad lies at `floor` + `lift`).
## * `floor` (default 0), `lift` (default 0.02): the floor plane and the quad's height over it; `on` false leaves it out.
## * the numbers (defaults of the shader unless given): `gain` (default 0.8), `reach` (m, the quad's half size, 5), `d0`
##   (falloff, 2.2), `ax` / `ay` (lobe widths across / along the view, slope units, 0.12 / 0.9), `core` (the lamp's narrow image,
##   0.5), `sheen` (a broad gloss lobe, 0.1), `dash` (0..1, the streak breaks into dashes along the view, 0.6), `rip`, `rip_f`, `rip_l` (ripple), `wet_s`, `wet_lo`, `wet_hi`, `wet_base` (patches of film),
##   `pool` / `pool_r` (a soft pool of the lamp on the deck, 0.2 / 2.4 m), `sat` (colour saturation, 0.7), `tile` / `tile_k` / `tile_gap` / `tile_ox` / `tile_oz`
##   (the streak and the pool break up on the deck tile grid: tile 2 m = one map cell, 0.55, seam 0.07, offset 0).
## * `shimmer`: ripple drift per second (default 0 = still), advanced by the layer's render clock like a flicker.
## * A number that is given as something else than a number is warned about (once per key and lamp) and taken as the
##   lamp's pack-wide value, else 0, as before.
## At most [constant WET_LAMPS_MAX] lamps (the rest warned). Returns the quads built.
func _wet(wd: Dictionary) -> int:
	var marked: Array[Dictionary] = _wet_marked.duplicate()
	_wet_marked.clear()
	if wd.is_empty() or not _b(wd, "on", true):
		return 0
	_warn_not_numbers(wd, WET_KEYS, "wet", "0 is used unless a lamp gives its own")
	_warn_not_numbers(wd, ["shimmer", "floor", "lift"], "wet", "0 is used")
	var shader: Shader = load(WET_SHADER) as Shader
	if shader == null:
		push_warning("xxi: --xxi-scenery: %s: %s cannot be loaded; no wet floor" % [_mission, WET_SHADER])
		return 0
	var items: Array[Dictionary] = []
	for raw: Variant in _arr(wd, "lamps"):
		if typeof(raw) != TYPE_DICTIONARY:
			push_warning("xxi: --xxi-scenery: %s: a wet lamp is not an object" % _mission)
			continue
		items.append(DictRead.as_dict(raw))
	items.append_array(marked)
	_wet_shimmer = _f(wd, "shimmer", 0.0)
	var floor_y: float = _f(wd, "floor", 0.0)
	var lift: float = _f(wd, "lift", WET_LIFT_M)
	var built: int = 0
	for i: int in items.size():
		var item: Dictionary = items[i]
		if built >= WET_LAMPS_MAX:
			push_warning("xxi: --xxi-scenery: %s: wet takes at most %d lamps; %d left out" % [_mission, WET_LAMPS_MAX, items.size() - i])
			break
		_warn_not_numbers(item, WET_KEYS, "wet lamp %d" % i, "the pack-wide value, else 0, is used")
		_warn_not_numbers(item, ["floor"], "wet lamp %d" % i, "the pack-wide floor is used")
		var pos: Vector3 = _vec(item.get("pos", null), Vector3.INF)
		var plane: float = _f(item, "floor", floor_y)
		if pos == Vector3.INF or pos.y <= plane + lift:
			push_warning("xxi: --xxi-scenery: %s: wet lamp %d needs a `pos` above its floor; left out" % [_mission, i])
			continue
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("lamp", pos)
		mat.set_shader_parameter("col", _col(item.get("col", null), Color(1.0, 0.62, 0.28)))
		var reach: float = 5.0
		for key: String in WET_KEYS:
			if item.has(key) or wd.has(key):
				var v: float = _f(item, key, _f(wd, key, 0.0))
				mat.set_shader_parameter(key, v)
				if key == "reach":
					reach = maxf(v, 0.5)
		var base_gain: float = _f(item, "gain", _f(wd, "gain", 0.8))
		mat.set_shader_parameter("gain", base_gain)
		var quad: PlaneMesh = PlaneMesh.new()
		quad.size = Vector2(reach * 2.0, reach * 2.0)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "bo266_wet_%d" % built
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1
		add_child(mi)
		mi.position = Vector3(pos.x, plane + lift, pos.z)
		_wet_mats.append(mat)
		if item.has("flicker"):
			var flick: Variant = XxiLighting.read_flicker(item["flicker"])
			if flick is Vector3:
				var fv: Vector3 = flick
				var wf: WetFlick = WetFlick.new()
				wf.mat = mat
				wf.base = base_gain
				wf.amp = fv.x
				wf.rate = fv.y
				wf.seed_value = int(fv.z)
				mat.set_shader_parameter("gain", base_gain * XxiLighting.pack_flicker(0.0, wf.amp, wf.rate, wf.seed_value))
				_wet_flicks.append(wf)
			else:
				push_warning("xxi: --xxi-scenery: %s: wet lamp %d: %s; steady" % [_mission, i, str(flick)])
		built += 1
	return built


## Sprint 266: one frame of the wet streaks: the flickering ones' gain and the ripple drift follow the layer's render clock
## (the summed frame deltas while it is drawn), never game state.
func _wet_follow(delta: float) -> void:
	if _wet_flicks.is_empty() and _wet_shimmer == 0.0:
		return
	_wet_t += delta
	for wf: WetFlick in _wet_flicks:
		wf.mat.set_shader_parameter("gain", wf.base * XxiLighting.pack_flicker(_wet_t, wf.amp, wf.rate, wf.seed_value))
	if _wet_shimmer != 0.0:
		for sm: ShaderMaterial in _wet_mats:
			sm.set_shader_parameter("phase", _wet_t * _wet_shimmer)


## Sprint 263: `light` flickers by `flick` (a Vector3 from [method XxiLighting.read_flicker], or null: it burns steady). Its
## energy is set now to the level at t = 0 (the layer's render clock starts at 0).
func _add_flick(light: Light3D, flick: Variant) -> void:
	if not flick is Vector3:
		return
	var fv: Vector3 = flick
	var fl: Flick = Flick.new()
	fl.light = light
	fl.base = light.light_energy
	fl.amp = fv.x
	fl.rate = fv.y
	fl.seed_value = int(fv.z)
	light.light_energy = fl.base * XxiLighting.pack_flicker(0.0, fl.amp, fl.rate, fl.seed_value)
	_flicks.append(fl)


## Sprint 263: the floor pool of a `shaft` light ([method _lights]): an omni light over the point where the shaft's axis
## lands on the floor plane, tinted like the shaft unless the pool says otherwise, flickering with it.
func _shaft_pool(ld: Dictionary, shaft: SpotLight3D, pos: Vector3, dir: Vector3, index: int, flick: Variant) -> void:
	var pd: Dictionary = _dict(ld, "pool")
	if ld.has("pool") and typeof(ld["pool"]) != TYPE_DICTIONARY:
		push_warning("xxi: --xxi-scenery: %s: shaft %d: `pool` is not an object; the pool's defaults are used" % [_mission, index])
	else:
		_warn_not_numbers(pd, ["e", "range", "atten", "floor", "lift"], "shaft %d pool" % index, "its default is used")
	var axis: Vector3 = dir.normalized() if dir.length_squared() > 1e-9 else Vector3.DOWN
	var floor_y: float = _f(pd, "floor", 0.0)
	if axis.y > -0.05 or pos.y <= floor_y:
		push_warning("xxi: --xxi-scenery: %s: shaft %d does not point down onto a floor below it; no pool" % [_mission, index])
		return
	var reach: float = (floor_y - pos.y) / axis.y
	var land: Vector3 = pos + axis * reach
	var pool: OmniLight3D = OmniLight3D.new()
	pool.name = "bo263_pool_%d" % index
	pool.omni_range = _f(pd, "range", maxf(1.5, reach * tan(deg_to_rad(minf(shaft.spot_angle, 80.0)))))
	pool.omni_attenuation = _f(pd, "atten", 2.0)
	pool.light_color = _col(pd.get("col", null), shaft.light_color)
	pool.light_energy = _f(pd, "e", shaft.light_energy / 3.0)
	pool.light_specular = shaft.light_specular
	pool.shadow_enabled = false
	pool.light_cull_mask = shaft.light_cull_mask
	add_child(pool)
	pool.position = Vector3(land.x, floor_y + _f(pd, "lift", 0.4), land.z)
	_add_flick(pool, flick)


## Thin rain streaks over the 3D view, one full-screen canvas pass on a layer behind the HUD (env "rain").
func _rain(rd: Dictionary, dir: String) -> void:
	if rd.is_empty():
		return
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "Rain146"
	layer.layer = -1
	var rect: ColorRect = ColorRect.new()
	_win_size = _window().size
	rect.size = Vector2(_win_size)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _shader(dir.path_join(_str(rd.get("shader", "rain146.gdshader"), "rain146.gdshader")))
	sm.set_shader_parameter("alpha", _f(rd, "alpha", 0.17))
	_rain_fade = rd.has("fade_h1")
	if _rain_fade:
		sm.set_shader_parameter("fade_h0", _f(rd, "fade_h0", 40.0))
		sm.set_shader_parameter("fade_h1", _f(rd, "fade_h1", 70.0))
	rect.material = sm
	layer.add_child(rect)
	add_child(layer)
	_rain_layer = layer
	_rain_rect = rect


## `mirror` = {div, plane_y, cull, mats, on, every, static_every, env, emit, blur}: the puddles' planar mirror. `cull`
## leaves the deck and the cone (their own layer) out. every = N: the mirror redraws every Nth frame.
func _mirror(md: Dictionary, mat_cache: Dictionary[String, Material], dir: String) -> void:
	if md.is_empty() or not _b(md, "on", true):
		return
	var render: Vector2 = _window().get_visible_rect().size
	_render_size = render
	var div: float = maxf(1.0, _f(md, "div", 2.0))
	_mir_div = div
	var vp: SubViewport = SubViewport.new()
	vp.name = "Mirror146"
	vp.size = Vector2i(maxi(16, roundi(render.x / div)), maxi(16, roundi(render.y / div)))
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if int(_f(md, "every", 1.0)) > 1:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam: Camera3D = Camera3D.new()
	cam.name = "MirrorCam146"
	cam.cull_mask = int(_f(md, "cull", 1048575.0))
	# its own environment (a copy of the world's): no glow, a cleared background, so the alpha is the mirror's coverage
	var ed: Dictionary = _dict(md, "env")
	if not ed.is_empty():
		for node: Node in _scene_root.find_children("*", "WorldEnvironment", true, false):
			var we: Environment = (node as WorldEnvironment).environment
			if we != null:
				var e2: Environment = we.duplicate() as Environment
				if not _b(ed, "glow", true):
					e2.glow_enabled = false
				if str(ed.get("bg", "")) == "clear":
					e2.background_mode = Environment.BG_CLEAR_COLOR
				cam.environment = e2
				break
	vp.add_child(cam)
	# `mirror.emit` = {div, cull}: the streaks' own source, a second, smaller mirror that sees only the hall layer
	# plus a marker bit (cull); the hall's shaders draw black when CAMERA_VISIBLE_LAYERS has the marker (occluders only),
	# the emitters (strips, lamp lens, beacon) draw their light, the units are not in it: no lit faces feed the streaks.
	var emd: Dictionary = _dict(md, "emit")
	var evp: SubViewport = null
	if not emd.is_empty():
		var ediv: float = maxf(1.0, _f(emd, "div", 4.0))
		_mire_div = ediv
		evp = SubViewport.new()
		evp.name = "MirrorEmit146"
		evp.size = Vector2i(maxi(16, roundi(render.x / ediv)), maxi(16, roundi(render.y / ediv)))
		evp.transparent_bg = true
		evp.msaa_3d = Viewport.MSAA_DISABLED
		evp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		evp.positional_shadow_atlas_size = 0
		evp.render_target_update_mode = vp.render_target_update_mode
		var ecam: Camera3D = Camera3D.new()
		ecam.name = "MirrorEmitCam146"
		ecam.cull_mask = int(_f(emd, "cull", 1048575.0))
		if cam.environment != null:
			var e3: Environment = cam.environment.duplicate() as Environment
			e3.fog_enabled = false
			e3.volumetric_fog_enabled = false
			e3.background_mode = Environment.BG_CLEAR_COLOR
			ecam.environment = e3
		evp.add_child(ecam)
		ecam.current = true
		_mire = evp
		_mirecam = ecam
	var bd: Dictionary = _dict(md, "blur")
	if not bd.is_empty():
		var bdiv: float = maxf(1.0, _f(bd, "div", 2.0))
		_mirb_div = bdiv
		var bvp: SubViewport = SubViewport.new()
		bvp.name = "MirrorBlur146"
		bvp.size = Vector2i(maxi(8, roundi(vp.size.x / bdiv)), maxi(8, roundi(vp.size.y / bdiv)))
		bvp.disable_3d = true
		bvp.transparent_bg = false
		bvp.msaa_2d = Viewport.MSAA_DISABLED
		bvp.render_target_update_mode = vp.render_target_update_mode
		var crect: ColorRect = ColorRect.new()
		crect.name = "MirrorBlurRect146"
		crect.position = Vector2.ZERO
		crect.size = Vector2(bvp.size)
		var bmat: Material = _material(bd, false, dir)
		if bmat is ShaderMaterial:
			(bmat as ShaderMaterial).set_shader_parameter("mir_tex", evp.get_texture() if evp != null else vp.get_texture())
		crect.material = bmat
		bvp.add_child(crect)
		_mirb_rect = crect
		bvp.add_child(vp)
		if evp != null:
			bvp.add_child(evp)
		add_child(bvp)
		_mirb = bvp
	else:
		add_child(vp)
		if evp != null:
			add_child(evp)
	cam.current = true
	_mir = vp
	_mircam = cam
	_mir_y = _f(md, "plane_y", 0.0)
	_mir_every = maxi(1, int(_f(md, "every", 1.0)))
	_mir_static = maxi(0, int(_f(md, "static_every", 0.0)))
	for mn: Variant in _arr(md, "mats"):
		var mkey: String = str(mn)
		if mat_cache.has(mkey) and mat_cache[mkey] is ShaderMaterial:
			var sm: ShaderMaterial = mat_cache[mkey] as ShaderMaterial
			sm.set_shader_parameter("mir_tex", vp.get_texture())
			sm.set_shader_parameter("mir_on", 1.0)
			if _mirb != null:
				sm.set_shader_parameter("mirb_tex", _mirb.get_texture())
				sm.set_shader_parameter("mirb_on", 1.0)
			sm.set_shader_parameter("plane_y", _mir_y)
			_mir_mats.append(sm)
			var r: Variant = sm.get_shader_parameter("rect")
			if r is Vector4:
				var rv: Vector4 = r
				_unit_rect = Rect2(rv.x, rv.y, rv.z - rv.x, rv.w - rv.y)


# --- per frame ------------------------------------------------------------------------------------------------------

## One frame's work for the game camera `mc` standing at `mc_global`: the mirror camera follows it, the units' positions
## go to the deck. [method _process] hands the window's camera; a test hands its own.
func follow(mc: Camera3D, mc_global: Transform3D) -> void:
	_frame_n += 1
	if _mir != null and _mircam != null:
		var cam: Camera3D = _mircam
		cam.projection = mc.projection
		cam.keep_aspect = mc.keep_aspect
		cam.fov = mc.fov
		cam.size = mc.size
		cam.near = mc.near
		cam.far = mc.far
		cam.frustum_offset = Vector2(mc.frustum_offset.x, -mc.frustum_offset.y)
		cam.h_offset = mc.h_offset
		cam.v_offset = -mc.v_offset
		var t: Transform3D = mc_global.orthonormalized()
		var bx: Vector3 = t.basis.x
		var by: Vector3 = t.basis.y
		var bz: Vector3 = t.basis.z
		var b2: Basis = Basis(Vector3(bx.x, -bx.y, bx.z), -Vector3(by.x, -by.y, by.z), Vector3(bz.x, -bz.y, bz.z))
		var mirrored: Transform3D = Transform3D(b2, Vector3(t.origin.x, 2.0 * _mir_y - t.origin.y, t.origin.z))
		cam.global_transform = mirrored
		if _mirecam != null:
			var ec: Camera3D = _mirecam
			ec.projection = cam.projection
			ec.keep_aspect = cam.keep_aspect
			ec.fov = cam.fov
			ec.size = cam.size
			ec.near = cam.near
			ec.far = cam.far
			ec.frustum_offset = cam.frustum_offset
			ec.h_offset = cam.h_offset
			ec.v_offset = cam.v_offset
			ec.global_transform = mirrored
		# every N > 1: the mirror redraws on every Nth frame only; the deck keeps the matrix of the frame it was drawn
		# with, so the reflection lags the camera by up to N-1 frames but never slides against its own texture
		var redraw: bool = _mir_every <= 1 or _frame_n % _mir_every == 0 or _frame_n == 1
		# mirror.static_every = S > 0: while the game camera stands still the mirror redraws every S-th frame only (the
		# units' idle motion in the puddles at 60/S fps); a moving camera keeps `every`; the first still frame redraws at once
		if _mir_static > 0 and _mir_every > 1:
			var moved: bool = not t.is_equal_approx(_mir_last) or mc.fov != _mir_lastfov or mc.size != _mir_lastsize
			_mir_since += 1
			if moved:
				redraw = _mir_since >= _mir_every or _frame_n == 1
			else:
				redraw = _mir_since >= _mir_static or _mir_was_moving
			_mir_was_moving = moved
			_mir_last = t
			_mir_lastfov = mc.fov
			_mir_lastsize = mc.size
			if redraw:
				_mir_since = 0
		# switched on again or shown again after a menu: the mirror's texture is stale, redraw at once
		if _redraw_now:
			_redraw_now = false
			redraw = true
			_mir_since = 0
		if redraw:
			# a camera out of the tree (a test's) has no projection to read yet
			if cam.is_inside_tree():
				var vpm: Projection = cam.get_camera_projection() * Projection(cam.get_camera_transform().affine_inverse())
				for sm: ShaderMaterial in _mir_mats:
					sm.set_shader_parameter("mir_vp", vpm)
			if _mir_every > 1:
				_mir.render_target_update_mode = SubViewport.UPDATE_ONCE
				if _mirb != null:
					_mirb.render_target_update_mode = SubViewport.UPDATE_ONCE
				if _mire != null:
					_mire.render_target_update_mode = SubViewport.UPDATE_ONCE
	if _unit_mats.is_empty() or not _unit_points.is_valid():
		return
	var update: Variant = _unit_points.call()
	if _unit_shader_points.is_empty():
		_unit_shader_points.resize(MAX_UNITS)
	elif update == null:
		return
	var points: PackedVector2Array = update if update != null else PackedVector2Array()
	_unit_shader_points.fill(Vector4.ZERO)
	var n: int = 0
	var area: Rect2 = _unit_rect.grow(UNIT_MARGIN_M)
	for p: Vector2 in points:
		if _unit_rect.size.x > 0.0 and not area.has_point(p):
			continue
		if n < MAX_UNITS:
			_unit_shader_points[n] = Vector4(p.x, p.y, 1.0, 0.0)
			n += 1
	for sm: ShaderMaterial in _unit_mats:
		sm.set_shader_parameter("unit_p", _unit_shader_points)
		sm.set_shader_parameter("unit_n", float(n))
