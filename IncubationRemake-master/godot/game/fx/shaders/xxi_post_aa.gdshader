shader_type canvas_item;
// Sprint 58, `--xxi-perf=postaa` (XxiPostAa): a full-screen edge-smoothing pass
// over the finished 3D frame, drawn on a canvas layer below every 2D layer, so
// the HUD, text and cursor are drawn over it untouched. Compatibility renderer:
// Godot's own FXAA / SMAA do nothing there (qa/sprint57/NOTES.md).
//
// Only geometry edges are smoothed: xxi_post_aa_mask.gdshader leaves alpha 0
// where the depth buffer has a silhouette or a crease, so texture detail away
// from them is never touched. On such a pixel with a luma edge, the pass
// averages two taps half a pixel either way along the edge (the tangent of
// the 3x3 Sobel gradient of luma; bilinear, so a 1-2-1 filter along the edge
// and none across it): the stair steps of a near-diagonal edge fold into a
// ramp, as more MSAA samples would give. A directional along-edge filter in
// the family of NFAA / DLAA, written for this project (no code copied); the
// project's own licence. The first try, an FXAA 3.11-style pass, is kept in
// qa/sprint58 (try1_fxaa.gdshader.txt) with its numbers. It writes alpha 1
// everywhere, so the frame's alpha is as it was before the mask.
// Presentation only.
render_mode unshaded, blend_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
// A masked pixel is smoothed when its 4-neighbour luma contrast is above
// max(MIN, max luma * RELATIVE).
uniform float edge_relative = 0.0833;
uniform float edge_min = 0.0312;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

float luma_at(vec2 uv) {
	return luma(textureLod(screen_tex, uv, 0.0).rgb);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec4 centre = textureLod(screen_tex, uv, 0.0);
	COLOR = vec4(centre.rgb, 1.0);
	if (centre.a < 0.5) {
		float l_m = luma(centre.rgb);
		float l_n = luma_at(uv + vec2(0.0, -px.y));
		float l_s = luma_at(uv + vec2(0.0, px.y));
		float l_w = luma_at(uv + vec2(-px.x, 0.0));
		float l_e = luma_at(uv + vec2(px.x, 0.0));
		float l_max = max(max(max(l_n, l_s), max(l_w, l_e)), l_m);
		float l_min = min(min(min(l_n, l_s), min(l_w, l_e)), l_m);
		if (l_max - l_min >= max(edge_min, l_max * edge_relative)) {
			float l_nw = luma_at(uv + vec2(-px.x, -px.y));
			float l_ne = luma_at(uv + vec2(px.x, -px.y));
			float l_sw = luma_at(uv + vec2(-px.x, px.y));
			float l_se = luma_at(uv + vec2(px.x, px.y));
			float gx = (l_ne + 2.0 * l_e + l_se) - (l_nw + 2.0 * l_w + l_sw);
			float gy = (l_sw + 2.0 * l_s + l_se) - (l_nw + 2.0 * l_n + l_ne);
			vec2 along = vec2(-gy, gx) / (length(vec2(gx, gy)) + 1e-6);
			vec3 a = textureLod(screen_tex, uv + along * 0.5 * px, 0.0).rgb;
			vec3 b = textureLod(screen_tex, uv - along * 0.5 * px, 0.0).rgb;
			COLOR = vec4(0.5 * (a + b), 1.0);
		}
	}
}
