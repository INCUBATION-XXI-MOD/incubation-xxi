shader_type spatial;

// Ee'Ther cloak: a phase field. Pixels show the scene behind the body, bent through its plates and through ripples that
// run up it, smoked a little cooler; a continuous cold Fresnel edge and faint travelling bands say "a hidden creature
// is here"; the eyes stay. Alpha 1 + depth write: nearest surface wins, no overlap sorting. No outline hull.
// No fog of its own: the screen sample behind the body is fogged already.
render_mode blend_mix, depth_draw_always, cull_back, ambient_light_disabled, specular_schlick_ggx, fog_disabled;
// Marks the body for ee_cloak_rim.gdshader, whose line stays outside it.
stencil_mode write, compare_always, 128;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D emission_map : source_color, hint_default_black, filter_linear_mipmap_anisotropic;
uniform float bend = 0.34;        // metres the scene behind shifts on a grazing face: floor joints visibly break
uniform float relief = 0.20;      // share of the normal map: more turns the floor and the glints into speckle
uniform float absorb = 0.05;      // how much the dark plates darken the seen-through scene
uniform float sheen = 0.24;       // cold light on grazing faces: head and limbs stand out from the torso
uniform float sky = 0.045;        // cold light from above: back and head read apart from belly and limbs
uniform float lift = 1.10;        // the seen-through scene a touch brighter: a darker body read as a stain
uniform float eye_gain = 2.2;     // the emission dots (eyes), turned cold
uniform vec3 tint = vec3(0.82, 0.94, 0.96);
uniform vec3 cold = vec3(0.55, 0.80, 0.92);
uniform float ripple = 0.055;     // metres of the waves that run up the body
uniform float smoke = 0.30;       // how much the seen-through scene is held down and cooled
uniform float rim = 0.42;         // the Fresnel edge
uniform float band = 0.11;        // the travelling bands

vec3 perturb(vec3 n, vec3 p, vec2 uv, vec3 t) {
	vec3 dp1 = dFdx(p);
	vec3 dp2 = dFdy(p);
	vec2 du1 = dFdx(uv);
	vec2 du2 = dFdy(uv);
	vec3 dp2perp = cross(dp2, n);
	vec3 dp1perp = cross(n, dp1);
	vec3 T = dp2perp * du1.x + dp1perp * du2.x;
	vec3 B = dp2perp * du1.y + dp1perp * du2.y;
	float invmax = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-12));
	return normalize(T * invmax * t.x + B * invmax * t.y + n * t.z);
}

void fragment() {
	vec3 albedo = texture(albedo_map, UV).rgb;
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 nm = texture(normal_map, UV).rgb * 2.0 - 1.0;
	nm = normalize(vec3(nm.xy * relief, max(nm.z, 0.1)));
	vec3 n = perturb(normalize(NORMAL), VERTEX, UV, nm);
	float edge = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	float depth = max(-VERTEX.z, 0.5);
	// The bend is a length in the world, so it keeps its size against the body at every zoom.
	vec2 off = n.xy * (bend * (0.35 + edge)) * 0.5 * vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) / depth;
	vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = at.y * 17.0 + sin(at.x * 5.0 + at.z * 4.0) * 2.0 - TIME * 3.1;
	off.x += sin(phase) * ripple * 0.5 * PROJECTION_MATRIX[0][0] / depth;
	vec2 disp = off * 0.12;
	vec3 seen;
	seen.r = textureLod(screen_tex, SCREEN_UV + off + disp, 0.0).r;
	seen.g = textureLod(screen_tex, SCREEN_UV + off, 0.0).g;
	seen.b = textureLod(screen_tex, SCREEN_UV + off - disp, 0.0).b;
	float lum = dot(albedo, vec3(0.299, 0.587, 0.114));
	float thick = 1.0 - smoothstep(0.0, 0.12, lum);
	vec3 through = seen * mix(vec3(1.0), tint * (1.0 - absorb), clamp(0.35 + 0.65 * thick, 0.0, 1.0));
	float up = dot(n, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	vec3 form = cold * (sheen * edge * edge * edge + sky * smoothstep(0.0, 1.0, up));
	through *= mix(vec3(1.0), vec3(0.62, 0.86, 1.0), smoke);
	form += cold * rim * (0.55 * pow(edge, 2.0) + 0.9 * pow(edge, 6.0));
	form += cold * band * pow(0.5 + 0.5 * sin(at.y * 8.0 - TIME * 2.3), 10.0) * (0.35 + edge);
	vec3 lit = texture(emission_map, UV).rgb;
	vec3 eyes = vec3(0.75, 0.95, 1.0) * max(lit.r, max(lit.g, lit.b)) * eye_gain;
	NORMAL = n;
	ALBEDO = vec3(0.0);
	METALLIC = 0.0;
	SPECULAR = 0.3;
	ROUGHNESS = mix(0.30, 0.50, orm.g);
	EMISSION = through * lift + form + eyes;
	ALPHA = 1.0;
}
