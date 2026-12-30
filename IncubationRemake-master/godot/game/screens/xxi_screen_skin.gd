extends RefCounted

## ui_1218 (XXI path only, off unless `--xxi-screens=DIR` names a pack): the painted backdrop of the front-end and
## campaign screens that still stood on the 1997 frame plate -- the save/load list, the mission report, the recruit
## window, the soldier equipment and weapon catalogue lists, the credits roll and the loading screens.
##
## **Presentation only.** The screen keeps every control, string, rectangle and rule it has; [CampaignScreen] asks
## [method backdrop] once while it builds and, when a texture comes back, lays it over the plate (under the panes the
## screen already draws on the XXI path) with the grade this class builds. Nothing here connects to a signal, sets a
## `disabled` flag or touches a save. The pack is read with [DictRead]; a malformed pack is refused whole, by name
## (a warning, no backdrop), never half drawn.
##
## **Switches.** Each screen group has its own off name, `--xxi-off=saveload`, `debrief`, `recruit`, `soldier`,
## `catalogue`, `credits`, `loading`; `--xxi-off=screens` turns all of them off. Without `--xxi-screens=`, without
## `--hd` and the XXI menu start ([method CampaignScreen.xxi_read]) and in the ORIGINAL preset nothing below is read.
##
## **Look.** The art is dark and the grade only pulls it further into the Incubation green and darker (`dim`, `green`,
## `vignette` of the group's entry in `layout.json`), so panes and text keep their contrast and the screen stays
## close to the 1997 feel. 1344x756 stills, at most 2048 px, drawn with the centre kept on a 4:3 window.

const ARG: String = "--xxi-screens="
## QA only: `--xxi-screens-pick=N` fixes which variant of a group with several is drawn (else one is taken from the clock).
const PICK_ARG: String = "--xxi-screens-pick="
const OFF_ARG: String = "--xxi-off="
const OFF_ALL: String = "screens"
const SCHEMA: String = "xxi.screens/1"
const GROUPS: Array[String] = ["saveload", "debrief", "recruit", "soldier", "catalogue", "credits", "loading"]
const MAX_SIDE: int = 2048
## The grade: a luma-weighted pull toward the Incubation green, a flat dim, and a vignette that darkens the corners so
## the glass panes and the title keep their contrast. Never brighter than the picture it reads.
const GRADE: String = """
shader_type canvas_item;
uniform float dim = 0.6;
uniform float green = 0.3;
uniform float vignette = 0.5;
void fragment() {
	vec3 rgb = texture(TEXTURE, UV).rgb;
	float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
	rgb = mix(rgb, luma * vec3(0.60, 1.0, 0.74), green);
	vec2 q = UV * 2.0 - 1.0;
	rgb *= dim * (1.0 - vignette * smoothstep(0.45, 1.45, length(q)));
	rgb += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0;
	COLOR = vec4(clamp(rgb, 0.0, 1.0), 1.0);
}
"""


## The pack directory `--xxi-screens=` names, "" when none.
static func dir_from_args(args: PackedStringArray) -> String:
	var out: String = ""
	for arg: String in args:
		if arg.begins_with(ARG):
			out = arg.substr(ARG.length())
	return out


## Whether any `--xxi-off=` names *group* or the whole family.
static func is_off(args: PackedStringArray, group: String) -> bool:
	for arg: String in args:
		if not arg.begins_with(OFF_ARG):
			continue
		for part: String in arg.substr(OFF_ARG.length()).split(",", false):
			var name: String = part.strip_edges()
			if name == group or name == OFF_ALL:
				return true
	return false


## The layout of *group* in the pack: ["", the entry drawn] or [the reason it cannot be used, {}]. A group is one still
## (`file`, `dim`, `green`, `vignette`) or a list of `variants` of such stills, of which number *pick* (modulo the count) is taken.
static func entry(layout: Variant, group: String, pick: int = 0) -> Array:
	if not layout is Dictionary:
		return ["layout.json is not a JSON object", {}]
	var root: Dictionary = layout
	if DictRead.as_string(root.get("schema", "")) != SCHEMA:
		return ["schema is not %s" % SCHEMA, {}]
	var groups: Dictionary = DictRead.as_dict(root.get("groups", {}))
	if not groups.has(group):
		return ["no group %s" % group, {}]
	var item: Dictionary = DictRead.as_dict(groups[group])
	if item.has("variants"):
		var variants: Array = DictRead.as_array(item["variants"])
		if variants.is_empty():
			return ["group %s has no variants" % group, {}]
		for each: Variant in variants:
			var bad: String = _check_item(DictRead.as_dict(each), group)
			if not bad.is_empty():
				return [bad, {}]
		return ["", DictRead.as_dict(variants[posmod(pick, variants.size())])]
	var problem: String = _check_item(item, group)
	return [problem, {}] if not problem.is_empty() else ["", item]


## "" when *item* names a still and has its three grade numbers from 0 to 1, else the reason.
static func _check_item(item: Dictionary, group: String) -> String:
	if DictRead.as_string(item.get("file", "")).is_empty():
		return "group %s names no file" % group
	for key: String in ["dim", "green", "vignette"]:
		var value: Variant = item.get(key, null)
		if not (value is float or value is int) or DictRead.as_float(value) < 0.0 or DictRead.as_float(value) > 1.0:
			return "group %s: %s is not a number from 0 to 1" % [group, key]
	return ""


## Which variant a group with several draws: the `--xxi-screens-pick=` of the arguments, else the clock (a loading screen
## then varies from one load to the next; nothing that is saved or hashed reads it).
static func pick_from_args(args: PackedStringArray) -> int:
	var out: int = int(Time.get_unix_time_from_system())
	for arg: String in args:
		if arg.begins_with(PICK_ARG) and arg.substr(PICK_ARG.length()).is_valid_int():
			out = arg.substr(PICK_ARG.length()).to_int()
	return out


## Size the clip to fill the view the way the still does: the 16:9 picture scaled to cover, centred, overflow cut.
static func _cover_video(view: TextureRect, player: VideoStreamPlayer) -> void:
	var room: Vector2 = view.size
	if room.x <= 0.0 or room.y <= 0.0:
		return
	var scale_to: float = maxf(room.x / 16.0, room.y / 9.0)
	player.anchor_left = 0.0
	player.anchor_top = 0.0
	player.anchor_right = 0.0
	player.anchor_bottom = 0.0
	player.size = Vector2(16.0, 9.0) * scale_to
	player.position = (room - player.size) * 0.5


## Hiding the parent alone leaves both the decoder and first-frame poll running.
static func _sync_video(view: TextureRect, player: VideoStreamPlayer) -> void:
	var hidden: bool = not view.is_visible_in_tree()
	player.paused = hidden
	var watch: Timer = view.get_node_or_null("XxiVideoWatch") as Timer
	if watch != null:
		watch.paused = hidden


## Show the loop video once it has decoded a frame, then stop watching.
static func _reveal_video(player: VideoStreamPlayer, watch: Timer) -> void:
	if not is_instance_valid(player):
		watch.queue_free()
	elif player.is_playing() and player.stream_position > 0.0:
		player.visible = true
		watch.queue_free()


## The backdrop control of *group* for the arguments *args*, or null: no pack named, switched off, or a pack that
## cannot be read (one warning naming the reason). A [TextureRect] covering its parent, graded, click-through.
static func backdrop(args: PackedStringArray, group: String) -> TextureRect:
	var dir: String = dir_from_args(args)
	if dir.is_empty() or group.is_empty() or is_off(args, group):
		return null
	var path: String = dir.path_join("layout.json")
	if not FileAccess.file_exists(path):
		push_warning("XXI screens: no layout.json in %s; no backdrop" % dir)
		return null
	var picked: Array = entry(JSON.parse_string(FileAccess.get_file_as_string(path)), group, pick_from_args(args))
	if not DictRead.as_string(picked[0]).is_empty():
		push_warning("XXI screens: %s; no backdrop" % DictRead.as_string(picked[0]))
		return null
	var item: Dictionary = DictRead.as_dict(picked[1])
	var file: String = dir.path_join(DictRead.as_string(item["file"]))
	var image: Image = Image.load_from_file(file) if FileAccess.file_exists(file) else null
	if image == null or image.is_empty() or image.get_width() > MAX_SIDE or image.get_height() > MAX_SIDE:
		push_warning("XXI screens: %s cannot be used; no backdrop" % file)
		return null
	var view: TextureRect = TextureRect.new()
	view.texture = ImageTexture.create_from_image(image)
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader: Shader = Shader.new()
	shader.code = GRADE
	var grade: ShaderMaterial = ShaderMaterial.new()
	grade.shader = shader
	for key: String in ["dim", "green", "vignette"]:
		grade.set_shader_parameter(key, DictRead.as_float(item[key]))
	view.material = grade
	# Optional moving backdrop (menuloops_1219): an item may name `video`, an .ogv beside the still. The still stays
	# under it while the video starts or if it cannot be read. Off with `--xxi-off=motion`. Presentation only: no input, no signal into the game.
	var clip: String = DictRead.as_string(item.get("video", ""))
	if not clip.is_empty() and clip == clip.get_file() and clip.get_extension().to_lower() == "ogv" \
			and not is_off(args, "motion") and FileAccess.file_exists(dir.path_join(clip)):
		var stream: VideoStreamTheora = VideoStreamTheora.new()
		stream.file = dir.path_join(clip)
		var player: VideoStreamPlayer = VideoStreamPlayer.new()
		player.stream = stream
		player.expand = true
		player.loop = true
		player.autoplay = true
		player.volume_db = -80.0
		player.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Its own grade, alpha from the video texel: the still's grade writes alpha 1, which as the parent material
		# would paint an opaque rect over the still before the first frame (for good if Theora never decodes).
		var video_shader: Shader = Shader.new()
		video_shader.code = GRADE.replace("vec3 rgb = texture(TEXTURE, UV).rgb;",
				"vec4 texel = texture(TEXTURE, UV);\n\tvec3 rgb = texel.rgb;").replace("clamp(rgb, 0.0, 1.0), 1.0)",
				"clamp(rgb, 0.0, 1.0), texel.a)")
		var video_grade: ShaderMaterial = ShaderMaterial.new()
		video_grade.shader = video_shader
		for video_key: String in ["dim", "green", "vignette"]:
			video_grade.set_shader_parameter(video_key, DictRead.as_float(item[video_key]))
		player.material = video_grade
		player.visible = false   # the still shows until the first frame is out
		# Same crop as the still (STRETCH_KEEP_ASPECT_COVERED): a stretched clip looked thin on a 4:3 window.
		view.clip_contents = true
		var _fit: int = view.resized.connect(_cover_video.bind(view, player))
		view.add_child(player)
		_cover_video(view, player)
		var watch: Timer = Timer.new()
		watch.name = "XxiVideoWatch"
		watch.wait_time = 0.1
		watch.autostart = true
		view.add_child(watch)
		var _watched: int = watch.timeout.connect(_reveal_video.bind(player, watch))
		var _visibility: int = view.visibility_changed.connect(_sync_video.bind(view, player))
	if item.get("glass", false) == true and group in ["soldier", "catalogue"] and not is_off(args, "glass"):
		view.set_meta("xxi_glass", true)
	return view
