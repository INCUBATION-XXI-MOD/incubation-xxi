// Floor marks of --xxi-fx: the stain's shape, shared by the two passes (the body, xxi_mark_mix; its light,
// xxi_mark_add).
// A mark is one quad. COLOR.rgb = its colour (sRGB, the game's own: blood page, soot, brass), COLOR.a = kind / 10
// (1 splat, 2 pool that spreads, 3 scorch, 4 scorch pool that spreads, 5 speck a droplet leaves, 6 a spent
// casing, 7 the chip a round leaves beside an armoured target), UV = the quad's own 0..1 square, CUSTOM0.xyz =
// (seed, birth, the moment the mark fades out -- a huge number while it does not). Full floats: a half-float
// birth would lose a second of precision after a quarter of an hour.
//
// Times are the node's age clock: seconds, plus XxiFx.TURN_SECONDS for every turn the game has played since
// (XxiFx._age_clock), so a mark ages with the game's turns as well as with time on screen. A birth in the
// future is a mark whose droplet has not landed yet: not drawn.
// Sprint 81: kind 8 is a fragment of a creature lying on the deck (`fxrest`, XxiFx.M_LUMP).
uniform float now = 0.0;
varying vec3 v_info;
varying vec3 v_world;

const float KIND_SPLAT = 1.0;
const float KIND_POOL = 2.0;
const float KIND_SCORCH = 3.0;
const float KIND_SCORCH_POOL = 4.0;
const float KIND_SPECK = 5.0;
const float KIND_CASING = 6.0;
const float KIND_CHIP = 7.0;
const float KIND_LUMP = 8.0;
// Sprint 301: an explosion's scorch (XxiFx.M_BLAST): ragged, thrown outwards, embers in it while it cools.
const float KIND_BLAST = 9.0;

// 1 while a mark lives; fades to 0 over three seconds (XxiFx.FADE_OUT, which prunes it then) from the moment it
// is evicted or expires.
float xxi_alive(float evicted_at) {
	return 1.0 - clamp((now - evicted_at) / 3.0, 0.0, 1.0);
}

float xxi_h11(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float xxi_vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = xxi_h11(dot(i, vec2(1.0, 57.0)));
	float b = xxi_h11(dot(i + vec2(1.0, 0.0), vec2(1.0, 57.0)));
	float c = xxi_h11(dot(i + vec2(0.0, 1.0), vec2(1.0, 57.0)));
	float d = xxi_h11(dot(i + vec2(1.0, 1.0), vec2(1.0, 57.0)));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float xxi_fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * xxi_vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

// Sprint 81: a fragment's surface normal in the world at its quad's point `uv` (world position `world`), `dome`
// its height there (xxi_mark's y): up on top, out towards its foot. The quad's own axes in the world come from the
// screen derivatives (no varying added: the marks' others interpolate exactly as before).
vec3 xxi_lump_normal(vec2 uv, vec3 world, float dome) {
	vec3 dp1 = dFdx(world);
	vec3 dp2 = dFdy(world);
	vec2 du1 = dFdx(uv);
	vec2 du2 = dFdy(uv);
	float det = du1.x * du2.y - du1.y * du2.x;
	float s = det < 0.0 ? -1.0 : 1.0;
	vec3 along = dp1 * du2.y - dp2 * du1.y;
	vec3 across = dp2 * du1.x - dp1 * du2.x;
	along = length(along) > 1e-8 ? normalize(along * s) : vec3(1.0, 0.0, 0.0);
	across = length(across) > 1e-8 ? normalize(across * s) : vec3(0.0, 0.0, 1.0);
	vec2 p = uv * 2.0 - 1.0;
	return normalize(vec3(0.0, max(dome, 0.2), 0.0) + (along * p.x + across * p.y) * 1.4);
}

float xxi_kind(float kind_code) {
	return floor(kind_code * 10.0 + 0.5);
}

bool xxi_is_blood(float kind) {
	return kind == KIND_SPLAT || kind == KIND_POOL || kind == KIND_SPECK;
}

bool xxi_is_soot(float kind) {
	return kind == KIND_SCORCH || kind == KIND_SCORCH_POOL || kind == KIND_CHIP
		|| kind == KIND_BLAST;
}

// How far a mark has run out (a fraction of its full size): a pool over about three seconds, a splat in a
// third of one, a speck in a tenth -- the landing.
float xxi_grow(float kind, float age) {
	if (kind == KIND_POOL || kind == KIND_SCORCH_POOL) {
		return mix(0.18, 1.0, 1.0 - exp(-age * 1.1));
	}
	if (kind == KIND_SPLAT) {
		return mix(0.45, 1.0, 1.0 - exp(-age * 9.0));
	}
	if (kind == KIND_SPECK) {
		return mix(0.3, 1.0, 1.0 - exp(-age * 20.0));
	}
	return 1.0;
}

// x = coverage (0..1), y = thickness (0 at the rim, 1 in the middle), z = kind.
// Blood: a rounded body with a few broad lobes (low-frequency noise, so the rim is liquid, not spiky ink) and
// a handful of satellite drops; a speck is a short teardrop along the quad's length. Soot: a soft, broken
// smudge. A casing: a small rounded cylinder seen from above.
vec3 xxi_mark(vec2 uv, float seed, float kind_code, float age) {
	float kind = xxi_kind(kind_code);
	vec2 p = uv * 2.0 - 1.0;
	float limit = 1.0 - smoothstep(0.9, 1.0, length(p));
	if (kind == KIND_CASING) {
		vec2 q = abs(p) - vec2(0.62, 0.0);
		float d = length(max(q, 0.0)) / 0.36;
		float body = 1.0 - smoothstep(0.75, 1.0, d);
		// The thickness here is the cylinder's height across: brightest along its axis.
		return vec3(body, clamp(1.0 - abs(p.y) / 0.36, 0.0, 1.0), kind);
	}
	if (kind == KIND_LUMP) {
		// Sprint 81: a fragment seen from above -- a rounded lump with a broken outline; y its dome's height (1 on
		// top, 0 at its foot and outside). x keeps its contact shadow round it (XXI_LUMP_SHADOW of the floor).
		float n = xxi_fbm(p * 2.4 + seed * 23.0);
		float r = length(p) + (n - 0.5) * 0.4;
		float body = 1.0 - smoothstep(0.42, 0.5, r);
		float shade = (1.0 - smoothstep(0.45, 0.8, r)) * 0.45;
		float dome = sqrt(clamp(1.0 - (r / 0.5) * (r / 0.5), 0.0, 1.0));
		return vec3(max(body, shade) * limit, dome * body, kind);
	}
	if (kind == KIND_BLAST) {
		float rr = length(p);
		float ang = atan(p.y, p.x);
		// Tongues of soot thrown outwards, of uneven length.
		float ray = xxi_fbm(vec2(ang * 5.0 + seed * 31.0, rr * 1.5));
		float grain = xxi_fbm(p * 5.0 + seed * 17.0);
		float blot = xxi_fbm(p * 2.1 + seed * 7.0);
		float e = rr - (ray - 0.45) * 0.35 - (blot - 0.5) * 0.7 + (grain - 0.5) * 0.45;
		float body = (1.0 - smoothstep(0.35, 0.92, e)) * (0.75 + 0.5 * grain);
		return vec3(clamp(body, 0.0, 1.0) * limit, clamp(1.0 - e * 1.5, 0.0, 1.0), kind);
	}
	float grow = xxi_grow(kind, age);
	bool soot = xxi_is_soot(kind);
	if (kind == KIND_SPECK) {
		// Teardrop: full at the head (+x), thin at the tail.
		p.y /= mix(0.45, 1.0, smoothstep(-1.0, 0.6, p.x));
	}
	float r = length(p) / grow;
	float n = xxi_fbm(p * (soot ? 2.6 : 1.2) / max(grow, 0.4) + seed * 41.0);
	float edge = r + (n - 0.5) * (soot ? 0.9 : 0.6);
	float body;
	if (soot) {
		body = (1.0 - smoothstep(0.1, 0.75, edge)) * (0.7 + 0.3 * n);
	} else {
		body = 1.0 - smoothstep(0.5, 0.56, edge);
	}
	float sat = 0.0;
	if (kind == KIND_SPLAT || kind == KIND_POOL) {
		for (int i = 0; i < 5; i++) {
			float s2 = seed * 13.0 + float(i) * 3.1;
			float ang = xxi_h11(s2) * 6.2831;
			float rad = (0.62 + xxi_h11(s2 + 9.0) * 0.26) * grow;
			float rr = 0.035 + xxi_h11(s2 + 4.0) * 0.04;
			sat = max(sat, 1.0 - smoothstep(rr * 0.6, rr, length(p - vec2(cos(ang), sin(ang)) * rad)));
		}
	}
	float thick = clamp((0.5 - edge) / 0.5, 0.0, 1.0) * body;
	return vec3(max(body, sat) * limit, thick, kind);
}
