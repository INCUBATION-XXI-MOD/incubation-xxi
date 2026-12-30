class_name XxiLighting
extends Node3D

## The XXI lighting prototype (Sprints 16-17, look development): a mission lit
## by the things in it. Opt-in with `--xxi-light`, drawn only under the
## *enhanced* preset, and presentation only -- nothing here enters a save, the
## canonical hash or the gameplay RNG; its clock is the frame's own delta.
##
## **The lamps come from the level, not from a hand.** Every scenery face is
## scanned once for lamp texels -- [method emissive_mask], the rule the scene
## shader's `xxi_emissive` applies per pixel: much brighter than the page
## around it and bright in itself -- and for additive (`0x1C`) faces, which
## are the original's own light cones and glows. Emitting area is clustered
## into lamps. Saturated lamps are signals and keep their colour (the reddest
## becomes a rotating beacon); the pale ones are practicals and take their
## colour from [constant LIGHT_DESIGN] by the page they glow on. A mission's
## light file (`<hd>/lights/<mission>.json`, [method read_light_file]) may add
## practicals where the level has a fixture but no lamp texels near the play.
## The [constant SHADOWED] fixtures nearest the ground the camera looks at take
## real shadow-casting lights (a cone under an overhead lamp); the
## [constant TABLE_LIMIT] lamps nearest it (sprint 63, a file's `select: view`: the
## lamps that light the view, [method choose_table]) go into the `xxi_lamps` table the
## shader reads for pools without shadows and for every lamp's specular. Every
## [constant FLICKER_EVERY]th lamp fails now and then. Faces whose page has a
## material set draw with it ([XxiMaterials]).
##
## **What the renderer is not asked for** (the Compatibility renderer has
## none of it): SSAO -- [constant AO_SHADER] is a pass of our own on the
## depth buffer, drawn before the overlays -- volumetric fog, decals and
## baked GI.

## A completed pre-draw pass has handed the camera back to the mission.
signal sweep_camera_restored

const ARG: String = "--xxi-light"
const GLOBAL_SWITCH: StringName = &"xxi_light"
const GLOBAL_TABLE: StringName = &"xxi_lamps"
const GLOBAL_COUNT: StringName = &"xxi_lamp_count"
## The shader's `XXI_LAMP_LIMIT`.
const TABLE_LIMIT: int = 32
## The table's rows: position and reach, colour and flicker, the source, the two
## rows of the wet zones (Sprint 19), the lamps' wall washes (Sprint 23), the
## modelled fixtures' wall spills (Sprint 30), their mounting surfaces'
## half-widths (Sprint 31) and the lamps' shapes (Sprint 63).
const TABLE_ROWS: int = 9
## Sprint 23: a lamp's wall wash ([member Lamp.wash]), its column of this row:
## (the wall normal's heading atan2(out.x, out.z), gain, reach, width); the
## shader reads it only for a lamp whose source size (row 2, red) is negative.
const WASH_ROW: int = 5
## Sprint 30: a modelled wall fixture's spill ([member Lamp.spill],
## [method XxiFixtures.spill]), its column of this row: (its wall's heading,
## gain, half-length, the fixture's wall plane behind the lamp); read for a lamp
## marked by a negative size (as a wash is), drawn only where the gain is over 0.
const SPILL_ROW: int = 6
## Sprint 31: its mounting surface's half-width ([member Lamp.spill_edge]; 0: a
## wall, no edge), red of this row, read with the spill row.
const SPILL_EDGE_ROW: int = 7
## Sprint 63 (qa/sprint63/NOTES.md): a lamp's light-file `shape` ([method
## read_shape], [member Lamp.shape]), its column of this row: (the pool's
## fall-off exponent, 0 for the default curve; the real light's decay; the
## modelled fixture's spill radius; the wash's spread). The shader reads it only
## for a lamp marked by a negative radiance (row 2, green), so a lamp without a
## `shape` is drawn exactly as before.
const SHAPE_ROW: int = 8
## Sprint 63: a `shape`'s keys, their defaults (today's picture: the pool's
## near^2 (3 - 2 near), the shadowed omni's attenuation, the shader's
## XXI_SPILL_RADIUS and XXI_WASH_SPREAD) and limits. `falloff` replaces the
## pool's curve by near^falloff (1 a cone, 2 a soft peak, higher a tight core);
## `decay` is the real light's distance attenuation (lower: a flatter near field,
## so a wall or a pipe right under the lamp no longer blows out); `spill_radius`
## caps the modelled fixture's spill round its housing, metres; `spill_gain`
## scales that spill (load only, no shader row); `wash_spread` how far the wash
## opens per metre down the wall (lower: a narrower, softer band, not a wedge).
const SHAPE_KEYS: Array[String] = ["falloff", "decay", "spill_radius", "spill_gain", "wash_spread"]
const SHAPE_LIMITS: Dictionary = {"falloff": [0.5, 6.0], "decay": [0.0, 3.0], "spill_radius": [0.2, 3.0],
	"spill_gain": [0.0, 2.0], "wash_spread": [0.0, 1.5]}
## The shadowed omni's attenuation (look pass 3) and the shader's spill radius and
## wash spread (scene.gdshaderinc XXI_SPILL_RADIUS, XXI_WASH_SPREAD): a shape's
## defaults.
const REAL_DECAY: float = 1.6
const SHAPE_SPILL_RADIUS: float = 1.4
const SHAPE_WASH_SPREAD: float = 0.35
## Sprint 63: a light file's `select` -- how the [constant TABLE_LIMIT] lamps of
## the shader's table are chosen. `nearest` (the default; every file before
## sprint 63): the lamps nearest the ground the camera looks at, again each time
## it moves [constant REASSIGN_METRES]. `view` ([method choose_table]): the lamps
## whose light reaches the floor the camera sees, the shadowed ones first, then
## by how much of the picture each lights ([method view_weight]; a lamp of the
## file counts [constant SELECT_ADDED] times a found one), a lamp already in the
## table [constant SELECT_KEEP] times more (hysteresis); re-chosen when the eye
## moves [constant SELECT_METRES] or turns [constant SELECT_TURN] (the dot of
## the old and new view directions under it); a lamp that comes in or goes out
## fades over [constant SELECT_FADE] seconds, except after a cut (the eye or
## the looked-at ground jumps [constant SELECT_CUT] metres in a frame).
const SELECT_KEY: String = "select"
const SELECT_NEAREST: String = "nearest"
const SELECT_VIEW: String = "view"
const SELECT_ADDED: float = 4.0
const SELECT_KEEP: float = 1.5
const SELECT_METRES: float = 0.5
const SELECT_TURN: float = 0.9995
const SELECT_FADE: float = 0.3
const SELECT_CUT: float = 4.0
## The view's floor footprint ends this far along a ray that meets the floor
## late or never (as [method _looked_at] clamps), metres.
const SELECT_FAR: float = 60.0
## Sprint 217: a light file's `haze` (three numbers 0..1, linear) and the shader's default colour.
const HAZE_KEY: String = "haze"
const HAZE_DEFAULT: Vector3 = Vector3(0.012, 0.024, 0.045)
## Sprint 223: a light file's `far_light` (true/false): the per-world switch of the sprint 217 far-field light (the light map
## and the props' lamp-table pass). Absent or false: the mission is drawn exactly as without them.
const FAR_LIGHT_KEY: String = "far_light"
## Sprint 223: a light file's `table_limit` (a whole number, 1..[constant TABLE_LIMIT]): how many of the level's lamps the shader's
## table draws at once. Every table lamp costs every pixel of a scenery-form surface (its specular), so a mission with a light map
## (`far_light`) may keep fewer: the lamps the table lets go join the map (those the map takes: not the beacon, shaped, shadowed or washed added lamps, which are dropped
## beyond the limit; without `far_light` there is no map at all). Absent: [constant TABLE_LIMIT].
const TABLE_LIMIT_KEY: String = "table_limit"
## Sprint 64b (qa/sprint64/NOTES.md, 64b): a light file's `found` -- `{"gain", "cold",
## "warm"}`, each 0..[constant FOUND_GAIN_MAX], default 1 -- scales the strength of
## the level's own lamps ([method apply_found]: found, not signals) independently of
## the file's lamps: `gain` all of them, `cold` the cold ones (more blue than red)
## and `warm` the rest, on top. Without the key nothing changes.
const FOUND_KEY: String = "found"
const FOUND_KEYS: Array[String] = ["gain", "cold", "warm"]
const FOUND_GAIN_MAX: float = 2.0
## Sprint 64b: a file lamp with `shadow_first` (and `shadow`) takes a real shadowed
## light before the lamps nearer the looked-at ground when its own horizontal
## distance to that ground is at most this, metres ([method shadow_order]).
const SHADOW_FIRST_METRES: float = 8.0
## A wash's limits: the gain (times the lamp's own strength), how far down the
## wall it reaches and its half-width at the lamp, metres.
const WASH_GAIN_MAX: float = 8.0
const WASH_REACH_MIN: float = 0.2
const WASH_REACH_MAX: float = 12.0
const WASH_WIDTH_MIN: float = 0.05
const WASH_WIDTH_MAX: float = 4.0
## A wash needs a wall to lie on: the lamp's `out` within this of horizontal
## (its y at most this, as a unit vector's).
const WASH_OUT_TILT: float = 0.5
const WASH_KEYS: Array[String] = ["gain", "reach", "width"]
## Sprint 19: the mission's wet zones ride in the same texture, rows 3 and 4,
## one column each: (centre x, centre z, size x, size z) and (strength, soft
## edge, 0, 0). A strength of 0 is an empty column. The shader reads them in
## xxi_wet_mask.gdshaderinc.
const ZONE_ROW: int = 3
const ZONE_LIMIT: int = 8
## The zone count is the red of row ZONE_ROW + 1 in this column (the table's last,
## which no zone uses): the shader skips the zones when it is 0.
const ZONE_COUNT_COLUMN: int = 31
## A zone's largest size, metres (a 20 x 20 map's floor is 40 m across).
const ZONE_SIZE_MAX: float = 40.0
## Sprint 24: a zone's centre within this of the origin on each axis (it was
## ZONE_SIZE_MAX, which refused zones on the far half of a 30 x 30 map, 60 m).
const ZONE_CENTRE_MAX: float = 400.0
## Sprint 24: an added lamp's `intensity` over 0 and at most this, its
## `colour`'s components 0..COLOUR_MAX (the hand-made _C_141 file: 0.3-5.6 and
## 0..1).
const INTENSITY_MAX: float = 16.0
const COLOUR_MAX: float = 4.0
## Sprint 24: the key a generated light file carries (xxi_lightgen.py), a
## string; read by nobody here, but a file whose key is not a string is told.
const GENERATED_KEY: String = "generated"
const SHADOWED: int = 3
## The shadowed lights move to new fixtures once the view has moved this far.
const REASSIGN_METRES: float = 3.0
const FLICKER_EVERY: int = 4
## The darkest [method flicker] goes: a drop-out (0.18) at the brown-out's
## low (0.7).
const FLICKER_LOW: float = 0.18 * 0.7
## Sprint 263: the limits of a pack's `flicker` ([method read_flicker]).
const FLICKER_RATE_MAX: float = 30.0
const FLICKER_SEED_MAX: float = 1000000.0
const AO_SHADER: String = "res://game/shaders/xxi_ao.gdshader"
## An added practical's fixture ([method _add_fixture]): a housing, its lit
## face and the beam's cone below it, metres. Look-development values.
const CONE_SHADER: String = "res://game/shaders/xxi_cone.gdshader"
## A bulkhead lamp (look pass 3): a backplate on the wall, a bracket arm out
## of it, a hood over the lamp, and the lamp itself -- a small hot core (radius
## GLASS_RADIUS, HDR so it blooms) inside a soft halo of HALO_RADIUS, 2.9 times
## the core's, a billboard. The lamp's centre stands WALL_OFFSET off the wall
## (the light file's `at`). Metres.
const PLATE_SIZE: Vector3 = Vector3(0.30, 0.30, 0.05)
const PLATE_COLOUR: Color = Color(0.05, 0.05, 0.055)
const WALL_OFFSET: float = 0.21
const ARM_SIZE: Vector3 = Vector3(0.05, 0.05, 0.12)
const HOOD_TOP: float = 0.035
const HOOD_FOOT: float = 0.10
const HOOD_HEIGHT: float = 0.09
## How far the hood leans back over the wall (degrees from the vertical) and
## how far it sits above the core.
const HOOD_LEAN: float = 55.0
const HOOD_LIFT: float = 0.06
const GLASS_RADIUS: float = 0.07
const GLASS_GAIN: float = 9.0
const HALO_RADIUS: float = 0.2
const HALO_SHADER: String = "res://game/shaders/xxi_halo.gdshader"
## Sprint 29: the halo's strength round a modelled fixture's lens (the shader's
## own default, 1.6, is for the bare glass dome). Look development, by eye.
const MODEL_HALO: float = 1.3
## Sprint 30: a modelled fixture's halo is a disc of MODEL_HALO_RADIUS with the
## fall-off power MODEL_HALO_FALLOFF (the shader's, 2 for the glass dome): the
## same bright centre held over a few more pixels at the game camera. Look
## development, by eye on _C_141.
const MODEL_HALO_RADIUS: float = 0.42
## Sprint 30: a modelled fixture's lens centre relative to its lamp (the
## fixture node), kept on the model node for the halo.
const LENS_META: StringName = &"xxi_lens_at"
const MODEL_HALO_FALLOFF: float = 2.4
## Sprint 30: and grows with the eye's distance (the halo shader's `far_grow`,
## `far_gain`): at the game camera up to this much larger and stronger, so the
## lamp holds its glow on screen; close up it stays the disc above.
const MODEL_HALO_FAR_GROW: float = 0.8
const MODEL_HALO_FAR_GAIN: float = 1.4
const CONE_HEIGHT: float = 3.0
const CONE_FOOT: float = 1.4
## Pages are scanned at this size; the shader's 16-texel block is one cell of
## the [constant AROUND] grid.
const SCAN: int = 256
const AROUND: int = 16
## Emitting texels are summed per BUCKET x BUCKET block for the face query.
const BUCKET: int = 8
## A texel brighter than this (0..255, any channel) is worth testing.
const BRIGHT_FLOOR: int = 128
## A face whose uv box spans more mask blocks than this is skipped (a
## runaway tiling).
const MAX_FACE_CELLS: float = 16384.0
## Emitters closer than this merge into one lamp, metres.
const CLUSTER_METRES: float = 1.8
## Emitting area below this, m^2, is a speck, not a lamp.
const MIN_POWER: float = 0.01
## How far off its face a lamp stands, metres.
const STAND_OFF: float = 0.35
## Additive faces count at this share of their texels' brightness.
const ADD_WEIGHT: float = 0.5
## The light design (mood row A: cold ambient, warm practicals): the colour a
## pale lamp gives, by the page it glows on; [constant PRACTICAL] for a page
## not listed. A signal (saturation over [constant ACCENT_SATURATION]) keeps
## its own colour, so the red lamps stay red. Look-development values.
const PRACTICAL: Color = Color(1.0, 0.66, 0.36)
const LIGHT_DESIGN: Dictionary = {
	# The ceiling's lamp panels, 20 m up: cold high-bay white, so the hall's
	# own light stays cold and warm comes only from the practicals.
	"haldach": Color(0.72, 0.84, 1.0),
	# Lit panes and wall strips: a paler, cooler warm, so they read as
	# windows, not as lamps.
	"hall1": Color(1.0, 0.78, 0.52),
	"wall": Color(1.0, 0.72, 0.45),
}
## A lamp's source radius per square root of its emitting area, and the
## bounds, metres.
const SIZE_PER_ROOT_POWER: float = 0.56
const SIZE_MIN: float = 0.08
const SIZE_MAX: float = 0.5
## The specular's radiance per unit of intensity is this over the source's
## area: the pools are drawn, not inverse-square, so the specular takes the
## irradiance a pool's intensity means at about 5 m (5^2 / PI), and a small
## source is as much brighter as it is smaller -- which is what makes its image
## in water a bright point and its highlight on dry plate a soft one.
const LAMP_RADIANCE: float = 8.0
## The mission's own light file: `<hd>/lights/<mission>.json`.
const LIGHTS_DIR: String = "lights"
## `--xxi-lights=DIR`: the folder of the tracked light files (`<mission>.json`),
## read before `<hd>/lights/`.
const LIGHTS_ARG: String = "--xxi-lights="
const LIGHTS_SCHEMA: String = "xxi.lights/1"
## Weapon fire: the brightest effect light, as a shadowed light.
const FIRE_GAIN: float = 9.0
const FIRE_DECAY: float = 0.55
## Sprint 31: the first shot of a fight stalled 0.2-0.37 s (qa/sprint31/NOTES.md):
## the weapon-fire light is the first shadowed omni most of the scene's
## materials meet, and its light-pass and shadow variants were compiled the
## frame it first shone. For FIRE_WARM_FRAMES frames once the look is shown, the
## light stands FIRE_WARM_LIFT over the looked-at ground at FIRE_WARM_RANGE and
## the faintest FIRE_WARM_ENERGY, so those variants compile then, during the
## load's own frames. `--xxi-off=warmup` (or `fire`) leaves it out.
const FIRE_WARM_FRAMES: int = 2
## Sprint 31: the shader warm-up's board ([method _warm_shaders]): frames, the
## most materials it shows, how far ahead of the camera, a speck's size and the
## lights' energy (metres).
const WARM_FRAMES: int = 2
## The local lights the warm-up's board is shown under, one set for WARM_FRAMES each (bits: 1 the plain omni, 2 the
## plain spot, 4 the shadowed omni, 8 the shadowed spot). The GL renderer compiles another variant for each set that
## reaches a mesh, and the shot camera's first frames met them: 60-145 ms stalls in the first fight on a new install.
const WARM_LIGHT_SETS: Array[int] = [15, 0, 1, 2, 3, 8, 9, 10, 11]
const WARM_LIMIT: int = 512
## Frames the load cover is shown, the 3-D pass off, before the board is built: the compile frame takes tens of
## seconds on a new install, and without them the screen kept the previous picture all that time.
const WARM_COVER_FRAMES: int = 2
## The camera's far plane while the board's specks are shown one a frame: past the board (WARM_AHEAD), short of the
## level, so each frame compiles that speck's shader only and the cover's bar can move between them.
const WARM_FAR: float = WARM_AHEAD + 1.0
## The load cover's step bar and the line under it, in interface units.
const BAR_SIZE: Vector2 = Vector2(200.0, 6.0)
const COVER_NOTE: String = "The first load takes longer. Later ones are quick."
const WARM_AHEAD: float = 2.0
const WARM_SIZE: float = 0.001
const WARM_ENERGY: float = 0.001
const WARM_VARIANTS: Array[String] = [MeshBuilder.VARIANT_OPAQUE, MeshBuilder.VARIANT_MASKED,
	MeshBuilder.VARIANT_MASKED_DOUBLE, MeshBuilder.VARIANT_ADD, MeshBuilder.VARIANT_SUB,
	MeshBuilder.VARIANT_FLAT, MeshBuilder.VARIANT_FLAT_BLEND]
## Phase 4a: the pre-draw pass ([method _sweep_begin]). `--xxi-off=sweep` (or `warmup`) leaves it out.
const OFF_SWEEP: String = "sweep"
const SWEEP_GRID_METRES: float = 14.0
const SWEEP_MAX_VIEWS: int = 16
## The load cover's words, in interface units (the 640x480 canvas), when the face is not a bitmap with its own size.
const COVER_TEXT_SIZE: int = 16
const FIRE_WARM_RANGE: float = 14.0
const FIRE_WARM_LIFT: float = 1.5
const FIRE_WARM_ENERGY: float = 0.001
const BEACON_TURNS_PER_SECOND: float = 0.8
## A lamp more saturated than this, and red (hue within SIGNAL_HUE of 0), is
## a signal light (an accent).
const ACCENT_SATURATION: float = 0.6
const SIGNAL_HUE: float = 0.06
## A lamp this far above the floor hangs overhead (ceiling or high on a
## wall) and lays a pool on the floor below, metres.
const CEILING_METRES: float = 3.5
## The radius of a ceiling lamp's pool on the floor, metres.
const POOL_METRES: float = 4.5
## Look pass 3: a warm lamp more than CEILING_METRES up a wall spills only this
## far across the floor, metres, and at this share of its intensity.
const WARM_POOL_METRES: float = 3.0
const WARM_POOL_GAIN: float = 0.45
## Look pass 3: a warm lamp's specular reaches this many times its pool's
## reach, and a cold (ceiling) lamp's this far, metres.
const SPEC_REACH: float = 1.0
const COLD_SPEC_METRES: float = 60.0
## Shadowed lights' energy per unit of lamp intensity.
const LIGHT_ENERGY: float = 1.2
## Sprint 24, the caps on the lamps found in the level data ([method
## cap_found]; qa/sprint24/NOTES.md): on a second mission of the world set
## (_C_140) a large lit panel low on a wall next to the play area became a full
## room light (strength 3, reach 6 m, a shadowed omni 0.35 m off its own face):
## a clipped girder, an orange wall patch with no fixture, a beige floor under the
## units. A found WARM lamp at or under [constant CEILING_METRES] over the floor
## is a lit panel, not a room light: at most FOUND_WARM_MAX strong and
## FOUND_WARM_REACH long; and, strongest first, each such lamp takes only what
## the ones already kept leave of FOUND_WARM_SUM at its own place (where a pool
## peaks), so a cluster of panels does not stack into a flood. A lamp left under
## FOUND_WARM_MIN goes [member Lamp.dark]. Signals, cold lamps and the warm high
## spills ([constant WARM_POOL_GAIN]) keep their light. The near-field cap: a
## capped lamp lights by the table only and never takes one of the [constant
## SHADOWED] real lights ([method takes_real_light]): it stands STAND_OFF off
## its own face, where an omni's fall-off gives about five times its energy
## (0.35 m^-1.6), and such a light lit the surfaces round a lit panel brighter
## than the units (_C_140). Look values, set by eye on _C_140 and _C_142 at the
## game camera (a lit panel reads as a glow, not a room light); _C_141 renders
## bit-identical with them.
const FOUND_WARM_MAX: float = 1.2
const FOUND_WARM_REACH: float = 3.5
const FOUND_WARM_SUM: float = 1.6
const FOUND_WARM_MIN: float = 0.1
const OWNER_META: StringName = &"xxi_lighting_owner"
## `--xxi-off=ao,glow,lamps,shadows,fire,materials,warmup` leaves those parts out,
## for the look-development comparisons ([method parse_off]); `warmup` (sprint 23)
## the load's effect pages ([method warm_pages]; sprint 31: and the shader
## warm-up, [method _warm_shaders], and the weapon-fire light's, [method
## follow_fire]); `unitmask`, `unitlight` and
## `contact` (sprint 26) and `unitlamps` (sprint 39) are [XxiUnits]' parts, read by it; `fixtures` (sprint
## 29) the modelled lamp fixtures ([XxiFixtures]): the practicals keep the look
## pass's bracket (and none of sprint 30's parts below is drawn); `spill` and
## `grime` (sprint 30) a modelled wall fixture's spill on its wall ([method
## XxiFixtures.spill]) and the grime film under it ([method XxiFixtures.grime]);
## `camera` (sprint 46) the nearer mission start ([XxiCamera]); `unitpaint` (sprint 49c) is [XxiUnits]' too;
## `bodylod` and `bodyproxy` (sprint 56) the replaced bodies' light meshes and shadow stand-ins, read by
## [HdModels] (which reads them with or without `--xxi-light`); `fxblood` and `fxmuzzle` (sprint 67) the
## `--xxi-fx` layer's blood cards and muzzle flashes, read by that layer (with or without `--xxi-light`);
## `fximpact`, `fxdeath`, `fxclose` and `fxtracer` (sprint 68) its rounds' impacts and creature hits, creature
## deaths, the muzzle held down at close range and the tracers, read by that layer too; `unitmat` (sprint 71)
## the material set on the unit types' own models ([method XxiMaterials.dress_model]), read by main;
## `fxreach`, `fxglow`, `fxburst`, `fxtrail` and `fxnear` (sprint 80) that layer's sizes tied to the camera's
## distance, floor lights and stronger creature pulses, hit jets and death flash, tracer afterglow and fuller
## close-range muzzle flash, read by that layer too; `fxblank`, `fxpeak` and `fxrest` (sprint 81) its point-blank
## shot, the death flash and afterglows held down, and the formed aftermath, read by that layer too; `mkreach`,
## `mkpath`, `mkfire` and `mkhidden` (sprint 89) the `--xxi-markers` layer's reach outline, path, line of fire and
## dashed line ([constant XxiMarkers.OFF_PARTS]), read by that layer (with or without `--xxi-light`); `matvar`,
## `matpar` and `matalb` (sprint 90) the material set's per-bay variation, floor parallax and scenery albedo
## ([constant XxiMaterials.OFF_VARY], [constant XxiMaterials.OFF_PARALLAX], [constant XxiMaterials.OFF_ALBEDO]);
## `propmdl` (sprint 95) the material set's replacement models alone ([constant XxiMaterials.OFF_PROP_MODELS]);
## `rlfplate` (sprint 102) the `--xxi-relief` floor plates ([XxiRelief]); `unitcast` and `unitveil` (sprint 106)
## [XxiUnits]' back-face shadow casters and the veil gate on unpainted bodies, read by it; `lampdepth` (sprint 109)
## the lamps' shadow maps at 24-bit depth asked for by [constant LAMP_DEPTH_ARG] ([constant OFF_LAMP_DEPTH], read by
## main).
const OFF_ARG: String = "--xxi-off="
## Sprint 109: the lamps' shadow maps (the positional atlas: the cones, the shadowed omnis, the weapon fire) at 24-bit
## depth instead of the project's 16 ([method lamp_atlas_16_bits]). Measured (qa/sprint109/inv109.md): the cones hang
## 8-20 m over the hall floor; a 16-bit perspective map with the renderer's 0.025 m near plane steps 0.04 m at 8 m and
## 0.17-0.24 m at 17-20 m, while the bias the cones' 0.08 gives is about 0.011 m there, so the one-sided floor plates and
## crate tops shadowed themselves in blotches (3-13 % of the 3D view under the high lamps, `_C_142`, `_C_140`); at 24 bit
## the step is under a millimetre and only the real shadows stay. No bias, cull or caster change. Opt-in
## ([constant LAMP_DEPTH_ARG]): judged on qa/sprint109's three-mission board, the critic found _C_142 better and
## _C_140 / _C_141 the same, short of the "better on two missions" bar, so the installed look keeps 16 bits.
const OFF_LAMP_DEPTH: String = "lampdepth"
## Sprint 146 turn-on: `scenery` leaves out the block-out hall look of `--xxi-scenery=` ([XxiScenery]); read by it (it needs no
## `--xxi-light`). Spelt here as the one place the names of `--xxi-off=` are listed.
const OFF_SCENERY: String = "scenery"
## Sprint 177: `props` leaves out the HD prop prefabs of `<hd>/props/placements.json` ([code]xxi_hd_props.gd[/code]); read by it.
const OFF_PROPS: String = "props"
## Sprint 263: `lights` leaves out the mission's light file (lamps, zones, props and fixtures of `<mission>.json`, found by
## [method light_file_path]); with `scenery` and `props` it removes everything the XXI packs add. Read by [method create] and main.
const OFF_LIGHTS: String = "lights"
## FB1217_26: `cutscenes` leaves out the video cutscenes and the menu loop; read by main.
const OFF_CUTSCENES: String = "cutscenes"
## audio_1218: `audio` leaves out the whole English audio pack of the XXI edition ([code]xxi_audio/[/code], read by
## [code]game/audio/xxi_audio.gd[/code]); the five below leave out one part of it: the cutscene narration, the music, the
## ambient loops, the marine and computer voices, the interface and replacement effects. Read by main.
const OFF_AUDIO: String = "audio"
const OFF_AUDIO_NARRATION: String = "audionarr"
const OFF_AUDIO_MUSIC: String = "audiomusic"
const OFF_AUDIO_AMBIENT: String = "audioamb"
const OFF_AUDIO_VOICE: String = "audiovoice"
const OFF_AUDIO_SFX: String = "audiosfx"
## climate_1218: `grade` leaves out the darker grade and vignette of the mission's 3D view ([code]game/fx/xxi_grade.gd[/code]);
## read by main.
const OFF_GRADE: String = "grade"
const LAMP_DEPTH_ARG: String = "--xxi-lamp-depth"
const OFF_PARTS: Array[String] = ["ao", "glow", "lamps", "shadows", "fire", "materials", "warmup",
	"unitmask", "unitlight", "contact", "fixtures", "spill", "grime", "unitlamps", "camera", "unitpaint",
	"bodylod", "bodyproxy", "fxblood", "fxmuzzle", "fximpact", "fxdeath", "fxclose", "fxtracer",
	XxiMaterials.OFF_MODELS, "fxreach", "fxglow", "fxburst", "fxtrail", "fxnear", "fxblank", "fxpeak", "fxrest", "fxexplo", "fxset3", "fxset4", "fxset56", "fxset7", "fxset8",
	"mkreach", "mkpath", "mkfire", "mkhidden", "dkown", "dkhover", "dkcell", "dkband", "dkunit", "dklead", XxiMaterials.OFF_VARY, XxiMaterials.OFF_PARALLAX,
	XxiMaterials.OFF_ALBEDO, XxiMaterials.OFF_PROP_MODELS, XxiRelief.OFF_PLATES, "unitcast", "unitveil", "propsnow",
	OFF_LAMP_DEPTH, XxiBriefingSkin.OFF_NAME, XxiMapSkin.OFF_NAME, XxiUpgradeSkin.OFF_NAME, OFF_SCENERY, OFF_PROPS, OFF_LIGHTS, OFF_SWEEP, OFF_CUTSCENES,
	OFF_AUDIO, OFF_AUDIO_NARRATION, OFF_AUDIO_MUSIC, OFF_AUDIO_AMBIENT, OFF_AUDIO_VOICE, OFF_AUDIO_SFX,
	OFF_GRADE, "fxfog", "ambient", "ambient_motion", "ambient_menu", "ambient_briefing", "glass", XxiMotion.OFF_NAME]
## Sprint 57: `--xxi-perf=` names cheaper drawings of parts of the look, for the
## frame-time trades of qa/sprint57/NOTES.md. Each is OFF unless named, so the
## default picture is the one before it. Presentation only.
##   `pool2`     the shadow pool holds [constant SHADOWED] - 1 real lights, not
##               [constant SHADOWED]: the third fixture keeps its pool and its
##               specular through the shader's table, without a shadow map;
##               `pool1` one real light (with both, `pool1`)
##   `pool2u`    sprint 57b: the pool keeps its [constant SHADOWED] real
##               lights, but only the 2 nearest draw a shadow map; the third
##               is the same light (colour, energy, range, cone) without one,
##               drawn in the base pass, so its light also reaches past what
##               would have shadowed it (through a wall, under a figure);
##               `pool1u` only the nearest one ([method shadowed_size]; with
##               `pool2` / `pool1` the smaller pool wins)
##   `poolmerge` of the pool's chosen fixtures, an overhead lamp within
##               [constant MERGE_METRES] across the floor of a nearer chosen
##               one (lamps stacked over one spot) takes no real light: the
##               nearer one's cone carries its energy too ([method _fold]),
##               so the same floor is lit with one shadow pass, not several
##   `lampunits` a pool light draws its shadow map only while a unit's body
##               stands within its reach ([method follow_units]; read by main):
##               a pool with no unit in it keeps its light, without the shadows
##               of the scenery in it. In the Compatibility renderer a shadowed
##               light is one more pass over everything it lights, which is the
##               cost (qa/sprint57/NOTES.md)
##   `lampbodies` the pool's lights and the weapon fire take only the bodies into
##               their shadow maps ([constant SunShadow.BODY_LAYER], [constant
##               HdModels.LAYER]): the scenery casts no lamp shadow
##   `firenoshadow` the weapon-fire light casts no shadow
##   `sun1`      one shadowed sun: [SunShadow]'s body light draws no shadow map,
##               so a 1997 body in a wall's sun shadow is no longer darkened
##               ([method SunShadow.single_map]; read by main)
##   `msaa2`     MSAA 2x instead of 4x; `fxaa` FXAA on top (read by main)
##   `msaa0`     sprint 58: no MSAA (wins over `msaa2`; read by main)
##   `postaa`    sprint 58: a pass that smooths the geometry edges of the 3D
##               frame (a depth mask under the camera, [method
##               _add_post_mask], and main's [XxiPostAa] layer below every
##               2D layer), where the preset wants anti-aliasing
## Like every part, they mean nothing without `--xxi-light` (main reads them
## only with it).
const PERF_ARG: String = "--xxi-perf="
const PERF_PARTS: Array[String] = ["pool2", "pool1", "pool2u", "pool1u", "poolmerge", "lampunits", "lampbodies", "firenoshadow", "sun1",
	"msaa2", "fxaa", "msaa0", "postaa", "lightmap", "poolx"]
## Sprint 217: `lightmap` bakes the far field of the level's lamps into a light map; `poolx` (a measured alternative, not
## used by the looks) raises the real pool by [constant POOL_EXTRA] unshadowed lights.
const PERF_LIGHTMAP: String = "lightmap"
const PERF_POOL_EXTRA: String = "poolx"
const POOL_EXTRA: int = 5
const PERF_POOL: String = "pool2"
const PERF_POOL_UNSHADOWED: String = "pool2u"
const PERF_POOL_ONE_UNSHADOWED: String = "pool1u"
const PERF_POOL_ONE: String = "pool1"
const PERF_LAMP_UNITS: String = "lampunits"
const PERF_POOL_MERGE: String = "poolmerge"
## `poolmerge`: how near across the floor (metres) and in colour (largest
## channel difference) two overhead lamps must be to share one light.
const MERGE_METRES: float = 1.5
const MERGE_COLOUR: float = 0.1
## `lampunits`: how far past a pool light's reach on the floor (a cone's
## footprint, an omni's range) a body still keeps its shadow, metres: about a
## figure's height, so the shadow is there before the body enters the light.
const UNIT_SHADOW_MARGIN: float = 2.0
const PERF_LAMP_BODIES: String = "lampbodies"
const PERF_FIRE_NO_SHADOW: String = "firenoshadow"
const PERF_SUN: String = "sun1"
const PERF_MSAA: String = "msaa2"
const PERF_FXAA: String = "fxaa"
const PERF_MSAA_OFF: String = "msaa0"
const PERF_POST_AA: String = "postaa"
## `lampbodies`' shadow casters: the 1997 bodies' layer and the replaced ones'.
const BODY_CASTERS: int = SunShadow.BODY_LAYER | HdModels.LAYER
## A light's own default: every layer casts into its map.
const ALL_CASTERS: int = 0xFFFFFFFF

## One lamp: where, how far it reaches, its colour at full, and its role.
class Lamp:
	var position: Vector3 = Vector3.ZERO
	var power: float = 0.0
	var colour: Color = Color.BLACK
	var radius: float = 0.0
	var intensity: float = 0.0
	var flickers: bool = false
	var saturation: float = 0.0
	var height: float = 0.0
	var pool: bool = false
	var beacon: bool = false
	## The lamp's own offset into the flicker.
	var phase: float = 0.0
	var light: Light3D = null
	## The page its strongest emitter glows on ("" for an added lamp).
	var page: String = ""
	## The source's radius, metres: the size of its highlight and its image.
	var size: float = 0.0
	## Placed by the mission's light file, not found in the level.
	var added: bool = false
	## Its flicker or beacon level this frame.
	var level: float = 1.0
	## An added practical's beam (its cone's material).
	var beam: ShaderMaterial = null
	## An added practical's wall normal: the way its fixture faces.
	var out: Vector3 = Vector3(0.0, 0.0, 1.0)
	## Sprint 19, an added lamp's light-file flags: whether it gets a fixture (a
	## housing, a glass dome, a halo, a cone) and whether it may take a shadowed
	## real light. A fill light has neither: it is a table lamp only.
	var fixture: bool = true
	var shadow: bool = true
	## Sprint 22: its light file `name` ("" for none), and whether a pillar of the
	## file's `props` carries it ([XxiProps]): its fixture is then the pillar's
	## housing, without the backplate, the arm and the hood.
	var name: String = ""
	var housed: bool = false
	## Sprint 23, an added lamp's light-file `wash` ([method read_wash]): a soft
	## warm cone the lamp lays on the wall behind and beside its housing, drawn by
	## the shader's table (row [constant WASH_ROW]) whatever the renderer does with
	## its real light: (gain, reach, width); a gain of 0 is none.
	var wash: Vector3 = Vector3.ZERO
	## Sprint 24: a found lamp the caps ([method cap_found]) left no strength:
	## it lights nothing (no table row, no real light); its texels still glow.
	var dark: bool = false
	## Sprint 29: its light file `model` ("" for the default, [method
	## XxiFixtures.model_for]), the add-on that carries it (null for none), and the
	## model its fixture was built with ("" for the look pass's bracket).
	var model: String = ""
	var carrier: XxiProps.Prop = null
	var built: String = ""
	## Sprint 30: its modelled wall fixture's spill on the wall ([method
	## XxiFixtures.spill]; zero for none): the table's row [constant SPILL_ROW].
	var spill: Vector4 = Vector4.ZERO
	## Sprint 31: the half-width of the surface its fixture is mounted on (a
	## pillar's shaft), 0 for a wall: where its spill breaks ([constant
	## SPILL_EDGE_ROW]).
	var spill_edge: float = 0.0
	## Sprint 57, `--xxi-perf=poolmerge`: its light is drawn by another chosen
	## pool lamp's shadowed light ([method _fold]), so the table draws no pool
	## of its own for it either.
	var folded: bool = false
	## Sprint 63: its light-file `shape` ([method read_shape]) as (falloff, decay,
	## spill radius, wash spread) -- [member shaped] when the file gave one of
	## them -- and its `spill_gain`.
	var shape: Vector4 = Vector4(0.0, REAL_DECAY, SHAPE_SPILL_RADIUS, SHAPE_WASH_SPREAD)
	var shaped: bool = false
	var spill_gain: float = 1.0
	## Sprint 63: the light file's `pool`: a warm pool on the floor below it with
	## its own `reach`, at any height (a lamp of the level that hangs over the play
	## area is its source; no fixture of ours).
	var pool_kind: bool = false
	## Sprint 64b: the light file's `shadow_first`: within [constant
	## SHADOW_FIRST_METRES] of the looked-at ground it takes a real shadowed light
	## before the lamps nearer that ground ([method shadow_order]).
	var shadow_first: bool = false
	## Sprint 263: the light file's `flicker` ([method read_flicker]): amplitude 0..1 (0 = none), rate in Hz and seed. A lamp
	## that has one flickers by [method pack_flicker], whatever its kind.
	var flick_amp: float = 0.0
	var flick_rate: float = 0.0
	var flick_seed: int = 0

var lamps: Array[Lamp] = []
## The mission's wet zones: [Vector4 (centre x, centre z, size x, size z),
## Vector2 (strength, soft edge)] pairs, at most [constant ZONE_LIMIT].
var zones: Array = []
var materials: XxiMaterials = null
## Sprint 22: the mission's wall add-ons ([XxiProps]), null when it has none.
var props: XxiProps = null
## The add-ons [method _place_props] kept and the carried lamps' glass, until
## [method _build_props] builds them.
var _kept_props: Array = []
## Sprint 102: the `--xxi-relief` geometry ([XxiRelief]), or null.
var relief: XxiRelief = null
var _housings: Dictionary = {}
## Sprint 29: the fixture models ([XxiFixtures]) while [method _raise] builds the
## fixtures (name -> Node3D, freed after), their manifest entries, and the
## enterable cells a tripod must keep clear of.
var _models: Dictionary = {}
var _model_info: Dictionary = {}
var _open_cells: PackedVector2Array = PackedVector2Array()
## The level's scenery, where a bare wall lamp's wall and a tripod's place are
## probed, and the probes' cache ([method XxiFixtures.first_hit]); load only.
var _scenery: Node = null
var _probe_cache: Dictionary = {}
## Sprint 31: the shader warm-up ([method _warm_shaders]): the scenery whose
## materials it shows (null: none, or done), its board while it stands, and the
## frames it has left.
var _warm_scenery: Node = null
var _warm_board: Node3D = null
var _warm_frames: int = 0
var _warm_set: int = 0
var _warm_cover: CanvasLayer = null
## The words on the load cover ([method cover_caption]); empty leaves it plain black.
var _cover_text: String = ""
var _cover_font: Font = null
var _warm_started: int = 0
## Phase 4a: the pre-draw pass. The map's cells wide and high (from `create`'s `map_size`), the views still to draw, the
## camera's own transform to give back, the black cover over the screen while it runs.
var _map_cells: Vector2i = Vector2i.ZERO
var _sweep_views: Array[Transform3D] = []
var _sweep_at: int = -1
## The warm-up is over and the pass waits for the mission camera to be current and the scene shown (audit R1 finding 4).
var _sweep_pending: bool = false
var _sweep_home: Transform3D = Transform3D.IDENTITY
var _sweep_cover: CanvasLayer = null
var _sweep_light: OmniLight3D = null
var _sweep_started: int = 0
## Sprint 34: materials the mission's effects draw with ([method warm_extra]), shown on the board as well.
var _warm_extra: Array[Material] = []
## The scene shaders the board loaded for the effect models, held for the look's
## life: a Shader nobody holds is freed with its compiled variants, and the
## effect models would load (and compile) it afresh at the first hit.
var _warm_kept: Array[Shader] = []
var _table: Image = null
var _table_texture: ImageTexture = null
var _table_lamps: Array[Lamp] = []
## Whether a table lamp changes from frame to frame (a flicker or the beacon).
var _table_animated: bool = false
## Sprint 63: the light file's `select` ([constant SELECT_KEY]); with `view`,
## each table lamp's fade (0..1) and where it is going (lamp -> [fade, target]),
## and the eye, view direction and looked-at ground of the last choice (and of
## the last frame, for a cut).
var _select: String = SELECT_NEAREST
## Sprint 64b: the light file's `found` gains (all, cold, warm; [method read_found]).
var _found: Vector3 = Vector3.ONE
## Sprint 217: the mission's distance haze colour (its light file's `haze`), linear.
var _haze: Vector3 = HAZE_DEFAULT
## Sprint 223: how many lamps the table holds in this mission ([constant TABLE_LIMIT_KEY]).
var _table_limit: int = TABLE_LIMIT
var _fades: Dictionary = {}
var _select_eye: Vector3 = Vector3(INF, INF, INF)
var _select_ahead: Vector3 = Vector3.ZERO
var _last_eye: Vector3 = Vector3(INF, INF, INF)
var _last_focus: Vector3 = Vector3(INF, INF, INF)
## The chosen lamps waiting for a slot to free (a full table fading out).
var _queue: Array[Lamp] = []
var _environment: Environment = null
## Phase 4b: the named tone curve ([XxiTone]) set_active puts on the environment; "" keeps the environment as it is.
var _tone: String = ""
## Phase 4b: the scenery pack named a tonemap curve of its own ([method set_pack_toned]); the tone fill is left out.
var _pack_toned: bool = false
var _ao: MeshInstance3D = null
## Sprint 58, `--xxi-perf=postaa`: [method XxiPostAa.mask_quad] under the
## camera; null without the part.
var _post_mask: MeshInstance3D = null
var _fire: OmniLight3D = null
var _fire_energy: float = 0.0
## Sprint 31: the frames left of the weapon-fire light's warm-up ([method
## follow_fire]).
var _fire_warm: int = 0
var _clock: float = 0.0
var _active: bool = false
var _off: PackedStringArray = PackedStringArray()
## Sprint 57: the cheaper drawings `--xxi-perf=` names ([constant PERF_PARTS]).
var _perf: PackedStringArray = PackedStringArray()
## Sprint 57, `poolmerge`: each host lamp -> [[folded lamp, energy weight], ...]
## ([method _fold]); empty without the part.
var _folds: Dictionary = {}
## Sprint 57, `lampunits`: where the drawn bodies stood at the last [method
## follow_units] (global positions).
var _unit_points: PackedVector3Array = PackedVector3Array()
var _camera: Camera3D = null
var _floor_y: float = 0.0
## The lamps that may take a shadowed light, and the lights they take.
var _fixtures: Array[Lamp] = []
var _cones: Array[SpotLight3D] = []
var _omnis: Array[OmniLight3D] = []
var _shadow_focus: Vector3 = Vector3(INF, INF, INF)
## Sprint 23: the effect models whose colour-keyed pages are built at load
## ([method warm_pages]): Eng3d's effect prototypes are named `A_*` (A_BLUT the
## blood splats, A_CASE, A_LINE5, ...); the level's own are not.
const EFFECT_PREFIX: String = "A_"


static func requested(args: PackedStringArray) -> bool:
	return args.has(ARG)


## The parts every `--xxi-off=` in `args` names: `{"off": PackedStringArray,
## "unknown": PackedStringArray}`. A name that is not one of [constant
## OFF_PARTS] goes to `unknown`, never into `off`.
static func parse_off(args: PackedStringArray) -> Dictionary:
	return _parse_list(args, OFF_ARG, OFF_PARTS)


## [method parse_off]'s parts, every unknown name reported and left out.
static func off_from_args(args: PackedStringArray) -> PackedStringArray:
	return _list_from_args(args, OFF_ARG, OFF_PARTS)


## Sprint 57: the cheaper drawings every `--xxi-perf=` in `args` names, as
## [method parse_off] reads `--xxi-off=` (`{"off": ..., "unknown": ...}`; a name
## that is not one of [constant PERF_PARTS] goes to `unknown`).
static func parse_perf(args: PackedStringArray) -> Dictionary:
	return _parse_list(args, PERF_ARG, PERF_PARTS)


## [method parse_perf]'s parts, every unknown name reported and left out.
static func perf_from_args(args: PackedStringArray) -> PackedStringArray:
	return _list_from_args(args, PERF_ARG, PERF_PARTS)


## The names every `prefix` argument in `args` lists, comma-separated:
## `{"off": the known ones, once each, "unknown": the rest}`.
static func _parse_list(args: PackedStringArray, prefix: String, known: Array[String]) -> Dictionary:
	var off: PackedStringArray = PackedStringArray()
	var unknown: PackedStringArray = PackedStringArray()
	for arg: String in args:
		if not arg.begins_with(prefix):
			continue
		for part: String in arg.trim_prefix(prefix).split(",", false):
			var name: String = part.strip_edges()
			if not known.has(name):
				unknown.append(name)
			elif not off.has(name):
				off.append(name)
	return {"off": off, "unknown": unknown}


## [method _parse_list]'s known names (its `"off"`, whatever the list is for),
## every unknown one reported with a warning and left out.
static func _list_from_args(args: PackedStringArray, prefix: String, known: Array[String]) -> PackedStringArray:
	var parsed: Dictionary = _parse_list(args, prefix, known)
	var unknown: PackedStringArray = parsed["unknown"]
	for name: String in unknown:
		push_warning("%s: unknown part '%s' ignored (known: %s)" % [prefix, name,
			", ".join(known)])
	var off: PackedStringArray = parsed["off"]
	return off


## Build the lighting for the scenery under `scenery`, drawn with `textures`,
## seen through `camera`, with `environment`'s glow, leaving out the parts
## `off` names ([method off_from_args]). Added under `parent`. `where` names
## the mission: `mission`, `world_set`, `lights_dir` and `hd_dir` (where its
## light file is looked for, [method light_file_path]), `materials` (the
## material set's path, [XxiMaterials]) and `open_cells` (sprint 22: the
## enterable cells' centres, a PackedVector2Array of Godot x, z, which the wall
## add-ons must keep clear) and `prototypes` (sprint 23: the world set's
## prototypes by name, whose effect models' keyed pages [method warm_pages]
## builds) and `floor_y` (sprint 24: the map's floor, Godot y, a float; absent,
## the height `focus` stands at) and `relief` (sprint 102: true builds [XxiRelief]) with
## `map_size` (the map's cells wide and high, a Vector2i, whose special objects it leaves out);
## each may be absent.
static func create(parent: Node3D, scenery: Node, textures: Dictionary,
		camera: Camera3D, environment: Environment, focus: Vector3,
		off: PackedStringArray = PackedStringArray(),
		where: Dictionary = {}) -> XxiLighting:
	var made: XxiLighting = XxiLighting.new()
	made.name = "XxiLighting"
	parent.add_child(made)
	var started: int = Time.get_ticks_usec()
	made._off = off
	if where.get("perf") is PackedStringArray:
		var given_perf: PackedStringArray = where["perf"]
		made._perf = given_perf.duplicate()
	made.lamps = find_lamps(scenery, textures)
	var placed: Array = []
	var file: String = ""
	if not off.has(OFF_LIGHTS):
		file = light_file_path(DictRead.as_string(where.get("mission", "")),
			DictRead.as_string(where.get("lights_dir", "")),
			DictRead.as_string(where.get("hd_dir", "")))
	if not file.is_empty():
		var read: Dictionary = read_light_file(
			XxiMaterials.parse_json(FileAccess.get_file_as_string(file)))
		if not DictRead.as_string(read["reason"]).is_empty():
			push_warning("xxi: %s: %s" % [file, DictRead.as_string(read["reason"])])
		var added: Array = DictRead.as_array(read["lamps"])
		for entry: Variant in added:
			var lamp: Lamp = entry
			made.lamps.append(lamp)
		made.zones = DictRead.as_array(read["zones"])
		placed = DictRead.as_array(read["props"])
		made._select = DictRead.as_string(read.get("select", SELECT_NEAREST))
		if read.get("found") is Vector3:
			made._found = read["found"]
		if read.get("haze") is Vector3:
			made._haze = read["haze"]
		if read.get("far_light") == true:
			made._perf = perf_with_far_light(made._perf)
		made._table_limit = DictRead.as_int(read.get("table_limit", TABLE_LIMIT))
	if not made._off.has("materials"):
		# Sprint 66: the mission's own set under the root, else the shared one.
		var root: String = DictRead.as_string(where.get("materials", ""))
		var chosen: String = XxiMaterials.set_for_mission(root,
			DictRead.as_string(where.get("mission", "")))
		if chosen != root:
			print("xxi: material set of the mission: %s" % chosen)
		made.materials = XxiMaterials.create(chosen, scenery, textures,
			DictRead.as_string(where.get("world_set", "")), made._off)
	var open_cells: PackedVector2Array = PackedVector2Array()
	if where.get("open_cells") is PackedVector2Array:
		open_cells = where["open_cells"]
	if not placed.is_empty() and open_cells.is_empty():
		push_warning("xxi: the light file places %d wall add-ons but no enterable cells were given: their clearance is not checked" % placed.size())
	made._open_cells = open_cells
	made._place_props(placed, open_cells)
	if not made._off.has("fixtures") and made._wants_models():
		made._scenery = scenery
		made._load_models(DictRead.as_string(where.get("lights_dir", "")),
			DictRead.as_string(where.get("hd_dir", "")))
	if not made._off.has("warmup"):
		var warm_started: int = Time.get_ticks_usec()
		var warmed: int = warm_pages(textures, DictRead.as_dict(where.get("prototypes", {})))
		print("xxi: warm-up, %d effect pages keyed, %d ms" % [warmed,
			(Time.get_ticks_usec() - warm_started) / 1000])
	made._environment = environment
	made._tone = DictRead.as_string(where.get("tone", ""))
	if not made._off.has("warmup"):
		made._warm_scenery = scenery
	if where.get("map_size") is Vector2i:
		made._map_cells = where["map_size"]
	made._raise(camera, ground_of(focus, where))
	if not made._models.is_empty():
		var counts: Dictionary = {}
		for lamp: Lamp in made.lamps:
			if not lamp.built.is_empty():
				counts[lamp.built] = DictRead.as_int(counts.get(lamp.built, 0)) + 1
		print("xxi: fixtures modelled: %s" % str(counts))
	made._free_models()
	made._build_props()
	if where.get("relief") is bool and DictRead.as_bool(where["relief"]):
		# Sprint 102 (`--xxi-relief`): built last, after the add-ons, so a run without it builds
		# exactly what it did before (the build order shows in the frames, [method _build_props]).
		var size: Vector2i = Vector2i.ZERO
		if where.get("map_size") is Vector2i:
			size = where["map_size"]
		made.relief = XxiRelief.build(made, scenery, made.materials, size, made._off)
		print("xxi: relief, %d plates" % made.relief.plates)
	print("xxi: %d lamps (%d shadowed, %d in the table), %d materials, %d ms" % [
		made.lamps.size(), mini(pool_size(made._perf), made.lamps.size()), made._table_lamps.size(),
		made.materials.bound_count() if made.materials != null else 0,
		(Time.get_ticks_usec() - started) / 1000])
	return made


## Sprint 23: the colour-keyed pages (draw kind 0x14) the effect models of
## `prototypes` (the world set's, by name; [constant EFFECT_PREFIX]) draw, in
## ascending order.
static func effect_pages(prototypes: Dictionary) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for name: Variant in prototypes:
		if not str(name).begins_with(EFFECT_PREFIX):
			continue
		for face: Variant in DictRead.as_array(DictRead.as_dict(prototypes[name]).get("faces", [])):
			var record: Dictionary = DictRead.as_dict(face)
			var page: int = DictRead.as_int(record.get("texture", MeshBuilder.NO_TEXTURE))
			if DictRead.as_int(record.get("draw_kind", -1)) == MeshBuilder.KIND_TEXTURE_MASKED \
					and page != MeshBuilder.NO_TEXTURE and not out.has(page):
				out.append(page)
	out.sort()
	return out


## Sprint 23, part A (qa/sprint23/NOTES.md): the first hit of a fight stalled
## 0.57-0.73 s, with every XXI flag on and with every flag off alike: the first
## blood splat's colour-keyed page ([method MeshBuilder.keyed_texture], a
## per-texel pass over the `--hd` page) is built the frame it is first drawn.
## Under `--xxi-light` the effect models' keyed pages ([method effect_pages])
## are built here, at the mission's load, into the same bank -- the same
## pages the game would build later, so no picture changes; only when. Returns
## how many were built. `--xxi-off=warmup` leaves it out.
static func warm_pages(textures: Dictionary, prototypes: Dictionary) -> int:
	var built: int = 0
	for page: int in effect_pages(prototypes):
		var had: bool = DictRead.as_dict(textures.get(MeshBuilder.KEYED, {})).has(page)
		if MeshBuilder.keyed_texture(textures, page) != null and not had:
			built += 1
	return built


## A mission's light file (`xxi.lights/1`): `{"lamps": [{"at": [x, y, z]
## (Godot metres), "colour": [r, g, b], "intensity", "reach" (metres),
## "size" (the source's radius), "fixture" (build its housing and glass, default
## true), "shadow" (may take a shadowed light, default true), "out" (the wall's
## normal, where the fixture faces)}], "wet_zones": [{"at": [x, z], "size":
## [sx, sz], "strength": 0..1, "soft": 0..1}]}`; a lamp over [constant
## CEILING_METRES] above the floor lays a pool, as a found one does. A `fixture`
## or `shadow` that is not a boolean, and a zone whose numbers are not what is
## written here (or beyond [constant ZONE_LIMIT]), are refused with a reason.
## Sprint 22: a lamp may carry a `name` (a string, unique in the file), and the
## file a `props` list of wall add-ons ([method XxiProps.read_props]; a pillar
## names the lamp it carries). Sprint 23: a lamp may carry a `wash` (its wall
## wash, [method read_wash]). Sprint 24 (generated files, xxi_lightgen.py): a
## lamp's `at` finite within [constant XxiProps.COORD_MAX], its `colour` in
## 0..[constant COLOUR_MAX], its `intensity` over 0 and up to [constant
## INTENSITY_MAX]; the file's [constant GENERATED_KEY] a string; a zone's centre
## within [constant ZONE_CENTRE_MAX]. Sprint 63: a lamp may carry a `shape`
## ([method read_shape]) and `pool` (a boolean, [member Lamp.pool_kind]); the
## file a `select` ([constant SELECT_KEY]: `nearest` or `view`; another value is
## refused with a reason and the default kept). Sprint 64b: a lamp may carry
## `shadow_first` (a boolean, [member Lamp.shadow_first]); the file a `found`
## ([method read_found]; refused with a reason and Vector3.ONE kept). Returns `lamps` (Array of [Lamp]), `zones` (see
## [member zones]), `props` (Array of [XxiProps.Prop]), `select` (sprint 63; absent
## from a refused file's answer), `found` (sprint 64b; likewise) and `reason` ("" when the
## file was whole). Presentation only: the lamps, zones and add-ons light, wet
## and furnish the picture and nothing else.
static func read_light_file(parsed: Variant) -> Dictionary:
	var out: Array = []
	if not parsed is Dictionary:
		return {"lamps": out, "zones": [], "props": [],
			"reason": "not a JSON object (broken or empty file)"}
	var document: Dictionary = DictRead.as_dict(parsed)
	if DictRead.as_string(document.get("schema", "")) != LIGHTS_SCHEMA:
		return {"lamps": out, "zones": [], "props": [], "reason": "not an %s file" % LIGHTS_SCHEMA}
	var reason: String = ""
	if document.has(GENERATED_KEY) and not document[GENERATED_KEY] is String:
		reason = "`%s` must be a string (the generator's note)" % GENERATED_KEY
	var taken: Dictionary = {}
	if not document.get("lamps", []) is Array:
		return {"lamps": out, "zones": [], "props": [], "reason": "`lamps` is not a list"}
	var index: int = -1
	for entry: Variant in DictRead.as_array(document.get("lamps", [])):
		index += 1
		if not entry is Dictionary:
			reason = "a lamp is not an object"
			continue
		var item: Dictionary = DictRead.as_dict(entry)
		var at: Array = DictRead.as_array(item.get("at", []))
		var colour: Array = DictRead.as_array(item.get("colour", [1.0, 0.66, 0.36]))
		if at.size() != 3 or colour.size() != 3:
			reason = "a lamp needs `at` and `colour` as three numbers"
			continue
		if item.has("name") and not item["name"] is String:
			reason = "a lamp's `name` must be a string"
			continue
		if item.has("name") and taken.has(str(item["name"])):
			reason = "lamp name `%s` is used twice; the later lamp is left out" % str(item["name"])
			continue
		# Sprint 24 (generated files): `at` finite and within XxiProps.COORD_MAX,
		# `colour` finite in 0..COLOUR_MAX, `intensity` a finite number over 0 and
		# up to INTENSITY_MAX.
		var at_read: Variant = XxiProps.numbers(at, 3, -XxiProps.COORD_MAX, XxiProps.COORD_MAX)
		var colour_read: Variant = XxiProps.numbers(colour, 3, 0.0, COLOUR_MAX)
		if at_read == null or colour_read == null:
			reason = "a lamp's `at` must be finite within +-%s m and its `colour` in 0..%s" % [
				str(XxiProps.COORD_MAX), str(COLOUR_MAX)]
			continue
		var strength: Variant = item.get("intensity", 1.5)
		if not (strength is float or strength is int) or is_nan(DictRead.as_float(strength)) \
				or not DictRead.as_float(strength) > 0.0 or DictRead.as_float(strength) > INTENSITY_MAX:
			reason = "a lamp's `intensity` must be a number over 0 and at most %s" % str(INTENSITY_MAX)
			continue
		var lamp: Lamp = Lamp.new()
		lamp.added = true
		lamp.name = DictRead.as_string(item.get("name", ""))
		lamp.position = at_read
		var tint: Vector3 = colour_read
		lamp.colour = Color(tint.x, tint.y, tint.z)
		lamp.intensity = DictRead.as_float(strength)
		lamp.radius = DictRead.as_float(item.get("reach", 6.0))
		lamp.size = DictRead.as_float(item.get("size", 0.12))
		# `reach` and `size` divide in the shader (the pool's fall-off, the
		# specular's radiance): a lamp that is not positive in both is refused.
		if not lamp.radius > 0.0 or not lamp.size > 0.0:
			reason = "a lamp's `reach` and `size` must be positive"
			continue
		var out_of: Array = DictRead.as_array(item.get("out", [0.0, 0.0, 1.0]))
		if out_of.size() != 3:
			reason = "a lamp's `out` needs three numbers"
			continue
		var facing: Vector3 = Vector3(DictRead.as_float(out_of[0]),
			DictRead.as_float(out_of[1]), DictRead.as_float(out_of[2]))
		if facing.length() < 1e-6:
			reason = "a lamp's `out` must not be the zero vector"
			continue
		lamp.out = facing.normalized()
		lamp.power = lamp.size * lamp.size * PI
		# Sprint 19: `fixture` and `shadow` are two flags of their own; an added
		# lamp is never a signal (it used to become one through `shadow: false`).
		var fixture: Variant = item.get("fixture", true)
		var shadow: Variant = item.get("shadow", true)
		if not fixture is bool or not shadow is bool:
			reason = "a lamp's `fixture` and `shadow` must be true or false"
			continue
		lamp.fixture = DictRead.as_bool(fixture)
		lamp.shadow = DictRead.as_bool(shadow)
		# Sprint 29: the fixture's model ([XxiFixtures]), when the file names one.
		if item.has("model"):
			var model: Variant = item["model"]
			if not model is String or not XxiFixtures.MODELS.has(str(model)):
				reason = "a lamp's `model` must be one of %s" % ", ".join(XxiFixtures.MODELS)
				continue
			lamp.model = str(model)
		lamp.saturation = 0.0
		# Sprint 23: the lamp's wall wash, refused with the lamp when it is not
		# what read_wash() asks.
		if item.has("wash"):
			var wash: Variant = read_wash(item["wash"], lamp.out)
			if wash is String:
				reason = "lamp `%s`: %s" % [lamp.name if not lamp.name.is_empty() else "#%d" % index, str(wash)]
				continue
			lamp.wash = wash
		# Sprint 63: the lamp's shape and the pool kind, refused with the lamp when
		# they are not what read_shape() and a boolean ask.
		if item.has("shape"):
			var shape: Variant = read_shape(item["shape"])
			if shape is String:
				reason = "lamp `%s`: %s" % [lamp.name if not lamp.name.is_empty() else "#%d" % index, str(shape)]
				continue
			var given: Dictionary = shape
			lamp.shape = given["shape"]
			lamp.shaped = DictRead.as_bool(given["shaped"])
			lamp.spill_gain = DictRead.as_float(given["spill_gain"])
			if DictRead.as_bool(given["spill"]) and not DictRead.as_bool(item.get("fixture", true)):
				# Kept, but told: only a modelled fixture spills.
				reason = "lamp `%s`: `shape.spill_*` does nothing on a lamp without a fixture" % [
					lamp.name if not lamp.name.is_empty() else "#%d" % index]
		if item.has("pool"):
			if not item["pool"] is bool:
				reason = "lamp `%s`: `pool` must be true or false" % [lamp.name if not lamp.name.is_empty() else "#%d" % index]
				continue
			lamp.pool_kind = DictRead.as_bool(item["pool"])
		# Sprint 64b: `shadow_first`, a boolean; on a lamp that may not take a real
		# light (`shadow: false`) it is kept but told.
		if item.has("shadow_first"):
			if not item["shadow_first"] is bool:
				reason = "lamp `%s`: `shadow_first` must be true or false" % [
					lamp.name if not lamp.name.is_empty() else "#%d" % index]
				continue
			lamp.shadow_first = DictRead.as_bool(item["shadow_first"])
			if lamp.shadow_first and not lamp.shadow:
				reason = "lamp `%s`: `shadow_first` does nothing on a lamp with `shadow: false`" % [
					lamp.name if not lamp.name.is_empty() else "#%d" % index]
		# Sprint 263: `flicker`, refused with the lamp when it is not what read_flicker() asks.
		if item.has("flicker"):
			var flick: Variant = read_flicker(item["flicker"])
			if flick is String:
				reason = "lamp `%s`: %s" % [lamp.name if not lamp.name.is_empty() else "#%d" % index, str(flick)]
				continue
			var fv: Vector3 = flick
			lamp.flick_amp = fv.x
			lamp.flick_rate = fv.y
			lamp.flick_seed = int(fv.z)
		# Sprint 24: a name is taken only by a lamp that is kept (a refused lamp
		# used to reserve its name and so refuse a whole later one).
		if item.has("name"):
			taken[str(item["name"])] = true
		out.append(lamp)
	# Sprint 22: the wall add-ons, which may name the file's fixture lamps.
	var names: Dictionary = {}
	for entry: Variant in out:
		var named: Lamp = entry
		if named.fixture and not named.name.is_empty():
			names[named.name] = true
	var placed: Dictionary = XxiProps.read_props(document.get("props"), names)
	var prop_reasons: PackedStringArray = placed["reasons"]
	if not prop_reasons.is_empty():
		var told: String = "; ".join(prop_reasons)
		reason = told if reason.is_empty() else reason + "; " + told
	var props: Array = DictRead.as_array(placed["props"])
	var zones: Array = []
	var listed: Variant = document.get("wet_zones", [])
	if not listed is Array:
		var found_early: Array = read_found(document)
		var told_early: String = "`wet_zones` is not a list"
		if not str(found_early[1]).is_empty():
			told_early += "; " + str(found_early[1])
		var haze_early: Array = read_haze(document)
		if not str(haze_early[1]).is_empty():
			told_early += "; " + str(haze_early[1])
		return {"lamps": out, "zones": zones, "props": props, "select": _read_select(document)[0],
			"found": found_early[0], "haze": haze_early[0], "far_light": false, "table_limit": TABLE_LIMIT, "reason": told_early}
	for entry: Variant in DictRead.as_array(listed):
		var zone: Variant = read_zone(entry)
		if zone == null:
			reason = "a wet zone needs `at` and `size` as two numbers each, `strength` and `soft` as numbers in (0, 1] (size at most %s m)" % str(ZONE_SIZE_MAX)
			continue
		if zones.size() >= ZONE_LIMIT:
			reason = "more than %d wet zones: the rest are left out" % ZONE_LIMIT
			break
		zones.append(zone)
	var select: Array = _read_select(document)
	var told_select: String = str(select[1])
	if not told_select.is_empty():
		reason = told_select if reason.is_empty() else reason + "; " + told_select
	var found: Array = read_found(document)
	var told_found: String = str(found[1])
	if not told_found.is_empty():
		reason = told_found if reason.is_empty() else reason + "; " + told_found
	var haze: Array = read_haze(document)
	if not str(haze[1]).is_empty():
		reason = str(haze[1]) if reason.is_empty() else reason + "; " + str(haze[1])
	var far: Array = read_far_light(document)
	if not str(far[1]).is_empty():
		reason = str(far[1]) if reason.is_empty() else reason + "; " + str(far[1])
	var limit: Array = read_table_limit(document)
	if not str(limit[1]).is_empty():
		reason = str(limit[1]) if reason.is_empty() else reason + "; " + str(limit[1])
	return {"lamps": out, "zones": zones, "props": props, "select": str(select[0]), "found": found[0],
		"haze": haze[0], "far_light": far[0], "table_limit": limit[0], "reason": reason}


## Sprint 223: a light file's `table_limit` ([constant TABLE_LIMIT_KEY]) as [int, the reason it was refused ("" when it was
## not)]: a whole number from 1 to [constant TABLE_LIMIT]. Absent or refused: [constant TABLE_LIMIT].
static func read_table_limit(document: Dictionary) -> Array:
	if not document.has(TABLE_LIMIT_KEY):
		return [TABLE_LIMIT, ""]
	var raw: Variant = document[TABLE_LIMIT_KEY]
	var value: float = DictRead.as_float(raw) if (raw is float or raw is int) else NAN
	if is_nan(value) or value != floorf(value) or value < 1.0 or value > float(TABLE_LIMIT):
		return [TABLE_LIMIT, "`%s` must be a whole number from 1 to %d; the full table kept" % [TABLE_LIMIT_KEY, TABLE_LIMIT]]
	return [int(value), ""]


## Sprint 223: a light file's `far_light` ([constant FAR_LIGHT_KEY]) as [bool, the reason it was refused ("" when it was
## not)]: a boolean. Absent or refused: false (the far-field light stays off for the mission).
static func read_far_light(document: Dictionary) -> Array:
	if not document.has(FAR_LIGHT_KEY):
		return [false, ""]
	if not document[FAR_LIGHT_KEY] is bool:
		return [false, "`%s` must be true or false; the far-field light stays off" % FAR_LIGHT_KEY]
	return [document[FAR_LIGHT_KEY], ""]


## Sprint 223: `perf` with the light map part added, as a NEW array (the caller's, main's `_xxi_perf`, is shared by every mission
## it loads and must not gain a part from one mission's file).
static func perf_with_far_light(perf: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = perf.duplicate()
	if not out.has(PERF_LIGHTMAP):
		out.append(PERF_LIGHTMAP)
	return out


## Sprint 223: whether `mission`'s light file (as [method light_file_path] finds it) asks for the far-field light; read by
## the props layer, which is built apart from the lighting. False for no file, an unreadable one or no key.
static func far_light_asked(mission: String, lights_dir: String, hd_dir: String) -> bool:
	var file: String = light_file_path(mission, lights_dir, hd_dir)
	if file.is_empty():
		return false
	var parsed: Variant = XxiMaterials.parse_json(FileAccess.get_file_as_string(file))
	if not parsed is Dictionary:
		return false
	return DictRead.as_bool(read_light_file(DictRead.as_dict(parsed)).get("far_light", false))


## Sprint 217: a light file's `haze` ([constant HAZE_KEY]) as [Vector3 or null, the reason it was refused ("" when it
## was not)]: three finite numbers from 0 to 1, the colour (linear) the scene shader fades distance into. Absent or
## refused: null, the shader's default ([constant HAZE_DEFAULT]).
static func read_haze(document: Dictionary) -> Array:
	if not document.has(HAZE_KEY):
		return [null, ""]
	var colour: Variant = XxiProps.numbers(document[HAZE_KEY], 3, 0.0, 1.0)
	if colour == null:
		return [null, "`%s` must be three numbers from 0 to 1; the default haze kept" % HAZE_KEY]
	return [colour, ""]


## Sprint 64b: a light file's `found` ([constant FOUND_KEY]) as [Vector3(gain,
## cold, warm), the reason it was refused ("" when it was not)]: an object with any
## of [constant FOUND_KEYS], each a finite number from 0 to [constant
## FOUND_GAIN_MAX]; absent or refused, Vector3.ONE (the level's lamps as they are).
static func read_found(document: Dictionary) -> Array:
	if not document.has(FOUND_KEY):
		return [Vector3.ONE, ""]
	var raw: Variant = document[FOUND_KEY]
	if not raw is Dictionary:
		return [Vector3.ONE, "`%s` is not an object; the level's lamps kept" % FOUND_KEY]
	var item: Dictionary = DictRead.as_dict(raw)
	var got: Vector3 = Vector3.ONE
	for key: Variant in item:
		var at: int = FOUND_KEYS.find(str(key))
		if at < 0:
			return [Vector3.ONE, "`%s` takes %s, not `%s`; the level's lamps kept" % [FOUND_KEY,
				", ".join(FOUND_KEYS), str(key)]]
		var number: Variant = item[key]
		var value: float = DictRead.as_float(number) if (number is float or number is int) else NAN
		if is_nan(value) or value < 0.0 or value > FOUND_GAIN_MAX:
			return [Vector3.ONE, "`%s.%s` must be a number from 0 to %s; the level's lamps kept" % [FOUND_KEY,
				str(key), str(FOUND_GAIN_MAX)]]
		got[at] = value
	return [got, ""]


## Sprint 64b: scale the level's own lamps in `lamps` (found, not signals, not
## already [member Lamp.dark]) by `found` ([method read_found]): x gain, then x
## cold for a cold lamp (more blue than red) or x warm for the rest. A lamp
## [method cap_found] caps (over a floor at `floor_y`) stays within [constant
## FOUND_WARM_MAX]; a lamp scaled under [constant FOUND_WARM_MIN] goes dark (out
## of the table and the real lights), as the cap's rest does. Vector3.ONE leaves
## every lamp untouched. Returns how many were scaled.
static func apply_found(lamps: Array[Lamp], found: Vector3, floor_y: float) -> int:
	if found == Vector3.ONE:
		return 0
	var scaled: int = 0
	for lamp: Lamp in lamps:
		if lamp.added or lamp.dark or lamp.saturation > ACCENT_SATURATION:
			continue
		lamp.intensity *= found.x * (found.y if lamp.colour.b > lamp.colour.r else found.z)
		if capped_kind(lamp, floor_y):
			lamp.intensity = minf(lamp.intensity, FOUND_WARM_MAX)
		if lamp.intensity < FOUND_WARM_MIN:
			lamp.intensity = 0.0
			lamp.dark = true
		scaled += 1
	return scaled


## Sprint 63: a light file's `select` ([constant SELECT_KEY]) as [the choice,
## the reason it was refused ("" when it was not)]; absent or refused, `nearest`.
static func _read_select(document: Dictionary) -> Array:
	if not document.has(SELECT_KEY):
		return [SELECT_NEAREST, ""]
	var chosen: Variant = document[SELECT_KEY]
	if chosen is String and str(chosen) in [SELECT_NEAREST, SELECT_VIEW]:
		return [str(chosen), ""]
	return [SELECT_NEAREST, "`%s` must be `%s` or `%s`; `%s` kept" % [SELECT_KEY, SELECT_NEAREST, SELECT_VIEW,
		SELECT_NEAREST]]


## Sprint 63: a lamp's `shape` (an object with any of [constant SHAPE_KEYS],
## each a finite number within its [constant SHAPE_LIMITS]) as `{"shape":
## Vector4(falloff, decay, spill_radius, wash_spread), "shaped": bool,
## "spill_gain": float, "spill": bool}` -- a key left out keeps today's value,
## "shaped" says whether one of the four the shader reads was given and "spill"
## whether a spill key was (it acts on a modelled fixture only) -- or the reason
## (a String) it is refused.
static func read_shape(raw: Variant) -> Variant:
	if not raw is Dictionary:
		return "`shape` is not an object"
	var item: Dictionary = DictRead.as_dict(raw)
	for key: Variant in item:
		if not SHAPE_KEYS.has(str(key)):
			return "`shape` takes %s, not `%s`" % [", ".join(SHAPE_KEYS), str(key)]
	var got: Dictionary = {}
	for key: String in SHAPE_KEYS:
		if not item.has(key):
			continue
		var number: Variant = item[key]
		var span: Array = DictRead.as_array(SHAPE_LIMITS[key])
		var low: float = DictRead.as_float(span[0])
		var high: float = DictRead.as_float(span[1])
		if not (number is float or number is int):
			return "`shape.%s` must be a number" % key
		var value: float = DictRead.as_float(number)
		if is_nan(value) or value < low or value > high:
			return "`shape.%s` must be from %s to %s" % [key, str(low), str(high)]
		got[key] = value
	var shape: Vector4 = Vector4(DictRead.as_float(got.get("falloff", 0.0)),
		DictRead.as_float(got.get("decay", REAL_DECAY)),
		DictRead.as_float(got.get("spill_radius", SHAPE_SPILL_RADIUS)),
		DictRead.as_float(got.get("wash_spread", SHAPE_WASH_SPREAD)))
	var shaped: bool = got.has("falloff") or got.has("decay") or got.has("spill_radius") or got.has("wash_spread")
	return {"shape": shape, "shaped": shaped, "spill_gain": DictRead.as_float(got.get("spill_gain", 1.0)),
		"spill": got.has("spill_gain") or got.has("spill_radius")}


## Sprint 23: a lamp's `wash` (`{"gain", "reach", "width"}`) as Vector3(gain,
## reach, width), or the reason (a String) it is refused: an object with only
## [constant WASH_KEYS], each a finite number -- `gain` over 0 and up to
## [constant WASH_GAIN_MAX] (times the lamp's own strength), `reach` from
## [constant WASH_REACH_MIN] to [constant WASH_REACH_MAX] m down the wall,
## `width` from [constant WASH_WIDTH_MIN] to [constant WASH_WIDTH_MAX] m (the
## half-width at the lamp) -- on a lamp whose `out` (unit) is a wall's: its y
## at most [constant WASH_OUT_TILT].
static func read_wash(raw: Variant, out: Vector3) -> Variant:
	if not raw is Dictionary:
		return "`wash` is not an object"
	var item: Dictionary = DictRead.as_dict(raw)
	for key: Variant in item:
		if not WASH_KEYS.has(str(key)):
			return "`wash` takes %s, not `%s`" % [", ".join(WASH_KEYS), str(key)]
	var limits: Dictionary = {"gain": [0.0, WASH_GAIN_MAX], "reach": [WASH_REACH_MIN, WASH_REACH_MAX],
		"width": [WASH_WIDTH_MIN, WASH_WIDTH_MAX]}
	var got: Array[float] = []
	for key: String in WASH_KEYS:
		var number: Variant = item.get(key)
		var span: Array = DictRead.as_array(limits[key])
		var low: float = DictRead.as_float(span[0])
		var high: float = DictRead.as_float(span[1])
		if not (number is float or number is int):
			return "`wash.%s` must be a number" % key
		var value: float = DictRead.as_float(number)
		var inside: bool = value > low if key == "gain" else value >= low
		if is_nan(value) or not inside or value > high:
			return "`wash.%s` must be %s %s and at most %s, got %s" % [key,
				"over" if key == "gain" else "at least", str(low), str(high), str(number)]
		got.append(value)
	if absf(out.y) > WASH_OUT_TILT:
		return "a `wash` needs a lamp on a wall (`out` nearly horizontal)"
	return Vector3(got[0], got[1], got[2])


## A wet zone of a light file: `[Vector4(x, z, size x, size z), Vector2(strength,
## soft)]`, or null when `entry` is not an object with `at` and `size` of two
## finite numbers (the size positive and within [constant ZONE_SIZE_MAX]) and
## `strength` and `soft` finite numbers in (0, 1].
static func read_zone(entry: Variant) -> Variant:
	if not entry is Dictionary:
		return null
	var item: Dictionary = DictRead.as_dict(entry)
	var at: Variant = number_pair(item.get("at"), -ZONE_CENTRE_MAX, ZONE_CENTRE_MAX)
	var size: Variant = number_pair(item.get("size"), 0.0, ZONE_SIZE_MAX)
	var strength: Variant = item.get("strength", 1.0)
	var soft: Variant = item.get("soft", 0.5)
	if at == null or size == null:
		return null
	for number: Variant in [strength, soft]:
		if not (number is float or number is int):
			return null
		var value: float = DictRead.as_float(number)
		if is_nan(value) or not value > 0.0 or value > 1.0:
			return null
	var extent: Vector2 = size
	if not extent.x > 0.0 or not extent.y > 0.0:
		return null
	var centre: Vector2 = at
	return [Vector4(centre.x, centre.y, extent.x, extent.y),
		Vector2(DictRead.as_float(strength), DictRead.as_float(soft))]


## `raw` as a Vector2 of two finite numbers within `low`..`high`, or null.
static func number_pair(raw: Variant, low: float, high: float) -> Variant:
	if not raw is Array:
		return null
	var list: Array = DictRead.as_array(raw)
	if list.size() != 2:
		return null
	var out: Array[float] = []
	for number: Variant in list:
		if not (number is float or number is int):
			return null
		var value: float = DictRead.as_float(number)
		if is_nan(value) or value < low or value > high:
			return null
		out.append(value)
	return Vector2(out[0], out[1])


## The folder of the tracked light files, `--xxi-lights=` in `args`, or "".
static func lights_dir_from_args(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg.begins_with(LIGHTS_ARG):
			return arg.trim_prefix(LIGHTS_ARG)
	return ""


## `mission`'s light file: `<lights_dir>/<mission>.json` if it exists, else the
## override folder's `<hd_dir>/lights/<mission>.json`; "" when there is none.
static func light_file_path(mission: String, lights_dir: String, hd_dir: String) -> String:
	if mission.is_empty():
		return ""
	if not lights_dir.is_empty():
		var tracked: String = lights_dir.path_join(mission + ".json")
		if FileAccess.file_exists(tracked):
			return tracked
	if not hd_dir.is_empty():
		var shipped: String = hd_dir.path_join(LIGHTS_DIR).path_join(mission + ".json")
		if FileAccess.file_exists(shipped):
			return shipped
	return ""


## How much of `rgb` (0..1 bytes as floats) is a lamp, given the mean colour
## `around` it: the scene shader's `xxi_emissive`.
static func emissive(rgb: Color, around: Color) -> float:
	var value: float = maxf(rgb.r, maxf(rgb.g, rgb.b))
	var level: float = maxf(around.r, maxf(around.g, around.b))
	return smoothstep(0.15, 0.35, value - level) * smoothstep(0.5, 0.8, value)


## A page's lamp texels, summed per [constant BUCKET] block: four floats per
## block, `e, e*r, e*g, e*b`, row-major on a `SCAN / BUCKET` grid.
## `additive` takes every texel's own brightness instead (a light cone).
static func emissive_mask(page: Image, additive: bool = false) -> PackedFloat32Array:
	var image: Image = page.duplicate()
	if image.get_format() != Image.FORMAT_RGB8:
		image.convert(Image.FORMAT_RGB8)
	if image.get_width() != SCAN or image.get_height() != SCAN:
		image.resize(SCAN, SCAN, Image.INTERPOLATE_LANCZOS)
	var around: Image = image.duplicate()
	around.resize(AROUND, AROUND, Image.INTERPOLATE_TRILINEAR)
	around.resize(SCAN, SCAN, Image.INTERPOLATE_BILINEAR)
	var data: PackedByteArray = image.get_data()
	var mean: PackedByteArray = around.get_data()
	var grid: int = SCAN / BUCKET
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(grid * grid * 4)
	for y: int in range(SCAN):
		for x: int in range(SCAN):
			var at: int = (y * SCAN + x) * 3
			var top: int = maxi(data[at], maxi(data[at + 1], data[at + 2]))
			if top < (24 if additive else BRIGHT_FLOOR):
				continue
			var rgb: Color = Color8(data[at], data[at + 1], data[at + 2])
			var e: float = float(top) / 255.0 * ADD_WEIGHT if additive \
				else emissive(rgb, Color8(mean[at], mean[at + 1], mean[at + 2]))
			if e <= 0.0:
				continue
			var cell: int = ((y / BUCKET) * grid + x / BUCKET) * 4
			out[cell] += e
			out[cell + 1] += e * rgb.r
			out[cell + 2] += e * rgb.g
			out[cell + 3] += e * rgb.b
	return out


## `[e, r, g, b]` summed over the texels of `mask` under the uv box
## `low..high`, and the texel count of the box.
static func mask_sum(mask: PackedFloat32Array, low: Vector2, high: Vector2) -> Array[float]:
	var grid: int = SCAN / BUCKET
	var x0: float = clampf(low.x, 0.0, 1.0) * grid
	var y0: float = clampf(low.y, 0.0, 1.0) * grid
	var x1: float = clampf(high.x, 0.0, 1.0) * grid
	var y1: float = clampf(high.y, 0.0, 1.0) * grid
	var sums: Array[float] = [0.0, 0.0, 0.0, 0.0,
		maxf((x1 - x0) * (y1 - y0), 1.0 / float(BUCKET * BUCKET)) * BUCKET * BUCKET]
	for cy: int in range(floori(y0), mini(ceili(y1), grid)):
		var wy: float = minf(y1, cy + 1.0) - maxf(y0, float(cy))
		for cx: int in range(floori(x0), mini(ceili(x1), grid)):
			var w: float = wy * (minf(x1, cx + 1.0) - maxf(x0, float(cx)))
			var at: int = (cy * grid + cx) * 4
			for k: int in range(4):
				sums[k] += mask[at + k] * w
	return sums


## `point`'s weights on the triangle `a, b, c` (all in uv); a degenerate
## triangle answers its centre.
static func barycentric(point: Vector2, a: Vector2, b: Vector2, c: Vector2) -> Vector3:
	var v0: Vector2 = b - a
	var v1: Vector2 = c - a
	var v2: Vector2 = point - a
	var denominator: float = v0.dot(v0) * v1.dot(v1) - v0.dot(v1) * v0.dot(v1)
	if absf(denominator) < 1e-12:
		return Vector3(1.0, 1.0, 1.0) / 3.0
	var v: float = (v1.dot(v1) * v2.dot(v0) - v0.dot(v1) * v2.dot(v1)) / denominator
	var w: float = (v0.dot(v0) * v2.dot(v1) - v0.dot(v1) * v2.dot(v0)) / denominator
	return Vector3(1.0 - v - w, v, w)


## `node`'s transform through its 3D parents: the global one inside the
## tree, and the same answer for a scene built but not yet added.
static func placement(node: Node3D) -> Transform3D:
	var out: Transform3D = node.transform
	var parent: Node3D = node.get_parent() as Node3D
	while parent != null:
		out = parent.transform * out
		parent = parent.get_parent() as Node3D
	return out


## Every lamp in the scenery under `scenery`, strongest first.
static func find_lamps(scenery: Node, textures: Dictionary) -> Array[Lamp]:
	var ids: Dictionary = {}
	for kind: String in [MeshBuilder.PLAIN, MeshBuilder.KEYED]:
		var made: Dictionary = DictRead.as_dict(textures.get(kind, {}))
		for id: Variant in made:
			ids[made[id]] = id
	var masks: Dictionary = {}
	var local: Dictionary = {}
	var emitters: Array[Lamp] = []
	var stack: Array[Node] = [scenery]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var node3d: Node3D = node as Node3D
		if node3d != null and not node3d.visible:
			continue
		stack.append_array(node.get_children())
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		for surface: int in range(instance.mesh.get_surface_count()):
			var key: String = "%d/%d" % [instance.mesh.get_rid().get_id(), surface]
			if not local.has(key):
				local[key] = _surface_emitters(instance.mesh, surface,
					instance.get_active_material(surface), ids, masks, textures)
			var found: Array = local[key]
			for entry: Variant in found:
				var lamp: Lamp = entry
				var placed: Lamp = Lamp.new()
				placed.position = placement(instance) * lamp.position
				placed.power = lamp.power
				placed.colour = lamp.colour
				placed.page = lamp.page
				emitters.append(placed)
	return _clustered(emitters)


## A surface's emitting triangles, in the mesh's own space, `position` already
## stood off along the face's normal.
static func _surface_emitters(mesh: Mesh, surface: int, material: Material,
		ids: Dictionary, masks: Dictionary, textures: Dictionary) -> Array[Lamp]:
	var found: Array[Lamp] = []
	var variant: String = MeshBuilder.variant_of(material)
	var additive: bool = variant == MeshBuilder.VARIANT_ADD
	if not additive and not MeshBuilder.LIT_VARIANTS.has(variant):
		return found
	var shader_material: ShaderMaterial = material as ShaderMaterial
	var page: Variant = shader_material.get_shader_parameter(&"page")
	if page == null or not ids.has(page):
		return found
	var id: int = DictRead.as_int(ids[page])
	var page_name: String = MeshBuilder.page_name(textures, id)
	if MeshBuilder.SKY_PAGES.has(page_name):
		return found
	var mask_key: String = "%d/%s" % [id, additive]
	if not masks.has(mask_key):
		var source: Image = MeshBuilder.source_image(textures, id)
		masks[mask_key] = PackedFloat32Array() if source == null \
			else emissive_mask(source, additive)
	var mask: PackedFloat32Array = masks[mask_key]
	if mask.is_empty():
		return found
	var arrays: Array = mesh.surface_get_arrays(surface)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		indices = arrays[Mesh.ARRAY_INDEX]
	var count: int = indices.size() if not indices.is_empty() else vertices.size()
	if uvs.size() != vertices.size():
		return found
	var grid: int = SCAN / BUCKET
	for t: int in range(0, count - 2, 3):
		var a: int = indices[t] if not indices.is_empty() else t
		var b: int = indices[t + 1] if not indices.is_empty() else t + 1
		var c: int = indices[t + 2] if not indices.is_empty() else t + 2
		var cross: Vector3 = (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a])
		var area: float = cross.length() * 0.5
		if area <= 0.0:
			continue
		# Every lamp block of the page under the face, wrapped as the engine
		# wraps a tiled face, carried onto the face where it lies inside this
		# triangle: one emitter per block, its emitting area in m^2.
		var low: Vector2 = uvs[a].min(uvs[b]).min(uvs[c]) * grid
		var high: Vector2 = uvs[a].max(uvs[b]).max(uvs[c]) * grid
		var uv_cells: float = absf((uvs[b] - uvs[a]).cross(uvs[c] - uvs[a])) \
			* 0.5 * grid * grid
		if uv_cells <= 0.0 or (high.x - low.x) * (high.y - low.y) > MAX_FACE_CELLS:
			continue
		var cell_metres: float = area / uv_cells / float(BUCKET * BUCKET)
		for cy: int in range(floori(low.y), ceili(high.y)):
			for cx: int in range(floori(low.x), ceili(high.x)):
				var at: int = (posmod(cy, grid) * grid + posmod(cx, grid)) * 4
				var e: float = mask[at]
				if e <= 0.0:
					continue
				var weights: Vector3 = barycentric(Vector2(cx + 0.5, cy + 0.5) / grid,
					uvs[a], uvs[b], uvs[c])
				if weights.x < -0.02 or weights.y < -0.02 or weights.z < -0.02:
					continue
				var lamp: Lamp = Lamp.new()
				# Godot's front face is clockwise: the visible side is against
				# the right-handed cross product.
				lamp.position = vertices[a] * weights.x + vertices[b] * weights.y \
					+ vertices[c] * weights.z - cross.normalized() * STAND_OFF
				lamp.power = e * cell_metres
				lamp.colour = Color(mask[at + 1] / e, mask[at + 2] / e, mask[at + 3] / e)
				lamp.page = page_name
				found.append(lamp)
	return found


## Emitters merged within [constant CLUSTER_METRES], strongest first, specks
## dropped, and each given its reach and strength.
static func _clustered(emitters: Array[Lamp]) -> Array[Lamp]:
	emitters.sort_custom(func(p: Lamp, q: Lamp) -> bool: return p.power > q.power)
	var lamps: Array[Lamp] = []
	# Each lamp is measured from its strongest emitter, not from its moving
	# centre: a centre that follows its members drifts along a row of
	# fixtures and swallows them all.
	var seeds: PackedVector3Array = PackedVector3Array()
	for emitter: Lamp in emitters:
		var home: Lamp = null
		for i: int in range(lamps.size()):
			if seeds[i].distance_to(emitter.position) < CLUSTER_METRES:
				home = lamps[i]
				break
		if home == null:
			var fresh: Lamp = Lamp.new()
			fresh.position = emitter.position
			fresh.power = emitter.power
			fresh.colour = Color(emitter.colour.r * emitter.power,
				emitter.colour.g * emitter.power, emitter.colour.b * emitter.power)
			fresh.page = emitter.page
			lamps.append(fresh)
			seeds.append(emitter.position)
			continue
		var total: float = home.power + emitter.power
		home.position = (home.position * home.power + emitter.position * emitter.power) / total
		home.power = total
		home.colour += Color(emitter.colour.r * emitter.power,
			emitter.colour.g * emitter.power, emitter.colour.b * emitter.power, 0.0)
	var kept: Array[Lamp] = []
	for lamp: Lamp in lamps:
		if lamp.power < MIN_POWER:
			continue
		var mean: Color = Color(lamp.colour.r / lamp.power,
			lamp.colour.g / lamp.power, lamp.colour.b / lamp.power)
		var top: float = maxf(mean.r, maxf(mean.g, mean.b))
		mean = Color(mean.r / top, mean.g / top, mean.b / top)
		# Only a red lamp is a signal; every other colour is a practical's,
		# and the design gives it its light.
		var marks: bool = is_signal(mean)
		lamp.saturation = mean.s if marks else minf(mean.s, ACCENT_SATURATION)
		lamp.colour = mean if marks else design_colour(lamp.page)
		# Look-development tuning (Sprint 16), set by eye on _C_141 at the
		# game camera against the mood board: the reach and gain per lamp
		# size, and the signal lamps' share. Sprint 17 replaces it.
		var size: float = sqrt(lamp.power)
		lamp.size = clampf(SIZE_PER_ROOT_POWER * size, SIZE_MIN, SIZE_MAX)
		# Look pass 3: a warm lamp's reach is two to three grid cells (4 to 6 m).
		lamp.radius = clampf(4.0 + 3.0 * size, 4.0, 6.0)
		# A linear gain at the lamp: the pool takes the floor to a few times
		# the dimmed ambient.
		lamp.intensity = clampf(1.2 + 4.0 * size, 1.2, 3.0)
		# A saturated lamp is a signal, not a fixture: it marks, it does not
		# light the room.
		if lamp.saturation > ACCENT_SATURATION:
			lamp.radius *= 0.5
			lamp.intensity *= 0.3
		kept.append(lamp)
	kept.sort_custom(func(p: Lamp, q: Lamp) -> bool: return p.power > q.power)
	return kept


## A practical's light colour from [constant LIGHT_DESIGN] by the `page` it
## glows on, [constant PRACTICAL] for a page not listed.
static func design_colour(page: String) -> Color:
	var designed: Color = LIGHT_DESIGN.get(page, PRACTICAL)
	return designed


## Whether a lamp of mean colour `mean` is a signal -- saturated and red --
## which keeps its own colour and marks rather than lights.
static func is_signal(mean: Color) -> bool:
	return mean.s > ACCENT_SATURATION and (mean.h < SIGNAL_HUE or mean.h > 1.0 - SIGNAL_HUE)


## Sprint 24: the ground [method _raise] lights: `focus` with its height
## replaced by `where`'s `floor_y` (the map's floor, the enterable cells' own
## height) when that is a float -- not the height the opening camera aims at,
## 1.8 m over the floor on _C_140.
static func ground_of(focus: Vector3, where: Dictionary) -> Vector3:
	var ground: Vector3 = focus
	if where.get("floor_y") is float:
		ground.y = DictRead.as_float(where["floor_y"])
	return ground


## Sprint 24: whether a lamp that is not the beacon may take one of the
## [constant SHADOWED] real lights: not a signal, an added lamp only with its
## `shadow` flag, never a [member Lamp.dark] lamp, never a capped one ([method
## capped_kind] over a floor at `floor_y`; the near-field cap).
static func takes_real_light(lamp: Lamp, floor_y: float) -> bool:
	return lamp.saturation <= ACCENT_SATURATION and (not lamp.added or lamp.shadow) \
		and not lamp.dark and not capped_kind(lamp, floor_y)


## Sprint 24: the lamps that light, in their order: every one but the [member
## Lamp.dark] ones, which leave the shader's table.
static func lit_lamps(lamps: Array[Lamp]) -> Array[Lamp]:
	var out: Array[Lamp] = []
	for lamp: Lamp in lamps:
		if not lamp.dark:
			out.append(lamp)
	return out


## Sprint 24: whether [method cap_found] caps `lamp` over a floor at `floor_y`:
## found (not added), not a signal, warm (more red than blue), at or under
## [constant CEILING_METRES] over the floor.
static func capped_kind(lamp: Lamp, floor_y: float) -> bool:
	return not lamp.added and lamp.saturation <= ACCENT_SATURATION \
		and lamp.colour.r > lamp.colour.b and lamp.position.y - floor_y <= CEILING_METRES


## The pool's fall-off of the scene shader's `xxi_lamp_light`: near^2 (3 - 2
## near), near = 1 - distance / reach.
static func pool_falloff(distance: float, reach: float) -> float:
	var near: float = maxf(1.0 - distance / maxf(reach, 1e-3), 0.0)
	return near * near * (3.0 - 2.0 * near)


## Sprint 24: cap the found lamps of [method capped_kind] (see [constant
## FOUND_WARM_MAX]) in place, in a fixed order (strongest first, then by their
## place in `lamps`), so the result is the same on every run. Returns how many
## went [member Lamp.dark]. Presentation only.
static func cap_found(lamps: Array[Lamp], floor_y: float) -> int:
	var order: Array[int] = []
	for index: int in range(lamps.size()):
		if capped_kind(lamps[index], floor_y):
			order.append(index)
	order.sort_custom(func(p: int, q: int) -> bool:
		if lamps[p].intensity != lamps[q].intensity:
			return lamps[p].intensity > lamps[q].intensity
		return p < q)
	var kept: Array[Lamp] = []
	var darkened: int = 0
	for index: int in order:
		var lamp: Lamp = lamps[index]
		lamp.radius = minf(lamp.radius, FOUND_WARM_REACH)
		var taken: float = 0.0
		for other: Lamp in kept:
			taken += other.intensity * pool_falloff(other.position.distance_to(lamp.position), other.radius)
		lamp.intensity = minf(minf(lamp.intensity, FOUND_WARM_MAX), FOUND_WARM_SUM - taken)
		if lamp.intensity < FOUND_WARM_MIN:
			lamp.intensity = 0.0
			lamp.dark = true
			darkened += 1
			continue
		kept.append(lamp)
	return darkened


## The lights, the table, the contact pass and the glow. `focus` is the
## ground the camera opened on: a lamp more than [constant CEILING_METRES]
## above it hangs overhead and lays a pool on the floor.
func _raise(camera: Camera3D, focus: Vector3) -> void:
	_camera = camera
	_floor_y = focus.y
	var darkened: int = cap_found(lamps, _floor_y)
	if darkened > 0:
		print("xxi: %d found lamps capped to nothing" % darkened)
	# Sprint 64b: the light file's `found` gains, after the cap (whose sums read the
	# lamps as the level gives them).
	var scaled: int = apply_found(lamps, _found, _floor_y)
	if scaled > 0:
		print("xxi: %d found lamps scaled by the light file's `found` %s" % [scaled, str(_found)])
	var beacon: Lamp = null
	for lamp: Lamp in lamps:
		var c: Color = lamp.colour
		if not lamp.added and c.r > 0.6 and c.r > 1.8 * c.g and c.r > 1.8 * c.b \
				and (beacon == null or lamp.power > beacon.power):
			beacon = lamp
	for index: int in range(lamps.size()):
		var lamp: Lamp = lamps[index]
		lamp.phase = float(index) * 7.31
		lamp.beacon = lamp == beacon
		# The designed practicals burn steady; one found lamp in
		# FLICKER_EVERY fails now and then. Sprint 280: a light file's `flicker`
		# (flick_amp > 0) only ever sits on an added lamp, and the beacon is
		# always a found one, so the two never meet; the beacon is excluded
		# here all the same, so that a future beacon that is also an added lamp
		# keeps its sweep (_animate takes the flicker branch first).
		lamp.flickers = not lamp.beacon and ((not lamp.added \
			and index % FLICKER_EVERY == FLICKER_EVERY - 1) or lamp.flick_amp > 0.0)
		lamp.height = lamp.position.y - focus.y
		lamp.pool = lamp.height > CEILING_METRES \
			and lamp.saturation <= ACCENT_SATURATION
		if lamp.size <= 0.0:
			lamp.size = SIZE_MIN
		if lamp.pool_kind:
			# Sprint 63: the light file's pool keeps its own reach across the floor
			# and its strength, at any height.
			lamp.pool = true
		elif lamp.pool:
			# Its pool on the floor below, whatever the height (the table's
			# negative radius: reach measured across the floor). Look pass 3: a
			# warm lamp high on a wall is a spill, not a pool -- it lights the
			# floor only at its foot (WARM_POOL_METRES, WARM_POOL_GAIN), so the
			# warm tones stay inside the real practicals' reach.
			var cold: bool = lamp.colour.b > lamp.colour.r
			lamp.radius = POOL_METRES if cold else WARM_POOL_METRES
			if not cold and not lamp.added:
				lamp.intensity *= WARM_POOL_GAIN
		if lamp.beacon:
			# Look-development tuning (Sprint 16, by eye on _C_141): the
			# beacon's sweep, its strength, reach and width.
			var spot: SpotLight3D = SpotLight3D.new()
			spot.name = "Beacon"
			spot.light_color = lamp.colour
			# Sprint 17: halved; at 2.2 its spot read as a blown-out red blob
			# on the floor (critic, round 1).
			spot.light_energy = 1.1
			spot.light_specular = 0.0
			spot.spot_range = 9.0
			spot.spot_angle = 20.0
			spot.spot_attenuation = 1.2
			spot.position = lamp.position
			_spare_fixtures(spot)
			add_child(spot)
			lamp.light = spot
		elif takes_real_light(lamp, _floor_y):
			_fixtures.append(lamp)
		if lamp.added and lamp.fixture:
			_add_fixture(lamp)
	# The shadow budget: a pool of real lights, handed to the fixtures
	# nearest the ground the camera looks at ([method _assign_shadows]).
	for i: int in range(pool_size(_perf) if not _off.has("lamps") else 0):
		var cone: SpotLight3D = SpotLight3D.new()
		cone.name = "ShadowCone%d" % i
		cone.spot_angle_attenuation = 0.5
		cone.spot_attenuation = 0.0
		cone.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
		var omni: OmniLight3D = OmniLight3D.new()
		omni.name = "ShadowLamp%d" % i
		omni.omni_attenuation = REAL_DECAY
		for light: Light3D in [cone, omni]:
			light.light_specular = 0.0
			light.shadow_enabled = not _off.has("shadows") and i < shadowed_size(_perf)
			light.shadow_bias = 0.08
			light.shadow_normal_bias = 1.5
			light.shadow_caster_mask = lamp_casters(_perf)
			light.visible = false
			_spare_fixtures(light)
			add_child(light)
		_cones.append(cone)
		_omnis.append(omni)
	_table = Image.create_empty(TABLE_LIMIT, TABLE_ROWS, false, Image.FORMAT_RGBAF)
	_write_zones()
	_table_texture = ImageTexture.create_from_image(_table)
	RenderingServer.global_shader_parameter_set(GLOBAL_TABLE, _table_texture)
	_fire = OmniLight3D.new()
	_fire.name = "WeaponFire"
	_fire.light_specular = 0.0
	_fire.omni_attenuation = 1.4
	_fire.shadow_enabled = fire_shadowed(_off, _perf)
	_fire.shadow_bias = 0.08
	_fire.shadow_normal_bias = 1.5
	_fire.shadow_caster_mask = lamp_casters(_perf)
	_fire.visible = false
	_spare_fixtures(_fire)
	add_child(_fire)
	if not _off.has("warmup") and not _off.has("fire"):
		_fire_warm = FIRE_WARM_FRAMES
	if not _off.has("ao"):
		_ao = MeshInstance3D.new()
		_ao.name = "XxiContact"
		var quad: QuadMesh = QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		_ao.mesh = quad
		var ao_material: ShaderMaterial = ShaderMaterial.new()
		ao_material.shader = load(AO_SHADER)
		ao_material.render_priority = Material.RENDER_PRIORITY_MIN
		_ao.material_override = ao_material
		_ao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ao.extra_cull_margin = 16384.0
		camera.add_child(_ao)
	_add_post_mask(camera)
	if _perf.has(PERF_LIGHTMAP) and not _off.has("lamps"):
		_bake_light_map()
	_animate(0.0)


## Sprint 217 (`--xxi-perf=lightmap`): the far field. The table holds 32 lamps and the real pool 3; a
## mission has hundreds (442 on _C_115), so a zoomed-out view lights only its nearest 35. Every lamp
## of the level (and the light file's plain fill lamps: no shadow flag, shape, wash or spill; not the beacon) has its
## pool baked into a floor-level light map (0.5 m texels over the lamps' own extent), read by the
## scene shader and the props' pass (one fetch a pixel, any number of lamps). A lamp leaves the map
## while the table or a real light draws it (and returns when it is let go), so the near field is
## drawn exactly as before and nothing is lit twice. Presentation only.
const MAP_METRES: float = 0.5
const MAP_MAX_SIDE: int = 384
const MAP_FADE: float = 2.5
const MAP_WALL: float = 0.5
var _map_data: PackedFloat32Array = PackedFloat32Array()
var _map_size: Vector2i = Vector2i.ZERO
var _map_lo: Vector2 = Vector2.ZERO
var _map_step: float = MAP_METRES
var _map_in: Dictionary = {}  # lamp -> current baked share
var _map_pixels: Image = null
var _map_lamps: Array[Lamp] = []
var _map_texture: ImageTexture = null
var _map_rect: Vector4 = Vector4.ZERO


func _bake_light_map() -> void:
	var started: int = Time.get_ticks_usec()
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for lamp: Lamp in lamps:
		if lamp.dark or lamp.beacon or lamp.intensity <= 0.0 or (lamp.added and (lamp.shaped or lamp.shadow or lamp.wash.x > 0.0 or lamp.spill.y > 0.0)):
			continue
		_map_lamps.append(lamp)
		lo = Vector2(minf(lo.x, lamp.position.x - lamp.radius), minf(lo.y, lamp.position.z - lamp.radius))
		hi = Vector2(maxf(hi.x, lamp.position.x + lamp.radius), maxf(hi.y, lamp.position.z + lamp.radius))
	if _map_lamps.is_empty():
		return
	_map_step = maxf(MAP_METRES, maxf(hi.x - lo.x, hi.y - lo.y) / float(MAP_MAX_SIDE))
	_map_lo = lo
	_map_size = Vector2i(ceili((hi.x - lo.x) / _map_step) + 1, ceili((hi.y - lo.y) / _map_step) + 1)
	_map_data.resize(_map_size.x * _map_size.y * 4)
	for lamp: Lamp in _map_lamps:
		_map_toggle(lamp, true)
	_map_pixels = _map_image()
	_map_texture = ImageTexture.create_from_image(_map_pixels)
	_map_rect = Vector4(lo.x, lo.y, 1.0 / (float(_map_size.x) * _map_step), 1.0 / (float(_map_size.y) * _map_step))
	RenderingServer.global_shader_parameter_set(&"xxi_lightmap", _map_texture)
	RenderingServer.global_shader_parameter_set(&"xxi_lightmap_height", Vector4(_floor_y, MAP_FADE, MAP_WALL, 0.0))
	_publish_map()
	print("xxi: light map %dx%d at %.2f m, %d lamps baked (of %d), %d ms" % [_map_size.x, _map_size.y, _map_step,
		_map_lamps.size(), lamps.size(), (Time.get_ticks_usec() - started) / 1000])


## `lamp`'s pool added to (`on`) or taken out of the map's data, as the scene shader's table would draw it for an
## upward-facing point on the floor.
func _map_toggle(lamp: Lamp, on: bool) -> void:
	var _changed: bool = _map_weight(lamp, 1.0 if on else 0.0)


func _map_weight(lamp: Lamp, weight: float) -> bool:
	var sign_: float = weight - DictRead.as_float(_map_in.get(lamp, 0.0))
	if sign_ == 0.0:
		return false
	if weight > 0.0:
		_map_in[lamp] = weight
	else:
		_map_in.erase(lamp)
	var r: float = lamp.radius
	var k: Vector3 = Vector3(lamp.colour.r, lamp.colour.g, lamp.colour.b) * lamp.intensity * sign_
	var w: int = _map_size.x
	var i0: int = maxi(floori((lamp.position.x - r - _map_lo.x) / _map_step), 0)
	var i1: int = mini(ceili((lamp.position.x + r - _map_lo.x) / _map_step), w - 1)
	var j0: int = maxi(floori((lamp.position.z - r - _map_lo.y) / _map_step), 0)
	var j1: int = mini(ceili((lamp.position.z + r - _map_lo.y) / _map_step), _map_size.y - 1)
	var up: float = lamp.position.y - _floor_y
	for j: int in range(j0, j1 + 1):
		var dz: float = lamp.position.z - (_map_lo.y + (float(j) + 0.5) * _map_step)
		for i: int in range(i0, i1 + 1):
			var dx: float = lamp.position.x - (_map_lo.x + (float(i) + 0.5) * _map_step)
			var flat: float = sqrt(dx * dx + dz * dz)
			var dist: float = maxf(sqrt(flat * flat + up * up), 1e-3)
			var reach: float = flat if lamp.pool else dist
			var near: float = maxf(1.0 - reach / r, 0.0)
			if near <= 0.0:
				continue
			var facing: float = clampf((up / dist + 0.35) / 1.35, 0.0, 1.0)
			var f: float = near * near * (3.0 - 2.0 * near) * facing
			var at: int = (j * w + i) * 4
			_map_data[at] += k.x * f
			_map_data[at + 1] += k.y * f
			_map_data[at + 2] += k.z * f
			# Keep float accumulation, but refresh only touched half-float pixels after baking.
			if _map_pixels != null:
				_map_pixels.set_pixel(i, j, Color(_map_data[at], _map_data[at + 1], _map_data[at + 2], 0.0))
	return true


func _map_image() -> Image:
	var image: Image = Image.create_from_data(_map_size.x, _map_size.y, false, Image.FORMAT_RGBAF, _map_data.to_byte_array())
	image.convert(Image.FORMAT_RGBAH)
	return image


## After the table and the real lights are chosen: a lamp one of them draws leaves the map, a lamp let go returns.
func _map_sync() -> void:
	if _map_texture == null:
		return
	var drawn: Dictionary = {}
	for lamp: Lamp in _table_lamps:
		drawn[lamp] = _fade_of(lamp)
	for lamp: Lamp in _fixtures:
		if lamp.light != null or lamp.folded:
			drawn[lamp] = 1.0
	var changed: bool = false
	for lamp: Lamp in _map_lamps:
		if not drawn.has(lamp) and _map_in.get(lamp, 0.0) == 1.0:
			continue
		if _map_weight(lamp, 1.0 - DictRead.as_float(drawn.get(lamp, 0.0))):
			changed = true
	if changed:
		_map_texture.update(_map_pixels)


func _publish_map() -> void:
	RenderingServer.global_shader_parameter_set(&"xxi_lightmap_rect", _map_rect if _active and not _off.has("lamps") else Vector4.ZERO)


## Phase 4b: the tone curve's baked fill reaches the shaders as two globals ([constant XxiTone.FILL_GLOBAL], lit surfaces and
## [constant XxiTone.FLAT_GLOBAL], the pack's unshaded ones): 0 without a curve, while the look is off, and for a mission whose pack
## was lit for a curve with a toe of its own ([method set_pack_toned]); the shaders then add nothing.
func _publish_fill() -> void:
	var values: Dictionary = published_fill()
	RenderingServer.global_shader_parameter_set(XxiTone.FILL_GLOBAL, values["fill"])
	RenderingServer.global_shader_parameter_set(XxiTone.FLAT_GLOBAL, values["flat"])
	RenderingServer.global_shader_parameter_set(XxiTone.TOE_GLOBAL, values["toe"])


## What [method _publish_fill] sends to the shaders right now: {"fill": float, "flat": float, "toe": Vector2}. The headless renderer
## returns Nil for a global shader parameter read back, so the suite checks these values and not RenderingServer.
func published_fill() -> Dictionary:
	var curve: String = _tone if _active and not _pack_toned else XxiTone.OFF_CURVE
	return {"fill": XxiTone.fill_of(curve), "flat": XxiTone.flat_of(curve), "toe": XxiTone.toe_of(curve)}


## Phase 4b: main tells the look, once the scenery pack is built, whether the pack named a tonemap curve of its own
## ([member XxiScenery.pack_tonemap]); the fill is then left out for this mission.
func set_pack_toned(toned: bool) -> void:
	_pack_toned = toned
	_publish_fill()


## Sprint 58, `postaa`: hangs the geometry-edge mask main's [XxiPostAa] pass
## reads ([method XxiPostAa.mask_quad]) under `camera`; nothing without the
## part.
func _add_post_mask(camera: Camera3D) -> void:
	if _perf.has(PERF_POST_AA):
		_post_mask = XxiPostAa.mask_quad()
		camera.add_child(_post_mask)


## `lamp`'s fixture, for a practical the mission's light file adds (look pass
## 3): a dark backplate on the wall behind it, a bracket arm, a hood leaning
## back over the lamp, the lamp's small hot core, its soft halo and the faint
## beam cone hung below. A vertical `out` (a lamp on a ceiling or a floor) is
## turned about the x axis instead of the up axis. Presentation only, no
## collision.
func _add_fixture(lamp: Lamp) -> void:
	var fixture: Node3D = Node3D.new()
	fixture.name = "Fixture"
	fixture.position = lamp.position
	add_child(fixture)
	var wall: Vector3 = -lamp.out
	var up: Vector3 = Vector3.UP if absf(lamp.out.y) < 0.9 else Vector3.RIGHT
	var facing: Basis = Basis.looking_at(lamp.out, up)
	var dark: StandardMaterial3D = StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = PLATE_COLOUR
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	var plate: MeshInstance3D = MeshInstance3D.new()
	var plate_box: BoxMesh = BoxMesh.new()
	plate_box.size = PLATE_SIZE
	plate.mesh = plate_box
	plate.position = wall * (WALL_OFFSET - PLATE_SIZE.z * 0.5)
	plate.basis = facing
	var arm: MeshInstance3D = MeshInstance3D.new()
	var arm_box: BoxMesh = BoxMesh.new()
	arm_box.size = ARM_SIZE
	arm.mesh = arm_box
	arm.position = wall * (WALL_OFFSET - PLATE_SIZE.z - ARM_SIZE.z * 0.5)
	arm.basis = facing
	# The hood: an open cone over the core, leaning back towards the wall; its
	# axis is the hall's up (or the lamp's own back, for a vertical fixture).
	var lean: float = deg_to_rad(HOOD_LEAN)
	var axis: Vector3 = (Vector3.UP * cos(lean) + wall * sin(lean)).normalized()
	var hood: MeshInstance3D = MeshInstance3D.new()
	var shade: CylinderMesh = CylinderMesh.new()
	shade.top_radius = HOOD_TOP
	shade.bottom_radius = HOOD_FOOT
	shade.height = HOOD_HEIGHT
	shade.cap_bottom = false
	hood.mesh = shade
	hood.position = axis * HOOD_LIFT
	hood.basis = Basis(Quaternion(Vector3.UP, axis))
	# Sprint 22: a lamp a pillar carries sits in the pillar's housing instead of a
	# backplate, an arm and a hood. Sprint 29: a modelled fixture ([method
	# _model_fixture]) replaces the bracket and the glass; a tripod lamp left
	# without its model hangs no bracket in the air.
	var model: Node3D = _model_fixture(lamp, fixture)
	var bare: bool = lamp.housed or model != null 		or (lamp.model == "tripod" and not _models.is_empty())
	var bracket: Array[MeshInstance3D] = [plate, arm, hood]
	if bare:
		bracket.clear()
	for part: MeshInstance3D in bracket:
		part.material_override = dark
		fixture.add_child(part)
	var glass: MeshInstance3D = MeshInstance3D.new()
	var dome: SphereMesh = SphereMesh.new()
	dome.radius = GLASS_RADIUS
	dome.height = GLASS_RADIUS * 2.0
	glass.mesh = dome
	var lit: StandardMaterial3D = StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color(lamp.colour.r * GLASS_GAIN, lamp.colour.g * GLASS_GAIN,
		lamp.colour.b * GLASS_GAIN)
	glass.material_override = lit
	if model == null:
		fixture.add_child(glass)
	var halo: MeshInstance3D = MeshInstance3D.new()
	var disc: QuadMesh = QuadMesh.new()
	disc.size = Vector2(HALO_RADIUS * 2.0, HALO_RADIUS * 2.0)
	halo.mesh = disc
	var glow: ShaderMaterial = ShaderMaterial.new()
	glow.shader = load(HALO_SHADER)
	glow.set_shader_parameter(&"colour", Vector3(lamp.colour.r, lamp.colour.g,
		lamp.colour.b))
	halo.material_override = glow
	fixture.add_child(halo)
	var cone: MeshInstance3D = MeshInstance3D.new()
	var shape: CylinderMesh = CylinderMesh.new()
	shape.top_radius = GLASS_RADIUS
	shape.bottom_radius = CONE_FOOT
	shape.height = CONE_HEIGHT
	shape.cap_top = false
	shape.cap_bottom = false
	cone.mesh = shape
	cone.position = Vector3(0.0, -CONE_HEIGHT * 0.5, 0.0)
	var beam: ShaderMaterial = ShaderMaterial.new()
	beam.shader = load(CONE_SHADER)
	beam.set_shader_parameter(&"colour", Vector3(lamp.colour.r, lamp.colour.g,
		lamp.colour.b))
	beam.set_shader_parameter(&"height", CONE_HEIGHT)
	cone.material_override = beam
	for part: GeometryInstance3D in [plate, arm, hood, glass, halo, cone]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if bare:
		for part: MeshInstance3D in [plate, arm, hood]:
			part.free()
	if model != null:
		glass.free()
		# Sprint 29: a modelled lens is its own bright source -- a strip has no
		# round halo, the others a fainter one; a tripod's head aims ahead, so no
		# beam hangs down round its mast.
		if lamp.built == "strip":
			halo.free()
		else:
			glow.set_shader_parameter(&"strength", MODEL_HALO)
			# Sprint 30: a larger, steeper disc (MODEL_HALO_RADIUS), round the
			# model's own lens (a lamp sunk into its wall had half its halo in it).
			disc.size = Vector2(MODEL_HALO_RADIUS * 2.0, MODEL_HALO_RADIUS * 2.0)
			glow.set_shader_parameter(&"falloff", MODEL_HALO_FALLOFF)
			glow.set_shader_parameter(&"far_grow", MODEL_HALO_FAR_GROW)
			glow.set_shader_parameter(&"far_gain", MODEL_HALO_FAR_GAIN)
			var lens_at: Vector3 = model.get_meta(LENS_META, Vector3.ZERO)
			halo.position = lens_at
		if lamp.built == "tripod":
			cone.free()
			return
	fixture.add_child(cone)
	lamp.beam = beam


## Sprint 29: whether a lamp of the light file wants a fixture (only then are
## the models read).
func _wants_models() -> bool:
	for lamp: Lamp in lamps:
		if lamp.added and lamp.fixture:
			return true
	return false


## Sprint 29: the fixture models of the folder beside the light files
## ([method XxiFixtures.folder]), loaded for [method _raise]; none (the look pass's
## brackets) when there is no folder or its manifest is refused.
func _load_models(lights_dir: String, hd_dir: String) -> void:
	var dir: String = XxiFixtures.folder(lights_dir, hd_dir)
	if dir.is_empty():
		return
	var read: Dictionary = XxiFixtures.read_manifest(XxiMaterials.parse_json(
		FileAccess.get_file_as_string(dir.path_join(XxiFixtures.MANIFEST))))
	if not DictRead.as_string(read["reason"]).is_empty():
		push_warning("xxi: %s: %s" % [dir.path_join(XxiFixtures.MANIFEST),
			DictRead.as_string(read["reason"])])
	_model_info = DictRead.as_dict(read["models"])
	_models = XxiFixtures.load_models(dir, read)


## Sprint 29: while fixture models are loaded, `light` (one of this node's own:
## a shadowed lamp, the beacon, weapon fire) leaves their layer out ([constant
## XxiFixtures.LAYER]): a lamp's real light stands at its own glass. Without
## models nothing changes.
func _spare_fixtures(light: Light3D) -> void:
	if not _models.is_empty():
		light.light_cull_mask = light.light_cull_mask & ~XxiFixtures.LAYER


func _free_models() -> void:
	for key: Variant in _models:
		var template: Node3D = _models[key]
		template.free()
	_models = {}
	_scenery = null
	_probe_cache = {}


## `lamp`'s modelled fixture ([XxiFixtures]) under `fixture` (the node at the
## lamp), or null when it gets none: the models are not loaded (or
## `--xxi-off=fixtures`), its model is missing, or a tripod cannot stand there --
## its lens not at the tripod's height over the floor ([method
## XxiFixtures.tripod_problem]) or its feet in an enterable cell or an add-on's
## footprint (refused by name). A wall model stands on the surface behind the
## lamp ([method XxiFixtures.mount_depth]): its carrier's face, else the look
## pass's [constant WALL_OFFSET].
func _model_fixture(lamp: Lamp, fixture: Node3D) -> Node3D:
	if _models.is_empty():
		return null
	var model_name: String = XxiFixtures.model_for(lamp.model,
		lamp.carrier.type if lamp.carrier != null else "")
	if not _models.has(model_name):
		return null
	var info: Dictionary = DictRead.as_dict(_model_info[model_name])
	var lens: Vector3 = info["lens"]
	var kind: String = DictRead.as_string(info["kind"])
	if kind == "wall" and absf(lamp.out.normalized().y) > 0.9:
		# A ceiling or floor lamp: no wall model fits it; it keeps the bracket.
		return null
	var label: String = lamp.name if not lamp.name.is_empty() else str(lamp.position)
	var mount: float = XxiFixtures.mount_depth(lamp.position, lamp.carrier, WALL_OFFSET)
	var facing: Vector3 = lamp.out
	if kind == "wall" and lamp.carrier == null and _scenery != null:
		# A bare lamp: its wall measured on the scenery, else the look pass's offset.
		# Sprint 30: a wall that is not square to the lamp turns the model to it,
		# standing on the wall's plane at the foot of the lamp's perpendicular.
		var to_world: Transform3D = placement(self)
		var wall: Dictionary = XxiFixtures.wall_behind(_scenery, to_world * lamp.position,
			to_world.basis * lamp.out, XxiFixtures.WALL_REACH, _probe_cache)
		var found: float = DictRead.as_float(wall["distance"])
		if found >= -XxiFixtures.WALL_SUNK and found <= XxiFixtures.WALL_REACH:
			mount = found
			var normal: Vector3 = wall["normal"]
			var turned: Vector3 = XxiFixtures.wall_facing(to_world.basis.inverse() * normal, lamp.out)
			if turned != Vector3.ZERO:
				var hit: Vector3 = lamp.position - lamp.out.normalized() * found
				facing = turned
				mount = (lamp.position - hit).dot(turned)
	var where: Transform3D = XxiFixtures.placement(kind, lens, lamp.position, facing, mount,
		_floor_y)
	if kind == "floor":
		var problem: String = XxiFixtures.tripod_problem(lamp.position, lens, _floor_y)
		var feet: Rect2 = XxiFixtures.foot_rect(where.origin,
			DictRead.as_float(info["foot_radius"]))
		var cell: int = XxiProps.rect_blocks(feet, _open_cells)
		if problem.is_empty() and cell >= 0:
			problem = "its feet reach into the enterable cell centred at %s" % str(_open_cells[cell])
		var feet_at: Vector3 = placement(self) * where.origin
		if problem.is_empty() and _scenery != null and XxiFixtures.occupied(_scenery, feet_at,
				DictRead.as_float(info["foot_radius"]), feet_at.y, DictRead.as_float(info["height"]),
				_probe_cache):
			problem = "the scenery stands in its place"
		if problem.is_empty():
			for entry: Variant in _kept_props:
				var prop: XxiProps.Prop = entry
				if XxiProps.footprint(prop).intersects(feet):
					problem = "its feet stand on the add-on %s" % prop.type
					break
		if not problem.is_empty():
			push_warning("xxi: lamp `%s`: no %s: %s" % [label, model_name, problem])
			return null
	var template: Node3D = _models[model_name]
	var made: Node3D = XxiFixtures.instance(template, lamp.colour, lamp.intensity,
		placement(self) * (where * lens), DictRead.as_float(XxiFixtures.SPILL_REACH[model_name]))
	made.name = "Model"
	made.transform = Transform3D(where.basis, where.origin - lamp.position)
	made.set_meta(LENS_META, where * lens - lamp.position)
	fixture.add_child(made)
	lamp.built = model_name
	if kind == "wall":
		_dress_wall(lamp, fixture, where, lens, model_name)
	return made


## Sprint 30: a modelled wall fixture's spill on its wall ([method
## XxiFixtures.spill], into the table with the lamp's row) and the grime film
## under it ([method XxiFixtures.grime]; `--xxi-off=spill`, `grime`). `where` is
## the model's placement (this node's space), `lens` its lens centre in it. The
## grime runs down a pillar's face as far as the pillar's lamp hangs over its
## foot; down a wall (a bare lamp, a housing's wall) as far as the scenery's
## wall stays one plane under it ([method XxiFixtures.wall_run]).
func _dress_wall(lamp: Lamp, fixture: Node3D, where: Transform3D, lens: Vector3, model_name: String) -> void:
	if not _off.has("spill"):
		lamp.spill = XxiFixtures.spill(model_name, lamp.intensity, where.basis.z,
			(lamp.position - where.origin).dot(where.basis.z))
		# Sprint 63: a shape's spill gain (1 without one, left as it was).
		if lamp.spill_gain != 1.0:
			lamp.spill.y *= lamp.spill_gain
		if lamp.carrier != null and lamp.carrier.type == "pillar":
			# The shaft's half-width (its bands, at full width, stand clear of the lamp).
			var shaft: float = lamp.carrier.size.x
			if XxiProps.has_bands(lamp.carrier):
				shaft -= XxiProps.BAND_INSET * 2.0
			lamp.spill_edge = shaft * 0.5
	if _off.has("grime"):
		return
	var longest: float = DictRead.as_float(XxiFixtures.GRIME_LONGEST[model_name])
	var width: float = DictRead.as_float(XxiFixtures.GRIME_WIDTH[model_name])
	var lens_at: Vector3 = where * lens
	var out: Vector3 = where.basis.z
	var plane: float = INF
	var run: float = 0.0
	if lamp.carrier != null and lamp.carrier.type == "pillar":
		# The pillar's face: the model stands on it (mount_depth); the run ends
		# above its plinth.
		plane = lens.z
		width = maxf(minf(width, lamp.carrier.size.x - XxiProps.BAND_INSET * 2.0), XxiFixtures.GRIME_STEP)
		run = minf(longest, lens_at.y - _floor_y - XxiFixtures.GRIME_ABOVE * 2.0)
	elif _scenery != null:
		var to_world: Transform3D = placement(self)
		var found: Vector3 = XxiFixtures.wall_run(_scenery, to_world * lens_at,
			(to_world.basis * out).normalized(), width * 0.5, longest, _probe_cache)
		run = found.x
		plane = found.y
		width = found.z * 2.0
	if plane == INF or run < XxiFixtures.GRIME_SHORTEST:
		return
	var wall: Transform3D = Transform3D(where.basis, lens_at - out * plane)
	var fixings: PackedVector2Array = XxiFixtures.fixings(model_name)
	var film: MeshInstance3D = XxiFixtures.grime(wall, width, run,
		fposmod(lens_at.x * 3.7 + lens_at.z * 1.3, 97.0), fixings)
	film.transform = Transform3D(film.transform.basis, film.transform.origin - lamp.position)
	fixture.add_child(film)


## Sprint 22: the light file's wall add-ons ([XxiProps]), built under this node
## (so they show only while the look does). A prop whose body reaches into one
## of `open_cells` (the enterable cells' centres, Godot x and z), and a pillar
## whose lamp cannot sit in its housing, are refused by name; a carried lamp
## loses its bracket. Called before [method _raise] builds the fixtures.
func _place_props(placed: Array, open_cells: PackedVector2Array) -> void:
	if placed.is_empty():
		return
	var by_name: Dictionary = {}
	for lamp: Lamp in lamps:
		if lamp.added and lamp.fixture and not lamp.name.is_empty():
			by_name[lamp.name] = lamp
	var kept: Array = []
	var housings: Dictionary = {}
	for entry: Variant in placed:
		var prop: XxiProps.Prop = entry
		var label: String = prop.type + (" `%s`" % prop.name if not prop.name.is_empty() else "")
		var cell: int = XxiProps.blocked_cell(prop, open_cells)
		if cell >= 0:
			push_warning("xxi: %s at %s reaches into the enterable cell centred at %s (closer than %s m); left out" % [
				label, str(prop.at), str(open_cells[cell]), str(XxiProps.CELL_CLEAR)])
			continue
		if not prop.lamp.is_empty():
			var carried: Lamp = by_name.get(prop.lamp)
			if carried == null or carried.housed:
				push_warning("xxi: %s: lamp `%s` is not a free fixture lamp; left out" % [label, prop.lamp])
				continue
			var problem: String = XxiProps.housing_problem(prop, carried.position)
			if not problem.is_empty():
				push_warning("xxi: %s: %s; left out" % [label, problem])
				continue
			carried.housed = true
			carried.carrier = prop
			housings[prop.lamp] = carried.position
		kept.append(prop)
	_kept_props = kept
	_housings = housings


## Sprint 22: the add-ons [method _place_props] kept, built AFTER [method _raise]
## has added the lights and fixtures. Measured (qa/sprint22/NOTES.md): with the
## add-ons built first -- even hidden ones, or two pipes 20 m away -- the frames
## of the lit scene changed (the shadowed practicals' warm wall pool much weaker);
## built after the lights, two far pipes leave the frames bit-identical. Nothing
## here reads child order, so the cause is on the engine side (per-object light
## lists or shadow-atlas order, not pinned down); the same sensitivity showed
## with --xxi-off=ao, =fire and =shadows. Open; keep this order.
func _build_props() -> void:
	# Sprint 29: a lamp with a modelled fixture needs no housing -- neither a
	# pillar's round its glass nor a wall housing (the model is its own body).
	var modelled: Dictionary = {}
	for lamp: Lamp in lamps:
		if not lamp.built.is_empty() and not lamp.name.is_empty():
			modelled[lamp.name] = true
	var kept: Array = []
	for entry: Variant in _kept_props:
		var prop: XxiProps.Prop = entry
		if not (prop.type == "housing" and modelled.has(prop.lamp)):
			kept.append(prop)
	for lamp_name: Variant in modelled:
		_housings.erase(lamp_name)
	_kept_props = kept
	if not _kept_props.is_empty():
		props = XxiProps.build(self, _kept_props, materials, _housings, _floor_y)
	_kept_props = []
	_housings = {}


## Where the camera's line of sight meets the floor plane.
func _looked_at() -> Vector3:
	if _camera == null or not _camera.is_inside_tree():
		return Vector3.ZERO
	var from: Vector3 = _camera.global_position
	var ahead: Vector3 = -_camera.global_basis.z
	var along: float = (_floor_y - from.y) / ahead.y if ahead.y < -0.05 else 20.0
	return from + ahead * clampf(along, 0.0, 60.0)


## `lamp`'s horizontal distance to `focus`.
static func _across(lamp: Lamp, focus: Vector3) -> float:
	return Vector2(lamp.position.x - focus.x, lamp.position.z - focus.z).length()


## The `count` lamps of `fixtures` that take the real shadowed lights for the
## looked-at ground `focus`: the nearest across the floor ([method _across]);
## sprint 64b: a lamp with [member Lamp.shadow_first] within [constant
## SHADOW_FIRST_METRES] of `focus` before every other. Without such a lamp the
## comparison is today's, so is the choice.
static func shadow_order(fixtures: Array[Lamp], focus: Vector3, count: int) -> Array[Lamp]:
	var near: Array[Lamp] = fixtures.duplicate()
	near.sort_custom(func(p: Lamp, q: Lamp) -> bool:
		var p_first: bool = p.shadow_first and _across(p, focus) <= SHADOW_FIRST_METRES
		var q_first: bool = q.shadow_first and _across(q, focus) <= SHADOW_FIRST_METRES
		if p_first != q_first:
			return p_first
		return _across(p, focus) < _across(q, focus))
	return near.slice(0, count)


## The [constant SHADOWED] fixtures nearest `focus` take the shadowed lights
## (a cone under an overhead lamp, an omni light otherwise); the
## [constant TABLE_LIMIT] lamps nearest it fill the shader's table, a
## shadowed one with no pool of its own there (its light draws that) but with
## its specular.
func _assign_shadows(focus: Vector3) -> void:
	_shadow_focus = focus
	var near: Array[Lamp] = shadow_order(_fixtures, focus, _cones.size())
	for lamp: Lamp in _fixtures:
		lamp.light = null
		lamp.folded = false
	if _perf.has(PERF_POOL_MERGE):
		near = _fold(near)
	for i: int in range(_cones.size()):
		_cones[i].visible = false
		_omnis[i].visible = false
		if i >= near.size():
			continue
		var lamp: Lamp = near[i]
		if lamp.pool:
			# Look-development tuning (Sprint 16, by eye on _C_141): the cone
			# reaches past the floor and opens a little wider than the pool,
			# so its edge falls where the table's pool fades.
			var cone: SpotLight3D = _cones[i]
			cone.spot_range = lamp.height * 1.3 + 2.0
			# Sprint 63: a light file's pool opens to its own reach. A pool lamp
			# hangs anywhere, so its height is kept off zero (0.1 m: the cone then
			# opens to just under 90 degrees, a light on the floor itself).
			cone.spot_angle = rad_to_deg(atan((lamp.radius if lamp.pool_kind else POOL_METRES) * 1.3
				/ maxf(lamp.height, 0.1)))
			lamp.light = cone
		else:
			var omni: OmniLight3D = _omnis[i]
			omni.omni_range = lamp.radius * 1.2
			# Sprint 63: a shape's decay (REAL_DECAY without one).
			omni.omni_attenuation = lamp.shape.y
			lamp.light = omni
		lamp.light.light_color = lamp.colour
		lamp.light.position = lamp.position
		lamp.light.visible = true
	if _perf.has(PERF_LAMP_UNITS):
		_shadows_by_units()
	if _select == SELECT_VIEW:
		# Sprint 63: the table follows the view; the lamps that took a real light
		# come in at once; every row is written again (which lamps a real light
		# draws has changed).
		_choose_view(_jumped(focus))
		_write_table()
		return
	var by_distance: Array[Lamp] = lit_lamps(lamps)
	by_distance.sort_custom(func(p: Lamp, q: Lamp) -> bool:
		return _across(p, focus) < _across(q, focus))
	_table_lamps = by_distance.slice(0, _table_limit)
	_table_animated = false
	for at: int in range(_table_lamps.size()):
		var lamp: Lamp = _table_lamps[at]
		_table_animated = _table_animated or lamp.flickers or lamp.beacon
		_write_row(at, lamp)
	if _table_texture != null:
		_table_texture.update(_table)
	if _active:
		RenderingServer.global_shader_parameter_set(GLOBAL_COUNT,
			_table_lamps.size() if not _off.has("lamps") else 0)
	_map_sync()


## Sprint 63: the floor a camera at `eye` sees through the corner rays `rays`
## (unit directions, in order round the picture): where each meets the floor at
## `floor_y` (a ray that meets it late or never ends [constant SELECT_FAR]
## along), as x, z.
static func floor_footprint(eye: Vector3, rays: PackedVector3Array, floor_y: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for ray: Vector3 in rays:
		var along: float = (floor_y - eye.y) / ray.y if ray.y < -0.05 else SELECT_FAR
		var at: Vector3 = eye + ray * clampf(along, 0.0, SELECT_FAR)
		out.append(Vector2(at.x, at.z))
	return out


## Sprint 63: the rays through the four corners of what `camera` renders, in
## order round it, through the camera's own projection ([method
## CameraRig.ray_through]: the game camera's is a frustum with its axis off the
## render's centre, which the field of view does not describe).
static func corner_rays(camera: Camera3D) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var render: Vector2 = camera.get_viewport().get_visible_rect().size
	for corner: Vector2 in [Vector2(0.0, 0.0), Vector2(render.x, 0.0), render, Vector2(0.0, render.y)]:
		var ray: PackedVector3Array = CameraRig.ray_through(camera, corner, render)
		if ray.size() == 2:
			out.append(ray[1])
	return out


## Sprint 63: how far `point` (x, z) lies outside the convex polygon `footprint`
## (0 inside it), metres.
static func footprint_gap(point: Vector2, footprint: PackedVector2Array) -> float:
	if footprint.is_empty():
		return INF
	var inside: bool = footprint.size() >= 3
	var turn: float = 0.0
	var best: float = INF
	for i: int in range(footprint.size()):
		var a: Vector2 = footprint[i]
		var b: Vector2 = footprint[(i + 1) % footprint.size()]
		var cross: float = (b - a).cross(point - a)
		if cross != 0.0:
			if turn == 0.0:
				turn = signf(cross)
			elif signf(cross) != turn:
				inside = false
		best = minf(best, point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)))
	return 0.0 if inside else best


## Sprint 63: how much of the picture `lamp` lights seen from `eye`: its
## strength times its colour's luminance times the share of its reach to its
## distance, squared (its pool's size on screen), at most 1.
static func view_weight(lamp: Lamp, eye: Vector3) -> float:
	var away: float = maxf(eye.distance_to(lamp.position), 1e-3)
	var share: float = minf(lamp.radius / away, 1.0)
	return lamp.intensity * lamp.colour.get_luminance() * share * share


## Sprint 63, `select: view`: the [constant TABLE_LIMIT] (`limit`) lamps of
## `lit` the table holds for a camera at `eye` whose floor is `footprint`
## ([method floor_footprint]): first every lamp a real light draws (its own or,
## `poolmerge`, a host's), in their order; then the lamps whose reach touches the
## footprint, by [method view_weight] times [constant SELECT_ADDED] for a lamp of
## the light file and [constant SELECT_KEEP] for one in `kept` (lamp -> true);
## then, while room is left, the rest by how far their reach falls short of it.
## Ties keep the order of `lit`, so the choice is the same on every run.
static func choose_table(lit: Array[Lamp], footprint: PackedVector2Array, eye: Vector3,
		kept: Dictionary, limit: int) -> Array[Lamp]:
	var out: Array[Lamp] = []
	var ranked: Array = []
	var rest: Array = []
	for index: int in range(lit.size()):
		var lamp: Lamp = lit[index]
		if lamp.light != null or lamp.folded:
			out.append(lamp)
			continue
		var short: float = footprint_gap(Vector2(lamp.position.x, lamp.position.z), footprint) - lamp.radius
		if short > 0.0:
			rest.append([short, index])
			continue
		var weight: float = view_weight(lamp, eye) * (SELECT_ADDED if lamp.added else 1.0) \
			* (SELECT_KEEP if kept.has(lamp) else 1.0)
		ranked.append([weight, index])
	ranked.sort_custom(func(p: Array, q: Array) -> bool:
		if p[0] != q[0]:
			return DictRead.as_float(p[0]) > DictRead.as_float(q[0])
		return DictRead.as_int(p[1]) < DictRead.as_int(q[1]))
	rest.sort_custom(func(p: Array, q: Array) -> bool:
		if p[0] != q[0]:
			return DictRead.as_float(p[0]) < DictRead.as_float(q[0])
		return DictRead.as_int(p[1]) < DictRead.as_int(q[1]))
	out = out.slice(0, limit)
	for group: Array in [ranked, rest]:
		for entry: Variant in group:
			if out.size() >= limit:
				return out
			var pair: Array = entry
			out.append(lit[DictRead.as_int(pair[1])])
	return out


## Sprint 63: whether the eye or the looked-at ground `focus` jumped
## [constant SELECT_CUT] since the last frame (a cut: the table is refilled at
## once), or there is no table yet.
func _jumped(focus: Vector3) -> bool:
	if _camera == null or not _camera.is_inside_tree() or _table_lamps.is_empty():
		return true
	return _camera.global_position.distance_to(_last_eye) > SELECT_CUT \
		or focus.distance_to(_last_focus) > SELECT_CUT


## Sprint 63, `select: view`: choose the table for the camera as it stands
## ([method choose_table]) and start the fades; on a `cut`, the chosen lamps take
## the table at once.
func _choose_view(cut: bool) -> void:
	if _camera == null or not _camera.is_inside_tree():
		return
	var eye: Vector3 = _camera.global_position
	_select_eye = eye
	_select_ahead = -_camera.global_basis.z
	var footprint: PackedVector2Array = floor_footprint(eye, corner_rays(_camera), _floor_y)
	var kept: Dictionary = {}
	for lamp: Lamp in _table_lamps:
		if _fade_target(lamp) > 0.0:
			kept[lamp] = true
	_admit(choose_table(lit_lamps(lamps), footprint, eye, kept, _table_limit), cut)


## Sprint 63, `select: view`: hand the table to `wanted` ([method choose_table]):
## on a `cut` at once; otherwise a lamp in the table that is not wanted fades out,
## a wanted one fades in (in a free slot, or waiting in [member _queue] while the
## table is full), and a lamp a real light draws comes in at full at once --
## into the slot of the faintest leaving lamp when the table is full (there is
## always one: `wanted` holds at most the mission's table limit).
func _admit(wanted: Array[Lamp], cut: bool) -> void:
	if cut:
		_table_lamps = wanted
		_fades = {}
		for lamp: Lamp in wanted:
			_fades[lamp] = [1.0, 1.0]
		_queue = []
		_write_table()
		return
	var want: Dictionary = {}
	for lamp: Lamp in wanted:
		want[lamp] = true
	for lamp: Lamp in _table_lamps:
		var entry: Array = _fades[lamp]
		entry[1] = 1.0 if want.has(lamp) else 0.0
	_queue = []
	var changed: bool = false
	for lamp: Lamp in wanted:
		var forced: bool = lamp.light != null or lamp.folded
		if _fades.has(lamp):
			# A lamp that took a real light while fading in is at full at once: the
			# real light already is.
			var entry: Array = _fades[lamp]
			if forced and DictRead.as_float(entry[0]) < 1.0:
				entry[0] = 1.0
				changed = true
			continue
		if _table_lamps.size() < _table_limit:
			_table_lamps.append(lamp)
			_fades[lamp] = [1.0 if forced else 0.0, 1.0]
			changed = true
		elif forced:
			# A real light's lamp may not wait: it takes the slot of the faintest
			# lamp that is leaving.
			var slot: int = -1
			for at: int in range(_table_lamps.size()):
				var other: Lamp = _table_lamps[at]
				if not want.has(other) and (slot < 0 or _fade_of(other) < _fade_of(_table_lamps[slot])):
					slot = at
			if slot >= 0:
				var _left: bool = _fades.erase(_table_lamps[slot])
				_table_lamps[slot] = lamp
				_fades[lamp] = [1.0, 1.0]
				changed = true
		else:
			_queue.append(lamp)
	if changed:
		_write_table()


## Sprint 63: a table lamp's fade and where it is going (1 for a lamp that has
## none: `select: nearest`).
func _fade_of(lamp: Lamp) -> float:
	return DictRead.as_float(DictRead.as_array(_fades[lamp])[0]) if _fades.has(lamp) else 1.0


## Sprint 63: where a table lamp's fade is going (1 for a lamp that has none).
func _fade_target(lamp: Lamp) -> float:
	return DictRead.as_float(DictRead.as_array(_fades[lamp])[1]) if _fades.has(lamp) else 1.0


## Sprint 63, `select: view`: move each table lamp's fade `delta` seconds on;
## a lamp faded out leaves the table and a waiting one ([member _queue]) takes
## its place. Returns whether a row changed (the caller writes them).
func _step_fades(delta: float) -> bool:
	var changed: bool = false
	var gone: Array[Lamp] = []
	for lamp: Lamp in _table_lamps:
		var entry: Array = _fades[lamp]
		var fade: float = DictRead.as_float(entry[0])
		var target: float = DictRead.as_float(entry[1])
		if fade != target:
			fade = move_toward(fade, target, delta / SELECT_FADE)
			entry[0] = fade
			changed = true
		if fade <= 0.0 and target <= 0.0:
			gone.append(lamp)
	for lamp: Lamp in gone:
		_table_lamps.erase(lamp)
		var _left: bool = _fades.erase(lamp)
	while not _queue.is_empty() and _table_lamps.size() < _table_limit:
		var lamp: Lamp = _queue.pop_front()
		_table_lamps.append(lamp)
		_fades[lamp] = [0.0, 1.0]
		changed = true
	if not gone.is_empty():
		changed = true
		_publish_count()
	return changed


## Every table row ([member _table_lamps], with its fade) and the count.
func _write_table() -> void:
	_table_animated = false
	for at: int in range(_table_lamps.size()):
		var lamp: Lamp = _table_lamps[at]
		_table_animated = _table_animated or lamp.flickers or lamp.beacon
		_write_row(at, lamp, _fade_of(lamp))
	if _table_texture != null:
		_table_texture.update(_table)
	_publish_count()


## The table's lamp count to the shaders, while the look is shown (0 with
## `--xxi-off=lamps`).
func _publish_count() -> void:
	if _active:
		RenderingServer.global_shader_parameter_set(GLOBAL_COUNT,
			_table_lamps.size() if not _off.has("lamps") else 0)


## The wet zones into the table's zone rows (the rest stay empty).
func _write_zones() -> void:
	for at: int in range(mini(zones.size(), ZONE_LIMIT)):
		var zone: Array = DictRead.as_array(zones[at])
		var box: Vector4 = zone[0]
		var share: Vector2 = zone[1]
		_table.set_pixel(at, ZONE_ROW, Color(box.x, box.y, box.z, box.w))
		_table.set_pixel(at, ZONE_ROW + 1, Color(share.x, share.y, 0.0, 0.0))
	_table.set_pixel(ZONE_COUNT_COLUMN, ZONE_ROW + 1,
		Color(float(mini(zones.size(), ZONE_LIMIT)), 0.0, 0.0, 0.0))


## Table row `at` for `lamp` at its current level; sprint 63: times `fade`
## (`select: view`, [method _fade_of]).
func _write_row(at: int, lamp: Lamp, fade: float = 1.0) -> void:
	if _table == null:
		return
	_table.set_pixel(at, 0, Color(lamp.position.x, lamp.position.y,
		lamp.position.z, -lamp.radius if lamp.pool else lamp.radius))
	var k: float = lamp.intensity * lamp.level
	if fade != 1.0:
		k *= fade
	_table.set_pixel(at, 1, Color(lamp.colour.r * k, lamp.colour.g * k,
		lamp.colour.b * k, lamp.level))
	var shadowed: bool = (lamp.light != null or lamp.folded) and not lamp.beacon
	# The specular's reach: far for the cold ceiling lamps (their images in
	# the floor lie well beyond their pool), SPEC_REACH of a warm lamp's.
	var spec_reach: float = COLD_SPEC_METRES if lamp.colour.b > lamp.colour.r 		else lamp.radius * SPEC_REACH
	# Sprint 23: a lamp with a wall wash marks it by a negative size (the shader
	# reads the size's magnitude) and writes the wash into row WASH_ROW. Sprint
	# 30: so does a lamp with a fixture's spill (its wash row's gain stays 0
	# without a wash); the spill goes into row SPILL_ROW.
	var spilt: bool = lamp.spill.y > 0.0
	var washed: bool = lamp.wash.x > 0.0 or spilt
	# Sprint 63: a lamp with a shape marks it by a negative radiance (the shader
	# reads its magnitude) and writes the shape into row SHAPE_ROW.
	var radiance: float = LAMP_RADIANCE / (lamp.size * lamp.size)
	_table.set_pixel(at, 2, Color(-lamp.size if washed else lamp.size,
		-radiance if lamp.shaped else radiance, 0.0 if shadowed else 1.0, spec_reach))
	_table.set_pixel(at, SHAPE_ROW, Color(lamp.shape.x, lamp.shape.y, lamp.shape.z, lamp.shape.w)
		if lamp.shaped else Color(0.0, 0.0, 0.0, 0.0))
	# A modelled fixture's heading is its wall's (a bare lamp's model may have
	# turned to an oblique wall, XxiFixtures.wall_facing): the wash lies there too.
	var heading: float = lamp.spill.x if spilt else atan2(lamp.out.x, lamp.out.z)
	_table.set_pixel(at, WASH_ROW, Color(heading, lamp.wash.x, lamp.wash.y,
		lamp.wash.z) if washed else Color(0.0, 0.0, 0.0, 0.0))
	_table.set_pixel(at, SPILL_ROW, Color(lamp.spill.x, lamp.spill.y, lamp.spill.z, lamp.spill.w)
		if spilt else Color(0.0, 0.0, 0.0, 0.0))
	_table.set_pixel(at, SPILL_EDGE_ROW, Color(lamp.spill_edge, 0.0, 0.0, 0.0)
		if spilt else Color(0.0, 0.0, 0.0, 0.0))


## The ambient occlusion pass's material, or null when `--xxi-off=ao` left it
## out; sprint 26: [method XxiUnits.mask_contact] gives it a shader that skips
## the units' pixels.
func contact_material() -> ShaderMaterial:
	return _ao.material_override as ShaderMaterial if _ao != null else null


## Switch the whole look on or off (the preset left or reached *enhanced*).
func set_active(active: bool) -> void:
	_active = active
	visible = active
	if not active:
		# Sprint 31: a warm-up cut short by the look going off is dropped (the
		# board hangs under the camera, which outlives this node).
		# revfix2 finding 1: only a warm-up that has started (a board stands) is dropped; one that has not
		# started waits for the look to go on, so the first-shot stalls do not come back.
		if _warm_board != null:
			_warm_drop()
		# Audit R1 finding 1: so is a pre-draw pass cut short (its cover would eat the mouse and the camera would stay at
		# the last sweep view); a no-op when none runs. The camera is given back and the compass told (audit R2).
		_sweep_end()
	if _ao != null:
		_ao.visible = active
	if _post_mask != null:
		_post_mask.visible = active
	if materials != null:
		materials.set_active(active)
	RenderingServer.global_shader_parameter_set(GLOBAL_SWITCH, 1.0 if active else 0.0)
	RenderingServer.global_shader_parameter_set(&"xxi_haze_colour", _haze if active else HAZE_DEFAULT)
	# Phase 4b: the tone curve's baked fill (0 without a curve: the shaders then add nothing and the picture is the one before).
	_publish_fill()
	_publish_map()
	RenderingServer.global_shader_parameter_set(GLOBAL_COUNT,
		_table_lamps.size() if active and not _off.has("lamps") else 0)
	if _environment != null:
		if not _tone.is_empty():
			# Phase 4b: the curve while the look is on; the 1997 picture's Linear, exposure 1 (the Environment's own
			# defaults) when it is off.
			XxiTone.apply(_environment, _tone if active else XxiTone.OFF_CURVE)
		_environment.glow_enabled = active and not _off.has("glow")
		_environment.glow_intensity = 0.55
		_environment.glow_strength = 1.0
		_environment.glow_bloom = 0.0
		_environment.glow_hdr_threshold = 0.9
		_environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		for level: int in range(7):
			_environment.set_glow_level(level, 1.0 if level in [1, 2, 3] else 0.0)


func _enter_tree() -> void:
	get_tree().root.set_meta(OWNER_META, get_instance_id())


## The globals are handed back only by the instance that holds them: a
## rebuilt mission's new lighting enters before the old one is freed. The
## bound materials get their own shaders back.
func _exit_tree() -> void:
	_warm_drop()
	if _sweep_at >= 0:
		_sweep_end(true)
	_sweep_pending = false
	if materials != null:
		materials.set_active(false)
	var root: Window = get_tree().root
	if DictRead.as_int(root.get_meta(OWNER_META, 0)) != get_instance_id():
		return
	root.remove_meta(OWNER_META)
	RenderingServer.global_shader_parameter_set(GLOBAL_SWITCH, 0.0)
	RenderingServer.global_shader_parameter_set(GLOBAL_COUNT, 0)
	RenderingServer.global_shader_parameter_set(&"xxi_haze_colour", HAZE_DEFAULT)
	RenderingServer.global_shader_parameter_set(&"xxi_lightmap_rect", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(XxiTone.FILL_GLOBAL, 0.0)
	RenderingServer.global_shader_parameter_set(XxiTone.FLAT_GLOBAL, 0.0)
	RenderingServer.global_shader_parameter_set(XxiTone.TOE_GLOBAL, Vector2(0.0, 1.0))


func _process(delta: float) -> void:
	if _active:
		if _warm_scenery != null:
			_warm_shaders()
		elif _sweep_at >= 0:
			_sweep_step()
		elif _sweep_pending:
			_sweep_begin()
		# Select lamps for the camera that will actually be drawn.
		_animate(delta)


## Sprint 31: the first shot of a fight stalled 0.26-0.41 s on a cold shader
## cache (qa/sprint31/NOTES.md): the shot camera brings scenery into view that
## the hall's real lights (the shadowed lamps, the beacon, weapon fire) had not
## yet lit, and the GL renderer compiled those materials' light-pass and
## shadow variants that frame. For WARM_FRAMES frames once the look is first
## shown, a board of specks -- one per distinct material of the scenery, the
## wall add-ons and the fixtures (WARM_LIMIT at most), each WARM_SIZE across,
## WARM_AHEAD in front of the camera -- is lit by an omni and a spot, each with
## and without a shadow (as the hall's lights may be), at the faintest
## WARM_ENERGY, so the variants compile then, in the load's own frames. Then
## the board is freed. Shown, not seen: the specks are under a pixel and the
## frames come before any the player acts in. `--xxi-off=warmup` leaves it out.
## W1b (qa/prof_2026-12-16): `--xxi-profile` names the frames of the warm-up and the pre-draw pass in its timeline; without
## the switch there is no object and these are one failed lookup.
static func _prof_ctx(name: String) -> void:
	if Engine.has_meta(&"xxi_profile"):
		var prof: RefCounted = Engine.get_meta(&"xxi_profile")
		prof.call("ctx", name)


static func _prof_enter(name: String) -> void:
	if Engine.has_meta(&"xxi_profile"):
		var prof: RefCounted = Engine.get_meta(&"xxi_profile")
		prof.call("enter", name)


static func _prof_leave() -> void:
	if Engine.has_meta(&"xxi_profile"):
		var prof: RefCounted = Engine.get_meta(&"xxi_profile")
		prof.call("leave")


## A refused save leaves a fresh world behind the UI. Disarm its first-frame cover.
func cancel_pending_load_cover() -> void:
	if _warm_board == null and _sweep_at < 0:
		_warm_drop()
		_sweep_pending = false


## Frames left of the cover's head start; -1: not holding.
var _warm_hold: int = -1
## The board's next speck to show, -1: all shown; the far plane to give back, -1: not pulled in.
var _warm_speck: int = -1
var _warm_far: float = -1.0
## Load steps finished and in all: a speck each, a light set each, the whole level's frame, a pre-draw view each.
var _load_done: int = 0
var _load_steps: int = 0


func _warm_shaders() -> void:
	if _warm_board == null:
		if not is_instance_valid(_warm_scenery):
			_warm_scenery = null
			return
		if _camera == null or not _camera.is_inside_tree():
			return
		if _warm_hold < 0:
			_warm_cover_up()
			if _warm_cover != null:
				_warm_hold = WARM_COVER_FRAMES
				_camera.get_viewport().disable_3d = true
		if _warm_hold > 0:
			_warm_hold -= 1
			return
		_warm_release()
		_warm_started = Time.get_ticks_usec()
		_prof_enter("xxi.warm_build")
		_warm_board = _warm_build()
		_camera.add_child(_warm_board)
		_prof_leave()
		_prof_ctx("warmup")
		_warm_frames = WARM_FRAMES
		_warm_set = 0
		_warm_split()
		return
	if _warm_speck >= 0:
		_warm_reveal()
		return
	_warm_frames -= 1
	if _warm_frames > 0:
		return
	if _warm_set + 1 < WARM_LIGHT_SETS.size():
		_load_step(1)
		_warm_set += 1
		_warm_lights(_warm_board, WARM_LIGHT_SETS[_warm_set])
		_warm_frames = WARM_FRAMES
		return
	var shown: int = _warm_board.get_child_count() - 4
	_warm_drop()
	print("xxi: shader warm-up, %d materials, %d ms" % [shown,
		(Time.get_ticks_usec() - _warm_started) / 1000])
	_prof_ctx("")
	_sweep_pending = true
	_load_step(1)
	_sweep_begin()


## The warm-up's frames are load frames too: the pre-draw pass's black cover is up from the first of them, so the
## mission does not show before the cover and again after it. Not over a camera flight or a view that is not on screen.
## [method _warm_drop] takes it off (the pass puts up its own in the same frame).
func _warm_cover_up() -> void:
	if _off.has(OFF_SWEEP) or not _camera.current or not is_visible_in_tree():
		return
	var rig: Node = _camera.get_parent()
	if rig != null and rig.has_method("is_flying") and DictRead.as_bool(rig.call("is_flying")):
		return
	_warm_cover = _captioned_cover()
	add_child(_warm_cover)


## Phase 4a: the pre-draw pass. The fight's first frames stalled 50-230 ms each (the alien's shot, the first marine shot):
## the driver's first draw of what the camera turns to (qa/audit_recovery/proof_stalls: the same fight played twice has
## no stall, and nor has one whose camera has seen the map first). So once the warm-up board is over, for a few frames the
## camera is put, one frame each, over every [constant SWEEP_GRID_METRES] of the map at the mission camera's own tilt and
## height ([method sweep_plan]; at most [constant SWEEP_MAX_VIEWS] views), with a black cover over the screen, and then
## given back exactly. The frames come before the player sees any. `--xxi-off=sweep` (or `warmup`) leaves it out.
##
## Audit R1 finding 4: it starts only when the mission camera is the current one and the scene is shown in the tree; until
## then it waits (`_sweep_pending`, tried again every frame) and is not skipped for good. What can never come right
## (switched off, no map, a flying camera) ends the waiting.
func _sweep_begin() -> void:
	if _off.has(OFF_SWEEP) or _map_cells.x <= 0 or _map_cells.y <= 0 or _camera == null:
		_sweep_pending = false
		return
	if not _camera.is_inside_tree() or not _camera.current or not is_visible_in_tree():
		return
	_sweep_pending = false
	var rig: Node = _camera.get_parent()
	if rig != null and rig.has_method("is_flying") and DictRead.as_bool(rig.call("is_flying")):
		print("xxi: pre-draw pass left out: the camera is flying")
		return
	_sweep_home = _camera.transform
	var rig_node: Node3D = rig as Node3D
	var target: Vector3 = rig_node.global_position if rig_node != null else _camera.global_position
	_sweep_views = sweep_plan(_map_cells, _camera.global_transform, target, SWEEP_GRID_METRES)
	if _sweep_views.is_empty():
		return
	_sweep_started = Time.get_ticks_usec()
	_prof_ctx("predraw")
	_sweep_cover = _captioned_cover()
	add_child(_sweep_cover)
	_sweep_at = 0
	_camera.global_transform = _sweep_views[0]
	_sweep_fire()


## As a descendant of SliceMain, the cover gets _input before its graphics key,
## and before GUI shortcuts and the screens' _unhandled_input. The rect takes the mouse.
class SweepCover extends CanvasLayer:
	func blocks(event: InputEvent) -> bool:
		# _sweep_end hides us immediately, even though queue_free waits for frame end.
		return visible and (event is InputEventKey or event is InputEventJoypadButton
			or event is InputEventJoypadMotion)

	func _input(event: InputEvent) -> void:
		if blocks(event):
			get_viewport().set_input_as_handled()


static func sweep_cover() -> SweepCover:
	var cover: SweepCover = SweepCover.new()
	cover.name = "XxiSweepCover"
	cover.layer = 120
	var black: ColorRect = ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.add_child(black)
	return cover


## The load cover's words: `text` in `font` (null: the theme's), for both its phases. The caller gives the game's own
## "please wait" line and interface face, so the cover does not read as a hang.
func cover_caption(text: String, font: Font) -> void:
	_cover_text = text
	_cover_font = font


func _captioned_cover() -> SweepCover:
	var cover: SweepCover = sweep_cover()
	if _cover_text.is_empty():
		return cover
	var words: Label = Label.new()
	words.name = "Caption"
	words.text = _cover_text
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _cover_font != null:
		words.add_theme_font_override("font", _cover_font)
	var face: FontFile = _cover_font as FontFile
	words.add_theme_font_size_override("font_size", face.fixed_size if face != null and face.fixed_size > 0 else COVER_TEXT_SIZE)
	words.add_theme_color_override("font_color", CampaignScreen.XXI_ACCENT)
	cover.add_child(words)
	var note: Label = words.duplicate() as Label
	note.name = "Note"
	note.text = COVER_NOTE
	note.offset_top = 56.0
	note.offset_bottom = 56.0
	cover.add_child(note)
	var frame: ColorRect = ColorRect.new()
	frame.name = "Bar"
	frame.color = Color(CampaignScreen.XXI_ACCENT, 0.22)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -BAR_SIZE.x * 0.5
	frame.offset_right = BAR_SIZE.x * 0.5
	frame.offset_top = 22.0
	frame.offset_bottom = 22.0 + BAR_SIZE.y
	var fill: ColorRect = ColorRect.new()
	fill.name = "Fill"
	fill.color = CampaignScreen.XXI_ACCENT
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.size = Vector2(0.0, BAR_SIZE.y)
	frame.add_child(fill)
	cover.add_child(frame)
	_show_steps(cover)
	return cover


## `count` more load steps finished.
func _load_step(count: int) -> void:
	_load_done = mini(_load_done + count, _load_steps)
	_show_steps(_warm_cover)
	_show_steps(_sweep_cover)


func _show_steps(cover: CanvasLayer) -> void:
	if cover == null or not is_instance_valid(cover):
		return
	var fill: ColorRect = cover.get_node_or_null(^"Bar/Fill") as ColorRect
	if fill != null:
		fill.size.x = BAR_SIZE.x * float(_load_done) / float(maxi(_load_steps, 1))


## The fresh board's specks hidden, to be shown one a frame behind the cover, and the load's steps counted. Without a
## cover (nobody to show a bar to) the board stays whole, as before.
func _warm_split() -> void:
	_load_done = 0
	_load_steps = 0
	if _warm_cover == null:
		return
	var specks: int = 0
	for node: Node in _warm_board.get_children():
		if node is MeshInstance3D:
			(node as MeshInstance3D).visible = false
			specks += 1
	_load_steps = specks + WARM_LIGHT_SETS.size()
	var rig: Node3D = _camera.get_parent() as Node3D
	if not _off.has(OFF_SWEEP) and _map_cells.x > 0 and _map_cells.y > 0:
		var target: Vector3 = rig.global_position if rig != null else _camera.global_position
		_load_steps += sweep_plan(_map_cells, _camera.global_transform, target, SWEEP_GRID_METRES).size()
	_warm_far = _camera.far
	_camera.far = WARM_FAR
	_warm_speck = 0


## One more speck shown; the bar counts those whose frames are over. After the last one the whole level is drawn again.
func _warm_reveal() -> void:
	var at: int = 0
	for node: Node in _warm_board.get_children():
		if node is MeshInstance3D:
			if at == _warm_speck:
				(node as MeshInstance3D).visible = true
				_load_step(1 if at > 0 else 0)
				_warm_speck += 1
				return
			at += 1
	_load_step(1)
	_warm_speck = -1
	_warm_far_back()


func _warm_far_back() -> void:
	if _warm_far >= 0.0 and is_instance_valid(_camera):
		_camera.far = _warm_far
	_warm_far = -1.0


## One frame of the pre-draw pass: the next view, or the camera given back and the cover taken off.
func _sweep_step() -> void:
	_sweep_at += 1
	_load_step(1)
	if _sweep_at < _sweep_views.size() and is_instance_valid(_camera) and _camera.is_inside_tree():
		_camera.global_transform = _sweep_views[_sweep_at]
		_sweep_fire()
		return
	_sweep_end()


## In the last view, a copy of the weapon-fire light (shadowed) at its faintest where that view looks, as the first shot
## of a fight shows the light where the shot lands. Measured (qa/audit_recovery/proof_stalls, five fights each, _C_140):
## the views alone leave one 83 ms frame at the first shot's impact; the light in every view or in the first one brings
## back 50-80 ms frames at the alien's shot; in the last view alone no frame of the fight passes 42 ms. Why the last
## view alone is UNVERIFIED (there is no driver profiler here).
func _sweep_fire() -> void:
	if _fire == null or _off.has("fire") or _sweep_at != _sweep_views.size() - 1:
		return
	if _sweep_light == null:
		_sweep_light = OmniLight3D.new()
		_sweep_light.name = "XxiSweepFire"
		_sweep_light.light_specular = 0.0
		_sweep_light.omni_attenuation = _fire.omni_attenuation
		_sweep_light.shadow_enabled = _fire.shadow_enabled
		_sweep_light.shadow_bias = _fire.shadow_bias
		_sweep_light.shadow_normal_bias = _fire.shadow_normal_bias
		_sweep_light.shadow_caster_mask = _fire.shadow_caster_mask
		_sweep_light.light_cull_mask = _fire.light_cull_mask
		_sweep_light.light_energy = FIRE_WARM_ENERGY
		_sweep_light.omni_range = FIRE_WARM_RANGE
		add_child(_sweep_light)
	_sweep_light.position = _looked_at() + Vector3.UP * FIRE_WARM_LIFT


## Ends the pass (a no-op when none runs). `quiet` leaves out [signal sweep_camera_restored] (the node's exit from the tree).
func _sweep_end(quiet: bool = false) -> void:
	var restored: bool = false
	# revfix2 finding 1: a pass that has not begun stays pending (only the node's exit and `_sweep_begin` end that).
	if _sweep_at >= 0:
		_sweep_pending = false
	if is_instance_valid(_camera) and _sweep_at >= 0:
		# The rig, when there is one, puts the camera node back from its own six numbers, none of which the pass touched
		# (audit R1 finding 2: no snapping of the goals, a flight keeps flying); anything that moved the rig while the pass
		# ran (the harness's settle) stays in effect. The camera as it was at the start is only for a camera without a rig.
		var rig: CameraRig = _camera.get_parent() as CameraRig
		if rig == null:
			_camera.transform = _sweep_home
			restored = true
		else:
			rig.reapply()
			restored = not rig.is_flying()
	if _sweep_light != null:
		_sweep_light.queue_free()
		_sweep_light.hide()
		_sweep_light = null
	if _sweep_cover != null and is_instance_valid(_sweep_cover):
		_sweep_cover.queue_free()
		_sweep_cover.hide()
	_sweep_cover = null
	if _sweep_at >= 0:
		print("xxi: pre-draw pass, %d views, %d ms" % [_sweep_views.size(), (Time.get_ticks_usec() - _sweep_started) / 1000])
		_prof_ctx("")
	_sweep_at = -1
	_sweep_views = []
	if restored and _active and not quiet:
		# Audit R1 finding 3: the lamps and shadows are chosen again for the camera given back now, so no frame is drawn
		# with the last sweep view's.
		_animate(0.0)
	if restored and not quiet:
		sweep_camera_restored.emit()


## The views of the pre-draw pass, as global camera transforms. `cells` is the map's size in cells (a map without any has
## no views), `home` the camera as the mission left it and `target` the ground point it looks at. Each grid view is `home`
## moved flat over one cell of a grid laid on the map at about `grid` metres (the tilt and the height stay the
## mission camera's, which is what the fight's own views are); the grid is coarsened until it is at most
## [constant SWEEP_MAX_VIEWS] views.
static func sweep_plan(cells: Vector2i, home: Transform3D, target: Vector3, grid: float) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	if cells.x <= 0 or cells.y <= 0:
		return out
	var lo: Vector2 = Vector2(0.0, -float(cells.y - 1) * WorldSpace.FIELD_METRES)
	var hi: Vector2 = Vector2(float(cells.x - 1) * WorldSpace.FIELD_METRES, 0.0)
	var size: Vector2 = hi - lo
	var room: int = SWEEP_MAX_VIEWS
	if grid > 0.0:
		var nx: int = maxi(ceili(size.x / grid), 1)
		var nz: int = maxi(ceili(size.y / grid), 1)
		var step: float = grid
		while nx * nz > room:
			step *= 1.25
			nx = maxi(ceili(size.x / step), 1)
			nz = maxi(ceili(size.y / step), 1)
		for iz: int in nz:
			for ix: int in nx:
				var at: Vector2 = Vector2(lo.x + (float(ix) + 0.5) * size.x / float(nx),
					lo.y + (float(iz) + 0.5) * size.y / float(nz))
				var moved: Transform3D = home
				moved.origin += Vector3(at.x - target.x, 0.0, at.y - target.z)
				out.append(moved)
	return out


## Sprint 34: more materials for the warm-up's board -- the effect cloud's, its halos' and the `--xxi-fx`
## layer's. Their first draw is the first shot's, and in the lit scene the renderer needed 55-200 ms for it
## (qa/sprint34/NOTES.md). Handed over before the board is built; none after it ran.
func warm_extra(extra: Array[Material]) -> void:
	# Once the warm-up is over or left out (`_warm_scenery` null) there is nothing to hold them for.
	if _warm_scenery == null:
		return
	_warm_extra.append_array(extra)


## Sprint 35: [method warm_extra] for the mission's effect cloud (with the `--xxi-fx` layer under it) and its
## halos; either may be null. The one hand-over `main.gd` makes.
func warm_effects(sprites: BlobSprites, lights: EffectLights) -> void:
	if sprites != null:
		warm_extra(sprites.warm_materials())
	if lights != null:
		warm_extra(lights.warm_materials())


## The board's lights of the set `kinds` shown, the others hidden ([constant WARM_LIGHT_SETS]).
static func _warm_lights(board: Node3D, kinds: int) -> void:
	for node: Node in board.get_children():
		var light: Light3D = node as Light3D
		if light != null:
			light.visible = (kinds & ((1 if light is OmniLight3D else 2) * (4 if light.shadow_enabled else 1))) != 0


## Sprint 31: the warm-up's board freed (if it still stands) and the warm-up
## over: it runs once.
func _warm_release() -> void:
	if _warm_hold >= 0 and is_instance_valid(_camera) and _camera.is_inside_tree():
		_camera.get_viewport().disable_3d = false
	_warm_hold = -1


func _warm_drop() -> void:
	_warm_release()
	_warm_far_back()
	_warm_speck = -1
	if _warm_board != null and is_instance_valid(_warm_board):
		_warm_board.queue_free()
	_warm_board = null
	if _warm_cover != null and is_instance_valid(_warm_cover):
		_warm_cover.hide()
		_warm_cover.queue_free()
	_warm_cover = null
	# Sprint 35: the effects' materials are the effects' own again (the look must not keep them alive).
	_warm_extra.clear()
	_warm_scenery = null


## The warm-up's board ([method _warm_shaders]): its specks and its lights.
func _warm_build() -> Node3D:
	var board: Node3D = Node3D.new()
	board.name = "XxiWarmUp"
	board.position = Vector3(0.0, 0.0, -WARM_AHEAD)
	var seen: Dictionary = {}
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(WARM_SIZE, WARM_SIZE)
	var full: bool = false
	for root: Node in [_warm_scenery, self]:
		if full:
			break
		for instance: MeshInstance3D in XxiFixtures.meshes(root):
			if full:
				break
			if not instance.is_visible_in_tree():
				continue
			var found: Array[Material] = []
			if instance.material_override != null:
				found.append(instance.material_override)
			elif instance.mesh != null:
				for surface: int in instance.mesh.get_surface_count():
					var material: Material = instance.get_surface_override_material(surface)
					if material == null:
						material = instance.mesh.surface_get_material(surface)
					if material != null:
						found.append(material)
			for material: Material in found:
				var shader_material: ShaderMaterial = material as ShaderMaterial
				var key: String = "%d:%d" % [instance.layers,
					shader_material.shader.get_rid().get_id() if shader_material != null
						and shader_material.shader != null else material.get_rid().get_id()]
				if seen.has(key):
					continue
				if seen.size() >= WARM_LIMIT:
					push_warning("xxi: shader warm-up: more than %d materials; the rest are not warmed" % WARM_LIMIT)
					full = true
					break
				seen[key] = true
				var speck: MeshInstance3D = MeshInstance3D.new()
				speck.mesh = quad
				speck.material_override = material
				speck.layers = instance.layers
				var at: int = seen.size() - 1
				speck.position = Vector3(float(at % 32 - 16) * WARM_SIZE * 2.0,
					(floorf(float(at) / 32.0) - 8.0) * WARM_SIZE * 2.0, 0.0)
				board.add_child(speck)
	# The scene shaders the effect models draw with and the scenery may not (the
	# blood splats' double-sided one first drew at the first hit).
	for variant: String in WARM_VARIANTS:
		var shader: Shader = load(MeshBuilder.SHADER_DIR + variant + MeshBuilder.SHADER_SUFFIX)
		if shader == null:
			push_warning("xxi: shader warm-up: no scene shader `%s`" % variant)
			continue
		if seen.has("1:%d" % shader.get_rid().get_id()):
			continue
		_warm_kept.append(shader)
		var key: String = "1:%d" % shader.get_rid().get_id()
		seen[key] = true
		var speck: MeshInstance3D = MeshInstance3D.new()
		speck.mesh = quad
		var plain: ShaderMaterial = ShaderMaterial.new()
		plain.shader = shader
		speck.material_override = plain
		var at: int = seen.size() - 1
		speck.position = Vector3(float(at % 32 - 16) * WARM_SIZE * 2.0,
			(floorf(float(at) / 32.0) - 8.0) * WARM_SIZE * 2.0, 0.0)
		board.add_child(speck)
	# Sprint 34: the effects' own materials, on the default layer they draw on.
	for material: Material in _warm_extra:
		var shader_material: ShaderMaterial = material as ShaderMaterial
		var key: String = "1:%d" % (shader_material.shader.get_rid().get_id() if shader_material != null
			and shader_material.shader != null else material.get_rid().get_id())
		if seen.has(key):
			continue
		seen[key] = true
		var speck: MeshInstance3D = MeshInstance3D.new()
		speck.mesh = quad
		speck.material_override = material
		var at: int = seen.size() - 1
		speck.position = Vector3(float(at % 32 - 16) * WARM_SIZE * 2.0,
			(floorf(float(at) / 32.0) - 8.0) * WARM_SIZE * 2.0, 0.0)
		board.add_child(speck)
	for shadowed: bool in [true, false]:
		var omni: OmniLight3D = OmniLight3D.new()
		omni.omni_range = 2.0
		omni.position = Vector3(0.0, 0.2, 0.5)
		var spot: SpotLight3D = SpotLight3D.new()
		spot.spot_range = 2.0
		spot.spot_angle = 60.0
		spot.position = Vector3(0.0, 0.0, 0.6)
		for light: Light3D in [omni, spot]:
			light.light_energy = WARM_ENERGY
			light.light_specular = 0.0
			light.shadow_enabled = shadowed and not _off.has("shadows")
			_spare_fixtures(light)
			board.add_child(light)
	return board


## A failing tube: steady, with rare short drop-outs and a slow brown-out;
## deterministic in `t` and `phase`, always within [constant FLICKER_LOW]..1.
## Look-development tuning (Sprint 16, by eye on _C_141): 14 steps a second, a
## drop-out on one step in seven to 0.18, a 15 % brown-out; the hash is the
## common shader one.
static func flicker(t: float, phase: float) -> float:
	var step: float = floorf(t * 14.0)
	var n: float = fposmod(sin(step * 12.9898 + phase * 78.233) * 43758.5453, 1.0)
	var burst: float = 0.18 if n > 0.86 else 1.0
	return burst * (0.85 + 0.15 * sin(t * 1.3 + phase))


## Sprint 263: a pack's `flicker` (an object `{"amp", "rate", "seed"}`: `amp` over 0 and at most 1, `rate` over 0 and at most
## [constant FLICKER_RATE_MAX] steps a second, `seed` a whole number within +-[constant FLICKER_SEED_MAX]; `seed` may be
## left out) as Vector3(amp, rate, seed), or the reason (a String) it is refused. Shared by the light file's lamps and the
## scenery spec's lights ([XxiScenery]).
static func read_flicker(raw: Variant) -> Variant:
	if not raw is Dictionary:
		return "`flicker` is not an object"
	var item: Dictionary = DictRead.as_dict(raw)
	for key: Variant in item:
		if not ["amp", "rate", "seed"].has(str(key)):
			return "`flicker` takes amp, rate and seed, not `%s`" % str(key)
	var amp: Variant = item.get("amp")
	var rate: Variant = item.get("rate")
	var seed_v: Variant = item.get("seed", 0)
	if not (amp is float or amp is int) or not (rate is float or rate is int) or not (seed_v is float or seed_v is int):
		return "`flicker` needs `amp` and `rate` as numbers (and `seed`, when given, a number)"
	var a: float = DictRead.as_float(amp)
	var r: float = DictRead.as_float(rate)
	var sd: float = DictRead.as_float(seed_v)
	if is_nan(a) or not a > 0.0 or a > 1.0:
		return "`flicker.amp` must be over 0 and at most 1"
	if is_nan(r) or not r > 0.0 or r > FLICKER_RATE_MAX:
		return "`flicker.rate` must be over 0 and at most %s" % str(FLICKER_RATE_MAX)
	if is_nan(sd) or absf(sd) > FLICKER_SEED_MAX or sd != floorf(sd):
		return "`flicker.seed` must be a whole number within +-%s" % str(FLICKER_SEED_MAX)
	return Vector3(a, r, sd)


## Sprint 263: the level (1 - `amp` .. 1) of a pack's flicker at `t` seconds: two octaves of smooth value noise (`rate`
## and 3.7 x `rate` steps a second) over an integer hash of (step, `seed_value`). A pure function of its arguments: the
## callers pass the render clock (the summed frame deltas), so it never reads game state or any random generator and a
## fixed-fps capture repeats exactly.
static func pack_flicker(t: float, amp: float, rate: float, seed_value: int) -> float:
	var n: float = 0.65 * _value_noise(t * rate, seed_value) + 0.35 * _value_noise(t * rate * 3.7 + 11.0, seed_value + 7919)
	return 1.0 - amp * n


## Smooth value noise in 0..1 at `x` (>= 0): the hash of the two whole steps round it, eased between.
static func _value_noise(x: float, seed_value: int) -> float:
	var base: float = floorf(maxf(x, 0.0))
	var f: float = maxf(x, 0.0) - base
	var s: float = f * f * (3.0 - 2.0 * f)
	return lerpf(_step_hash(int(base), seed_value), _step_hash(int(base) + 1, seed_value), s)


## A 24-bit integer hash of (`step`, `seed_value`) as 0..1 (the 32-bit steps keep every product within 63 bits).
static func _step_hash(step: int, seed_value: int) -> float:
	var h: int = (step * 374761393 + seed_value * 668265263 + 1442695041) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777215.0


## The frame's flicker and beacon, and the shadowed lights' energy. The table
## is written and uploaded only for what moves: the rows of flickering lamps
## and the beacon, and only when one of them is in it.
func _animate(delta: float) -> void:
	_clock += delta
	var focus: Vector3 = _looked_at()
	var reassign: bool = focus.distance_to(_shadow_focus) > REASSIGN_METRES
	var reselect: bool = _select == SELECT_VIEW and (reassign or _view_moved())
	if reassign:
		_assign_shadows(focus)
	elif reselect:
		_choose_view(_jumped(focus))
	# Sprint 63: `select: view` moves its fades on; nothing with `nearest`.
	var faded: bool = false
	if _select == SELECT_VIEW:
		faded = _step_fades(delta)
		if faded or reselect:
			_map_sync()
		if _camera != null and _camera.is_inside_tree():
			_last_eye = _camera.global_position
		_last_focus = focus
	if props != null and _camera != null and _camera.is_inside_tree():
		props.visible = XxiProps.shown_from(-_camera.global_basis.z)
		# A carried lamp's glass stays: from above it reads as the lamp's glow
		# (critic, round 2), and nothing hangs it there in that view.
	for lamp: Lamp in lamps:
		if lamp.flickers:
			lamp.level = flicker(_clock, lamp.phase) if lamp.flick_amp <= 0.0 \
				else pack_flicker(_clock, lamp.flick_amp, lamp.flick_rate, lamp.flick_seed)
		elif lamp.beacon:
			var angle: float = _clock * BEACON_TURNS_PER_SECOND * TAU
			lamp.light.rotation = Vector3(deg_to_rad(-28.0), angle, 0.0)
			lamp.level = 0.55 + 0.45 * absf(sin(angle))
	# A folded lamp can follow its host in lamps. Finish all levels first.
	for lamp: Lamp in lamps:
		if lamp.light != null and not lamp.beacon:
			lamp.light.light_energy = lamp.intensity * LIGHT_ENERGY * lamp.level
			if not _folds.is_empty() and _folds.has(lamp):
				for pair: Variant in DictRead.as_array(_folds[lamp]):
					var entry: Array = pair
					var other: Lamp = entry[0]
					var weight: float = entry[1]
					lamp.light.light_energy += other.intensity * LIGHT_ENERGY * other.level * weight
	if (not _table_animated and not faded) or _table_texture == null:
		return
	if faded:
		_write_table()
		return
	for at: int in range(_table_lamps.size()):
		var lamp: Lamp = _table_lamps[at]
		if lamp.flickers or lamp.beacon:
			_write_row(at, lamp, _fade_of(lamp))
	_table_texture.update(_table)


## Sprint 63, `select: view`: whether the eye moved [constant SELECT_METRES] or
## turned past [constant SELECT_TURN] since the table was last chosen.
func _view_moved() -> bool:
	if _camera == null or not _camera.is_inside_tree():
		return false
	return _camera.global_position.distance_to(_select_eye) > SELECT_METRES \
		or (-_camera.global_basis.z).dot(_select_ahead) < SELECT_TURN


## Sprint 57 (`--xxi-perf=lampunits`, [constant PERF_LAMP_UNITS]): once a
## frame, each shown pool light keeps its shadow map only while one of
## `bodies` (the units' bodies, Node3D) that is drawn stands within its reach
## on the floor plus [constant UNIT_SHADOW_MARGIN]: a cone's footprint
## (POOL_METRES * 1.3 across the floor, [method _assign_shadows]) or an omni's
## range. A pool without a unit keeps its light and its specular, drawn
## without a shadow map. Without the part, nothing.
func follow_units(bodies: Array) -> void:
	if not _perf.has(PERF_LAMP_UNITS) or not _active or _off.has("shadows"):
		return
	var points: PackedVector3Array = PackedVector3Array()
	for node: Variant in bodies:
		var body: Node3D = node
		if body != null and body.is_visible_in_tree():
			points.append(body.global_position)
	_unit_points = points
	_shadows_by_units()


## `lampunits`: each shown pool light's shadow map on or off by [member
## _unit_points] ([method follow_units]; also when [method _assign_shadows]
## hands a light to another fixture). Before the first [method follow_units],
## and in a scene with no unit drawn, no pool light casts a shadow.
func _shadows_by_units() -> void:
	if _off.has("shadows"):
		return
	var points: PackedVector3Array = _unit_points
	for i: int in range(mini(_cones.size(), shadowed_size(_perf))):
		var lights: Array[Light3D] = [_cones[i], _omnis[i]]
		for light: Light3D in lights:
			if not light.visible:
				continue
			var spot: bool = light is SpotLight3D
			var reach: float = (POOL_METRES * 1.3 if spot else _omnis[i].omni_range) + UNIT_SHADOW_MARGIN
			var near: bool = not points.is_empty() and light.is_inside_tree() \
				and in_reach(light.global_position, spot, reach, points)
			if light.shadow_enabled != near:
				light.shadow_enabled = near


## Whether one of `points` lies within `reach` of `at`: across the floor (x, z)
## for a cone (`spot`), in space for an omni ([method follow_units]).
static func in_reach(at: Vector3, spot: bool, reach: float, points: PackedVector3Array) -> bool:
	for p: Vector3 in points:
		var away: float = Vector2(p.x - at.x, p.z - at.z).length() if spot else p.distance_to(at)
		if away <= reach:
			return true
	return false


## Sprint 57: the shadow casters of the pool's lights and the weapon fire:
## the bodies only with `lampbodies`, else every layer (a light's default).
static func lamp_casters(perf: PackedStringArray) -> int:
	return BODY_CASTERS if perf.has(PERF_LAMP_BODIES) else ALL_CASTERS


## Sprint 109: whether the viewport keeps its positional shadow atlas at 16-bit depth under the look: not where the
## preset draws the shadows (`shadows`, [method GraphicsMode.shadows]) unless `off` names [constant OFF_LAMP_DEPTH].
## main sets it with `--xxi-light` and [constant LAMP_DEPTH_ARG] only; without them the project's own 16 bits stay.
static func lamp_atlas_16_bits(shadows: bool, off: PackedStringArray) -> bool:
	return not shadows or off.has(OFF_LAMP_DEPTH)


## Sprint 109: whether `args` ask for the lamps' 24-bit shadow maps ([constant LAMP_DEPTH_ARG]).
static func lamp_depth_requested(args: PackedStringArray) -> bool:
	return args.has(LAMP_DEPTH_ARG)


## Sprint 57: whether the weapon-fire light casts a shadow: not with
## `--xxi-off=shadows`, nor with `firenoshadow`.
static func fire_shadowed(off: PackedStringArray, perf: PackedStringArray) -> bool:
	return not off.has("shadows") and not perf.has(PERF_FIRE_NO_SHADOW)


## Sprint 57: the 3D MSAA for a preset that wants it (`on`, [method
## GraphicsMode.msaa]): 4x, or 2x with `msaa2`, none with `msaa0` (sprint
## 58); none otherwise.
static func msaa_mode(on: bool, perf: PackedStringArray) -> Viewport.MSAA:
	if not on or perf.has(PERF_MSAA_OFF):
		return Viewport.MSAA_DISABLED
	return Viewport.MSAA_2X if perf.has(PERF_MSAA) else Viewport.MSAA_4X


## Sprint 57: the screen-space AA with `fxaa`: FXAA where the preset wants
## MSAA (`on`), none otherwise (and none without the part).
static func screen_aa_mode(on: bool, perf: PackedStringArray) -> Viewport.ScreenSpaceAA:
	return Viewport.SCREEN_SPACE_AA_FXAA if on and perf.has(PERF_FXAA) else Viewport.SCREEN_SPACE_AA_DISABLED


## Sprint 58: whether [XxiPostAa]'s pass is shown: with `postaa`, where the
## preset wants anti-aliasing (`on`).
static func post_aa(on: bool, perf: PackedStringArray) -> bool:
	return on and perf.has(PERF_POST_AA)


## Sprint 57, `poolmerge`: of `chosen` (nearest first), an overhead lamp
## ([member Lamp.pool]) within [constant MERGE_METRES] across the floor and
## [constant MERGE_COLOUR] in colour of an earlier kept overhead one is folded
## into it ([member Lamp.folded]): the kept lamp's cone carries its energy,
## weighted so the pool's centre gets what the folded lamp's own cone gave it
## ([method cone_window]). The kept lamps, in order.
func _fold(chosen: Array[Lamp]) -> Array[Lamp]:
	_folds = {}
	var kept: Array[Lamp] = []
	for lamp: Lamp in chosen:
		var host: Lamp = null
		if lamp.pool:
			for other: Lamp in kept:
				if other.pool and _across(other, lamp.position) <= MERGE_METRES \
						and _colour_gap(other.colour, lamp.colour) <= MERGE_COLOUR:
					host = other
					break
		if host == null:
			kept.append(lamp)
			continue
		lamp.folded = true
		var list: Array = DictRead.as_array(_folds.get(host, []))
		list.append([lamp, cone_window(lamp.height) / maxf(cone_window(host.height), 0.01)])
		_folds[host] = list
	return kept


## The largest channel difference of two colours.
static func _colour_gap(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


## What an overhead lamp's cone ([method _assign_shadows]: range = height *
## 1.3 + 2, no distance decay) gives the floor straight below, as a share of
## its energy: the renderer's range window (1 - (d / range)^4)^2 at d =
## `height`.
static func cone_window(height: float) -> float:
	var nd: float = pow(maxf(height, 0.0) / (maxf(height, 0.0) * 1.3 + 2.0), 4.0)
	return pow(maxf(1.0 - nd, 0.0), 2.0)


## Sprint 57b: how many of the pool's real lights draw a shadow map (the
## first ones, which [method _assign_shadows] hands to the nearest fixtures):
## all [method pool_size] of them, at most 2 with `pool2u`, 1 with `pool1u`.
static func shadowed_size(perf: PackedStringArray) -> int:
	var size: int = pool_size(perf)
	if perf.has(PERF_POOL_ONE_UNSHADOWED):
		return mini(size, 1)
	if perf.has(PERF_POOL_UNSHADOWED):
		return mini(size, SHADOWED - 1)
	if perf.has(PERF_POOL_EXTRA):
		return mini(size, SHADOWED)
	return size


## Sprint 57: how many real lights the shadow pool holds under the cheaper
## drawings `perf` names: [constant SHADOWED], one less with `pool2`, one with
## `pool1`.
static func pool_size(perf: PackedStringArray) -> int:
	if perf.has(PERF_POOL_ONE):
		return 1
	if perf.has(PERF_POOL):
		return SHADOWED - 1
	if perf.has(PERF_POOL_EXTRA):
		return SHADOWED + POOL_EXTRA
	return SHADOWED


## Weapon fire: the brightest effect light this frame (EffectLights' own
## table, read through its public [method EffectLights.pool_top]) as a
## shadow-casting light, fading over a few frames once it is gone. Sprint 25:
## the pool's own lights only -- a presentation layer's pulses (`--xxi-fx`)
## take no shadowed slot.
func follow_fire(effects: EffectLights) -> void:
	if _fire == null or effects == null or not _active or _off.has("fire"):
		return
	var target: float = 0.0
	var top: Array = effects.pool_top()
	if not top.is_empty():
		var colour: Color = Color(DictRead.as_float(top[4]),
			DictRead.as_float(top[5]), DictRead.as_float(top[6]))
		var strength: float = maxf(colour.r, maxf(colour.g, colour.b))
		if strength > 0.0:
			target = strength * FIRE_GAIN
			_fire.position = Vector3(DictRead.as_float(top[0]),
				DictRead.as_float(top[1]), DictRead.as_float(top[2]))
			_fire.light_color = Color(colour.r / strength, colour.g / strength,
				colour.b / strength)
			# Look-development tuning (Sprint 16, by eye on the _C_141 fire
			# frames): the flash reaches about twice its effect light.
			_fire.omni_range = clampf(DictRead.as_float(top[3]) * 2.2, 4.0, 10.0)
	_fire_energy = maxf(target, _fire_energy * FIRE_DECAY)
	_fire.light_energy = _fire_energy
	_fire.visible = _fire_energy > 0.02
	if _fire_warm > 0:
		# Sprint 31: the warm-up (FIRE_WARM_FRAMES, counted whether or not a
		# shot landed in them, so it never comes later): shown, not seen.
		_fire_warm -= 1
		if not _fire.visible:
			_fire.position = _looked_at() + Vector3.UP * FIRE_WARM_LIFT
			_fire.omni_range = FIRE_WARM_RANGE
			_fire.light_energy = FIRE_WARM_ENERGY
			_fire.visible = true
