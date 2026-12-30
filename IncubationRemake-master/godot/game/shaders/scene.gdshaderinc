// The remake's material for every face the engine draws -- docs/92 section
// 7.29. One body, included by one file per draw-kind class; the class is
// fixed by the `render_mode` line and the defines in front of the include,
// because Godot fixes blending, culling and depth writing at compile time.
//
// The original bakes its light into the pages and the face colours, so no
// variant takes Godot's light as light. The blended ones are unshaded; the LIT
// ones go through the lit pipeline only to read the sun's shadow map
// (SunShadow), with ambient and specular off. With no sun up
// (`shadow_strength` 0) the colour is EMISSION and the picture is the unshaded
// one to the bit. With one up the colour is drawn by the sun's own pass
// instead -- see light() for why it cannot be split between the two.
//
// TEXTURED     the face samples its page; otherwise it paints COLOR.
// MASKED       the RGB565 colour key: alpha 0 is a hole (a scissor).
// TRANSLUCENT  the face is blended, its alpha from the page or from COLOR.
// LIT          the face takes the effects' light (EffectLights) and the sun's
//              shadow (SunShadow): the opaque, colour-keyed and flat kinds;
//              the blended ones are the light.

// The page. Filtered reads go through its sampler, clamped; the texel-by-texel
// read the shipped renderers make is `texelFetch`, which no sampler state
// touches. **One sampler, not two**: the Compatibility renderer keeps the
// filter on the texture object itself, so one page bound to a nearest and a
// filtered uniform is filtered in both -- a nearest read that blended across
// every texel edge. White when a face names a page the bank lacks, as an
// untextured material is.
uniform sampler2D page : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
// [constant GraphicsMode.SAMPLING_NEAREST], LINEAR or MIPMAPPED.
uniform int sampling = 0;
// The coarsest mip level a face may read: 3 is 32-texel tiles. The pages are
// atlases, and a coarser level averages a tile with its neighbours. Counted
// on a 256-texel page: a larger (`--hd`) page reads log2(size / 256) more, so
// the tile is the same fraction of the page.
uniform float max_lod = 3.0;

// The face's own (u0, v0, u1, v1) on its page, from CUSTOM0.
varying vec4 face_rect;

#ifdef LIT
// EffectLights' table: texel (i, 0) is light i's position in metres and its
// radius, texel (i, 1) its colour. `fx_light_count` is 0 unless the preset
// asks for effect light, and multiplying by exactly one leaves every other
// preset's picture as it was.
global uniform sampler2D fx_lights;
global uniform int fx_light_count;
const int FX_LIGHT_LIMIT = 16;
varying vec3 world_position;
#ifdef XXI_RELIEF
// Sprint 102: a relief piece's floor face centre (CUSTOM1, model space), for its bay.
varying vec3 xxi_relief_centre;
#ifdef XXI_RELIEF_SHEEN
// Sprint 102 (B): where on its plate a relief piece's pixel lies, metres (CUSTOM2: from the plate's
// first corner along u and v, the plate's size along u and v), the plate's own draw in 0..1
// (CUSTOM1.w), and the plate's finish: the polished band inside its edge (width metres,
// roughness), the grime packed in its seam (width metres), the spread of its roughness from
// plate to plate (0 none).
varying vec4 xxi_relief_plate;
varying float xxi_relief_draw;
uniform vec4 xxi_relief_sheen = vec4(0.0, 1.0, 0.0, 0.0);
// How much the packed grime darkens the seam, and how rough it leaves it at least.
const float XXI_RELIEF_GRIME = 0.45;
const float XXI_RELIEF_GRIME_ROUGH = 0.7;
#endif
#endif
// How much of a face's colour the sun's shadow takes away: 0 is none, and 0
// whenever no SunShadow is up.
global uniform float shadow_strength;
// The share falls with the colour's own brightness (the page's, as stored):
// SHADOW_FLOOR of it up to SHADOW_RAMP_FROM, all of it from SHADOW_RAMP_TO. A
// dark level is already in its painted shadow, and the full share on top of
// it read as gloom (2026-10-12). The mission levels' median is about 0.09,
// the campaign city's lit faces 0.3. Fitted to the darkening play settled
// on -- about a sixth on dark and mid tones, half on bright ones -- once
// the share was found to have been read off linear light (see light()).
const float SHADOW_FLOOR = 0.3;
const float SHADOW_RAMP_FROM = 0.25;
const float SHADOW_RAMP_TO = 0.8;
// Rec. 601 luma, the weights the share's brightness is read with.
const vec3 LUMA_WEIGHTS = vec3(0.299, 0.587, 0.114);
// A scene face takes the shadow in full once it turns this far to the sun
// (`N.L`), and none below SUN_FACING_FROM: the fade keeps grazing faces, where
// the map's self-shadowing would show as acne, clean.
const float SUN_FACING_FROM = 0.05;
const float SUN_FACING_FULL = 0.25;
// The smallest linear value light() divides by.
const float LINEAR_FLOOR = 1e-6;
// The vertex alpha, which no lit variant reads as alpha: 1 on the scene's
// faces, which take the sun's shadow only where they turn to the sun; 0 on a
// Charisma body's (MeshBuilder.SUN_ALL_FACES), which take it on every face --
// SunShadow lights bodies with a light of their own whose map holds no body,
// so nothing there is the body's own shadow. An `instance uniform` would have
// been the natural switch, but the Compatibility renderer gives every
// instance of the shader a slot of a 4096-entry buffer, and a mission's
// scenery overflows it.
varying float sun_facing_only;
// The `--hd` edition's form shading (SunShadow.GLOBAL_FORM): 0 leaves every
// picture as it was; 1 darkens a scene face by up to FORM_DEPTH as it turns
// from the high sun -- floors and roofs keep the page, walls a little less,
// undersides the most. Baked light has no direction, so walls and floors of
// one page drew alike and a block read as a cut-out.
global uniform float hd_form;
// Per material: 0 on a sky or skyline page (MeshBuilder.SKY_PAGES), which is
// a painted distance on an upright panel, not a wall turned from the sun.
uniform float form_weight = 1.0;
const float FORM_DEPTH = 0.4;
// The `--hd` edition's SHADOW_FLOOR: a dark floor's shadow at 0.3 of the
// share took a sixth of its colour, and no caster stood on its shadow.
const float HD_SHADOW_FLOOR = 0.65;

// The XXI lighting prototype (`--xxi-light`, XxiLighting; Sprints 16-19): 0
// leaves every picture as it was. At 1, and only while a sun is up, the baked
// page is lit as a dim, cold ambient (the sun's pass, shadow kept), the
// level's own lamps add warm pools (`xxi_lamps`: texel (i, 0) position and
// reach, (i, 1) colour times strength with the flicker in alpha, (i, 2) the
// source's radius in metres, its radiance gain and the share of its pool the
// table draws -- 0 where a shadowed light of XxiLighting's draws it; rows 3 and
// 4 hold the mission's wet zones, read only by xxi_wet_mask.gdshaderinc; sprint
// 23: row 5 the lamps' wall washes, a lamp with one marked by a negative size
// in (i, 2), see xxi_wash(); sprint 30: row 6 a modelled wall fixture's spill,
// which marks the size negative too, see xxi_spill(); sprint 31: row 7 its
// mounting surface's half-width; sprint 63: row 8 a lamp's shape, marked by a
// negative radiance in (i, 2), see XXI_SHAPE_ROW), the
// real lights XxiLighting raises (shadowed lamps, the beacon, weapon fire) go
// through light(), and lamp texels on the pages glow. A face with a material
// set (XXI_MAT, XxiMaterials) is lit from its material instead of its page.
global uniform float xxi_light;
// Phase 4b (XxiTone, `--xxi-tone=`): the baked ambient fill every lit surface adds once in the sun's pass so the curve's toe
// does not crush the shadows, in the units a picture is drawn in (the same number the unshaded pack surfaces add to their
// colour); light() decodes it, since what the sun's pass adds is stored encoded (see light()). 0 (every picture without the
// switch) adds nothing.
global uniform float xxi_tone_fill;
global uniform sampler2D xxi_lamps;
global uniform int xxi_lamp_count;
// Sprint 217: the far lamps' pools, baked into a floor-level map (XxiLighting._bake_light_map):
// rect = (x0, z0, 1/width, 1/height) metres, 0 = no map; height = (floor y, fade metres, wall share, 0).
global uniform sampler2D xxi_lightmap;
global uniform vec4 xxi_lightmap_rect;
global uniform vec4 xxi_lightmap_height;
const int XXI_LAMP_LIMIT = 32;
// How far a wet zone stretches a warm lamp's specular window (0.5: half as far again).
const float XXI_ZONE_REACH = 0.5;
// How much brighter (x 1 + this) a lamp's image is in a wet zone's centre.
const float XXI_ZONE_GAIN = 1.0;
// Every XXI_ constant below, and the numbers in xxi_lamp_light() and the XXI
// branch of fragment(), are look-development tuning (Sprints 16-19), set by
// eye on _C_141 at the game camera against the mood board (row A).
// The sun's pass is the ambient: linear factors, cold. Bodies keep more of
// theirs, so a soldier never sinks into the floor.
const vec3 XXI_AMBIENT = vec3(0.70, 0.72, 0.80);
// Sprint 19: a little darker and cooler (it was 1.0), so a soldier sits in the
// hall's light instead of on top of it; the red stays the strongest colour.
// Chosen by eye on the _C_141 game-camera and three-steps-in frames of
// qa/sprint19 (work/right_r8_game.png, _zoom.png) against the critic's "units
// look pasted in": 0.82 / 0.88 is the smallest step that showed in them without
// dulling the marines' red (the strongest colour in every frame of the board).
const vec3 XXI_BODY_AMBIENT = vec3(0.82, 0.88, 1.0);
// Phase 4b: a body's share of the tone fill, as a factor on its albedo (see xxi_tone_fill): a flat fill on a dark red armour
// washes it pale, so a body takes a multiple of its own colour instead.
const float XXI_TONE_BODY_FILL = 8.0;
// Sprint 19: the share of the scenery's lift of dark pages (XXI_PAGE_LIFT) that a
// Charisma body gets for the lamps, so a marine's dark armour takes a warm
// practical's pool as a crate does. Chosen on the same frames: under 0.4 the
// armour did not take the pool, over 0.6 its dark parts glowed like the crates'.
const float XXI_BODY_LIFT = 0.45;
// Effect light on top of the dimmed page, and how far lamp texels glow over 1.
const float XXI_FX_GAIN = 5.0;
const float XXI_GLOW_GAIN = 3.0;
const float XXI_LIT_FLOOR = 0.012;
// Bodies: a cold rim towards the camera, so a red soldier never sinks.
const vec3 XXI_RIM = vec3(0.22, 0.26, 0.34);
// Sprint 26, `--xxi-units` (XxiUnits): 0 leaves every picture as it was. At 1,
// inside the XXI branch, a Charisma body (sun_facing_only 0) takes a hemisphere
// for its ambient instead of XXI_BODY_AMBIENT -- XXI_UNIT_SKY on faces turned
// up, XXI_UNIT_GROUND on faces turned down -- so a figure is lit on its shoulders
// and darker at its feet; its rim falls on the upward-facing silhouette most
// (xxi_unit_rim); and what it shows is eased into a shoulder below the clip
// (xxi_unit_ease: the page, the lamps' and effects' light it adds, each real
// lamp's pass), so a pale 1997 body in a warm pool no longer clips and blooms. Look-development tuning, set by eye
// on _C_141 and _C_140 at the game camera (qa/sprint26/NOTES.md).
global uniform float xxi_units;
const vec3 XXI_UNIT_SKY = vec3(0.80, 0.82, 0.90);
const vec3 XXI_UNIT_GROUND = vec3(0.28, 0.28, 0.32);
const vec3 XXI_UNIT_RIM = vec3(0.18, 0.25, 0.36);
// The rim starts where the face turns RIM_FROM of the way from the view (1 - N.V).
const float XXI_UNIT_RIM_FROM = 0.6;
const float XXI_UNIT_RIM_LOW = 0.35;
// The shoulders. Measured with flat pages on the bodies (qa/sprint26/NOTES.md):
// the picture is the decoded ALBEDO times the light, encoded (light()'s header),
// PLUS the EMISSION this branch writes as it is written -- it is added in the
// encoded picture, not in linear light. The light a body takes runs from about
// 1.2 (the hemisphere and the rim) to 2 where several of XxiLighting's lamps
// overlap (eased per lamp below). So: the page, linear, up to VALUE_KNEE in
// luma passes and above it eases towards VALUE_CEILING (the white 1997 armour);
// the lamps' and effects' light (EMISSION, encoded) fills at most the room
// between the page lit at LIGHT_TYPICAL, encoded, and SHOWN_CEILING.
const float XXI_UNIT_VALUE_KNEE = 0.32;
const float XXI_UNIT_VALUE_CEILING = 0.56;
const float XXI_UNIT_SHOWN_CEILING = 0.94;
const float XXI_UNIT_LIGHT_TYPICAL = 1.6;
// The page counts as pale (the shoulders apply) as its darkest channel, linear,
// runs from PALE.x to PALE.y: the white 1997 armour yes, a faction red no.
const vec2 XXI_UNIT_PALE = vec2(0.04, 0.16);
// The rim's share left on a pale page (luma 1), so it does not clip at the edge.
const float XXI_UNIT_RIM_PALE = 0.4;
// What one of XxiLighting's real lamps (the shadowed cones and omnis, the
// beacon, weapon fire) gives a body, as a factor on the page: LAMP_SHARE of it,
// eased the same way (each lamp is a pass of its own, so the sum is never seen).
const float XXI_UNIT_LAMP_SHARE = 0.4;
const float XXI_UNIT_LIGHT_KNEE = 0.1;
const float XXI_UNIT_LIGHT_CEILING = 0.2;
// Distance haze: the share at XXI_HAZE_FAR metres, cold.
const float XXI_HAZE_NEAR = 9.0;
const float XXI_HAZE_FAR = 32.0;
const float XXI_HAZE_MAX = 0.5;
// Sprint 217: the haze's colour is the global `xxi_haze_colour` (project default = the former constant, linear),
// set per mission from its light file's `haze` (XxiLighting).
global uniform vec3 xxi_haze_colour;
varying vec3 world_normal;
// The colour the sun's pass (the ambient) sees, in sRGB: the page's own, while
// ALBEDO carries what the lamps see (XXI_PAGE_LIFT). Set in fragment().
varying vec3 xxi_stored;
// Pass 3: what a scenery page (a crate, a wall) shows the lamps. The 1997 pages
// bake their dark into the colour, so a lamp's pool on a crate was a black
// shape; a dark page is lifted by this factor (and XXI_LIT_FLOOR) for the
// lamps only -- never for the ambient, a bright page (a lamp texel) is left
// alone -- so crates and walls answer a lamp as the floor's de-lit albedo
// does, through the same pool function and the same real lights.
const float XXI_PAGE_LIFT = 2.6;
// A soft clip on a lamp's specular on a wet floor: a big ceiling lamp in a
// puddle (the map view's blown-out blob) tops out at this.
const float XXI_SPEC_MAX = 0.55;
#ifdef XXI_GRADE
// Sprint 18: a page with a material entry (XxiMaterials) is graded by the
// entry's own `grade` block, in either of its two forms: the layered material
// (XXI_MAT, the floor) or the page's own picture kept (a wall with only a grade
// and an emissive mask). The neutral values below are what an entry without a
// grade gets; the floor's pass-3 numbers moved into its entry unchanged
// (godot_hd_mat_proto/materials.json, r4, `grade`; parameter names in
// qa/sprint18/NOTES.md). Set by XxiMaterials.grade_uniforms().
// The albedo takes this share of its value and is pulled by `cold` of the way to
// its luma in this (luma-neutral) tint.
uniform float xxi_grade_value = 1.0;
uniform vec3 xxi_grade_tint = vec3(1.0);
uniform float xxi_grade_cold = 0.0;
// The sun's pass (the ambient) the face gets, linear factors: XXI_AMBIENT's own.
uniform vec3 xxi_grade_ambient = vec3(0.70, 0.72, 0.80);
// Layered form only: how much darker the wet edge is; the roughness the plate
// (dry) and standing water (wet) are remapped into (0..1 is the identity);
// what the lamps (the pool function and the real lights, not the ambient, the
// mirrored hall or the specular) see of the graded albedo, as a factor; water's
// reflectance at normal incidence; the roughness lamps' images in water are
// drawn with; and what a smooth surface mirrors where no lamp is, from the
// walls' foot (low) to the high dark (high).
uniform float xxi_grade_edge_dark = 0.0;
uniform vec2 xxi_grade_rough_dry = vec2(0.0, 1.0);
uniform vec2 xxi_grade_rough_wet = vec2(0.0, 1.0);
uniform float xxi_grade_lamp_lift = 1.0;
uniform float xxi_grade_water_f0 = 0.02;
uniform float xxi_grade_ripple = 0.0;
uniform vec3 xxi_grade_env_low = vec3(0.0);
uniform vec3 xxi_grade_env_high = vec3(0.0);
#ifdef XXI_SCENERY
// Sprint 21, scenery form only: the reflectance of the bare steel where the
// paint is worn (metalness = 0.9 x wear); iron's, about 0.56.
uniform vec3 xxi_grade_metal_f0 = vec3(0.56, 0.57, 0.58);
// The specular's gain, and the share of it a cold (ceiling) lamp keeps.
uniform float xxi_grade_spec_gain = 1.0;
uniform float xxi_grade_spec_cold = 1.0;
#endif
// The emissive mask (a page-uv map, red channel), its colour and gain, and the
// share of the page's own hue (its brightest channel normalised) the colour
// takes. Sprint 19: the mask is read XXI_EMIS_BIAS mip levels sharper than the
// footprint asks (on this sampler only), so a long slit seen at a grazing angle
// stays a discrete slit instead of smearing along the wall. Declared only when
// the entry supplies the mask. The sampler comes in
// as a macro XxiMaterials.variant_shader() defines (the include keeps its one
// page sampler, like every other variant: `sampling.one_sampler_state`).
#ifdef XXI_HAS_PAGE_EMISSIVE
XXI_EMISSIVE_SAMPLER
const float XXI_EMIS_BIAS = -1.5;
uniform vec3 xxi_emis_color = vec3(1.0);
uniform float xxi_emis_gain = 1.0;
uniform float xxi_emis_hue = 0.0;
#endif

// The grade of a linear albedo.
vec3 xxi_grade_albedo(vec3 c) {
	return mix(c, dot(c, LUMA_WEIGHTS) * xxi_grade_tint, xxi_grade_cold) * xxi_grade_value;
}

// The emissive light of a texel of page `uv` whose own linear colour is `own`:
// laid on after the lighting, so neither shadow nor ambient touches it.
vec3 xxi_emission(vec2 uv, vec3 own) {
#ifdef XXI_HAS_PAGE_EMISSIVE
	float peak = max(own.r, max(own.g, own.b));
	vec3 hue = own / max(peak, 1e-3);
	return texture(xxi_page_emissive, uv, XXI_EMIS_BIAS).r * xxi_emis_color
		* mix(vec3(1.0), hue, xxi_emis_hue) * xxi_emis_gain;
#else
	return vec3(0.0);
#endif
}
#endif
#ifdef XXI_MAT
// The layered material (XxiMaterials; the material set's contract, round
// r4): its maps are declared in scene_xxi_mat.gdshader, in front of this
// file, so every other variant keeps the one page sampler. A map the entry
// leaves out has no sampler at all: XxiMaterials defines XXI_HAS_<LAYER>_<MAP>
// for each one it binds and the accessors below stand in a neutral value (the
// stand-in texel's own, quantised to 8 bits) for the others.
// Pass 3's numbers, the floor's grade, live in the entry now: see XXI_GRADE.
// The material's cavity occlusion, handed from fragment() to the ambient in
// light(): it darkens the ambient only, never a lamp.
varying float xxi_cavity;
#endif
// Weapon fire and other effect lights as specular sources: their radius in
// metres and their radiance per unit of EffectLights' colour (as the lamps':
// 8 over the source's area, XxiLighting.LAMP_RADIANCE).
const float XXI_FX_SIZE = 0.25;
const float XXI_FX_RADIANCE = 128.0;

// The share of `colour` the shadow takes, at most `shadow_strength`.
float shadow_share(vec3 colour) {
	float luma = dot(colour, LUMA_WEIGHTS);
	return shadow_strength * mix(mix(SHADOW_FLOOR, HD_SHADOW_FLOOR, hd_form), 1.0,
		smoothstep(SHADOW_RAMP_FROM, SHADOW_RAMP_TO, luma));
}
#endif

void vertex() {
	face_rect = CUSTOM0;
#ifdef LIT
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sun_facing_only = COLOR.a;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
#endif
#ifdef XXI_PROP
	xxi_prop_height = UV2.y;
#endif
#ifdef XXI_RELIEF
	xxi_relief_centre = (MODEL_MATRIX * vec4(CUSTOM1.xyz, 1.0)).xyz;
#ifdef XXI_RELIEF_SHEEN
	xxi_relief_plate = CUSTOM2;
	xxi_relief_draw = CUSTOM1.w;
#endif
#endif
#ifdef XXI_HAS_PAGE_HEIGHT
	// Sprint 90: the parallax's distance fade (xxi_parallax_uv()).
	xxi_eye_at = CAMERA_POSITION_WORLD;
#endif
}

#ifdef LIT
// The effects' light at this point: each source adds its colour with a
// quadratic fall-off to nothing at its radius. Through walls, as a point
// light without shadows is -- the radii are kept to a few fields for that.
vec3 effect_light() {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < FX_LIGHT_LIMIT; i++) {
		if (i >= fx_light_count) {
			break;
		}
		vec4 where = texelFetch(fx_lights, ivec2(i, 0), 0);
		vec4 colour = texelFetch(fx_lights, ivec2(i, 1), 0);
		float near = max(1.0 - distance(world_position, where.xyz) / where.w, 0.0);
		// Sprint 25: a light whose alpha is under 1 (a presentation layer's pulse, EffectLights.Source.body) gives
		// a body (sun_facing_only 0) only that share, so a unit beside a pulse keeps its colour; every light of
		// the effect pool carries 1 and is drawn exactly as before.
		float share = colour.a < 1.0 ? mix(colour.a, 1.0, sun_facing_only) : 1.0;
		sum += colour.rgb * near * near * share;
	}
	return sum;
}

// A spherical source's specular at this point (GGX, Smith, Schlick; the
// representative point on the sphere nearest the reflected ray, its lobe
// widened by the sphere's size and renormalised -- Karis 2013). `to` runs
// from the point to the source's centre, `size` is its radius in metres,
// `radiance` its colour. On a smooth surface this is the source's own image:
// a puddle mirrors the lamp as a disc broken up by the normal.
vec3 xxi_sphere_specular(vec3 to, float size, vec3 radiance, vec3 n, vec3 eye,
		float rough, vec3 f0) {
	float a = max(rough * rough, 0.002);
	float d2 = max(dot(to, to), 1e-4);
	vec3 r = reflect(-eye, n);
	vec3 centre_to_ray = dot(to, r) * r - to;
	vec3 l = normalize(to + centre_to_ray
		* clamp(size / max(length(centre_to_ray), 1e-4), 0.0, 1.0));
	float nl = dot(n, l);
	if (nl <= 0.0) {
		return vec3(0.0);
	}
	vec3 h = normalize(l + eye);
	float nh = max(dot(n, h), 0.0);
	float nv = max(dot(n, eye), 1e-3);
	float vh = max(dot(eye, h), 0.0);
	float wide = min(a + size / (2.0 * sqrt(d2)), 1.0);
	float a2 = a * a;
	float dd = nh * nh * (a2 - 1.0) + 1.0;
	float d = a2 / (PI * dd * dd) * (a / wide) * (a / wide);
	float vis = 0.5 / (nl * (nv * (1.0 - a) + a) + nv * (nl * (1.0 - a) + a));
	vec3 f = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
	return radiance * f * (d * vis * nl * PI * size * size / d2);
}

#ifdef XXI_SCENERY
// Sprint 21, scenery form: the same source's specular, cheaper: the lobe of a
// point towards the sphere's centre (GGX, Kelemen's visibility, Schlick),
// widened and renormalised by the sphere's size exactly as
// xxi_sphere_specular() does -- what is left out is only the representative
// point, which on painted steel at roughness 0.5-0.9 moves the highlight by
// less than a texel. Bare worn steel (roughness down to about 0.1) keeps the
// sphere's peak through the same widening, so it cannot turn into pin-point
// hot lines. About a third of the sphere's arithmetic, on a fifth of the frame.
vec3 xxi_point_specular(vec3 to, float size, vec3 radiance, vec3 n, vec3 eye,
		float rough, vec3 f0) {
	float d2 = max(dot(to, to), 1e-4);
	vec3 l = to * inversesqrt(d2);
	float nl = dot(n, l);
	if (nl <= 0.0) {
		return vec3(0.0);
	}
	// Safe where the lamp stands exactly behind the eye's mirror direction.
	vec3 halfway = l + eye;
	vec3 h = halfway * inversesqrt(max(dot(halfway, halfway), 1e-8));
	float nh = max(dot(n, h), 0.0);
	// Kelemen's 1 / (4 vh^2) grows without bound for a lamp behind the surface
	// as seen; vh is held at 0.2 or more, which caps the term at 25 x its
	// value at normal incidence (a lamp seen across a crate's top at 80 deg).
	float vh = max(dot(eye, h), 0.2);
	float a = max(rough * rough, 0.002);
	float wide = min(a + size / (2.0 * sqrt(d2)), 1.0);
	float a2 = a * a;
	float dd = nh * nh * (a2 - 1.0) + 1.0;
	float d = a2 / (PI * dd * dd) * (a / wide) * (a / wide);
	vec3 f = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
	return radiance * f * (d * 0.25 / (vh * vh) * nl * PI * size * size / d2);
}
#endif

// Sprint 23: a practical's wall wash (XxiLighting `wash`, the table's row
// XXI_WASH_ROW: the wall normal's heading, gain, reach, width): a soft warm cone
// on what lies just behind the lamp and faces the way it does -- the wall behind
// and beside its housing, the face of the pillar that carries it -- opening down
// the wall by XXI_WASH_SPREAD metres per metre, fading to nothing `reach` below
// the lamp and within 0.6 `width` above it. Drawn by the table whatever the
// renderer does with the lamp's real light (qa/sprint22/NOTES.md section 5).
// Look-development tuning (sprint 23, by eye on _C_141 at the game camera
// against row A): the spread, the depth it reaches behind the lamp's plane.
const int XXI_WASH_ROW = 5;
const float XXI_WASH_SPREAD = 0.35;
const float XXI_WASH_DEPTH = 0.9;
// Sprint 63: `spread` is a lamp's shape's (XxiLighting `wash_spread`, the table's row
// XXI_SHAPE_ROW); xxi_wash() is the default, XXI_WASH_SPREAD.
float xxi_wash_spread(vec3 to, vec3 normal, vec4 wash, float spread) {
	vec3 out_dir = vec3(sin(wash.x), 0.0, cos(wash.x));
	vec3 rel = -to;
	float behind = -dot(rel, out_dir);
	float facing = smoothstep(0.3, 0.8, dot(normal, out_dir));
	float depth = smoothstep(0.0, 0.04, behind)
		* (1.0 - smoothstep(XXI_WASH_DEPTH * 0.6, XXI_WASH_DEPTH, behind));
	float down = -rel.y;
	float across = abs(dot(rel, vec3(out_dir.z, 0.0, -out_dir.x)));
	float half_width = wash.w + max(down, 0.0) * spread;
	float side = 1.0 - smoothstep(0.35, 1.0, across / half_width);
	float fall = max(1.0 - max(down, 0.0) / wash.z, 0.0);
	float vertical = fall * fall * (1.0 - smoothstep(0.0, 0.6 * wash.w, -down));
	return wash.y * facing * depth * side * vertical;
}

float xxi_wash(vec3 to, vec3 normal, vec4 wash) {
	return xxi_wash_spread(to, normal, wash, XXI_WASH_SPREAD);
}

// Sprint 30: a modelled wall fixture's spill (XxiFixtures.spill, the table's row
// XXI_SPILL_ROW: the heading of the fixture's wall normal, gain, half-length,
// and how far behind the lamp that wall's plane lies -- negative where the lamp
// is sunk into its wall): the warm light round the housing on that wall and
// what lies a little behind it and faces the same way (the wall behind a
// pillar's face, a recess), in every direction along it -- a hooded lamp throws
// less up it (a metre above counts XXI_SPILL_UP) -- fading to nothing
// XXI_SPILL_RADIUS metres from the housing (from its line, for a strip light).
// Measured from the wall plane, not from the lamp's, so a face standing out in
// front of the wall (a crate, a panel) takes none. It ties the lamp to its wall
// and its pool at the game camera. Look-development tuning (sprint 30, by eye
// on _C_141 and _C_140 at the game camera).
const int XXI_SPILL_ROW = 6;
// Sprint 31: row 7, the half-width of the surface the fixture is mounted on
// (a pillar's shaft; 0 for a wall): what lies behind that surface's plane
// beside it takes the light grazing past its edge -- in its shadow out to
// half-width x (1 + depth behind / the lamp's distance in front of it), lit
// beyond -- and only XXI_SPILL_BEHIND of it, so the spill breaks at a pillar's
// edge instead of running on as one blob over the wall behind.
const int XXI_SPILL_EDGE_ROW = 7;
const float XXI_SPILL_BEHIND = 0.55;
const float XXI_SPILL_UP = 1.8;
const float XXI_SPILL_RADIUS = 1.4;
// The hot ring's radius (metres) and the share of the spill outside it.
const float XXI_SPILL_CORE = 0.3;
const float XXI_SPILL_SPREAD = 0.45;
// Sprint 63: `radius` is a lamp's shape's (XxiLighting `spill_radius`, the table's
// row XXI_SHAPE_ROW); xxi_spill() is the default, XXI_SPILL_RADIUS.
float xxi_spill_radius(vec3 to, vec3 normal, vec4 spill, float edge, float radius) {
	vec3 out_dir = vec3(sin(spill.x), 0.0, cos(spill.x));
	vec3 rel = -to;
	float behind_wall = -dot(rel, out_dir) - spill.w;
	// Either side: many of the level's walls are single faces drawn from both
	// sides whose normal points into the wall; in the thin slab at the
	// fixture's wall the face the light falls on is that wall.
	float facing = smoothstep(0.3, 0.8, abs(dot(normal, out_dir)));
	float depth = smoothstep(-0.06, -0.01, behind_wall) * (1.0 - smoothstep(0.35, 0.6, behind_wall));
	float across = max(abs(dot(rel, vec3(out_dir.z, 0.0, -out_dir.x))) - spill.z, 0.0);
	float up = rel.y > 0.0 ? rel.y * XXI_SPILL_UP : -rel.y;
	float dist = length(vec2(across, up));
	float near = max(1.0 - dist / radius, 0.0);
	// A hot ring right round the housing (the wall a hand's breadth from a bulb
	// takes most of its light) inside the soft spread.
	float hot = 1.0 / (1.0 + dist * dist / (XXI_SPILL_CORE * XXI_SPILL_CORE));
	float behind = smoothstep(0.02, 0.06, behind_wall);
	float past = 1.0;
	if (edge > 0.0) {
		float side_dist = abs(dot(rel, vec3(out_dir.z, 0.0, -out_dir.x)));
		float lit_from = edge * (1.0 + max(behind_wall, 0.0) / max(spill.w, 0.05));
		past = smoothstep(lit_from - 0.03, lit_from + 0.1, side_dist);
	}
	float beside = mix(1.0, past * XXI_SPILL_BEHIND, behind);
	return spill.y * facing * depth * near * near * mix(XXI_SPILL_SPREAD, 1.0, hot) * beside;
}

float xxi_spill(vec3 to, vec3 normal, vec4 spill, float edge) {
	return xxi_spill_radius(to, normal, spill, edge, XXI_SPILL_RADIUS);
}

// Sprint 63: a lamp's shape (XxiLighting `shape`, the table's row XXI_SHAPE_ROW:
// the pool's fall-off exponent -- 0 keeps near^2 (3 - 2 near) --, the real light's
// decay, the spill radius, the wash spread), read for a lamp whose radiance (row
// 2, green) is negative; a lamp without one is drawn exactly as before.
const int XXI_SHAPE_ROW = 8;

// Sprint 217: the map's pools at this point: the floor-level value, fading with the height over
// the floor and weaker on a face that does not look up.
vec3 xxi_map_light(vec3 normal) {
	if (xxi_lightmap_rect.z <= 0.0) {
		return vec3(0.0);
	}
	vec2 map_uv = (world_position.xz - xxi_lightmap_rect.xy) * xxi_lightmap_rect.zw;
	if (map_uv.x < 0.0 || map_uv.y < 0.0 || map_uv.x > 1.0 || map_uv.y > 1.0) {
		return vec3(0.0);
	}
	float h = max(world_position.y - xxi_lightmap_height.x, 0.0);
	float fade = 1.0 / (1.0 + h * h / (xxi_lightmap_height.y * xxi_lightmap_height.y));
	float up = mix(xxi_lightmap_height.z, 1.0, clamp(normal.y, 0.0, 1.0));
	return texture(xxi_lightmap, map_uv).rgb * fade * up;
}

// The level's lamps at this point (XxiLighting's table): a fall-off of
// near^2 * (3 - 2 near) (a hot core, a wide soft pool, an end at the reach:
// two to three cells, then cold)
// to nothing at the radius, a wrapped facing term so a wall turned to the lamp
// takes the pool, times the share the table draws. `flicker` is the nearest
// lamp's own, for its glowing texels. With `shiny`, `spec` gathers every
// lamp's specular on a surface of roughness `rough` and reflectance `f0`.
vec3 xxi_lamp_light(vec3 normal, out float flicker, bool shiny, vec3 eye,
		float rough, vec3 f0, float zone, out vec3 spec) {
	vec3 sum = vec3(0.0);
	spec = vec3(0.0);
	flicker = 1.0;
	float closest = 1.6;
	for (int i = 0; i < XXI_LAMP_LIMIT; i++) {
		if (i >= xxi_lamp_count) {
			break;
		}
		vec4 where = texelFetch(xxi_lamps, ivec2(i, 0), 0);
		vec4 colour = texelFetch(xxi_lamps, ivec2(i, 1), 0);
		vec4 source = texelFetch(xxi_lamps, ivec2(i, 2), 0);
		vec3 to = where.xyz - world_position;
		float dist = max(length(to), 1e-3);
		// A negative radius is a ceiling lamp's pool: reach is measured
		// across the floor, whatever the height it hangs at.
		float radius = abs(where.w);
		float reach_dist = where.w < 0.0 ? length(to.xz) : dist;
		float near = max(1.0 - reach_dist / radius, 0.0);
		// Tuning: the wrap (0.35) lets a lamp just behind a wall's plane
		// still light its face.
		float facing = clamp((dot(normal, to / dist) + 0.35) / 1.35, 0.0, 1.0);
		// Sprint 63: a shaped lamp (negative radiance) reads its shape row.
		bool shaped = source.y < 0.0;
		vec4 shape = shaped ? texelFetch(xxi_lamps, ivec2(i, XXI_SHAPE_ROW), 0) : vec4(0.0);
		if (shaped && shape.x > 0.0) {
			sum += colour.rgb * pow(near, shape.x) * facing * source.z;
		} else {
			sum += colour.rgb * near * near * (3.0 - 2.0 * near) * facing * source.z;
		}
		// Sprint 23: a negative size marks a lamp with a wall wash. Sprint 30: or
		// a modelled fixture's spill (its wash row then may carry no gain).
		if (source.x < 0.0) {
			vec4 wash = texelFetch(xxi_lamps, ivec2(i, XXI_WASH_ROW), 0);
			// Sprint 63: beyond the box a wash lights (`reach` down, its width plus the
			// spread across, XXI_WASH_DEPTH behind) it adds exactly 0: skip it. With
			// `select: view` the table holds far file lamps whose washes cost per pixel.
			float wash_spread = shaped ? shape.w : XXI_WASH_SPREAD;
			float wash_reach = wash.z * (1.0 + wash_spread) + wash.w + XXI_WASH_DEPTH + 0.5;
			if (wash.y > 0.0 && dot(to, to) < wash_reach * wash_reach) {
				if (shaped) {
					sum += colour.rgb * xxi_wash_spread(to, normal, wash, shape.w);
				} else {
					sum += colour.rgb * xxi_wash(to, normal, wash);
				}
			}
			vec4 spill = texelFetch(xxi_lamps, ivec2(i, XXI_SPILL_ROW), 0);
			// Beyond its reach (the radius round its line, the slab behind its
			// wall) a spill adds nothing: skip it.
			if (shaped) {
				float shaped_reach = shape.z + spill.z + abs(spill.w) + 0.6;
				if (spill.y > 0.0 && dot(to, to) < shaped_reach * shaped_reach) {
					sum += colour.rgb * xxi_spill_radius(to, normal, spill,
						texelFetch(xxi_lamps, ivec2(i, XXI_SPILL_EDGE_ROW), 0).r, shape.z);
				}
			} else {
				float spill_reach = XXI_SPILL_RADIUS + spill.z + abs(spill.w) + 0.6;
				if (spill.y > 0.0 && dot(to, to) < spill_reach * spill_reach) {
					sum += colour.rgb * xxi_spill(to, normal, spill,
						texelFetch(xxi_lamps, ivec2(i, XXI_SPILL_EDGE_ROW), 0).r);
				}
			}
			source.x = -source.x;
		}
		source.y = abs(source.y);
		if (shiny) {
			// Pass 3: a warm lamp's highlight ends with its reach (the table's
			// `source.w`, fading from 0.3 of it), so a practical's sheen is
			// not spread over the whole deck as a warm wash.
			// Sprint 19: in a wet zone the window is wider (up to twice as far), so
			// a practical's image shows in the water it was drawn the zone for.
			float warm = colour.r > colour.b ? 1.0 : 0.0;
			float stretch = 1.0 + XXI_ZONE_REACH * zone * warm;
			float window = 1.0 - smoothstep(0.3 * source.w * stretch, source.w * stretch,
				reach_dist);
			// Sprint 19: and brighter in a wet zone (XXI_ZONE_GAIN), for a warm lamp
			// only: the zone was laid for the practicals' and the door light's
			// images; a cold ceiling lamp's would only veil the floor.
			// A cold (ceiling) lamp's image is left out of a zone altogether: seen
			// in the zone's smooth water it was the white blotch at the game camera
			// and, from above, a smoke-like smear (the critic's two defects).
			float kept = 1.0 - zone * (1.0 - warm);
#ifdef XXI_SCENERY
			// Sprint 21, scenery form: a cold (ceiling) lamp's highlight at the
			// entry's own share -- seen on rough paint from 14-20 m up it veils a
			// whole crate cold grey.
			kept *= mix(xxi_grade_spec_cold, 1.0, warm);
#endif
			// Sprint 21: a lamp whose window or zone share is 0 adds exactly 0 --
			// skip its sphere (most warm lamps of the table are beyond their reach).
			if (window * kept > 0.0) {
#ifdef XXI_SCENERY
				spec += xxi_point_specular(to, source.x, colour.rgb * source.y,
					normal, eye, rough, f0) * window * kept;
#else
				spec += xxi_sphere_specular(to, source.x, colour.rgb * source.y,
					normal, eye, rough, f0) * window * (1.0 + XXI_ZONE_GAIN * zone * warm) * kept;
#endif
			}
		}
		if (dist < closest) {
			closest = dist;
			flicker = colour.a;
		}
	}
	sum += xxi_map_light(normal);
	return sum;
}

// The effect lights (weapon fire, explosions) as small bright spheres: their
// highlight on, and their image in, a smooth surface.
vec3 xxi_fx_specular(vec3 n, vec3 eye, float rough, vec3 f0) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < FX_LIGHT_LIMIT; i++) {
		if (i >= fx_light_count) {
			break;
		}
		vec4 where = texelFetch(fx_lights, ivec2(i, 0), 0);
		vec3 colour = texelFetch(fx_lights, ivec2(i, 1), 0).rgb;
		sum += xxi_sphere_specular(where.xyz - world_position, XXI_FX_SIZE,
			colour * XXI_FX_RADIANCE, n, eye, rough, f0);
	}
	return sum;
}

// The sRGB decode and encode, for light() and the XXI path, which
// writes ALBEDO and EMISSION as the renderer decodes them.
vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)),
		step(vec3(0.04045), c));
}

vec3 linear_to_srgb(vec3 c) {
	return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), c));
}

// Sprint 26 (xxi_units): a body's rim -- `n` and `v` in view space, `up` the
// normal's share of the world's up -- strongest on the upward-facing edges.
vec3 xxi_unit_rim(vec3 n, vec3 v, float up) {
	float edge = smoothstep(XXI_UNIT_RIM_FROM, 1.0, 1.0 - clamp(dot(n, v), 0.0, 1.0));
	return XXI_UNIT_RIM * edge * mix(XXI_UNIT_RIM_LOW, 1.0, clamp(up, 0.0, 1.0));
}

// Sprint 26 (xxi_units): `c` scaled so its luma above `knee` eases
// towards `ceiling`; the hue is kept.
vec3 xxi_unit_ease(vec3 c, float knee, float ceiling) {
	float l = dot(c, LUMA_WEIGHTS);
	if (l <= knee) {
		return c;
	}
	float span = ceiling - knee;
	return c * (knee + span * (1.0 - exp(-(l - knee) / span))) / l;
}

// Sprint 26 (xxi_units): the room `room` (luma) filled by `light` (its luma
// `e`) without passing it: `room * (1 - exp(-e / room))`, the hue kept.
vec3 xxi_unit_fill(vec3 light, float room) {
	float e = dot(light, LUMA_WEIGHTS);
	if (e <= 0.0 || room <= 0.0) {
		return vec3(0.0);
	}
	return light * room * (1.0 - exp(-e / room)) / e;
}
#endif

#ifdef TEXTURED
// The mipmapped read, kept inside the face's own rectangle of the atlas.
//
// The level is the one the screen footprint asks for, capped at `max_lod` by
// shrinking the gradients; the sample point is held one texel of that level
// inside the rectangle, so neither the filter nor the mip chain's own
// averaging reaches the neighbouring tile. A rectangle narrower than that
// collapses to its centre.
//
// **Close up, the texels stay square** (2026-10-12, after play): a plain
// bilinear blend across a magnified texel turned a rocket pod's painted
// shading -- a few texels of light and dark -- into a flat smear that only
// the nearest read kept. So the blend between two texels is narrowed to
// SHARP_EDGE of a texel around their edge, never under one screen pixel
// ("sharp bilinear"): magnified, the inside of a texel holds its own colour
// and the step to the next is a short ramp rather than a stair or a smear.
// Where a texel covers a screen pixel or less, the ramp is the whole texel --
// the plain read -- and the mip chain does the work.
const float SHARP_EDGE = 0.35;

vec2 sharpened(vec2 uv, vec2 size) {
	vec2 at = uv * size;
	vec2 seam = floor(at + 0.5);
	vec2 offset = at - seam;
	vec2 ramp = max(fwidth(at), vec2(SHARP_EDGE));
	vec2 sharp = clamp(offset / ramp, -0.5, 0.5);
	return (seam + mix(sharp, offset, step(1.0, ramp))) / size;
}

// `uv` is the face's own coordinate, which the level is chosen from; `sharp`
// is sharpened(uv), which is where the read is made.
vec4 mipmapped(vec2 uv, vec2 sharp) {
	vec2 size = vec2(textureSize(page, 0));
	vec2 gx = dFdx(uv);
	vec2 gy = dFdy(uv);
	float major = max(length(gx * size), length(gy * size));
	float cap = exp2(max_lod) * max(size.x, size.y) / 256.0;
	float shrink = major > cap ? cap / major : 1.0;
	vec2 inset = vec2(max(major * shrink, 1.0)) / size;
	vec2 lo = face_rect.xy + inset;
	vec2 hi = face_rect.zw - inset;
	vec2 middle = (face_rect.xy + face_rect.zw) * 0.5;
	vec2 held = vec2(
		lo.x <= hi.x ? clamp(sharp.x, lo.x, hi.x) : middle.x,
		lo.y <= hi.y ? clamp(sharp.y, lo.y, hi.y) : middle.y);
	return textureGrad(page, held, gx * shrink, gy * shrink);
}

// The engine's own read: the texel `floor(uv * 256)`, both indices wrapping
// mod 256 (docs/31 section 4.6).
vec4 nearest(vec2 uv) {
	ivec2 size = textureSize(page, 0);
	ivec2 at = ivec2(floor(uv * vec2(size)));
	return texelFetch(page, ivec2(
		at.x - size.x * int(floor(float(at.x) / float(size.x))),
		at.y - size.y * int(floor(float(at.y) / float(size.y)))), 0);
}

// **XXI close-up detail** (2026-12-25): a 1997 page magnified many times
// over is soft squares. Where one texel covers several screen pixels, the
// painted edges get local contrast and the surface gets grain and pits lit
// from the upper left, locked to the texels. The mean stays the page's own
// (the mood is not brightened). Nothing changes at a distance or without the
// XXI light.
#ifdef LIT
float xxi_zoom_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// value noise and its slope from one set of four corners: (value, d/dx, d/dy)
vec3 xxi_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = xxi_zoom_hash(i);
	float b = xxi_zoom_hash(i + vec2(1.0, 0.0));
	float c = xxi_zoom_hash(i + vec2(0.0, 1.0));
	float d = xxi_zoom_hash(i + vec2(1.0, 1.0));
	float k = a - b - c + d;
	return vec3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y,
		6.0 * f * (1.0 - f) * (vec2(b - a, c - a) + k * u.yx));
}

vec3 xxi_close_detail(vec2 uv, vec3 colour) {
	vec2 size = vec2(textureSize(page, 0));
	vec2 at = uv * size;
	float px = max(length(dFdx(at)), length(dFdy(at)));
	float amount = 1.0 - smoothstep(0.2, 0.6, px);
	if (amount <= 0.0) {
		return colour;
	}
	// local contrast against the next mip level (the texel's neighbourhood), inside the face
	vec2 lo = face_rect.xy + 1.0 / size;
	vec2 hi = max(face_rect.zw - 1.0 / size, lo);
	vec3 around = textureLod(page, clamp(uv, lo, hi), 1.0).rgb;
	vec3 crisp = clamp(colour + clamp(colour - around, -0.12, 0.12) * 1.3 * amount, 0.0, 1.0);
	// two sizes of detail; a size under about two screen pixels fades out
	float light = 0.0;
	float f = 1.3;
	float strength = 0.65;
	for (int i = 0; i < 2; i++) {
		float shown = 1.0 - smoothstep(0.35, 0.65, f * px);
		vec2 p = at * f + vec2(float(i) * 17.3);
		vec3 n = xxi_noise(p);
		light += shown * strength * (-0.6 * (n.y + n.z) + 0.45 * (n.x - 0.5));
		f *= 2.7;
		strength *= 0.85;
	}
	// bright paint (hazard stripes, pale pillars) takes half: full grain read as speckle there
	float bright = smoothstep(0.22, 0.5, max(colour.r, max(colour.g, colour.b)));
	return clamp(crisp * (1.0 + amount * light * (1.0 - 0.5 * bright)), 0.0, 1.0);
}
#endif

vec4 sample_page(vec2 uv) {
#ifdef XXI_PROP
	// Sprint 22: a wall add-on's own material (XxiProps), tiled in metres: the
	// page is the material's picture, read wrapped with the unwrapped
	// coordinate's gradients (the sampler clamps; no atlas rectangle here).
	return textureGrad(page, fract(uv), dFdx(uv), dFdy(uv));
#else
	if (sampling == 1) {
		return textureLod(page, uv, 0.0);
	}
	if (sampling == 2) {
		vec2 sharp = sharpened(uv, vec2(textureSize(page, 0)));
		vec4 filtered = mipmapped(uv, sharp);
#ifdef MASKED
		// The key from the full-size page: averaged down, a grille's bars
		// fall under the threshold and thin away into the distance.
		// Sky / skyline pages (form_weight 0, MeshBuilder.SKY_PAGES): the mip's
		// colour was averaged with the keyed-out (black) texels around each
		// silhouette, while the key below is the hard full-size one, so the
		// kept edge pixel drew dark: a black aliased outline round every far
		// building. Divide the mip's coverage back out (capped, so the
		// colour never more than doubles) before the hard key is applied.
		// Only under the XXI layer (xxi_light > 0): ENHANCED without it keeps its pixels.
		if (form_weight == 0.0 && xxi_light > 0.0) {
			filtered.rgb = clamp(filtered.rgb / max(filtered.a, 0.5), 0.0, 1.0);
		}
		filtered.a = textureLod(page, sharp, 0.0).a;
#endif
		// Not on sky / skyline pages (form_weight 0).
#ifdef LIT
		// sun_facing_only 0 is a Charisma body: units are left as they were.
		if (xxi_light > 0.0 && form_weight > 0.0 && sun_facing_only > 0.5) {
			filtered.rgb = xxi_close_detail(uv, filtered.rgb);
		}
#endif
		return filtered;
	}
	return nearest(uv);
#endif
}

#ifdef LIT
// How much of `texel` is a lamp: much brighter than the page around it (the
// mean of a 16-texel block on a 256 page, a coarser level of a larger page)
// and bright in itself. XxiLighting.emissive() is the same rule on the CPU.
float xxi_emissive(vec2 uv, vec3 texel) {
	vec2 size = vec2(textureSize(page, 0));
	vec3 around = textureLod(page, uv, 4.0 + log2(max(size.x, size.y) / 256.0)).rgb;
	float value = max(texel.r, max(texel.g, texel.b));
	float level = max(around.r, max(around.g, around.b));
	return smoothstep(0.15, 0.35, value - level) * smoothstep(0.5, 0.8, value);
}

#ifdef XXI_MAT
#include "res://game/shaders/xxi_wet_mask.gdshaderinc"
// A tangent-space normal `ts` (OpenGL: green up the image) of a map read in
// `uv`, in world space, from the face's own derivatives -- so every quad,
// turned or mirrored on the page, gets its own frame (Schueler's cotangent
// frame). The image's v runs down, its green up: hence the minus.
vec3 xxi_uv_normal(vec2 uv, vec3 n_geo, vec3 ts) {
	vec3 dp1 = dFdx(world_position);
	vec3 dp2 = dFdy(world_position);
	vec2 duv1 = dFdx(uv);
	vec2 duv2 = dFdy(uv);
	vec3 dp2perp = cross(dp2, n_geo);
	vec3 dp1perp = cross(n_geo, dp1);
	vec3 t = dp2perp * duv1.x + dp1perp * duv2.x;
	vec3 b = dp2perp * duv1.y + dp1perp * duv2.y;
	float inv = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-30));
	// Sprint 21: `t` and `b` are the gradients of u and v times
	// D = (dp1 x dp2) . n_geo, whose sign is the screen's handedness. On this
	// renderer D is negative on a front face, and the relief came out inside
	// out (a raised brace lit from below; measured on the crates with the
	// XXI_DEBUG_RELIEF view, qa/sprint21/NOTES.md), so the sign is divided out.
	// Sprint 22: the floor (layered form) too -- its seams and rivets read
	// raised where they are cut in (qa/sprint22/NOTES.md); the floor's pixels
	// changed with it, by decision.
	inv *= dot(cross(dp1, dp2), n_geo) < 0.0 ? -1.0 : 1.0;
	return normalize(t * inv * ts.x - b * inv * ts.y + n_geo * ts.z);
}

// A normal map's texel, unpacked, its whole-map tilt `bias` taken out.
vec3 xxi_unpack(vec3 c, vec2 bias) {
	return normalize(vec3((c.xy - bias) * 2.0 - 1.0, c.z * 2.0 - 1.0));
}

// The material's maps, or a neutral value where the entry supplies none (the
// stand-in texel's own: 0.5 is 128/255, the detail roughness 0.6 is 153/255).
vec3 xxi_pg_albedo(vec2 uv) {
#ifdef XXI_HAS_PAGE_ALBEDO
	return texture(xxi_page_albedo, uv).rgb;
#else
	return vec3(1.0);
#endif
}
float xxi_pg_rough(vec2 uv) {
#ifdef XXI_HAS_PAGE_ROUGHNESS_OFFSET
	return texture(xxi_page_rough, uv).r;
#else
	return 128.0 / 255.0;
#endif
}
float xxi_pg_metal(vec2 uv) {
#ifdef XXI_HAS_PAGE_METALNESS_ADD
	return texture(xxi_page_metal, uv).r;
#else
	return 0.0;
#endif
}
float xxi_pg_wear(vec2 uv) {
#ifdef XXI_HAS_PAGE_WEAR
	return texture(xxi_page_wear, uv).r;
#else
	return 0.0;
#endif
}
float xxi_pg_rust(vec2 uv) {
#ifdef XXI_HAS_PAGE_RUST
	return texture(xxi_page_rust, uv).r;
#else
	return 0.0;
#endif
}
float xxi_pg_dirt(vec2 uv) {
#ifdef XXI_HAS_PAGE_DIRT
	return texture(xxi_page_dirt, uv).r;
#else
	return 128.0 / 255.0;
#endif
}
float xxi_pg_damp(vec2 uv) {
#ifdef XXI_HAS_PAGE_DAMP
	return texture(xxi_page_damp, uv).r;
#else
	return 0.0;
#endif
}
float xxi_pg_rim(vec2 uv) {
#ifdef XXI_HAS_PAGE_RIM
	return texture(xxi_page_rim, uv).r;
#else
	return 0.0;
#endif
}
float xxi_pg_depth(vec2 uv) {
#ifdef XXI_HAS_PAGE_DEPTH
	return texture(xxi_page_depth, uv).r;
#else
	return 0.0;
#endif
}
float xxi_pg_ao(vec2 uv) {
#ifdef XXI_HAS_PAGE_AO
	return texture(xxi_page_ao, uv).r;
#else
	return 1.0;
#endif
}
// Sprint 22: the layered form's grey masks packed four to a texture (the
// entry names the pack instead of its maps; XxiMaterials.PACKS): `surface` is
// (roughness_offset, metalness_add, wear, rust), `water` (wet, damp, rim, depth)
// and `grime` (dirt, ao). One read per pack instead of one per map; where the
// entry names the maps one by one (the rounds before r10), the same four values
// come from their own maps, so an unpacked round draws as before.
vec4 xxi_pg_surface(vec2 uv) {
#ifdef XXI_HAS_PAGE_SURFACE
	return texture(xxi_page_surface, uv);
#else
	return vec4(xxi_pg_rough(uv), xxi_pg_metal(uv), xxi_pg_wear(uv), xxi_pg_rust(uv));
#endif
}
// The water pack's red (the wet mask) is read blurred, by xxi_wet_blur(), not here.
vec3 xxi_pg_water(vec2 uv) {
#ifdef XXI_HAS_PAGE_WATER
	return texture(xxi_page_water, uv).gba;
#else
	return vec3(xxi_pg_damp(uv), xxi_pg_rim(uv), xxi_pg_depth(uv));
#endif
}
vec2 xxi_pg_grime(vec2 uv) {
#ifdef XXI_HAS_PAGE_GRIME
	return texture(xxi_page_grime, uv).rg;
#else
	return vec2(xxi_pg_dirt(uv), xxi_pg_ao(uv));
#endif
}
// The page normal in tangent space: flat where the entry has none.
vec3 xxi_pg_normal(vec2 uv) {
#ifdef XXI_HAS_PAGE_NORMAL
	return xxi_unpack(texture(xxi_page_normal, uv).rgb, xxi_page_normal_bias);
#else
	return vec3(0.0, 0.0, 1.0);
#endif
}
float xxi_dt_albedo(vec2 at) {
#ifdef XXI_HAS_DETAIL_ALBEDO
	return texture(xxi_detail_albedo, at).r;
#else
	return 128.0 / 255.0;
#endif
}
float xxi_dt_rough(vec2 at) {
#ifdef XXI_HAS_DETAIL_ROUGHNESS
	return texture(xxi_detail_rough, at).r;
#else
	return 153.0 / 255.0;
#endif
}
float xxi_dt_metal(vec2 at) {
#ifdef XXI_HAS_DETAIL_METALNESS
	return texture(xxi_detail_metal, at).r;
#else
	return 0.0;
#endif
}
vec3 xxi_dt_normal(vec2 at) {
#ifdef XXI_HAS_DETAIL_NORMAL
	return xxi_unpack(texture(xxi_detail_normal, at).rgb, xxi_detail_normal_bias);
#else
	return vec3(0.0, 0.0, 1.0);
#endif
}

#if defined(XXI_VARY) || defined(XXI_HAS_PAGE_HEIGHT) || defined(XXI_SCENERY_ALBEDO)
// Sprint 90, the surface enablers (XxiMaterials, qa/sprint90/NOTES.md). Compiled only for an
// entry that has their data: every other draw is the code before them, token for token.
//
// A page map's read: where (`p`) and the face's own uv gradients there (`gx`, `gy`). A map read
// at a varied or shifted coordinate keeps the face's smooth gradients (turned with the bay), so
// neither a parallax step nor an atlas' edge picks a wrong mip level.
struct XxiAt {
	vec2 p;
	vec2 gx;
	vec2 gy;
};

// xxi_uv_normal()'s frame from the given gradients.
vec3 xxi_grad_normal(XxiAt a, vec3 n_geo, vec3 ts) {
	vec3 dp1 = dFdx(world_position);
	vec3 dp2 = dFdy(world_position);
	vec3 dp2perp = cross(dp2, n_geo);
	vec3 dp1perp = cross(n_geo, dp1);
	vec3 t = dp2perp * a.gx.x + dp1perp * a.gy.x;
	vec3 b = dp2perp * a.gx.y + dp1perp * a.gy.y;
	float inv = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-30));
	inv *= dot(cross(dp1, dp2), n_geo) < 0.0 ? -1.0 : 1.0;
	return normalize(t * inv * ts.x - b * inv * ts.y + n_geo * ts.z);
}

vec3 xxi_pgg_normal(XxiAt a) {
#ifdef XXI_HAS_PAGE_NORMAL
	return xxi_unpack(textureGrad(xxi_page_normal, a.p, a.gx, a.gy).rgb, xxi_page_normal_bias);
#else
	return vec3(0.0, 0.0, 1.0);
#endif
}
#endif

#ifdef XXI_VARY
// The per-bay variation. A face's bay: its own centre -- the point whose page uv is the centre
// of its rectangle, found through the face's own uv-to-world mapping, so every fragment of the
// face (and both triangles of an affine quad) finds the same point, up to a few millimetres of
// rounding -- snapped to a grid of half a bay (xxi_vary.x / 2 metres from xxi_vary_origin),
// with the side it faces. The snap's edges sit XXI_VARY_SNAP of a step off the grid's own
// lines: the game's faces are laid on the fields, so their centres fall on field centres and
// field edges (a 20 m floor quad's centre is a field edge), and a snap there would hand the
// fragments of one face to two bays at random (a speckled face; measured in sprint 90). With
// the default grid (2 m from [-1, -1]) a centre must lie within millimetres of 0.363 m past a
// whole metre to be split. A stable integer hash of the two (no time, no random state: the
// same mission draws the same picture every run) picks the variant, the turn and the offset.
const float XXI_VARY_SNAP = 0.637;
uint xxi_vary_hash(uvec4 k) {
	uint h = (k.x * 0x8DA6B343u) ^ (k.y * 0xD8163841u) ^ (k.z * 0xCB1AB31Fu) ^ (k.w * 0x9E3779B9u);
	h ^= h >> 16u;
	h *= 0x7FEB352Du;
	h ^= h >> 15u;
	h *= 0x846CA68Bu;
	h ^= h >> 16u;
	return h;
}

// The bay's read of a varied map: page uv `p` becomes `a * p + b` -- turned or mirrored about the
// face's rectangle (a quarter turn only where the rectangle is square), moved by the offset, or
// into the variant's quadrant of a 2 x 2 atlas -- and `box` is where an atlas read is held
// (the face's rectangle in that quadrant).
void xxi_vary_bay(vec2 uv, vec3 n_geo, out mat2 a, out vec2 b, out vec4 box) {
	vec2 du1 = dFdx(uv);
	vec2 du2 = dFdy(uv);
	vec3 dp1 = dFdx(world_position);
	vec3 dp2 = dFdy(world_position);
	vec2 c = (face_rect.xy + face_rect.zw) * 0.5;
	vec2 s = abs(face_rect.zw - face_rect.xy) * 0.5;
	vec3 centre = world_position;
#ifdef XXI_RELIEF
	// Sprint 102: a relief piece (XxiRelief) is a lifted or tilted part of its floor face: it takes
	// the bay of that face's own centre, which its vertices carry (a chamfer's own uv-to-world
	// mapping would put the centre metres off the floor, in another bay).
	centre = xxi_relief_centre;
#else
	float det = du1.x * du2.y - du1.y * du2.x;
	if (abs(det) > 1e-24) {
		vec2 d = c - uv;
		centre += dp1 * ((du2.y * d.x - du2.x * d.y) / det) + dp2 * ((du1.x * d.y - du1.y * d.x) / det);
	}
#endif
	ivec3 cell = ivec3(floor((centre - vec3(xxi_vary_origin.x, 0.0, xxi_vary_origin.y)) / (0.5 * xxi_vary.x)
		+ XXI_VARY_SNAP));
	vec3 an = abs(n_geo);
	uint side = an.y >= max(an.x, an.z) ? (n_geo.y > 0.0 ? 0u : 1u)
		: (an.x >= an.z ? (n_geo.x > 0.0 ? 2u : 3u) : (n_geo.z > 0.0 ? 4u : 5u));
	uint h = xxi_vary_hash(uvec4(uint(cell.x), uint(cell.y), uint(cell.z), side));
	uint turn = 0u;
	bool square = abs(s.x - s.y) <= 0.01 * max(s.x, s.y);
	if (xxi_vary.z > 1.5 && square) {
		turn = (h >> 8u) & 7u;
	} else if (xxi_vary.z > 0.5) {
		turn = (h >> 8u) & 3u;
	}
	float fu = (turn & 1u) != 0u ? -1.0 : 1.0;
	float fv = (turn & 2u) != 0u ? -1.0 : 1.0;
	mat2 r = (turn & 4u) != 0u ? mat2(vec2(0.0, fv), vec2(fu, 0.0)) : mat2(vec2(fu, 0.0), vec2(0.0, fv));
	a = r;
	b = c - r * c;
	box = vec4(min(face_rect.xy, face_rect.zw), max(face_rect.xy, face_rect.zw));
	if (xxi_vary.y > 1.5) {
		// `w` -1: the variation left out (`--xxi-off=matvar`), the atlas read as its first variant.
		float k = xxi_vary.w < -0.5 ? 0.0 : float(h % uint(xxi_vary.y));
		vec2 q = vec2(mod(k, 2.0), floor(k / 2.0));
		a = r * 0.5;
		b = (b + q) * 0.5;
		box = (box + q.xyxy) * 0.5;
	} else if (xxi_vary.w > 0.5) {
		b += vec2(float((h >> 16u) & 255u), float(h >> 24u)) / 256.0 * 2.0 * s;
	}
}

// `at` read the bay's way; an atlas read held inside `box` by half a texel and a pixel's footprint.
XxiAt xxi_vary_read(XxiAt at, mat2 a, vec2 b, vec4 box) {
	XxiAt bay = XxiAt(a * at.p + b, a * at.gx, a * at.gy);
	if (xxi_vary.y > 1.5) {
		float inset = xxi_vary_texel + max(length(bay.gx), length(bay.gy));
		vec2 lo = box.xy + inset;
		vec2 hi = box.zw - inset;
		vec2 middle = (box.xy + box.zw) * 0.5;
		bay.p = vec2(lo.x <= hi.x ? clamp(bay.p.x, lo.x, hi.x) : middle.x,
			lo.y <= hi.y ? clamp(bay.p.y, lo.y, hi.y) : middle.y);
	}
	return bay;
}

// Whether the entry varies the map of bit `bit` (XxiMaterials.VARY_LAYERED, VARY_SCENERY).
bool xxi_varies(int bit) {
	return (xxi_vary_maps & bit) != 0;
}
#endif

#ifdef XXI_HAS_PAGE_HEIGHT
// The floor's parallax: the page coordinate the eye sees through `uv`, the plates' height map
// read as relief cut `xxi_parallax.x` metres into the floor (1 the top, which never moves:
// what stands on a plate stays where it is), searched in xxi_parallax.y steps (a few at most)
// and refined between the last two. The shift fades out at grazing angles and with the
// camera's distance (xxi_parallax.z..w metres), and is held to XXI_PARALLAX_SLIDE times the
// depth. Gradients stay the face's own. The numbers: the fade runs from a view 81 deg off the
// floor's normal (N.V 0.15, where a few centimetres of relief would slide whole texels and
// shimmer) to 63 deg (0.45; the game camera looks down at about 35-55 deg off the normal, so
// it sees the full effect); a slide of 1.5 depths is where that fade starts (tan 56 deg),
// so the cap only trims the faded band; a top within 0.002 of 1 (half an 8-bit level) is the
// top; 0.05 keeps the division finite at the horizon (the fade is 0 there); the 1e-24 and
// 1e-6 guards only stop a division by zero on a degenerate face or a flat search step.
// xxi_eye_at is a varying because a helper function cannot read the camera's built-ins.
const int XXI_PARALLAX_STEPS = 4;
const float XXI_PARALLAX_SLIDE = 1.5;
vec2 xxi_parallax_uv(vec2 uv, vec2 gx, vec2 gy, vec3 n_geo, vec3 eye) {
	vec3 dp1 = dFdx(world_position);
	vec3 dp2 = dFdy(world_position);
	vec3 dp2perp = cross(dp2, n_geo);
	vec3 dp1perp = cross(n_geo, dp1);
	float det = dot(dp1, dp2perp);
	float nv = dot(n_geo, eye);
	float fade = smoothstep(0.15, 0.45, nv)
		* (1.0 - smoothstep(xxi_parallax.z, xxi_parallax.w, distance(world_position, xxi_eye_at)));
	if (fade <= 0.0 || abs(det) < 1e-24) {
		return uv;
	}
	float top = 1.0 - textureGrad(xxi_page_height, uv, gx, gy).r;
	if (top <= 0.002) {
		return uv;
	}
	// The world gradients of u and v on the face's plane, and the eye ray's slide along it per
	// metre of depth.
	vec3 grad_u = (dp2perp * gx.x + dp1perp * gy.x) / det;
	vec3 grad_v = (dp2perp * gx.y + dp1perp * gy.y) / det;
	vec3 slide = (n_geo * nv - eye) / max(nv, 0.05);
	slide *= min(1.0, XXI_PARALLAX_SLIDE / max(length(slide), 1e-6));
	vec2 full = vec2(dot(grad_u, slide), dot(grad_v, slide)) * xxi_parallax.x * fade;
	float step_d = 1.0 / xxi_parallax.y;
	float before_d = 0.0;
	float before_gap = top;
	float hit = 1.0;
	for (int i = 1; i <= XXI_PARALLAX_STEPS; i++) {
		if (float(i) > xxi_parallax.y) {
			break;
		}
		float d = step_d * float(i);
		float gap = 1.0 - textureGrad(xxi_page_height, uv + full * d, gx, gy).r - d;
		if (gap <= 0.0) {
			hit = mix(before_d, d, before_gap / max(before_gap - gap, 1e-6));
			break;
		}
		before_d = d;
		before_gap = gap;
	}
	return uv + full * hit;
}
#endif

#ifdef XXI_SCENERY
// Sprint 21: the scenery form's packed masks (r roughness, g occlusion, b wear,
// a dirt), or the neutral texel where the entry has none: mid roughness, open,
// unworn, clean (0.5 is 128/255, as the stand-ins).
vec4 xxi_pg_masks(vec2 uv) {
#ifdef XXI_HAS_PAGE_MASKS
	return texture(xxi_page_masks, uv);
#else
	return vec4(128.0 / 255.0, 1.0, 0.0, 128.0 / 255.0);
#endif
}

// The scenery form at this fragment (a crate: the page's own picture, `picture`,
// linear): the material set's own rules for wear and dirt (as the layered
// form's `combine`), then the entry's grade; the paint is a dielectric, the
// worn spots bare steel (metalness 0.9 x wear), the relief the page normal in
// the face's own frame -- so a face the game turns or mirrors on the page keeps
// the picture's relief. Out: linear albedo, world normal, roughness, metalness
// and the cavity occlusion of the ambient. The maps are read without the
// face-rectangle clamp the picture gets (sample_page): far away their coarse
// mips average a region with its neighbours on the atlas, which a scenery set
// fills with neutral values (flat, mid rough, clean) or the same kind of
// relief (r9: the crates' two regions touch), so the far response fades
// towards neutral instead of borrowing a foreign one. Accepted (sprint 21 audit).
#ifdef XXI_SCENERY_ALBEDO
// Sprint 90: the scenery form's own picture (xxi_scenery_albedo, sRGB as the page): read as the
// page is (mipmapped(): its level capped at `max_lod`, held inside the face's rectangle -- the
// bay's, where the entry varies the albedo), so a new picture keeps to its region of the atlas.
vec3 xxi_scenery_picture(vec2 uv, vec3 n_geo) {
	XxiAt a = XxiAt(uv, dFdx(uv), dFdy(uv));
	vec4 rect = vec4(min(face_rect.xy, face_rect.zw), max(face_rect.xy, face_rect.zw));
#ifdef XXI_VARY
	if (xxi_varies(1)) {
		mat2 va;
		vec2 vb;
		xxi_vary_bay(uv, n_geo, va, vb, rect);
		a = xxi_vary_read(a, va, vb, rect);
	}
#endif
	vec2 size = vec2(textureSize(xxi_scenery_albedo, 0));
	float major = max(length(a.gx * size), length(a.gy * size));
	float cap = exp2(max_lod) * max(size.x, size.y) / 256.0;
	float shrink = major > cap ? cap / major : 1.0;
	vec2 inset = vec2(max(major * shrink, 1.0)) / size;
	vec2 lo = rect.xy + inset;
	vec2 hi = rect.zw - inset;
	vec2 middle = (rect.xy + rect.zw) * 0.5;
	vec2 held = vec2(lo.x <= hi.x ? clamp(a.p.x, lo.x, hi.x) : middle.x,
		lo.y <= hi.y ? clamp(a.p.y, lo.y, hi.y) : middle.y);
	return textureGrad(xxi_scenery_albedo, held, a.gx * shrink, a.gy * shrink).rgb;
}
#endif

void xxi_scenery(vec2 uv, vec3 n_geo, vec3 picture, out vec3 albedo, out vec3 n,
		out float rough, out float metal, out float cavity) {
#ifdef XXI_VARY
	// Sprint 90: the maps the entry varies are read the bay's way (xxi_vary_bay()).
	XxiAt plain = XxiAt(uv, dFdx(uv), dFdy(uv));
	mat2 va;
	vec2 vb;
	vec4 vbox;
	xxi_vary_bay(uv, n_geo, va, vb, vbox);
	XxiAt bay = xxi_vary_read(plain, va, vb, vbox);
	XxiAt at_masks = plain;
	XxiAt at_normal = plain;
	if (xxi_varies(16)) {
		at_masks = bay;
	}
	if (xxi_varies(2)) {
		at_normal = bay;
	}
#ifdef XXI_HAS_PAGE_MASKS
	vec4 masks = textureGrad(xxi_page_masks, at_masks.p, at_masks.gx, at_masks.gy);
#else
	vec4 masks = xxi_pg_masks(uv);
#endif
#else
	vec4 masks = xxi_pg_masks(uv);
#endif
	float wear = masks.b;
	albedo = mix(picture, picture * 1.6 + 0.05, 0.7 * wear);
	albedo *= 0.75 + 0.5 * masks.a;
	albedo = xxi_grade_albedo(albedo);
	float plate = clamp(masks.r - 0.30 * wear, 0.03, 1.0);
	rough = mix(xxi_grade_rough_dry.x, xxi_grade_rough_dry.y, plate);
	// Relief that the mip chain averages away (a crate seen from across the
	// hall) shortens the filtered normal: that spread of normals becomes
	// roughness, so distant bevels do not sparkle or shimmer and their
	// highlight broadens and dims instead of staying a hard line. Toksvig
	// (2005) in GGX's alpha (Karis 2014): variance = (1 - |n|) / |n|,
	// alpha^2 += 2 variance. |n| is measured with the map's whole tilt taken
	// out (as xxi_unpack() does) and with 0.004 of dead zone: an 8-bit unit
	// normal's own length is 1 +- 0.004, which is no spread.
#ifdef XXI_HAS_PAGE_NORMAL
#ifdef XXI_VARY
	vec3 raw = textureGrad(xxi_page_normal, at_normal.p, at_normal.gx, at_normal.gy).rgb;
#else
	vec3 raw = texture(xxi_page_normal, uv).rgb;
#endif
	vec3 filtered = vec3((raw.xy - xxi_page_normal_bias) * 2.0 - 1.0, raw.z * 2.0 - 1.0);
	float len = clamp(length(filtered) + 0.004, 1e-3, 1.0);
	float alpha = rough * rough;
	rough = min(sqrt(sqrt(alpha * alpha + 2.0 * (1.0 - len) / len)), 1.0);
#endif
	metal = 0.9 * wear;
#ifdef XXI_PROP
	// Sprint 23: an add-on's grime towards its foot (its grade's grime_*, by its
	// height over the floor, UV2): darker, browner, rougher and no bare steel at
	// the floor, gone `grime_height` up; the material's own dirt mask breaks the
	// edge up by a third of that height, and the same mask read stretched 12
	// times down the face (u x 2, v / 12: the add-on's v runs down an upright
	// face) runs it up and down in streaks. Look-development tuning (by eye on
	// _C_141's pillars at the game camera; critic, round 1: "streaks, oil, dirt
	// at the base"): the brown cast, the edge and the streaks' reach.
	if (xxi_prop_grime_height > 0.0) {
		float streak = xxi_pg_masks(vec2(uv.x * 2.0, uv.y / 12.0)).a;
		float above = xxi_prop_height + (masks.a - 0.5) * 0.35 * xxi_prop_grime_height
			- (streak - 0.5) * 0.6 * xxi_prop_grime_height;
		float grime = 1.0 - smoothstep(0.0, xxi_prop_grime_height, above);
		grime *= sqrt(grime);
		albedo *= (1.0 - xxi_prop_grime_dark * grime) * mix(vec3(1.0), vec3(1.04, 0.9, 0.74), grime);
		rough = mix(rough, 1.0, xxi_prop_grime_rough * grime);
		metal *= 1.0 - grime;
	}
#endif
	cavity = masks.g;
#ifdef XXI_VARY
	n = xxi_grad_normal(at_normal, n_geo, xxi_pgg_normal(at_normal));
#else
	n = xxi_uv_normal(uv, n_geo, xxi_pg_normal(uv));
#endif
}
#endif

// The layered material at this fragment, by the material set's `combine`
// rules (round r4): linear albedo, world normal, roughness, metalness, the
// standing water share and the cavity occlusion of the ambient. Sprint 81:
// `pool_rim` the meniscus of --xxi-fx blood drawn formed (0 without it).
void xxi_layers(vec2 uv, vec3 n_geo, vec3 eye, out vec3 albedo, out vec3 n, out float rough,
		out float metal, out float wet, out float cavity, out float zone, out float pool_gloss,
		out float pool_rim) {
	vec2 at = (world_position.xz - xxi_detail_origin) / xxi_detail_period;
#if defined(XXI_VARY) || defined(XXI_HAS_PAGE_HEIGHT)
	// Sprint 90: the page maps read where the parallax shifts them (the water, the detail layer
	// and the picture stay where they are), and those the entry varies the bay's way.
	XxiAt plain = XxiAt(uv, dFdx(uv), dFdy(uv));
#ifdef XXI_HAS_PAGE_HEIGHT
	plain.p = xxi_parallax_uv(uv, plain.gx, plain.gy, n_geo, eye);
#endif
	XxiAt at_albedo = plain;
	XxiAt at_normal = plain;
	XxiAt at_surface = plain;
	XxiAt at_grime = plain;
#ifdef XXI_VARY
	mat2 va;
	vec2 vb;
	vec4 vbox;
	xxi_vary_bay(uv, n_geo, va, vb, vbox);
	XxiAt bay = xxi_vary_read(plain, va, vb, vbox);
	if (xxi_varies(1)) {
		at_albedo = bay;
	}
	if (xxi_varies(2)) {
		at_normal = bay;
	}
	if (xxi_varies(4)) {
		at_surface = bay;
	}
	if (xxi_varies(8)) {
		at_grime = bay;
	}
#endif
#ifdef XXI_HAS_PAGE_ALBEDO
	albedo = srgb_to_linear(textureGrad(xxi_page_albedo, at_albedo.p, at_albedo.gx, at_albedo.gy).rgb)
		* xxi_dt_albedo(at) * 2.0;
#else
	albedo = srgb_to_linear(xxi_pg_albedo(uv))
		* xxi_dt_albedo(at) * 2.0;
#endif
#ifdef XXI_HAS_PAGE_SURFACE
	vec4 surface = textureGrad(xxi_page_surface, at_surface.p, at_surface.gx, at_surface.gy);
#else
	vec4 surface = xxi_pg_surface(uv);
#endif
	vec3 water = xxi_pg_water(uv);
#ifdef XXI_HAS_PAGE_GRIME
	vec2 grime = textureGrad(xxi_page_grime, at_grime.p, at_grime.gx, at_grime.gy).rg;
#else
	vec2 grime = xxi_pg_grime(uv);
#endif
#else
	albedo = srgb_to_linear(xxi_pg_albedo(uv))
		* xxi_dt_albedo(at) * 2.0;
	vec4 surface = xxi_pg_surface(uv);
	vec3 water = xxi_pg_water(uv);
	vec2 grime = xxi_pg_grime(uv);
#endif
	rough = clamp(xxi_dt_rough(at)
		+ surface.r - 0.5, 0.03, 1.0);
	metal = clamp(xxi_dt_metal(at) + surface.g,
		0.0, 1.0);
	float wear = surface.b;
	float rust = surface.a;
	float dirt = grime.r;
	float damp = water.r;
	float rim = water.g;
	float depth = water.b;
#if defined(XXI_HAS_PAGE_WATER)
	float blurred = xxi_wet_blur(xxi_page_water, uv);
	wet = xxi_wet_share(blurred);
	float edge = xxi_wet_edge(blurred);
#elif defined(XXI_HAS_PAGE_WET)
	float blurred = xxi_wet_blur(xxi_page_wet, uv);
	wet = xxi_wet_share(blurred);
	float edge = xxi_wet_edge(blurred);
#else
	wet = 0.0;
	float edge = 0.0;
#endif
	// Sprint 19: the mission's wet zones, joined to the puddle mask.
	// Only a floor takes it: a wall or a crate face inside a zone's box stays dry.
	zone = xxi_zone_share(world_position.xz) * smoothstep(0.7, 0.95, n_geo.y);
	wet = max(wet, zone);
	cavity = grime.g;
	albedo = mix(albedo, albedo * 1.6 + 0.05, 0.7 * wear);
	rough -= 0.30 * wear;
	metal = max(metal, 0.9 * wear);
	albedo = mix(albedo, vec3(0.25, 0.10, 0.04), rust);
	rough = mix(rough, 0.8, rust);
	metal *= 1.0 - rust;
	albedo *= 0.75 + 0.5 * dirt;
	albedo *= (1.0 - 0.28 * damp) * (1.0 - 0.5 * rim);
	rough *= 1.0 - 0.5 * damp;
	albedo *= 1.0 - 0.35 * wet - 0.25 * depth;
	// Pass 3: dark cold steel, a darker wet edge, and the two roughnesses.
	albedo = xxi_grade_albedo(albedo);
	albedo *= 1.0 - xxi_grade_edge_dark * edge;
	// Sprint 25: --xxi-fx blood lying in the floor (xxi_fx_pools.gdshaderinc): its own albedo over the graded
	// deck, and while it is fresh the floor's water response (roughness, reflectance, flat surface), so the
	// lamps' streaks and the reflection pass take it as they take a puddle. Nothing without the layer.
	pool_gloss = 0.0;
	pool_rim = 0.0;
	if (xxi_fx_pool_count > 0) {
		float pool_thick;
		vec3 pool_tint;
		float pool_wet;
		float pool_dry;
		float pool_core = 0.0;
		float pool_edge = 0.0;
		float pool;
		// Sprint 81: the formed copy only while the table holds a formed mark (XxiFx writes the flag).
		if (texelFetch(xxi_fx_pools, ivec2(0, 3), 0).w > 0.5) {
			pool = xxi_fx_pool_formed(world_position.xz, pool_thick, pool_tint, pool_wet, pool_dry, pool_core,
				pool_edge) * smoothstep(0.7, 0.95, n_geo.y);
		} else {
			pool = xxi_fx_pool(world_position.xz, pool_thick, pool_tint, pool_wet, pool_dry)
				* smoothstep(0.7, 0.95, n_geo.y);
		}
		if (pool > 0.0) {
			albedo = mix(albedo, xxi_pool_albedo(albedo, pool_tint, pool_thick, pool_dry), pool);
			metal *= 1.0 - pool;
			wet = max(wet, pool * pool_wet);
			pool_gloss = pool * pool_wet;
		}
		if (pool_core > 0.0 || pool_edge > 0.0) {
			// Sprint 81: a formed mark's heart darker, and its meniscus, glossier while it is fresh (the scene's
			// fragment adds its light). Both 0 for a mark that is not formed: nothing here runs.
			float floor_up = smoothstep(0.7, 0.95, n_geo.y);
			albedo *= 1.0 - XXI_POOL_FORM_CORE * pool_core * pool;
			pool_rim = pool_edge * floor_up * mix(XXI_POOL_RIM_DRY, 1.0, pool_wet);
		}
	}
	float plate = clamp(rough, 0.0, 1.0);
	rough = mix(mix(xxi_grade_rough_dry.x, xxi_grade_rough_dry.y, plate),
		mix(xxi_grade_rough_wet.x, xxi_grade_rough_wet.y, plate), wet);
	metal *= 1.0 - wet;
	// The page normal in the face's own frame, the detail normal in the
	// world's (tangent +X, bitangent +Z: green up the image is +Z), joined
	// UDN-style about the floor's up.
#if defined(XXI_VARY) || defined(XXI_HAS_PAGE_HEIGHT)
	vec3 n_page = xxi_grad_normal(at_normal, n_geo, xxi_pgg_normal(at_normal));
#else
	vec3 n_page = xxi_uv_normal(uv, n_geo, xxi_pg_normal(uv));
#endif
	vec3 d = xxi_dt_normal(at);
	n = normalize(vec3(n_page.x + d.x, n_page.y * d.z, n_page.z + d.y));
	// Water is flat but for a ripple stretched along the line of sight (the
	// grain's slope along it), so a lamp's image runs up the screen as a streak.
	vec3 along = normalize(vec3(eye.x, 0.0, eye.z) + vec3(1e-4));
	float ripple = dot(d.xy, vec2(along.x, along.z));
	vec3 n_water = normalize(n_geo + along * ripple * XXI_STREAK);
	n = normalize(mix(n, n_water, wet));
	if (pool_gloss > 0.0) {
		// Sprint 25: a pool's surface is flat but for a slow swell, so a lamp is a few tight glints.
		vec2 swell = vec2(xxi_value_noise(world_position.xz * XXI_POOL_SWELL_FREQ),
			xxi_value_noise(world_position.xz * XXI_POOL_SWELL_FREQ + 9.0)) - 0.5;
		n = normalize(mix(n, normalize(n_geo + vec3(swell.x, 0.0, swell.y) * XXI_POOL_SWELL), pool_gloss));
	}
	}
#endif
#endif
#endif

#if defined(XXI_FROST) && defined(LIT)
// Sprint 156 r7 (XxiScenery spec `frost`, presentation only): hoarfrost by the WORLD normal. Only a variant that
// XxiScenery builds (this source with XXI_FROST defined in front) has any of it, so every other draw compiles as before.
// A face turned up (its geometric normal against the world's up) takes a thick matte white rime, a side keeps its own
// material; the cover is broken by a soft noise and its surface by small crystal facets (a cell pattern on the ground
// plane, each cell its own tilt and brightness), with a few glints. Colours in linear light.
// x: amount (0..1), y/z: the up-facing cos where the cover starts / is full, w: patchiness (0 = an even blanket).
uniform vec4 xxi_frost = vec4(1.0, 0.55, 0.85, 0.5);
uniform vec3 xxi_frost_color = vec3(0.78, 0.82, 0.86);
// x: breakup cycles per metre, y: crystal cells per metre, z: crystal tilt, w: crystal brightness spread.
uniform vec4 xxi_frost_shape = vec4(0.9, 9.0, 0.35, 0.18);
// x: roughness under the frost, y: what is left of the specular, z: the frost's own glow (a sky fill), w: glints.
uniform vec4 xxi_frost_finish = vec4(0.92, 0.15, 0.0, 0.0);
// How much of a floor (the layered form) is covered: under one, only the densest patches.
uniform float xxi_frost_floor = 1.0;
// The drifts' relief: the patch noise's slope tilts the frost's normal (soft mounds the lights and the sky fill model).
uniform float xxi_frost_relief = 0.0;
// x: how much wider every patch edge fades (soft, not a stencilled cut-out), y: a faint film the floor keeps between the
// patches (a share of the cover on the whole up-facing face).
uniform vec2 xxi_frost_soft = vec2(0.0, 0.0);
// The rime's lip over a top edge: x the metres it reaches down a side from `xxi_frost_top` (the mesh's top in world metres,
// set per mesh by XxiScenery; 0 m = none), its reach broken by the patch noise.
uniform vec2 xxi_frost_lip = vec2(0.0, 0.0);
uniform float xxi_frost_top = 0.0;
// A floor's standing water frozen (0..1): pale, smooth ice instead of the dark mirror, before the frost lies on it.
uniform float xxi_frost_ice = 0.0;

float xxi_frost_hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec2 xxi_frost_hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float xxi_frost_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(xxi_frost_hash3(i), xxi_frost_hash3(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(xxi_frost_hash3(i + vec3(0.0, 1.0, 0.0)), xxi_frost_hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(xxi_frost_hash3(i + vec3(0.0, 0.0, 1.0)), xxi_frost_hash3(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(xxi_frost_hash3(i + vec3(0.0, 1.0, 1.0)), xxi_frost_hash3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// The nearest crystal cell of `p` (cells per unit): its random pair and the distance to its centre.
vec3 xxi_frost_cell(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float best = 8.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = xxi_frost_hash2(i + o);
			vec2 d = o + h - f;
			float dd = dot(d, d);
			if (dd < best) {
				best = dd;
				id = h;
			}
		}
	}
	return vec3(id, sqrt(best));
}

// The frost at this fragment laid on the material: `n_geo` the face's world normal, `n` the material's (world),
// `albedo` linear. `spec_keep` scales the specular, `glow` is linear light to add. Returns the cover (0..1).
float xxi_frost_apply(vec3 n_geo, vec3 eye, float share, inout vec3 albedo, inout vec3 n, inout float rough,
		inout float metal, inout float cavity, out float spec_keep, out vec3 glow) {
	vec3 p = world_position;
	float cover = smoothstep(xxi_frost.y, xxi_frost.z, n_geo.y);
	// Three octaves: the drifts, their lobes, and a fine fray that breaks every patch edge into feathery rime.
	// The fray fades to its mean where it is finer than a few pixels (no stair-stepped, shimmering patch edges).
	float fray_fine = 1.0 - smoothstep(0.15, 0.5, length(fwidth(p)) * xxi_frost_shape.x * 9.0);
	float patches = xxi_frost_noise(p * xxi_frost_shape.x) * 0.55
		+ xxi_frost_noise(p * xxi_frost_shape.x * 2.7 + 17.0) * 0.3
		+ mix(0.5, xxi_frost_noise(p * xxi_frost_shape.x * 9.0 + 41.0), fray_fine) * 0.15;
	// A share under one (a floor) thins the cover by patches, never into an even film: the threshold rises.
	// (share at most one and the widening never negative: the smoothstep's edges stay in order)
	float rest = 1.0 - clamp(share, 0.0, 1.0);
	float rise = rest * 0.45;
	float widen = max(xxi_frost_soft.x, 0.0);
	float up = cover;
	cover *= mix(1.0, smoothstep(0.30 + rise - widen, 0.62 + rise + widen, patches), max(xxi_frost.w, rest));
	cover = max(cover, up * xxi_frost_soft.y);
	if (xxi_frost_lip.x > 0.0) {
		// A side face (not a floor, not an underside) under the mesh's top: the rime hangs over the edge.
		float side = 1.0 - smoothstep(0.35, 0.6, abs(n_geo.y));
		float below = xxi_frost_top - p.y;
		float reach = xxi_frost_lip.x * (0.35 + 1.1 * patches);
		cover = max(cover, side * (1.0 - smoothstep(0.0, reach, below)) * step(-0.05, below));
	}
	cover = clamp(cover * xxi_frost.x, 0.0, 1.0);
	// The crystal cells and their fade-out with distance, taken outside the branch below (screen derivatives are
	// undefined where only part of a pixel quad takes the branch: a patch's edge).
	vec2 q = p.xz * xxi_frost_shape.y;
	// Crystals finer than a pixel or two are averaged out instead of shimmering.
	float fine = 1.0 - smoothstep(0.35, 1.0, length(fwidth(q)));
	spec_keep = 1.0;
	glow = vec3(0.0);
	if (cover > 0.0) {
		vec3 cell = xxi_frost_cell(q);
		vec2 tilt = (cell.xy - 0.5) * 2.0 * xxi_frost_shape.z * fine;
		vec2 slope = vec2(0.0);
		if (xxi_frost_relief > 0.0) {
			float e = 0.18 / xxi_frost_shape.x;
			slope = vec2(xxi_frost_noise((p + vec3(e, 0.0, 0.0)) * xxi_frost_shape.x)
				- xxi_frost_noise((p - vec3(e, 0.0, 0.0)) * xxi_frost_shape.x),
				xxi_frost_noise((p + vec3(0.0, 0.0, e)) * xxi_frost_shape.x)
				- xxi_frost_noise((p - vec3(0.0, 0.0, e)) * xxi_frost_shape.x)) * xxi_frost_relief;
		}
		vec3 n_crystal = normalize(n_geo + vec3(tilt.x - slope.x, 0.0, tilt.y - slope.y));
		float facet = 1.0 + (cell.x - 0.5) * 2.0 * xxi_frost_shape.w * fine
			- 0.5 * xxi_frost_shape.w * smoothstep(0.35, 0.75, cell.z) * fine;
		// Thin where it thins out: the edge of a patch lets the material show through as a grey film.
		float thick = smoothstep(0.0, 0.7, cover);
		// Uneven drifts: the patch noise shades the rime's value a little, the crystals finer still.
		vec3 rime = xxi_frost_color * facet * mix(0.7, 1.0, thick) * (0.86 + 0.28 * patches);
		albedo = mix(albedo, rime, cover);
		// Even a thin film fills the material's pits and scratches and dulls its bare metal (a metal's dark diffuse
		// would print through the rime as dark dashes): those go under well before the colour does.
		float fill = smoothstep(0.0, 0.4, cover);
		n = normalize(mix(n, n_crystal, fill));
		rough = mix(rough, xxi_frost_finish.x, cover);
		metal = mix(metal, 0.0, fill);
		cavity = mix(cavity, 1.0, fill);
		spec_keep = mix(1.0, xxi_frost_finish.y, cover);
		// The sky fill comes from above: a mound's flank facing away takes less of it.
		float sky = clamp(n_crystal.y, 0.0, 1.0);
		glow = rime * xxi_frost_finish.z * cover * sky * sky;
		if (xxi_frost_finish.w > 0.0) {
			// A few cells catch the eye: a glint where the cell's facet mirrors the camera towards the sky.
			float pick = step(0.93, cell.y) * fine;
			float mirror = pow(clamp(dot(reflect(-eye, n_crystal), vec3(0.0, 1.0, 0.0)), 0.0, 1.0), 24.0);
			glow += vec3(xxi_frost_finish.w * pick * mirror * thick * cover);
		}
	}
	return cover;
}
// The normal light() reads under the frost (the sun's pass: its shadow lookup and the face's turn from the sun go by
// it): on a face turned up, the face's own -- not the crystals' tilts (they flipped whole drifts in and out of the shadow
// map's acne) and not the material's relief (even a trace of it printed every pit through the rime as a dark dash, the
// shadow lookup flipping with it). A side keeps its relief.
vec3 xxi_frost_light_normal(vec3 n_material, vec3 n_geo, float cover) {
	float flatten = max(smoothstep(0.0, 0.4, cover), smoothstep(xxi_frost.y, xxi_frost.z, n_geo.y));
	return normalize(mix(n_material, n_geo, flatten));
}
#endif

// Readability (XxiReadability): the share of this chunk's fragments dropped, as a dither, while it stands between
// the camera and the selected unit. 0 everywhere else (a private material copy sets it); the renderer is
// gl_compatibility, which ignores GeometryInstance3D.transparency.
uniform float xxi_wall_fade : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (xxi_wall_fade > 0.0) {
		float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (dither < xxi_wall_fade) {
			discard;
		}
	}
#ifdef TEXTURED
	vec4 texel = sample_page(UV);
	ALBEDO = texel.rgb;
#ifdef MASKED
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
#ifdef TRANSLUCENT
	ALPHA = texel.a;
#endif
#else
	ALBEDO = COLOR.rgb;
#ifdef TRANSLUCENT
	ALPHA = COLOR.a;
#endif
#endif
#ifdef LIT
	if (xxi_light > 0.0 && shadow_strength > 0.0) {
		// The page is lit by light() as the dim ambient; what the lamps, the
		// effects and the glowing texels add rides in EMISSION.
		float flicker;
		vec3 spec;
		vec3 normal = normalize(world_normal);
		vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - world_position);
		float haze = XXI_HAZE_MAX * smoothstep(XXI_HAZE_NEAR, XXI_HAZE_FAR,
			-VERTEX.z) * sun_facing_only;
#ifdef XXI_MAT
#ifdef XXI_SCENERY
		// Sprint 21, the scenery form: the page's own picture lit per pixel
		// through its relief -- the lamps' pools as the page form takes them
		// (the dark lifted for the lamps, XXI_PAGE_LIFT), every lamp's and
		// effect light's specular, the dim hall mirrored by what is smooth and
		// bare, the lamp texels' glow and the entry's emission as the page form.
		vec3 picture = srgb_to_linear(ALBEDO);
#ifdef XXI_SCENERY_ALBEDO
		// Sprint 90: the entry's own picture in place of the page's (which the look-off draws keep).
		picture = srgb_to_linear(xxi_scenery_picture(UV, normal));
#endif
		vec3 albedo;
		vec3 n;
		float rough;
		float metal;
		float cavity;
		xxi_scenery(UV, normal, picture, albedo, n, rough, metal, cavity);
#ifdef XXI_FROST
		// light() reads its own normal under the frost (xxi_frost_light_normal), not the crystals'.
		vec3 frost_n_light = n;
		float frost_keep;
		vec3 frost_glow;
		float frost_cover = xxi_frost_apply(normal, eye, 1.0, albedo, n, rough, metal, cavity, frost_keep, frost_glow);
		frost_n_light = xxi_frost_light_normal(frost_n_light, normal, frost_cover);
#endif
		xxi_cavity = cavity;
		vec3 f0 = mix(vec3(0.04), xxi_grade_metal_f0, metal);
		vec3 diffuse = albedo * (1.0 - metal);
		vec3 lamps = xxi_lamp_light(n, flicker, true, eye, rough, f0, 0.0, spec);
		spec += xxi_fx_specular(n, eye, rough, f0);
		spec *= xxi_grade_spec_gain;
#ifdef XXI_FROST
		spec *= frost_keep;
#endif
		spec = spec * XXI_SPEC_MAX / (vec3(XXI_SPEC_MAX) + spec);
		vec3 r = reflect(-eye, n);
		vec3 fresnel = f0 + (1.0 - f0) * pow(1.0 - clamp(dot(n, eye), 0.0, 1.0), 5.0);
		vec3 mirrored = mix(xxi_grade_env_low, xxi_grade_env_high, clamp(r.y, 0.0, 1.0)) * fresnel
			* (1.0 - rough) * (1.0 - rough);
#ifdef XXI_PROP
		// Sprint 22: a wall add-on's material has no lamp texels.
		float glow = 0.0;
#else
		float glow = xxi_emissive(UV, ALBEDO) * form_weight * sun_facing_only * flicker;
#endif
#ifdef XXI_HAS_PAGE_EMISSIVE
		glow = 0.0;
#endif
#ifdef XXI_SCENERY_ALBEDO
		// Sprint 90: the page's lamp texels are not the new picture's (its lights are an emissive mask).
		glow = 0.0;
#endif
		float dark = 1.0 - smoothstep(0.05, 0.4, dot(diffuse, LUMA_WEIGHTS));
		vec3 seen = (diffuse * (1.0 + (XXI_PAGE_LIFT - 1.0) * dark
			* mix(XXI_BODY_LIFT, 1.0, sun_facing_only)) + XXI_LIT_FLOOR) * xxi_grade_lamp_lift;
		vec3 added = seen * (lamps + effect_light() * XXI_FX_GAIN) + spec + mirrored * cavity
			+ picture * glow * XXI_GLOW_GAIN + xxi_emission(UV, picture);
#ifdef XXI_FROST
		added += frost_glow;
#endif
		xxi_stored = linear_to_srgb(diffuse * (1.0 - haze));
		ALBEDO = linear_to_srgb(seen * (1.0 - haze));
		EMISSION = linear_to_srgb(added * (1.0 - haze) + xxi_haze_colour * haze);
#ifdef XXI_FROST
		NORMAL = normalize((VIEW_MATRIX * vec4(frost_n_light, 0.0)).xyz);
#else
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
#endif
#ifdef XXI_DEBUG_RELIEF
		// Sprint 21 check (qa/sprint21/NOTES.md): the relief's tilt towards the
		// screen's right in red, its left in green.
		float tilt = dot(n - normal, normalize(INV_VIEW_MATRIX[0].xyz));
		ALBEDO = vec3(0.0);
		EMISSION = vec3(max(tilt, 0.0), max(-tilt, 0.0), 0.0) * 4.0;
#endif
#else
		// The material, lit: the lamps' pools on its diffuse colour, every
		// lamp's and every effect light's specular (their image in water),
		// the dim hall mirrored by what is smooth, and its own glow.
		vec3 albedo;
		vec3 n;
		float rough;
		float metal;
		float wet;
		float cavity;
		float zone;
		float pool_gloss;
		float pool_rim;
		xxi_layers(UV, normal, eye, albedo, n, rough, metal, wet, cavity, zone, pool_gloss, pool_rim);
#ifdef XXI_FROST
		vec3 frost_n_light = n;
		float ice = wet * xxi_frost_ice;
		albedo = mix(albedo, xxi_frost_color * 0.88, ice);
		rough = mix(rough, 0.3, ice);
		n = normalize(mix(n, normal, ice));
		wet *= 1.0 - xxi_frost_ice;
		float frost_keep;
		vec3 frost_glow;
		float frost_cover = xxi_frost_apply(normal, eye, xxi_frost_floor, albedo, n, rough, metal, cavity,
			frost_keep, frost_glow);
		wet *= 1.0 - frost_cover;
		pool_gloss *= 1.0 - frost_cover;
		frost_n_light = xxi_frost_light_normal(frost_n_light, normal, frost_cover);
#endif
		xxi_cavity = cavity;
#ifdef XXI_RELIEF_SHEEN
		// Sprint 102 (B): each plate its own finish -- some duller, some smoother -- grime packed in
		// its seam and its edge worn to a polish just inside it, so the lamps' and the hall's images
		// run along the seams; the dry plate only (water already mirrors).
		float edge_m = min(min(xxi_relief_plate.x, xxi_relief_plate.z - xxi_relief_plate.x),
			min(xxi_relief_plate.y, xxi_relief_plate.w - xxi_relief_plate.y));
		float dry = 1.0 - wet;
		rough = clamp(rough * (1.0 + xxi_relief_sheen.w * (xxi_relief_draw * 2.0 - 1.0) * dry), 0.03, 1.0);
		// smoothstep is undefined for equal edges: a seam of 0 m (no grime) is a hair-wide one.
		float seam = max(xxi_relief_sheen.z, 1e-4);
		float packed = (1.0 - smoothstep(0.0, seam, edge_m)) * dry;
		float polish = (1.0 - smoothstep(seam, seam + max(xxi_relief_sheen.x, 1e-4), edge_m))
			* dry * (1.0 - packed);
		rough = mix(rough, min(rough, xxi_relief_sheen.y), polish);
		rough = mix(rough, max(rough, XXI_RELIEF_GRIME_ROUGH), packed);
		albedo *= 1.0 - XXI_RELIEF_GRIME * packed;
#endif
		vec3 f0 = mix(mix(vec3(0.04), albedo, metal), vec3(xxi_grade_water_f0), wet);
		vec3 diffuse = albedo * (1.0 - metal);
		// The lamps' images in water are drawn as through a faint ripple
		// (xxi_grade_ripple): a long broken streak, not a pin-point disc.
		float glint = mix(rough, max(rough, xxi_grade_ripple), wet);
		if (pool_gloss > 0.0) {
			// Sprint 25: fresh --xxi-fx blood: a dark liquid's low reflectance and a tight gloss.
			f0 = mix(f0, vec3(XXI_POOL_F0), pool_gloss);
			glint = mix(glint, XXI_POOL_ROUGH, pool_gloss);
		}
		vec3 lamps = xxi_lamp_light(n, flicker, true, eye, glint, f0, zone, spec);
		spec += xxi_fx_specular(n, eye, glint, f0);
#ifdef XXI_FROST
		spec *= frost_keep;
#endif
		spec = spec * XXI_SPEC_MAX / (vec3(XXI_SPEC_MAX) + spec);
		// The hall mirrored: darker towards the floor, the cold of the
		// high hall above, sharp only where the surface is smooth.
		vec3 r = reflect(-eye, n);
		vec3 fresnel = f0 + (1.0 - f0) * pow(1.0 - clamp(dot(n, eye), 0.0, 1.0), 5.0);
		vec3 mirrored = mix(xxi_grade_env_low, xxi_grade_env_high, clamp(r.y, 0.0, 1.0)) * fresnel
			* (1.0 - rough) * (1.0 - rough);
		vec3 added = diffuse * (lamps * xxi_grade_lamp_lift + effect_light() * XXI_FX_GAIN) + spec
			+ mirrored * xxi_cavity;
#ifdef XXI_FROST
		added += frost_glow;
#endif
#ifdef XXI_HAS_PAGE_EMISSIVE
		// Sprint 18: the entry's emissive mask, added after the lighting.
		added += xxi_emission(UV, albedo);
#endif
		// The ambient keeps the graded albedo (xxi_stored); the real lights, which
		// light() multiplies by ALBEDO, see it lifted.
		xxi_stored = linear_to_srgb(diffuse * (1.0 - haze));
		ALBEDO = linear_to_srgb(diffuse * xxi_grade_lamp_lift * (1.0 - haze));
		EMISSION = linear_to_srgb(added * (1.0 - haze) + xxi_haze_colour * haze);
		if (pool_rim > 0.0) {
			// Sprint 81: a formed blood mark's meniscus catches the hall's cold -- a thin line that outlines the
			// stain on a dark floor. Added to the finished emission and reading nothing of the lighting above (with
			// the lamps' light in it, or added to `added`, the shader compiled differently and the picture without
			// any formed mark moved by one level in a few pixels: qa/sprint81/NOTES.md).
			vec3 rim_light = xxi_grade_env_high * XXI_POOL_RIM_ENV * pool_rim * (1.0 - haze);
			EMISSION = linear_to_srgb(srgb_to_linear(EMISSION) + rim_light);
		}
		// light() reads the material's normal: the shadowed lamps and the
		// sun's pass (the ambient) fall on its relief.
#ifdef XXI_FROST
		NORMAL = normalize((VIEW_MATRIX * vec4(frost_n_light, 0.0)).xyz);
#else
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
#endif
#ifdef XXI_DEBUG_RELIEF
		// Sprint 22 check of the floor's frame (qa/sprint22/NOTES.md): as the
		// scenery form's view, the page relief only (no detail layer, no water).
		float tilt = dot(xxi_uv_normal(UV, normal, xxi_pg_normal(UV)) - normal,
			normalize(INV_VIEW_MATRIX[0].xyz));
		ALBEDO = vec3(0.0);
		EMISSION = vec3(max(tilt, 0.0), max(-tilt, 0.0), 0.0) * 4.0;
#endif
#endif
#else
		vec3 lamps = xxi_lamp_light(normal, flicker, false, eye, 1.0, vec3(0.0), 0.0, spec);
		float glow = 0.0;
#ifdef TEXTURED
		glow = xxi_emissive(UV, ALBEDO) * form_weight * sun_facing_only * flicker;
#ifdef XXI_HAS_PAGE_EMISSIVE
		// Sprint 19: a page with an emissive mask lights its slits from the mask
		// alone (colour, gain and the sharper read are the entry's): the lamp-texel
		// glow, blurred by its mip level and three times the picture, is left out.
		glow = 0.0;
#endif
#endif
		// Gains in linear light, encoded for the renderer's own decode.
		vec3 base = srgb_to_linear(ALBEDO);
#ifdef XXI_GRADE
		// Sprint 18: the page's picture kept, graded by its entry (the glow
		// above was decided from the picture as it is).
		vec3 picture = base;
		base = xxi_grade_albedo(base);
#endif
		// Light falls on the page lifted by XXI_LIT_FLOOR: the 1997 pages bake
		// their darkness in, and a lamp on a near-black floor showed nothing.
		// Pass 3: scenery's dark pages are lifted further (XXI_PAGE_LIFT, fading
		// out by a mid grey), for the lamps and the real lights alike, so a
		// crate takes a pool as the floor does; the ambient keeps the page's own.
		float dark = 1.0 - smoothstep(0.05, 0.4, dot(base, LUMA_WEIGHTS));
#ifdef XXI_FROST
		// Sprint 156 r7: the page's own picture under the frost (no relief, no specular in this form).
		vec3 frost_n = normal;
		float frost_rough = 1.0;
		float frost_metal = 0.0;
		float frost_cavity = 1.0;
		float frost_keep;
		vec3 frost_glow;
		xxi_frost_apply(normal, eye, 1.0, base, frost_n, frost_rough, frost_metal, frost_cavity, frost_keep,
			frost_glow);
		dark = 1.0 - smoothstep(0.05, 0.4, dot(base, LUMA_WEIGHTS));
#endif
		vec3 seen = base * (1.0 + (XXI_PAGE_LIFT - 1.0) * dark
			* mix(XXI_BODY_LIFT, 1.0, sun_facing_only)) + XXI_LIT_FLOOR;
#ifdef XXI_GRADE
		// The lamp texels keep their own strength (the picture's, not the graded
		// wall's): the grade darkens the wall, not its lit panes.
		vec3 added = seen * (lamps + effect_light() * XXI_FX_GAIN)
			+ picture * glow * XXI_GLOW_GAIN + xxi_emission(UV, picture);
#else
		vec3 added = seen * (lamps + effect_light() * XXI_FX_GAIN)
			+ base * glow * XXI_GLOW_GAIN;
#endif
#ifdef XXI_FROST
		added += frost_glow;
#endif
		xxi_stored = linear_to_srgb(base * (1.0 - haze));
		ALBEDO = linear_to_srgb(seen * (1.0 - haze));
		EMISSION = linear_to_srgb(added * (1.0 - haze) + xxi_haze_colour * haze);
		if (xxi_units > 0.0 && sun_facing_only < 0.5) {
			// Sprint 26: the shoulders (see xxi_units), in linear light, on a pale
			// page only (its darkest channel, XXI_UNIT_PALE): a saturated faction
			// red keeps its own range -- eased, it went pink and flat (critic,
			// round 2).
			vec3 unit_lit = srgb_to_linear(ALBEDO);
			float pale = smoothstep(XXI_UNIT_PALE.x, XXI_UNIT_PALE.y, min(base.r, min(base.g, base.b)));
			vec3 unit_page = mix(unit_lit, xxi_unit_ease(unit_lit, XXI_UNIT_VALUE_KNEE, XXI_UNIT_VALUE_CEILING),
				pale);
			ALBEDO = linear_to_srgb(unit_page);
			vec3 unit_stored = srgb_to_linear(xxi_stored);
			xxi_stored = linear_to_srgb(mix(unit_stored, xxi_unit_ease(unit_stored, XXI_UNIT_VALUE_KNEE,
				XXI_UNIT_VALUE_CEILING), pale));
			EMISSION = mix(EMISSION, xxi_unit_fill(EMISSION, XXI_UNIT_SHOWN_CEILING
				- dot(linear_to_srgb(unit_page * XXI_UNIT_LIGHT_TYPICAL), LUMA_WEIGHTS)), pale);
			// The rim, laid on the picture (EMISSION adds as written): a cool edge on
			// the upward silhouette, less of it on a pale page that has no room.
			vec3 view_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
			vec3 view_normal = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
			EMISSION += xxi_unit_rim(view_normal, VIEW, dot(view_normal, view_up))
				* mix(1.0, XXI_UNIT_RIM_PALE, dot(ALBEDO, LUMA_WEIGHTS));
		}
#endif
	} else {
		// The page already holds the original's light; the effects' is laid on
		// it as a gain, so a black texel stays black.
		ALBEDO *= vec3(1.0) + effect_light();
		EMISSION = shadow_strength > 0.0 ? vec3(0.0) : ALBEDO;
	}
#endif
}

#ifdef LIT
// Called only while a light is in the scene -- SunShadow's, or the fill a
// world of its own carries -- and then the whole colour comes from here.
//
// **The Compatibility renderer lights in linear light and stores sRGB.**
// light() sees ALBEDO decoded -- the page's `c` arrives as dec(c) -- and what
// the sun's pass adds is stored as enc(dec(c) * diffuse); a diffuse of 1.0
// gives the page back exactly (measured on `_C_141`, 2026-10-12: a diffuse
// of 0.5 alone turns a stored 80 into 56 and 40 into 26). So a share held
// back in EMISSION does not come back -- EMISSION * 0.55 plus a diffuse of
// 0.45 drew mid-tones brighter than the page -- and the factor `f` the shadow
// leaves is turned into the diffuse that stores `c * f`: dec(c * f) / dec(c),
// with `c` re-encoded from ALBEDO. An earlier cut divided by dec(ALBEDO),
// decoding twice; measured with `f` forced to 0.5 it stored about 0.68 of
// the page instead of half, and its share was read off linear light.
//
// **Only a face turned to the sun takes a shadow.** A face turned away is not
// darkened at all: the first cut shaded it as its own shadow, and a whole wall
// facing the camera and not the sun went dark and lost its painted detail
// (`_C_166`, 2026-10-12). What stays is the shadow cast on floors, roofs and
// ledges; `receive` fades it out towards grazing angles, where the map's own
// self-shadowing would otherwise show as acne.
//
// **Nothing while no sun is up.** fragment() then paints the colour as
// EMISSION, and a light that still reaches the face -- the upgrade screen's
// SunFill, which its own world keeps for the enhanced preset -- must not add
// it a second time: it drew that soldier a fifth brighter under the original
// preset.
//
// No `return` here: Godot refuses one in the light processor, and the
// variant then fails to compile -- which the headless suites never see.
void light() {
	if (shadow_strength > 0.0) {
		if (xxi_light > 0.0 && !LIGHT_IS_DIRECTIONAL) {
			// XxiLighting's real lights -- the shadowed lamps, the beacon,
			// weapon fire: a wrapped diffuse on the page. LIGHT_COLOR carries
			// PI.
			float facing = clamp((dot(NORMAL, LIGHT) + 0.3) / 1.3, 0.0, 1.0);
			if (xxi_units > 0.0 && sun_facing_only < 0.5) {
				// Sprint 26: what one real lamp gives a body eases into a
				// shoulder (see xxi_units). Per light: the Compatibility
				// renderer draws these lights in passes of their own, so the
				// sum is never seen here.
				DIFFUSE_LIGHT += xxi_unit_ease(LIGHT_COLOR / PI * ATTENUATION * facing * XXI_UNIT_LAMP_SHARE,
					XXI_UNIT_LIGHT_KNEE, XXI_UNIT_LIGHT_CEILING);
			} else {
			DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * facing;
			}
		} else {
			float receive = mix(1.0,
				smoothstep(SUN_FACING_FROM, SUN_FACING_FULL, dot(NORMAL, LIGHT)),
				sun_facing_only);
			vec3 stored = xxi_light > 0.0 ? xxi_stored : linear_to_srgb(ALBEDO);
			float f = 1.0 - shadow_share(stored) * receive * (1.0 - ATTENUATION);
			if (hd_form > 0.0) {
				// How far the face turns from the sun, against a floor's turn:
				// 0 for a floor or a face tilted to the sun, 1 for an
				// underside. The fragment's NORMAL, the one `receive` reads;
				// the sun's height is LIGHT against the world's up, seen from
				// the camera.
				float sun_up = dot((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, LIGHT);
				float turn = clamp((sun_up - dot(NORMAL, LIGHT)) / (1.0 + sun_up),
					0.0, 1.0);
				f *= 1.0 - hd_form * form_weight * FORM_DEPTH * turn
					* sun_facing_only;
			}
			if (xxi_light > 0.0) {
				// The XXI ambient: the sun's pass dimmed and cooled, its
				// shadow kept; bodies keep more, with a rim towards the camera.
				vec3 ambient = mix(XXI_BODY_AMBIENT, XXI_AMBIENT, sun_facing_only);
#ifdef XXI_MAT
				ambient = xxi_grade_ambient * xxi_cavity;
#else
#ifdef XXI_GRADE
				ambient = mix(XXI_BODY_AMBIENT, xxi_grade_ambient, sun_facing_only);
#endif
#endif
				float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0)
					* (1.0 - sun_facing_only);
				if (xxi_tone_fill > 0.0) {
					// A scenery face gets a flat fill, shadow and page alike (the factor on ALBEDO that gives it back, decoded
					// because the sun's pass is stored encoded); a body a share of its own albedo.
					vec3 fill = srgb_to_linear(vec3(xxi_tone_fill));
					DIFFUSE_LIGHT += sun_facing_only < 0.5 ? fill * XXI_TONE_BODY_FILL
						: fill / max(ALBEDO, vec3(LINEAR_FLOOR));
				}
				if (xxi_units > 0.0 && sun_facing_only < 0.5) {
					// Sprint 26: a body's hemisphere and rim (see xxi_units).
					float up = dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
					vec3 unit_ambient = mix(XXI_UNIT_GROUND, XXI_UNIT_SKY, up * 0.5 + 0.5);
					DIFFUSE_LIGHT += (f >= 1.0 ? vec3(1.0)
						: srgb_to_linear(stored * f) / max(ALBEDO, vec3(LINEAR_FLOOR)))
						* unit_ambient;
				} else {
				DIFFUSE_LIGHT += (f >= 1.0 ? vec3(1.0)
					: srgb_to_linear(stored * f) / max(ALBEDO, vec3(LINEAR_FLOOR)))
					* ambient + XXI_RIM * rim;
				}
			// Lit -- most of the picture: the diffuse that stores the colour
			// itself, with no conversion to pay for.
			} else if (f >= 1.0) {
				DIFFUSE_LIGHT += vec3(1.0);
			} else {
				DIFFUSE_LIGHT += srgb_to_linear(stored * f)
					/ max(ALBEDO, vec3(LINEAR_FLOOR));
			}
		}
	}
}
#endif
