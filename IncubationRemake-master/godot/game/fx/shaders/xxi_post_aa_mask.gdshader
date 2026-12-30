// Sprint 58, `--xxi-perf=postaa` (XxiPostAa): the geometry-edge mask the
// edge-smoothing pass (xxi_post_aa.gdshader) reads, so it smooths the edges
// MSAA would have smoothed -- silhouettes and creases -- and leaves texture
// detail alone. A full-screen quad, the last of the transparent pass
// (render_priority max), reads the depth buffer: a pixel whose reciprocal
// view depth (affine across the screen on any plane) jumps against a
// neighbour, or bends (a second difference), is a geometry edge. It writes
// only alpha: blend_sub with a black albedo subtracts nothing from any colour
// and takes the frame's alpha (1) down to 0 on an edge. The pass puts alpha
// back to 1.
// Presentation only.
shader_type spatial;
render_mode unshaded, blend_sub, depth_draw_never, depth_test_disabled,
	cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
// A jump of this share of the reciprocal depth to a neighbour: a silhouette.
uniform float step_share = 0.004;
// A second difference of this share: a crease (two faces meeting).
uniform float crease_share = 0.0015;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

// 1 / the view distance at `screen`.
float reciprocal_at(vec2 screen, mat4 inverse_projection) {
	float depth = textureLod(depth_texture, screen, 0.0).r;
	vec4 at = inverse_projection * vec4(vec3(screen, depth) * 2.0 - 1.0, 1.0);
	return at.w / max(abs(at.z), 1e-6);
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float c = reciprocal_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float n = reciprocal_at(SCREEN_UV + vec2(0.0, -px.y), INV_PROJECTION_MATRIX);
	float s = reciprocal_at(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float w = reciprocal_at(SCREEN_UV + vec2(-px.x, 0.0), INV_PROJECTION_MATRIX);
	float e = reciprocal_at(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float jump = max(max(abs(n - c), abs(s - c)), max(abs(w - c), abs(e - c)));
	float bend = max(abs(n + s - 2.0 * c), abs(w + e - 2.0 * c));
	ALBEDO = vec3(0.0);
	ALPHA = (jump > step_share * c || bend > crease_share * c) ? 1.0 : 0.0;
}
