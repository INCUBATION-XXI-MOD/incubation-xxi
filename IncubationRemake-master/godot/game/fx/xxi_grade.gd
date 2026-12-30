extends CanvasLayer
## climate_1218, the first atmosphere effect of the XXI layer: the mission's 3D
## view darker, colder and less saturated, with a vignette ([constant SHADER]).
## It lives under the mission's scene root and goes with it, so the campaign
## map, the upgrade base and the screens' own art never have it. Its
## [constant LAYER] is below every 2D layer that carries interface (the default
## canvas, the marker plates, the floating texts, the HUD, the screens), so it
## reads the 3D frame only and everything 2D is drawn over it untouched.
## Made only on the XXI path with `--hd` and without `--xxi-off=grade`
## ([method wanted]); shown only under the ENHANCED preset and while the scene
## root is shown. Hidden, it draws nothing and copies no screen. Presentation
## only: nothing here is read by a rule, a save or the hash.

## Above [constant XxiPostAa.LAYER] (the edges are smoothed first), below the
## rain of [XxiScenery] (layer -1, drawn over the grade as before) and the
## default canvas (0).
const LAYER: int = -10
const SHADER: String = "res://game/fx/shaders/xxi_grade.gdshader"
const NAME: String = "XxiGrade"
const PARAM_WINDOW: StringName = &"window_uv"

var _material: ShaderMaterial = null
var _host: Node3D = null
var _active: bool = false


## Whether a mission gets the grade: the HD path only, and not named by
## `--xxi-off=` (`off`, [method XxiLighting.off_from_args]).
static func wanted(hd_dir: String, off: PackedStringArray) -> bool:
	return not hd_dir.is_empty() and not off.has(XxiLighting.OFF_GRADE)


func _init() -> void:
	name = NAME
	layer = LAYER
	visible = false
	_material = ShaderMaterial.new()
	_material.shader = load(SHADER) as Shader
	var rect: ColorRect = ColorRect.new()
	rect.name = "Pass"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.focus_mode = Control.FOCUS_NONE
	rect.material = _material
	add_child(rect)


## Hidden whenever `host` (the mission's scene root) is: a [CanvasLayer] does
## not take its 3D parent's visibility, and a sequence hides that root.
func follow(host: Node3D) -> void:
	_host = host
	var _error: int = host.visibility_changed.connect(_sync)
	_sync()


## `on`: the preset is ENHANCED.
func set_active(on: bool) -> void:
	_active = on
	_sync()


## The vignette is centred on the 3D view's window, not on the whole screen
## (the interface plate covers the screen's edges): `window` in the units of
## `render`, the pair [method CameraRig.frame_projection] frames the camera by.
func frame(window: Rect2, render: Vector2) -> void:
	if render.x <= 0.0 or render.y <= 0.0 or window.size.x <= 0.0 or window.size.y <= 0.0:
		push_warning("xxi grade: window %s of %s is empty; refused" % [window, render])
		return
	_material.set_shader_parameter(PARAM_WINDOW, Vector4(window.position.x / render.x,
		window.position.y / render.y, window.size.x / render.x, window.size.y / render.y))


func _sync() -> void:
	visible = _active and (_host == null or _host.visible)
