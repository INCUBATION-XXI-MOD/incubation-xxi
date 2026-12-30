// Sprint 25, --xxi-fx iteration 3: additive glow (sparks, glowing fragments, glints, the hit's flash), shared by
// xxi_glow.gdshader (depth-tested) and xxi_flash.gdshader (drawn over what it sits on). COLOR.rgb = the colour
// (8-bit, at most 1); UV = the quad's 0..1 square, its length along +x; UV2.x = the quad's length over its width
// (1 for a round glow, more for a streak along its motion). `energy` lifts the colour past what 8 bits hold, so
// a spark's core reaches the hall's glow threshold and keeps its colour on a lit floor.
uniform float energy = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float aspect = max(UV2.x, 1.0);
	float x = p.x * aspect;
	// A capsule along +x: its distance from the core segment, 0 on it, 1 at the rim.
	float d = length(vec2(max(abs(x) - (aspect - 1.0), 0.0), p.y));
	float halo = max(1.0 - d, 0.0);
	halo *= halo;
	float core = 1.0 - smoothstep(0.0, 0.5, d);
	// A streak's head (its +x end, where it is going) is hotter than its tail.
	float head = aspect > 1.5 ? mix(0.45, 1.5, smoothstep(-aspect, aspect, x)) : 1.0;
	ALBEDO = COLOR.rgb * energy * head;
	ALPHA = clamp(halo * 0.55 + core * 0.8, 0.0, 1.0);
	// Sprint 80 (XxiFx.SHAPE_LIGHT, UV2.y 5): a light without a core -- a floor light, the muzzle's hot volume --
	// falling off smoothly to the rim. Every other quad carries UV2.y 0 and is drawn as above.
	if (UV2.y > 4.5) {
		float r = length(p);
		float fall = max(1.0 - r, 0.0);
		ALPHA = fall * fall * (3.0 - 2.0 * fall) * 0.85;
	}
}
