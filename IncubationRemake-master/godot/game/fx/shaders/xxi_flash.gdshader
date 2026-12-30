shader_type spatial;
// The --xxi-fx hit flash: the additive glow (xxi_glow.gdshaderinc) drawn over the armour it sits on, so a body
// between it and the camera cannot swallow the hit. Two or three frames long (XxiFx.FLASH_SECONDS).
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled;
#include "res://game/fx/shaders/xxi_glow.gdshaderinc"
