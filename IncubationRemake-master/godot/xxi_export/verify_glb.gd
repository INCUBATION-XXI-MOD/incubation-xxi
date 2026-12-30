extends SceneTree

## Round-trip check for export_mission.gd: loads the .glb in a clean scene
## (no remake code), frames it with the exported camera and saves a PNG.
##
##     godot --path godot --script res://xxi_export/verify_glb.gd -- \
##         --glb=<file.glb> --out=<png> [--lit]

var _frames: int = 0
var _out: String = ""


func _initialize() -> void:
	var glb: String = ""
	var lit: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--glb="):
			glb = arg.substr(6)
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg == "--lit":
			lit = true
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var loaded: Error = doc.append_from_file(glb, state)
	var scene: Node = doc.generate_scene(state)
	print("verify: load=", loaded, " nodes=", state.get_nodes().size())
	root.add_child(scene)
	var info: Dictionary = DictRead.as_dict(JSON.parse_string(FileAccess.get_file_as_string(
		glb.get_basename() + "_camera.json")))
	var cam: Camera3D = Camera3D.new()
	var at: Vector3 = _vec3(info["position"])
	cam.look_at_from_position(at, at + _vec3(info["forward"]), _vec3(info["up"]))
	cam.projection = DictRead.as_int(info["projection"]) as Camera3D.ProjectionType
	cam.fov = DictRead.as_float(info["fov_deg"])
	cam.size = DictRead.as_float(info["frustum_size"])
	var off: Array = DictRead.as_array(info["frustum_offset"])
	cam.frustum_offset = Vector2(DictRead.as_float(off[0]), DictRead.as_float(off[1]))
	cam.near = DictRead.as_float(info["near"])
	cam.far = DictRead.as_float(info["far"])
	cam.keep_aspect = DictRead.as_int(info["keep_aspect"]) as Camera3D.KeepAspect
	root.add_child(cam)
	cam.make_current()
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.45 if lit else 1.0
	root.add_child(env)
	if lit:
		var sun: DirectionalLight3D = DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
		sun.light_energy = 1.2
		sun.shadow_enabled = true
		root.add_child(sun)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 12:
		return false
	var saved: Error = root.get_texture().get_image().save_png(_out)
	print("verify: saved=", saved, " ", _out)
	return true


static func _vec3(value: Variant) -> Vector3:
	var a: Array = DictRead.as_array(value)
	return Vector3(DictRead.as_float(a[0]), DictRead.as_float(a[1]), DictRead.as_float(a[2]))
