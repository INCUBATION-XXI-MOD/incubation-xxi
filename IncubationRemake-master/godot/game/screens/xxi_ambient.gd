extends RefCounted

const ScreenGrade = preload("res://game/screens/xxi_screen_skin.gd")
const ARG: String = "--xxi-ambient="
const PICK: String = "--xxi-ambient-pick="
# Eight seconds per cycle. Only the light changes, never the UI or camera.
const LIGHT: String = """
	float t = TIME * 0.7853981634;
	float glow = smoothstep(0.18, 0.75, luma);
	float scan = exp(-1200.0 * pow(abs(UV.y - 0.78 - 0.12 * sin(t)), 2.0));
	float pulse = sin(3.0*t + UV.x * 6.0) + 0.45 * sin(7.0*t);
	rgb += glow * (scene == 12 ? (0.26 * scan + 0.055 * pulse) * vec3(0.35,1.0,0.7)
		: (0.13 * pulse + 0.15 * pow(max(0.0, sin(t)), 14.0)) * rgb);
"""

## Whether `--xxi-off=` names exactly *name*. Unlike [method XxiScreenSkin.is_off] the family token `screens`
## does not count: it switches the screen plates, not this pack.
static func _named_off(args: PackedStringArray, name: String) -> bool:
	for arg: String in args:
		if not arg.begins_with(ScreenGrade.OFF_ARG):
			continue
		for part: String in arg.substr(ScreenGrade.OFF_ARG.length()).split(",", false):
			if part.strip_edges() == name:
				return true
	return false


static func attach(root: Control, group: String) -> bool:
	var args: PackedStringArray = OS.get_cmdline_args()
	args.append_array(OS.get_cmdline_user_args())
	if _named_off(args, "ambient") or _named_off(args, "ambient_" + group):
		return false
	var dir: String = ""
	var pick: int = int(Time.get_unix_time_from_system())
	for arg: String in args:
		if arg.begins_with(ARG):
			dir = arg.trim_prefix(ARG)
		elif arg.begins_with(PICK) and arg.trim_prefix(PICK).is_valid_int():
			pick = arg.trim_prefix(PICK).to_int()
	if dir.is_empty():
		return false
	var cutscenes_off: bool = _named_off(args, "cutscenes")
	# Without cutscenes the menu shows the 1997 title plate, not a picture painted over it.
	if cutscenes_off and group == "menu":
		return false
	var still: bool = cutscenes_off or _named_off(args, "ambient_motion")
	var key: String = group + ("_still" if still else "")
	var path: String = dir.path_join("layout.json")
	if not FileAccess.file_exists(path):
		return false
	var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var result: Array = ScreenGrade.entry(layout, key, pick)
	if still and not DictRead.as_string(result[0]).is_empty():
		# No dedicated `<group>_still` entry: freeze the group's own picture rather than lose it.
		key = group
		result = ScreenGrade.entry(layout, key, pick)
	if not DictRead.as_string(result[0]).is_empty():
		return false
	var file: String = DictRead.as_string(DictRead.as_dict(result[1])["file"])
	if file != file.get_file():
		return false
	# An entry marked "still" (the briefing: only its motionless picture won) gets no light animation.
	if DictRead.as_dict(result[1]).get("still", false) == true:
		still = true
	var options: PackedStringArray = PackedStringArray([ScreenGrade.ARG + dir, ScreenGrade.PICK_ARG + str(pick)])
	if still or _named_off(args, "motion"):
		options.append(ScreenGrade.OFF_ARG + "motion")
	var view: TextureRect = ScreenGrade.backdrop(options, key)
	if view == null:
		return false
	view.name = "XxiAmbient"
	if not still:
		var grade: ShaderMaterial = view.material as ShaderMaterial
		grade.shader.code = ScreenGrade.GRADE.replace("void fragment()", "uniform int scene;\nvoid fragment()").replace("COLOR =", LIGHT + "\n COLOR =")
		grade.set_shader_parameter("scene", file.to_int())
	root.add_child(view)
	if group == "briefing":
		root.move_child(view, 0)
	return true
