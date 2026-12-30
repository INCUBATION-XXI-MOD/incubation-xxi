extends RefCounted

## XXI only (FB1217_26): where the video files are, and the one way a `.ogv` is put on the screen. Preloaded, it has
## no `class_name`. Presentation only; nothing here takes input.

## Beside the repository's mod folder; absent (an export, a copy without the files) means no video anywhere.
const FOLDER: String = "../../XXI_Century_Mod_Build/xxi_runtime/live/xxi_video"
## The main menu's looping background.
const MENU_LOOP: String = "menu_background_loop.ogv"
const PLAYER_NAME: String = "Video"


static func folder() -> String:
	return ProjectSettings.globalize_path("res://").path_join(FOLDER).simplify_path()


## A black area (*area* as fractions of the parent) with the video fitted into it, or covering it when *cover*.
static func surface(path: String, area: Rect2, cover: bool) -> Control:
	var back: ColorRect = ColorRect.new()
	back.color = Color.BLACK
	back.clip_contents = true
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.anchor_left = area.position.x
	back.anchor_top = area.position.y
	back.anchor_right = area.end.x
	back.anchor_bottom = area.end.y
	var fit: AspectRatioContainer = AspectRatioContainer.new()
	fit.set_anchors_preset(Control.PRESET_FULL_RECT)
	fit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fit.ratio = 16.0 / 9.0
	fit.stretch_mode = AspectRatioContainer.STRETCH_COVER if cover else AspectRatioContainer.STRETCH_FIT
	back.add_child(fit)
	var video: VideoStreamPlayer = VideoStreamPlayer.new()
	video.name = PLAYER_NAME
	video.expand = true
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.volume_db = -80.0
	var stream: VideoStreamTheora = VideoStreamTheora.new()
	stream.file = path
	video.stream = stream
	fit.add_child(video)
	return back


static func player_of(back: Control) -> VideoStreamPlayer:
	return back.get_child(0).get_node(PLAYER_NAME) as VideoStreamPlayer
