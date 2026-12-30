shader_type spatial;

// A modelled lamp fixture's body under `--xxi-light` ([XxiFixtures], sprint 29):
// the glTF's own baked maps (base colour; R occlusion, G roughness, B metal;
// normal), lit for the hall instead of by the renderer's ambient, which is the
// near-black background colour here:
// * a hemisphere ambient, cool from above and dark from below, through the baked
//   occlusion, so the dark steel keeps its form and wear at the game camera and
//   close up;
// * a share of its lamp's colour everywhere (it stands in that lamp's pool);
// * the spill of its own lens: warm light from the lens centre on the faces
//   turned to it (the bezel's inner edge, the cage, the hood's underside, the
//   backplate round the glass), fading to nothing `spill_reach` metres off --
//   the fixture lit by its own lamp, as in the reference pictures. The lamp's
//   real light stands a hand's breadth in front of the glass, where its
//   inverse-square fall-off would blow the body out; XxiFixtures keeps the body
//   on a layer XxiLighting's own lights leave out.
// Both are written as emission (the XXI look adds it as written, sprint 26), so
// what the renderer's remaining lights add (the level's sun, weapon fire) comes
// on top. Look-development values, set by eye on _C_141 close up and at the game
// camera (a sweep of three levels, qa/sprint29/NOTES.md).
render_mode ambient_light_disabled;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec3 sky = vec3(0.55, 0.58, 0.64);
uniform vec3 ground = vec3(0.15, 0.15, 0.15);
uniform vec3 spill_at = vec3(0.0);
uniform vec3 spill_colour = vec3(1.0, 0.64, 0.33);
uniform float spill_gain = 3.0;
// The fixture stands in its own lamp's pool: a share of the lamp's colour on
// every face, through the baked occlusion.
uniform float pool_gain = 0.45;
uniform float spill_reach = 0.5;
// How far a face may turn away from the lens and still take some of its spill
// (a wrapped facing term), and how much of a bare-metal texel's colour the
// diffuse terms keep (the rest is its reflection, which this hall has little of).
const float SPILL_WRAP = 0.3;
const float METAL_DIFFUSE = 0.35;
// Sprint 30, the hall's look (the critic: the fixtures read crisper and cleaner
// than the hall's soft 1997 surfaces, a newer CG layer on an old wall): the maps
// are read SOFTEN mip levels blurrier than the footprint asks, the normal map at
// NORMAL_DEPTH of its relief, the colour pulled FLATTEN of the way to its own
// grey, and the faces turned up take DUST of the hall's grey dust.
const float SOFTEN = 1.0;
const float NORMAL_DEPTH = 0.6;
const float FLATTEN = 0.18;
const float DUST = 0.35;
const float BEZEL = 0.7;
const float BEZEL_REACH = 0.16;
const vec3 DUST_COLOUR = vec3(0.30, 0.29, 0.27);

void fragment() {
	vec3 albedo = texture(albedo_map, UV, SOFTEN).rgb;
	vec3 orm = texture(orm_map, UV, SOFTEN).rgb;
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	albedo = mix(albedo, vec3(dot(albedo, vec3(0.2126, 0.7152, 0.0722))), FLATTEN);
	albedo = mix(albedo, DUST_COLOUR, DUST * smoothstep(0.35, 0.85, normal.y));
	ALBEDO = albedo;
	METALLIC = orm.b;
	ROUGHNESS = orm.g;
	NORMAL_MAP = texture(normal_map, UV, SOFTEN).rgb;
	NORMAL_MAP_DEPTH = NORMAL_DEPTH;
	vec3 to = spill_at - world;
	float dist = max(length(to), 1e-3);
	float near = clamp(1.0 - dist / spill_reach, 0.0, 1.0);
	float facing = clamp((dot(normal, to / dist) + SPILL_WRAP) / (1.0 + SPILL_WRAP), 0.0, 1.0);
	// Sprint 31: the bezel's inner wall round the glass stands square to the
	// lens and took none of its light -- the black crescent beside the pillar
	// lamp's dome; within BEZEL_REACH of the lens centre every face takes a
	// share BEZEL of it (the glow bouncing round the rim).
	facing = max(facing, BEZEL * (1.0 - smoothstep(BEZEL_REACH * 0.6, BEZEL_REACH, dist)));
	vec3 hemisphere = mix(ground, sky, normal.y * 0.5 + 0.5);
	vec3 diffuse = albedo * mix(1.0, METAL_DIFFUSE, orm.b);
	EMISSION = diffuse * (hemisphere * orm.r
		+ spill_colour * (pool_gain * orm.r + spill_gain * near * near * facing));
}
