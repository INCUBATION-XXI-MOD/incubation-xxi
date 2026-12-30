shader_type spatial;
// Sprint 140, `--xxi-deck` (XxiDeck): one sign of the battle interface's floor marks. Like the 1997 marks it is drawn with no
// depth test, so a marked cell is never hidden by what stands in front of it. The decal's node has a pure translation (the
// cell's floor point), so the vertex shader may lay the quad in world axes:
//   mode 0 (cell): flat on the deck, aligned to the cell (the plane mesh as it is);
//   mode 1 (yaw):  flat on the deck, turned about the vertical so the top of the picture points away from the camera;
//                  dy_m moves it along the floor towards the camera;
//   mode 2 (tag):  faces the camera, perspective-scaled, its bottom edge dy_m above the floor point.
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int mode = 0;
uniform float gain = 1.0;
uniform float dy_m = 0.0;
uniform float half_h = 0.5;
// Round 5 (yaw mode only). edge_m > 0: dy_m counts from the near edge of a cell frame of half-side edge_m (the sign belongs to that frame).
// persp_k > 0: the sign's size on the screen goes as distance^(persp_k - 1) (k = 0 is the plain painted-on-the-deck size), the quad's scale is
// clamped to [scale_min, scale_max]; the reference distance is the camera's distance to the floor point at the screen centre.
uniform float edge_m = 0.0;
uniform float persp_k = 0.0;
uniform float scale_min = 0.5;
uniform float scale_max = 2.0;
// Round 5 (cell mode only). far_fade < 1: the far side of the cell (away from the camera) is drawn that much fainter (alpha factor), so the far
// corners of the pointer's frame do not cut through the unit standing behind them on the screen; 1 = no fade.
uniform float far_fade = 1.0;
// Round 7 (yaw mode, with edge_m > 0). join_on > 0.5: the picture point join_m (mesh metres, x right, z towards the camera) is put on the NEAR CORNER of the cell
// frame (the corner of the half-side edge_m square with the largest extent along the camera's floor-down axis), the picture scaled about that point; dy_m is ignored.
uniform float join_on = 0.0;
uniform vec2 join_m = vec2(0.0);
// Sprint 149: pulse_amp > 0 = a slow pulse of the sign's bright core (and its soft halo's alpha), period pulse_s seconds.
// Presentation only: TIME is the renderer's clock; nothing in the game reads it. 0 (every other sign) = the plain picture.
uniform float pulse_amp = 0.0;
uniform float pulse_s = 2.5;
// Sprint 149: the picture's alpha scale (the leader sign while its unit is selected); 1 (every other sign) = the plain picture.
uniform float alpha_mul = 1.0;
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
		// A camera looking straight down has no horizontal axis: keep the plane in world axes then.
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
		// Perspective camera looking down at the floor; an orthographic or level camera keeps the plain size.
		float cam_h = cam.y - MODEL_MATRIX[3].y;   // height above this cell's floor point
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
}

void fragment() {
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
