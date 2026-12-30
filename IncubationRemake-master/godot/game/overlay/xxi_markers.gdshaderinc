// Sprint 77, `--xxi-markers` (XxiMarkers): a unit's marker as light on the floor it stands on. The body of
// `xxi_markers.gdshader` (the acting soldier and the comrades) and `xxi_markers_target.gdshader` (the creature
// under an aim, with XXI_GHOST); each of them states its own render_mode before including this.
//
// The quad lies flat a few centimetres over the unit's cell. It does not paint a picture on the quad: each pixel
// reads the scene's own depth, finds the surface the frame shows there (in world space) and lights *that* -- the
// light is a function of the surface point's distance from the unit on the floor plane, faded out where the surface
// is not at the floor's height (the void past a crate's edge, a wall above its foot, a leg above the boot). The lit
// colour is the frame's own floor colour multiplied up by the light plus a small emission, so the floor's grain,
// grime and shadows stay visible through it, and what is drawn is only the difference (blend_add): the quad never
// erases anything drawn under it.
//
// Presentation only: it reads the frame, never the world.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

// The light's colour (linear) and the two ways it acts: `gain` multiplies the floor (light on a surface), `emit`
// adds a little on its own so a near-black floor still shows the marker.
uniform vec3 tint = vec3(1.0, 0.85, 0.62);
uniform float gain = 2.0;
uniform float emit = 0.05;
// The shape, in metres on the floor plane: a filled disc out to `disc_radius` (strength `fill`), a ring at
// `ring_radius` of half-width `ring_width` (strength `ring`) broken by `bridges` gaps of `bridge_width` radians,
// a soft spill beyond (`halo`, falling off over `halo_reach`). `ticks` > 0 adds four short ticks inside the ring.
uniform float fill = 1.0;
uniform float disc_radius = 0.55;
uniform float ring = 1.0;
uniform float ring_radius = 0.72;
uniform float ring_width = 0.045;
uniform float bridges = 4.0;
uniform float bridge_width = 0.16;
uniform float halo = 0.35;
uniform float halo_reach = 0.45;
uniform float ticks = 0.0;
// Sprint 79 (the creature's ring): a glow hugging the ring (`ring_glow`, half-width `ring_glow_width`), and a
// second, outer ring `ring2_offset` metres out, of `ring2_segments` arcs with gaps of `ring2_gap` radians. Both 0
// (off) unless a look sets them; the widths stay non-zero so an unused term is an exact 0.
uniform float ring_glow = 0.0;
uniform float ring_glow_width = 0.2;
uniform float ring2 = 0.0;
uniform float ring2_offset = 0.2;
uniform float ring2_width = 0.03;
uniform float ring2_segments = 6.0;
uniform float ring2_gap = 0.35;
// How far from the floor's height a surface still takes the light (full to `height_full`, none past `height_none`).
uniform float height_full = 0.10;
uniform float height_none = 0.32;
// Sprint 78: the light keeps the floor's grain on a lit floor too. The multiplying part is eased on a bright floor
// (`gain / (1 + bright_ease x floor luminance)`) and the lit colour rolls off above `knee` towards `ceiling` (linear),
// so a warm lit floor never clips to white.
uniform float bright_ease = 6.0;
uniform float knee = 0.30;
uniform float ceiling = 0.78;
// Sprint 78: a cut in the light round a screen point (the 1997 hit band and pointer frame are drawn there, over
// everything): `gap_centre` is a world point, `gap_half` the cut's half size in units of the viewport's height (the
// 1997 marks are a fixed size on screen), `gap_shift` its centre's offset from the point in the same units, along SCREEN_UV (0 today).
uniform float gap_on = 0.0;
uniform vec3 gap_centre = vec3(0.0);
uniform vec2 gap_half = vec2(0.024, 0.024);
uniform vec2 gap_shift = vec2(0.0, 0.0);
uniform float gap_soft = 0.006;
// Sprint 79: the light ends softly where the surface it lies on ends. Where `soft_edge` > 0, sixteen taps round
// the pixel (out to `soft_reach` of the viewport's height) look at what the frame shows there: a surface well below
// this floor (the edge of a raised top: the floor beyond, the top's own side) or a raised block standing in front
// (a crate or wall cell of `raised_mask`: bit (ix + 2) + 5 (iz + 2) for the cell ix, iz fields from the quad's own
// along Godot's x and z) dims the light towards that edge, so it fades out before the edge instead of being chopped
// by it. A body standing on the floor is never on a raised cell, so it casts no such fade.
uniform float soft_edge = 0.0;
uniform float soft_reach = 0.016;
uniform int raised_mask = 0;
uniform float field = 2.0;
// Where the light ends, in metres from the unit (XxiMarkers sets half the quad's side).
uniform float edge_radius = 1.3;
// The marker's slow breath (1.0 = steady), set by XxiMarkers.
uniform float breath = 1.0;
// How far the quad floats over the floor (XxiMarkers.LIFT): the floor's height is the quad's own less this.
uniform float lift = 0.03;
#ifdef XXI_GHOST
// Sprint 79 (the creature's ring, drawn without the depth test): where something stands in front of the quad (by
// more than `ghost_margin` metres) the ring is not light on a floor any more but a thin dashed line of its colour,
// `ghost` strong, `ghost_width` wide, in `ghost_dashes` dashes -- the ring read through a crate or the creature's
// own body, as "behind". Elsewhere the quad acts exactly as the depth-tested one.
uniform float ghost = 0.0;
uniform float ghost_width = 0.035;
uniform float ghost_dashes = 22.0;
uniform float ghost_margin = 0.06;
#endif
#ifdef XXI_GHOST_ONLY
// Sprint 89 (`xxi_markers_hidden.gdshader`, the acting soldier's dashed line): the dashed ring alone, at `ring_radius`
// + `ghost_offset`, drawn where a cell of `raised_mask` stands in front of the quad -- the frame's point there, moved
// `ghost_probe` metres towards the unit so a crate's near side counts as its own cell -- or everywhere when
// `ghost_all` is set (the unit stands on a raised top). Nothing else: the depth-tested disc draws the light.
uniform float ghost_all = 0.0;
uniform float ghost_offset = 0.0;
uniform float ghost_probe = 0.15;
// Sprint 95 (qa/sprint89/critique.md: the dashes read as UI, not light): with `ghost_soft` 1 each dash is a soft
// pulse along the ring (a gaussian of `ghost_dash_sigma` of a dash period about its centre) and carries a wide faint
// glow (`ghost_glow` strong, `ghost_glow_spread` line widths), the disc's falloff; 0 draws sprint 89's crisp dashes.
uniform float ghost_soft = 0.0;
uniform float ghost_dash_sigma = 0.14;
uniform float ghost_glow = 0.0;
uniform float ghost_glow_spread = 3.0;
#endif

varying vec3 v_centre;

const float TAU_ = 6.28318530718;

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 roll_off(vec3 x) {
	vec3 over = max(x - vec3(knee), vec3(0.0));
	float room = max(ceiling - knee, 1e-3);
	return min(x, vec3(knee)) + room * (1.0 - exp(-over / room));
}

vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}

// The point the frame shows at `uv`, in view space.
vec3 view_at(vec2 uv, mat4 inv_projection, sampler2D depth_tex) {
	float depth = textureLod(depth_tex, uv, 0.0).r;
	vec4 at = inv_projection * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
	return at.xyz / at.w;
}

// The ring at `d` metres from the centre and angle `a`, with its bridges.
float ring_at(float d, float a) {
	float r = exp(-pow((d - ring_radius) / ring_width, 2.0));
	float seg = TAU_ / max(bridges, 1.0);
	float off = abs(mod(a + seg * 0.5, seg) - seg * 0.5);
	float gap = bridges > 0.5 ? smoothstep(bridge_width * 0.5, bridge_width * 0.5 + 0.06, off) : 1.0;
	return ring * r * gap;
}

void vertex() {
	v_centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
#ifdef XXI_GHOST_ONLY
	// The ring's dashes on the quad's own plane first (most of the quad is discarded here, before any depth read).
	vec3 own = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 o2 = own.xz - v_centre.xz;
	float lx = (length(o2) - ring_radius - ghost_offset) / ghost_width;
	float phase = abs(fract(atan(o2.y, o2.x) * ghost_dashes / TAU_) - 0.5);
	float dash = smoothstep(0.16, 0.26, phase);
	float g_light = ghost * exp(-lx * lx) * dash * breath;
	if (ghost_soft > 0.0) {
		float along = (0.5 - phase) / max(ghost_dash_sigma, 1e-3);
		float pulse = exp(-along * along);
		float gx = lx / max(ghost_glow_spread, 1e-3);
		float soft = ghost * (exp(-lx * lx) * pulse + ghost_glow * exp(-gx * gx) * sqrt(pulse)) * breath;
		g_light = mix(g_light, soft, ghost_soft);
	}
	if (g_light < 0.002) {
		discard;
	}
	bool through = ghost_all > 0.5;
	if (!through) {
		vec3 view_p = view_at(SCREEN_UV, INV_PROJECTION_MATRIX, depth_texture);
		if (length(view_p) < length(VERTEX) - ghost_margin) {
			vec2 p2 = (INV_VIEW_MATRIX * vec4(view_p, 1.0)).xz;
			vec2 to_unit = v_centre.xz - p2;
			vec2 q = p2 + (length(to_unit) > 1e-4 ? normalize(to_unit) * ghost_probe : vec2(0.0));
			ivec2 cell = ivec2(floor((q - v_centre.xz) / field + 0.5)) + ivec2(2);
			if (cell.x >= 0 && cell.y >= 0 && cell.x < 5 && cell.y < 5) {
				through = ((raised_mask >> (cell.x + 5 * cell.y)) & 1) != 0;
			}
		}
	}
	if (!through) {
		discard;
	}
	ALBEDO = to_srgb(tint * 0.6) * g_light;
	ALPHA = 1.0;
#else
	// The surface the frame shows under this pixel, in world space.
	vec3 view_p = view_at(SCREEN_UV, INV_PROJECTION_MATRIX, depth_texture);
	vec3 p = (INV_VIEW_MATRIX * vec4(view_p, 1.0)).xyz;
	float floor_y = v_centre.y - lift;
	float above = abs(p.y - floor_y);
	// Sprint 78: only surfaces that face up take the light (the surface's normal from the reconstructed points of
	// the neighbouring pixels): a crate's side under a lit top, a wall's foot and a leg stay as they are.
	vec3 c = cross(dFdx(p), dFdy(p));
	float c_len = length(c);
	float facing_up = c_len > 1e-10 ? smoothstep(0.55, 0.85, abs(c.y) / c_len) : 1.0;
	float on_floor = (1.0 - smoothstep(height_full, height_none, above)) * facing_up;
	vec2 d2 = p.xz - v_centre.xz;
	float d = length(d2);
	// Disc: flat in the middle, a soft lamp edge.
	float f = fill * (1.0 - smoothstep(disc_radius * 0.55, disc_radius, d));
	// Ring, with its bridges.
	float a = atan(d2.y, d2.x);
	float rr = ring_at(d, a);
	// Four ticks just inside the ring, pointing in, on the bridges' half-way angles.
	float tk = 0.0;
	if (ticks > 0.0) {
		float toff = abs(mod(a, TAU_ / 4.0) - TAU_ / 8.0);
		float along = smoothstep(ring_radius - 0.20, ring_radius - 0.12, d) * (1.0 - smoothstep(ring_radius - 0.05, ring_radius - 0.02, d));
		tk = ticks * along * (1.0 - smoothstep(0.035, 0.07, toff * d));
	}
	// Spill: soft light beyond the ring.
	float hl = halo * exp(-pow(max(d - disc_radius * 0.6, 0.0) / halo_reach, 2.0));
	// Sprint 79: the glow hugging the ring and the outer arcs (exact zeros when off).
	float extra = 0.0;
	if (ring_glow > 0.0 || ring2 > 0.0) {
		float gx = (d - ring_radius) / ring_glow_width;
		extra += ring_glow * exp(-gx * gx);
		float seg2 = TAU_ / max(ring2_segments, 1.0);
		float off2 = abs(mod(a, seg2) - seg2 * 0.5);
		float rx = (d - ring_radius - ring2_offset) / ring2_width;
		extra += ring2 * exp(-rx * rx)
			* smoothstep(ring2_gap * 0.5, ring2_gap * 0.5 + 0.05, off2);
	}
	// Never past the quad's inscribed circle, so a wide spill has no square edge.
	float edge = 1.0 - smoothstep(edge_radius * 0.8, edge_radius, d);
	// The cut round the 1997 marks (screen space, in units of the viewport's height).
	float cut = 1.0;
	if (gap_on > 0.5) {
		vec4 clip = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(gap_centre, 1.0));
		vec2 at_uv = clip.xy / clip.w * 0.5 + 0.5;
		vec2 dv = (SCREEN_UV - at_uv) * VIEWPORT_SIZE / VIEWPORT_SIZE.y - gap_shift;
		vec2 q = abs(dv) / gap_half;
		float box = max(q.x, q.y);
		cut = smoothstep(1.0, 1.0 + gap_soft / min(gap_half.x, gap_half.y), box);
	}
	float light = (f + rr + tk + hl) * on_floor * breath * edge * cut;
	if (ring_glow > 0.0 || ring2 > 0.0) {
		light += extra * on_floor * breath * edge * cut;
	}
	// Sprint 79: dim towards the end of the surface (see `soft_edge`).
	if (soft_edge > 0.5 && light >= 0.002) {
		float hits = 0.0;
		float total = 0.0;
		vec2 aspect = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
		for (int band = 1; band <= 2; band++) {
			float reach = soft_reach * 0.5 * float(band);
			float weight = 3.0 - float(band);
			for (int k = 0; k < 8; k++) {
				float ang = (float(k) + 0.5 * float(band - 1)) * TAU_ / 8.0;
				vec2 uv = SCREEN_UV + vec2(cos(ang), sin(ang)) * reach * aspect;
				vec3 q = (INV_VIEW_MATRIX * vec4(view_at(uv, INV_PROJECTION_MATRIX, depth_texture), 1.0)).xyz;
				bool hit = q.y < floor_y - height_none;
				if (!hit && q.y > floor_y + height_none) {
					ivec2 cell = ivec2(floor((q.xz - v_centre.xz) / field + 0.5)) + ivec2(2);
					if (cell.x >= 0 && cell.y >= 0 && cell.x < 5 && cell.y < 5) {
						hit = ((raised_mask >> (cell.x + 5 * cell.y)) & 1) != 0;
					}
				}
				hits += hit ? weight : 0.0;
				total += weight;
			}
		}
		light *= 1.0 - smoothstep(0.0, 0.5, hits / total);
	}
	vec3 floor_srgb = texture(screen_texture, SCREEN_UV).rgb;
#ifdef XXI_GHOST
	// Something in front of the quad here: the ring as a thin dashed line seen through it, nothing on the floor.
	if (length(view_p) < length(VERTEX) - ghost_margin) {
		vec3 own = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 o2 = own.xz - v_centre.xz;
		float od = length(o2);
		float oa = atan(o2.y, o2.x);
		float lx = (od - ring_radius) / ghost_width;
		float line = exp(-lx * lx);
		float dash = smoothstep(0.16, 0.26, abs(fract(oa * ghost_dashes / TAU_) - 0.5));
		float g_light = ghost * line * dash * cut * breath;
		if (g_light < 0.002) {
			discard;
		}
		ALBEDO = to_srgb(tint * 0.6) * g_light;
		ALPHA = 1.0;
	} else {
#endif
	if (light < 0.002) {
		discard;
	}
	vec3 floor_lin = to_linear(floor_srgb);
	float luma = dot(floor_lin, vec3(0.2126, 0.7152, 0.0722));
	float g = gain / (1.0 + bright_ease * luma);
	vec3 lit = roll_off(floor_lin * (1.0 + g * light * tint) + emit * light * tint);
	// Never darker than the floor (the roll-off can only lower what was already over the knee).
	lit = max(lit, floor_lin);
	ALBEDO = max(to_srgb(lit) - floor_srgb, vec3(0.0));
	ALPHA = 1.0;
#ifdef XXI_GHOST
	}
#endif
#endif
}
