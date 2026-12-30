extends TestSuite

## Oracle boundary: specification-only. Sprint 177's HD prop prefabs (`xxi_hd_props.gd`, `<hd>/props/placements.json`, schema
## `xxi.hd_props/1`) and the per-world-set scenery folder (`world_sets` of `scenery.json`) are the remake's own presentation;
## what is checked is the contract that lets them ride dark:
## * **The flags.** The props folder is taken only with `--hd`, only from a `placements.json` of schema `xxi.hd_props/1` with
##   a non-empty `missions` object, and not with `--xxi-off=props` (`props` is one of [constant XxiLighting.OFF_PARTS]).
## * **The limits.** A file is judged from its own JSON chunk: drawn triangles (a shared mesh counted per node, scale guides
##   skipped), images (count, PNG long side), BLEND, refused extensions, vertex colour, skin, animation, camera, Draco,
##   external uri. A refused or missing file, a row outside the map, and a body that reaches an enterable cell's inner
##   square are skipped by name; the mission still builds.
## * **The place.** `WorldSpace.cell_centre` at the cell's height, `WorldSpace.yaw_basis`; no collision body anywhere; hidden
##   until the preset draws shadows, and again when it stops; the first switch on builds once.
## * **The pack.** `world_sets` gives a mission without an entry the world set's folder; an entry of its own wins; no key and
##   no match change nothing.
## * **The free rows (sprint 181).** A `pos` row stands at Godot x, z metres and the row's own `y`, clear of the enterable cells'
##   inner squares like any row, within 60 m of the grid; `overhead` tests only the part of the body that starts below 3.5 m. A body
##   that reaches a cell, a pos far away, a mistyped pos, y or overhead, a row with both cell and pos, a `y` on a cell row, and a
##   map of unknown size are skipped by name.
##
## The packs are synthetic, written under `user://` at test time and removed at the end.

const XxiHdProps = preload("res://game/xxi_hd_props.gd")
const XxiScenery = preload("res://game/xxi_scenery.gd")

const MISSION: String = "_T_P1"
var _root: String = ""


func run(h: TestHarness) -> void:
	h.begin("xxi_hd_props", TestHarness.ORACLE_SPEC)
	_root = "user://xxi_hd_props_t177_%d" % OS.get_process_id()
	_remove_tree(_root)
	_flags(h)
	_limits(h)
	_placing(h)
	_border(h)
	_shell(h)
	_kit_budget(h)
	_objects(h)
	_world_sets(h)
	_image_sharing(h)
	_remove_tree(_root)
	h.check("pack.removed_at_the_end", not DirAccess.dir_exists_absolute(_root), _root)


# --- helpers -----------------------------------------------------------------------------------------------------------

static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	for file: String in DirAccess.get_files_at(path):
		var _gone: Error = DirAccess.remove_absolute(path.path_join(file))
	var _removed: Error = DirAccess.remove_absolute(path)


static func _text(path: String, text: String) -> void:
	var made: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if made != OK:
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	var _stored: bool = file.store_string(text)
	file.close()


## A `.glb` of the given JSON (padded) and binary chunk.
static func _glb(path: String, doc: Dictionary, bin: PackedByteArray) -> void:
	var made: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if made != OK:
		return
	var json: PackedByteArray = JSON.stringify(doc).to_utf8_buffer()
	while json.size() % 4 != 0:
		json.append(0x20)
	var padded: PackedByteArray = bin.duplicate()
	while padded.size() % 4 != 0:
		padded.append(0)
	var total: int = 12 + 8 + json.size() + (8 + padded.size() if not padded.is_empty() else 0)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_32(0x46546C67)
	file.store_32(2)
	file.store_32(total)
	file.store_32(json.size())
	file.store_32(0x4E4F534A)
	var _a: bool = file.store_buffer(json)
	if not padded.is_empty():
		file.store_32(padded.size())
		file.store_32(0x004E4942)
		var _b: bool = file.store_buffer(padded)
	file.close()


## The first 24 bytes of a PNG: signature, IHDR length and name, width and height (big endian).
static func _png_head(w: int, h: int) -> PackedByteArray:
	var b: PackedByteArray = PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, 0x49, 0x48, 0x44, 0x52])
	for v: int in [w, h]:
		b.append_array(PackedByteArray([(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]))
	return b


## A glTF document of `nodes_n` nodes drawing `tris` triangles each from one mesh, `extra` merged in (top level).
static func _doc(tris: int, nodes_n: int, extra: Dictionary = {}) -> Dictionary:
	var nodes: Array = []
	var kids: Array = []
	for i: int in nodes_n:
		nodes.append({"name": "n%d" % i, "mesh": 0})
		kids.append(i)
	var doc: Dictionary = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": kids}], "nodes": nodes,
		"meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}],
		"accessors": [{"count": tris * 3, "componentType": 5126, "type": "VEC3"}, {"count": tris * 3, "componentType": 5125, "type": "SCALAR"}]}
	for key: String in extra:
		doc[key] = extra[key]
	return doc


## The synthetic file's refusal text ("" = legal), and the drawn triangles.
func _inspect(name: String, doc: Dictionary, bin: PackedByteArray = PackedByteArray()) -> Dictionary:
	var path: String = _root.path_join("insp").path_join(name + ".glb")
	_glb(path, doc, bin)
	return XxiHdProps.inspect_glb(path)


static func _why(info: Dictionary) -> String:
	return "; ".join(DictRead.to_strings(info["why"]))


## A real one-box `.glb` through Godot's exporter (12 triangles), with an emission strength when `emit` > 0.
static func _box_glb(path: String, emit: float = 0.0) -> void:
	var made_dir: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if made_dir != OK:
		return
	var root: Node3D = Node3D.new()
	root.name = "BoxRoot"
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Box"
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.0, 1.0, 1.0)
	if emit > 0.0:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.emission_enabled = true
		m.emission = Color(1.0, 0.5, 0.2)
		m.emission_energy_multiplier = emit
		box.material = m
	mi.mesh = box
	mi.position = Vector3(0.0, 0.5, 0.0)
	root.add_child(mi)
	var guide: MeshInstance3D = MeshInstance3D.new()
	guide.name = "Scale guide (1.80 m)"
	var cap: CapsuleMesh = CapsuleMesh.new()
	guide.mesh = cap
	guide.position = Vector3(40.0, 0.0, 40.0)
	root.add_child(guide)
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var made: Error = doc.append_from_scene(root, state)
	var _written: Error = doc.write_to_filesystem(state, path) if made == OK else made
	root.free()


# --- 1 the flags ---------------------------------------------------------------------------------------------------------

func _flags(h: TestHarness) -> void:
	h.check("off.props_is_a_known_part", XxiLighting.OFF_PARTS.has("props") and XxiLighting.OFF_PROPS == XxiHdProps.OFF_NAME,
		"props is listed in XxiLighting.OFF_PARTS")
	var hd: String = _root.path_join("hd")
	var props: String = hd.path_join("props")
	var ok_doc: String = JSON.stringify({"schema": "xxi.hd_props/1", "missions": {MISSION: []}})
	_text(props.path_join("placements.json"), ok_doc)
	var none: PackedStringArray = PackedStringArray()
	h.equal("flags.taken", XxiHdProps.dir_from_args(none, hd), props, "<hd>/props with a placements.json")
	h.equal("flags.no_hd", XxiHdProps.dir_from_args(none, ""), "", "no --hd: nothing")
	h.equal("flags.off_props", XxiHdProps.dir_from_args(PackedStringArray(["--xxi-off=props"]), hd), "", "--xxi-off=props leaves it out")
	h.equal("flags.off_other", XxiHdProps.dir_from_args(PackedStringArray(["--xxi-off=scenery,glow"]), hd), props,
		"another part off does not")
	h.equal("flags.arg_needs_hd", XxiHdProps.dir_from_args(PackedStringArray(["--xxi-props=" + props]), ""), "",
		"--xxi-props needs --hd")
	h.equal("flags.arg_folder", XxiHdProps.dir_from_args(PackedStringArray(["--xxi-props=" + props]), "x"), props,
		"--xxi-props names the folder")
	h.equal("flags.no_file", XxiHdProps.dir_from_args(none, _root.path_join("empty_hd")), "", "no placements.json")
	_text(hd.path_join("bad/props/placements.json"), JSON.stringify({"schema": "other/1", "missions": {MISSION: []}}))
	h.equal("flags.wrong_schema", XxiHdProps.dir_from_args(none, hd.path_join("bad")), "", "another schema")
	_text(hd.path_join("empty/props/placements.json"), JSON.stringify({"schema": "xxi.hd_props/1", "missions": {}}))
	h.equal("flags.empty_missions", XxiHdProps.dir_from_args(none, hd.path_join("empty")), "", "an empty missions object is nothing to do")
	_text(hd.path_join("notjson/props/placements.json"), "[1, 2")
	h.equal("flags.not_json", XxiHdProps.dir_from_args(none, hd.path_join("notjson")), "", "unreadable JSON")


# --- 2 the limits --------------------------------------------------------------------------------------------------------

func _limits(h: TestHarness) -> void:
	var legal: Dictionary = _inspect("legal", _doc(3000, 1))
	h.equal("limits.legal", [_why(legal), legal["tris"]], ["", 3000], "a plain mesh node")
	var twice: Dictionary = _inspect("twice", _doc(3000, 2))
	h.equal("limits.shared_mesh_counted_per_node", twice["tris"], 6000, "a mesh used by two nodes is drawn twice")
	var guide_doc: Dictionary = _doc(3000, 2)
	var guide_nodes: Array = DictRead.as_array(guide_doc["nodes"])
	guide_nodes[1] = {"name": "Scale guide (1.80 m)", "mesh": 0}
	var guided: Dictionary = _inspect("guide", guide_doc)
	h.equal("limits.scale_guide_not_counted", guided["tris"], 3000, "the scale guide is skipped")
	var cases: Array = [
		["blend", {"materials": [{"name": "glass", "alphaMode": "BLEND"}]}, "BLEND"],
		["mask_ok", {"materials": [{"name": "leaf", "alphaMode": "MASK", "doubleSided": true}]}, ""],
		["ior", {"extensionsUsed": ["KHR_materials_ior"]}, "KHR_materials_ior"],
		["ior_material", {"materials": [{"extensions": {"KHR_materials_transmission": {}}}]}, "KHR_materials_transmission"],
		["specular_ignored", {"extensionsUsed": ["KHR_materials_specular", "KHR_materials_emissive_strength"]}, ""],
		["draco", {"extensionsRequired": ["KHR_draco_mesh_compression"]}, "KHR_draco_mesh_compression"],
		["lights", {"extensionsUsed": ["KHR_lights_punctual"]}, "KHR_lights_punctual"],
		["skin", {"skins": [{"joints": [0]}]}, "skins"],
		["anim", {"animations": [{"channels": []}]}, "animations"],
		["camera", {"cameras": [{"type": "perspective"}]}, "cameras"],
		["buffer_uri", {"buffers": [{"uri": "x.bin", "byteLength": 4}]}, "external uri"],
		["nine_images", {"images": [{"bufferView": 0}, {"bufferView": 0}, {"bufferView": 0}, {"bufferView": 0}, {"bufferView": 0},
			{"bufferView": 0}, {"bufferView": 0}, {"bufferView": 0}, {"bufferView": 0}], "bufferViews": [{"byteOffset": 0, "byteLength": 24}]}, "9 images"],
	]
	var head: PackedByteArray = _png_head(512, 256)
	for c: Array in cases:
		var doc: Dictionary = _doc(100, 1, DictRead.as_dict(c[1]))
		var info: Dictionary = _inspect(str(c[0]), doc, head)
		var why: String = _why(info)
		var want: String = str(c[2])
		h.check("limits." + str(c[0]), why.is_empty() if want.is_empty() else why.contains(want), "'%s' for '%s'" % [why, want])
	_malformed(h)
	var vc_doc: Dictionary = _doc(100, 1)
	var prims: Array = DictRead.as_array(DictRead.as_dict(DictRead.as_array(vc_doc["meshes"])[0])["primitives"])
	DictRead.as_dict(prims[0])["attributes"] = {"POSITION": 0, "COLOR_0": 0}
	h.check("limits.vertex_colour", _why(_inspect("colour", vc_doc)).contains("COLOR_0"), "COLOR_0 refused")
	var fan: Dictionary = _doc(100, 1)
	DictRead.as_dict(DictRead.as_array(DictRead.as_dict(DictRead.as_array(fan["meshes"])[0])["primitives"])[0])["mode"] = 5
	h.check("limits.not_triangles", _why(_inspect("fan", fan)).contains("not a list of triangles"), "a triangle fan refused")
	var big_png: Dictionary = _doc(100, 1, {"images": [{"bufferView": 0}], "bufferViews": [{"byteOffset": 0, "byteLength": 24}]})
	h.check("limits.png_2048", _why(_inspect("png2048", big_png, _png_head(2048, 512))).contains("2048 px"), "long side over 1024")
	h.equal("limits.png_1024_ok", _why(_inspect("png1024", big_png, _png_head(1024, 1024))), "", "1024 is the limit")
	var jpeg: PackedByteArray = PackedByteArray([0xFF, 0xD8, 0xFF, 0xE0, 0, 4, 0, 0, 0xFF, 0xC0, 0, 17, 8, 4, 0, 2, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	h.equal("limits.jpeg_1024_ok", _why(_inspect("jpeg", big_png, jpeg)), "", "an embedded JPEG (SOF 512 x 1024) passes: the Z27 plants carry JPEG normal maps")
	jpeg[13] = 8
	h.check("limits.jpeg_2048", _why(_inspect("jpeg2048", big_png, jpeg)).contains("2048 px"), "its long side counts too")
	h.check("limits.gif", _why(_inspect("gif", big_png, PackedByteArray([0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]))).contains("neither PNG nor JPEG"),
		"another image type refused")
	var uri_image: Dictionary = _doc(100, 1, {"images": [{"uri": "t.png"}]})
	h.check("limits.image_uri", _why(_inspect("uri", uri_image, head)).contains("not embedded"), "an external image refused")
	var text_path: String = _root.path_join("insp/notglb.glb")
	_text(text_path, "not a glTF binary at all, long enough to pass the length test")
	h.check("limits.not_a_glb", _why(XxiHdProps.inspect_glb(text_path)).contains("not a glTF 2 binary"), "text refused")
	h.check("limits.missing_file", _why(XxiHdProps.inspect_glb(_root.path_join("insp/none.glb"))).contains("cannot be opened"), "no file")
	h.check("limits.vertex_colour_shell", _why(XxiHdProps.inspect_glb(_root.path_join("insp/colour.glb"), true)) == "", "a shell's COLOR_0 (the baked vertex AO) passes")
	h.check("limits.shell_cap", XxiHdProps.MAX_TRIS_SHELL == 150000, "a shell may hold 150 000 triangles")
	h.check("limits.caps", XxiHdProps.MAX_TRIS_PLANT == 4000 and XxiHdProps.MAX_TRIS_HERO == 25000 and XxiHdProps.MAX_TRIS_MISSION == 40000,
		"the spec's 4 000 / 25 000 / 40 000")


## Malformed glTF fields (a wrong type, a negative index, a chunk longer than the file): refused or counted as nothing, never a script error.
func _malformed(h: TestHarness) -> void:
	var head: PackedByteArray = _png_head(512, 256)
	var view_doc: Dictionary = _doc(100, 1, {"images": [{"bufferView": -1}], "bufferViews": [{"byteOffset": 0, "byteLength": 24}]})
	h.check("malformed.view_negative", _why(_inspect("m_view", view_doc, head)).contains("unreadable"), "bufferView -1 is an unreadable view")
	var view_text: Dictionary = _doc(100, 1, {"images": [{"bufferView": "a"}], "bufferViews": [{"byteOffset": 0, "byteLength": 24}]})
	h.check("malformed.view_text", _why(_inspect("m_view_text", view_text, head)).contains("unreadable"), "a text bufferView")
	var offset_doc: Dictionary = _doc(100, 1, {"images": [{"bufferView": 0}], "bufferViews": [{"byteOffset": -8, "byteLength": 24}]})
	h.check("malformed.offset_negative", _why(_inspect("m_offset", offset_doc, head)).contains("unreadable"), "a negative byteOffset")
	h.check("malformed.scene_negative", _why(_inspect("m_scene", _doc(100, 1, {"scene": -1}))).contains("out of range"), "scene -1")
	h.check("malformed.scene_text", _why(_inspect("m_scene_text", _doc(100, 1, {"scene": "a"}))).contains("out of range"), "a text scene")
	h.check("malformed.scene_past_end", _why(_inspect("m_scene_big", _doc(100, 1, {"scene": 4}))).contains("out of range"), "scene past the list")
	var mesh_neg: Dictionary = _inspect("m_mesh_neg", _doc(100, 1, {"nodes": [{"name": "n", "mesh": -1}]}))
	h.equal("malformed.mesh_negative", [_why(mesh_neg), mesh_neg["tris"]], ["", 0], "mesh -1 draws nothing")
	var mesh_text: Dictionary = _inspect("m_mesh_text", _doc(100, 1, {"nodes": [{"name": "n", "mesh": "x"}]}))
	h.equal("malformed.mesh_text", [_why(mesh_text), mesh_text["tris"]], ["", 0], "a text mesh draws nothing")
	var count_text: Dictionary = _inspect("m_count", _doc(100, 1, {"accessors": [{"count": "a"}, {"count": "a"}]}))
	h.equal("malformed.count_text", [_why(count_text), count_text["tris"]], ["", 0], "a text count is zero")
	var count_neg: Dictionary = _inspect("m_count_neg", _doc(100, 1, {"accessors": [{"count": -9}, {"count": -9}]}))
	h.equal("malformed.count_negative", count_neg["tris"], 0, "a negative count is zero")
	h.check("malformed.extensions_non_string", _why(_inspect("m_ext", _doc(100, 1, {"extensionsUsed": [1]}))).contains("non-string"), "extensionsUsed [1]")
	var wrong_types: Dictionary = _inspect("m_types", _doc(100, 1, {"nodes": 5, "meshes": "x", "accessors": {"a": 1}, "materials": 3, "images": "i",
		"bufferViews": 2, "buffers": "b", "skins": 7}))
	h.check("malformed.wrong_container_types", DictRead.as_int(wrong_types["tris"]) == 0, "lists given as other types are read as empty")
	var index_text: Dictionary = _inspect("m_index", _doc(100, 1, {"meshes": [{"primitives": [{"attributes": {"POSITION": "p"}, "indices": "i", "mode": "m"}]}]}))
	h.check("malformed.primitive_fields", _why(index_text).contains("not a list of triangles") and DictRead.as_int(index_text["tris"]) == 0, "text mode, indices and POSITION")
	var loop: Dictionary = _doc(100, 1, {"nodes": [{"name": "a", "children": [0, "z", -1, 7]}]})
	h.check("malformed.node_loop", _why(_inspect("m_loop", loop)).contains("more than"), "a node that is its own child ends at the node cap")
	# a chunk length of 4 GiB - 1: refused before any buffer is read
	var long_path: String = _root.path_join("insp/long_chunk.glb")
	var made: Error = DirAccess.make_dir_recursive_absolute(long_path.get_base_dir())
	var long_file: FileAccess = FileAccess.open(long_path, FileAccess.WRITE) if made == OK else null
	if long_file != null:
		long_file.store_32(0x46546C67)
		long_file.store_32(2)
		long_file.store_32(40)
		long_file.store_32(0xFFFFFFFF)
		long_file.store_32(0x4E4F534A)
		var _pad: bool = long_file.store_buffer(PackedByteArray([0x7B, 0x7D, 0x20, 0x20, 0x20, 0x20, 0x20, 0x20, 0x20, 0x20, 0x20, 0x20]))
		long_file.close()
	h.check("malformed.chunk_longer_than_file", _why(XxiHdProps.inspect_glb(long_path)).contains("longer than the file"), "a 4 GiB chunk header is refused")


# --- 3 placing ------------------------------------------------------------------------------------------------------------

class Stage extends RefCounted:
	var scene_root: Node3D = Node3D.new()
	var scenery: Node3D = Node3D.new()
	var open: PackedVector2Array = PackedVector2Array()
	var size: Vector2i = Vector2i(10, 10)
	## Sprint 188: cell (x, y) as Vector2i -> the 1997 objects the game would answer for it (an absent cell answers none).
	var statics: Dictionary = {}

	func _init() -> void:
		scene_root.add_child(scenery)

	func cells() -> PackedVector2Array:
		return open

	func map_size() -> Variant:
		return size

	func static_objects(x: int, y: int) -> Array:
		return DictRead.as_array(statics.get(Vector2i(x, y), []))

	func height(x: int, y: int) -> Variant:
		if x < 0 or y < 0 or x >= 40 or y >= 40:
			return null
		return 1600 * (x % 3)

	func release() -> void:
		scene_root.free()


func _create(dir: String, mission: String, stage: Stage) -> Node3D:
	return XxiHdProps.create(dir, mission, stage.scene_root, stage.cells, stage.height, stage.map_size)


func _placing(h: TestHarness) -> void:
	var dir: String = _root.path_join("place")
	_box_glb(dir.path_join("box.glb"))
	_box_glb(dir.path_join("lamp.glb"), 3.0)
	_glb(dir.path_join("heavy.glb"), _doc(26000, 1), PackedByteArray())
	_glb(dir.path_join("plantish.glb"), _doc(4500, 1), PackedByteArray())
	var rows: Array = [
		{"file": "box.glb", "cell": [10, 10], "yaw": 0},
		{"file": "box.glb", "cell": [10, 12], "yaw": 1024, "casts": true},
		{"file": "box.glb", "cell": [3, 3], "yaw": 0},
		{"file": "box.glb", "cell": [99, 3]},
		{"file": "gone.glb", "cell": [5, 5]},
		{"file": "../box.glb", "cell": [5, 5]},
		{"file": "box.glb", "cell": "no"},
		{"file": "heavy.glb", "cell": [20, 20]},
		{"file": "plantish.glb", "cell": [22, 22], "kind": "plant"},
		{"file": "plantish.glb", "cell": [24, 24], "kind": "weed"},
		"not an object",
		{"file": "lamp.glb", "cell": [30, 30]},
		{"file": "box.glb", "cell": [30, 32], "casts": "yes"},
		{"file": "box.glb", "cell": [30, 34], "yaw": "x"},
		{"file": "box.glb", "cell": [30, 36], "kind": 5},
		{"file": 7, "cell": [30, 38]},
		{"file": "box.glb", "cell": ["a", 1]},
		{"file": "box.glb", "cell": [1.0e30, 1]},
		{"file": "box.glb", "cell": [34, 34]}]
	_text(dir.path_join("placements.json"), JSON.stringify({"schema": "xxi.hd_props/1", "missions": {MISSION: rows, "_T_NONE": [], "_T_BAD": "x"}}))
	var stage: Stage = Stage.new()
	stage.open = PackedVector2Array([Vector2(6.0, -6.0)])
	h.check("place.unknown_mission", _create(dir, "_T_OTHER", stage) == null and _create(dir, "_T_NONE", stage) == null and _create(dir, "_T_BAD", stage) == null,
		"no rows, no layer")
	var layer: Node3D = _create(dir, MISSION, stage)
	h.check("place.created", layer != null, "a layer for the mission")
	if layer == null:
		stage.release()
		return
	h.equal("place.parent", [layer.get_parent() == stage.scene_root, layer.get_parent() == stage.scenery, layer.visible, layer.get_child_count()],
		[true, false, false, 0], "under the scene root beside the 1997 scenery; hidden and empty before the switch")
	layer.call("set_active", true)
	var summary: Dictionary = DictRead.as_dict(layer.call("summary"))
	var skipped: PackedStringArray = layer.get("skipped")
	# rows: 0 ok, 1 ok, 2 on the open cell (3,3) -> (6, -6), 3 outside, 4 missing, 5 escape, 6 bad cell, 7 heavy, 8 plant 4500, 9 bad kind,
	# 10 not an object, 11 lamp ok; 12-17 mistyped fields (casts, yaw, kind, file, cell text, cell 1e30), 18 ok after them all
	h.equal("place.counts", [summary["placed"], summary["skipped"]], [4, 15], "four placed, fifteen skipped by name: %s" % ", ".join(skipped))
	h.check("place.skip_names", skipped.size() == 15 and skipped[0].contains("row 2 (box.glb)") and skipped[0].contains("enterable cell"),
		"the open-cell skip names the row and the cell: %s" % (skipped[0] if skipped.size() > 0 else ""))
	h.check("place.skip_reasons", skipped.size() == 15 and skipped[1].contains("outside the map") and skipped[2].contains("cannot be opened")
		and skipped[3].contains("relative .glb") and skipped[4].contains("cell is not") and skipped[5].contains("26000 triangles")
		and skipped[6].contains("4500 triangles") and skipped[7].contains("neither hero nor plant") and skipped[8].contains("not an object"),
		"; ".join(skipped))
	# a mistyped field skips its row by name, never a script error, and the rows after it are still placed
	h.check("place.malformed_rows", skipped.size() == 15 and skipped[9].contains("row 12 (box.glb)") and skipped[9].contains("casts is not")
		and skipped[10].contains("row 13") and skipped[10].contains("yaw is not") and skipped[11].contains("row 14") and skipped[11].contains("kind is not text")
		and skipped[12].contains("row 15") and skipped[12].contains("file is not a string") and skipped[13].contains("row 16") and skipped[13].contains("cell is not")
		and skipped[14].contains("row 17") and skipped[14].contains("cell is not"), "; ".join(skipped))
	h.check("place.row_after_malformed_placed", layer.get_node_or_null("prop18_box") != null, "the row after six mistyped ones is drawn")
	h.equal("place.visible_after_on", [layer.visible, layer.get_child_count()], [true, 4], "four holders")
	var first: Node3D = layer.get_node_or_null("prop0_box") as Node3D
	var second: Node3D = layer.get_node_or_null("prop1_box") as Node3D
	h.check("place.holders_named", first != null and second != null and layer.get_node_or_null("prop11_lamp") != null, "prop<row>_<file>")
	if first != null and second != null:
		var want_at: Vector3 = WorldSpace.cell_centre(10, 10, 1600)
		h.check("place.position", first.transform.origin.is_equal_approx(want_at), "cell_centre(10, 10) at its height: %s" % str(first.transform.origin))
		h.check("place.yaw0", first.transform.basis.is_equal_approx(WorldSpace.yaw_basis(0)), "yaw 0 keeps the file's facing")
		h.check("place.yaw1024", second.transform.basis.is_equal_approx(WorldSpace.yaw_basis(1024)), "a quarter turn is WorldSpace.yaw_basis")
		var meshes: Array[MeshInstance3D] = _meshes_of(second)
		var guides: int = 0
		for node: Node in second.find_children("*", "Node", true, false):
			if String(node.name).contains("Scale guide"):
				guides += 1
		h.equal("place.scale_guide_dropped", [meshes.size(), guides], [1, 0], "one box mesh, no scale guide")
		h.equal("place.casts", [_meshes_of(first)[0].cast_shadow, meshes[0].cast_shadow],
			[GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.SHADOW_CASTING_SETTING_ON], "casts defaults off, true turns shadows on")
		h.check("place.shared_mesh", _meshes_of(first)[0].mesh == meshes[0].mesh, "two placements of a file share the mesh resource")
	h.equal("place.no_collision", layer.find_children("*", "CollisionObject3D", true, false).size(), 0, "no collision body")
	h.check("place.tris", DictRead.as_int(summary["tris"]) == 48 and DictRead.as_int(summary["meshes"]) == 4, "4 boxes of 12 triangles: %s" % str(summary))
	var lamp: Node3D = layer.get_node_or_null("prop11_lamp") as Node3D
	if lamp != null:
		var mat: Material = _meshes_of(lamp)[0].mesh.surface_get_material(0)
		var strength: float = (mat as BaseMaterial3D).emission_energy_multiplier if mat is BaseMaterial3D else -1.0
		h.check("place.emission_strength_kept", is_equal_approx(strength, 3.0), "the glTF material is kept, emission energy %f" % strength)
	layer.call("set_active", true)
	h.equal("place.second_on_no_rebuild", [layer.get_child_count(), DictRead.as_dict(layer.call("summary"))["placed"]], [4, 4], "builds once")
	layer.call("set_active", false)
	h.equal("place.off_hides", [layer.visible, layer.get_child_count()], [false, 4], "a lower preset hides the node")
	layer.call("set_active", true)
	h.check("place.on_again", layer.visible and layer.get_child_count() == 4, "and shows it again")
	# the mission-wide cap: 2 x 25 000 of one file is refused at the second (drawn 25 000 + 25 000 > 40 000)
	_glb(dir.path_join("hero.glb"), _doc(24000, 1), PackedByteArray())
	var cap_rows: Array = [{"file": "hero.glb", "cell": [10, 10]}, {"file": "hero.glb", "cell": [14, 10]}]
	_text(dir.path_join("placements.json"), JSON.stringify({"schema": "xxi.hd_props/1", "missions": {"_T_CAP": cap_rows}}))
	var cap_stage: Stage = Stage.new()
	var capped: Node3D = _create(dir, "_T_CAP", cap_stage)
	if capped != null:
		capped.call("set_active", true)
		h.check("place.mission_cap", DictRead.as_int(DictRead.as_dict(capped.call("summary"))["placed"]) == 1
			and DictRead.to_strings(capped.get("skipped")).size() == 1, "the second 24 000 would pass 40 000")
	h.check("place.cap_layer_made", capped != null, "")
	cap_stage.release()
	stage.release()


# --- 3b the free rows (sprint 181) ---------------------------------------------------------------------------------------------

## Sprint 242: a `shell` row (the authored hall of one mission): own budget, no inner-square or reach test, `hide` names 1997 Scenery children.
func _shell(h: TestHarness) -> void:
	var dir: String = _root.path_join("shell")
	_box_glb(dir.path_join("box.glb"))
	var rows: Array = [
		{"file": "box.glb", "pos": [0.0, 0.0], "kind": "shell", "hide": ["L001"]},
		{"file": "box.glb", "cell": [3, 3], "kind": "shell"},
		{"file": "box.glb", "cell": [1, 1], "hide": ["L001"]},
		{"file": "box.glb", "pos": [0.0, 0.0], "kind": "shell", "hide": "L001"},
		{"file": "box.glb", "pos": [0.0, 0.0], "kind": "shell", "hide": [""]}]
	_text(dir.path_join("placements.json"), JSON.stringify({"schema": "xxi.hd_props/1", "missions": {MISSION: rows}}))
	var stage: Stage = Stage.new()
	stage.scenery.name = "Scenery"
	var hall_piece: Node3D = Node3D.new()
	hall_piece.name = "L001EI00_a"
	var door: Node3D = Node3D.new()
	door.name = "L100EX00_a"
	stage.scenery.add_child(hall_piece)
	stage.scenery.add_child(door)
	stage.open = PackedVector2Array([Vector2(0.0, 0.0)])
	var layer: Node3D = _create(dir, MISSION, stage)
	h.check("shell.created", layer != null, "a layer for the mission")
	if layer == null:
		stage.release()
		return
	layer.call("set_active", true)
	var summary: Dictionary = DictRead.as_dict(layer.call("summary"))
	var skipped: PackedStringArray = layer.get("skipped")
	h.equal("shell.counts", [summary["placed"], summary["skipped"], summary["tris"] == 0, summary["tris_shell"] > 0], [1, 4, true, true],
		"one shell placed on an enterable cell's square, own triangle budget: %s" % ", ".join(skipped))
	h.check("shell.skip_reasons", skipped.size() == 4 and skipped[0].contains("needs a pos") and skipped[1].contains("belongs to a shell")
		and skipped[2].contains("not a list") and skipped[3].contains("empty or non-text"), "; ".join(skipped))
	h.equal("shell.hides_by_prefix", [hall_piece.visible, door.visible], [false, true], "only the named 1997 piece is hidden")
	layer.call("set_active", false)
	h.equal("shell.restored_when_off", [hall_piece.visible, door.visible], [true, true], "a lower preset brings it back")
	stage.release()

## Sprint 243: a hero row of a shell kit ("budget": "shell", the D00 tank stands) is counted in the shell's budget, not in the 40k of ordinary props.
func _kit_budget(h: TestHarness) -> void:
	var dir: String = _root.path_join("kit")
	_glb(dir.path_join("big.glb"), _doc(22000, 1), PackedByteArray())
	var rows: Array = [
		{"file": "big.glb", "cell": [10, 10], "budget": "shell"},
		{"file": "big.glb", "cell": [10, 12], "budget": "shell"},
		{"file": "big.glb", "cell": [10, 14]},
		{"file": "big.glb", "cell": [10, 16]},
		{"file": "big.glb", "cell": [10, 18], "budget": "shel"},
		{"file": "big.glb", "cell": [10, 20], "budget": "shell", "kind": "plant"}]
	_text(dir.path_join("placements.json"), JSON.stringify({"schema": "xxi.hd_props/1", "missions": {MISSION: rows}}))
	var stage: Stage = Stage.new()
	stage.open = PackedVector2Array([Vector2(6.0, -6.0)])
	var layer: Node3D = _create(dir, MISSION, stage)
	h.check("kit.created", layer != null, "a layer for the mission")
	if layer == null:
		stage.release()
		return
	layer.call("set_active", true)
	var summary: Dictionary = DictRead.as_dict(layer.call("summary"))
	var skipped: PackedStringArray = layer.get("skipped")
	h.equal("kit.budgets", [summary["placed"], summary["skipped"], summary["tris"], summary["tris_shell"]], [3, 3, 22000, 44000],
		"two kit rows in the shell budget, one ordinary row in the mission budget; the second ordinary row past 40k and the two bad budget rows skipped: %s" % ", ".join(skipped))
	stage.release()



func _border(h: TestHarness) -> void:
	var dir: String = _root.path_join("border")
	_box_glb(dir.path_join("box.glb"))
	_overhead_glb(dir.path_join("over.glb"), 0.0)
	_overhead_glb(dir.path_join("over2.glb"), 1.0)
	h.equal("border.grid_rect", XxiHdProps.grid_rect(Vector2i(10, 10)), Rect2(-1.0, -19.0, 20.0, 20.0), "outer edges of fields 0..9 at 2 m")
	var rows: Array = [
		{"file": "box.glb", "pos": [-3.0, -5.0], "y": 2.5},
		{"file": "box.glb", "pos": [-1.2, -4.0]},
		{"file": "box.glb", "pos": [-1.0, -4.0]},
		{"file": "box.glb", "pos": [5.0, -5.0]},
		{"file": "box.glb", "pos": [22, -5]},
		{"file": "box.glb", "pos": [100.0, 0.0]},
		{"file": "box.glb", "pos": "a"},
		{"file": "box.glb", "pos": [1.0, 1.0], "cell": [1, 1]},
		{"file": "box.glb", "pos": [-3.0, -9.0], "y": "high"},
		{"file": "over.glb", "pos": [-1.2, -4.0]},
		{"file": "over.glb", "pos": [-1.2, -4.0], "overhead": true},
		{"file": "over.glb", "pos": [-1.2, -4.0], "overhead": "yes"},
		{"file": "box.glb", "cell": [3, 3], "y": 1.0},
		{"file": "over.glb", "pos": [-1.2, -4.0], "y": 5.0, "overhead": true, "yaw": 1024},
		{"file": "over2.glb", "pos": [0.0, -3.0], "overhead": true, "yaw": 1024},
		{"file": "over2.glb", "pos": [0.0, -3.0], "overhead": true, "yaw": 3072},
		{"file": "over.glb", "pos": [0.0, -4.0], "overhead": true}]
	_text(dir.path_join("placements.json"), JSON.stringify({"schema": "xxi.hd_props/1", "missions": {MISSION: rows}}))
	var stage: Stage = Stage.new()
	stage.open = PackedVector2Array([Vector2(0.0, -4.0), Vector2(0.0, -6.0)])
	var layer: Node3D = _create(dir, MISSION, stage)
	h.check("border.created", layer != null, "a layer for the mission")
	if layer == null:
		stage.release()
		return
	layer.call("set_active", true)
	var summary: Dictionary = DictRead.as_dict(layer.call("summary"))
	var skipped: PackedStringArray = layer.get("skipped")
	# placed: 0 (outside, at y 2.5), 1 (0.05 m clear of the inner square), 3 (inside the grid, no cell near), 4 (east), 10 (overhead: the
	# slab above 3.5 m does not count), 13 (raised 5 m: nothing starts below 3.5 m). Skipped: 2 reaches the inner square, 5 too far,
	# 6 mistyped pos, 7 cell and pos, 8 mistyped y, 9 the slab without `overhead`, 11 mistyped overhead, 12 y on a cell row.
	h.equal("border.counts", [summary["placed"], summary["skipped"]], [7, 10], "seven placed, ten skipped by name: %s" % ", ".join(skipped))
	h.check("border.skip_reasons", skipped.size() == 10 and skipped[0].contains("row 2") and skipped[0].contains("enterable cell")
		and skipped[1].contains("row 5") and skipped[1].contains("from the grid") and skipped[2].contains("pos is not") and skipped[3].contains("not both")
		and skipped[4].contains("y is not") and skipped[5].contains("row 9") and skipped[5].contains("enterable cell")
		and skipped[6].contains("overhead is not") and skipped[7].contains("belong to a pos row")
		and skipped[8].contains("row 15") and skipped[8].contains("enterable cell") and skipped[9].contains("row 16") and skipped[9].contains("enterable cell"), "; ".join(skipped))
	var west: Node3D = layer.get_node_or_null("prop0_box") as Node3D
	h.check("border.position_and_height", west != null and west.transform.origin.is_equal_approx(Vector3(-3.0, 2.5, -5.0)),
		"pos is Godot x, z metres, y the row's: %s" % (str(west.transform.origin) if west != null else "missing"))
	h.check("border.rest_placed", layer.get_node_or_null("prop1_box") != null and layer.get_node_or_null("prop3_box") != null
		and layer.get_node_or_null("prop4_box") != null and layer.get_node_or_null("prop10_over") != null and layer.get_node_or_null("prop13_over") != null
		and layer.get_node_or_null("prop14_over2") != null and layer.get_node_or_null("prop15_over2") == null,
		"clear of the cells, inside or outside the grid, overhead rows by their low part")
	h.equal("border.no_collision", layer.find_children("*", "CollisionObject3D", true, false).size(), 0, "no collision body")
	stage.release()
	# a map of unknown size takes no free row, and a grid row of the same file still stands
	var blind: Stage = Stage.new()
	blind.size = Vector2i.ZERO
	var blind_rows: Array = [{"file": "box.glb", "pos": [-3.0, -5.0]}, {"file": "box.glb", "cell": [3, 3]}]
	_text(dir.path_join("placements.json"), JSON.stringify({"schema": "xxi.hd_props/1", "missions": {"_T_BLIND": blind_rows}}))
	var blind_layer: Node3D = _create(dir, "_T_BLIND", blind)
	if blind_layer != null:
		blind_layer.call("set_active", true)
		var blind_skipped: PackedStringArray = blind_layer.get("skipped")
		h.check("border.unknown_size", DictRead.as_int(DictRead.as_dict(blind_layer.call("summary"))["placed"]) == 1 and blind_skipped.size() == 1
			and blind_skipped[0].contains("map's size"), "; ".join(blind_skipped))
	h.check("border.blind_layer_made", blind_layer != null, "")
	blind.release()


## A `.glb` of a 0.2 x 3 x 0.2 post at x `post_x` (y 0..3) and a 3 x 0.2 x 1 slab 6 m up, x -0.5..2.5 (an overhead piece).
static func _overhead_glb(path: String, post_x: float) -> void:
	var made_dir: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if made_dir != OK:
		return
	var root: Node3D = Node3D.new()
	root.name = "OverRoot"
	var post: MeshInstance3D = MeshInstance3D.new()
	post.name = "Post"
	var post_mesh: BoxMesh = BoxMesh.new()
	post_mesh.size = Vector3(0.2, 3.0, 0.2)
	post.mesh = post_mesh
	post.position = Vector3(post_x, 1.5, 0.0)
	root.add_child(post)
	var slab: MeshInstance3D = MeshInstance3D.new()
	slab.name = "Slab"
	var slab_mesh: BoxMesh = BoxMesh.new()
	slab_mesh.size = Vector3(3.0, 0.2, 1.0)
	slab.mesh = slab_mesh
	slab.position = Vector3(1.0, 6.0, 0.0)
	root.add_child(slab)
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var made: Error = doc.append_from_scene(root, state)
	var _written: Error = doc.write_to_filesystem(state, path) if made == OK else made
	root.free()


static func _meshes_of(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		out.append(child as MeshInstance3D)
	return out


# --- 3c replacing 1997 objects (sprint 188, route C) -----------------------------------------------------------------------------

func _objects(h: TestHarness) -> void:
	var dir: String = _root.path_join("objects")
	_box_glb(dir.path_join("box.glb"))
	var stage: Stage = Stage.new()
	var pieces: Dictionary = {}
	for cell: Vector2i in [Vector2i(5, 5), Vector2i(7, 5), Vector2i(9, 5), Vector2i(11, 5), Vector2i(13, 5)]:
		var piece: Node3D = Node3D.new()
		piece.name = "L090EE00@%d_%d" % [cell.x * 3200, cell.y * 3200]
		stage.scenery.add_child(piece)
		pieces[cell] = piece
	var p5: Node3D = pieces[Vector2i(5, 5)]
	var p7: Node3D = pieces[Vector2i(7, 5)]
	var p9: Node3D = pieces[Vector2i(9, 5)]
	var p13: Node3D = pieces[Vector2i(13, 5)]
	# what the game would answer: (5,5) and (7,5) plain decor, (9,5) is not (a door leaf, a trigger: the game answers none),
	# (11,5) plain decor that a hide row names with the wrong flags, (13,5) is freed later
	stage.statics = {Vector2i(5, 5): [p5], Vector2i(7, 5): [p7], Vector2i(13, 5): [p13]}
	var rows: Array = [
		{"file": "box.glb", "cell": [5, 5], "on_object": true, "hide_original": true, "y": -2.0},
		{"file": "box.glb", "cell": [7, 5], "on_object": true},
		{"file": "box.glb", "cell": [9, 5], "on_object": true, "hide_original": true},
		{"file": "box.glb", "cell": [11, 5], "hide_original": true},
		{"file": "box.glb", "cell": [11, 5], "y": 1.0},
		{"file": "box.glb", "pos": [-3.0, -3.0], "on_object": true},
		{"file": "box.glb", "cell": [11, 5], "on_object": "yes", "y": 0.0},
		{"file": "box.glb", "cell": [11, 5], "on_object": true, "y": "up"},
		{"file": "box.glb", "cell": [13, 5], "on_object": true, "hide_original": true}]
	_text(dir.path_join("placements.json"), JSON.stringify({"schema": "xxi.hd_props/1", "missions": {MISSION: rows}}))
	var layer: Node3D = XxiHdProps.create(dir, MISSION, stage.scene_root, stage.cells, stage.height, stage.map_size, stage.static_objects)
	if layer == null:
		h.check("objects.layer_made", false, "a layer for the mission")
		stage.release()
		return
	h.check("objects.nothing_before_switch", p5.visible and p13.visible, "the 1997 objects are drawn until the layer is on")
	layer.call("set_active", true)
	var skipped: PackedStringArray = layer.get("skipped")
	h.equal("objects.counts", [DictRead.as_int(DictRead.as_dict(layer.call("summary"))["placed"]), skipped.size()], [3, 6], "; ".join(skipped))
	h.check("objects.skip_reasons", skipped.size() == 6 and skipped[0].contains("row 2") and skipped[0].contains("no plain static")
		and skipped[1].contains("row 3") and skipped[1].contains("needs on_object") and skipped[2].contains("row 4") and skipped[2].contains("belong to a pos row")
		and skipped[3].contains("row 5") and skipped[3].contains("cell row") and skipped[4].contains("row 6") and skipped[4].contains("true or false")
		and skipped[5].contains("row 7") and skipped[5].contains("y is not a number"), "; ".join(skipped))
	h.equal("objects.hidden", [p5.visible, p7.visible, p9.visible, p13.visible],
		[false, true, true, false], "only the objects of hide rows that were placed go dark; a refused row hides nothing")
	var first: Node3D = layer.get_node_or_null("prop0_box") as Node3D
	h.check("objects.y_offset", first != null and first.transform.origin.is_equal_approx(WorldSpace.cell_centre(5, 5, 1600 * (5 % 3)) + Vector3(0.0, -2.0, 0.0)),
		"the cell's height plus the row's y: %s" % (str(first.transform.origin) if first != null else "none"))
	layer.call("set_active", false)
	h.equal("objects.restored_when_off", [p5.visible, p13.visible], [true, true], "a lower preset brings the 1997 objects back")
	layer.call("set_active", true)
	h.check("objects.hidden_again", not p5.visible, "and the next ENHANCED hides them again")
	# a piece already hidden by something else stays hidden when this layer goes off; a freed piece is skipped without a script error
	p13.free()
	layer.call("set_active", false)
	h.check("objects.freed_piece_ok", p5.visible, "a piece the game freed meanwhile does not break the switch")
	# a piece another layer hid first is not ours: the on/off cycle neither records nor shows it
	p5.visible = false
	layer.call("set_active", true)
	layer.call("set_active", false)
	h.check("objects.other_layers_hide_kept", not p5.visible, "a node hidden by another layer stays as that layer left it")
	p5.visible = true
	# without the game's answer a hide row is skipped by name (a layer made the old way)
	var old: Node3D = XxiHdProps.create(dir, MISSION, stage.scene_root, stage.cells, stage.height, stage.map_size)
	if old != null:
		old.call("set_active", true)
		h.check("objects.no_callable_no_hide", p5.visible and DictRead.to_strings(old.get("skipped")).size() >= 3,
			"no answer, no hiding: the 1997 object stays")
	stage.release()


# --- 4 the per-world-set scenery folder -------------------------------------------------------------------------------------

func _world_sets(h: TestHarness) -> void:
	var pack: String = _root.path_join("worlds")
	for sub: String in ["own", "hall"]:
		_text(pack.path_join(sub).path_join("blockout.json"), JSON.stringify({"materials": {}, "shapes": [], "env": {"exposure": 0.9}}))
	var stage: Stage = Stage.new()
	var doc: Dictionary = {"schema": "xxi.scenery/1", "missions": {"_T_OWN": "own"}, "world_sets": {"H00": "hall", "X00": "../escape", "Y00": 7}}
	_text(pack.path_join("scenery.json"), JSON.stringify(doc))
	var unit_points: Callable = func() -> Variant: return null
	var own: Node3D = XxiScenery.create(pack, "_T_OWN", stage.scene_root, stage.scenery, unit_points, "H00")
	var other: Node3D = XxiScenery.create(pack, "_T_ELSE", stage.scene_root, stage.scenery, unit_points, "H00")
	var plain: Node3D = XxiScenery.create(pack, "_T_ELSE", stage.scene_root, stage.scenery, unit_points)
	var wrong_world: Node3D = XxiScenery.create(pack, "_T_ELSE", stage.scene_root, stage.scenery, unit_points, "A00")
	var escape: Node3D = XxiScenery.create(pack, "_T_ELSE", stage.scene_root, stage.scenery, unit_points, "X00")
	var number: Node3D = XxiScenery.create(pack, "_T_ELSE", stage.scene_root, stage.scenery, unit_points, "Y00")
	h.check("worlds.own_entry_wins", own != null and DictRead.as_string(own.get("_dir")).ends_with("/own"), "a mission's own entry")
	h.check("worlds.world_folder", other != null and DictRead.as_string(other.get("_dir")).ends_with("/hall"), "no entry: the world set's folder")
	h.check("worlds.no_world_no_layer", plain == null and wrong_world == null, "no world set given, or another one: no layer, as before")
	h.check("worlds.refused_folders", escape == null and number == null, "an escaping or non-text folder is refused")
	var packs_dir: String = _root.path_join("worlds_plain")
	_text(packs_dir.path_join("scenery.json"), JSON.stringify({"schema": "xxi.scenery/1", "missions": {"_T_OWN": "own"}}))
	h.check("worlds.without_key_unchanged", XxiScenery.create(packs_dir, "_T_ELSE", stage.scene_root, stage.scenery, unit_points, "H00") == null,
		"a pack without world_sets behaves as before")
	h.equal("worlds.pack_taken", XxiScenery.pack_from_args(PackedStringArray(["--xxi-scenery=" + pack]), "hd"), pack, "pack_from_args still takes it")
	stage.release()


# --- 5 audit phase 3b: images with the same bytes share one texture ------------------------------------------------------

## A one-box `.glb` whose material holds `image` as its albedo and its normal map (the exporter writes two images of it).
static func _textured_glb(path: String, image: Image) -> void:
	var made_dir: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if made_dir != OK:
		return
	var root: Node3D = Node3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	var m: StandardMaterial3D = StandardMaterial3D.new()
	var tex: ImageTexture = ImageTexture.create_from_image(image)
	m.albedo_texture = tex
	m.normal_enabled = true
	m.normal_texture = tex
	box.material = m
	mi.mesh = box
	root.add_child(mi)
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var made: Error = doc.append_from_scene(root, state)
	var _written: Error = doc.write_to_filesystem(state, path) if made == OK else made
	root.free()


## The first surface material of the first mesh under `template`, or null.
static func _first_material(template: Node) -> BaseMaterial3D:
	for mi: MeshInstance3D in _meshes_of(template):
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			return mi.mesh.surface_get_material(0) as BaseMaterial3D
	return null


## `src` copied to `dst` with its JSON chunk changed by `edit` (the binary chunk is copied as it is).
static func _rewrite_glb_json(src: String, dst: String, edit: Callable) -> void:
	var raw: PackedByteArray = FileAccess.get_file_as_bytes(src)
	var json_len: int = raw.decode_u32(12)
	var parsed: Variant = JSON.parse_string(raw.slice(20, 20 + json_len).get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var doc: Dictionary = DictRead.as_dict(parsed)
	edit.call(doc)
	var text: PackedByteArray = JSON.stringify(doc).to_utf8_buffer()
	while text.size() % 4 != 0:
		text.append(0x20)
	var rest: PackedByteArray = raw.slice(20 + json_len)
	var out: PackedByteArray = PackedByteArray()
	out.resize(20)
	out.encode_u32(0, raw.decode_u32(0))
	out.encode_u32(4, 2)
	out.encode_u32(8, 20 + text.size() + rest.size())
	out.encode_u32(12, text.size())
	out.encode_u32(16, raw.decode_u32(16))
	out.append_array(text)
	out.append_array(rest)
	var f: FileAccess = FileAccess.open(dst, FileAccess.WRITE)
	if f != null:
		f.store_buffer(out)


func _image_sharing(h: TestHarness) -> void:
	var dir: String = _root.path_join("share")
	var red: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	red.fill(Color(1.0, 0.0, 0.0, 1.0))
	var blue: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	blue.fill(Color(0.0, 0.0, 1.0, 1.0))
	_textured_glb(dir.path_join("a.glb"), red)
	_textured_glb(dir.path_join("b.glb"), red)
	_textured_glb(dir.path_join("c.glb"), blue)
	_text(dir.path_join("notglb.glb"), "not a glTF binary")
	var ka: PackedStringArray = XxiHdProps.glb_image_keys(dir.path_join("a.glb"))
	var kb: PackedStringArray = XxiHdProps.glb_image_keys(dir.path_join("b.glb"))
	var kc: PackedStringArray = XxiHdProps.glb_image_keys(dir.path_join("c.glb"))
	h.check("share.keys_by_content", ka.size() == 2 and ka == kb and ka[0] == ka[1] and kc.size() == 2 and kc != ka and ka[0].begins_with("image/png:"),
		"%s %s %s" % [ka, kb, kc])
	h.equal("share.keys_refuse_bad_input", [XxiHdProps.glb_image_keys(dir.path_join("notglb.glb")).size(),
		XxiHdProps.glb_image_keys(dir.path_join("gone.glb")).size(), XxiHdProps.glb_image_keys(dir.path_join("a.glb")).size()], [0, 0, 2],
		"not a glTF binary, a missing file: no keys (nothing is shared)")
	# audit R1: the offsets. A view that runs past the binary chunk, an image with a uri and a view of another buffer get no key
	# (a key is only made from bytes that lie inside buffer 0's chunk); the other image keeps its key
	_rewrite_glb_json(dir.path_join("a.glb"), dir.path_join("a_far.glb"), func(doc: Dictionary) -> void:
		var views: Array = DictRead.as_array(doc["bufferViews"])
		var first: Dictionary = DictRead.as_dict(views[DictRead.as_int(DictRead.as_dict(DictRead.as_array(doc["images"])[0])["bufferView"])])
		first["byteOffset"] = 1000000000)
	_rewrite_glb_json(dir.path_join("a.glb"), dir.path_join("a_uri.glb"), func(doc: Dictionary) -> void:
		DictRead.as_dict(DictRead.as_array(doc["images"])[1])["uri"] = "x.png")
	_rewrite_glb_json(dir.path_join("a.glb"), dir.path_join("a_buf1.glb"), func(doc: Dictionary) -> void:
		var views: Array = DictRead.as_array(doc["bufferViews"])
		var second: Dictionary = DictRead.as_dict(views[DictRead.as_int(DictRead.as_dict(DictRead.as_array(doc["images"])[1])["bufferView"])])
		second["buffer"] = 1)
	var far: PackedStringArray = XxiHdProps.glb_image_keys(dir.path_join("a_far.glb"))
	var uri: PackedStringArray = XxiHdProps.glb_image_keys(dir.path_join("a_uri.glb"))
	var buf1: PackedStringArray = XxiHdProps.glb_image_keys(dir.path_join("a_buf1.glb"))
	h.check("share.keys_offsets", far.size() == 2 and far[0].is_empty() and far[1] == ka[1]
		and uri.size() == 2 and uri[0] == ka[0] and uri[1].is_empty()
		and buf1.size() == 2 and buf1[1].is_empty() and buf1[0] == ka[0], "%s %s %s" % [far, uri, buf1])
	_text(dir.path_join("placements.json"), JSON.stringify({"schema": "xxi.hd_props/1", "missions": {MISSION: [{"file": "a.glb", "cell": [10, 10]}]}}))
	var stage: Stage = Stage.new()
	stage.open = PackedVector2Array([Vector2(6.0, -6.0)])
	var layer: Node3D = _create(dir, MISSION, stage)
	if not h.check("share.layer_made", layer != null):
		stage.release()
		return
	var ta: Node3D = layer.call("_template", "a.glb", "prop")
	var tb: Node3D = layer.call("_template", "b.glb", "prop")
	var tc: Node3D = layer.call("_template", "c.glb", "prop")
	var ma: BaseMaterial3D = _first_material(ta) if ta != null else null
	var mb: BaseMaterial3D = _first_material(tb) if tb != null else null
	var mc: BaseMaterial3D = _first_material(tc) if tc != null else null
	if not h.check("share.templates_made", ma != null and mb != null and mc != null and ma.albedo_texture != null):
		stage.release()
		return
	h.check("share.same_bytes_one_texture", ma.albedo_texture == mb.albedo_texture and ma.normal_texture == mb.normal_texture
		and ma.albedo_texture == ma.normal_texture, "the second file takes the first file's texture in every slot")
	h.check("share.other_bytes_own_texture", mc.albedo_texture != ma.albedo_texture, "a different picture keeps its own texture")
	h.equal("share.counts", [DictRead.as_int(layer.get("images_shared")), DictRead.as_int(layer.get("images_kept"))], [3, 3], "the exporter writes the albedo and the normal copy as two images: a.glb keeps one and releases one, b.glb releases both, c.glb keeps both (its normal copy is re-encoded)")
	var shared: Image = ma.albedo_texture.get_image()
	h.check("share.pixels_unchanged", shared.get_pixel(3, 3).is_equal_approx(Color(1.0, 0.0, 0.0, 1.0))
		and mc.albedo_texture.get_image().get_pixel(3, 3).is_equal_approx(Color(0.0, 0.0, 1.0, 1.0)), "red stays red, blue stays blue")
	stage.release()
