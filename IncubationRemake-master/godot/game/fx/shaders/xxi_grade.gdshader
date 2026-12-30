// climate_1218: the mission view's grade and vignette (XxiGrade). One pass over the finished 3D frame, in the
// display space the Compatibility renderer hands a canvas item. Every step can only take light away (the mix keeps
// the pixel's luma, the power is >= 1, the factors are <= 1, the dither is negative), so no pixel's luma rises
// beyond the 8-bit rounding (under one level): the owner's rule is a darker mood, never a brighter one.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
// The 3D view's window in screen UV: x, y, width, height (XxiGrade.frame).
uniform vec4 window_uv = vec4(0.0, 0.0, 1.0, 1.0);

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);	// Rec. 709 weights
const float SATURATION = 0.78;
const float GAMMA = 1.18;	// darkens the middle, keeps black black and white white
const vec3 TINT = vec3(0.92, 0.96, 1.0);	// cold: red and green down, blue as it was
const float VIGNETTE = 0.45;	// the light taken at the window's corners
const float VIGNETTE_START = 0.45;	// of the centre-to-corner distance: the middle stays whole
const float VIGNETTE_END = 1.0;
// Shadows keep their detail (round 1 crushed the walkway and crates of the darkest missions, C_102 and C_106): at
// this source luma and below the power is off and only part of the vignette applies; in full from SHADOW_HIGH.
const float SHADOW_LOW = 0.02;
const float SHADOW_HIGH = 0.25;
const float SHADOW_VIGNETTE = 0.3;
// The deck marks (movement digits, the selection frame) are the interface's saturated green laid in the 3D floor:
// a pixel this much greener than its red and blue keeps its colour, so the interface stays green.
const float MARK_LOW = 0.12;
const float MARK_HIGH = 0.30;

void fragment() {
	vec3 source = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	vec3 graded = mix(vec3(dot(source, LUMA)), source, SATURATION);
	float lit = smoothstep(SHADOW_LOW, SHADOW_HIGH, dot(source, LUMA));
	graded = pow(graded, vec3(mix(1.0, GAMMA, lit))) * TINT;
	float mark = smoothstep(MARK_LOW, MARK_HIGH, source.g - max(source.r, source.b));
	graded = mix(graded, source, mark);
	vec2 from_centre = (SCREEN_UV - window_uv.xy) / window_uv.zw - vec2(0.5);
	float edge = smoothstep(VIGNETTE_START, VIGNETTE_END, length(from_centre) * 1.41421356);
	graded *= 1.0 - VIGNETTE * edge * mix(SHADOW_VIGNETTE, 1.0, lit) * (1.0 - mark);
	// Interleaved gradient noise, downward only: the darkened ramps do not band.
	float noise = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	graded -= vec3(noise * lit * (1.0 - mark) / 255.0);
	COLOR = vec4(clamp(graded, vec3(0.0), vec3(1.0)), 1.0);
}
