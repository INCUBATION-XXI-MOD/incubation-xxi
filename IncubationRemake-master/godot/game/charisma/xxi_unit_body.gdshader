shader_type spatial;

// A replaced body's parts under `--xxi-units` ([XxiUnits], sprint 26): the
// same maps as hd_body.gdshader, drawn for the game camera, where a soldier is
// about 45 px tall. XxiUnits gives every replaced body this shader in place of
// hd_body.gdshader, with the same textures; without the flag nothing reads it.
//
// * The body marks its pixels in the stencil buffer (XxiUnits.STENCIL_MARK),
//   so the hall's ambient occlusion pass, sized for crates against the floor,
//   leaves them alone: its 1.3 m hemisphere found the body's own limbs and the
//   floor behind it and drew its per-pixel noise on the figure (the checker).
// * The flat ambient (HdModels.AMBIENT) becomes a hemisphere: cool from above,
//   darker from below, so a figure reads lit on its shoulders and grounded at
//   its feet instead of evenly grey.
// * A cool rim on the silhouette, strongest on the upward-facing edges (a back
//   light from the hall's high cold), so a dark red figure separates from the
//   dark wet floor without glowing; it is emission, so no shadow cuts it.
// * Fine detail at the game camera: the normal map fades out and the
//   roughness widens with the pixel's footprint (geometric specular
//   antialiasing, Tokuyoshi and Kaplanyan 2019), so sub-pixel relief and
//   facets no longer flicker into a salt-and-pepper of highlights.
// With `--xxi-off=unitlight` ([member light_on] 0) only the mark stays: the
// rest is hd_body.gdshader's own look.
render_mode ambient_light_disabled;
stencil_mode write, compare_always, 64;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
// glTF's order: R occlusion, G roughness, B metal.
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D emission_map : source_color, hint_default_black, filter_linear_mipmap_anisotropic;
// hd_body.gdshader's flat ambient (linear), used while light_on is 0.
uniform vec3 ambient = vec3(0.0);
uniform float light_on = 1.0;

// Look-development tuning (sprint 26), set by eye on _C_141 and _C_140 at the
// game camera with the p5 marine and the 1997 squad (qa/sprint26/NOTES.md):
// the hemisphere, linear, from straight up and straight down (HdModels.AMBIENT
// was 0.35 everywhere);
// uniforms so a look round can sweep them in the running scene (qa harness).
uniform vec3 sky = vec3(0.42, 0.45, 0.52);
uniform vec3 ground = vec3(0.12, 0.12, 0.13);
// the rim's colour, its fall-off from the silhouette, and the share it keeps on
// a downward-facing edge;
uniform vec3 rim_colour = vec3(0.55, 0.70, 1.0);
// readability (XxiReadability): 0..1 per instance, eased up on the selected unit; the rim gains up to SEL_RIM_GAIN.
instance uniform float sel_rim = 0.0;
const float SEL_RIM_GAIN = 1.6;
const float RIM_FROM = 0.55;
const float RIM_LOW = 0.35;
// the normal map's strength fades from NORMAL_FULL to NORMAL_FLAT of its texels
// per pixel (at the size it is drawn at), to NORMAL_FLOOR of its depth;
const float NORMAL_FULL = 2.0;
const float NORMAL_FLAT = 8.0;
const float NORMAL_FLOOR = 0.3;
// the most the normal's variance across a pixel adds to the roughness squared.
const float SPEC_AA_MAX = 0.25;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

void fragment() {
	vec3 albedo = texture(albedo_map, UV).rgb;
	float card_alpha = texture(albedo_map, UV).a;
	if (card_alpha < 0.5) {
		discard;
	}
	SPECULAR = card_alpha < 0.999 ? 0.12 : 0.5;
	vec3 orm = texture(orm_map, UV).rgb;
	ALBEDO = albedo;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	if (light_on > 0.0) {
		float texels = max(length(dFdx(UV)), length(dFdy(UV))) * float(textureSize(normal_map, 0).x);
		NORMAL_MAP_DEPTH = mix(1.0, NORMAL_FLOOR, smoothstep(NORMAL_FULL, NORMAL_FLAT, texels));
		vec3 dn = fwidth(NORMAL);
		float alpha = orm.g * orm.g;
		ROUGHNESS = sqrt(clamp(alpha + min(2.0 * dot(dn, dn), SPEC_AA_MAX), 0.0, 1.0));
		float up = dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		vec3 hemisphere = mix(ground, sky, up * 0.5 + 0.5);
		float edge = smoothstep(RIM_FROM, 1.0, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
		vec3 grey = vec3(dot(albedo, LUMA));
		vec3 rim = rim_colour * edge * mix(RIM_LOW, 1.0, clamp(up, 0.0, 1.0)) * (mix(albedo, grey, 0.5) * 0.5 + 0.3) * (1.0 + SEL_RIM_GAIN * sel_rim);
		EMISSION = texture(emission_map, UV).rgb + albedo * hemisphere * orm.r + rim;
	} else {
		ROUGHNESS = orm.g;
		EMISSION = texture(emission_map, UV).rgb + albedo * ambient * orm.r;
	}
}
