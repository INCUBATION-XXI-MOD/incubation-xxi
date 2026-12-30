extends RefCounted

## W1b measurement tool (audit 2026-12-16, qa/prof_2026-12-16): the exclusive start-up timeline, the per-resource GPU
## memory ledger and the per-frame counter CSV, behind `--xxi-profile`. Debug only: main loads this script by path when
## the switch is given and never otherwise (like xxi_memlog.gd), nothing here is created, read or printed without it,
## so a run without the switch is bit-identical (pixels, hash, saves). Presentation tooling only: it reads timers,
## `Performance` monitors and `RenderingServer` sizes and writes files named by `--xxi-profile-out=`; it never changes the
## world. The A/B toggles (`--xxi-profile-ab=`) change only what is drawn, and only in a run that asked for them.
##
## It duck-types xxi_memlog.gd (`begin_build`, `mark`, `note`, `rows`), so main's existing `_memlog` calls feed it.
## No `class_name`: HdModels and XxiLighting reach it through `Engine.get_meta(META)` and call it by name.
##
## **The timeline is exclusive**: every microsecond since engine start (`Time.get_ticks_usec`, which counts from the
## engine's own start) belongs to exactly one name, so the names sum to the total by construction. How much of the total
## has a real name is the coverage: `script` is time in scripts that no `mark`/`enter` named, `frame.gap` the time
## between a frame's draw and the next process step, `render*` the CPU side of a draw (shader and pipeline compiles, buffer
## and texture uploads land here), `process_frame -> frame_pre_draw` is `script*`. The key is `<tag>|<name>`; the tag is
## `boot` until the first build, then `b<N>` for the Nth `_build`, then what the harness sets ([method tag]).
##
## **The ledger** lists every texture and mesh the HD loaders make, by instance (shared pages once), with the bytes
## the engine holds: a texture's whole image data (all mip levels; the compatibility renderer counts exactly this, see
## probe_api.gd in this folder: BC3 4096 with mips 10.667 MB = data size) and a mesh's vertex, attribute, skin and index
## buffers from `RenderingServer.mesh_get_surface` (a 50 k vertex mesh: 1.621 MB = RENDER_BUFFER_MEM_USED delta).
## [method census] then walks the scene for everything else and [method finish] writes it all as JSON.

const ARG: String = "--xxi-profile"
const CSV_ARG: String = "--xxi-profile-csv="
const OUT_ARG: String = "--xxi-profile-out="
const AB_ARG: String = "--xxi-profile-ab="
const META: StringName = &"xxi_profile"
## A/B toggles ([method apply_ab]): the weapon-fire light, its shadow, the `--xxi-fx` layer's drawing, and its updates.
## `--xxi-profile-census-steps`: a scene census after every build step (about 0.1-0.4 s each, so a run with it is NOT a timing run);
## it gives the tree-reachable bytes per step beside the monitor's, so the difference per step is the memory no node holds.
const CENSUS_STEPS_ARG: String = "--xxi-profile-census-steps"
const AB_PARTS: Array[String] = ["nofire", "nofireshadow", "noparticles", "noparticleproc"]
const _MB: float = 1048576.0
## `tproc_ms` is Godot's TIME_PROCESS monitor, which the engine refreshes about once a second (it repeats over frames): read it as a
## one-second figure. `script_ms` is the frame's own `process_frame -> frame_pre_draw` (all game script, signals, physics), `render_ms`
## the frame's `frame_pre_draw -> frame_post_draw` (the engine's draw submission and, with vsync off, the driver wait for the GPU);
## both belong to the frame BEFORE the row (the row is written at the next `process_frame`), as do the monitor columns.
const CSV_HEADER: String = "frame,t_ms,phase,event,dt_ms,tproc_ms,prims,calls,objs,nodes,tex_b,buf_b,vid_b,cpu_ms,gpu_ms,script_ms,render_ms"

var out_dir: String = ""
var _csv_path: String = ""
var _ab: PackedStringArray = PackedStringArray()
var _last: int = 0
var _tag: String = "boot"
var _suffix: String = ""
var _acc: Dictionary[String, int] = {}
var _order: Array[String] = []
var _stack: Array[String] = []
var _build_no: int = 0
var _mission: String = ""
var _build_started: int = 0
var _rows: Array[Dictionary] = []
var _main_node: Node = null
var _census_steps: bool = false
var _frame_start_us: int = 0
var _pre_us: int = 0
var _script_ms: float = 0.0
var _render_ms: float = 0.0
var _steps: Array[Dictionary] = []
var _snapshots: Array[Dictionary] = []
var _frame: int = 0
var _phase: String = ""
var _event: String = ""
var _last_frame_us: int = 0
var _csv: PackedStringArray = PackedStringArray()
var _tex: Dictionary[int, Dictionary] = {}
var _mesh: Dictionary[int, Dictionary] = {}
var _records: Dictionary[String, Dictionary] = {}
var _census: Array[Dictionary] = []
var _extra: Dictionary = {}
var _root_rid: RID = RID()
var _counts: Dictionary[String, int] = {}
var _spans: Dictionary = {}


## True when `args` carry [constant ARG].
static func requested(args: PackedStringArray) -> bool:
	return args.has(ARG)


func _begin(args: PackedStringArray, main_node: Node) -> void:
	_main_node = main_node
	for arg: String in args:
		if arg.begins_with(CSV_ARG):
			_csv_path = arg.trim_prefix(CSV_ARG)
		elif arg.begins_with(OUT_ARG):
			out_dir = arg.trim_prefix(OUT_ARG)
		elif arg == CENSUS_STEPS_ARG:
			_census_steps = true
		elif arg.begins_with(AB_ARG):
			for part: String in arg.trim_prefix(AB_ARG).split(",", false):
				if not AB_PARTS.has(part):
					push_error("xxi-profile: unknown A/B part '%s' (known: %s)" % [part, ", ".join(AB_PARTS)])
				_ab.append(part)
	Engine.set_meta(META, self)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.process_frame.connect(_on_process_frame)
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)
	RenderingServer.frame_post_draw.connect(_on_post_draw)
	_root_rid = tree.root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_root_rid, true)
	_csv.append(CSV_HEADER)
	_last = 0
	_lap("engine.start_to_main")
	print("xxi-profile: on, out=%s csv=%s ab=%s" % [out_dir, _csv_path, ",".join(_ab)])


# ------------------------------------------------------------------ timeline

func _lap(name: String) -> void:
	var now: int = Time.get_ticks_usec()
	var key: String = _tag + "|" + name
	if not _acc.has(key):
		_acc[key] = 0
		_order.append(key)
	_acc[key] += now - _last
	_last = now


func _context(fallback: String) -> String:
	return _stack.back() if not _stack.is_empty() else fallback


## From now on the harness's frames and loads belong to *tag* (`start`, `open`, `fight` ...).
func tag(name: String) -> void:
	_lap(_context("script"))
	_tag = name


## A frame-spanning context (`warmup`, `predraw`): the render and script laps get this suffix until it is cleared with "".
func ctx(name: String) -> void:
	_lap(_context("script" + _suffix))
	_suffix = "" if name.is_empty() else "." + name


## Enter a leaf phase: the time since the last event goes to the phase we were in, the time from now to [method leave]
## to this one. Phases nest; a parent keeps only its own time.
func enter(name: String) -> void:
	_lap(_context("script" + _suffix))
	_stack.append(name)


func leave() -> void:
	if _stack.is_empty():
		push_error("xxi-profile: leave without enter")
		return
	var top: String = _stack.back()
	_lap(top)
	_stack.pop_back()


## A named step done: the time since the previous event is `name`'s.
func step(name: String) -> void:
	_lap(name)


## Wall time of one call (microseconds), for the per-shot cost hunt (W1c): printed at once as `xxi-profile: span <event> <label> <ms>`
## and summed into the report's `spans`. The caller reads `Time.get_ticks_usec()` itself, so a span costs nothing without the meta.
func span(label: String, us: int) -> void:
	var row: Array = _spans.get(label, [0, 0, 0])
	row[0] = DictRead.as_int(row[0]) + 1
	row[1] = DictRead.as_int(row[1]) + us
	row[2] = maxi(DictRead.as_int(row[2]), us)
	_spans[label] = row
	print("xxi-profile: span f%d %s %s %.3f" % [_frame, _event if not _event.is_empty() else _phase, label, float(us) / 1000.0])


## [method span], printed only when it took at least *min_us* (the per-frame laps of main.gd's _xs).
func span_min(label: String, us: int, min_us: int) -> void:
	var row: Array = _spans.get(label, [0, 0, 0])
	row[0] = DictRead.as_int(row[0]) + 1
	row[1] = DictRead.as_int(row[1]) + us
	row[2] = maxi(DictRead.as_int(row[2]), us)
	_spans[label] = row
	if us >= min_us:
		print("xxi-profile: span f%d %s %s %.3f" % [_frame, _event if not _event.is_empty() else _phase, label, float(us) / 1000.0])


## Count something (cache hits, files read) for the report.
func count(name: String, by: int = 1) -> void:
	_counts[name] = DictRead.as_int(_counts.get(name, 0)) + by


func _on_process_frame() -> void:
	_lap(_context("frame.gap"))
	_frame += 1
	var now: int = Time.get_ticks_usec()
	var period: float = float(now - _last_frame_us) / 1000.0 if _last_frame_us != 0 else 0.0
	_last_frame_us = now
	var script_ms: float = _script_ms
	var render_ms: float = _render_ms
	_frame_start_us = now
	if _csv_path.is_empty():
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	_csv.append("%d,%.3f,%s,%s,%.3f,%.3f,%d,%d,%d,%d,%d,%d,%d,%.4f,%.4f,%.3f,%.3f" % [_frame, float(now) / 1000.0, _phase, _event, period,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		RenderingServer.viewport_get_measured_render_time_cpu(tree.root.get_viewport_rid()),
		RenderingServer.viewport_get_measured_render_time_gpu(tree.root.get_viewport_rid()), script_ms, render_ms])
	_event = ""


func _on_pre_draw() -> void:
	_lap(_context("script" + _suffix))
	_pre_us = _last
	_script_ms = float(_pre_us - _frame_start_us) / 1000.0


func _on_post_draw() -> void:
	_lap(_context("render" + _suffix))
	_render_ms = float(_last - _pre_us) / 1000.0


## The CSV's `phase` column from the next frame on.
func phase(name: String) -> void:
	_phase = name


## The CSV's `event` column on the next row (a shot, a spawn).
func event(text: String) -> void:
	_event = text if _event.is_empty() else _event + "+" + text


## Freeze a copy of the timeline (for "up to frame 1" cuts): `{"label", "at_us", "acc": {key: usec}}`.
func snapshot(label: String) -> void:
	_lap(_context("script" + _suffix))
	var copy: Dictionary[String, int] = _acc.duplicate()
	_snapshots.append({"label": label, "at_us": _last, "order": _order.duplicate(), "acc": copy})
	print("xxi-profile: snapshot %s at %.3f s, %d names" % [label, float(_last) / 1.0e6, _order.size()])


# ------------------------------------------------------------------ memlog duck type

func begin_build(mission: String) -> void:
	_build_no += 1
	_mission = mission
	_lap(_context("script" + _suffix))
	_tag = "b%d" % _build_no
	_build_started = Time.get_ticks_usec()
	_rows.clear()
	mark("begin")


## A build step done: the time since the previous event is the step's (leaf phases inside it already took their own),
## and the monitors are read for the per-step memory ledger.
func mark(step: String) -> void:
	_lap("build." + step)
	var mon: Array[int] = monitors()
	var row: Dictionary = {"build": _build_no, "mission": _mission, "step": step, "tex": mon[0], "buf": mon[1], "vid": mon[2],
		"ms": (Time.get_ticks_usec() - _build_started) / 1000}
	_steps.append(row)
	print("profstep b%d %s step=%s tex_mb=%.1f buf_mb=%.1f vid_mb=%.1f ms=%d" % [_build_no, _mission, step,
		float(mon[0]) / _MB, float(mon[1]) / _MB, float(mon[2]) / _MB, DictRead.as_int(row["ms"])])
	if _census_steps and _main_node != null:
		census("b%d.%s" % [_build_no, step], _main_node)


func note(text: String) -> void:
	print("profnote b%d %s" % [_build_no, text])


func rows() -> Array[Dictionary]:
	return _rows.duplicate()


## `[texture, buffer, video]` bytes the renderer holds now.
static func monitors() -> Array[int]:
	return [int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)),
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))]


# ------------------------------------------------------------------ ledger

static func format_name(format: Image.Format) -> String:
	match format:
		Image.FORMAT_DXT1: return "BC1"
		Image.FORMAT_DXT3: return "BC2"
		Image.FORMAT_DXT5: return "BC3"
		Image.FORMAT_RGTC_R: return "BC4"
		Image.FORMAT_RGTC_RG: return "BC5"
		Image.FORMAT_BPTC_RGBA: return "BC7"
		Image.FORMAT_RGBA8: return "RGBA8"
		Image.FORMAT_RGB8: return "RGB8"
		Image.FORMAT_L8: return "L8"
		Image.FORMAT_LA8: return "LA8"
	return "fmt%d" % format


## Bits per pixel of the formats the loaders make; 0 for any other (the formula column is then left out).
static func format_bpp(format: Image.Format) -> int:
	match format:
		Image.FORMAT_DXT1, Image.FORMAT_RGTC_R: return 4
		Image.FORMAT_DXT3, Image.FORMAT_DXT5, Image.FORMAT_RGTC_RG, Image.FORMAT_BPTC_RGBA, Image.FORMAT_L8: return 8
		Image.FORMAT_LA8: return 16
		Image.FORMAT_RGB8: return 24
		Image.FORMAT_RGBA8: return 32
	return 0


## A page the loaders uploaded: *image* is what `ImageTexture.create_from_image` was given, *texture* what it made.
func note_texture(texture: Texture2D, image: Image, label: String) -> void:
	var id: int = texture.get_instance_id()
	var bpp: int = format_bpp(image.get_format())
	var mips: bool = image.has_mipmaps()
	var base: int = image.get_width() * image.get_height() * bpp / 8
	_tex[id] = {"id": id, "label": label, "w": image.get_width(), "h": image.get_height(),
		"fmt": format_name(image.get_format()), "mips": image.get_mipmap_count() + 1 if mips else 1,
		"bytes": image.get_data().size(),
		# w x h x bpp x mip factor; the compatibility renderer always keeps a full chain (probe: RGBA8 1024 without mips = 5.333 MB).
		"formula": base * 4 / 3 if bpp > 0 else 0, "refs": []}


## The buffers of one mesh, from the renderer: `{"vertex", "attr", "skin", "index", "tris", "surfaces"}` in bytes.
static func mesh_bytes(mesh: Mesh) -> Dictionary:
	var out: Dictionary = {"vertex": 0, "attr": 0, "skin": 0, "index": 0, "tris": 0, "surfaces": mesh.get_surface_count()}
	var rid: RID = mesh.get_rid()
	for surface: int in mesh.get_surface_count():
		var data: Dictionary = RenderingServer.mesh_get_surface(rid, surface)
		for pair: Array in [["vertex_data", "vertex"], ["attribute_data", "attr"], ["skin_data", "skin"], ["index_data", "index"]]:
			var held: Variant = data.get(pair[0])
			if typeof(held) == TYPE_PACKED_BYTE_ARRAY:
				var bytes: PackedByteArray = held
				out[pair[1]] = DictRead.as_int(out[pair[1]]) + bytes.size()
		var index_len: int = DictRead.as_int(data.get("index_count", 0))
		out["tris"] = DictRead.as_int(out["tris"]) + (index_len if index_len > 0 else DictRead.as_int(data.get("vertex_count", 0))) / 3
	return out


func note_mesh(mesh: Mesh, label: String) -> void:
	var id: int = mesh.get_instance_id()
	if _mesh.has(id):
		return
	var sizes: Dictionary = mesh_bytes(mesh)
	sizes["id"] = id
	sizes["label"] = label
	sizes["bytes"] = DictRead.as_int(sizes["vertex"]) + DictRead.as_int(sizes["attr"]) + DictRead.as_int(sizes["skin"]) \
		+ DictRead.as_int(sizes["index"])
	sizes["refs"] = []
	_mesh[id] = sizes


## A record [method HdModels._load] accepted: which textures and meshes it holds, by instance id (shared ones appear in
## several records and are counted once in the totals).
func note_model(folder: String, loaded: Dictionary) -> void:
	var tex_ids: Array[int] = []
	var mesh_ids: Dictionary[String, Array] = {"body": [], "skin": [], "light": [], "shadow": []}
	var material: ShaderMaterial = loaded.get("material")
	if material != null:
		for key: String in ["albedo_map", "orm_map", "normal_map", "emission_map"]:
			var param: Object = material.get_shader_parameter(StringName(key))
			var held: Texture2D = param as Texture2D
			if held == null:
				continue
			if not _tex.has(held.get_instance_id()):
				_unknown_texture(held, folder + ":" + key)
			tex_ids.append(held.get_instance_id())
			DictRead.as_array(_tex[held.get_instance_id()]["refs"]).append(folder)
	for kind: Array in [["meshes", "body"], ["light", "light"], ["shadow", "shadow"]]:
		var set: Dictionary = DictRead.as_dict(loaded.get(kind[0], {}))
		for part: Variant in set:
			var mesh: Mesh = set[part]
			if mesh == null:
				continue
			note_mesh(mesh, "%s:%s:%s" % [folder, kind[1], str(part)])
			DictRead.as_array(_mesh[mesh.get_instance_id()]["refs"]).append(folder)
			DictRead.as_array(mesh_ids[kind[1]]).append(mesh.get_instance_id())
	if loaded.has("skin"):
		var skin: Dictionary = DictRead.as_dict(loaded["skin"])
		var skin_mesh: Mesh = skin.get("mesh")
		if skin_mesh != null:
			note_mesh(skin_mesh, "%s:skin" % folder)
			DictRead.as_array(_mesh[skin_mesh.get_instance_id()]["refs"]).append(folder)
			DictRead.as_array(mesh_ids["skin"]).append(skin_mesh.get_instance_id())
	_records[folder] = {"textures": tex_ids, "meshes": mesh_ids}


func _unknown_texture(texture: Texture2D, label: String) -> void:
	var image: Image = texture.get_image()
	if image == null:
		_tex[texture.get_instance_id()] = {"id": texture.get_instance_id(), "label": label, "w": texture.get_width(),
			"h": texture.get_height(), "fmt": "?", "mips": 0, "bytes": texture.get_width() * texture.get_height() * 4 * 4 / 3,
			"formula": 0, "refs": [], "estimated": true}
		return
	note_texture(texture, image, label)


# ------------------------------------------------------------------ census of the rest of the scene

## Walk the tree below *scene_root* and total every texture and mesh it holds by owner category (the first two names under
## the main node, ignoring the `Mission_*` node), counting each instance once. Textures the loaders did not note are read
## back once (`get_image`) for their real size. `{"tag", "categories": {cat: {...}}, "viewports": [...], totals, monitors}`.
func census(label: String, scene_root: Node) -> void:
	var started: int = Time.get_ticks_usec()
	var cats: Dictionary[String, Dictionary] = {}
	var seen_tex: Dictionary[int, bool] = {}
	var seen_mesh: Dictionary[int, bool] = {}
	var seen_mat: Dictionary[int, bool] = {}
	var stack: Array[Node] = [scene_root]
	var nodes: int = 0
	var viewports: Array[Dictionary] = []
	var tree_root: Node = scene_root.get_tree().root
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		nodes += 1
		for child: Node in node.get_children():
			stack.append(child)
		var cat: String = _category(node, scene_root)
		if not cats.has(cat):
			cats[cat] = {"nodes": 0, "tex_bytes": 0, "tex_count": 0, "mesh_bytes": 0, "mesh_count": 0, "mm_bytes": 0,
				"top_textures": []}
		var entry: Dictionary = cats[cat]
		entry["nodes"] = DictRead.as_int(entry["nodes"]) + 1
		if node is Viewport:
			var vp: Viewport = node as Viewport
			viewports.append({"path": str(tree_root.get_path_to(node)), "size": [int(vp.get_visible_rect().size.x), int(vp.get_visible_rect().size.y)], "msaa": vp.msaa_3d,
				"atlas": vp.positional_shadow_atlas_size, "atlas16": vp.positional_shadow_atlas_16_bits,
				"scaling": vp.scaling_3d_scale})
		var meshes: Array[Mesh] = []
		var materials: Array[Material] = []
		var textures: Array[Texture2D] = []
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node as MeshInstance3D
			if mi.mesh != null:
				meshes.append(mi.mesh)
				for surface: int in mi.mesh.get_surface_count():
					var sm: Material = mi.mesh.surface_get_material(surface)
					if sm != null:
						materials.append(sm)
					var om: Material = mi.get_surface_override_material(surface)
					if om != null:
						materials.append(om)
			if mi.material_override != null:
				materials.append(mi.material_override)
			if mi.material_overlay != null:
				materials.append(mi.material_overlay)
		elif node is MultiMeshInstance3D:
			var mmi: MultiMeshInstance3D = node as MultiMeshInstance3D
			if mmi.multimesh != null:
				if mmi.multimesh.mesh != null:
					meshes.append(mmi.multimesh.mesh)
				entry["mm_bytes"] = DictRead.as_int(entry["mm_bytes"]) + mmi.multimesh.buffer.size() * 4
			if mmi.material_override != null:
				materials.append(mmi.material_override)
		else:
			for prop: Dictionary in node.get_property_list():
				if DictRead.as_int(prop["type"]) != TYPE_OBJECT:
					continue
				var held: Object = node.get(DictRead.as_string(prop["name"]))
				if held is Texture2D:
					textures.append(held as Texture2D)
				elif held is Material:
					materials.append(held as Material)
				elif held is Mesh:
					meshes.append(held as Mesh)
		for mesh: Mesh in meshes:
			if mesh == null or seen_mesh.has(mesh.get_instance_id()):
				continue
			seen_mesh[mesh.get_instance_id()] = true
			if not _mesh.has(mesh.get_instance_id()):
				note_mesh(mesh, "census:%s" % cat)
			entry["mesh_bytes"] = DictRead.as_int(entry["mesh_bytes"]) + DictRead.as_int(_mesh[mesh.get_instance_id()]["bytes"])
			entry["mesh_count"] = DictRead.as_int(entry["mesh_count"]) + 1
			for surface: int in mesh.get_surface_count():
				var sm: Material = mesh.surface_get_material(surface)
				if sm != null:
					materials.append(sm)
		while not materials.is_empty():
			var material: Material = materials.pop_back()
			if material == null or seen_mat.has(material.get_instance_id()):
				continue
			seen_mat[material.get_instance_id()] = true
			if material.next_pass != null:
				materials.append(material.next_pass)
			if material is ShaderMaterial:
				var sm: ShaderMaterial = material as ShaderMaterial
				if sm.shader != null:
					for uniform: Dictionary in sm.shader.get_shader_uniform_list():
						if DictRead.as_int(uniform["type"]) != TYPE_OBJECT:
							continue
						var param: Object = sm.get_shader_parameter(StringName(DictRead.as_string(uniform["name"])))
						var held: Texture2D = param as Texture2D
						if held != null:
							textures.append(held)
			else:
				for prop: Dictionary in material.get_property_list():
					if DictRead.as_int(prop["type"]) == TYPE_OBJECT:
						var param: Object = material.get(DictRead.as_string(prop["name"]))
						var held: Texture2D = param as Texture2D
						if held != null:
							textures.append(held)
		for texture: Texture2D in textures:
			var id: int = texture.get_instance_id()
			if seen_tex.has(id):
				continue
			seen_tex[id] = true
			if not _tex.has(id):
				_unknown_texture_safe(texture, "census:%s" % cat)
			var info: Dictionary = _tex[id]
			entry["tex_bytes"] = DictRead.as_int(entry["tex_bytes"]) + DictRead.as_int(info["bytes"])
			entry["tex_count"] = DictRead.as_int(entry["tex_count"]) + 1
			var top: Array = DictRead.as_array(entry["top_textures"])
			top.append([DictRead.as_int(info["bytes"]), "%s %dx%d %s" % [DictRead.as_string(info["label"]), DictRead.as_int(info["w"]),
				DictRead.as_int(info["h"]), DictRead.as_string(info["fmt"])]])
			top.sort_custom(func(a: Array, b: Array) -> bool: return DictRead.as_int(a[0]) > DictRead.as_int(b[0]))
			if top.size() > 6:
				top.resize(6)
	# Textures that no node reaches but the ledger saw made and that are still alive (a page cache holds them: HdModels' page cache).
	# The global shader parameters cannot be listed outside the editor (the engine refuses it), so they are not counted here.
	var extra_cats: Dictionary[String, Array] = {"(alive in a cache, not in the tree)": []}
	for tid: int in _tex:
		if not seen_tex.has(tid) and is_instance_id_valid(tid):
			var held_obj: Object = instance_from_id(tid)
			var held_tex: Texture2D = held_obj as Texture2D
			if held_tex != null:
				extra_cats["(alive in a cache, not in the tree)"].append(held_tex)
	for extra_cat: String in extra_cats:
		var pool: Array = extra_cats[extra_cat]
		var xentry: Dictionary = {"nodes": 0, "tex_bytes": 0, "tex_count": 0, "mesh_bytes": 0, "mesh_count": 0, "mm_bytes": 0,
			"top_textures": []}
		for item: Variant in pool:
			var xobj: Object = item
			var xtex: Texture2D = xobj as Texture2D
			if xtex == null or seen_tex.has(xtex.get_instance_id()):
				continue
			seen_tex[xtex.get_instance_id()] = true
			if not _tex.has(xtex.get_instance_id()):
				_unknown_texture_safe(xtex, "census:%s" % extra_cat)
			var xinfo: Dictionary = _tex[xtex.get_instance_id()]
			xentry["tex_bytes"] = DictRead.as_int(xentry["tex_bytes"]) + DictRead.as_int(xinfo["bytes"])
			xentry["tex_count"] = DictRead.as_int(xentry["tex_count"]) + 1
			var xtop: Array = DictRead.as_array(xentry["top_textures"])
			xtop.append([DictRead.as_int(xinfo["bytes"]), "%s %dx%d %s" % [DictRead.as_string(xinfo["label"]), DictRead.as_int(xinfo["w"]),
				DictRead.as_int(xinfo["h"]), DictRead.as_string(xinfo["fmt"])]])
			xtop.sort_custom(func(a: Array, b: Array) -> bool: return DictRead.as_int(a[0]) > DictRead.as_int(b[0]))
			if xtop.size() > 6:
				xtop.resize(6)
		cats[extra_cat] = xentry
	var mon: Array[int] = monitors()
	var tex_total: int = 0
	var mesh_total: int = 0
	var mm_total: int = 0
	for cat: String in cats:
		tex_total += DictRead.as_int(cats[cat]["tex_bytes"])
		mesh_total += DictRead.as_int(cats[cat]["mesh_bytes"])
		mm_total += DictRead.as_int(cats[cat]["mm_bytes"])
	_census.append({"label": label, "nodes": nodes, "categories": cats, "viewports": viewports, "tex_total": tex_total,
		"mesh_total": mesh_total, "mm_total": mm_total, "mon_tex": mon[0], "mon_buf": mon[1], "mon_vid": mon[2],
		"ms": (Time.get_ticks_usec() - started) / 1000})
	print("profcensus %s nodes=%d tex_mb=%.1f mesh_mb=%.1f mm_mb=%.2f | monitors tex=%.1f buf=%.1f vid=%.1f | %d ms" % [label, nodes,
		float(tex_total) / _MB, float(mesh_total) / _MB, float(mm_total) / _MB, float(mon[0]) / _MB, float(mon[1]) / _MB,
		float(mon[2]) / _MB, (Time.get_ticks_usec() - started) / 1000])


func _unknown_texture_safe(texture: Texture2D, label: String) -> void:
	if texture is ViewportTexture or texture is PlaceholderTexture2D:
		# A render target: counted as a viewport, not as a page.
		_tex[texture.get_instance_id()] = {"id": texture.get_instance_id(), "label": label + " (render target)", "w": texture.get_width(),
			"h": texture.get_height(), "fmt": "RT", "mips": 1, "bytes": 0, "formula": 0, "refs": []}
		return
	_unknown_texture(texture, label)


static func _category(node: Node, scene_root: Node) -> String:
	var path: PackedStringArray = str(scene_root.get_path_to(node)).split("/", false)
	if path.size() < 1 or path[0] == ".":
		return "(root)"
	if path[0].begins_with("Mission_") and path.size() > 1:
		return path[1]
	return path[0]


# ------------------------------------------------------------------ A/B toggles

## The parts `--xxi-profile-ab=` asked for, applied to the running mission of *main* (a SliceMain). Only what is drawn
## changes; call it once the opening has settled.
func apply_ab(main: Node) -> void:
	if _ab.is_empty():
		return
	var xxi: Node = main.get("_xxi")
	if xxi != null and (_ab.has("nofire") or _ab.has("nofireshadow")):
		var fire: OmniLight3D = xxi.get("_fire")
		if fire != null:
			if _ab.has("nofire"):
				var off: PackedStringArray = xxi.get("_off")
				if not off.has("fire"):
					off.append("fire")
				xxi.set("_off", off)
				fire.visible = false
			if _ab.has("nofireshadow"):
				fire.shadow_enabled = false
		print("xxi-profile: A/B fire=%s shadow=%s" % [not _ab.has("nofire"), not _ab.has("nofireshadow")])
	var sprites: Node = main.get("_sprites")
	var layer: Node = sprites.get_node_or_null("Xxi" + "Fx") if sprites != null else null
	if _ab.has("noparticles") or _ab.has("noparticleproc"):
		if layer == null:
			push_error("xxi-profile: no %s layer (--xxi-fx is not in the look) for the particle toggle" % ("Xxi" + "Fx"))
		else:
			if _ab.has("noparticles"):
				layer.set("visible", false)
			if _ab.has("noparticleproc"):
				layer.process_mode = Node.PROCESS_MODE_DISABLED
			print("xxi-profile: A/B particles drawn=%s updated=%s" % [not _ab.has("noparticles"), not _ab.has("noparticleproc")])


func ab() -> PackedStringArray:
	return _ab


# ------------------------------------------------------------------ output

## Write timeline.json, steps, ledger, census and the frame CSV; *name* tags the files (`<out_dir>/<name>_*.json`).
func finish(name: String) -> void:
	_lap(_context("script" + _suffix))
	var total_us: int = _last
	var timeline: Array[Array] = []
	for key: String in _order:
		timeline.append([key, _acc[key]])
	var tex_list: Array = []
	for id: int in _tex:
		tex_list.append(_tex[id])
	var mesh_list: Array = []
	for id: int in _mesh:
		mesh_list.append(_mesh[id])
	var snaps: Array = []
	for snap: Dictionary in _snapshots:
		var rows_s: Array = []
		var order: Array = DictRead.as_array(snap["order"])
		var acc: Dictionary = DictRead.as_dict(snap["acc"])
		for key: Variant in order:
			rows_s.append([key, acc[key]])
		snaps.append({"label": snap["label"], "at_us": snap["at_us"], "timeline": rows_s})
	var doc: Dictionary = {"schema": "xxi.profile/1", "name": name, "total_us": total_us, "timeline": timeline,
		"snapshots": snaps, "steps": _steps, "textures": tex_list, "meshes": mesh_list, "records": _records,
		"census": _census, "counts": _counts, "spans": _spans, "extra": _extra, "ab": Array(_ab), "frames": _frame}
	if out_dir != "":
		DirAccess.make_dir_recursive_absolute(out_dir)
		var file: FileAccess = FileAccess.open(out_dir.path_join("%s_profile.json" % name), FileAccess.WRITE)
		if file == null:
			push_error("xxi-profile: cannot write into %s" % out_dir)
		else:
			file.store_string(JSON.stringify(doc, "\t"))
			file.close()
	if _csv_path != "":
		var csv: FileAccess = FileAccess.open(_csv_path, FileAccess.WRITE)
		if csv == null:
			push_error("xxi-profile: cannot write %s" % _csv_path)
		else:
			csv.store_string("\n".join(_csv) + "\n")
			csv.close()
	print("xxi-profile: finished %s total=%.3f s frames=%d textures=%d meshes=%d" % [name, float(total_us) / 1.0e6, _frame,
		_tex.size(), _mesh.size()])


## A value the report should carry along (the viewport and atlas measurements of the harness).
func extra(key: String, value: Variant) -> void:
	_extra[key] = value
