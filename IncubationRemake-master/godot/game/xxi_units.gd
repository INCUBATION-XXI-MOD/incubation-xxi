class_name XxiUnits
extends RefCounted

## Sprint 26, `--xxi-units`: the units drawn for the game camera, where a
## soldier is about 45 px tall -- the 1997 bodies and the `--hd-models`
## replacements alike. Opt-in, drawn only under the *enhanced* preset, and
## presentation only: nothing here enters a save, the canonical hash or the
## gameplay RNG, and no unit node, transform or timing changes -- every part is
## added beside the body ([method dress]).
##
## **The checker on the bodies** had two causes (`XXI_Century_Mod_Build/qa/
## sprint26/NOTES.md`): the hall's ambient occlusion pass ([XxiLighting]'s
## `xxi_ao.gdshader`, a 1.3 m hemisphere, 12 samples, a per-pixel turn and no
## blur, tuned for crates against the floor) found a figure's own limbs and the
## floor behind it and printed its per-pixel noise on the body; and a replaced
## body's sub-pixel relief and facets lit per pixel (normal map, specular).
## The first is cured at its cause: every body marks its pixels in the stencil
## buffer ([constant STENCIL_MARK]; a replaced body in its own opaque pass
## through [constant BODY_SHADER], a 1997 body through an overlay,
## [constant MARK_SHADER]) and the occlusion pass reads the mark and leaves
## them alone ([method mask_contact]). The second is eased in [constant
## BODY_SHADER]: the normal map fades and the roughness widens with the pixel's
## footprint.
##
## **The light**: a 1997 body's XXI ambient becomes a hemisphere with a rim on
## its upward-facing silhouette and a shoulder on what the lamps add
## (`scene.gdshaderinc`, global [constant GLOBAL_SWITCH]); a replaced body gets
## the same from [constant BODY_SHADER] and a dimmer camera fill
## ([constant FILL_ENERGY]).
##
## **The lamps** (sprint 39, part [constant OFF_LAMPS]): a replaced body is shaded
## by the hall's own lamps instead -- [constant LAMPS_SHADER]: XxiLighting's table
## per pixel through the body's normal and roughness maps, the sun's pass as a
## cool sky with the sun's shadow, a mirrored sky and a restrained cool rim, and
## the camera fill inside the shader at a lower gain (the fill light itself is
## taken off the body, [method dress_fill]). It builds on [constant OFF_LIGHT]: with that
## part off, this one is off too. The 1997 bodies already take the table's pools
## from their vertex normals in `scene.gdshaderinc` (sprint 16-19) and keep it
## as it was.
##
## **The contact shadow**: a soft dark disc under each unit's node
## ([constant CONTACT_SHADER]), a child of the node, so it follows the unit.
##
## `--xxi-off=unitmask`, `unitlight`, `contact`, `unitlamps`, `unitpaint`, `unitcast`, `unitveil` leave those parts out
## ([XxiLighting.parse_off]'s names). Draw order inside the transparent pass:
## the marks, the contact shadows, then the occlusion pass ([constant
## PRIORITY_MARK] < [constant PRIORITY_CONTACT] < [constant PRIORITY_AO]), all
## before the grid, the markers and the effects, which therefore are untouched.

const ARG: String = "--xxi-units"
## 0 or 1; read by `scene.gdshaderinc` and [constant CONTACT_SHADER].
const GLOBAL_SWITCH: StringName = &"xxi_units"
## The stencil value a body's pixels carry; the shaders spell it as a literal.
const STENCIL_MARK: int = 64
const OFF_MASK: String = "unitmask"
const OFF_LIGHT: String = "unitlight"
const OFF_CONTACT: String = "contact"
## Sprint 39: the replaced bodies under the hall's lamps ([constant LAMPS_SHADER]).
const OFF_LAMPS: String = "unitlamps"
## Sprint 49c: under the lamps, the painted material ([constant LAMPS_SHADER]'s `paint_on`: the real lights under a
## hue-keeping ceiling, the lamp highlight by roughness, the cool add-ons held back on a dark albedo, more of the
## normal map). Opt-in per model: only a model whose record asks for it ([constant HdModels.PAINT_META] on its
## material); every other model, and every model with this part off, is drawn exactly as before it.
const OFF_PAINT: String = "unitpaint"
## Sprint 106: a replaced part casts its shadow through its back faces only ([method _cast_back]). Measured
## (qa/sprint106/NOTES.md): the hall's spot lamps (16-bit shadow maps) shadowed a replaced body's own lit faces, as
## pale stripes and dark patches over a third to two thirds of an alien block-out's pixels; a part's back faces lie
## behind the faces the lamp lights, so the body still shadows the floor and its other parts, not its own skin.
const OFF_CAST: String = "unitcast"
## Sprint 106: under the lamps, the cool add-ons (mirrored sky, top sheen, rim) held back on an unpainted model's dark
## albedo and on a strong hue of any kind, as on a warm one ([constant LAMPS_SHADER]'s `veil_gate`; the painted
## material is untouched): the grey veil on a coloured alien shell.
const OFF_VEIL: String = "unitveil"
## The back-face caster's node name and its material's code: depth only, its front faces culled. It writes VERTEX
## (unchanged), so the renderer draws the shadow pass with this material and its culling: a material that leaves the
## vertex alone shares the default shadow material, which culls back faces (probe p4, qa/sprint106/NOTES.md).
const CASTER_NAME: String = "XxiBackCaster"
## Sprint 109: [method open_edges]' welding grid: corners within about 0.01 mm are one corner.
const WELD_PER_METRE: float = 100000.0
## Sprint 111: a counted mesh's open edges, kept on the mesh ([method _check_closed]), so a second body, mission or
## layer that casts the same mesh resource never counts it again.
const OPEN_META: StringName = &"xxi_open_edges"
const CASTER_CODE: String = "shader_type spatial;\nrender_mode unshaded, cull_front;\nvoid vertex() {\n\tVERTEX = VERTEX;\n}\n"
const BODY_SHADER: String = "res://game/charisma/xxi_unit_body.gdshader"
const LAMPS_SHADER: String = "res://game/charisma/xxi_unit_lamps.gdshader"
const MARK_SHADER: String = "res://game/shaders/xxi_unit_mark.gdshader"
const CONTACT_SHADER: String = "res://game/shaders/xxi_unit_contact.gdshader"
## The occlusion pass's own first line, after which [method mask_contact] adds
## the stencil test.
const AO_HEAD: String = "shader_type spatial;"
const AO_STENCIL: String = "\nstencil_mode read, compare_not_equal, 64;"
const PRIORITY_MARK: int = Material.RENDER_PRIORITY_MIN
const PRIORITY_CONTACT: int = Material.RENDER_PRIORITY_MIN + 1
const PRIORITY_AO: int = Material.RENDER_PRIORITY_MIN + 2
## A replaced body's camera fill under the flag ([constant HdModels.FILL_ENERGY]
## is 0.9): the hemisphere and the rim carry part of what it did. Look tuning,
## set by eye with the contact shadow's numbers below on the sprint 26 board
## frames (`XXI_Century_Mod_Build/qa/sprint26/NOTES.md`, `critique.json`):
## the p5 marine's median luma at the game camera 42 -> 45 with them.
const FILL_ENERGY: float = 0.7
## Follow the unit root, not individual animated bones. Only update the
## instance parameters when the floor elevation changes (including lifts).
class SeparationOrigin extends Node3D:
	var parts: Array[MeshInstance3D] = []
	var inverse_height: float = 1.0
	var last_y: float = INF

	func _notification(what: int) -> void:
		if what != NOTIFICATION_TRANSFORM_CHANGED or not is_inside_tree():
			return
		var floor_y: float = global_position.y
		if last_y == floor_y:
			return
		last_y = floor_y
		for part: MeshInstance3D in parts:
			if is_instance_valid(part):
				part.set_instance_shader_parameter(&"sep_origin", Vector2(floor_y, inverse_height))


## The contact shadow's radius against the unit type's height column, and its
## bounds in metres; the disc's height over the node (the floor).
const CONTACT_PER_HEIGHT: float = 0.65
const CONTACT_MIN: float = 0.55
const CONTACT_MAX: float = 2.4
const CONTACT_LIFT: float = 0.03
## The contact shadow's darkest share, at its centre (sprint 26 look tuning).
const CONTACT_STRENGTH: float = 0.6
## Sprint 39b, under the lamps ([constant OFF_LAMPS]): a wider, darker pool, so a warm body stops merging with
## the warm floor at the game camera (every unit's, the 1997 bodies' too). Look tuning, `qa/sprint39/NOTES.md` 39b.
const LAMPS_CONTACT_PER_HEIGHT: float = 1.05
const LAMPS_CONTACT_MAX: float = 3.2
const LAMPS_CONTACT_STRENGTH: float = 0.9
## The skirt's share of the pool's darkening under the lamps (the contact shader's `skirt`, 0.8 by default): a
## darker core at the feet.
const LAMPS_CONTACT_SKIRT: float = 0.55
const CONTACT_NAME: String = "XxiContactShadow"
## The cloaked body ([constant HdModels.CLOAK_META]): the scene behind it, bent through its plates, and a thin
## cold pulsing line round its silhouette ([constant CLOAK_RIM_SHADER], one pass per shift). A stencil value of
## their own (128, apart from [constant STENCIL_MARK]) keeps the line outside the body and one pixel deep. The
## refraction alone read as a dark stain at the game camera (two blind judges, 2026-12-19).
const CLOAK_SHADER: String = "res://game/charisma/ee_cloak.gdshader"
const CLOAK_RIM_SHADER: String = "res://game/charisma/ee_cloak_rim.gdshader"
## Diagonal shifts: four copies close the line round any edge without smoothed normals (rigid, hard-edged parts).
const CLOAK_RIM_SHIFTS: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
## After every cloaked part has written its stencil (they draw at priority 0).
const CLOAK_RIM_PRIORITY: int = 1
## Unit/floor separation (`--xxi-unit-sep[=GAIN]`, an XXI-only option the look file `xxi_look.json` switches with its part
## "unit_separation"; off without the flag): a dark replaced body (a near-black under-suit, brown chitin) has the same value
## as the dark wet floor round it (measured, qa/judge_kit/README.md: unit median luma 29-34 against a floor of 33-38, Michelson
## contrast 0.02-0.13 against the pre-check's 0.16), so the judges read "muddy, the legs vanish". [constant LAMPS_SHADER]
## adds, to dark albedos only, a value lift and a cool rim weighted toward the feet. The contact disc blends a soft bounce behind a tighter core.
## no light is added to the scene, nothing for a pale body. The flag's bare form is [constant SEP_DEFAULT]; `=GAIN` is a factor
## of that look in [constant SEP_MIN]..[constant SEP_MAX] (0 = off). Presentation only: no save, hash, rule or timing.
const SEP_ARG: String = "--xxi-unit-sep"
const SEP_DEFAULT: float = 1.0
const SEP_MIN: float = 0.0
const SEP_MAX: float = 3.0

## Set by main from the preset ([method set_active]).
var active: bool = false
## Phase 4b (`--xxi-tone`): true makes the lamps shader's own shoulder inert ([method XxiTone.unit_overrides]). Set by
## the caller right after [method create], before any body is dressed.
var tone_curve: bool = false
## The separation's gain ([constant SEP_ARG]); 0 leaves every replaced body as it was. Set by [method create].
var separation: float = 0.0
var _off: PackedStringArray = PackedStringArray()
var _mark: ShaderMaterial = null
var _contact: ShaderMaterial = null
var _disc: PlaneMesh = null
var _body_shader: Shader = null
## Sprint 39: [constant LAMPS_SHADER], null with [constant OFF_LAMPS] or [constant OFF_LIGHT] (or when it
## does not load).
var _lamps_shader: Shader = null
## A replaced body's material -> its twin under the flag, one per model.
var _twins: Dictionary[Material, ShaderMaterial] = {}
## Sprint 106: the back-face casters' material ([constant CASTER_CODE]), null with [constant OFF_CAST].
var _caster: ShaderMaterial = null
## Sprint 109: the meshes [method _cast_back] has checked for open edges, by instance id (each counted once).
var _checked: Dictionary[int, bool] = {}
## Sprint 111: the counts still running on the worker pool, by mesh instance id: `{"task": id, "out": [count],
## "label": String, "mesh": WeakRef}` ([method _check_closed]).
var _counting: Dictionary[int, Dictionary] = {}
## Sprint 111: what the finished counts found, by label ([method mesh_label]): open edges, 0 for a closed mesh.
var _found: Dictionary[String, int] = {}
## Sprint 111: [member _found]'s open meshes when the last summary was printed, and that line ("" before any).
var _summarised: int = 0
var last_summary: String = ""
## Sprint 111: how many summary lines this layer has printed, and the labels given out so far ([method mesh_label],
## a second mesh under a taken name gets " #2", " #3", ...).
var summary_lines: int = 0
var _named: Dictionary[String, bool] = {}


static func requested(args: PackedStringArray) -> bool:
	return args.has(ARG)


## The gain `--xxi-unit-sep[=GAIN]` asks for in `args`, 0.0 without the flag. A gain that is not a number in
## [constant SEP_MIN]..[constant SEP_MAX] is refused by name and the option stays off.
static func separation_from_args(args: PackedStringArray) -> float:
	var gain: float = 0.0
	for arg: String in args:
		if arg == SEP_ARG:
			gain = SEP_DEFAULT
		elif arg.begins_with(SEP_ARG + "="):
			var text: String = arg.trim_prefix(SEP_ARG + "=")
			if not text.is_valid_float() or float(text) < SEP_MIN or float(text) > SEP_MAX:
				push_warning("xxi units: %s needs a number from %s to %s; the separation stays off" % [
					arg, str(SEP_MIN), str(SEP_MAX)])
				return 0.0
			gain = float(text)
	return gain


## Whether `args` leave out any of this layer's parts (`--xxi-off=`), which
## means nothing without [constant ARG].
static func parts_off(args: PackedStringArray) -> bool:
	var off: PackedStringArray = XxiLighting.parse_off(args)["off"]
	return off.has(OFF_MASK) or off.has(OFF_LIGHT) or off.has(OFF_CONTACT) or off.has(OFF_LAMPS) or off.has(OFF_PAINT) \
		or off.has(OFF_CAST) or off.has(OFF_VEIL)


## The layer for `args`, or null without [constant ARG]. A shader that does not
## load is refused by name and that part left out.
static func create(args: PackedStringArray) -> XxiUnits:
	if not requested(args):
		return null
	var made: XxiUnits = XxiUnits.new()
	made._off = XxiLighting.parse_off(args)["off"]
	made.separation = separation_from_args(args)
	if not made._off.has(OFF_MASK):
		made._mark = _material(MARK_SHADER, PRIORITY_MARK)
	if not made._off.has(OFF_CONTACT):
		made._contact = _material(CONTACT_SHADER, PRIORITY_CONTACT)
		made._disc = PlaneMesh.new()
		made._disc.size = Vector2(2.0, 2.0)
	made._body_shader = load(BODY_SHADER) as Shader
	if made._body_shader == null:
		push_warning("xxi units: %s does not load; replaced bodies keep their shader" % BODY_SHADER)
	if made.lamps_on():
		made._lamps_shader = load(LAMPS_SHADER) as Shader
		if made._lamps_shader == null:
			push_warning("xxi units: %s does not load; replaced bodies keep sprint 26's light" % LAMPS_SHADER)
	if made._contact != null and made._lamps_shader != null:
		made._contact.set_shader_parameter(&"skirt", LAMPS_CONTACT_SKIRT)
	if not made._off.has(OFF_CAST):
		var cast: Shader = Shader.new()
		cast.code = CASTER_CODE
		made._caster = ShaderMaterial.new()
		made._caster.shader = cast
	print("xxi units: on (off: %s)" % ", ".join(made._off))
	return made


static func _material(path: String, priority: int) -> ShaderMaterial:
	var shader: Shader = load(path) as Shader
	if shader == null:
		push_warning("xxi units: %s does not load; that part is left out" % path)
		return null
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority
	return material


func has_off(part: String) -> bool:
	return _off.has(part)


## Whether the replaced bodies are drawn under the hall's lamps ([constant OFF_LAMPS]); it builds on
## [constant OFF_LIGHT], so either part off leaves it out.
func lamps_on() -> bool:
	return not _off.has(OFF_LAMPS) and not _off.has(OFF_LIGHT)


func set_active(on: bool) -> void:
	active = on
	RenderingServer.global_shader_parameter_set(GLOBAL_SWITCH,
		1.0 if on and not _off.has(OFF_LIGHT) else 0.0)
	if _contact != null:
		_contact.set_shader_parameter(&"strength", contact_strength() if on else 0.0)


## Dress one unit's `node` and its `body` (built by [method CharismaBody.create]),
## a type `height` metres tall: the stencil mark on every 1997 part, the twin
## material on every replaced one, the contact shadow under the node. Nothing
## outside the enhanced preset. Presentation only: no transform, pose or
## timing is touched.
func dress(node: Node3D, body: CharismaBody, height: float) -> void:
	if not active:
		return
	var cloaked: bool = false
	var origin: SeparationOrigin = null
	for child: Node in body.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = child as MeshInstance3D
		var own: ShaderMaterial = part.material_override as ShaderMaterial
		if own != null and own.shader != null and own.shader.resource_path == HdModels.SHADER:
			var twin: ShaderMaterial = _twin(own)
			if twin != null:
				part.material_override = twin
				if separation > 0.0 and twin.shader == _lamps_shader and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
					if origin == null:
						origin = SeparationOrigin.new()
						origin.inverse_height = 1.0 / maxf(height, 0.1)
						origin.set_notify_transform(true)
					origin.parts.append(part)
			if twin != null and twin.has_meta(HdModels.CLOAK_META):
				_uncast(part)
			else:
				_cast_back(body, part)
		elif own == null and _mark != null:
			part.material_overlay = _mark
		if part.material_override != null and part.material_override.has_meta(HdModels.CLOAK_META):
			cloaked = true
	if origin != null:
		# A second dress of the same node replaces the first origin instead of stacking another.
		var previous: Node = node.get_node_or_null(NodePath("XxiSeparationOrigin"))
		if previous != null:
			node.remove_child(previous)
			previous.queue_free()
		origin.name = "XxiSeparationOrigin"
		node.add_child(origin)
	if not cloaked and _contact != null and node.get_node_or_null(NodePath(CONTACT_NAME)) == null:
		var disc: MeshInstance3D = MeshInstance3D.new()
		disc.name = CONTACT_NAME
		disc.mesh = _disc
		disc.material_override = _contact
		if origin != null:
			disc.set_instance_shader_parameter(&"bounce_gain", minf(separation, 1.0))
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var radius: float = contact_radius(height)
		disc.scale = Vector3(radius, 1.0, radius)
		disc.position = Vector3(0.0, CONTACT_LIFT, 0.0)
		node.add_child(disc)


## Sprint 106 ([constant OFF_CAST]): replaced `part` casts through its back faces only. A shadow stand-in
## (shadows-only already, [method CharismaBody._stand_ins]) takes the caster material; a part that casts gets a
## shadows-only child with the same mesh, skin and layers and casts none itself, so the child is posed, shown and
## hidden with it. A part that casts nothing is left alone, so a second dressing adds nothing. The child draws the
## mesh the part draws, and follows its swaps ([method CharismaBody.follow_mesh], sprint 109): a far body's light mesh
## casts the light shadow, as the part itself did before sprint 106, and a near one the full mesh. A skinned part's
## skeleton path is carried one level up (an empty one stays empty: no skeleton, as on the part).
## Closed meshes only cast this way: an open, one-sided face has no back face to draw. Sprint 109: every mesh that
## will cast so (a stand-in, a part's full and light meshes) is checked once ([method open_edges]); it still casts
## through its back faces, where it has them. Sprint 111: counted off the main thread and summed up in one line
## ([method _check_closed]).
func _cast_back(body: CharismaBody, part: MeshInstance3D) -> void:
	if _caster == null or part.mesh == null:
		return
	if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		_check_closed(part.mesh, mesh_label(body, part, "shadow"))
		part.material_override = _caster
		return
	if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return
	_check_closed(body.full_mesh(part), mesh_label(body, part, ""))
	_check_closed(body.light_mesh(part), mesh_label(body, part, "light"))
	var caster: MeshInstance3D = MeshInstance3D.new()
	caster.name = CASTER_NAME
	body.follow_mesh(part, caster)
	caster.layers = part.layers
	caster.material_override = _caster
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if part.skin != null:
		caster.skin = part.skin
		if part.skeleton.is_empty() or part.skeleton.is_absolute():
			caster.skeleton = part.skeleton
		else:
			caster.skeleton = NodePath("../" + String(part.skeleton))
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.add_child(caster)


## Sprint 111: `body`'s `part` as the summary names it: model / part, plus `kind` (a stand-in is named by the part it
## stands in for).
static func mesh_label(body: CharismaBody, part: MeshInstance3D, kind: String) -> String:
	var named: Node = part.get_parent() if kind == "shadow" and part.get_parent() != body else part
	var label: String = "%s/%s" % [String(body.name).trim_prefix("body_"), String(named.name)]
	return label if kind.is_empty() else "%s %s" % [label, kind]


## Sprint 109, made cheap in sprint 111: `mesh` (cast through its back faces, named `label`) is counted once. A mesh
## whose count is known ([constant OPEN_META], set by an earlier count in this run) is recorded at once; any other is
## read back here and counted on the worker pool ([method open_edges_of]), so a mission load pays only the read-back
## (about 0.4 ms a mesh; the count was about 12 ms). The finished counts are collected each frame ([method _poll]) and,
## when none is left, summed up in one warning line ([method summary_line]).
func _check_closed(mesh: Mesh, label: String) -> void:
	if mesh == null or _checked.has(mesh.get_instance_id()):
		return
	_checked[mesh.get_instance_id()] = true
	# Two meshes under one name stay two entries.
	var named: String = label
	var copy: int = 2
	while _named.has(named):
		named = "%s #%d" % [label, copy]
		copy += 1
	_named[named] = true
	if mesh.has_meta(OPEN_META):
		# Known: recorded now, summed up with the rest of this frame's meshes at the next frame (one line, not one
		# per mesh).
		_record(named, DictRead.as_int(mesh.get_meta(OPEN_META)))
	else:
		var out: Array = [-1]
		var task: int = WorkerThreadPool.add_task(_count_task.bind(edge_surfaces(mesh), out), false, "xxi open edges")
		_counting[mesh.get_instance_id()] = {"task": task, "out": out, "label": named, "mesh": weakref(mesh)}
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and not tree.process_frame.is_connected(_poll):
		tree.process_frame.connect(_poll)


## Sprint 111: the worker pool's half of [method _check_closed]: no engine object is touched, only the arrays.
static func _count_task(surfaces: Array, out: Array) -> void:
	out[0] = open_edges_of(surfaces)


## Sprint 111: collects the finished counts (every frame while any runs); `wait` collects all of them, waiting.
func _poll(wait: bool = false) -> void:
	for id: int in _counting.keys():
		var entry: Dictionary = _counting[id]
		var task: int = DictRead.as_int(entry["task"])
		if not wait and not WorkerThreadPool.is_task_completed(task):
			continue
		var _done: Error = WorkerThreadPool.wait_for_task_completion(task)
		var open: int = DictRead.as_int(DictRead.as_array(entry["out"])[0])
		var ref: WeakRef = entry["mesh"]
		var mesh: Mesh = ref.get_ref()
		if mesh != null:
			mesh.set_meta(OPEN_META, open)
		_record(DictRead.as_string(entry["label"]), open)
		_counting.erase(id)
	if _counting.is_empty():
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		if tree != null and tree.process_frame.is_connected(_poll):
			tree.process_frame.disconnect(_poll)
		_summarise()


## Sprint 111: waits for every count still running and prints the summary at once (tests).
func finish_checks() -> void:
	_poll(true)


func _notification(what: int) -> void:
	# No count may outlive the layer: its task holds this object's method.
	if what == NOTIFICATION_PREDELETE and not _counting.is_empty():
		for id: int in _counting:
			var _done: Error = WorkerThreadPool.wait_for_task_completion(DictRead.as_int(_counting[id]["task"]))
		_counting.clear()


func _record(label: String, open: int) -> void:
	_found[label] = maxi(open, DictRead.as_int(_found.get(label, 0)))


## Sprint 111: one warning line once nothing is being counted and more open meshes are known than the last line said.
func _summarise() -> void:
	if not _counting.is_empty():
		return
	var line: String = summary_line(_found)
	var open: int = 0
	for label: String in _found:
		open += 1 if _found[label] > 0 else 0
	if line.is_empty() or open == _summarised:
		return
	_summarised = open
	last_summary = line
	summary_lines += 1
	push_warning(line)


## Sprint 111: the summary of `found` (label -> open edges): how many of the checked meshes are open and the three
## with the most open edges (ties by name); "" when none is.
static func summary_line(found: Dictionary[String, int]) -> String:
	var open: Array[String] = []
	for label: String in found:
		if found[label] > 0:
			open.append(label)
	if open.is_empty():
		return ""
	open.sort_custom(func(a: String, b: String) -> bool:
		return found[a] > found[b] or (found[a] == found[b] and a < b))
	var worst: PackedStringArray = PackedStringArray()
	for label: String in open.slice(0, 3):
		worst.append("%s %d" % [label, found[label]])
	return ("xxi units: %d of %d back-face casting meshes are not closed (most open edges: %s): they cast no shadow "
		+ "where they are open (--xxi-off=%s casts their front faces)") % [open.size(), found.size(),
		", ".join(worst), OFF_CAST]


## Sprint 109: how many edges of `mesh`'s triangles bound a hole: an edge used by an odd number of triangles, the
## corners welded by position on a [constant WELD_PER_METRE] grid (a mesh splits a corner per normal and UV, and a
## seam's two copies can differ in the last bits) and degenerate triangles skipped. 0 for a
## closed mesh, which has a back face behind every front face. Every triangle surface counts together, as one mesh.
static func open_edges(mesh: Mesh) -> int:
	return open_edges_of(edge_surfaces(mesh))


## Sprint 111: [method open_edges]' input read back from `mesh`: per triangle surface `[positions, order]` (the
## index list, or every vertex in turn when it has none).
static func edge_surfaces(mesh: Mesh) -> Array:
	var surfaces: Array = []
	var built: ArrayMesh = mesh as ArrayMesh
	for surface: int in mesh.get_surface_count():
		# A primitive mesh (box, sphere) is triangles; an array mesh says what it holds.
		if built != null and built.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			order = arrays[Mesh.ARRAY_INDEX]
		else:
			order.resize(points.size())
			for at: int in points.size():
				order[at] = at
		surfaces.append([points, order])
	return surfaces


## Sprint 111: [method open_edges]' count over [method edge_surfaces]' arrays. Pure: safe on a worker thread.
static func open_edges_of(surfaces: Array) -> int:
	var welded: Dictionary[Vector3i, int] = {}
	var uses: Dictionary[Vector2i, int] = {}
	for entry: Variant in surfaces:
		var pair: Array = entry
		var points: PackedVector3Array = pair[0]
		var order: PackedInt32Array = pair[1]
		var ids: PackedInt32Array = PackedInt32Array()
		ids.resize(points.size())
		for at: int in points.size():
			var scaled: Vector3 = points[at] * WELD_PER_METRE
			var point: Vector3i = Vector3i(scaled.round())
			if not welded.has(point):
				welded[point] = welded.size()
			ids[at] = welded[point]
		for first: int in range(0, order.size() - 2, 3):
			var a: int = ids[order[first]]
			var b: int = ids[order[first + 1]]
			var c: int = ids[order[first + 2]]
			if a == b or b == c or a == c:
				continue
			for edge: Vector2i in [Vector2i(mini(a, b), maxi(a, b)), Vector2i(mini(b, c), maxi(b, c)),
					Vector2i(mini(a, c), maxi(a, c))]:
				uses[edge] = uses.get(edge, 0) + 1
	var open: int = 0
	for edge: Vector2i in uses:
		if uses[edge] % 2 == 1:
			open += 1
	return open


## The contact shadow's radius for a unit type `height` metres tall (sprint 39b: wider under the lamps).
func contact_radius(height: float) -> float:
	if _lamps_shader != null:
		return clampf(height * LAMPS_CONTACT_PER_HEIGHT, CONTACT_MIN, LAMPS_CONTACT_MAX)
	return clampf(height * CONTACT_PER_HEIGHT, CONTACT_MIN, CONTACT_MAX)


## The contact shadow's darkest share while shown (sprint 39b: darker under the lamps).
func contact_strength() -> float:
	return LAMPS_CONTACT_STRENGTH if _lamps_shader != null else CONTACT_STRENGTH


## `own`'s twin with [constant LAMPS_SHADER] (sprint 39; [constant BODY_SHADER] with
## [constant OFF_LAMPS]) and the same maps, made once.
func _twin(own: ShaderMaterial) -> ShaderMaterial:
	var lamps: bool = _lamps_shader != null
	if _body_shader == null and not lamps:
		return null
	if not _twins.has(own):
		var twin: ShaderMaterial = ShaderMaterial.new()
		twin.shader = _lamps_shader if lamps else _body_shader
		for key: StringName in [&"albedo_map", &"orm_map", &"normal_map", &"emission_map"]:
			var value: Variant = own.get_shader_parameter(key)
			if value != null:
				twin.set_shader_parameter(key, value)
		if is_same(own.get_meta(HdModels.CLOAK_META, false), true) and _cloak(twin):
			_twins[own] = twin
			return twin
		if not lamps:
			var ambient: Variant = own.get_shader_parameter(&"ambient")
			if ambient != null:
				twin.set_shader_parameter(&"ambient", ambient)
			twin.set_shader_parameter(&"light_on", 0.0 if _off.has(OFF_LIGHT) else 1.0)
		else:
			# Sprint 49c: the painted material where the model's record opts in (and `unitpaint` is not off), else
			# the shader's light as it was.
			twin.set_shader_parameter(&"paint_on", 1.0 if paints(own) else 0.0)
			# Sprint 106: the veil gate (the shader reads it on an unpainted model only).
			twin.set_shader_parameter(&"veil_gate", 0.0 if _off.has(OFF_VEIL) else 1.0)
			# The unit/floor separation (0 without `--xxi-unit-sep`: the shader's own light as it was).
			twin.set_shader_parameter(&"sep_gain", separation)
			if tone_curve:
				var inert: Dictionary[StringName, float] = XxiTone.unit_overrides()
				for pname: StringName in inert:
					twin.set_shader_parameter(pname, inert[pname])
		_twins[own] = twin
	return _twins[own]


## Turn `twin` into the cloak with its rim passes; false (the body keeps its lit twin) when a shader does not load.
func _cloak(twin: ShaderMaterial) -> bool:
	var cloak: Shader = load(CLOAK_SHADER) as Shader
	var rim: Shader = load(CLOAK_RIM_SHADER) as Shader
	if cloak == null or rim == null:
		push_warning("xxi units: %s or %s does not load; the body is not cloaked" % [CLOAK_SHADER, CLOAK_RIM_SHADER])
		return false
	twin.shader = cloak
	twin.set_meta(HdModels.CLOAK_META, true)
	var last: ShaderMaterial = twin
	for shift: Vector2 in CLOAK_RIM_SHIFTS:
		var line: ShaderMaterial = ShaderMaterial.new()
		line.shader = rim
		line.set_shader_parameter(&"shift", shift)
		line.render_priority = CLOAK_RIM_PRIORITY
		last.next_pass = line
		last = line
	return true


## A cloaked part casts no shadow: an opaque shadow under it gives the body away (a shadows-only stand-in is
## hidden).
func _uncast(part: MeshInstance3D) -> void:
	if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		part.hide()
	else:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Sprint 49c: whether the replaced part with material `own` takes the painted material: its record opted in
## ([constant HdModels.PAINT_META]) and [constant OFF_PAINT] is not off.
func paints(own: Material) -> bool:
	return not _off.has(OFF_PAINT) and own != null and is_same(own.get_meta(HdModels.PAINT_META, false), true)


## Give the occlusion pass of `lighting` (null: none) a shader that skips the
## marked pixels, drawn after the marks and the contact shadows. The pass's
## own code with the stencil test added, so the occlusion itself is exactly
## [XxiLighting]'s. Left alone with `--xxi-off=unitmask`.
func mask_contact(lighting: XxiLighting) -> void:
	if lighting == null or _off.has(OFF_MASK):
		return
	var material: ShaderMaterial = lighting.contact_material()
	if material == null or material.shader == null:
		return
	var code: String = material.shader.code
	if code.contains("stencil_mode"):
		push_warning("xxi units: the occlusion pass already has a stencil test; left as it is")
		return
	if not code.contains(AO_HEAD):
		push_warning("xxi units: the occlusion pass's shader has no '%s' line; units not masked" % AO_HEAD)
		return
	var masked: Shader = Shader.new()
	masked.code = code.replace(AO_HEAD, AO_HEAD + AO_STENCIL)
	material.shader = masked
	material.render_priority = PRIORITY_AO


## The fill light's energy under the flag ([method dress_fill]).
func fill_energy(original: float) -> float:
	return original if _off.has(OFF_LIGHT) else FILL_ENERGY


## The camera's fill ([method HdModels.fill_light]) under the flag; main calls it once, as it makes the fill.
## Sprint 39: under the lamps ([constant OFF_LAMPS]) it lights nothing (cull mask 0): [constant LAMPS_SHADER]
## draws a fill of its own, and takes every directional light on the body's layer for the sun's pass.
func dress_fill(fill: DirectionalLight3D) -> void:
	fill.light_energy = fill_energy(fill.light_energy)
	if _lamps_shader != null:
		fill.light_cull_mask = 0


## Sprint 39: one plain material per replaced-body shader this layer draws with, for the look's load-time
## shader warm-up ([method XxiLighting.warm_extra]): their light-pass and shadow variants would otherwise
## compile at the first weapon-fire light on a body. A campaign's soldiers are placed after the load, so the
## twins themselves may not exist yet; the program is the shader's, whatever maps a twin binds. With the lamps
## the two cloak shaders join it (a cloaked body's light pass would compile on the first shot that lights it).
## Empty without the lamps: sprint 26's shader was never warmed, and the part off leaves everything as it was.
func warm_materials() -> Array[Material]:
	var out: Array[Material] = []
	if _lamps_shader != null:
		var plain: ShaderMaterial = ShaderMaterial.new()
		plain.shader = _lamps_shader
		out.append(plain)
		for path: String in [CLOAK_SHADER, CLOAK_RIM_SHADER]:
			var cloaked: ShaderMaterial = ShaderMaterial.new()
			cloaked.shader = load(path) as Shader
			if cloaked.shader != null:
				out.append(cloaked)
	return out
