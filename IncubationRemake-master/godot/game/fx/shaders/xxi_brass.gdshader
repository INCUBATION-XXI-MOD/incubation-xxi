shader_type spatial;
// Sprint 25, --xxi-fx iteration 3: the game's own cartridge cases in flight (A_CASE, BlobModels.set_skin) while
// the layer is on -- brass: a metal of the case page's own colour (XxiFx reads it from the part of the page the
// case is drawn from), lit by the hall as the marks are (xxi_fx_light.gdshaderinc): the floor's ambient and the
// lamps' pools on its body, every lamp's and effect light's highlight in its own colour, the hall's cold at
// grazing angles. The records, the model, its motion and its timing are the game's; only the material differs.
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://game/fx/shaders/xxi_fx_light.gdshaderinc"

// The case page's colour (sRGB), set by XxiFx.
uniform vec3 tint = vec3(0.47, 0.5, 0.07);
// The diffuse share of the colour, the roughness, the highlight's gain, the most light the body takes.
const float BODY = 0.35;
const float ROUGH = 0.3;
const float GAIN = 1.6;
const float LIGHT_CAP = 3.0;

// Close to the camera the case is drawn slimmer and shorter (the game's 4 x 12 x 4 cm box filled 90 px there and
// read as a yellow block); from FAR_M on it keeps the game's size, so it stays visible in the high views.
const float NEAR_M = 3.0;
const float FAR_M = 15.0;
const float NEAR_THIN = 0.3;
const float NEAR_LONG = 0.5;

varying vec3 v_world;
// The case's own cross-section (its long axis is the mesh's z): a round body's normal for the box.
varying vec3 v_round;

void vertex() {
	float far = smoothstep(NEAR_M, FAR_M, length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz));
	v_round = vec3(VERTEX.xy, 0.0);
	VERTEX.xy *= mix(NEAR_THIN, 1.0, far);
	VERTEX.z *= mix(NEAR_LONG, 1.0, far);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// The long sides are lit as one cylinder; the two end caps keep their flat normal.
	vec3 round_n = (MODEL_MATRIX * vec4(v_round, 0.0)).xyz;
	vec3 axis = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	if (abs(dot(n, axis)) < 0.7 && length(round_n) > 0.0001) {
		n = normalize(round_n);
	}
	vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - v_world);
	if (dot(n, eye) < 0.0) {
		n = -n;
	}
	vec3 f0 = xfx_to_linear(tint);
	vec3 col = f0 * BODY * min(xfx_diffuse(v_world, n), vec3(LIGHT_CAP));
	col += xfx_specular(v_world, n, eye, ROUGH, f0) * GAIN;
	float facing = clamp(dot(n, eye), 0.0, 1.0);
	vec3 fresnel = f0 + (1.0 - f0) * pow(1.0 - facing, 5.0);
	col += (xfx_lit() ? XFX_ENV_HIGH : vec3(0.06)) * fresnel;
	col = mix(col, XFX_HAZE_COLOUR, xfx_haze(-VERTEX.z));
	ALBEDO = xfx_to_srgb(col);
}
