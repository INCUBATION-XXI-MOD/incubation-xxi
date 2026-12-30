shader_type spatial;

// A replaced body's parts ([HdModels]): albedo, ORM and normal maps under the
// lights the game gives a body, plus a fixed ambient term.
//
// The environment's own ambient is its background colour (main.gd's
// `Environment`), which nobody tuned for a lit figure and which is not this
// shader's to change, so it is switched off and [member ambient] stands in:
// a constant fill, calibrated with [constant HdModels.FILL_ENERGY] against the
// 1997 marine's lightness at the default camera (HdModels' header).
render_mode ambient_light_disabled;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
// glTF's order: R occlusion, G roughness, B metal.
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D emission_map : source_color, hint_default_black, filter_linear_mipmap_anisotropic;
// Linear; HdModels sets it from its calibrated constant.
uniform vec3 ambient = vec3(0.0);

void fragment() {
	vec3 albedo = texture(albedo_map, UV).rgb;
	float card_alpha = texture(albedo_map, UV).a;
	if (card_alpha < 0.5) {
		discard;
	}
	SPECULAR = card_alpha < 0.999 ? 0.12 : 0.5;
	vec3 orm = texture(orm_map, UV).rgb;
	ALBEDO = albedo;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	// Occlusion darkens only the ambient term, as it would the environment's.
	EMISSION = texture(emission_map, UV).rgb + albedo * ambient * orm.r;
}
