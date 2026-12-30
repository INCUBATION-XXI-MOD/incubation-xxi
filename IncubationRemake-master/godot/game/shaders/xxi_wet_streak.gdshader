// Sprint 266: the wet-floor lamp streak of a scenery pack's `wet` key (game/xxi_scenery.gd, `_wet`). gl_compatibility has no
// screen-space reflection, so a lamp's reflection in the wet deck is drawn analytically: one additive, unshaded quad on the
// floor around the lamp's foot. Per fragment the half vector between the view and the lamp, in the floor's slope space, is
// run through an anisotropic Gaussian lobe that is wide along the view's ground direction and narrow across it (the long
// vertical smear of a lamp on a wet road), broken into lines by a ripple noise that is stretched along the view, and gated
// by a procedural wet mask (patches of film, never a uniform glare). Presentation only: no texture, no game state.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 lamp = vec3(0.0, 2.5, 0.0);        // the lamp's centre in world metres (y ABSOLUTE, not relative to the floor; the quad lies at floor + lift)
uniform vec3 col : source_color = vec3(1.0, 0.62, 0.28);
uniform float gain = 0.8;                      // x the flicker level of the lamp
uniform float reach = 5.0;                     // metres from the lamp's foot where the streak has faded out (also the quad's half size)
uniform float d0 = 2.2;                        // the lamp's distance falloff 1 / (1 + (d / d0)^2)
uniform float ax = 0.12;                       // lobe width across the view (slope units)
uniform float ay = 0.9;                        // lobe width along the view (slope units): the streak's length
uniform float sheen = 0.1;                     // a third, broad lobe: the gloss of the whole plate around the streak
uniform float core = 0.5;                      // a second, narrower lobe: the lamp's own image
uniform float rip = 0.12;                      // ripple amplitude in slope units
uniform float dash = 0.6;                      // 0..1: how far the streak breaks into dashes along the view (wet-road glitter)
uniform float rip_f = 3.0;                     // ripple frequency across the view (1 / m)
uniform float rip_l = 0.45;                    // ... and along it (low: the ripple lines run along the view)
uniform float wet_s = 0.55;                    // wet patch frequency (1 / m)
uniform float wet_lo = 0.38;
uniform float wet_hi = 0.62;
uniform float wet_base = 0.2;                  // the film that is wet everywhere (the patches add up to 1)
uniform float pool = 0.2;                      // a broad soft pool of the lamp on the wet deck (independent of the view), x gain
uniform float pool_r = 2.4;                    // metres: the pool's radius
uniform float sat = 0.7;                       // 1 = the lamp colour as given, 0 = grey of the same brightness
uniform float tile = 2.0;                      // metres: the deck tile (the streak breaks up on its grid)
uniform float tile_k = 0.55;                   // 0..1: how much the tile grid breaks the streak (0 = not at all)
uniform float tile_gap = 0.07;                 // 0..0.5: the seam's half width as a share of a tile (the seam stays dark)
uniform float tile_ox = 0.0;                   // the grid's offset (m)
uniform float tile_oz = 0.0;
uniform float phase = 0.0;                     // 0 = still; a pack sets `shimmer`, the layer advances it with its render clock

varying vec3 wp;

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 to_lamp = lamp - wp;
	float dist = length(to_lamp);
	vec3 L = to_lamp / max(dist, 1e-4);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 H = normalize(V + L);
	vec2 slope = H.xz / max(H.y, 0.05);
	vec2 vg = V.xz;
	float vl = length(vg);
	vec2 t = vl > 1e-3 ? vg / vl : vec2(0.0, 1.0);
	vec2 b = vec2(-t.y, t.x);
	vec2 p = wp.xz - lamp.xz;
	float pa = dot(p, t);
	float pc = dot(p, b);
	float n1 = vn(vec2(pc * rip_f, pa * rip_l + phase));
	float n2 = vn(vec2(pc * rip_f * 0.5 + 17.0, pa * rip_l * 0.5 - phase * 0.6));
	float sa = dot(slope, t) + rip * 0.15 * (n2 * 2.0 - 1.0);
	float sc = dot(slope, b) + rip * (n1 * 2.0 - 1.0);
	float lobe = exp(-(sa * sa / (ay * ay) + sc * sc / (ax * ax)));
	float tight = exp(-(sa * sa / (ay * ay * 0.2) + sc * sc / (ax * ax * 0.2)));
	float wide = exp(-(sa * sa / (ay * ay * 4.8) + sc * sc / (ax * ax * 9.0)));
	float spec = lobe + core * tight + sheen * wide;
	float m = vn(wp.xz * wet_s) * 0.65 + vn(wp.xz * wet_s * 2.3 + 5.0) * 0.35;
	float wet = mix(wet_base, 1.0, smoothstep(wet_lo, wet_hi, m));
	float att = 1.0 / (1.0 + (dist * dist) / (d0 * d0));
	float edge = 1.0 - smoothstep(reach * 0.55, reach, length(p));
	float brk = vn(vec2(pc * rip_f * 0.8 + 3.0, pa * 1.8 + phase * 1.3));
	float dashm = mix(1.0, 0.3 + 1.4 * smoothstep(0.25, 0.75, brk), dash);
	vec2 tg = (wp.xz - vec2(tile_ox, tile_oz)) / max(tile, 0.1);
	vec2 tf = fract(tg);
	float tid = h21(floor(tg));
	vec2 sd = min(tf, 1.0 - tf);
	float seam = smoothstep(tile_gap * 0.5, tile_gap * 1.6, min(sd.x, sd.y));
	float tmul = mix(1.0, (0.55 + 0.75 * tid) * (0.35 + 0.65 * seam), tile_k);
	float pl = pool * exp(-dot(p, p) / (pool_r * pool_r)) * (0.75 + 0.5 * tid) * mix(1.0, 0.5 + 0.5 * seam, tile_k);
	vec3 c = mix(vec3(dot(col, vec3(0.3333))), col, sat);
	ALBEDO = c * gain * (spec * wet * att * edge * (0.85 + 0.3 * n1) * dashm * tmul + pl * edge);
	ALPHA = 1.0;
}
