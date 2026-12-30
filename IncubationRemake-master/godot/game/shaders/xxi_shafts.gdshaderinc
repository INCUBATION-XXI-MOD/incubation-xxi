// Sprint 234 (scratch prototype): hard top-down skylight shafts. A shaft is a rectangle of light on the floor plane (y = 0); a point
// at height y is lit when its ray along the light direction reaches y = 0 inside the rectangle (no shadow map: occluders are faked by the
// callers' AO). Skylight mullions cut dark bars into the footprint; a faint dust halo lies outside the edge. Presentation only.
// r4: wide penumbra growing with the distance to the roof, soft interior falloff, a long dust halo, a bounds early-out (most pixels
// skip the loop), a soft peak cap.
uniform vec4 shafts[4];
uniform int shaft_n = 0;
// Direction TO the light (unit-ish), colour and strength of the shafts, the roof height (penumbra grows with the distance to the skylight).
uniform vec3 shaft_l = vec3(0.10, 0.94, 0.12);
uniform vec3 shaft_col : source_color = vec3(0.55, 0.70, 0.90);
uniform float shaft_gain = 1.0;
uniform float shaft_roof = 26.0;
uniform float shaft_soft = 0.14;
uniform float shaft_peak = 7.0;
// x0, z0, x1, z1 of the footprints plus the halo reach: outside it nothing is computed
uniform vec4 shaft_bounds = vec4(-1.0e4, -1.0e4, 1.0e4, 1.0e4);

// x: the footprint cover 0..1 (mullion bars cut out), y: the halo around it
vec2 shaft_cover(vec3 w) {
	vec3 d = -normalize(shaft_l);
	float t = max(w.y, 0.0) / max(-d.y, 0.2);
	vec2 p0 = w.xz + d.xz * t;
	if (p0.x < shaft_bounds.x || p0.y < shaft_bounds.y || p0.x > shaft_bounds.z || p0.y > shaft_bounds.w) {
		return vec2(0.0);
	}
	float soft = shaft_soft + 0.024 * max(shaft_roof - w.y, 0.0);
	float cover = 0.0;
	float halo = 0.0;
	for (int i = 0; i < 4; i++) {
		if (i >= shaft_n) {
			break;
		}
		vec2 lp = p0 - shafts[i].xy;
		vec2 q = abs(lp) - shafts[i].zw;
		float e = max(q.x, q.y);
		float m = 1.0 - smoothstep(-soft, soft, e);
		float vb = 1.0 - smoothstep(0.05, 0.05 + soft, abs(abs(lp.x) - shafts[i].z * 0.34));
		float hb = 1.0 - smoothstep(0.045, 0.045 + soft, abs(lp.y));
		m *= 1.0 - max(vb, hb) * 0.75;
		m *= 0.68 + 0.32 * smoothstep(0.0, 1.8, -e);
		cover = max(cover, m);
		halo = max(halo, exp(-max(e, 0.0) * 0.30) * 0.10);
	}
	return vec2(cover, halo);
}

// the soft cap of a shaft's emission sum (hot cores flatten instead of clipping)
vec3 shaft_cap(vec3 x) {
	return shaft_peak * (vec3(1.0) - exp(-x / shaft_peak));
}
