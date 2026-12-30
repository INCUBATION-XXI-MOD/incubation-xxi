shader_type spatial;

// Ee'Ther cloak: the thin cold line round the silhouette. One copy of the part, shifted by a screen-space step;
// stencil 128 (written by ee_cloak.gdshader and by this pass) keeps the line outside the body and draws each
// pixel once. Depth tested, so walls and units in front hide it. It covers the whole silhouette and never fades
// out; it pulses, shimmers along the edge and is brighter on edges facing up (an even line read as a selection
// marker to the art-critic, 2026-12-19).
render_mode blend_mix, unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 128;

uniform vec2 shift = vec2(1.0);
uniform float width = 1.25;          // px per axis on a 960-line view (the unit is about 105 px tall there)
uniform vec3 colour : source_color = vec3(0.64, 0.88, 1.0);
uniform float alpha_low = 0.34;      // the faintest point of the line: still seen on the dark floor
uniform float alpha_high = 0.95;
uniform float period = 2.4;          // seconds of the pulse
uniform float grain = 17.0;          // px (960 lines) of one shimmer patch

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.xy += shift * width * (VIEWPORT_SIZE.y / 960.0) * 2.0 / VIEWPORT_SIZE * POSITION.w;
}

// 2026-12-25: the hull line read as an error to the critic; the body's own Fresnel edge carries the shape.
void fragment() {
	discard;
}
