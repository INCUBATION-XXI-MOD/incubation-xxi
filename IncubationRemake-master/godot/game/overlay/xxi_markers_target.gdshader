shader_type spatial;
// Sprint 79, `--xxi-markers` (XxiMarkers): the aimed-at creature's ring. The same light on the floor as
// `xxi_markers.gdshader`, but drawn without the depth test so that where a crate or the creature's own body stands
// in front of the ring it is drawn as a thin dashed line seen through it (XXI_GHOST in `xxi_markers.gdshaderinc`);
// where nothing stands in front it acts exactly as the depth-tested marker.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

#define XXI_GHOST
#include "res://game/overlay/xxi_markers.gdshaderinc"
