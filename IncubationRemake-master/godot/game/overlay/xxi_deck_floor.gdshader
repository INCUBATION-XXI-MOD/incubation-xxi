shader_type spatial;
// ringfix_1219: the twin of `xxi_deck.gdshader` for the signs that lie on the floor (mode 0 cell, mode 1 yaw): own-cell
// ring, deployment reticle, pointer frame, hit bands, warp and the movement-point digit. Identical maths and, like the
// original, NO depth test: a marked cell and its digit stay visible behind walls, crates and doors (the deck contract).
// The one difference: a pixel the decal would be painted on, where a soldier's body stands in front of it, is dropped.
// "Soldier" = the nearest opaque surface at that pixel (the depth texture, rebuilt to a world point) lies within
// `unit_radius_m` of the decal's own cell centre and between 0.25 m and `unit_top_m` above the floor point: a body
// standing in the marked cell. Walls and crates stand on the cell borders or fill the cell (not a body): untouched.
// `compat_depth` = 1 on the Compatibility renderer (gl_compatibility, this project's), whose depth texture is 0..1 where
// the other renderers' is already NDC. Tag signs (mode 2, camera-facing icons above a head) keep the original shader.
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// The Ee'Ther cloak is transparent, so it is not in the depth texture below: it marks stencil 128 instead
// (charisma/ee_cloak.gdshader). No cloak on screen means stencil 0, which passes.
stencil_mode read, compare_not_equal, 128;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float unit_mask = 1.0;
uniform float unit_radius_m = 0.8;
uniform float unit_top_m = 2.6;
uniform float compat_depth = 0.0;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int mode = 0;
uniform float gain = 1.0;
uniform float dy_m = 0.0;
uniform float half_h = 0.5;
uniform float edge_m = 0.0;
uniform float persp_k = 0.0;
uniform float scale_min = 0.5;
uniform float scale_max = 2.0;
uniform float far_fade = 1.0;
uniform float join_on = 0.0;
uniform vec2 join_m = vec2(0.0);
uniform float pulse_amp = 0.0;
uniform float pulse_s = 2.5;
uniform float alpha_mul = 1.0;
// How far the flat sign floats above the floor point (metres); 0: with no depth test nothing z-fights.
uniform float lift_m = 0.0;
varying float side_m;

void vertex() {
	side_m = 1000.0;
	if (mode == 0 && far_fade < 1.0) {
		vec2 b0 = vec2(INV_VIEW_MATRIX[2].x, INV_VIEW_MATRIX[2].z);
		if (length(b0) > 0.001) {
			side_m = dot(VERTEX.xz, normalize(b0));
		}
	}
	if (mode == 1) {
		vec3 right = vec3(1.0, 0.0, 0.0);
		vec3 back = vec3(0.0, 0.0, 1.0);
		vec3 r = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
		vec3 b = vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z);
		if (length(r) > 0.001 && length(b) > 0.001) {
			right = normalize(r);
			back = normalize(b);
		}
		float shift = dy_m + edge_m * (abs(back.x) + abs(back.z));
		float sc = 1.0;
		vec3 cam = INV_VIEW_MATRIX[3].xyz;
		vec3 fwd = -INV_VIEW_MATRIX[2].xyz;
		float cam_h = cam.y - MODEL_MATRIX[3].y;
		if (persp_k > 0.0 && PROJECTION_MATRIX[3][3] < 0.5 && fwd.y < -0.05 && cam_h > 0.0) {
			float focus = cam_h / -fwd.y;
			float depth = max(-MODELVIEW_MATRIX[3].z, 0.001);
			sc = clamp(pow(depth / focus, persp_k), scale_min, scale_max);
		}
		if (join_on > 0.5 && edge_m > 0.0) {
			vec2 corner = vec2(back.x >= 0.0 ? 1.0 : -1.0, back.z >= 0.0 ? 1.0 : -1.0) * edge_m;
			vec2 q = (VERTEX.xz - join_m) * sc;
			VERTEX = right * (q.x + dot(corner, right.xz)) + back * (q.y + dot(corner, back.xz));
		} else {
			VERTEX = right * (VERTEX.x * sc) + back * (VERTEX.z * sc + shift);
		}
	} else if (mode == 2) {
		vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);
		vec3 up = normalize(INV_VIEW_MATRIX[1].xyz);
		VERTEX = right * VERTEX.x + up * (dy_m + half_h - VERTEX.z);
	}
	if (mode != 2) {
		VERTEX.y += lift_m;
	}
}

void fragment() {
	if (unit_mask > 0.5) {
		float depth = texture(depth_tex, SCREEN_UV).x;
		float z = mix(depth, depth * 2.0 - 1.0, compat_depth);
		vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
		v.xyz /= v.w;
		// something nearer than this decal pixel (a little tolerance for the sign's own plane)
		if (-v.z < -VERTEX.z - 0.05) {
			vec3 body = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
			vec3 pivot = MODEL_MATRIX[3].xyz;
			float rise = body.y - pivot.y;
			if (distance(body.xz, pivot.xz) < unit_radius_m && rise > 0.25 && rise < unit_top_m) {
				discard;
			}
		}
	}
	vec4 c = texture(tex, UV);
	ALBEDO = c.rgb * gain;
	ALPHA = c.a * mix(far_fade, 1.0, smoothstep(-0.5, 0.5, side_m));
	if (pulse_amp > 0.0) {
		float s = sin(TIME * 6.2831853 / pulse_s);
		float core = smoothstep(0.55, 0.95, max(c.r, max(c.g, c.b)));
		float halo = 1.0 - smoothstep(0.30, 0.70, c.a);
		ALBEDO = c.rgb * gain * (1.0 + pulse_amp * s * (0.35 + 0.65 * core));
		ALPHA = clamp(ALPHA * (1.0 + 1.5 * pulse_amp * s * halo), 0.0, 1.0);
	}
	ALPHA *= alpha_mul;
}
