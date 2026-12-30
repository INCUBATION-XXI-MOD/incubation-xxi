shader_type spatial;

// A replaced body's parts under `--xxi-units` with its `unitlamps` part (sprint 39, [XxiUnits]): the body
// shaded as a thing that stands in the hall, by the hall's own lamps. XxiUnits gives every replaced body this
// shader in place of xxi_unit_body.gdshader (sprint 26), with the same maps; `--xxi-off=unitlamps` gives it that
// shader back, and the picture is sprint 26's again. Measured before (qa/sprint39/NOTES.md): about two thirds of a
// replaced body's light at the game camera was sprint 26's hemisphere, emission from the geometric normal that
// never saw the normal map; the rest the sun's white key from its fixed direction and the camera-side fill; and
// the marine pack carries no tangents, so its normal map drew nothing at all.
//
// * The normal: the normal map on a tangent frame of the pixel's own derivatives (Schueler 2013, "Followup:
//   normal mapping without precomputed tangents"; glTF's green up the texture), so a mesh with no tangents takes
//   its map too. It fades with the pixel's footprint as in sprint 26. The lamps, the sky, the fill and the real
//   lights read it; the mirrored sky, the top sheen and the rim read the geometric normal (steady at 45 px).
// * The hall's lamps (XxiLighting's table `xxi_lamps`, the rows and the fall-off of scene.gdshaderinc's
//   xxi_lamp_light()): a wrapped diffuse per lamp times the share of its pool the table draws (0 where one of
//   XxiLighting's shadowed real lights draws the lamp; light() takes that one as it comes), and every lamp's
//   highlight (GGX, widened by the source's size). So a body has a lit and a shaded side where the floor round
//   it has its pools.
// * The camera-side fill at a lower gain, here (XxiUnits.dress_fill() takes HdModels' fill light off the body).
// * The sky: a cool hemisphere from the mapped normal, kept at sky_shadow in the sun's shadow, so a body in a
//   wall's shadow darkens as the floor does; the sun's own white key from its fixed direction is not drawn.
// * A cool sky caught at grazing angles by the upward faces (a mirrored hemisphere, Fresnel-weighted, a broad
//   sheen on rough faces; from the geometric normal, steady at 45 px) and a restrained cool rim on the upward silhouette: what parts a warm body from the
//   warm floor at the game camera.
// All of it but the rim is light, not paint: the fragment gathers the lamps (world space, varyings) and the sun's
// pass adds them with the sky and the fill (light(), directional), so the renderer multiplies them by the albedo
// in linear light and encodes once -- a saturated colour stays saturated under a lamp. While no sun is up
// (`shadow_strength` 0: a cutscene hides the suns) there is no such pass, and the same light goes into EMISSION.
// Kept from sprint 26: the stencil mark (the hall's occlusion pass skips the body) and the roughness widened by
// the normal's variance across the pixel (geometric specular antialiasing).
// Look-development tuning, set on _C_141 and _C_140 at the game camera and close up (qa/sprint39/NOTES.md):
// uniforms, so a look round can sweep them in the running scene.
//
// Sprint 49c, the painted material (`paint_on`, 0 by default: XxiUnits sets 1 only on a model whose record asks for it,
// HdModels' `xxi_paint`, and never with `--xxi-off=unitpaint`; at 0 every line below runs exactly as before). Measured (qa/sprint49/NOTES.md, Diagnosis): the real lights clipped a
// fifth of a red body's pixels to R = 255 under the Linear tonemapper, the lamp highlight was the same broad sheen at
// every roughness, the cool add-ons lit dark neutral faces at full, and the normal map faded at 2-8 texels a pixel.
// With it on: (a) the real lights ease under a soft ceiling on the pixel's brightest output channel, as one factor on
// all three, so a bright red plate stays red; (b) the lamp highlight fades out with the roughness and its ceiling is
// higher, so a smooth face peaks tight and a rough one shows its paint; (c) the mirrored sky, the top sheen and the
// rim are held back on a dark albedo as on a warm one; (d) the normal map keeps its depth to PAINT_NORMAL_FULL /
// PAINT_NORMAL_FLAT texels a pixel.
render_mode ambient_light_disabled;
stencil_mode write, compare_always, 64;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
// glTF's order: R occlusion, G roughness, B metal.
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D emission_map : source_color, hint_default_black, filter_linear_mipmap_anisotropic;

global uniform sampler2D xxi_lamps;
global uniform int xxi_lamp_count;
// EffectLights' table (weapon fire, explosions), as scene.gdshaderinc's effect_light() reads it.
global uniform sampler2D fx_lights;
global uniform int fx_light_count;
const int FX_LIGHT_LIMIT = 16;
// SunShadow.GLOBAL_STRENGTH: not 0 while a sun is up.
global uniform float shadow_strength;
// Phase 4b (XxiTone): the baked ambient fill, in the units a picture is drawn in, decoded and added once in the sun's pass
// (what the pass adds is stored encoded, as in scene.gdshaderinc's light()); 0 without `--xxi-tone=`.
global uniform float xxi_tone_fill;
// A body's share of it, as a factor on its albedo: a flat radiance on a dark red armour washes it pale (the same share as
// scene.gdshaderinc's XXI_TONE_BODY_FILL).
const float TONE_FILL_SHARE = 8.0;
// XxiLighting.TABLE_LIMIT, as scene.gdshaderinc's XXI_LAMP_LIMIT.
const int LAMP_LIMIT = 32;

// The sky (linear, a factor on the albedo): straight up and straight down; its share in the sun's shadow.
uniform vec3 sky = vec3(0.29, 0.32, 0.43);
uniform vec3 ground = vec3(0.025, 0.025, 0.032);
uniform float sky_shadow = 0.55;
// The share of the baked occlusion (the ORM map's red) the sky and the fill take: the packs bake it deep (a mean
// of 0.5 over the creature's map), and at full it sank a body in a dark corner.
const float AO_SHARE = 0.6;
// The table lamps' diffuse and highlight, the real lamps' diffuse (light()).
uniform float lamp_gain = 0.6;
uniform float spec_gain = 1.4;
uniform float real_gain = 1.5;
// The lamps' light (a factor on the albedo) passes up to LAMP_KNEE and eases towards LAMP_CEILING above it, so a
// pale shell where pools overlap keeps a gradient instead of clipping.
const float LAMP_KNEE = 0.7;
const float LAMP_CEILING = 1.4;
// Sprint 39b, the key: one fixed direction for the hall (the sun's azimuth, SunShadow.AZIMUTH_DEGREES 35, lower:
// 40 deg up), so every replaced body has the same lit side and a clearly darker one and a 45 px figure reads as a
// volume; neutral, a factor on the albedo through the sun's pass (its shadow kept), a hard terminator.
uniform float key_gain = 1.6;
uniform vec3 key_colour = vec3(1.0, 0.97, 0.92);
const vec3 KEY_TO = vec3(0.43941, 0.64279, 0.62755);
// The share of the light kept on the side turned from the key, and the key's facing over which it rises to all.
uniform float form_dark = 0.3;
const float FORM_FROM = -0.2;
const float FORM_TO = 0.45;
// A near-black albedo (the marines' under-suit) keeps at least FORM_DARK_FLOOR on its shaded side, so it is not
// crushed: from DARK_ALBEDO.x to .y of luma the floor gives way to form_dark.
const float FORM_DARK_FLOOR = 0.6;
const vec2 DARK_ALBEDO = vec2(0.02, 0.12);
// The key's share in the sun's shadow: most of a hall lies in it, and gated fully the key vanished there.
const float KEY_SHADOW = 0.75;
const float BODY_KNEE = 0.85;
const float BODY_CEILING = 1.25;
// Sprint 39b: the effects' light (weapon fire) on a body: EffectLights' table with the lamps' wrap, its gain as
// scene.gdshaderinc's XXI_FX_GAIN for a 1997 body. It joins the lamps' light, so it is held by the form and eased
// by the body's shoulder (BODY_CEILING) like the rest: a flash cannot blow a body out.
uniform float fx_gain = 5.0;
// The camera-side fill (HdModels.FILL_YAW off the view axis, in view space).
uniform float fill_gain = 0.115;
const vec3 FILL_TO = vec3(0.42262, 0.0, 0.90631);
// The mirrored sky's gain, its colour low and high, and what a rough face keeps of it.
uniform float env_gain = 1.6;
uniform vec3 env_low = vec3(0.02, 0.025, 0.03);
uniform vec3 env_high = vec3(0.30, 0.38, 0.50);
const float ENV_ROUGH = 0.35;
// What a metal keeps of it: its own f0 mirrored the sky over the whole of a dark metal part, which read as grey
// speckle at the game camera.
const float ENV_METAL = 0.15;
// The hall's high cold seen on the upward planes (helmet, shoulders, backpack, the shell's crown): a broad cool
// sheen from above, added as light, not paint, and not held back by the Fresnel term (seen from the game camera
// those planes face the eye, where a dielectric mirrors almost nothing). Its power: how fast it leaves a plane
// as the plane tilts.
// Sprint 39b: a cool NEUTRAL tint (the bluer 39 tint turned the creature's amber pink-lavender, critic) at about
// twice the strength, and held back on a warm albedo (WARM_MASK: the creature's chitin, the marines' red) down to
// WARM_KEEP of it.
uniform vec3 top_sheen = vec3(0.21, 0.225, 0.25);
const float TOP_POWER = 3.0;
const vec2 WARM_MASK = vec2(0.25, 0.65);
const float WARM_KEEP = 0.15;
// The rim (encoded, laid on the picture), its fall-off from the silhouette and its share on a sideways or
// downward edge (none: on the thin legs a side rim read as speckle at the game camera); neutral, masked as above.
uniform vec3 rim_colour = vec3(0.3, 0.33, 0.37);
// readability (XxiReadability): 0..1 per instance, eased up on the selected unit. Its rim is also lifted off the key/up masks:
// a ring all round the silhouette at SEL_RIM_FILL of rim_colour, so the picked unit reads on a dark floor.
instance uniform float sel_rim = 0.0;
instance uniform vec2 sep_origin = vec2(0.0);
const float SEL_RIM_GAIN = 1.4;
const float SEL_RIM_FILL = 0.9;
const float RIM_FROM = 0.6;
const float RIM_LOW = 0.0;
// The lamps' diffuse wrap (scene.gdshaderinc's is 0.35, for walls just behind a lamp's plane).
const float WRAP = 0.15;
// A soft ceiling on the summed highlight (scene.gdshaderinc's XXI_SPEC_MAX).
const float SPEC_MAX = 0.55;
// As xxi_unit_body.gdshader: the normal map from NORMAL_FULL to NORMAL_FLAT texels per pixel fades to
// NORMAL_FLOOR of its depth; the most the normal's variance adds to the roughness squared.
const float NORMAL_FULL = 2.0;
const float NORMAL_FLAT = 8.0;
const float NORMAL_FLOOR = 0.3;
const float SPEC_AA_MAX = 0.25;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);
// Sprint 49c (see the head): 1 draws the painted material, 0 the light as it was. Look values below set on B2 and
// the installed squad pack at the close and the _C_140 start views (qa/sprint49/NOTES.md, Shader fix).
uniform float paint_on = 0.0;
// (a) The output (linear, a pixel's brightest channel of albedo x light; 1 is 255 on screen under the Linear
// tonemapper) passes up to real_knee and eases towards real_ceiling above it: the sun's pass on its own, and the
// real lights on top of it. real_ceiling stays under the 250 of 255 a clip counts from (0.94 is 248).
uniform float real_knee = 0.8;
uniform float real_ceiling = 0.94;
// With the ceiling in place the real lights can carry more: real_gain times this.
uniform float paint_real_scale = 1.333;
// The real lights' total, estimated per pixel from the table (XxiLighting: LIGHT_ENERGY, an omni's range over the
// lamp's radius and its attenuation, a pool cone's reach and width over the pool's), times real_estimate (set with
// the ceiling: the estimate is rough, measured at about a half to four times the lights' sum per pixel).
const float REAL_ENERGY = 1.2;
const float REAL_RADIUS = 1.2;
const float REAL_DECAY = 1.6;
const float POOL_CONE = 1.3;
uniform float real_estimate = 1.5;
// The least number of equal real lights a pass assumes it shares the pixel with (the beacon and weapon fire are
// not in the table).
uniform float real_overlap = 2.0;
// The sun's LIGHT_COLOR as light() reads it (SunShadow: white, energy 1, which Godot passes times PI), for base_peak.
uniform float base_scale = 3.14159;
// (b) The lamp highlight's share: 1 up to gloss_from of roughness (the perceptual one, the normal's variance
// included), none at gloss_to; its gain (spec_gain times this) and the soft ceiling on it, higher than SPEC_MAX, so
// a smooth face peaks.
uniform float gloss_from = 0.6;
uniform float gloss_to = 0.97;
uniform float paint_spec_scale = 3.2;
uniform float spec_ceiling = 1.5;
// (c) The cool add-ons' share over the albedo's value (its brightest linear channel): dark_keep below
// value_gate.x, all above value_gate.y.
uniform vec2 value_gate = vec2(0.015, 0.09);
uniform float dark_keep = 0.1;
// Sprint 106, the veil gate on an unpainted body (`veil_gate`, 0 by default: XxiUnits sets 1 unless
// `--xxi-off=unitveil`; the painted path is untouched): (c) above, and the warm hold (WARM_MASK, WARM_KEEP) widened
// to any hue, by the albedo's chroma ((max - min) / max) instead of its warmth. Measured (qa/sprint106/NOTES.md): the
// mirrored sky, the top sheen and the rim at full laid a grey veil of 0.10-0.20 linear over a saturated teal alien
// shell; the red squad was held back by its warmth already.
uniform float veil_gate = 0.0;
// Unit/floor separation (`sep_gain`, 0 by default: XxiUnits sets it only with `--xxi-unit-sep`, an XXI-only option the look
// file switches; at 0 no line below runs and the picture is exactly as before). Measured (qa/judge_kit/README.md): a dark
// body (a near-black under-suit, brown chitin) has the dark wet floor's own value at the game camera (unit median luma 29-34
// of 255 against a floor of 33-38, Michelson 0.02-0.13, the pre-check wants 0.16) and the add-ons above are held back on a dark
// albedo on purpose (dark_keep, value_gate, WARM_KEEP). The albedo itself is not dark (the brown alien's is 0.25 and more, linear):
// the hall's light on it is. No light is added to the scene (the three real lights per mesh are unchanged): the following terms are
// laid on the picture as the rim above is, weighted by how dark the body's own sun-pass output already is (sep_dark_w: full below
// SEP_OUT.x of the pixel's output luma as the picture carries it, none above SEP_OUT.y; the dark floor's own is about 0.13), so a lit or pale shell gets none and the dark mood stays:
// (1) a value lift, the albedo times SEP_LIFT, a little more on the upward faces and cut by the baked occlusion, so hue,
//     texture, form and crevices stay (a light factor on the albedo, never a flat glow);
// (2) a cool back-light edge on the silhouette, on every direction (not only the upward one, so the thin legs part from the
//     floor), weighted toward the lower body. The extra shadow lift and rim saturate at default gain.
uniform float sep_gain = 0.0;
const vec2 SEP_OUT = vec2(0.15, 0.45);
const float SEP_LIFT = 0.32;
const float SEP_LIFT_LOW = 0.55;
// Where the output is darkest (the marines' legs: a mid albedo in a shadowed pass, output luma 0.03-0.1) a lift that is a factor
// on the albedo gives a few levels only: SEP_DARK_ADD is added to the albedo there, fading out from 0 to SEP_DARK_OUT of the
// output luma (the texture's own detail stays, it is added to, not replaced).
const float SEP_DARK_ADD = 0.35;
const float SEP_DARK_OUT = 0.12;
const vec3 SEP_RIM = vec3(0.155, 0.192, 0.225);
const float SEP_RIM_FROM = 0.16;
const float SEP_RIM_LOW = 0.78;
// (d) The normal map's footprint fade under the painted material.
const float PAINT_NORMAL_FULL = 4.0;
const float PAINT_NORMAL_FLAT = 16.0;

// From the fragment to the sun's pass: the occlusion, the lamps' light (a factor on the albedo) and the
// highlights with the mirrored sky (radiance).
varying float occlusion;
// The shaded side's share for this pixel's albedo (form_dark, or more on a near-black one).
varying float shade_floor;
varying vec3 lamp_light;
varying vec3 lamp_spec;
// Sprint 49c (a), for the ceiling in light(): the brightest output channel the sun's pass gives the pixel, out of the
// sun's shadow and before the ceiling (light() eases base + real lights together: shoulder(base + total) less
// shoulder(base), so the sum stays under real_ceiling); the albedo times its diffuse share (1 - metal); and the real lights' summed
// light as estimated from the table (a factor on the albedo). Compatibility draws each shadowed light in a pass of
// its own (measured: the passes add linearly), so no pass sees the others: every pass takes the factor set by the
// estimated total.
varying float base_peak;
varying vec3 diffuse_albedo;
varying vec3 real_total;

vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// GGX with Smith's visibility (Karis 2013) for a lamp of radius `size` at `dist`: the lobe widened by the
// source's angle and renormalised.
float ggx(float nh, float nl, float nv, float alpha, float size, float dist) {
	float wide = clamp(alpha + size / (2.0 * dist), 0.0, 1.0);
	float a2 = wide * wide;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float k = alpha * 0.5;
	float vis = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	return a2 / (PI * d * d) * vis * (alpha * alpha) / a2;
}

// The form factor on a face of view-space normal `n`: form_dark turned from the key (`key_to`), 1 turned to it.
float form_of(vec3 n, vec3 key_to) {
	return mix(shade_floor, 1.0, smoothstep(FORM_FROM, FORM_TO, dot(n, key_to)));
}

// The sky, the key, the fill and the lamps on a face of view-space normal `n`: a factor on the albedo. `key_to`
// is KEY_TO in view space.
vec3 body_light(vec3 n, vec3 view_up, vec3 key_to, float shadow) {
	vec3 hemisphere = mix(ground, sky, dot(n, view_up) * 0.5 + 0.5) * mix(sky_shadow, 1.0, shadow);
	vec3 key = key_colour * key_gain * max(dot(n, key_to), 0.0) * mix(KEY_SHADOW, 1.0, shadow);
	// The form: the whole light (the lamps' too) held at form_dark on the side turned from the key, so a body in
	// a lamp's pool keeps a lit and a shaded side (measured: in a pool the lamps alone filled the shoulder below
	// and the sky and the key changed almost nothing).
	vec3 light = ((hemisphere + key + fill_gain * max(dot(n, FILL_TO), 0.0)) * mix(1.0, occlusion, AO_SHARE)
		+ lamp_light) * form_of(n, key_to);
	// Sprint 39b: the whole light eases above BODY_KNEE towards BODY_CEILING (a factor on the albedo), so a pale
	// shell under the key and a lamp keeps its colour instead of going pale.
	float level = dot(light, LUMA);
	if (level > BODY_KNEE) {
		float span = BODY_CEILING - BODY_KNEE;
		light *= (BODY_KNEE + span * (1.0 - exp(-(level - BODY_KNEE) / span))) / level;
	}
	return light;
}

// Sprint 49c (a): the soft shoulder on an output level (linear): x up to real_knee, then easing towards
// real_ceiling.
float real_shoulder(float x) {
	if (x <= real_knee) {
		return x;
	}
	float span = max(real_ceiling - real_knee, 1e-3);
	return real_knee + span * (1.0 - exp(-(x - real_knee) / span));
}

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
	occlusion = orm.r;
	shade_floor = mix(FORM_DARK_FLOOR, form_dark, smoothstep(DARK_ALBEDO.x, DARK_ALBEDO.y, dot(albedo, LUMA)));
	// The tangent frame from the derivatives (view space), the map read as Godot reads NORMAL_MAP.
	vec3 geo = normalize(NORMAL);
	vec3 dp1 = dFdx(VERTEX);
	vec3 dp2 = dFdy(VERTEX);
	vec2 du1 = dFdx(UV);
	vec2 du2 = dFdy(UV);
	vec3 dp2perp = cross(dp2, geo);
	vec3 dp1perp = cross(geo, dp1);
	vec3 t = dp2perp * du1.x + dp1perp * du2.x;
	vec3 b = dp2perp * du1.y + dp1perp * du2.y;
	float scale = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-20));
	vec2 xy = texture(normal_map, UV).rg * 2.0 - 1.0;
	float texels = max(length(du1), length(du2)) * float(textureSize(normal_map, 0).x);
	bool paint = paint_on > 0.5;
	// Sprint 49c (d): with the painted material the map keeps its depth to a finer footprint.
	float fade = paint ? smoothstep(PAINT_NORMAL_FULL, PAINT_NORMAL_FLAT, texels)
		: smoothstep(NORMAL_FULL, NORMAL_FLAT, texels);
	float depth = mix(1.0, NORMAL_FLOOR, fade);
	// glTF's green is up the texture, against the UV's v.
	vec3 mapped = t * scale * xy.x - b * scale * xy.y + geo * sqrt(max(0.0, 1.0 - dot(xy, xy)));
	vec3 bent = mix(geo, mapped, depth);
	// A degenerate frame (no UV change across the pixel) with a fully tilted texel: keep the geometric normal.
	vec3 n = dot(bent, bent) > 1e-8 ? normalize(bent) : geo;
	NORMAL = n;
	vec3 dn = fwidth(geo);
	float alpha = clamp(orm.g * orm.g + min(2.0 * dot(dn, dn), SPEC_AA_MAX), 0.0, 1.0);
	ROUGHNESS = sqrt(alpha);
	vec3 f0 = mix(vec3(0.04), albedo, orm.b);

	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - wp);
	float nv = max(dot(wn, eye), 1e-3);
	vec3 lamps = vec3(0.0);
	vec3 spec = vec3(0.0);
	vec3 real_sum = vec3(0.0);
	for (int i = 0; i < LAMP_LIMIT; i++) {
		if (i >= xxi_lamp_count) {
			break;
		}
		vec4 where = texelFetch(xxi_lamps, ivec2(i, 0), 0);
		vec3 to = where.xyz - wp;
		float dist = max(length(to), 1e-3);
		float radius = abs(where.w);
		if (paint) {
			// Sprint 49c (a): the shadowed real light that draws this lamp (the table's share 0), as light() will
			// take it unshadowed: XxiLighting's omni (range RADIUS 1.2 x the lamp's, attenuation REAL_DECAY) or,
			// over a pool, its cone (no distance decay; reach and width POOL_CONE x the pool's).
			vec4 real_src = texelFetch(xxi_lamps, ivec2(i, 2), 0);
			if (real_src.z < 0.5) {
				float att;
				if (where.w < 0.0) {
					float range = abs(to.y) * POOL_CONE + 2.0;
					float nd = dist / range;
					nd *= nd;
					nd *= nd;
					float window = max(1.0 - nd, 0.0);
					att = window * window * (1.0 - smoothstep(radius, radius * POOL_CONE, length(to.xz)));
				} else {
					float nd = dist / max(radius * REAL_RADIUS, 1e-3);
					nd *= nd;
					nd *= nd;
					float window = max(1.0 - nd, 0.0);
					// Sprint 63: a shaped lamp (negative radiance) carries its real light's decay (row 8).
					float decay = real_src.y < 0.0 ? texelFetch(xxi_lamps, ivec2(i, 8), 0).y : REAL_DECAY;
					att = window * window * pow(dist, -decay);
				}
				real_sum += texelFetch(xxi_lamps, ivec2(i, 1), 0).rgb * REAL_ENERGY * att
					* clamp((dot(wn, to / dist) + WRAP) / (1.0 + WRAP), 0.0, 1.0);
			}
		}
		// A negative radius is a ceiling lamp's pool: its reach is measured across the floor.
		float reach = where.w < 0.0 ? length(to.xz) : dist;
		float near = max(1.0 - reach / max(radius, 1e-3), 0.0);
		if (near <= 0.0) {
			continue;
		}
		vec4 colour = texelFetch(xxi_lamps, ivec2(i, 1), 0);
		vec4 source = texelFetch(xxi_lamps, ivec2(i, 2), 0);
		float fall = near * near * (3.0 - 2.0 * near);
		// Sprint 63: a shaped lamp's fall-off exponent (row 8; 0 keeps the curve above).
		if (source.y < 0.0) {
			float falloff = texelFetch(xxi_lamps, ivec2(i, 8), 0).x;
			if (falloff > 0.0) {
				fall = pow(near, falloff);
			}
		}
		vec3 l = to / dist;
		float nl = dot(wn, l);
		lamps += colour.rgb * fall * source.z * clamp((nl + WRAP) / (1.0 + WRAP), 0.0, 1.0);
		if (nl > 0.0) {
			vec3 h = normalize(l + eye);
			float vh = clamp(dot(eye, h), 0.0, 1.0);
			vec3 fresnel = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
			spec += colour.rgb * fall * fresnel * nl * PI
				* ggx(max(dot(wn, h), 0.0), nl, nv, max(alpha, 0.002), abs(source.x), dist);
		}
	}
	lamps *= lamp_gain;
	float level = dot(lamps, LUMA);
	if (level > LAMP_KNEE) {
		float span = LAMP_CEILING - LAMP_KNEE;
		lamps *= (LAMP_KNEE + span * (1.0 - exp(-(level - LAMP_KNEE) / span))) / level;
	}
	// Sprint 39b: the effects' light (weapon fire), as a 1997 body takes it (scene.gdshaderinc effect_light(): a
	// pulse's share for a body), with the lamps' wrap.
	vec3 fx = vec3(0.0);
	for (int i = 0; i < FX_LIGHT_LIMIT; i++) {
		if (i >= fx_light_count) {
			break;
		}
		vec4 at = texelFetch(fx_lights, ivec2(i, 0), 0);
		vec3 to = at.xyz - wp;
		float near = max(1.0 - length(to) / max(at.w, 1e-3), 0.0);
		if (near <= 0.0) {
			continue;
		}
		vec4 colour = texelFetch(fx_lights, ivec2(i, 1), 0);
		float facing = clamp((dot(wn, normalize(to + vec3(0.0, 1e-4, 0.0))) + WRAP) / (1.0 + WRAP), 0.0, 1.0);
		fx += colour.rgb * near * near * (colour.a < 1.0 ? colour.a : 1.0) * facing;
	}
	lamp_light = lamps * mix(1.0, orm.r, 0.5) + fx * fx_gain;
	if (paint) {
		// Sprint 49c (b): the highlight fades out with the roughness (a rough paint shows its colour, not a sheen)
		// and eases under a higher ceiling, so a smooth face keeps a tight, bright peak.
		spec *= spec_gain * paint_spec_scale * (1.0 - smoothstep(gloss_from, gloss_to, sqrt(alpha)));
		spec = spec * spec_ceiling / (vec3(spec_ceiling) + spec);
	} else {
		spec *= spec_gain;
		spec = spec * SPEC_MAX / (vec3(SPEC_MAX) + spec);
	}
	// The mirrored sky from the geometric normal: from the mapped one its Fresnel edge sparkled on the fine
	// relief at the game camera (qa/sprint39/NOTES.md).
	vec3 wg = normalize((INV_VIEW_MATRIX * vec4(geo, 0.0)).xyz);
	vec3 r = reflect(-eye, wg);
	vec3 env_fresnel = f0 + (1.0 - f0) * pow(1.0 - clamp(dot(wg, eye), 0.0, 1.0), 5.0);
	float warm = clamp((albedo.r - albedo.b) / max(albedo.r, 1e-3), 0.0, 1.0);
	float cool_share = mix(1.0, WARM_KEEP, smoothstep(WARM_MASK.x, WARM_MASK.y, warm));
	bool veil = !paint && veil_gate > 0.5;
	if (paint || veil) {
		// Sprint 49c (c): held back on a dark albedo too (a dark neutral collar read as a pale disc); sprint 106: on
		// an unpainted body with `veil_gate`.
		cool_share *= mix(dark_keep, 1.0, smoothstep(value_gate.x, value_gate.y, max(albedo.r, max(albedo.g, albedo.b))));
	}
	if (veil) {
		// Sprint 106: and on a strong hue of any kind, as on a warm one.
		float top = max(albedo.r, max(albedo.g, albedo.b));
		float chroma = (top - min(albedo.r, min(albedo.g, albedo.b))) / max(top, 1e-3);
		cool_share = min(cool_share, mix(1.0, WARM_KEEP, smoothstep(WARM_MASK.x, WARM_MASK.y, chroma)));
	}
	lamp_spec = spec + (mix(env_low, env_high, clamp(r.y, 0.0, 1.0)) * env_fresnel * env_gain
		+ top_sheen * pow(max(wg.y, 0.0), TOP_POWER)) * mix(ENV_ROUGH, 1.0, 1.0 - sqrt(alpha))
		* mix(1.0, ENV_METAL, orm.b) * orm.r * cool_share;
	// The rim, laid on the picture: a cool edge on the upward silhouette (geometric normal: steady at 45 px).
	vec3 view_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float edge = smoothstep(RIM_FROM, 1.0, 1.0 - clamp(dot(geo, VIEW), 0.0, 1.0));
	// Sprint 39b: the rim fades on the side turned from the key (on the marine's shaded shoulder it read as an
	// outline, critic).
	vec3 rim_key = normalize((VIEW_MATRIX * vec4(KEY_TO, 0.0)).xyz);
	vec3 sep = vec3(0.0);
	if (sep_gain > 0.0) {
		vec3 lit = albedo * (1.0 - orm.b) * body_light(n, view_up, rim_key, 1.0) * (shadow_strength > 0.0 ? base_scale : 1.0);
		float sep_dark_w = sep_gain * (1.0 - smoothstep(SEP_OUT.x, SEP_OUT.y, dot(lit, LUMA)));
		float up = clamp(dot(geo, view_up), 0.0, 1.0);
		float lower = 1.0 - smoothstep(0.20, 0.68, (wp.y - sep_origin.x) * sep_origin.y);
		// Preserve cavity detail and colour on the darkest material samples.
		float toe = (1.0 - smoothstep(0.025, 0.24, dot(lit, LUMA))) * mix(0.55, 1.0, orm.r);
		float rim_edge = smoothstep(SEP_RIM_FROM, 1.0, 1.0 - clamp(dot(geo, VIEW), 0.0, 1.0));
		vec3 lifted = albedo + vec3(SEP_DARK_ADD) * (1.0 - smoothstep(0.0, SEP_DARK_OUT, dot(lit, LUMA)));
		sep = sep_dark_w * (lifted * SEP_LIFT * mix(SEP_LIFT_LOW, 1.0, dot(geo, view_up) * 0.5 + 0.5) * mix(1.0, orm.r, 0.5)
			+ (vec3(0.060, 0.066, 0.070) * toe * (1.0 + 0.60 * lower)
			+ SEP_RIM * rim_edge * mix(SEP_RIM_LOW, 1.0, up) * mix(0.68, 1.25, lower)) / max(1.0, sep_gain));
	}
	EMISSION = texture(emission_map, UV).rgb + sep
		+ rim_colour * edge * mix(RIM_LOW, 1.0, clamp(dot(geo, view_up), 0.0, 1.0)) * cool_share
		* smoothstep(FORM_FROM, FORM_TO, dot(geo, rim_key)) * (1.0 + SEL_RIM_GAIN * sel_rim)
		+ rim_colour * edge * sel_rim * SEL_RIM_FILL;
	diffuse_albedo = albedo * (1.0 - orm.b);
	base_peak = 0.0;
	real_total = vec3(0.0);
	if (paint) {
		// Sprint 49c (a): what the sun's pass gives this pixel (out of the sun's shadow; with no sun, what the
		// EMISSION below lays at its scale), and the real lights as light() takes them (its wrap, gain and form), as
		// their ceiling counts them.
		float sun_scale = shadow_strength > 0.0 ? base_scale : 1.0;
		vec3 base = diffuse_albedo * body_light(n, view_up, rim_key, 1.0) * sun_scale + lamp_spec * sun_scale / PI
			+ EMISSION;
		base_peak = max(base.r, max(base.g, base.b));
		real_total = real_sum * real_gain * paint_real_scale * real_estimate * form_of(n, rim_key);
	}
	if (shadow_strength <= 0.0) {
		// No sun, so no pass of its own: the same light, encoded, laid on the picture.
		vec3 key_to = normalize((VIEW_MATRIX * vec4(KEY_TO, 0.0)).xyz);
		EMISSION += to_srgb(albedo * (1.0 - orm.b) * body_light(n, view_up, key_to, 1.0) + lamp_spec / PI);
	}
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		if (shadow_strength > 0.0) {
			// The sun's pass (the scene's sun is the one directional light on this layer: XxiUnits.dress_fill()
			// takes the fill off it; a second directional light here would add the body's light twice): the body's
			// whole light but the real lamps', the sun's shadow on the sky only. Sprint 39b: LIGHT_COLOR as it is,
			// not over PI (over PI this pass carried a third of what its numbers say: the sky, the key and the
			// lamps changed a body's mean luma at the game camera by 6 of 72; and a probe material lit by this
			// pass alone, DIFFUSE_LIGHT = LIGHT_COLOR on ALBEDO 0.1, showed about a quarter of the 89 that
			// LIGHT_COLOR = 1 gives; qa/sprint39/NOTES.md 39b, diag_lc.gdshader). Measured, not derived: the
			// no-sun EMISSION above uses the same scale (diffuse x1, highlights over PI) on that measurement. The
			// real lights below keep scene.gdshaderinc's "/ PI".
			vec3 view_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
			vec3 energy = LIGHT_COLOR;
			vec3 key_to = normalize((VIEW_MATRIX * vec4(KEY_TO, 0.0)).xyz);
			vec3 diffuse = body_light(NORMAL, view_up, key_to, ATTENUATION) * energy;
			// The highlights and sheens keep the scale they were set at (sprint 39: over PI).
			vec3 specular = lamp_spec * energy / PI;
			if (paint_on > 0.5) {
				// Sprint 49c (a): this pass's output (its brightest channel) under the same soft ceiling as the
				// real lights, one factor on all three channels (a pale or bright red shell keeps its hue).
				vec3 out_sun = diffuse_albedo * diffuse + specular;
				float peak = max(out_sun.r, max(out_sun.g, out_sun.b));
				if (peak > real_knee) {
					float keep = real_shoulder(peak) / peak;
					diffuse *= keep;
					specular *= keep;
				}
			}
			DIFFUSE_LIGHT += diffuse + vec3(xxi_tone_fill <= 0.04045 ? xxi_tone_fill / 12.92
				: pow((xxi_tone_fill + 0.055) / 1.055, 2.4)) * TONE_FILL_SHARE;
			SPECULAR_LIGHT += specular;
		}
		// While no sun is up the fragment has laid the same light into EMISSION (as scene.gdshaderinc's light()
		// adds nothing then): a directional light reaching this layer must not add it a second time.
	} else {
		// XxiLighting's real lights (the shadowed lamps, the beacon, weapon fire): the table lamps' wrap, and the
		// form (sprint 39b: near the ground the camera looks at, these carry most of a body's light). On purpose a
		// light on the side turned from the key is held at the form's share too, weapon fire included: the body
		// keeps one consistent lit side. A 1997 body takes neither the key nor the form.
		float facing = clamp((dot(NORMAL, LIGHT) + WRAP) / (1.0 + WRAP), 0.0, 1.0);
		vec3 key_to = normalize((VIEW_MATRIX * vec4(KEY_TO, 0.0)).xyz);
		if (paint_on > 0.5) {
			// Sprint 49c (a): the real lights' summed output (its brightest channel) eases under real_ceiling on top
			// of the sun pass's base_peak, one factor on all three channels, so a bright red plate keeps its hue
			// instead of clipping to a flat red at R = 255. The sum is the fragment's estimate (real_total), or this
			// light alone where that is less (the beacon and weapon fire are not in the table).
			vec3 add = LIGHT_COLOR / PI * ATTENUATION * facing * real_gain * paint_real_scale * form_of(NORMAL, key_to);
			vec3 out_c = diffuse_albedo * add;
			vec3 out_all = diffuse_albedo * real_total;
			float c = max(out_c.r, max(out_c.g, out_c.b));
			float total = max(max(out_all.r, max(out_all.g, out_all.b)), c * real_overlap);
			if (total > 1e-5) {
				add *= max(real_shoulder(base_peak + total) - real_shoulder(base_peak), 0.0) / total;
			}
			DIFFUSE_LIGHT += add;
		} else {
			DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * facing * real_gain * form_of(NORMAL, key_to);
		}
	}
}
