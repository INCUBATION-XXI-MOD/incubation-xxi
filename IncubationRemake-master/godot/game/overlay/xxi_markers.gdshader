shader_type spatial;
// Sprint 77, `--xxi-markers` (XxiMarkers): the acting soldier's and the comrades' marker as light on the floor they
// stand on. Depth-tested: a wall, a crate or a body in front of the quad hides it. The body is
// `xxi_markers.gdshaderinc` (the technique is described there); the creature's ring is `xxi_markers_target.gdshader`.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

#include "res://game/overlay/xxi_markers.gdshaderinc"
