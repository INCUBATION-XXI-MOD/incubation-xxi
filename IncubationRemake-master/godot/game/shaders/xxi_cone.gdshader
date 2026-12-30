// A practical lamp's light in the air for the XXI lighting (XxiLighting;
// Sprint 17): an open cone hung under the lamp's housing, additive, brightest
// at the lamp and gone by its foot, faded at its silhouette and where it
// meets the wall or floor -- the dust in the lamp's own beam, tied to it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled,
	shadows_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 colour = vec3(1.0, 0.64, 0.33);
// XxiLighting drives it with the lamp's level.
uniform float strength = 1.0;
// Look-development tuning (Sprint 17, by eye on _C_141 at the game camera):
// the beam's density at the lamp.
const float DENSITY = 0.12;
// The cone's height, metres (its mesh is centred on the origin).
uniform float height = 3.0;

varying float down;

void vertex() {
	down = clamp(0.5 - VERTEX.y / height, 0.0, 1.0);
}

void fragment() {
	// 0 at the cone's top (the lamp), 1 at its foot.
	float along = 1.0 - smoothstep(0.0, 1.0, down);
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.5);
	float scene = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, scene) * 2.0 - 1.0, 1.0);
	float soft = clamp(((-behind.z / behind.w) - (-VERTEX.z)) / 0.8, 0.0, 1.0);
	ALBEDO = colour * strength * DENSITY * along * along * edge * soft;
}
