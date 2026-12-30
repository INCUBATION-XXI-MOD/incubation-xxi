class_name XxiMaterials
extends RefCounted

## Sprint 17 (look development, `--xxi-light` only): per-page material data
## for the XXI lighting, read at run time from a material set outside the
## cache (`--xxi-mat=DIR` holding `materials.json`, or the `.json` itself).
## Presentation only: nothing here enters a save, the hash or the RNG.
##
## **The contract** is the material set's own (`godot_hd_mat_proto`, round
## `r4`, written down there before its maps): the newest round `rN` whose
## entries carry `layers`, keyed by the hd manifest's path
## (`textures/<world set>/<page>.png`). Two layers per page:
##
## - `layers.page`, in the face's own uv (turned or mirrored per quad by the
##   game): `albedo`, `normal` (tangent space, OpenGL), `roughness_offset`,
##   `metalness_add` and the masks `wet`, `damp`, `rim`, `depth`, `wear`,
##   `rust`, `dirt`, `ao`;
## - `layers.detail`, tiled by world XZ every `period_m` metres in a fixed
##   world frame (tangent +X, bitangent +Z): `albedo` (a grey multiplier, 0.5
##   is 1), `normal`, `roughness`, `metalness`.
##
## How they combine is the entry's `combine` block, done in the `XXI_MAT`
## variant of scene.gdshaderinc. A map the entry leaves out gets a neutral
## stand-in. Paths are relative to the index's folder. While the look is
## active the bound faces draw with [constant SHADER]; inactive, they get
## their own shader back, so a page without a material keeps today's picture.
##
## **Sprint 18: grade, optional maps, emissive.** An entry may carry
##
## - `grade`: the entry's own look, every key optional, a page without one gets
##   the neutral grade ([constant GRADE_PARAMS] holds names, neutral values and
##   limits; qa/sprint18/NOTES.md explains them). The floor's pass-3 numbers are
##   its entry's `grade`;
## - `layers.page.files.emissive`: a greyscale mask in page uv, with the entry's
##   `emissive_color` (3 numbers, default white), `emissive_gain` (default 1) and
##   `emissive_hue` (0..1, the share of the page's own hue the colour takes, 0);
## - any subset of the layer maps. An entry that names a map besides the
##   emissive mask is the layered material (the floor): its shader declares a
##   sampler for each map it names and no other. An entry with none draws the
##   page's own picture and lighting path, graded, plus the emission.
##
## **Sprint 21: the scenery form.** An entry with `"form": "scenery"` is a page
## that is not a floor (the crates): its own picture stays the albedo, through
## its grade, and [constant SCENERY_MAPS] give it material response -- `normal`
## (tangent space, OpenGL, page uv) and `masks` (RGBA: roughness, occlusion,
## wear, dirt) -- lit per pixel by the lamp table with a specular term, in the
## layered template with XXI_SCENERY defined: no detail layer, wet zones, puddles
## or reflection pass. `form` may also say "layered" or "page"; without it the
## form follows the maps as in sprint 18. A scenery entry none of whose maps can
## be read draws in the page form, with a warning.
##
## **Sprint 22: packed masks and the add-ons' materials.** The layered form may
## name a pack ([constant PACKS]: `surface`, `water`, `grime`, RGBA files whose
## channels are those maps) in place of its grey maps, so the floor reads three
## textures instead of ten; a pack and one of its own maps in one entry are
## refused. The round may carry a `props` object: the wall add-ons' materials
## ([XxiProps]), each a scenery-form entry with its own picture
## ([constant PROP_MAPS]) tiled every `period_m` metres; see [method prop_problem].
##
## **Under the classic presets** (ORIGINAL, SMOOTH) the lighting is built when
## `--xxi-light` is passed but never switched on: [method set_active] is called
## with false, the faces keep their own shaders and the picture is the preset's
## (the pixel proof holds the classic preset with the flags on equal to the
## flags off). The cost is the build, kept hidden. `--xxi-mat` without
## `--xxi-light` is ignored, with a warning (main.gd).
##
## **Sprint 66: a mission's own set.** `--xxi-mat=DIR` names a root: the shared
## set is `DIR/materials.json` (as before), and a mission may have its own,
## `DIR/missions/<mission>/materials.json` ([constant MISSIONS_DIR]), which is
## then read instead of the shared one -- the whole set, not a merge; its paths
## resolve against its own folder ([method set_for_mission]). A mission without
## that file draws with the shared set, so a root with no `missions/` folder is
## exactly today's. A mission file that cannot be read is refused with its
## reason, as a broken shared set is, and the mission draws with no set: there
## is no fallback to the shared one (a half-meant look would pass unnoticed).
## `--xxi-mat` naming the `.json` itself has no missions.
##
## **Sprint 71: the unit types' own models.** A unit type with no Charisma body
## -- the barrels, the case: player 0xFC's inanimate types -- stands as its model
## column, which [UnitsView] builds with [MeshBuilder] under the units' node on
## every rebuild, so the binding above (once, at load, under the scenery) never
## reached it, and its page drew ungraded beside a graded hall
## (qa/sprint71/NOTES.md). [method dress_model] binds the set's page entries to
## such a model as it is built, in the page or the scenery form (a layered entry
## is refused there: no detail layer, wet zones or reflection pass on a unit's
## model), and [method set_active] switches it with the scenery. The data is the
## same page entry the scenery takes: a page both draw (the case's `under`, also a
## crate stack's) gets one material. Main hands this set to the units unless
## `--xxi-off=unitmat` ([constant OFF_MODELS]). A set with no entry for a model's
## page leaves it exactly as before.
##
## **Sprint 90: three surface enablers** (qa/sprint90/NOTES.md). Each is optional data
## in an entry, so a set without the new keys draws exactly as before, and each is a
## part `--xxi-off=` can leave out (the entry then draws as if it lacked the key; a
## variation's atlas, which the maps' layout needs, is then read as its first variant
## in every bay):
##
## - `variation` ([constant OFF_VARY], layered and scenery forms): per-bay variation
##   of the maps it names. A face's bay is its own centre (found from its page
##   rectangle) snapped to a grid of half a bay (`bay_m` metres, from `origin_m`
##   [x, z], default the game's fields: 2 m from [-1, -1]; the snap's edges kept off
##   the field centres and edges the game's faces are centred on, scene.gdshaderinc
##   XXI_VARY_SNAP), with the side it faces; a stable hash of the two picks, the same
##   every run, the bay's variant and turn. That guarantee (no face whose centre lies on a
##   field centre or edge is split between two bays) holds for the default grid, `origin_m`
##   [-1, -1] with `bay_m` 2; another origin or bay size moves the snap's edges with it, and
##   the data must then keep its faces' centres off them. `maps` (layered: `albedo`, `normal`, `surface`, `grime`; scenery:
##   `albedo`, `normal`, `masks`) are read in the bay's way; every other map, and
##   `page`, as before. `variants` (1 to 4, default 1): those maps are 2 x 2 atlases
##   of the page's layout, variant k in the quadrant (k mod 2, k div 2) (2 and 3 use
##   the first quadrants only); `turn` ("none", "flip", "d4"; default "none") turns
##   or mirrors their read about the face's rectangle (a quarter turn only where the
##   rectangle is square on the page); `offset` (layered only, with one variant)
##   shifts it by a share of the page (a map that tiles; a face that shows the whole
##   page). Geometry, the cache and `page` are untouched. The height and the emissive
##   mask are never varied, so an entry with a height takes no `turn` or `offset`, and
##   one with an emissive mask cannot vary its albedo. On a unit's own model
##   ([method dress_model]) the bay is the field the model stands on: the types dressed
##   there are the inanimate barrels and cases, which never move.
## - the `height` page map ([constant OFF_PARALLAX], layered form only): a grey map,
##   1 the plate's top, 0 `depth_m` below it, read as a small parallax (a few steps)
##   that shifts the page maps (not the water, the detail layer or the picture), fading
##   out at grazing angles and from `fade_m[0]` to `fade_m[1]` metres from the camera.
##   The top never moves, so what stands on it does not swim; light() and the shadows
##   are unchanged. The optional `parallax` object tunes it: `depth_m` (up to
##   [constant PARALLAX_DEPTH_MAX]), `steps` (1 to [constant PARALLAX_STEPS_MAX]),
##   `fade_m`. It reads the packs: an entry with a height map names `surface` and
##   `grime`, not their maps one by one.
## - the scenery form's `albedo` page map ([constant OFF_ALBEDO]): the face's picture
##   in place of its page, on a uniform of its own (`xxi_scenery_albedo`), so a new
##   prop picture rides the material set and stays XXI only: `page`, which the
##   bindings and the look-off and ORIGINAL draws go by, is never touched. Read in page
##   uv inside the face's rectangle, as the page is; the page's lamp texels do not glow
##   through it (an entry gives its lights an emissive mask). It is a scenery map, so
##   an entry with only an albedo is the scenery form too.
##
## **Sprint 95: the unit types' own models replaced** (qa/sprint92/NOTES.md "The tracked change
## route M needs", qa/sprint95/NOTES.md). The round may carry [constant PROP_MODELS], keyed by a
## prototype's name (`A_BOX.3DI`): a new mesh for that model column, drawn in its place while the
## look is active. One record ([method prop_model_problem]): `mesh` (a glTF file holding one mesh
## node with one surface, its uv one 0..1 picture), `variants` (1 to
## [constant PROP_MODEL_VARIANTS_MAX] objects of [constant PROP_MODEL_MAPS], each with its
## `albedo` and, optionally, its own `mesh` in place of the record's), the scenery form's `grade` keys and the `emissive_*` keys (the record's own look,
## neutral where it names none: the page's entry is not read), `source`, `note`. The mesh must stay
## inside the 1997 prototype's bounds (+ [constant PROP_MODEL_SLACK] m): cover, sight and the hit
## tables are `core`'s type tables, the mesh only decides what is seen. [UnitsView] keeps the 1997
## `model` node exactly as before and gets a sibling [constant PROP_MODEL_NODE]
## ([method attach_prop_model]); [method set_active] shows one and hides the other, so ORIGINAL and
## SMOOTH (look built, never active) draw the 1997 model. The variant is a stable hash of the field
## the model stands on ([method prop_model_variant]). The prop's death, a class-0 blob drawing the
## same prototype ([BlobModels]), takes the same mesh while the look is active, so the 1997 box
## does not fly up out of the new one; its timing is the blob program's. A record that is refused
## leaves the 1997 model, with a warning once. Nothing here reaches a save, the hash or the RNG.

const ARG: String = "--xxi-mat="
## Sprint 71: the `--xxi-off=` part that keeps the set off the unit types' own
## models ([method dress_model]; read by main).
const OFF_MODELS: String = "unitmat"
## Sprint 90: the `--xxi-off=` parts of the three surface enablers (read through the
## parts [method create] is given).
const OFF_VARY: String = "matvar"
const OFF_PARALLAX: String = "matpar"
const OFF_ALBEDO: String = "matalb"
## Sprint 90: the entry's per-bay variation, its keys, the maps each form may vary
## (name -> the bit the shader tests, `xxi_vary_maps`), the turns and the limits.
const VARIATION: String = "variation"
const VARY_KEYS: Array[String] = ["bay_m", "variants", "maps", "turn", "offset", "origin_m", "note"]
const VARY_LAYERED: Dictionary = {"albedo": 1, "normal": 2, "surface": 4, "grime": 8}
const VARY_SCENERY: Dictionary = {"albedo": 1, "normal": 2, "masks": 16}
const VARY_TURNS: Array[String] = ["none", "flip", "d4"]
const VARY_BAY_MIN: float = 0.25
const VARY_BAY_MAX: float = 64.0
const VARY_VARIANTS_MAX: int = 4
## The game's fields: 2 m wide, centred on even metres (WorldSpace.cell_centre).
const VARY_ORIGIN: Vector2 = Vector2(-1.0, -1.0)
const VARY_ORIGIN_MAX: float = 10000.0
## Sprint 90: the floor's parallax ([constant PAGE_MAPS] `height`) and its tuning.
const PARALLAX: String = "parallax"
const PARALLAX_KEYS: Array[String] = ["depth_m", "steps", "fade_m", "note"]
const PARALLAX_DEPTH_MAX: float = 0.05
const PARALLAX_STEPS_MAX: int = 4
const PARALLAX_FADE_MAX: float = 200.0
## depth_m, steps, fade from, fade to (metres).
const PARALLAX_DEFAULT: Vector4 = Vector4(0.012, 3.0, 6.0, 20.0)
## The grey maps a pack holds, which an entry with a height map must not name one by one.
const PARALLAX_UNPACKED: Array[String] = ["roughness_offset", "metalness_add", "wear", "rust", "dirt", "ao"]
## Sprint 102: a layered entry's plate grid for the relief ([XxiRelief], drawn only with
## `--xxi-relief`): `plates` [across u, across v] divisions of the page (its painted plate seams
## at k / n of the page), the plates' lift `height_m` and their chamfer `bevel_m`, and (sprint 102's
## B) `sheen_m` and `sheen_rough`, a band that wide inside every plate edge polished to that
## roughness at most, `seam_m`, grime packed that wide in the seam, and `spread`, each plate's
## roughness drawn up to that share either way (absent `sheen_m`: none of these, no variant). Kept below the
## markers', the contact discs' and the blood marks' 0.03 m lift. Read only by [XxiRelief]; a
## draw without the switch never looks at it.
const RELIEF: String = "relief"
const RELIEF_KEYS: Array[String] = ["plates", "height_m", "bevel_m", "sheen_m", "sheen_rough", "seam_m", "spread", "note"]
const RELIEF_PLATES_MAX: int = 64
const RELIEF_HEIGHT_MAX: float = 0.025
const RELIEF_BEVEL_MAX: float = 0.2
const RELIEF_SHEEN_MAX: float = 0.5
const RELIEF_SPREAD_MAX: float = 0.9
## sheen_rough when the entry gives `sheen_m` alone.
const RELIEF_SHEEN_ROUGH: float = 0.15
## height_m, bevel_m when the entry leaves them out.
const RELIEF_DEFAULT: Vector2 = Vector2(0.015, 0.04)
const INDEX_FILE: String = "materials.json"
## Sprint 66: the folder under the root that holds the missions' own sets.
const MISSIONS_DIR: String = "missions"
const SHADER: String = "res://game/shaders/scene_xxi_mat.gdshader"
const LAYERS: String = "layers"
const GRADE: String = "grade"
const EMISSIVE: String = "emissive"
## The wet floor's screen-space reflection, drawn as the bound faces' next pass
## while the look is active, and the uniforms it shares with the face.
const WET_SHADER: String = "res://game/shaders/xxi_wet.gdshader"
const WET_UNIFORMS: Array[String] = ["xxi_page_wet", "xxi_page_damp", "xxi_detail_normal",
	"xxi_detail_period", "xxi_detail_origin"]
## The contract's file names per layer and the uniform each one feeds, with
## the neutral value of its stand-in.
const PAGE_MAPS: Dictionary = {
	"albedo": ["xxi_page_albedo", Color(1, 1, 1)],
	"normal": ["xxi_page_normal", Color(0.5, 0.5, 1.0)],
	"roughness_offset": ["xxi_page_rough", Color(0.5, 0.5, 0.5)],
	"metalness_add": ["xxi_page_metal", Color(0, 0, 0)],
	"wet": ["xxi_page_wet", Color(0, 0, 0)],
	"damp": ["xxi_page_damp", Color(0, 0, 0)],
	"rim": ["xxi_page_rim", Color(0, 0, 0)],
	"depth": ["xxi_page_depth", Color(0, 0, 0)],
	"wear": ["xxi_page_wear", Color(0, 0, 0)],
	"rust": ["xxi_page_rust", Color(0, 0, 0)],
	"dirt": ["xxi_page_dirt", Color(0.5, 0.5, 0.5)],
	"ao": ["xxi_page_ao", Color(1, 1, 1)],
	EMISSIVE: ["xxi_page_emissive", Color(0, 0, 0)],
	# Sprint 22: the packs ([constant PACKS]). The colour keeps the table's layout
	# and is each channel's neutral value; no stand-in texture is bound for a pack.
	"surface": ["xxi_page_surface", Color(0.5, 0, 0, 0)],
	"water": ["xxi_page_water", Color(0, 0, 0, 0)],
	"grime": ["xxi_page_grime", Color(0.5, 1, 0, 1)],
	# Sprint 90: the parallax's height (1 the top); no stand-in is bound for it.
	"height": ["xxi_page_height", Color(1, 1, 1)],
}
## Sprint 22: the layered form's packed masks: each pack's channels, red first,
## are the grey maps it replaces (`grime` uses red and green only). A pack must
## be an RGB or RGBA picture (four channels where it has four maps).
const PACKS: Dictionary = {
	"surface": ["roughness_offset", "metalness_add", "wear", "rust"],
	"water": ["wet", "damp", "rim", "depth"],
	"grime": ["dirt", "ao"],
}
## Sprint 22: the round's add-on materials (`props`, keyed by name) and the maps
## one takes: `albedo` (its picture, sRGB, required), `normal` and `masks` as the
## scenery form's. `period_m` (default 1, [constant PROP_PERIOD_MIN] to [constant PROP_PERIOD_MAX]) is
## the size of one tile of them in metres.
const PROPS: String = "props"
const PROP_MAPS: Dictionary = {
	"albedo": ["page", Color(0.18, 0.19, 0.21)],
	"normal": ["xxi_page_normal", Color(0.5, 0.5, 1.0)],
	"masks": ["xxi_page_masks", Color(0.5, 1.0, 0.0, 0.5)],
}
const PROP_PERIOD_MIN: float = 0.05
const PROP_PERIOD_MAX: float = 16.0
## The add-on material's own keys besides `form`, `layers` and `grade`.
const PROP_KEYS: Array[String] = ["form", "layers", "grade", "period_m", "role", "source", "note"]
const DETAIL_MAPS: Dictionary = {
	"albedo": ["xxi_detail_albedo", Color(0.5, 0.5, 0.5)],
	"normal": ["xxi_detail_normal", Color(0.5, 0.5, 1.0)],
	"roughness": ["xxi_detail_rough", Color(0.6, 0.6, 0.6)],
	"metalness": ["xxi_detail_metal", Color(0, 0, 0)],
}
## Sprint 21: the scenery form's page maps (no detail layer). `masks` packs
## roughness (r, absolute), occlusion (g, 1 open), wear (b, paint worn to bare
## steel) and dirt (a, 0.5 neutral) in one texture, so a crate costs two reads.
const SCENERY_MAPS: Dictionary = {
	"normal": ["xxi_page_normal", Color(0.5, 0.5, 1.0)],
	"masks": ["xxi_page_masks", Color(0.5, 1.0, 0.0, 0.5)],
	EMISSIVE: ["xxi_page_emissive", Color(0, 0, 0)],
	# Sprint 90: the face's picture on its own uniform (never `page`), sRGB as the page.
	"albedo": ["xxi_scenery_albedo", Color(1, 1, 1)],
}
## The entry's `form` key and its values.
const FORM: String = "form"
const FORM_PAGE: String = "page"
const FORM_LAYERED: String = "layered"
const FORM_SCENERY: String = "scenery"
const FORMS: Array[String] = [FORM_PAGE, FORM_LAYERED, FORM_SCENERY]

## The grade's keys: [uniform, neutral value, kind, lowest, highest]. Kinds:
## "f" a number, "v2" two numbers, "v3" three. The neutral value is what an
## entry without a grade gets: the albedo untouched, the sun's pass the
## XXI ambient's, the roughness unremapped, no mirrored hall.
##
## **Where the upper limits come from** (a limit only refuses a typo, a value
## that cannot be meant; it is not a look): `value`, `tint` and `ambient` are
## linear factors around 1 (the floor uses 0.42, [0.72, 1.0, 1.18] and
## [0.30, 0.40, 0.56]; the walls 0.26-0.30), and 4 is two stops of lift, more
## than any grade should give. `lamp_lift` is the reciprocal of the cut the lamps
## must see through (the floor's 5.5, about 2.3 x 1 / 0.42), so 16 is three
## times the floor's. `env_*` are radiances of the dim hall (0.05-0.20), 4 is
## far above. `emissive_color` is an HDR tint per channel (1 is the colour
## itself), 4 two stops; `emissive_gain` is measured against the lamp glow's
## own gains (XXI_GLOW_GAIN 3, the fixture core 9 in XxiLighting), so 32 is
## 3.5 x the hottest.
const GRADE_PARAMS: Dictionary = {
	"value": ["xxi_grade_value", 1.0, "f", 0.0, 4.0],
	"tint": ["xxi_grade_tint", Vector3(1, 1, 1), "v3", 0.0, 4.0],
	"cold": ["xxi_grade_cold", 0.0, "f", 0.0, 1.0],
	"ambient": ["xxi_grade_ambient", Vector3(0.70, 0.72, 0.80), "v3", 0.0, 4.0],
	"edge_dark": ["xxi_grade_edge_dark", 0.0, "f", 0.0, 1.0],
	"rough_dry": ["xxi_grade_rough_dry", Vector2(0, 1), "v2", 0.0, 1.0],
	"rough_wet": ["xxi_grade_rough_wet", Vector2(0, 1), "v2", 0.0, 1.0],
	"lamp_lift": ["xxi_grade_lamp_lift", 1.0, "f", 0.0, 16.0],
	"water_f0": ["xxi_grade_water_f0", 0.02, "f", 0.0, 1.0],
	"ripple": ["xxi_grade_ripple", 0.0, "f", 0.0, 1.0],
	"env_low": ["xxi_grade_env_low", Vector3(0, 0, 0), "v3", 0.0, 4.0],
	"env_high": ["xxi_grade_env_high", Vector3(0, 0, 0), "v3", 0.0, 4.0],
	# Sprint 21, scenery form: bare steel's reflectance at normal incidence (a
	# reflectance, so 0..1; iron is about 0.56).
	"metal_f0": ["xxi_grade_metal_f0", Vector3(0.56, 0.57, 0.58), "v3", 0.0, 1.0],
	# Scenery form: the specular's gain (4 is two stops) and the share of it a cold
	# (ceiling) lamp keeps (a share, 0..1).
	"spec_gain": ["xxi_grade_spec_gain", 1.0, "f", 0.0, 4.0],
	"spec_cold": ["xxi_grade_spec_cold", 1.0, "f", 0.0, 1.0],
}
## The entry-level emissive keys, in the same layout (limits: see above).
## The grade keys that act in the page form (the page's own picture and
## lighting path); the rest belong to the layered material.
const PAGE_FORM_GRADE: Array[String] = ["value", "tint", "cold", "ambient"]
## The grade keys that act in the scenery form (sprint 21).
const SCENERY_FORM_GRADE: Array[String] = ["value", "tint", "cold", "ambient", "rough_dry",
	"lamp_lift", "env_low", "env_high", "metal_f0", "spec_gain", "spec_cold"]
## The grade keys only the scenery form reads.
const SCENERY_ONLY_GRADE: Array[String] = ["metal_f0", "spec_gain", "spec_cold"]
## Sprint 23: the grade keys only an add-on material takes (in the same layout as
## [constant GRADE_PARAMS]): its grime towards the foot -- how high over the
## floor it reaches (metres; 0 is none), how much darker it makes the paint at
## the floor (a share) and how much rougher (towards 1, a share). Read through
## the add-on's height over the floor ([XxiProps], UV2).
const PROP_GRADE_PARAMS: Dictionary = {
	"grime_height": ["xxi_prop_grime_height", 0.0, "f", 0.0, 20.0],
	"grime_dark": ["xxi_prop_grime_dark", 0.0, "f", 0.0, 1.0],
	"grime_rough": ["xxi_prop_grime_rough", 0.0, "f", 0.0, 1.0],
}
const EMISSIVE_PARAMS: Dictionary = {
	"emissive_color": ["xxi_emis_color", Vector3(1, 1, 1), "v3", 0.0, 4.0],
	"emissive_gain": ["xxi_emis_gain", 1.0, "f", 0.0, 32.0],
	"emissive_hue": ["xxi_emis_hue", 0.0, "f", 0.0, 1.0],
}

## Sprint 95: the round's replacement models ([method prop_model_problem]), a record's keys, the
## maps a variant takes (name -> the scenery uniform it feeds), the limits, the sibling's node name
## and the meta [UnitsView] marks a 1997 model with (its prototype's name).
const PROP_MODELS: String = "prop_models"
const PROP_MODEL_KEYS: Array[String] = ["mesh", "variants", "grade", "emissive_color", "emissive_gain",
	"emissive_hue", "source", "note"]
const PROP_MODEL_MAPS: Dictionary = {
	"albedo": "xxi_scenery_albedo",
	"normal": "xxi_page_normal",
	"masks": "xxi_page_masks",
	EMISSIVE: "xxi_page_emissive",
}
const PROP_MODEL_VARIANTS_MAX: int = 4
## Half a millimetre (qa/sprint92/NOTES.md: the harness' `inside=` check).
const PROP_MODEL_SLACK: float = 0.0005
const PROP_MODEL_NODE: String = "model_xxi"
const PROP_MODEL_META: StringName = &"xxi_prototype"
## The `--xxi-off=` part that leaves the replacement models out (the 1997 models drawn, dressed as before).
const OFF_PROP_MODELS: String = "propmdl"

## What [method read_index] found: `ok`, `reason`, `round`, `base` (the
## folder paths are relative to) and `entries` (page key -> entry).
var index: Dictionary = {}
## The materials bound: [ShaderMaterial, its own Shader, the uniforms, the
## reflection pass (or null), its own next pass, the variant drawn while active].
var _bound: Array[Array] = []
## Sprint 102: a bound face material's instance id -> [its index in `_bound`, its entry's
## [constant RELIEF] object], and the relief's materials built from them ([method relief_material]).
var _reliefs: Dictionary = {}
var _relief_materials: Dictionary = {}
## Shader variants made so far, by their defines (pages with the same maps
## share one).
var _variants: Dictionary = {}
var _active: bool = false
## Sprint 22: the add-on materials made so far, by name ([method prop_material]).
var _props: Dictionary = {}
## Sprint 71 ([method dress_model]): the page bank [method create] read (texture ->
## id), the bank itself and its world set; per page key, the draw a unit model's
## face gets ([shader variant, uniforms], or [] when the entry is refused there);
## and the faces dressed: [WeakRef to the ShaderMaterial, its own Shader, the
## variant, the uniforms]. A face's material belongs to a model the next rebuild
## frees, so it is held weakly and dropped when gone.
var _ids: Dictionary = {}
var _textures: Dictionary = {}
var _world_set: String = ""
var _model_draws: Dictionary = {}
var _models: Array[Array] = []
## Sprint 90: the look's `--xxi-off=` parts ([method create]).
var _off: PackedStringArray = PackedStringArray()
## Sprint 95: per prototype, its replacement made once ([ArrayMesh, the materials per variant]), or []
## when it is refused; and the pairs [method attach_prop_model] switches: [WeakRef to the 1997 node,
## WeakRef to its sibling]. A pair belongs to a unit node the next rebuild frees.
var _prop_models: Dictionary = {}
var _prop_pairs: Array[Array] = []
## Audit phase 3b: the textures of every map this set read, by file content ([method map_texture]): a map named by two entries,
## by the pages' faces and a unit model's draw of the same page, or under two names is read, decoded and uploaded once. Per set
## (an instance), never a `static var`. The static readers take it as an optional last argument; none given is the old behaviour.
var _share: MapShare = MapShare.new()


## One map held by a [MapShare]: its texture, the mean colour of the decoded picture (taken only when the caller asked, for a
## normal map's tilt), the format read (the block format for prebuilt maps) and whether the texture is block-compressed.
class MapEntry extends RefCounted:
	var texture: ImageTexture = null
	var format: Image.Format = Image.FORMAT_MAX
	var mean: Color = Color.BLACK
	var compressed: bool = false


## A private CPU image per job. No scene, mesh, texture or cache access on workers.
class MapJob extends RefCounted:
	var path: String
	var normal: bool
	var image: Image
	var mean: Color = Color.BLACK


## The maps a set has read and what reading them cost: `loads` files decoded, `hits` reads answered by an earlier texture of the
## same content, `compressed` textures made block-compressed, `usec` spent decoding, converting and compressing.
class MapShare extends RefCounted:
	# Scoped to one visible page, including its detail layer.
	var planning: bool = false
	var keys: Dictionary[String, String] = {}
	var pending: Dictionary[String, MapJob] = {}
	var by_key: Dictionary[String, MapEntry] = {}
	var compress: bool = true
	var loads: int = 0
	var hits: int = 0
	var compressed: int = 0
	var usec: int = 0
	## Audit R1: the time spent hashing file contents for the key (kept in the memory log to show what the key costs).
	var hash_usec: int = 0


## `--xxi-mat=`'s path in `args`, or `""`.
static func path_from_args(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg.begins_with(ARG):
			return arg.trim_prefix(ARG)
	return ""


## Sprint 66: the set `path` (`--xxi-mat`'s root) gives `mission`:
## `<path>/missions/<mission>` when that folder holds [constant INDEX_FILE],
## else `path` itself (the shared set). `path` is returned unchanged when it is
## empty or names the `.json` itself, and for a mission name that is empty or not
## a plain file name (no separators, no `..`).
static func set_for_mission(path: String, mission: String) -> String:
	if path.is_empty() or path.ends_with(".json") or mission.is_empty():
		return path
	if not mission.is_valid_filename() or mission.begins_with("."):
		return path
	var own: String = path.path_join(MISSIONS_DIR).path_join(mission)
	if FileAccess.file_exists(own.path_join(INDEX_FILE)):
		return own
	return path


## The round of `document` to use: the highest `rN` whose entries carry
## [constant LAYERS] (earlier rounds have flat `maps` and are not this
## contract).
static func pick_round(document: Dictionary) -> String:
	var best: String = ""
	var best_n: int = -1
	for key: Variant in document:
		var name: String = str(key)
		if not name.begins_with("r") or not name.substr(1).is_valid_int():
			continue
		if not document[key] is Dictionary:
			continue
		var entries: Dictionary = DictRead.as_dict(document[key])
		var layered: bool = false
		for page: Variant in entries:
			if entries[page] is Dictionary and DictRead.as_dict(entries[page]).has(LAYERS):
				layered = true
		var n: int = name.substr(1).to_int()
		if layered and n > best_n:
			best = name
			best_n = n
	return best


## `text` parsed as JSON, or null when it is not JSON (the engine's
## `JSON.parse_string` prints an error for that; the callers refuse the file by
## name instead).
static func parse_json(text: String) -> Variant:
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


## The index at `path` (a folder holding [constant INDEX_FILE], or the file).
static func read_index(path: String) -> Dictionary:
	var file: String = path if path.ends_with(".json") else path.path_join(INDEX_FILE)
	if not FileAccess.file_exists(file):
		return {"ok": false, "reason": "no material index at %s" % file}
	# A file that is not a JSON object (broken, empty, a list) parses to null or
	# another type: refuse it by name, never feed it to the narrowing helpers.
	var parsed: Variant = parse_json(FileAccess.get_file_as_string(file))
	if not parsed is Dictionary:
		return {"ok": false, "reason": "%s is not a JSON object" % file}
	var document: Dictionary = DictRead.as_dict(parsed)
	var round: String = pick_round(document)
	if round.is_empty():
		return {"ok": false, "reason": "%s has no round with `%s`" % [file, LAYERS]}
	return {"ok": true, "reason": "", "round": round, "base": file.get_base_dir(),
		"entries": DictRead.as_dict(document[round])}


## Why `entry` cannot be drawn, or "": the detail layer's `period_m` divides the
## world position in the shader, so it must be a positive number; a `grade` or
## emissive value must be what [constant GRADE_PARAMS] says (an unknown grade key
## is refused by name too, so a misspelt parameter cannot go unnoticed).
static func entry_problem(entry: Dictionary) -> String:
	var layers: Variant = entry.get(LAYERS, {})
	if not layers is Dictionary:
		return "`%s` is not an object" % LAYERS
	if entry.has(FORM) and not (entry[FORM] is String and FORMS.has(str(entry[FORM]))):
		return "`%s` must be one of %s, got %s" % [FORM, ", ".join(FORMS), str(entry[FORM])]
	var scenery: bool = str(entry.get(FORM, "")) == FORM_SCENERY
	var detail: Variant = DictRead.as_dict(layers).get("detail", {})
	if not detail is Dictionary:
		return "`detail` is not an object"
	var period: Variant = DictRead.as_dict(detail).get("period_m", 4.0)
	if not (period is float or period is int) or not DictRead.as_float(period) > 0.0:
		return "detail `period_m` must be a positive number, got %s" % str(period)
	for layer: String in ["page", "detail"]:
		var body: Variant = DictRead.as_dict(layers).get(layer, {})
		if not body is Dictionary:
			return "`%s` is not an object" % layer
		var files: Variant = DictRead.as_dict(body).get("files", {})
		if not files is Dictionary:
			return "`%s.files` is not an object" % layer
		var table: Dictionary = PAGE_MAPS if layer == "page" else DETAIL_MAPS
		if scenery:
			# The scenery form has no detail layer and its own page maps.
			if layer == "detail" and not DictRead.as_dict(files).is_empty():
				return "the scenery form has no `detail` layer"
			table = SCENERY_MAPS
		for map: Variant in DictRead.as_dict(files):
			# An explicit page form draws the page's own picture: a layer map there
			# would be dropped without a word, so it is refused by name.
			if str(entry.get(FORM, "")) == FORM_PAGE and str(map) != EMISSIVE:
				return "the page form takes only the `%s` mask, got `%s` under `%s`" % [
					EMISSIVE, str(map), layer]
			if not table.has(str(map)):
				var hint: String = " (the emissive mask is a page map)" if str(map) == EMISSIVE else ""
				if SCENERY_MAPS.has(str(map)) and not scenery:
					hint = " (a scenery-form map: `\"%s\": \"%s\"`)" % [FORM, FORM_SCENERY]
				return "unknown map `%s` under `%s`%s" % [str(map), layer, hint]
		# Sprint 22: a pack replaces its maps; both at once would leave one of the
		# two unread without a word.
		for pack: String in PACKS:
			if layer != "page" or not DictRead.as_dict(files).has(pack):
				continue
			for member: Variant in DictRead.as_array(PACKS[pack]):
				if DictRead.as_dict(files).has(str(member)):
					return "`%s` packs %s; name the pack or its maps, not both (got `%s` too)" % [
						pack, ", ".join(PackedStringArray(DictRead.as_array(PACKS[pack]))), str(member)]
	var enabler: String = variation_problem(entry)
	if enabler.is_empty():
		enabler = parallax_problem(entry)
	if enabler.is_empty():
		enabler = relief_problem(entry)
	if not enabler.is_empty():
		return enabler
	var grade: Variant = entry.get(GRADE, {})
	if not grade is Dictionary:
		return "`%s` is not an object" % GRADE
	var graded: Dictionary = DictRead.as_dict(grade)
	for key: Variant in graded:
		var name: String = str(key)
		if not GRADE_PARAMS.has(name):
			return "unknown grade parameter `%s`" % name
		var wrong: String = param_problem("grade `%s`" % name, graded[key],
			DictRead.as_array(GRADE_PARAMS[name]))
		if not wrong.is_empty():
			return wrong
	for name: String in EMISSIVE_PARAMS:
		if entry.has(name):
			var wrong: String = param_problem("`%s`" % name, entry[name],
				DictRead.as_array(EMISSIVE_PARAMS[name]))
			if not wrong.is_empty():
				return wrong
	return ""


## Sprint 90: the page layer's files `entry` names (an object, or empty).
static func page_files(entry: Dictionary) -> Dictionary:
	return DictRead.as_dict(DictRead.as_dict(DictRead.as_dict(entry.get(LAYERS, {})).get("page", {})).get(
		"files", {}))


## Whether `raw` is a whole number from `low` to `high` (JSON gives a float for every number).
static func whole_in(raw: Variant, low: int, high: int) -> bool:
	if not (raw is float or raw is int):
		return false
	var number: float = DictRead.as_float(raw)
	return number == floorf(number) and number >= float(low) and number <= float(high)


## Whether `raw` is a number from `low` to `high`.
static func number_in(raw: Variant, low: float, high: float) -> bool:
	if not (raw is float or raw is int):
		return false
	var number: float = DictRead.as_float(raw)
	return not is_nan(number) and number >= low and number <= high


## Sprint 90: why `entry`'s [constant VARIATION] cannot be drawn, or "" (none, or a good one): an
## object of [constant VARY_KEYS] in the layered or scenery form, `maps` a non-empty list of that
## form's variable maps ([constant VARY_LAYERED], [constant VARY_SCENERY]) that the entry names,
## `bay_m`, `variants`, `turn`, `offset` and `origin_m` within their limits (`offset` in the layered
## form only, with one variant); sprint 91: one that does nothing (one variant, no turn, no offset) is refused.
static func variation_problem(entry: Dictionary) -> String:
	if not entry.has(VARIATION):
		return ""
	if not entry[VARIATION] is Dictionary:
		return "`%s` is not an object" % VARIATION
	var vary: Dictionary = DictRead.as_dict(entry[VARIATION])
	for key: Variant in vary:
		if not VARY_KEYS.has(str(key)):
			return "unknown `%s` key `%s` (it takes %s)" % [VARIATION, str(key), ", ".join(VARY_KEYS)]
	var form: String = form_of(entry)
	if form == FORM_PAGE:
		return "`%s` needs the layered or the scenery form" % VARIATION
	var table: Dictionary = VARY_SCENERY if form == FORM_SCENERY else VARY_LAYERED
	var maps: Variant = vary.get("maps", [])
	if not maps is Array or DictRead.as_array(maps).is_empty():
		return "`%s.maps` must list the maps that vary (%s)" % [VARIATION,
			", ".join(PackedStringArray(table.keys()))]
	var files: Dictionary = page_files(entry)
	for map: Variant in DictRead.as_array(maps):
		if not table.has(str(map)):
			return "`%s.maps`: the %s form cannot vary `%s` (it varies %s)" % [VARIATION, form, str(map),
				", ".join(PackedStringArray(table.keys()))]
		if not files.has(str(map)):
			return "`%s.maps` names `%s`, which the entry's page layer does not" % [VARIATION, str(map)]
	if vary.has("bay_m") and not number_in(vary["bay_m"], VARY_BAY_MIN, VARY_BAY_MAX):
		return "`%s.bay_m` must be a number from %s to %s, got %s" % [VARIATION, str(VARY_BAY_MIN),
			str(VARY_BAY_MAX), str(vary["bay_m"])]
	if vary.has("variants") and not whole_in(vary["variants"], 1, VARY_VARIANTS_MAX):
		return "`%s.variants` must be a whole number from 1 to %d, got %s" % [VARIATION, VARY_VARIANTS_MAX,
			str(vary["variants"])]
	if vary.has("turn") and not (vary["turn"] is String and VARY_TURNS.has(str(vary["turn"]))):
		return "`%s.turn` must be one of %s, got %s" % [VARIATION, ", ".join(VARY_TURNS), str(vary["turn"])]
	if vary.has("offset"):
		if not vary["offset"] is bool:
			return "`%s.offset` must be true or false, got %s" % [VARIATION, str(vary["offset"])]
		if DictRead.as_bool(vary["offset"]):
			if form == FORM_SCENERY:
				return "`%s.offset` is the layered form's (a scenery face shows a part of its page)" % VARIATION
			if DictRead.as_float(vary.get("variants", 1)) > 1.0:
				return "`%s.offset` takes one variant (an atlas cannot wrap)" % VARIATION
	# The height and the emissive mask are never varied: a turned or moved read of the other maps would leave
	# the parallax's plate tops, or the lit spots, where the picture no longer is.
	var moved: bool = DictRead.as_string(vary.get("turn", "none")) != "none" \
		or DictRead.as_bool(vary.get("offset", false))
	if files.has("height") and moved:
		return "`%s` with the `height` map takes no `turn` or `offset` (the height is not varied)" % VARIATION
	if files.has(EMISSIVE) and DictRead.as_array(maps).has("albedo") \
			and (moved or DictRead.as_float(vary.get("variants", 1)) > 1.0):
		return "`%s` cannot vary the albedo of an entry with an emissive mask (the mask is not varied)" % VARIATION
	if vary.has("origin_m"):
		var origin: Variant = vary["origin_m"]
		if not origin is Array or DictRead.as_array(origin).size() != 2 \
				or not number_in(DictRead.as_array(origin)[0], -VARY_ORIGIN_MAX, VARY_ORIGIN_MAX) \
				or not number_in(DictRead.as_array(origin)[1], -VARY_ORIGIN_MAX, VARY_ORIGIN_MAX):
			return "`%s.origin_m` must be two numbers [x, z], got %s" % [VARIATION, str(origin)]
	# Sprint 91: one variant, unturned and unmoved, draws every bay as the page already is, at the variation's cost.
	if DictRead.as_float(vary.get("variants", 1)) <= 1.0 and not moved:
		return "`%s` does nothing: give `variants` above 1, a `turn` or an `offset`" % VARIATION
	return ""


## Sprint 90: why `entry`'s parallax cannot be drawn, or "": the `height` map is the layered
## form's (the scenery and page forms refuse it as a map they do not take); a [constant PARALLAX]
## object needs it and holds [constant PARALLAX_KEYS] within their limits; and with it the grey
## maps come in their packs ([constant PARALLAX_UNPACKED] one by one are refused).
static func parallax_problem(entry: Dictionary) -> String:
	var files: Dictionary = page_files(entry)
	if entry.has(PARALLAX):
		if not entry[PARALLAX] is Dictionary:
			return "`%s` is not an object" % PARALLAX
		if not files.has("height"):
			return "`%s` needs the `height` page map" % PARALLAX
		var tune: Dictionary = DictRead.as_dict(entry[PARALLAX])
		for key: Variant in tune:
			if not PARALLAX_KEYS.has(str(key)):
				return "unknown `%s` key `%s` (it takes %s)" % [PARALLAX, str(key), ", ".join(PARALLAX_KEYS)]
		if tune.has("depth_m") and not (number_in(tune["depth_m"], 0.0, PARALLAX_DEPTH_MAX)
				and DictRead.as_float(tune["depth_m"]) > 0.0):
			return "`%s.depth_m` must be a number above 0 and up to %s, got %s" % [PARALLAX,
				str(PARALLAX_DEPTH_MAX), str(tune["depth_m"])]
		if tune.has("steps") and not whole_in(tune["steps"], 1, PARALLAX_STEPS_MAX):
			return "`%s.steps` must be a whole number from 1 to %d, got %s" % [PARALLAX, PARALLAX_STEPS_MAX,
				str(tune["steps"])]
		if tune.has("fade_m"):
			var fade: Variant = tune["fade_m"]
			if not fade is Array or DictRead.as_array(fade).size() != 2 \
					or not number_in(DictRead.as_array(fade)[0], 0.0, PARALLAX_FADE_MAX) \
					or not number_in(DictRead.as_array(fade)[1], 0.0, PARALLAX_FADE_MAX) \
					or not DictRead.as_float(DictRead.as_array(fade)[0]) < DictRead.as_float(DictRead.as_array(fade)[1]):
				return "`%s.fade_m` must be two numbers [from, to], 0 <= from < to <= %s, got %s" % [PARALLAX,
					str(PARALLAX_FADE_MAX), str(fade)]
	if files.has("height"):
		for map: String in PARALLAX_UNPACKED:
			if files.has(map):
				return "the parallax reads the packs `surface` and `grime`; name them, not `%s`" % map
	return ""


## Sprint 102: why `entry`'s [constant RELIEF] cannot be built, or "": an object of
## [constant RELIEF_KEYS], on a layered entry (the relief draws with the floor's own layered
## material), `plates` two whole numbers from 1 to [constant RELIEF_PLATES_MAX], `height_m` above 0
## and up to [constant RELIEF_HEIGHT_MAX], `bevel_m` above 0 and up to [constant RELIEF_BEVEL_MAX],
## `sheen_m` above 0 and up to [constant RELIEF_SHEEN_MAX], `sheen_rough` from 0.02 to 1, `seam_m` from 0
## to [constant RELIEF_BEVEL_MAX], `spread` from 0 to [constant RELIEF_SPREAD_MAX], the last three only
## with `sheen_m`.
static func relief_problem(entry: Dictionary) -> String:
	if not entry.has(RELIEF):
		return ""
	if not entry[RELIEF] is Dictionary:
		return "`%s` is not an object" % RELIEF
	if not is_layered(entry):
		return "`%s` is the layered form's (the relief draws with the floor's own material)" % RELIEF
	var spec: Dictionary = DictRead.as_dict(entry[RELIEF])
	for key: Variant in spec:
		if not RELIEF_KEYS.has(str(key)):
			return "unknown `%s` key `%s` (it takes %s)" % [RELIEF, str(key), ", ".join(RELIEF_KEYS)]
	var plates: Variant = spec.get("plates")
	if not plates is Array or DictRead.as_array(plates).size() != 2 \
			or not whole_in(DictRead.as_array(plates)[0], 1, RELIEF_PLATES_MAX) \
			or not whole_in(DictRead.as_array(plates)[1], 1, RELIEF_PLATES_MAX):
		return "`%s.plates` must be two whole numbers from 1 to %d, got %s" % [RELIEF, RELIEF_PLATES_MAX,
			str(plates)]
	if spec.has("height_m") and not (number_in(spec["height_m"], 0.0, RELIEF_HEIGHT_MAX)
			and DictRead.as_float(spec["height_m"]) > 0.0):
		return "`%s.height_m` must be a number above 0 and up to %s, got %s" % [RELIEF,
			str(RELIEF_HEIGHT_MAX), str(spec["height_m"])]
	if spec.has("bevel_m") and not (number_in(spec["bevel_m"], 0.0, RELIEF_BEVEL_MAX)
			and DictRead.as_float(spec["bevel_m"]) > 0.0):
		return "`%s.bevel_m` must be a number above 0 and up to %s, got %s" % [RELIEF,
			str(RELIEF_BEVEL_MAX), str(spec["bevel_m"])]
	if spec.has("sheen_m") and not (number_in(spec["sheen_m"], 0.0, RELIEF_SHEEN_MAX)
			and DictRead.as_float(spec["sheen_m"]) > 0.0):
		return "`%s.sheen_m` must be a number above 0 and up to %s, got %s" % [RELIEF,
			str(RELIEF_SHEEN_MAX), str(spec["sheen_m"])]
	for key: String in ["sheen_rough", "seam_m", "spread"]:
		if spec.has(key) and not spec.has("sheen_m"):
			return "`%s.%s` needs `sheen_m`" % [RELIEF, key]
	if spec.has("seam_m") and not number_in(spec["seam_m"], 0.0, RELIEF_BEVEL_MAX):
		return "`%s.seam_m` must be a number from 0 to %s, got %s" % [RELIEF, str(RELIEF_BEVEL_MAX),
			str(spec["seam_m"])]
	if spec.has("spread") and not number_in(spec["spread"], 0.0, RELIEF_SPREAD_MAX):
		return "`%s.spread` must be a number from 0 to %s, got %s" % [RELIEF, str(RELIEF_SPREAD_MAX),
			str(spec["spread"])]
	if spec.has("sheen_rough") and not number_in(spec["sheen_rough"], 0.02, 1.0):
		return "`%s.sheen_rough` must be a number from 0.02 to 1, got %s" % [RELIEF, str(spec["sheen_rough"])]
	return ""


## Sprint 90: the uniforms of `entry`'s [constant VARIATION] (passed [method variation_problem])
## for a draw whose map textures are `read`: the bay's size, variants, turn and offset
## (`xxi_vary`), its origin, the bits of the maps that vary and could be read, and half a texel of
## the smallest of them (the atlas' inset). Empty when the entry has none or none of its maps was read.
## `fixed` ([constant OFF_VARY] given): every bay draws the first variant, unturned and unmoved -- an
## atlas is still read as one (`xxi_vary.w` -1), and with one variant there is nothing to draw.
static func vary_uniforms(entry: Dictionary, read: Dictionary, scenery: bool, fixed: bool = false) -> Dictionary:
	if not entry.get(VARIATION) is Dictionary:
		return {}
	var vary: Dictionary = DictRead.as_dict(entry[VARIATION])
	var variants: float = DictRead.as_float(vary.get("variants", 1))
	if fixed and variants <= 1.0:
		return {}
	var table: Dictionary = VARY_SCENERY if scenery else VARY_LAYERED
	var bits: int = 0
	var smallest: int = 0
	for map: Variant in DictRead.as_array(vary.get("maps", [])):
		var tables: Dictionary = SCENERY_MAPS if scenery else PAGE_MAPS
		if not table.has(str(map)) or not tables.has(str(map)):
			continue
		var held: Variant = read.get(DictRead.as_array(tables[str(map)])[0])
		if not held is Texture2D:
			continue
		var texture: Texture2D = held
		bits |= DictRead.as_int(table[str(map)])
		var size: int = mini(texture.get_width(), texture.get_height())
		smallest = size if smallest == 0 else mini(smallest, size)
	if bits == 0:
		return {}
	var origin: Vector2 = VARY_ORIGIN
	if vary.get("origin_m") is Array:
		var given: Array = DictRead.as_array(vary["origin_m"])
		origin = Vector2(DictRead.as_float(given[0]), DictRead.as_float(given[1]))
	var turn: float = float(VARY_TURNS.find(DictRead.as_string(vary.get("turn", "none"))))
	var offset: float = 1.0 if DictRead.as_bool(vary.get("offset", false)) else 0.0
	if fixed:
		turn = 0.0
		offset = -1.0
	return {
		"xxi_vary": Vector4(DictRead.as_float(vary.get("bay_m", 2.0)), variants, turn, offset),
		"xxi_vary_origin": origin,
		"xxi_vary_maps": bits,
		"xxi_vary_texel": 0.5 / float(maxi(smallest, 1)),
	}


## Sprint 90: the parallax's tuning of `entry` (passed [method parallax_problem]): `xxi_parallax`,
## [constant PARALLAX_DEFAULT] where it names nothing.
static func parallax_uniforms(entry: Dictionary) -> Dictionary:
	var tune: Dictionary = DictRead.as_dict(entry.get(PARALLAX, {}))
	var out: Vector4 = PARALLAX_DEFAULT
	if tune.has("depth_m"):
		out.x = DictRead.as_float(tune["depth_m"])
	if tune.has("steps"):
		out.y = DictRead.as_float(tune["steps"])
	if tune.get("fade_m") is Array:
		var fade: Array = DictRead.as_array(tune["fade_m"])
		out.z = DictRead.as_float(fade[0])
		out.w = DictRead.as_float(fade[1])
	return {"xxi_parallax": out}


## `raw` read as the parameter `spec` ([uniform, neutral, kind, lowest, highest])
## asks: a float, a Vector2 or a Vector3; null when it is not a number or the
## right count of numbers inside the limits.
static func read_param(raw: Variant, spec: Array) -> Variant:
	var kind: String = DictRead.as_string(spec[2])
	var low: float = DictRead.as_float(spec[3])
	var high: float = DictRead.as_float(spec[4])
	var count: int = 1 if kind == "f" else (2 if kind == "v2" else 3)
	var given: Array = [raw]
	if kind != "f":
		if not raw is Array:
			return null
		given = DictRead.as_array(raw)
	if given.size() != count:
		return null
	var numbers: Array[float] = []
	for one: Variant in given:
		if not (one is float or one is int):
			return null
		var number: float = DictRead.as_float(one)
		if is_nan(number) or number < low or number > high:
			return null
		numbers.append(number)
	if kind == "f":
		return numbers[0]
	if kind == "v2":
		return Vector2(numbers[0], numbers[1])
	return Vector3(numbers[0], numbers[1], numbers[2])


## [method read_param]'s refusal as a sentence, or "".
static func param_problem(label: String, raw: Variant, spec: Array) -> String:
	if read_param(raw, spec) != null:
		return ""
	var kind: String = DictRead.as_string(spec[2])
	var shape: String = "a number"
	if kind == "v2":
		shape = "two numbers"
	elif kind == "v3":
		shape = "three numbers"
	return "%s must be %s from %s to %s, got %s" % [label, shape,
		str(spec[3]), str(spec[4]), str(raw)]


## The uniforms of `entry`'s grade (neutral where it names none) and, when the
## page has an emissive mask, of its emission. `entry` passed [method entry_problem].
## The scenery form's own grade keys ([constant SCENERY_ONLY_GRADE]) come only with
## `scenery`: the other forms' shaders do not declare them.
static func grade_uniforms(entry: Dictionary, with_emission: bool,
		scenery: bool = false) -> Dictionary:
	var out: Dictionary = {}
	var grade: Dictionary = DictRead.as_dict(entry.get(GRADE, {}))
	for name: String in GRADE_PARAMS:
		if SCENERY_ONLY_GRADE.has(name) and not scenery:
			continue
		var spec: Array = DictRead.as_array(GRADE_PARAMS[name])
		out[spec[0]] = spec[1]
		if grade.has(name):
			out[spec[0]] = read_param(grade[name], spec)
	if with_emission:
		for name: String in EMISSIVE_PARAMS:
			var spec: Array = DictRead.as_array(EMISSIVE_PARAMS[name])
			out[spec[0]] = spec[1]
			if entry.has(name):
				out[spec[0]] = read_param(entry[name], spec)
	return out


## The form `entry` asks for: its `form` key when it names one of [constant FORMS]
## (entry_problem refuses any other), else the layered material when it names a
## map besides the emissive mask, else the page form.
static func form_of(entry: Dictionary) -> String:
	var named: Variant = entry.get(FORM, "")
	if named is String and FORMS.has(str(named)):
		return str(named)
	var layers: Dictionary = DictRead.as_dict(entry.get(LAYERS, {}))
	for layer: String in ["page", "detail"]:
		var files: Dictionary = DictRead.as_dict(
			DictRead.as_dict(layers.get(layer, {})).get("files", {}))
		for map: Variant in files:
			if str(map) != EMISSIVE:
				return FORM_LAYERED
	return FORM_PAGE


## Whether `entry` is the layered material (see [method form_of]); otherwise it
## keeps the page's own picture (the page or the scenery form).
static func is_layered(entry: Dictionary) -> bool:
	return form_of(entry) == FORM_LAYERED


## The shader defines a draw of an entry needs: XXI_HAS_<LAYER>_<MAP> for each
## map in `uniforms` (so no other map has a sampler), XXI_GRADE for the page's own
## picture (the layered template defines it itself) and XXI_SCENERY for the
## scenery form (drawn by the layered template).
static func defines_for(uniforms: Dictionary, layered: bool,
		scenery: bool = false) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if scenery:
		out.append("XXI_SCENERY")
	elif not layered:
		out.append("XXI_GRADE")
	for layer: String in ["page", "detail"]:
		var table: Dictionary = (PAGE_MAPS if layer == "page" else DETAIL_MAPS).duplicate()
		if layer == "page":
			table.merge(SCENERY_MAPS)
		for map: String in table:
			if uniforms.has(DictRead.as_array(table[map])[0]):
				out.append("XXI_HAS_%s_%s" % [layer.to_upper(), map.to_upper()])
	# Sprint 90: the scenery form's own picture and the per-bay variation (the parallax is
	# XXI_HAS_PAGE_HEIGHT, above).
	if uniforms.has("xxi_scenery_albedo"):
		out.append("XXI_SCENERY_ALBEDO")
	if uniforms.has("xxi_vary"):
		out.append("XXI_VARY")
	return out


## `base` with `defines` laid in front of its source: one shader per distinct
## pair, shared by every page whose entry names the same maps.
func variant_shader(base: Shader, defines: PackedStringArray) -> Shader:
	var key: String = "%d|%s" % [base.get_instance_id(), ",".join(defines)]
	if _variants.has(key):
		var held: Shader = _variants[key]
		return held
	var head: String = ""
	for define: String in defines:
		head += "#define %s\n" % define
	if defines.has("XXI_HAS_PAGE_EMISSIVE"):
		# The one sampler the shared include declares through a macro, so that
		# scene.gdshaderinc itself keeps its single page sampler.
		head += "#define XXI_EMISSIVE_SAMPLER uniform sampler2D xxi_page_emissive : " \
			+ "filter_linear_mipmap_anisotropic, repeat_disable;\n"
	var made: Shader = Shader.new()
	made.code = head + base.code
	_variants[key] = made
	return made


## The hd manifest's key for page `id` of `world_set`.
static func page_key(world_set: String, textures: Dictionary, id: int) -> String:
	return "textures/%s/%s.png" % [world_set, MeshBuilder.page_name(textures, id)]


## A one-texel stand-in of `colour`.
static func neutral_texture(colour: Color) -> ImageTexture:
	var image: Image = Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	image.fill(colour)
	return ImageTexture.create_from_image(image)


## `image`'s mean colour: halved with a box filter down to one texel.
static func mean_colour(image: Image) -> Color:
	var small: Image = image.duplicate()
	small.clear_mipmaps()
	if small.get_format() != Image.FORMAT_RGBA8:
		small.convert(Image.FORMAT_RGBA8)
	while small.get_width() > 1 or small.get_height() > 1:
		small.resize(maxi(small.get_width() / 2, 1), maxi(small.get_height() / 2, 1),
			Image.INTERPOLATE_BILINEAR)
	return small.get_pixel(0, 0)


## Same precedence as XxiScenery.picture_file. Resolve before hashing as well as before reading.
static func _map_path(base: String, relative: String) -> String:
	var path: String = (relative if relative.is_absolute_path() else base.path_join(relative)).simplify_path()
	if FileAccess.file_exists(path):
		return path
	if not ["png", "jpg", "jpeg", "webp"].has(path.get_extension().to_lower()):
		return ""
	var dds: String = path.get_basename() + ".dds"
	return dds if FileAccess.file_exists(dds) else ""


## A prebuilt map already holds the compressed mip chain. Grey source maps stay one channel.
static func load_map(base: String, relative: String) -> Image:
	return _read_map(_map_path(base, relative))


static func _read_map(path: String, report: bool = true) -> Image:
	if path.is_empty():
		return null
	if path.get_extension().to_lower() == "dds":
		var prebuilt: Image = Image.new()
		if prebuilt.load_dds_from_buffer(FileAccess.get_file_as_bytes(path)) != OK or prebuilt.is_empty() \
				or not prebuilt.is_compressed() or not prebuilt.has_mipmaps():
			if report:
				push_warning("xxi: --xxi-mat: %s is not a readable block-compressed DDS with mipmaps" % path)
			return null
		return prebuilt
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	if not [Image.FORMAT_L8, Image.FORMAT_RGB8, Image.FORMAT_RGBA8].has(image.get_format()):
		image.convert(Image.FORMAT_RGBA8)
	var _made: Error = image.generate_mipmaps()
	return image


## Audit phase 3b: the uniforms whose maps may be block-compressed (S3TC) and with which source encoding, chosen by the picture
## difference measured on the reference frames (qa/audit_recovery/proof_world/NOTES_WORLD.md); every other map (grey and
## packed masks, height, depth, lightmaps, anything a shader samples for a value rather than a colour) stays as it was read.
const COMPRESS_SRGB: Array[String] = ["xxi_page_albedo", "xxi_scenery_albedo"]
const COMPRESS_GENERIC: Array[String] = ["xxi_page_normal", "xxi_detail_normal", "xxi_page_masks"]


## The `Image.CompressSource` that `uniform`'s map is compressed with under `share`, or -1 to leave it as read.
static func compress_for(uniform: String, share: MapShare) -> int:
	if share == null or not share.compress:
		return -1
	if COMPRESS_SRGB.has(uniform):
		return Image.COMPRESS_SOURCE_SRGB
	if COMPRESS_GENERIC.has(uniform):
		return Image.COMPRESS_SOURCE_GENERIC
	return -1


## Run the same selectors twice so switches, forms and missing maps stay in sync.
## The first pass records cache misses only. The second binds in the original order.
static func _page_uniforms(entry: Dictionary, base: String, missing: Array[String],
		off: PackedStringArray, share: MapShare) -> Dictionary:
	share.planning = true
	var ignored: Array[String] = []
	var _plan: Dictionary = uniforms_for(entry, base, ignored, off, share)
	share.planning = false
	var jobs: Array[MapJob] = []
	for key: String in share.pending:
		jobs.append(share.pending[key])
	var started: int = Time.get_ticks_usec()
	var prepare: Callable = func(i: int) -> void:
		var job: MapJob = jobs[i]
		var image: Image = _read_map(job.path, false)
		if image == null:
			return
		if job.normal:
			var decoded: Image = image
			if image.is_compressed():
				decoded = image.duplicate()
				if decoded.decompress() != OK:
					return
			job.mean = mean_colour(decoded)
		job.image = image
	if jobs.size() > 1:
		var group: int = WorkerThreadPool.add_group_task(prepare, jobs.size(), mini(3, jobs.size()), true)
		WorkerThreadPool.wait_for_group_task_completion(group)
	share.usec += Time.get_ticks_usec() - started
	var result: Dictionary = uniforms_for(entry, base, missing, off, share)
	share.pending.clear()
	share.keys.clear()
	return result


## The texture of the map file `relative` under `base`, from `share` when a file of the same content was read before with the
## same treatment, else read by [method _read_map] and made: `compress` is an `Image.CompressSource` or -1, `want_mean` takes the
## decoded picture's mean colour first (a normal map's tilt). Null when the file is missing or unreadable. The picture is
## compressed whatever its format when `compress` asks (the caller chooses the maps; [method compress_for]). Without a `share`
## nothing is kept.
static func map_texture(base: String, relative: String, compress: int, want_mean: bool, share: MapShare) -> MapEntry:
	var path: String = _map_path(base, relative)
	if path.is_empty():
		return null
	var key: String = ""
	var job: MapJob = null
	if share != null:
		var suffix: String = "|%d|%d" % [compress, 1 if want_mean else 0]
		var request: String = path + suffix
		if share.keys.has(request):
			key = share.keys[request]
		else:
			var hashed: int = Time.get_ticks_usec()
			var digest: String = FileAccess.get_sha256(path)
			share.hash_usec += Time.get_ticks_usec() - hashed
			if digest.is_empty() and share.planning:
				return null
			key = digest + suffix
			if share.planning:
				share.keys[request] = key
		if share.planning:
			if not share.by_key.has(key) and not share.pending.has(key):
				job = MapJob.new()
				job.path = path
				job.normal = want_mean and compress >= 0
				share.pending[key] = job
			return null
		if share.by_key.has(key):
			share.hits += 1
			return share.by_key[key]
		job = share.pending.get(key, null)
	var started: int = Time.get_ticks_usec()
	# On a failed preparation retry through the serial path with its diagnostics.
	var image: Image = job.image if job != null and job.image != null else _read_map(path)
	if image == null:
		return null
	var made: MapEntry = MapEntry.new()
	if image.is_compressed() and compress < 0:
		if image.decompress() != OK:
			push_warning("xxi: --xxi-mat: cannot decompress %s for an uncompressed use" % path)
			return null
		var _mips: Error = image.generate_mipmaps()
		push_warning("xxi: --xxi-mat: %s requested uncompressed, decompressed" % path)
	made.format = image.get_format()
	if job != null and job.image != null and job.normal:
		made.mean = job.mean
	elif want_mean:
		# Measure the tilt on a decoded copy. Upload the original DDS bytes and mips.
		var decoded: Image = image
		if image.is_compressed():
			decoded = image.duplicate()
			if decoded.decompress() != OK:
				push_warning("xxi: --xxi-mat: cannot decompress %s for the normal bias" % path)
				return null
		made.mean = mean_colour(decoded)
	if image.is_compressed():
		made.compressed = true
	elif compress >= 0:
		var source: Image.CompressSource = compress as Image.CompressSource
		var failed: Error = image.compress(Image.COMPRESS_S3TC, source)
		made.compressed = failed == OK
		if failed != OK:
			push_warning("xxi: --xxi-mat: %s: the map could not be block-compressed (error %d, format %d); kept as read" % [
				relative, failed, image.get_format()])
	made.texture = ImageTexture.create_from_image(image)
	if share != null:
		share.loads += 1
		share.usec += Time.get_ticks_usec() - started
		if made.compressed:
			share.compressed += 1
		share.by_key[key] = made
	return made


## What the set's [MapShare] did so far, for the memory log: files decoded, reads shared, textures compressed, milliseconds.
func map_stats() -> Dictionary:
	return {"loads": _share.loads, "hits": _share.hits, "compressed": _share.compressed, "ms": _share.usec / 1000,
		"hash_ms": _share.hash_usec / 1000}


## Why `image`, read for the page map `map`, cannot serve as that map, or "": a
## pack ([constant PACKS]) needs a channel per map it carries -- RGBA for four, RGB
## or RGBA for `grime` -- and a grey picture would hand every channel the same
## value. [method load_map] leaves L8, RGB8 and RGBA8 as they are.
static func pack_problem(map: String, image: Image) -> String:
	return pack_format_problem(map, image.get_format())


## [method pack_problem] for a picture already turned into a texture: its decoded `format`.
static func pack_format_problem(map: String, format: Image.Format) -> String:
	if not PACKS.has(map):
		return ""
	var four: bool = DictRead.as_array(PACKS[map]).size() > 3
	if format == Image.FORMAT_RGBA8:
		return ""
	if format == Image.FORMAT_RGB8 and not four:
		return ""
	return "a packed `%s` must be %s" % [map, "RGBA" if four else "RGB or RGBA"]


## Whether `uniforms` (from [method uniforms_for]) are the layered material's:
## the entry named a layer map and at least one could be read.
static func form_layered(uniforms: Dictionary) -> bool:
	return uniforms.has("xxi_detail_period")


## Whether `uniforms` are the scenery form's: the entry asked for it and its normal
## or its masks could be read (the page form reads neither).
static func form_scenery(uniforms: Dictionary) -> bool:
	return not form_layered(uniforms) and (uniforms.has("xxi_page_normal")
		or uniforms.has("xxi_page_masks") or uniforms.has("xxi_scenery_albedo"))


## The scenery form's uniforms of `entry` (sprint 21): its [constant SCENERY_MAPS]
## that could be read, the normal map's tilt, the grade with the scenery keys and
## the emission. With neither the normal nor the masks read it is the page form's.
## Sprint 90: nor the albedo; `off` (the `--xxi-off=` parts) leaves the albedo
## ([constant OFF_ALBEDO]) and the variation ([constant OFF_VARY]) unread.
static func scenery_uniforms(entry: Dictionary, base: String,
		missing: Array[String], off: PackedStringArray = PackedStringArray(), share: MapShare = null) -> Dictionary:
	var out: Dictionary = {}
	var given: Dictionary = DictRead.as_dict(DictRead.as_dict(DictRead.as_dict(
		entry.get(LAYERS, {})).get("page", {})).get("files", {}))
	for map: String in SCENERY_MAPS:
		if not given.has(map) or (map == "albedo" and off.has(OFF_ALBEDO)):
			continue
		var uniform: String = DictRead.as_array(SCENERY_MAPS[map])[0]
		var held: MapEntry = map_texture(base, DictRead.as_string(given[map]), compress_for(uniform, share), map == "normal", share)
		if held == null:
			missing.append(DictRead.as_string(given[map]))
			continue
		out[uniform] = held.texture
		if map == "normal":
			out["xxi_page_normal_bias"] = Vector2(held.mean.r - 0.5, held.mean.g - 0.5)
	var scenery: bool = out.has("xxi_page_normal") or out.has("xxi_page_masks") \
		or out.has("xxi_scenery_albedo")
	if scenery:
		out.merge(vary_uniforms(entry, out, true, off.has(OFF_VARY)))
	out.merge(grade_uniforms(entry, out.has("xxi_page_emissive"), scenery))
	return out


## Every uniform an entry's draw reads: the textures of the maps it names and
## that could be read (no stand-in for the rest: the shader has no sampler for
## them), the scalars derived from them, the grade and, with an emissive mask,
## its colour, gain and hue. The page's own picture form (no layer map besides
## the mask, or none that could be read) gets no detail or tiling uniforms;
## [method form_layered] tells which. `missing` collects the maps an entry names
## that could not be read. Sprint 90: `off` (the `--xxi-off=` parts) leaves the
## enablers' data unread ([constant OFF_VARY], [constant OFF_PARALLAX],
## [constant OFF_ALBEDO]): the entry then draws as one without it.
static func uniforms_for(entry: Dictionary, base: String,
		missing: Array[String] = [], off: PackedStringArray = PackedStringArray(), share: MapShare = null) -> Dictionary:
	if form_of(entry) == FORM_SCENERY:
		return scenery_uniforms(entry, base, missing, off, share)
	var out: Dictionary = {}
	var layers: Dictionary = DictRead.as_dict(entry.get(LAYERS, {}))
	var layered: bool = is_layered(entry)
	var layer_map_read: bool = false
	for layer: String in ["page", "detail"]:
		var table: Dictionary = PAGE_MAPS if layer == "page" else DETAIL_MAPS
		var given: Dictionary = DictRead.as_dict(
			DictRead.as_dict(layers.get(layer, {})).get("files", {}))
		if layered:
			out["xxi_%s_normal_bias" % layer] = Vector2.ZERO
		for map: String in table:
			if not given.has(map) or (map != EMISSIVE and not layered):
				continue
			if map == "height" and off.has(OFF_PARALLAX):
				continue
			var uniform: String = DictRead.as_array(table[map])[0]
			var held: MapEntry = map_texture(base, DictRead.as_string(given[map]), compress_for(uniform, share), map == "normal", share)
			if held == null:
				missing.append(DictRead.as_string(given[map]))
				continue
			var wrong: String = pack_format_problem(map, held.format)
			if not wrong.is_empty():
				missing.append("%s (%s)" % [DictRead.as_string(given[map]), wrong])
				continue
			out[uniform] = held.texture
			if map != EMISSIVE:
				layer_map_read = true
			if map == "normal":
				# A normal map should average flat; whatever it does not is a
				# tilt of the whole floor, taken back out in the shader.
				out["xxi_%s_normal_bias" % layer] = Vector2(held.mean.r - 0.5, held.mean.g - 0.5)
	if layered and layer_map_read:
		var detail: Dictionary = DictRead.as_dict(layers.get("detail", {}))
		out["xxi_detail_period"] = DictRead.as_float(detail.get("period_m", 4.0))
		# Sprint 90: the parallax's tuning with its height map, the variation of the maps read.
		if out.has("xxi_page_height"):
			out.merge(parallax_uniforms(entry))
		out.merge(vary_uniforms(entry, out, false, off.has(OFF_VARY)))
	else:
		# Nothing of the layered material could be read (or the entry names none):
		# the page keeps its own picture, so no tiling or bias uniforms.
		out.erase("xxi_page_normal_bias")
		out.erase("xxi_detail_normal_bias")
	out.merge(grade_uniforms(entry, out.has("xxi_page_emissive")))
	return out


## The keys of `entry` that its draw (`uniforms`, from [method uniforms_for])
## ignores, named: in the page form every grade key but [constant PAGE_FORM_GRADE],
## and the `emissive_*` keys when no emissive mask was read.
static func ignored_keys(entry: Dictionary, uniforms: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var acting: Array[String] = PAGE_FORM_GRADE
	if form_scenery(uniforms):
		acting = SCENERY_FORM_GRADE
	elif form_layered(uniforms):
		acting = []
		for name: String in GRADE_PARAMS:
			if not SCENERY_ONLY_GRADE.has(name):
				acting.append(name)
	for key: Variant in DictRead.as_dict(entry.get(GRADE, {})):
		if not acting.has(str(key)):
			out.append("grade.%s" % str(key))
	if not uniforms.has("xxi_page_emissive"):
		for name: String in EMISSIVE_PARAMS:
			if entry.has(name):
				out.append(name)
	return out


## The material set at `path` bound to the faces under `scenery` whose page
## the index names (pages of `world_set`, drawn with `textures`); null with
## no path. A missing or unreadable index binds nothing and says why once.
## Sprint 90: `off` is the look's `--xxi-off=` parts, which the enablers read
## (here and in [method dress_model]).
static func create(path: String, scenery: Node, textures: Dictionary,
		world_set: String, off: PackedStringArray = PackedStringArray()) -> XxiMaterials:
	if path.is_empty():
		return null
	var made: XxiMaterials = XxiMaterials.new()
	made._off = off.duplicate()
	made.index = read_index(path)
	if not DictRead.as_bool(made.index["ok"]):
		push_warning("xxi: " + DictRead.as_string(made.index["reason"]))
		return made
	var entries: Dictionary = DictRead.as_dict(made.index["entries"])
	var ids: Dictionary = {}
	for kind: String in [MeshBuilder.PLAIN, MeshBuilder.KEYED]:
		var bank: Dictionary = DictRead.as_dict(textures.get(kind, {}))
		for id: Variant in bank:
			ids[bank[id]] = DictRead.as_int(id)
	made._ids = ids
	made._textures = textures
	made._world_set = world_set
	var loaded: Dictionary = {}
	var corner: Dictionary = {}
	var seen: Dictionary = {}
	var refused: Dictionary = {}
	var found: Array[Array] = []
	var stack: Array[Node] = [scenery]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		for surface: int in range(instance.mesh.get_surface_count()):
			var material: ShaderMaterial = instance.get_active_material(surface) as ShaderMaterial
			if material == null or MeshBuilder.variant_of(material) != MeshBuilder.VARIANT_OPAQUE:
				continue
			var page: Variant = material.get_shader_parameter(&"page")
			if page == null or not ids.has(page):
				continue
			var key: String = page_key(world_set, textures, DictRead.as_int(ids[page]))
			if not entries.has(key) or not entries[key] is Dictionary:
				continue
			var problem: String = entry_problem(DictRead.as_dict(entries[key]))
			if not problem.is_empty():
				if not refused.has(key):
					refused[key] = true
					push_warning("xxi: %s: %s; the page is left unmaterialed" % [key, problem])
				continue
			# The detail layer's origin: the lowest corner of the bounding box of the
			# whole mesh that carries the page (not of the page's faces alone), so its
			# plate seams fall on the grid when the mesh is the page's quads.
			var box: AABB = XxiLighting.placement(instance) * instance.mesh.get_aabb()
			var low: Vector2 = Vector2(box.position.x, box.position.z)
			var held: Vector2 = corner.get(key, low)
			corner[key] = held.min(low)
			if seen.has(material.get_instance_id()):
				continue
			seen[material.get_instance_id()] = true
			if not loaded.has(key):
				var missing: Array[String] = []
				loaded[key] = _page_uniforms(DictRead.as_dict(entries[key]),
					DictRead.as_string(made.index["base"]), missing, made._off, made._share)
				for file: String in missing:
					push_warning("xxi: %s names %s, which cannot be read" % [key, file])
				var entry_here: Dictionary = DictRead.as_dict(entries[key])
				var held_uniforms: Dictionary = DictRead.as_dict(loaded[key])
				if is_layered(entry_here) and not form_layered(held_uniforms):
					push_warning("xxi: %s: no layer map could be read; the page keeps its own picture" % key)
				if form_of(entry_here) == FORM_SCENERY and not form_scenery(held_uniforms):
					var files_here: Dictionary = DictRead.as_dict(DictRead.as_dict(DictRead.as_dict(
						entry_here.get(LAYERS, {})).get("page", {})).get("files", {}))
					if files_here.has("normal") or files_here.has("masks") or files_here.has("albedo"):
						push_warning("xxi: %s: none of the normal, the masks and the albedo could be read (or the albedo is left out); the page form draws it" % key)
					else:
						push_warning("xxi: %s: the scenery form names none of `normal`, `masks` and `albedo`; the page form draws it" % key)
				var ignored: PackedStringArray = ignored_keys(entry_here, held_uniforms)
				if not ignored.is_empty():
					push_warning("xxi: %s: ignored here: %s" % [key, ", ".join(ignored)])
			found.append([material, key])
	var reflections: Dictionary = {}
	var template: Shader = load(SHADER) as Shader
	var template_refused: bool = false
	for pair: Array in found:
		var material: ShaderMaterial = pair[0]
		var key: String = pair[1]
		var uniforms: Dictionary = DictRead.as_dict(loaded[key]).duplicate()
		var layered: bool = form_layered(uniforms)
		# The scenery form is drawn by the layered template, with XXI_SCENERY.
		var scenic: bool = form_scenery(uniforms)
		if (layered or scenic) and (template == null or template.code.is_empty()):
			if not template_refused:
				template_refused = true
				push_warning("xxi: the layered material shader %s cannot be loaded; the layered and scenery pages keep their own shaders" % SHADER)
			continue
		if not (layered or scenic) and (material.shader == null or material.shader.code.is_empty()):
			push_warning("xxi: %s: the page's own shader has no source; left unmaterialed" % key)
			continue
		var next: ShaderMaterial = null
		if layered:
			uniforms["xxi_detail_origin"] = corner[key]
			# The reflection pass reads the water mask: no mask, no pass.
			if uniforms.has("xxi_page_wet") or uniforms.has("xxi_page_water"):
				if not reflections.has(key):
					var pass_shader: Shader = load(WET_SHADER) as Shader
					if uniforms.has("xxi_page_water"):
						pass_shader = made.variant_shader(pass_shader,
							PackedStringArray(["XXI_PACKED_WATER"]))
					reflections[key] = reflection_for(uniforms, pass_shader)
				next = reflections[key]
		var base: Shader = template if layered or scenic else material.shader
		var shader: Shader = made.variant_shader(base, defines_for(uniforms, layered, scenic))
		made._bound.append([material, material.shader, uniforms, next,
			material.next_pass, shader])
		# Sprint 102: the page's plate grid for the relief ([XxiRelief], `--xxi-relief` only).
		var spec_entry: Dictionary = DictRead.as_dict(entries[key])
		if layered and spec_entry.has(RELIEF):
			made._reliefs[material.get_instance_id()] = [made._bound.size() - 1,
				DictRead.as_dict(spec_entry[RELIEF])]
	return made


## Sprint 102: the relief's grid for a bound face material `face` (a scene face's own
## ShaderMaterial): `{"plates": Vector2i, "height_m", "bevel_m", "sheen": Vector4 (band width metres,
## band roughness, seam width metres, spread; zero band: none)}`, or an empty dictionary when its
## page's entry names no [constant RELIEF] (or is not bound here).
func relief_spec(face: Material) -> Dictionary:
	if face == null or not _reliefs.has(face.get_instance_id()):
		return {}
	var spec: Dictionary = DictRead.as_dict(DictRead.as_array(_reliefs[face.get_instance_id()])[1])
	var plates: Array = DictRead.as_array(spec["plates"])
	return {"plates": Vector2i(DictRead.as_int(plates[0]), DictRead.as_int(plates[1])),
		"height_m": DictRead.as_float(spec.get("height_m", RELIEF_DEFAULT.x)),
		"bevel_m": DictRead.as_float(spec.get("bevel_m", RELIEF_DEFAULT.y)),
		"sheen": Vector4(DictRead.as_float(spec.get("sheen_m", 0.0)),
			DictRead.as_float(spec.get("sheen_rough", RELIEF_SHEEN_ROUGH)),
			DictRead.as_float(spec.get("seam_m", 0.0)), DictRead.as_float(spec.get("spread", 0.0)))}


## Sprint 102: the material a relief piece of `face` draws with: the face's own layered draw
## (its uniforms, its page, its wet pass) with XXI_RELIEF defined, so the piece takes the bay of
## its floor face's centre (CUSTOM1) rather than of its own tilted plane, and XXI_RELIEF_SHEEN when
## the grid has a sheen (the polished band along the plate edges, CUSTOM2). One per face, built once;
## null when `face` has no relief ([method relief_spec]). Its shader is the active draw's, so it is
## meant for nodes shown only while the look is (under [XxiLighting]).
func relief_material(face: Material) -> ShaderMaterial:
	if face == null or not _reliefs.has(face.get_instance_id()):
		return null
	if _relief_materials.has(face.get_instance_id()):
		var held: ShaderMaterial = _relief_materials[face.get_instance_id()]
		return held
	var bound: Array = _bound[DictRead.as_int(DictRead.as_array(_reliefs[face.get_instance_id()])[0])]
	var source: ShaderMaterial = bound[0]
	var made: ShaderMaterial = source.duplicate() as ShaderMaterial
	var active: Shader = bound[5]
	var sheen: Vector4 = relief_spec(face)["sheen"]
	var defines: PackedStringArray = PackedStringArray(["XXI_RELIEF"])
	if sheen.x > 0.0:
		defines.append("XXI_RELIEF_SHEEN")
	made.shader = variant_shader(active, defines)
	var uniforms: Dictionary = bound[2]
	for name: String in uniforms:
		made.set_shader_parameter(StringName(name), uniforms[name])
	if sheen.x > 0.0:
		made.set_shader_parameter(&"xxi_relief_sheen", sheen)
	var pass_material: Material = bound[3]
	made.next_pass = pass_material
	_relief_materials[face.get_instance_id()] = made
	return made


## The wet floor's reflection pass ([constant WET_SHADER]) for a page whose
## material reads `uniforms`: the same masks, grain and tiling. `shader` is the
## pass's shader (default [constant WET_SHADER]); a page with the `water` pack
## gets its XXI_PACKED_WATER variant, which reads the wet mask and the damp from
## the pack, bound as `xxi_page_wet`.
static func reflection_for(uniforms: Dictionary, shader: Shader = null) -> ShaderMaterial:
	var pass_material: ShaderMaterial = ShaderMaterial.new()
	pass_material.shader = shader if shader != null else load(WET_SHADER) as Shader
	var packed: bool = uniforms.has("xxi_page_water")
	for name: String in WET_UNIFORMS:
		if packed and name == "xxi_page_damp":
			continue
		var texture: Variant = uniforms.get(name)
		if packed and name == "xxi_page_wet":
			texture = uniforms.get("xxi_page_water")
		if texture == null:
			# The pass's own sampler, not the face's: a neutral stand-in for a mask
			# the entry does not have (damp, the grain's normal).
			texture = neutral_texture(Color(0.5, 0.5, 1.0) if name == "xxi_detail_normal"
				else Color(0, 0, 0))
		pass_material.set_shader_parameter(StringName(name), texture)
	return pass_material


## How many scene materials draw with a material set.
func bound_count() -> int:
	return _bound.size()


## Draw the bound faces with their material set, or with their own shader.
func set_active(active: bool) -> void:
	if active == _active:
		return
	_active = active
	for bound: Array in _bound:
		var material: ShaderMaterial = bound[0]
		if not active:
			material.shader = bound[1]
			material.next_pass = bound[4]
			continue
		material.shader = bound[5]
		material.next_pass = bound[3]
		var uniforms: Dictionary = bound[2]
		for name: String in uniforms:
			material.set_shader_parameter(StringName(name), uniforms[name])
	# Sprint 71: the unit types' models dressed so far, the same way (no reflection pass).
	_prune_models()
	for dressed: Array in _models:
		var ref: WeakRef = dressed[0]
		var face: ShaderMaterial = ref.get_ref()
		if active:
			var variant: Shader = dressed[2]
			var uniforms_of: Dictionary = dressed[3]
			_draw_model_face(face, variant, uniforms_of)
		else:
			var own: Shader = dressed[1]
			face.shader = own
	# Sprint 95: the replaced models show while active, the 1997 ones otherwise.
	_prune_prop_pairs()
	for pair: Array in _prop_pairs:
		_show_prop_pair(pair, active)


## Sprint 71: bind the set's page entries to `instance`, a unit type's own model
## ([UnitsView], a type with no Charisma body), as it is built: each opaque face
## whose page has an entry draws in that entry's page or scenery form while the
## look is active, and with its own shader otherwise ([method set_active]).
## Returns how many faces took an entry. A layered entry, or one that is refused
## as the scenery's would be, leaves its faces as they are, with a warning once
## per page. Presentation only: no transform, mesh or node changes.
func dress_model(instance: MeshInstance3D) -> int:
	if instance == null or instance.mesh == null or not DictRead.as_bool(index.get("ok", false)):
		return 0
	var entries: Dictionary = DictRead.as_dict(index.get("entries", {}))
	var count: int = 0
	_prune_models()
	for surface: int in range(instance.mesh.get_surface_count()):
		var material: ShaderMaterial = instance.get_active_material(surface) as ShaderMaterial
		if material == null or material.shader == null \
				or MeshBuilder.variant_of(material) != MeshBuilder.VARIANT_OPAQUE:
			continue
		var page: Variant = material.get_shader_parameter(&"page")
		if page == null or not _ids.has(page):
			continue
		var key: String = page_key(_world_set, _textures, DictRead.as_int(_ids[page]))
		if not entries.has(key) or not entries[key] is Dictionary:
			continue
		var draw: Array = _model_draw(key, DictRead.as_dict(entries[key]), material.shader)
		if draw.is_empty():
			continue
		var variant: Shader = draw[0]
		var uniforms: Dictionary = draw[1]
		_models.append([weakref(material), material.shader, variant, uniforms])
		if _active:
			_draw_model_face(material, variant, uniforms)
		count += 1
	return count


## How many unit-model faces [method dress_model] holds (the freed ones dropped).
func model_face_count() -> int:
	_prune_models()
	return _models.size()


## The draw of page `key`'s `entry` on a unit model's face whose own shader is
## `own`: [variant, uniforms], made once per page; [] when the entry cannot draw
## there (warned once).
func _model_draw(key: String, entry: Dictionary, own: Shader) -> Array:
	if _model_draws.has(key):
		var held: Array = _model_draws[key]
		return held
	var made: Array = []
	var problem: String = entry_problem(entry)
	if problem.is_empty() and is_layered(entry):
		problem = "a unit's model takes the page or the scenery form, not the layered one"
	if not problem.is_empty():
		push_warning("xxi: %s on a unit's model: %s; left as it is" % [key, problem])
	else:
		var missing: Array[String] = []
		var uniforms: Dictionary = uniforms_for(entry, DictRead.as_string(index.get("base", "")), missing, _off, _share)
		for file: String in missing:
			push_warning("xxi: %s names %s, which cannot be read" % [key, file])
		var scenic: bool = form_scenery(uniforms)
		var base: Shader = (load(SHADER) as Shader) if scenic else own
		if base == null or base.code.is_empty():
			push_warning("xxi: %s on a unit's model: no shader source to draw it with; left as it is" % key)
		else:
			made = [variant_shader(base, defines_for(uniforms, false, scenic)), uniforms]
	_model_draws[key] = made
	return made


static func _draw_model_face(face: ShaderMaterial, shader: Shader, uniforms: Dictionary) -> void:
	face.shader = shader
	for name: String in uniforms:
		face.set_shader_parameter(StringName(name), uniforms[name])


func _prune_models() -> void:
	var kept: Array[Array] = []
	for dressed: Array in _models:
		var ref: WeakRef = dressed[0]
		if ref.get_ref() != null:
			kept.append(dressed)
	_models = kept


## Sprint 22: why `entry`, an add-on material of the round's [constant PROPS]
## object, cannot be used, or "": a scenery-form entry (`form`, if given, says
## so) whose page layer names `albedo` and may name `normal` and `masks` (paths),
## whose `period_m` is a number from [constant PROP_PERIOD_MIN] to
## [constant PROP_PERIOD_MAX] and whose
## `grade` takes only the scenery form's keys and (sprint 23) the add-on's own
## [constant PROP_GRADE_PARAMS], within their limits. Any other key
## is refused by name.
static func prop_problem(entry: Variant) -> String:
	if not entry is Dictionary:
		return "is not an object"
	var item: Dictionary = DictRead.as_dict(entry)
	for key: Variant in item:
		if not PROP_KEYS.has(str(key)):
			return "unknown key `%s` (an add-on material takes %s)" % [str(key), ", ".join(PROP_KEYS)]
	if item.has(FORM) and not (item[FORM] is String and str(item[FORM]) == FORM_SCENERY):
		return "`%s` must be \"%s\", got %s" % [FORM, FORM_SCENERY, str(item[FORM])]
	var period: Variant = item.get("period_m", 1.0)
	if not (period is float or period is int) or not DictRead.as_float(period) >= PROP_PERIOD_MIN \
			or DictRead.as_float(period) > PROP_PERIOD_MAX:
		return "`period_m` must be a number from %s to %s, got %s" % [str(PROP_PERIOD_MIN),
			str(PROP_PERIOD_MAX), str(period)]
	var layers: Variant = item.get(LAYERS, {})
	if not layers is Dictionary:
		return "`%s` is not an object" % LAYERS
	for layer: Variant in DictRead.as_dict(layers):
		if str(layer) != "page":
			return "an add-on material has only the `page` layer, got `%s`" % str(layer)
	var page: Variant = DictRead.as_dict(layers).get("page", {})
	if not page is Dictionary:
		return "`page` is not an object"
	var files: Variant = DictRead.as_dict(page).get("files", {})
	if not files is Dictionary:
		return "`page.files` is not an object"
	for map: Variant in DictRead.as_dict(files):
		if not PROP_MAPS.has(str(map)):
			return "unknown map `%s` (an add-on material takes %s)" % [str(map),
				", ".join(PackedStringArray(PROP_MAPS.keys()))]
		if not DictRead.as_dict(files)[map] is String:
			return "map `%s` is not a path" % str(map)
	if not DictRead.as_dict(files).has("albedo"):
		return "an add-on material needs its `albedo` picture"
	var grade: Variant = item.get(GRADE, {})
	if not grade is Dictionary:
		return "`%s` is not an object" % GRADE
	for key: Variant in DictRead.as_dict(grade):
		var name: String = str(key)
		if not SCENERY_FORM_GRADE.has(name) and not PROP_GRADE_PARAMS.has(name):
			return "grade `%s` does not act on an add-on (it takes %s, %s)" % [name,
				", ".join(SCENERY_FORM_GRADE), ", ".join(PackedStringArray(PROP_GRADE_PARAMS.keys()))]
		var spec: Array = DictRead.as_array(PROP_GRADE_PARAMS[name] if PROP_GRADE_PARAMS.has(name)
			else GRADE_PARAMS[name])
		var wrong: String = param_problem("grade `%s`" % name, DictRead.as_dict(grade)[key], spec)
		if not wrong.is_empty():
			return wrong
	return ""


## The uniforms of the add-on material `entry` (passed [method prop_problem]):
## its picture as `page`, its normal (with its tilt) and masks when they can be
## read, and the scenery grade. With the picture unreadable, a dark stand-in.
## `missing` collects the files that could not be read.
static func prop_uniforms(entry: Dictionary, base: String, missing: Array[String], share: MapShare = null) -> Dictionary:
	var out: Dictionary = {}
	var files: Dictionary = DictRead.as_dict(DictRead.as_dict(DictRead.as_dict(
		entry.get(LAYERS, {})).get("page", {})).get("files", {}))
	for map: String in PROP_MAPS:
		var spec: Array = DictRead.as_array(PROP_MAPS[map])
		if not files.has(map):
			continue
		var held: MapEntry = map_texture(base, DictRead.as_string(files[map]), compress_for(DictRead.as_string(spec[0]), share),
			map == "normal", share)
		if held == null:
			missing.append(DictRead.as_string(files[map]))
			continue
		out[spec[0]] = held.texture
		if map == "normal":
			out["xxi_page_normal_bias"] = Vector2(held.mean.r - 0.5, held.mean.g - 0.5)
	if not out.has("page"):
		var dark: Color = DictRead.as_array(PROP_MAPS["albedo"])[1]
		out["page"] = neutral_texture(dark)
	out.merge(grade_uniforms(entry, false, true))
	# Sprint 23: the add-on's own grade keys (grime towards the foot; neutral when
	# the entry names none).
	var grade: Dictionary = DictRead.as_dict(entry.get(GRADE, {}))
	for name: String in PROP_GRADE_PARAMS:
		var spec: Array = DictRead.as_array(PROP_GRADE_PARAMS[name])
		out[spec[0]] = read_param(grade[name], spec) if grade.has(name) else spec[1]
	return out


## The add-on material for `uniforms` ([method prop_uniforms]): the layered
## template with XXI_SCENERY, XXI_PROP and a sampler per map it has.
func make_prop_material(uniforms: Dictionary) -> ShaderMaterial:
	var template: Shader = load(SHADER) as Shader
	if template == null or template.code.is_empty():
		return null
	var defines: PackedStringArray = defines_for(uniforms, false, true)
	defines.append("XXI_PROP")
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = variant_shader(template, defines)
	for name: String in uniforms:
		material.set_shader_parameter(StringName(name), uniforms[name])
	return material


## The round's add-on material `name` and its tile in metres: `[ShaderMaterial,
## period_m]`, made once; a dark, neutral stand-in (period 1) when the round has
## no such material, it is refused, or none of the set could be read -- the
## reason is warned once per name.
func prop_material(name: String) -> Array:
	if _props.has(name):
		return DictRead.as_array(_props[name])
	var entries: Dictionary = DictRead.as_dict(index.get("entries", {}))
	var listed: Variant = entries.get(PROPS, {})
	var entry: Variant = DictRead.as_dict(listed).get(name) if listed is Dictionary else null
	var uniforms: Dictionary = {}
	var period: float = 1.0
	if entry == null:
		push_warning("xxi: the material set has no add-on material `%s`; a dark stand-in draws it" % name)
	else:
		var problem: String = prop_problem(entry)
		if not problem.is_empty():
			push_warning("xxi: add-on material `%s`: %s; a dark stand-in draws it" % [name, problem])
		else:
			var missing: Array[String] = []
			uniforms = prop_uniforms(DictRead.as_dict(entry),
				DictRead.as_string(index.get("base", "")), missing, _share)
			for file: String in missing:
				push_warning("xxi: add-on material `%s` names %s, which cannot be read" % [name, file])
			var layers: Dictionary = DictRead.as_dict(DictRead.as_dict(entry).get(LAYERS, {}))
			var files: Dictionary = DictRead.as_dict(DictRead.as_dict(layers.get("page", {})).get("files", {}))
			if missing.size() == files.size():
				uniforms = {}
			else:
				period = DictRead.as_float(DictRead.as_dict(entry).get("period_m", 1.0))
	if uniforms.is_empty():
		var none: Array[String] = []
		uniforms = prop_uniforms({}, "", none)
	var made: Array = [make_prop_material(uniforms), period]
	_props[name] = made
	return made


## Whether the look draws now ([method set_active]).
func is_active() -> bool:
	return _active


## Sprint 95: why `entry`, a record of the round's [constant PROP_MODELS], cannot be used, or "":
## an object of [constant PROP_MODEL_KEYS] whose `mesh` is a path, whose `variants` are 1 to
## [constant PROP_MODEL_VARIANTS_MAX] objects of [constant PROP_MODEL_MAPS] paths (and an optional
## `mesh` of the variant's own), each naming its `albedo` (the mesh's own uv reads no page), whose `grade` takes the scenery form's keys and whose
## `emissive_*` keys are within their limits. The files are checked when the model is built.
static func prop_model_problem(entry: Variant) -> String:
	if not entry is Dictionary:
		return "is not an object"
	var item: Dictionary = DictRead.as_dict(entry)
	for key: Variant in item:
		if not PROP_MODEL_KEYS.has(str(key)):
			return "unknown key `%s` (a replacement model takes %s)" % [str(key), ", ".join(PROP_MODEL_KEYS)]
	if not item.get("mesh") is String or DictRead.as_string(item["mesh"]).is_empty():
		return "`mesh` must name the glTF file"
	var variants: Variant = item.get("variants")
	if not variants is Array or DictRead.as_array(variants).is_empty() \
			or DictRead.as_array(variants).size() > PROP_MODEL_VARIANTS_MAX:
		return "`variants` must list 1 to %d objects, got %s" % [PROP_MODEL_VARIANTS_MAX, str(variants)]
	for index: int in range(DictRead.as_array(variants).size()):
		var one: Variant = DictRead.as_array(variants)[index]
		if not one is Dictionary:
			return "variant %d is not an object" % index
		for map: Variant in DictRead.as_dict(one):
			if not PROP_MODEL_MAPS.has(str(map)) and str(map) != "mesh":
				return "variant %d: unknown map `%s` (it takes %s and its own `mesh`)" % [index, str(map),
					", ".join(PackedStringArray(PROP_MODEL_MAPS.keys()))]
			if not DictRead.as_dict(one)[map] is String or DictRead.as_string(DictRead.as_dict(one)[map]).is_empty():
				return "variant %d: `%s` is not a path" % [index, str(map)]
		if not DictRead.as_dict(one).has("albedo"):
			return "variant %d needs its `albedo` (the mesh's uv reads no page)" % index
	var grade: Variant = item.get(GRADE, {})
	if not grade is Dictionary:
		return "`%s` is not an object" % GRADE
	for key: Variant in DictRead.as_dict(grade):
		var name: String = str(key)
		if not SCENERY_FORM_GRADE.has(name):
			return "grade `%s` does not act on a replacement model (it takes %s)" % [name,
				", ".join(SCENERY_FORM_GRADE)]
		var wrong: String = param_problem("grade `%s`" % name, DictRead.as_dict(grade)[key],
			DictRead.as_array(GRADE_PARAMS[name]))
		if not wrong.is_empty():
			return wrong
	for name: String in EMISSIVE_PARAMS:
		if item.has(name):
			var wrong: String = param_problem("`%s`" % name, item[name], DictRead.as_array(EMISSIVE_PARAMS[name]))
			if not wrong.is_empty():
				return wrong
	return ""


## Sprint 95: the round's record for prototype `model`, or null when the set has none. A
## [constant PROP_MODELS] that is not an object is refused by name, once.
func prop_model_record(model: String) -> Variant:
	if not DictRead.as_bool(index.get("ok", false)):
		return null
	var entries: Dictionary = DictRead.as_dict(index.get("entries", {}))
	if not entries.has(PROP_MODELS):
		return null
	var listed: Variant = entries[PROP_MODELS]
	if not listed is Dictionary:
		if not _prop_models.has(PROP_MODELS):
			_prop_models[PROP_MODELS] = []
			push_warning("xxi: `%s` is not an object; no model is replaced" % PROP_MODELS)
		return null
	return DictRead.as_dict(listed).get(model)


## Sprint 95: the prototypes the round's [constant PROP_MODELS] names (empty without one), for a caller
## that knows the world set's prototypes to name a key that matches none ([method BlobModels.set_prop_models]).
func prop_model_names() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var listed: Variant = DictRead.as_dict(index.get("entries", {})).get(PROP_MODELS) \
		if DictRead.as_bool(index.get("ok", false)) else null
	if listed is Dictionary:
		for key: Variant in DictRead.as_dict(listed):
			out.append(str(key))
	out.sort()
	return out


## Sprint 95: whether prototype `model` would be drawn replaced: the set has a record for it that has
## not been refused (a refusal is found when it is first built). The answer for a model without a
## record is kept, so the per-frame callers ([BlobModels]) pay one lookup per model.
func lists_prop_model(model: String) -> bool:
	if _off.has(OFF_PROP_MODELS):
		return false
	if _prop_models.has(model):
		return not DictRead.as_array(_prop_models[model]).is_empty()
	if prop_model_record(model) == null:
		_prop_models[model] = []
		return false
	return true


## Sprint 95: the variant (0 .. `count` - 1) of the model standing at `position` (Godot units): a stable
## hash of the field it stands on ([method WorldSpace.cell_centre]), the same every run. The inanimate
## types never move, and a flying copy starts where its unit stood.
static func prop_model_variant(position: Vector3, count: int) -> int:
	if count <= 1:
		return 0
	var fx: int = roundi(position.x / WorldSpace.FIELD_METRES)
	var fy: int = roundi(-position.z / WorldSpace.FIELD_METRES)
	return posmod(fx * 7 + fy * 13 + posmod(fx * fy, 5), count)


## Sprint 95: the replacement of prototype `model` whose 1997 mesh is `own` (its bounds and its first
## face's `page` and `sampling`): one [ArrayMesh] per variant, the variant's material on its surface
## (where [method MeshBuilder.set_sampling] looks), made once per prototype; [] when the record is
## refused (warned once, by name).
func prop_model_parts(model: String, own: Mesh) -> Array:
	if _prop_models.has(model):
		return DictRead.as_array(_prop_models[model])
	var made: Array = []
	var record: Variant = prop_model_record(model)
	var problem: String = "the set has no record for it" if record == null else prop_model_problem(record)
	if problem.is_empty() and own == null:
		problem = "its 1997 model has no mesh to stand in for"
	var meshes: Array[ArrayMesh] = []
	if problem.is_empty():
		var face: ShaderMaterial = own.surface_get_material(0) as ShaderMaterial if own.get_surface_count() > 0 \
			else null
		var bounds: AABB = own.get_aabb().grow(PROP_MODEL_SLACK)
		var base: String = DictRead.as_string(index.get("base", ""))
		# A variant's own `mesh`, else the record's; each file read once, each variant its own copy (its material).
		var read: Dictionary = {}
		var variants: Array = DictRead.as_array(DictRead.as_dict(record)["variants"])
		for k: int in range(variants.size()):
			var maps: Dictionary = DictRead.as_dict(variants[k])
			var file: String = DictRead.as_string(maps.get("mesh", DictRead.as_dict(record)["mesh"]))
			if not read.has(file):
				var loaded: Array = _load_prop_mesh(base, file)
				if not DictRead.as_string(loaded[1]).is_empty():
					problem = "variant %d: %s" % [k, DictRead.as_string(loaded[1])]
					break
				var got: ArrayMesh = loaded[0]
				if not bounds.encloses(got.get_aabb()):
					problem = "variant %d: its mesh %s leaves the 1997 model's bounds %s" % [k, str(got.get_aabb()),
						str(own.get_aabb())]
					break
				read[file] = got
			var drawn: Variant = _prop_model_material(DictRead.as_dict(record), maps, face)
			if drawn is String:
				problem = "variant %d: %s" % [k, str(drawn)]
				break
			var source: ArrayMesh = read[file]
			var one: ArrayMesh = source.duplicate() as ArrayMesh
			var material: ShaderMaterial = drawn
			one.surface_set_material(0, material)
			meshes.append(one)
	if problem.is_empty():
		made = meshes
	else:
		push_warning("xxi: replacement model %s: %s; the 1997 model is drawn" % [model, problem])
	_prop_models[model] = made
	return made


## Sprint 95: give the 1997 model `own` ([UnitsView]'s `model` node, its prototype `model`) its
## replacement as a sibling named [constant PROP_MODEL_NODE] under the same parent, shown while the
## look is active (and `own` hidden), the reverse otherwise. Returns the sibling, the one already
## there, or null when the set has no usable record for `model` (then nothing changes).
func attach_prop_model(own: MeshInstance3D, model: String) -> MeshInstance3D:
	var holder: Node3D = own.get_parent() as Node3D if own != null else null
	if holder == null or not lists_prop_model(model):
		return null
	# Every rebuild frees the unit nodes and makes new ones: drop the pairs of the freed.
	_prune_prop_pairs()
	var held: MeshInstance3D = holder.get_node_or_null(NodePath(PROP_MODEL_NODE)) as MeshInstance3D
	if held != null:
		return held
	var parts: Array = prop_model_parts(model, own.mesh)
	if parts.is_empty():
		return null
	var sibling: MeshInstance3D = prop_model_instance(parts, holder.position)
	holder.add_child(sibling)
	var pair: Array = [weakref(own), weakref(sibling)]
	_prop_pairs.append(pair)
	_show_prop_pair(pair, _active)
	return sibling


## Sprint 95: a [MeshInstance3D] named [constant PROP_MODEL_NODE] drawing `parts` ([method
## prop_model_parts]) in the variant of the field at `position`; the variant's mesh is shared.
static func prop_model_instance(parts: Array, position: Vector3) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = PROP_MODEL_NODE
	var chosen: ArrayMesh = parts[prop_model_variant(position, parts.size())]
	instance.mesh = chosen
	return instance


## How many replaced models [method attach_prop_model] holds (the freed ones dropped).
func prop_model_count() -> int:
	_prune_prop_pairs()
	return _prop_pairs.size()


static func _show_prop_pair(pair: Array, active: bool) -> void:
	var own_ref: WeakRef = pair[0]
	var sibling_ref: WeakRef = pair[1]
	var own: Node3D = own_ref.get_ref()
	var sibling: Node3D = sibling_ref.get_ref()
	if own != null:
		own.visible = not active
	if sibling != null:
		sibling.visible = active


func _prune_prop_pairs() -> void:
	var kept: Array[Array] = []
	for pair: Array in _prop_pairs:
		var own_ref: WeakRef = pair[0]
		var sibling_ref: WeakRef = pair[1]
		if own_ref.get_ref() != null and sibling_ref.get_ref() != null:
			kept.append(pair)
	_prop_pairs = kept


## Sprint 95: the glTF file `relative` (under `base`) as one [ArrayMesh] surface in the scene's layout
## -- the node's transform baked in, COLOR white (alpha 1: the sun's shadow on faces turned to it, as
## the scenery's), CUSTOM0 the whole picture (0, 0, 1, 1) as a face rectangle -- and "", or [null, the
## reason]: unreadable, not one mesh node, not one surface.
static func _load_prop_mesh(base: String, relative: String) -> Array:
	var path: String = (relative if relative.is_absolute_path() else base.path_join(relative)).simplify_path()
	if not FileAccess.file_exists(path):
		return [null, "%s cannot be read" % path]
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var err: Error = document.append_from_file(path, state)
	if err != OK:
		return [null, "%s is not a readable glTF file (error %d)" % [path, err]]
	var scene: Node = document.generate_scene(state)
	if scene == null:
		return [null, "%s holds no scene" % path]
	var found: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		found.append(scene)
	var out: ArrayMesh = null
	var problem: String = ""
	if found.size() != 1:
		problem = "%s holds %d mesh nodes, wants 1" % [path, found.size()]
	else:
		var source: MeshInstance3D = found[0] as MeshInstance3D
		if source.mesh == null or source.mesh.get_surface_count() != 1:
			problem = "%s: its mesh must have exactly one surface" % path
		elif not source.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL] is PackedVector3Array \
				or not source.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
			problem = "%s: its mesh must carry normals and one uv set" % path
		else:
			var at: Transform3D = Transform3D.IDENTITY
			var node: Node = source
			while node != null:
				if node is Node3D:
					at = (node as Node3D).transform * at
				node = node.get_parent()
			var arrays: Array = source.mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i: int in range(points.size()):
				points[i] = at * points[i]
			var normal_basis: Basis = at.basis
			if normal_basis.determinant() != 0.0:
				normal_basis = normal_basis.inverse().transposed()
			for i: int in range(normals.size()):
				normals[i] = (normal_basis * normals[i]).normalized()
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_NORMAL] = normals
			# The scene shaders build their frame from screen derivatives (scene.gdshaderinc).
			arrays[Mesh.ARRAY_TANGENT] = null
			var colours: PackedColorArray = PackedColorArray()
			colours.resize(points.size())
			colours.fill(Color.WHITE)
			arrays[Mesh.ARRAY_COLOR] = colours
			var rect: PackedFloat32Array = PackedFloat32Array()
			rect.resize(points.size() * 4)
			for i: int in range(points.size()):
				rect[i * 4 + 2] = 1.0
				rect[i * 4 + 3] = 1.0
			arrays[Mesh.ARRAY_CUSTOM0] = rect
			out = ArrayMesh.new()
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
				Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			if points.is_empty():
				problem = "%s: its mesh has no vertex" % path
	scene.free()
	return [out if problem.is_empty() else null, problem]


## Sprint 95: the draw of one variant `maps` of `record`: the layered template with XXI_SCENERY (and
## a sampler per map), the record's grade and emission, the 1997 `face`'s `page` and `sampling`
## (so the options' sampling reaches it, [method MeshBuilder.set_sampling]); or the reason as a String.
func _prop_model_material(record: Dictionary, maps: Dictionary, face: ShaderMaterial) -> Variant:
	var template: Shader = load(SHADER) as Shader
	if template == null or template.code.is_empty():
		return "the layered material shader %s cannot be loaded" % SHADER
	var uniforms: Dictionary = {}
	for map: String in PROP_MODEL_MAPS:
		if not maps.has(map):
			continue
		var source: Image.CompressSource = Image.COMPRESS_SOURCE_SRGB if map == "albedo" \
			else Image.COMPRESS_SOURCE_GENERIC
		# Audit phase 3b: read through the set's [MapShare] (a map two variants or prototypes name is made once); the
		# compression is the sprint 99 one, unchanged.
		var held: MapEntry = map_texture(DictRead.as_string(index.get("base", "")), DictRead.as_string(maps[map]), source,
			map == "normal", _share)
		if held == null:
			return "%s cannot be read" % DictRead.as_string(maps[map])
		if map == "normal":
			uniforms["xxi_page_normal_bias"] = Vector2(held.mean.r - 0.5, held.mean.g - 0.5)
		# Sprint 99: block-compressed (the six variants' maps ~134 -> ~25 MB, no visible change at the game
		# camera or close up: qa/sprint99/sprint99_propdxt_board.jpg). The albedo is encoded as sRGB; the normal
		# keeps its three channels (the shader reads .rgb, so not the two-channel normal source); kept
		# uncompressed where the compressor is unavailable (`compressed` false).
		uniforms[PROP_MODEL_MAPS[map]] = held.texture
	uniforms.merge(grade_uniforms(record, uniforms.has("xxi_page_emissive"), true))
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = variant_shader(template, defines_for(uniforms, false, true))
	if face != null:
		material.set_shader_parameter(&"sampling", face.get_shader_parameter(&"sampling"))
		var page: Variant = face.get_shader_parameter(&"page")
		if page != null:
			material.set_shader_parameter(&"page", page)
		if face.has_meta(MeshBuilder.SMOOTHABLE_META):
			material.set_meta(MeshBuilder.SMOOTHABLE_META, face.get_meta(MeshBuilder.SMOOTHABLE_META))
	for name: String in uniforms:
		material.set_shader_parameter(StringName(name), uniforms[name])
	return material
