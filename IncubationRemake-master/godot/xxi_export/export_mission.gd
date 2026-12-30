extends SceneTree

## XXI Century Edition -- exports one mission's 3D scene, as the remake builds
## and renders it, to glTF 2.0 for Unreal Engine 5 (Interchange imports .glb).
##
##     godot --path godot --script res://xxi_export/export_mission.gd -- \
##         --mission=_C_158 [--hd=DIR] --out=<dir> [--focus-slot=N]
##
## The geometry, UVs, transforms and colour key are the mesh builder's own, so
## nothing is re-derived. The remake's custom scene shaders become glTF PBR
## materials: textured faces -> base colour, keyed faces -> alpha mask
## (cutoff 0.5, double-sided where the original draws both sides), flat faces
## -> vertex colour, additive/subtractive faces -> blended. Gameplay data is
## not touched; this only reads the built scene. Writes <out>/<mission>.glb
## and <out>/<mission>_camera.json (the original isometric camera framing).

var _frames: int = 0
var _main: SliceMain = null
var _out: String = ""
var _mission: String = ""
var _slot: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--mission="):
			_mission = arg.substr(10)
		elif arg.begins_with("--focus-slot="):
			_slot = arg.substr(13).to_int()
	var packed: PackedScene = load("res://game/main.tscn") as PackedScene
	_main = packed.instantiate() as SliceMain
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 4 and _main.world != null:
		var slots: PackedInt32Array = _main.world.unit_slots()
		var _flight: float = _main.camera_director().cycle(_main.world,
			slots[mini(_slot, slots.size() - 1)])
		_main.camera_rig().settle()
	# Bodies and scenery finish building over the first frames.
	if _frames < 120:
		return false
	var made: Error = DirAccess.make_dir_recursive_absolute(_out)
	var scene: Node3D = Node3D.new()
	scene.name = _mission
	var counts: Dictionary = {"meshes": 0, "surfaces": 0, "skipped": 0}
	for child: Node in _main.get_children():
		if child is Node3D and not (child is Camera3D):
			var copy: Node3D = (child as Node3D).duplicate() as Node3D
			copy.transform = (child as Node3D).global_transform
			scene.add_child(copy)
			_drop_hidden(copy)
			_convert(copy, counts)
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var appended: Error = doc.append_from_scene(scene, state)
	var glb: String = _out.path_join(_mission + ".glb")
	var written: Error = doc.write_to_filesystem(state, glb)
	var cam: Camera3D = _main.camera_rig().camera()
	var basis: Basis = cam.global_transform.basis
	var info: Dictionary = {
		"mission": _mission,
		"position": [cam.global_position.x, cam.global_position.y, cam.global_position.z],
		"forward": [-basis.z.x, -basis.z.y, -basis.z.z],
		"up": [basis.y.x, basis.y.y, basis.y.z],
		"fov_deg": cam.fov, "keep_aspect": cam.keep_aspect,
		"projection": cam.projection, "near": cam.near, "far": cam.far,
		"frustum_size": cam.size, "frustum_offset": [cam.frustum_offset.x, cam.frustum_offset.y],
		"viewport": [root.get_visible_rect().size.x, root.get_visible_rect().size.y],
		"note": "Godot space: +Y up, right-handed, metres as the remake scales them",
	}
	var file: FileAccess = FileAccess.open(_out.path_join(_mission + "_camera.json"),
		FileAccess.WRITE)
	file.store_string(JSON.stringify(info, "\t"))
	file.close()
	print("export: dir=", made, " append=", appended, " write=", written,
		" meshes=", counts["meshes"], " surfaces=", counts["surfaces"],
		" skipped=", counts["skipped"], " -> ", glb)
	scene.free()
	return true


## Hidden nodes are not part of the picture; leaving them out also keeps the
## file free of the KHR_node_visibility extension, which importers may refuse.
func _drop_hidden(node: Node) -> void:
	for child: Node in node.get_children():
		var spatial: Node3D = child as Node3D
		if spatial != null and not spatial.visible:
			node.remove_child(child)
			child.free()
		else:
			_drop_hidden(child)


## Every MeshInstance3D under *node* gets glTF-expressible materials.
func _convert(node: Node, counts: Dictionary) -> void:
	var instance: MeshInstance3D = node as MeshInstance3D
	if instance != null and instance.mesh != null:
		counts["meshes"] = DictRead.as_int(counts["meshes"]) + 1
		for surface: int in instance.mesh.get_surface_count():
			var source: Material = instance.get_active_material(surface)
			var pbr: StandardMaterial3D = _pbr(source)
			if pbr == null:
				counts["skipped"] = DictRead.as_int(counts["skipped"]) + 1
				continue
			instance.set_surface_override_material(surface, pbr)
			counts["surfaces"] = DictRead.as_int(counts["surfaces"]) + 1
	for child: Node in node.get_children():
		_convert(child, counts)


func _pbr(source: Material) -> StandardMaterial3D:
	var shader: ShaderMaterial = source as ShaderMaterial
	if shader == null:
		return source as StandardMaterial3D
	var variant: String = MeshBuilder.variant_of(source)
	var out: StandardMaterial3D = StandardMaterial3D.new()
	out.roughness = 0.85
	out.metallic = 0.0
	var page: Object = shader.get_shader_parameter(&"page")
	var texture: Texture2D = page as Texture2D
	var image: Image = page as Image
	if texture != null:
		out.albedo_texture = texture
	elif image != null:
		out.albedo_texture = ImageTexture.create_from_image(image)
	if variant.begins_with("flat") or out.albedo_texture == null:
		out.vertex_color_use_as_albedo = true
	if variant.begins_with("masked"):
		out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		out.alpha_scissor_threshold = 0.5
	elif variant in ["add", "sub", "flat_blend"]:
		out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if MeshBuilder.double_sided(source):
		out.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.resource_name = variant
	return out
