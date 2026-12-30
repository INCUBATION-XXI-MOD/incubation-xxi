shader_type spatial;
// Sprint 89, `--xxi-markers` part 2 (XxiMarkers): the acting soldier's ring as a thin dashed line where a raised block
// (a crate or a wall cell of `raised_mask`) stands in front of it, and all round on a raised top (`ghost_all`), so a
// soldier hidden behind or standing on a crate keeps a clear mark. Drawn without the depth test, over the
// depth-tested disc of `xxi_markers.gdshader`; it adds nothing anywhere else (XXI_GHOST_ONLY in
// `xxi_markers.gdshaderinc`). A body in front (the soldier's own legs, a comrade) never draws it.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

#define XXI_GHOST
#define XXI_GHOST_ONLY
#include "res://game/overlay/xxi_markers.gdshaderinc"
