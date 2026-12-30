class_name XxiPostAa
extends CanvasLayer
## Sprint 58, `--xxi-perf=postaa` ([constant XxiLighting.PERF_POST_AA]): a
## full-screen pass that smooths the geometry edges of the finished 3D frame,
## so MSAA 2x can stand in for 4x. The Compatibility renderer's own FXAA and
## SMAA do nothing (qa/sprint57/NOTES.md), so it is two pieces of our own:
## - [method mask_quad], a full-screen quad last in the 3D transparent pass
##   ([constant MASK_SHADER]): it reads the depth buffer and leaves alpha 0 on
##   the silhouettes and creases, every colour untouched (XxiLighting hangs
##   it under the camera, as it does the contact pass);
## - this layer, a canvas item that reads the screen ([constant SHADER]): on
##   those pixels only it averages two taps along the edge, and it writes
##   alpha 1 everywhere. It sits on [constant LAYER], below every 2D layer of
##   the game (the default canvas, the floating texts, the HUD, the screens),
##   so it reads the 3D frame with its effects, and everything 2D is drawn
##   over it untouched. It never takes the mouse.
## Presentation only; both are shown only under a preset that wants
## anti-aliasing ([method GraphicsMode.msaa]).

## Below the default canvas (0) and every CanvasLayer the game makes.
const LAYER: int = -100
const SHADER: String = "res://game/fx/shaders/xxi_post_aa.gdshader"
const MASK_SHADER: String = "res://game/fx/shaders/xxi_post_aa_mask.gdshader"
const NAME: String = "XxiPostAa"
const MASK_NAME: String = "XxiPostAaMask"


## The layer with its full-screen pass, hidden until [method show_for].
static func create() -> XxiPostAa:
	var made: XxiPostAa = XxiPostAa.new()
	made.name = NAME
	made.layer = LAYER
	made.visible = false
	var rect: ColorRect = ColorRect.new()
	rect.name = "Pass"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.focus_mode = Control.FOCUS_NONE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(SHADER) as Shader
	rect.material = material
	made.add_child(rect)
	return made


## The edge mask's full-screen quad (a 2 x 2 quad the shader puts over the
## whole view), last of the transparent pass, casting nothing, never culled.
static func mask_quad() -> MeshInstance3D:
	var quad: MeshInstance3D = MeshInstance3D.new()
	quad.name = MASK_NAME
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(2.0, 2.0)
	quad.mesh = mesh
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(MASK_SHADER) as Shader
	material.render_priority = Material.RENDER_PRIORITY_MAX
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.extra_cull_margin = 16384.0
	return quad


## Shows the pass where the preset wants anti-aliasing (`on`), hides it
## otherwise.
func show_for(on: bool) -> void:
	visible = on
