class_name HdModels
extends RefCounted

## Replacement unit bodies for the `--hd` edition: a rebuilt model's meshes
## drawn on the 1997 skeleton, one rigid mesh per meshed part, no skinning.
##
## **What changes and what does not.** [method CharismaBody.create] builds the
## body exactly as before -- one node per meshed bone, posed by the same clips
## through the same [method CharismaBody.apply] -- and then swaps each node's
## *mesh* for the replacement's part of the same name. Pivots, the footprint,
## [method CharismaBody.part_position] (the muzzle a tracer starts from) and
## every attachment are the nodes' transforms, which nothing here touches; a
## replacement's vertices are authored in its bone's frame, as
## `marine_v2/marine_view.gd` already draws them. Presentation only: no record,
## mesh or light reaches `core`, a save or the canonical hash.
##
## **Inactive unless all three hold**: the game runs with `--hd=DIR`, the
## override folder holds a record for the model, and the preset is ENHANCED
## ([member active], set by main from [method GraphicsMode.shadows]): the
## material below is lit by the sun, which only that preset puts up. ORIGINAL
## and SMOOTH therefore draw the 1997 body, and so does every model without a
## record.
##
## **Layout** -- `<models>/<MODEL>/model.json` beside the files it names, where
## `<MODEL>` is the Charisma model id the selector answers (`P0_000`) and
## `<models>` is `<hd>/models` -- the accepted set's place, next to its
## `textures/`, `art/` and `ui/` -- or `--hd-models=DIR` instead ([method
## folder]). `--hd` takes one folder, and a candidate must not be copied into
## the accepted set to be judged, so the second flag points the model layer
## alone somewhere else. As with the pages, the folder is read beside the cache
## and is never part of its manifest; godot_hd_sync lists the files under the
## layer `models` in the folder's `hd_manifest.json` with their `source` and
## `sha256`, as it does a page.
##
## **The record** (`xxi.hd_model/1`), every path relative to its folder:
##
##     {"schema": "xxi.hd_model/1", "model": "P0_000",
##      "source": "<what made it>",          (required: every generated asset
##                                             has a source record)
##      "meshes": "P0_000.glb",              (one mesh node per meshed part,
##                                             named as [CharismaBody] names it)
##      "textures": {"albedo": "a.png", "orm": "orm.png", "normal": "n.png",
##                   "emission": "e.png"},   (emission optional; one set,
##                                             shared by every part; a map may
##                                             be a prebuilt `.dds`, "Prebuilt
##                                             files" below, or a shared page,
##                                             "Shared pages" below)
##      "hidden": ["M"],                     (optional: parts drawn as nothing)
##      "max_texture_size": 2048,            (optional, default 2048)
##      "xxi_paint": true,                   (optional, default false: under
##                                             `--xxi-units` the model takes the
##                                             unit shader's painted material,
##                                             [constant PAINT_META])
##      "xxi_stand_ins": true,               (optional, default false: shadow
##                                             stand-ins built at load,
##                                             "Stand-ins" below)
##      "xxi_light_meshes": true,            (optional, default false: light
##                                             meshes built at load, the same;
##                                             or a glTF's name, "Light meshes
##                                             from a file" below)
##      "xxi_stand_in_file": "s.bin",        (optional: the stand-ins prebuilt,
##                                             "Prebuilt files" below)
##      "xxi_units": [{"type": 23}]}         (optional: the units the record
##                                             dresses, "Per-unit records" below)
##
## `hidden` is for the 1997 marker parts a rebuilt figure has no use for --
## `P0_000`'s `M` is one black triangle at the muzzle, which the tracer
## creators read the position of (blob_triggers.gd) -- so the node stays,
## posed and readable, and draws nothing. Every part the body draws must be
## in the meshes or in `hidden`. A record that is malformed, names a missing
## file, or whose meshes miss a part -- or carry one the body does not draw --
## is refused by name once, and every unit of that model keeps its 1997 body.
##
## **The skinned record** (`xxi.hd_model/2`) is the same record plus
## `"skin": "<file>.glb"`, a glTF holding exactly ONE skinned mesh (a
## MeshInstance3D with a Skin); `meshes` becomes optional (rigid parts, checked
## as above when present). A part in neither `meshes` nor `hidden` must be a
## joint the skin weights vertices to; its node then draws nothing, the skin
## covers it. Every surface must be skinned, every vertex weighted, every
## influence on a bound joint. Each of the skin's joints must name exactly ONE
## bone of the model in node-name form (`bone.replace(".", "_")`), meshed or
## not, and be a name Skeleton3D accepts (no ":" or "/") -- the body poses
## one skeleton bone per joint with exactly the matrix the bone's part node
## gets ([method CharismaBody.apply]) -- so the glTF's own inverse bind matrices
## stand as authored (the asset may bind in any pose), and its vertices are in
## the body's own frame, the one the part nodes' transforms are in. `skin` in a
## /1 record, and a /2 record without it, are refused.
##
## **Cost** (FEASIBILITY B5): the textures are size-limited to
## `max_texture_size` and block-compressed on load where the engine can
## (the editor binary; an export template without the compressor keeps the
## size-limited pages and says so), the glTF's own embedded images are never
## decoded, and one copy of meshes, textures and material serves every unit of
## the model. The measured frame cost is in `XXI_Century_Mod_Build/qa/hd_units`.
##
## **Stand-ins** (sprint 56): a rebuilt figure is some 90 k triangles, drawn
## about six times a frame (the base pass, the sun's and the shadowed lamps'
## maps, each shadowed lamp's additive pass) while it stands about 110 px tall
## at the mission camera -- 5.5 ms of an 18 ms frame on `_C_140`
## (`XXI_Century_Mod_Build/qa/sprint50/NOTES.md`). Two stand-ins per part,
## built at load from the record's own meshes ([method stand_ins]; no file in
## the pack), cut that, and touch no node, transform, pose or part position:
##
## * the **shadow stand-in** ([method shadow_mesh]): the part's positions
##   alone, welded (no UV or normal seam left to hold the simplifier back) and
##   simplified ([constant PROXY_SHARE], [constant PROXY_ERROR]), drawn
##   shadows-only as a child of the part node, which itself then casts none.
##   `--xxi-off=bodyproxy` leaves it out.
## * the **light mesh** ([method light_mesh]): the part's own vertices -- seams,
##   hard edges and UVs as authored -- under a simplified index list ([constant
##   LIGHT_SHARE], [constant LIGHT_ERROR]), drawn in place of the full mesh
##   while every replaced body in view is small on screen, and the full mesh
##   again as soon as one is drawn large ([method follow]). `--xxi-off=bodylod`
##   leaves it out.
##
## Both come from [method _simplified] (SurfaceTool.generate_lod, meshoptimizer
## with a bound on how far the surface may move).
##
## **Opt-in per record, each on its own**: `"xxi_stand_ins": true` ([constant
## STAND_IN_FIELD]) for the shadow stand-ins, `"xxi_light_meshes": true`
## ([constant LIGHT_FIELD]) for the light meshes, so a pack draws exactly as
## before until its records ask; `--xxi-off=` then still leaves either out.
##
## **Light meshes from a file** (sprint 59): `"xxi_light_meshes": "<file>.glb"`
## names a glTF beside the record holding prebuilt light meshes (a pack's own
## decimated parts, e.g. the creature's 12 k triangle set) instead of the
## simplified ones: mesh nodes named as the parts of `meshes`, each part at
## most once, none hidden, no node transform, over the same texture set. A
## part the file leaves out keeps its full mesh. Switched by [method follow]
## exactly as the built ones; `--xxi-off=bodylod` leaves them out too.
##
## **Prebuilt files** (sprint 60): a load spent about 1.2 s per squad record
## decoding its three 4096 PNGs, mipmapping and compressing them, and some
## 0.26 s simplifying its stand-ins (plus 0.6 s once per run setting up the
## compressor; `XXI_Century_Mod_Build/qa/sprint60/NOTES.md`). Both can come
## from files beside the record instead, made by this code
## (`qa/sprint60/mk60.gd`), so the drawn pixels are the same:
##
## * a map named `<file>.dds` ([constant PAGE_FILE], [method _read_dds]) is
##   the page [method page_image] makes of the PNG -- compressed, mipmapped --
##   uploaded as it is;
## * `"xxi_stand_in_file"` ([constant STAND_IN_FILE_FIELD]) names a file of the
##   stand-ins' surface arrays ([method stand_in_bytes]), made for the record's
##   meshes file (its sha256 is checked); its light meshes and shadow stand-ins
##   are taken instead of building them. `xxi_stand_ins` / `xxi_light_meshes`
##   still turn each kind on (the file must hold the kinds they ask for) and
##   `--xxi-off=` still leaves them out. A record whose stand-in file holds
##   light meshes while `xxi_light_meshes` names a glTF is refused.
##
## **Per-unit records** (sprint 59). A record is chosen by model id, and one
## model id may serve units that must not look alike (the selector gives
## `P1_00w` to Sgt. Bratt, unit type 23, and to player 1's plain marines).
## `"xxi_units"` ([constant UNITS_FIELD]) limits a record to named units: a
## non-empty list of matchers, each an object with `"type"` (a whole number,
## the unit's type id) and/or `"name"` (a string, the unit's name as the
## mission or the campaign roster gives it); a unit is dressed when every key
## of at least one matcher equals its own. Any other unit of the model draws
## as if the record were not there (its 1997 body). A record without the field
## dresses every unit, as before. The type is the stable key for a character
## with a type of its own (Bratt is type 23 on every map; his name reads
## "Sgt. Bratt" on `_C_140` but "Bratt" in campaign 1's roster); the name is the
## only key that tells apart the squad's marines, all type 0.
##
## **Variant records** let one model wear more than one look:
## `<MODEL>@<tag>/model.json` ([constant VARIANT_MARK]), a full record whose
## `model` is `<MODEL>` and which must carry `xxi_units`. For each unit the
## variants are tried in tag order, the first that matches wins; then the
## plain `<MODEL>/` record if it matches (or has no rule). Each record is
## loaded once, on the first unit it dresses ([method record_for]).
##
## **Shared pages** (sprint 99). Records of one body that differ only in a
## corner of their pages (sprint 93's six squad packs: the weapon strip) need
## not each carry whole 4096 pages. A map may instead be an object:
##
##     "albedo": {"base": "../_shared/marine_albedo.png",
##                "patch": "albedo_patch.png", "at": [3069, 3586]}
##
## the base page (a PNG inside the models folder, typically in a `_shared`
## folder beside the records; with no model.json there it is no record) with
## the patch (a PNG of the base's image format, or RGB on an RGBA base) pasted
## at `at` (whole pixels, the patch's top-left corner; `patch` and `at` go
## together and may both be left out). Both files are named relative to the
## record's folder with `/`. "Inside" is checked on the path as written
## (simplified): a link inside the folder is followed, and the comparison is
## case-sensitive, so name the files as they are spelled.
## The page is composed when the record loads and then made exactly as a plain
## one ([method page_from]: size limit, mipmaps, compression), so a patch that
## covers every texel in which the model's page differs from the base draws
## that page's very texels. Disk only: each record still loads and uploads its
## own page, so the load time and video memory are those of the plain record.
## A file outside the models folder, not a PNG, missing, or a patch that does
## not fit on its base or is of another format is refused by name, as any
## fault of a record.
##
## **Sharing and preloading** (audit phase 3). Within one [HdModels] instance a page is uploaded once per (sha256 of
## its file, map kind, size limit) and a glTF's meshes are built once per sha256 of the file, a stand-in file's meshes
## once per sha256 of the file ([class Share]), so records with identical files -- `P0_000` and `P1_000` carry the same
## ones byte for byte -- share one texture and one mesh set. The lifetime is the instance's. [method preload_line] says
## what a preload cost. [UnitsView.preload_hd] asks for every record a mission can need while the mission is built,
## so none is loaded in play.
##
## **Capped bodies** (audit phase 3, stand-in file schema 2, `xxi.stand_ins/2`): the stand-in file may hold a third
## kind, `"full"`: the full-detail body already simplified ([method cap_parts]) to the unit budget (at most
## [constant BODY_TRIANGLES] triangles, the light meshes [constant LIGHT_TRIANGLES]). A record whose file holds it
## takes its full meshes from the file: the uncapped glTF is not read, so its geometry is never uploaded, and the
## record need not name `meshes` at all (when it does, the file's `meshes_sha256` is still checked against it). A file
## without the kind, and a schema 1 file, load exactly as before. The tool that makes such files is
## `XXI_Century_Mod_Build/xxi_convert_units.py`.
##
## Measured and set aside (`qa/sprint56/NOTES.md`): the engine's own mesh LOD,
## which the Compatibility renderer does honour but which at its one-pixel
## threshold keeps nearly every part at full detail (-0.6 ms); and
## ImporterMesh.generate_lods' chain, which joins vertices across UV seams
## (texture smear at the mission camera) and has no bound on its coarse levels.

const SCHEMA: String = "xxi.hd_model/1"
## The same record with one skinned mesh in place of (or beside) the rigid parts.
const SCHEMA_SKINNED: String = "xxi.hd_model/2"
const RECORD_NAME: String = "model.json"
## Marks the body material of the Ee'Ther (PC_003, unit type 53, a cloaked creature in the 1997 game):
## [XxiUnits] gives a marked body the cloak shader and its rim. No effect without `--xxi-units`.
const CLOAK_META: StringName = &"xxi_cloak"
## `<hd>/models`: where the accepted set keeps its models.
const MODELS_DIR: String = "models"
## `--hd-models=DIR` -- the model layer from another folder (a candidate under
## review); it means nothing without `--hd`.
const MODELS_ARG: String = "--hd-models="
## The maps a record must name; `emission` may be left out.
const REQUIRED_MAPS: Array[String] = ["albedo", "orm", "normal"]
const OPTIONAL_MAPS: Array[String] = ["emission"]
## Sprint 60: a map named with this extension is a prebuilt page ([method _read_dds]).
const PAGE_FILE: String = "dds"
## Sprint 99: the fields of a shared page's entry ("Shared pages" in the header).
const SHARED_FIELDS: Array[String] = ["base", "patch", "at"]
## FEASIBILITY B5: 3x2K sets per unit type is the budget, so 2048 is the most
## a page is drawn at unless a record asks for less.
const DEFAULT_MAX_TEXTURE: int = 2048
const MIN_TEXTURE: int = 64
const MAX_TEXTURE: int = 4096
## Sprint 49c: the record's opt-in to [XxiUnits]' painted material, carried to it as this meta on the model's
## material (true only when the record says `"xxi_paint": true`).
const PAINT_FIELD: String = "xxi_paint"
const PAINT_META: StringName = &"xxi_paint"

## The visual layer replaced parts are drawn on instead of
## [constant SunShadow.BODY_LAYER]. Off that layer, [code]SunOnBodies[/code] --
## whose pass is the scene shader's "shadow, not a light" -- does not reach
## them; [SunShadow] itself does (its cull mask is every layer but the body
## one), as a real light with its full map, so a rebuilt figure is shaded by
## its own arm, which smooth geometry can afford and the 1997 flat faces could
## not (sun_shadow.gd). Nothing else is on this layer, so the fill light below
## lights nothing but replaced parts.
const LAYER: int = 1 << 2

## The camera-side fill (FEASIBILITY B6), the light a replaced body has besides
## the sun: [constant LAYER] only, no shadow map, turned [constant FILL_YAW]
## off the view axis so the figure keeps a lit and a shaded side. Calibrated
## with [constant AMBIENT] on `_C_158`, campaign 1's squad on its landing
## cells, mean CIELAB L* of each figure's pixels (`XXI_Century_Mod_Build/
## qa/hd_units/measure_units.py`, `lightness.log`), 1997 marine ->
## replacement on the same spot: default game camera 18.3 -> 17.8 (in a
## wall's shadow) and 29.7 -> 26.2 (in sun); zoomed in three steps
## 17.4 -> 20.4 and 28.9 -> 28.4 -- a mean of -0.4. With neither fill nor
## ambient -- the game's body light alone, B6's problem -- the default-camera
## pair read 5.1 and 10.4.
const FILL_ENERGY: float = 0.9
## The harness's own body light stood 25 degrees off the view (`view3.gd`).
const FILL_YAW: float = 25.0
## What the fill adds as highlight; the sun's is 0 ([SunShadow]).
const FILL_SPECULAR: float = 0.5
## [code]hd_body.gdshader[/code]'s fixed ambient, linear.
const AMBIENT: float = 0.35

## The fill's node name under the camera, for main to find it on a preset
## change (it is shown only while [member active]).
const FILL_NAME: NodePath = ^"HdBodyFill"

const SHADER: String = "res://game/charisma/hd_body.gdshader"

## `--xxi-off=` names of the two stand-ins (see the header; [XxiLighting]'s
## list knows them).
const OFF_LIGHT_MESH: String = "bodylod"
const OFF_SHADOW_PROXY: String = "bodyproxy"
## The record's opt-ins: shadow stand-ins and light meshes (each optional,
## default false).
const STAND_IN_FIELD: String = "xxi_stand_ins"
const LIGHT_FIELD: String = "xxi_light_meshes"
## A light mesh aims at this share of each surface's triangles
## (SurfaceTool.generate_lod: meshoptimizer on the indexed surface, which
## keeps every UV and normal seam and every open border), and stops sooner
## where going further would move the surface by more than [constant
## LIGHT_ERROR] of its size; on the squad's records that keeps about 60 %.
const LIGHT_SHARE: float = 0.2
const LIGHT_ERROR: float = 0.01
## The shadow stand-in, the same way from the welded positions (no seams left,
## so it goes far deeper), with a looser bound: a shadow is soft.
const PROXY_SHARE: float = 0.1
const PROXY_ERROR: float = 0.02
## A stand-in that would keep more than this share of a part's triangles is
## not worth a second mesh: the part keeps its own for it.
const KEEP_AT_MOST: float = 0.9
## The light meshes' switch, in window pixels per metre at a body's depth --
## about 120 at the mission camera (a figure some 110 px tall), 200 and more
## in a close view: light once every replaced body in view is below
## [constant LIGHT_BELOW], full again once one is above [constant FULL_ABOVE];
## between the two the last choice holds, so a camera resting near the line
## does not flip it ([method light_wanted]).
const LIGHT_BELOW: float = 150.0
const FULL_ABOVE: float = 165.0
## The shadow stand-in's node name under its part.
const PROXY_NAME: String = "HdShadow"
## Sprint 60: the record's stand-ins prebuilt ([method stand_in_bytes], [method _read_stand_in_file]).
const STAND_IN_FILE_FIELD: String = "xxi_stand_in_file"
## Audit phase 3: the sha256 of the glTF a capped body was made from, in the record (written by the converter, which
## does not ship the glTF) and in the file (`meshes_sha256`); the two must agree, so a body file cannot be put under
## another record. Absent in a record and `""` in a file made before it: they load as ever.
const STAND_IN_MESHES_FIELD: String = "xxi_stand_in_meshes_sha256"
## The file's first bytes, then its payload's size (u32, little-endian) and the payload: a [method var_to_bytes]
## Dictionary (data only, no object) compressed with zstd.
const STAND_IN_MAGIC: String = "XXISTD01"
const STAND_IN_SCHEMA: String = "xxi.stand_ins/1"
## Audit phase 3: the schema of a file that may also hold the `"full"` kind (the capped body); schema 1 files stay valid.
const STAND_IN_SCHEMA_CAPPED: String = "xxi.stand_ins/2"
## The kinds a stand-in file may hold (`full` only in a schema 2 file).
const STAND_IN_KINDS: Array[String] = ["light", "shadow", "full"]
## The unit budget (CLAUDE.md section 2): triangles of one body drawn large, and drawn small.
const BODY_TRIANGLES: int = 20000
const LIGHT_TRIANGLES: int = 8000
## The largest error bound [method cap_parts] tries (meshoptimizer's, relative to a surface's size); with the floor
## below nothing collapses at it.
const CAP_ERROR_MAX: float = 1.0
## The share of a surface's triangles [method cap_parts] never goes below (and the least it keeps): a small part is
## thinned, not erased, whatever error bound the rest of the body needs.
const CAP_FLOOR_SHARE: float = 0.04
const CAP_FLOOR_TRIANGLES: int = 12
## A payload larger than this is refused unread: a squad record's is about 5.6 MB (90 k triangles, both
## kinds), so 64 MB leaves room for a record ten times as dense without allocating whatever a bad header asks.
const STAND_IN_MAX_BYTES: int = 1 << 26
## Sprint 59: the record's unit rule and the variant folder mark (header,
## "Per-unit records"); the keys a matcher may hold.
const UNITS_FIELD: String = "xxi_units"
const VARIANT_MARK: String = "@"
const MATCH_KEYS: Array[String] = ["type", "name"]
## Unit type ids are small indices into Info.lcl's unit table (Bratt is 23, the
## aliens 50-55); a number above this is a typo, not a type.
const MAX_TYPE: float = 65535.0

## What one [HdModels] instance has built so far, shared by every record it loads ("Sharing and preloading" in the
## header). Keys are content addresses: a file's sha256 (plus what is made of it).
class Share extends RefCounted:
	## `<sha256>|<map kind>|<size limit>` (a shared page: the parts' sha256s and the place) -> `{"texture":
	## ImageTexture, "summary": String}`.
	var pages: Dictionary[String, Dictionary] = {}
	## Absolute page path -> its sha256, so a page shared by reference (`../pages/<sha256>.dds`) is hashed once.
	var page_sha: Dictionary[String, String] = {}
	## sha256 of a glTF -> its mesh nodes by name.
	var glb_meshes: Dictionary[String, Dictionary] = {}
	## sha256 of a stand-in file -> `{"meshes_sha256": String, "kinds": {kind: {part: ArrayMesh}}}`.
	var stand_in_files: Dictionary[String, Dictionary] = {}
	## [method HdModels.stand_ins]' answers by `<mesh key>|<light>|<shadow>`.
	var stand_in_sets: Dictionary[String, Dictionary] = {}
	var page_uploads: int = 0
	var page_hits: int = 0
	var glb_reads: int = 0
	var glb_hits: int = 0
	var file_reads: int = 0
	var file_hits: int = 0

## Set by main from the preset; see the header.
var active: bool = false
## Whether the watched bodies draw their light meshes now ([method follow]).
var light_shown: bool = false
var _dir: String = ""
## The stand-ins `--xxi-off=` leaves out ([constant OFF_LIGHT_MESH],
## [constant OFF_SHADOW_PROXY]).
var _off: PackedStringArray = PackedStringArray()
## The bodies with light meshes ([method watch]), held weakly: a rebuild frees
## them without asking.
var _watched: Array[WeakRef] = []
## Record folder -> [method load_model]'s answer when it was accepted, `{}`
## when the record was refused; filled on first ask.
var _loaded: Dictionary[String, Dictionary] = {}
## Model -> its variant folders in tag order; filled on first ask.
var _variants: Dictionary[String, PackedStringArray] = {}
var _scanned: bool = false
## Record folder -> its matchers ([method unit_rule]; empty: no rule, or one
## that does not read, which [method load_model] then refuses by name).
var _rules: Dictionary[String, Array] = {}
## `model|type|name` -> [method record_for]'s answer.
var _chosen: Dictionary[String, String] = {}
## Sprint 112: `model|type` of every body [method replacement] was asked for while [member active] and no record
## dressed (the unit keeps its 1997 body, silently); [method take_kept_line] names the new ones once.
var _kept: Dictionary[String, bool] = {}
var _kept_new: PackedStringArray = PackedStringArray()
## Audit phase 3: what the records of this instance share ([class Share]).
var _share: Share = Share.new()
## Audit phase 3: the load time of every record this instance has loaded, ms, and how many of them were refused.
var _load_msec: int = 0
var _records_loaded: int = 0


## W1b (qa/prof_2026-12-16): `--xxi-profile`'s object (xxi_profile.gd) is registered here by main; without the switch there is
## none and every hook below is one failed lookup (nothing else changes, so flags-off is what it was).
const PROFILE_META: StringName = &"xxi_profile"


static func _pe(name: String) -> void:
	if Engine.has_meta(PROFILE_META):
		var prof: RefCounted = Engine.get_meta(PROFILE_META)
		prof.call("enter", name)


static func _pl() -> void:
	if Engine.has_meta(PROFILE_META):
		var prof: RefCounted = Engine.get_meta(PROFILE_META)
		prof.call("leave")


## The profile's phase `hd.read`: the bytes or text of a file.
static func _read_bytes(path: String) -> PackedByteArray:
	_pe("hd.read")
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	_pl()
	return bytes


static func _read_text(path: String) -> String:
	_pe("hd.read")
	var text: String = FileAccess.get_file_as_string(path)
	_pl()
	return text


## The profile's phase `hd.hash`: a file's sha256 (the content address of pages and meshes).
static func _sha256(path: String) -> String:
	_pe("hd.hash")
	var sha: String = FileAccess.get_sha256(path)
	_pl()
	return sha


## [method _sha256] of a page, remembered in *share* by its simplified path: records that name one file by relative
## path (`../pages/<sha256>.dds`, the deduplicated pack) hash it once. The cache key stays the content hash.
static func _page_sha(share: Share, path: String) -> String:
	var at: String = path.simplify_path()
	if share.page_sha.has(at):
		return share.page_sha[at]
	var sha: String = _sha256(at)
	share.page_sha[at] = sha
	return sha


## The profile's phase `hd.upload`: the texture made of *image*, noted in the ledger under *label*.
static func _make_texture(image: Image, label: String) -> ImageTexture:
	_pe("hd.upload")
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_pl()
	if Engine.has_meta(PROFILE_META):
		var prof: RefCounted = Engine.get_meta(PROFILE_META)
		prof.call("note_texture", texture, image, label)
	return texture


## The model folder the arguments select: `--hd-models=DIR` when given, else
## `<hd_dir>/models`; `""` without `--hd` (nothing is replaced then) or when
## the folder is not there.
static func folder(args: PackedStringArray, hd_dir: String) -> String:
	if hd_dir.is_empty():
		return ""
	var dir: String = hd_dir.path_join(MODELS_DIR)
	var named: bool = false
	for arg: String in args:
		if arg.begins_with(MODELS_ARG):
			dir = arg.trim_prefix(MODELS_ARG)
			named = true
	if DirAccess.dir_exists_absolute(dir):
		return dir
	# The accepted set may well have no models yet; a folder asked for by name
	# that is not there is a mistake worth saying.
	if named:
		push_warning("%s%s is not a folder; drawing the 1997 bodies"
			% [MODELS_ARG, dir])
	return ""


## The models in *dir*; *args* are read for `--xxi-off=` ([constant
## OFF_LIGHT_MESH], [constant OFF_SHADOW_PROXY]), which these two names mean
## with or without `--xxi-light`.
static func open(dir: String, args: PackedStringArray = PackedStringArray()) -> HdModels:
	var models: HdModels = HdModels.new()
	models._dir = dir
	var parsed: Dictionary = XxiLighting.parse_off(args)
	var off: PackedStringArray = parsed["off"]
	models._off = off
	# With `--xxi-light` the lighting reports an unknown name itself ([method
	# XxiLighting.off_from_args]); without it nobody else would.
	if not XxiLighting.requested(args):
		var unknown: PackedStringArray = parsed["unknown"]
		for name: String in unknown:
			push_warning("%s: unknown part '%s' ignored (known: %s)" % [XxiLighting.OFF_ARG, name,
				", ".join(XxiLighting.OFF_PARTS)])
	return models


## Whether *model* has a record in the folder, accepted or not.
func has_record(model: String) -> bool:
	return FileAccess.file_exists(_dir.path_join(model).path_join(RECORD_NAME))


## The record folder that dresses *unit* (a unit view: its `type_id` and
## `name` are read) of *model*: the first variant `<model>@<tag>` whose rule
## matches, else `<model>` when it has a record whose rule matches or that has
## none, else `""` (the 1997 body). A record whose rule does not read counts
## as matching, so that [method load_model] refuses it by name.
func record_for(model: String, unit: Dictionary = {}) -> String:
	var key: String = "%s|%d|%s" % [model, DictRead.as_int(unit.get("type_id", -1)),
		DictRead.as_string(unit["name"]) if typeof(unit.get("name")) == TYPE_STRING else ""]
	if _chosen.has(key):
		return _chosen[key]
	var chosen: String = ""
	var candidates: PackedStringArray = _variants_of(model)
	if has_record(model):
		candidates.append(model)
	for folder: String in candidates:
		if not _rules.has(folder):
			_rules[folder] = _rule_of(_dir, folder)
		var rule: Array = _rules[folder]
		if rule.is_empty() or rule_matches(rule, unit):
			chosen = folder
			break
	_chosen[key] = chosen
	return chosen


## *model*'s variant folders (`<model>@<tag>` holding a record), in tag order.
func _variants_of(model: String) -> PackedStringArray:
	if not _scanned:
		_scanned = true
		var folders: PackedStringArray = DirAccess.get_directories_at(_dir) if not _dir.is_empty() \
			else PackedStringArray()
		folders.sort()
		for folder: String in folders:
			var mark: int = folder.find(VARIANT_MARK)
			if mark <= 0 or mark == folder.length() - 1 \
					or not FileAccess.file_exists(_dir.path_join(folder).path_join(RECORD_NAME)):
				continue
			var owner: String = folder.substr(0, mark)
			if not _variants.has(owner):
				_variants[owner] = PackedStringArray()
			_variants[owner].append(folder)
	return _variants[model].duplicate() if _variants.has(model) else PackedStringArray()


## A record's matchers as [method unit_rule] reads them, `[]` when it has none
## or it does not parse (cheap: the record alone, no mesh or map).
static func _rule_of(dir: String, folder: String) -> Array:
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(dir.path_join(folder).path_join(RECORD_NAME))) != OK \
			or typeof(json.data) != TYPE_DICTIONARY:
		return []
	var problems: PackedStringArray = PackedStringArray()
	var rule: Array = unit_rule(DictRead.as_dict(json.data), problems)
	return rule if problems.is_empty() else []


## The record's `xxi_units` as matchers, `[{"type": int}|{"name": String}|both]`,
## `[]` when the field is absent; each fault appended to *problems*.
static func unit_rule(record: Dictionary, problems: PackedStringArray) -> Array:
	var rule: Array = []
	if not record.has(UNITS_FIELD):
		return rule
	if typeof(record[UNITS_FIELD]) != TYPE_ARRAY or DictRead.as_array(record[UNITS_FIELD]).is_empty():
		problems.append("%s is not a non-empty list" % UNITS_FIELD)
		return []
	for entry: Variant in DictRead.as_array(record[UNITS_FIELD]):
		if typeof(entry) != TYPE_DICTIONARY or DictRead.as_dict(entry).is_empty():
			problems.append("%s: %s is not an object with %s" % [UNITS_FIELD, str(entry), " or ".join(MATCH_KEYS)])
			continue
		var given: Dictionary = DictRead.as_dict(entry)
		var matcher: Dictionary = {}
		for key: Variant in given:
			var value: Variant = given[key]
			var known: String = DictRead.as_string(key) if typeof(key) == TYPE_STRING else ""
			if not MATCH_KEYS.has(known):
				problems.append("%s: unknown key %s (known: %s)" % [UNITS_FIELD, str(key), ", ".join(MATCH_KEYS)])
			elif known == "type":
				# JSON gives every number as a float; a type id is a whole number.
				var number: float = DictRead.as_float(value) if typeof(value) == TYPE_FLOAT \
					else float(DictRead.as_int(value)) if typeof(value) == TYPE_INT else -1.0
				if number < 0.0 or number > MAX_TYPE or number != floorf(number):
					problems.append("%s: type %s is not a whole number" % [UNITS_FIELD, str(value)])
				else:
					matcher["type"] = int(number)
			elif typeof(value) != TYPE_STRING or DictRead.as_string(value).is_empty():
				problems.append("%s: name %s is not a non-empty string" % [UNITS_FIELD, str(value)])
			else:
				matcher["name"] = DictRead.as_string(value)
		rule.append(matcher)
	return rule


## Whether *unit* (a unit view) meets any matcher of *rule* ([method
## unit_rule]): every key of that matcher equal to the unit's own.
static func rule_matches(rule: Array, unit: Dictionary) -> bool:
	var type_id: int = DictRead.as_int(unit.get("type_id", -1))
	var name: String = DictRead.as_string(unit["name"]) if typeof(unit.get("name")) == TYPE_STRING else ""
	for entry: Variant in rule:
		var matcher: Dictionary = DictRead.as_dict(entry)
		if matcher.is_empty():
			continue
		if matcher.has("type") and DictRead.as_int(matcher["type"]) != type_id:
			continue
		if matcher.has("name") and DictRead.as_string(matcher["name"]) != name:
			continue
		return true
	return false


## The replacement for *model* as it dresses *unit* (a unit view; [method
## record_for]), `{"meshes": {node name: Mesh}, "material": ShaderMaterial,
## ...}`, or `{}` when it is not drawn: the preset is not ENHANCED, no record
## of the model dresses the unit, or the record was refused. *parts* are the
## node names the 1997 body draws. Loaded once per record.
func replacement(model: String, parts: PackedStringArray,
		bones: PackedStringArray = PackedStringArray(), unit: Dictionary = {}) -> Dictionary:
	if not active:
		return {}
	var folder: String = record_for(model, unit)
	if folder.is_empty():
		# The fallback is the 1997 body, as before; sprint 112 only notes it for one line ([method take_kept_line]).
		var kept: String = "%s (type %d)" % [model, DictRead.as_int(unit.get("type_id", -1))]
		if not _kept.has(kept):
			_kept[kept] = true
			_kept_new.append(kept)
		return {}
	if not _loaded.has(folder):
		_loaded[folder] = _load(folder, model, parts, bones)
	return _loaded[folder]


## Sprint 112: the one line naming the bodies [method replacement] has left as the 1997 ones since the last call
## (no record of the folder dresses them: a model the pack does not carry, or a unit a record's rule leaves out),
## each `model (type N)` named once per run; `""` when there is none new. [UnitsView] prints it after a build,
## so a load says once which bodies the pack does not cover, and a rebuild repeats nothing. A record that is
## there but refused is not named here: [method _load] warns of it by name.
func take_kept_line() -> String:
	if _kept_new.is_empty():
		return ""
	var line: String = "hd models: no record dresses %d more body kind(s), drawn as the 1997 ones: %s" % [
		_kept_new.size(), ", ".join(_kept_new)]
	_kept_new = PackedStringArray()
	return line


## [method replacement]'s first ask for one record: loaded and checked
## ([method load_model]), its stand-ins built (or taken from its stand-in file), one line printed -- or refused
## by name once, `{}`.
func _load(folder: String, model: String, parts: PackedStringArray,
		bones: PackedStringArray) -> Dictionary:
	var started: int = Time.get_ticks_msec()
	var loaded: Dictionary = load_model(_dir, model, parts, bones, folder, _share)
	var problems: PackedStringArray = loaded["problems"]
	if not problems.is_empty():
		# A warning, not an error: the game goes on with the 1997 body,
		# which is the whole of the fallback.
		push_warning("hd model %s refused: %s; drawing the 1997 body"
			% [folder, "; ".join(problems)])
		return {}
	var skinned: String = ""
	if loaded.has("skin"):
		skinned = ", skinned on %d joints" % DictRead.as_array(
			DictRead.as_dict(loaded["skin"])["joints"]).size()
	var light: bool = not _off.has(OFF_LIGHT_MESH) \
		and DictRead.as_bool(loaded.get("light_meshes", false))
	var shadow: bool = not _off.has(OFF_SHADOW_PROXY) \
		and DictRead.as_bool(loaded.get("stand_ins", false))
	var stand_in: String = ""
	# Prebuilt light meshes (a file the record names) stand in for the simplified ones.
	var prebuilt: Dictionary = DictRead.as_dict(loaded.get("light_file_meshes", {}))
	# Sprint 60: stand-ins prebuilt in the record's stand-in file replace the ones built here, kind by kind.
	var filed: Dictionary = DictRead.as_dict(loaded.get("stand_in_file_meshes", {}))
	if light or shadow:
		var meshes: Dictionary[String, Mesh] = loaded["meshes"]
		var built: Dictionary = _stand_ins_shared(DictRead.as_string(loaded.get("mesh_key", "")), meshes,
			light and prebuilt.is_empty() and not filed.has("light"), shadow and not filed.has("shadow"))
		for kind: String in ["light", "shadow"]:
			if (light if kind == "light" else shadow) and filed.has(kind):
				var from_file: Dictionary[String, Mesh] = {}
				var counted: int = 0
				var stored: Dictionary = DictRead.as_dict(filed[kind])
				for name: String in stored:
					var made: ArrayMesh = stored[name]
					from_file[name] = made
					counted += triangles_of(made)
				built[kind] = from_file
				built[kind + "_triangles"] = counted
		if light and not prebuilt.is_empty():
			var from_file: Dictionary[String, Mesh] = {}
			var counted: int = 0
			for name: String in prebuilt:
				if prebuilt[name] is ArrayMesh:
					var lit: ArrayMesh = prebuilt[name]
					from_file[name] = lit
					counted += triangles_of(lit)
			built["light"] = from_file
			built["light_triangles"] = counted
		loaded.merge(built, true)
		var light_from: String = DictRead.as_string(loaded["light_file"]) if light and not prebuilt.is_empty() \
			else DictRead.as_string(loaded["stand_in_file"]) if light and filed.has("light") else ""
		var shadow_from: String = DictRead.as_string(loaded["stand_in_file"]) if shadow and filed.has("shadow") \
			else ""
		stand_in = ", light meshes %d triangles on %d parts%s, shadow stand-ins %d triangles on %d parts%s, %d ms" % [
			DictRead.as_int(built["light_triangles"]), DictRead.as_dict(built.get("light", {})).size(),
			" (from %s)" % light_from if not light_from.is_empty() else "",
			DictRead.as_int(built["shadow_triangles"]), DictRead.as_dict(built.get("shadow", {})).size(),
			" (from %s)" % shadow_from if not shadow_from.is_empty() else "",
			DictRead.as_int(built["stand_in_msec"])]
	var capped: String = " (capped body from %s)" % DictRead.as_string(loaded["stand_in_file"]) \
		if DictRead.as_bool(loaded.get("capped", false)) else ""
	print("hd model %s: %d parts%s, %d triangles%s, textures %s, %d ms%s"
		% [folder, DictRead.as_dict(loaded["meshes"]).size(), skinned,
		DictRead.as_int(loaded["triangles"]), capped,
		DictRead.as_string(loaded["textures"]),
		DictRead.as_int(loaded["msec"]), stand_in])
	_records_loaded += 1
	_load_msec += Time.get_ticks_msec() - started
	if Engine.has_meta(PROFILE_META):
		var prof: RefCounted = Engine.get_meta(PROFILE_META)
		prof.call("note_model", folder, loaded)
	return loaded


## [method stand_ins] through the instance's [class Share]: records whose meshes are the same (same glTF or capped
## body, same hidden parts -- *key*) and which ask for the same kinds get the very same stand-in meshes. An empty
## *key* (no sharing possible) builds them afresh.
func _stand_ins_shared(key: String, meshes: Dictionary[String, Mesh], light: bool, shadow: bool) -> Dictionary:
	if key.is_empty():
		return stand_ins(meshes, light, shadow)
	var full_key: String = "%s|%d|%d" % [key, int(light), int(shadow)]
	if _share.stand_in_sets.has(full_key):
		var again: Dictionary = _share.stand_in_sets[full_key].duplicate()
		again["stand_in_msec"] = 0
		return again
	var built: Dictionary = stand_ins(meshes, light, shadow)
	_share.stand_in_sets[full_key] = built.duplicate()
	return built


## Audit phase 3: how many records this instance has loaded (accepted) and the time they took, ms -- what a mission's
## preload asks to print ([method preload_line]).
func loaded_count() -> int:
	return _records_loaded


func loaded_msec() -> int:
	return _load_msec


## Audit phase 3: the one summary line of a preload: the records loaded since *records_before* (a [method
## loaded_count]) and *msec* the preload took (wall clock), with how many distinct pages and mesh sets the instance
## has built so far and how many requests the content addresses answered from what was there.
func preload_line(records_before: int, msec: int) -> String:
	return ("hd models preload: %d record(s) loaded in %d ms (%d in all), %d distinct page(s) uploaded (%d requests shared), "
		+ "%d glTF mesh set(s) built (%d shared), %d stand-in file(s) read (%d shared)") % [
		_records_loaded - records_before, msec, _records_loaded, _share.page_uploads, _share.page_hits,
		_share.glb_reads, _share.glb_hits, _share.file_reads, _share.file_hits]


## The fill light (see [constant FILL_ENERGY]), to be parented to the camera
## so it turns with it.
static func fill_light() -> DirectionalLight3D:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.name = String(FILL_NAME)
	light.light_cull_mask = LAYER
	light.light_energy = FILL_ENERGY
	light.light_specular = FILL_SPECULAR
	light.shadow_enabled = false
	light.rotation_degrees = Vector3(0.0, FILL_YAW, 0.0)
	return light


## Keep *body* -- a [CharismaBody] with light meshes -- on the current choice,
## and on every later one ([method follow]).
func watch(body: CharismaBody) -> void:
	_watched.append(weakref(body))
	body.show_light(light_shown)


## Once a frame (UnitsView.animate): the screen scale of the largest replaced
## body in *camera*'s view -- window pixels per metre at its depth -- decides
## between the light and the full meshes for every watched body ([method
## light_wanted]). Nothing in view, nothing changes.
##
## Sprint 59: what it reads from the scene tree -- the camera's frustum, view
## and focal, the window's height, each shown body's feet -- it reads here;
## what it decides from them is [method largest_scale] and [method
## follow_scale], so the suite (which runs before the tree exists) drives the
## same decision through real bodies.
func follow(camera: Camera3D) -> void:
	if camera == null or _watched.is_empty():
		return
	var viewport: Viewport = camera.get_viewport()
	var window: Window = viewport as Window
	var sub: SubViewport = viewport as SubViewport
	var height: int = window.size.y if window != null else sub.size.y if sub != null else 0
	var feet: PackedVector3Array = PackedVector3Array()
	var live: Array[WeakRef] = []
	for ref: WeakRef in _watched:
		var body: CharismaBody = ref.get_ref()
		if body == null:
			continue
		live.append(ref)
		if body.is_inside_tree() and body.is_visible_in_tree():
			feet.append(body.global_position)
	_watched = live
	# Camera3D.is_position_in_frustum is exactly "over no plane of get_frustum()".
	follow_scale(largest_scale(camera.get_frustum(), camera.global_transform.affine_inverse(),
		camera.get_camera_projection().y.y, height, camera.near, feet))


## The screen scale of the largest body in view ([method screen_scale]):
## *feet* are the bodies' positions, *planes* the camera's frustum, *view* the
## world-to-camera transform, *focal* the projection's y scale, *height* the
## window's, *near* the near plane. A body counts when its feet, its middle or
## its head (a figure is about a metre tall here) is inside every plane -- so
## one cut by the frame's edge still counts -- and it stands in front of the
## near plane. `-1` when none does.
static func largest_scale(planes: Array[Plane], view: Transform3D, focal: float, height: int,
		near: float, feet: PackedVector3Array) -> float:
	var largest: float = -1.0
	for at: Vector3 in feet:
		if not _in_frustum(planes, at) and not _in_frustum(planes, at + Vector3(0.0, 0.5, 0.0)) \
				and not _in_frustum(planes, at + Vector3(0.0, 1.0, 0.0)):
			continue
		var depth: float = -(view * at).z
		if depth > near:
			largest = maxf(largest, screen_scale(focal, height, depth))
	return largest


static func _in_frustum(planes: Array[Plane], at: Vector3) -> bool:
	for plane: Plane in planes:
		if plane.is_point_over(at):
			return false
	return true


## The switch itself: *largest* is [method largest_scale]'s answer (`< 0`:
## nothing in view, nothing changes); every watched body follows the choice.
func follow_scale(largest: float) -> void:
	if largest < 0.0:
		return
	var wanted: bool = light_wanted(largest, light_shown)
	if wanted == light_shown:
		return
	light_shown = wanted
	for ref: WeakRef in _watched:
		var body: CharismaBody = ref.get_ref()
		if body != null:
			body.show_light(wanted)


## Pixels per metre at *depth* in front of a camera whose projection's
## vertical scale is *focal* (`Projection.y.y`), on a view *height* pixels tall.
static func screen_scale(focal: float, height: int, depth: float) -> float:
	return 0.5 * focal * float(height) / depth


## Whether the light meshes are drawn when the largest body in view stands at
## *scale* (window pixels per metre) and *shown* says whether they are now.
static func light_wanted(scale: float, shown: bool) -> bool:
	if shown:
		return scale <= FULL_ABOVE
	return scale < LIGHT_BELOW


## The stand-ins of a model's parts (*meshes*: node name -> Mesh, null for a
## part drawn as nothing): `{"light": {name: ArrayMesh}, "shadow": {name:
## ArrayMesh}, "light_triangles", "shadow_triangles", "stand_in_msec"}`, each
## kind only when asked for. A part left out of one keeps its own mesh for it.
## Pure: nothing printed, nothing placed.
static func stand_ins(meshes: Dictionary[String, Mesh], light: bool,
		shadow: bool) -> Dictionary:
	_pe("hd.mesh")
	var started: int = Time.get_ticks_msec()
	var made: Dictionary = stand_in_arrays(meshes, light, shadow)
	var answer: Dictionary = {"light_triangles": 0, "shadow_triangles": 0}
	for kind: String in made:
		var set: Dictionary[String, Mesh] = {}
		var counted: int = 0
		var lists: Dictionary = DictRead.as_dict(made[kind])
		for name: String in lists:
			var surfaces: Array[Array] = []
			surfaces.assign(DictRead.as_array(lists[name]))
			var mesh: ArrayMesh = _mesh_of(surfaces)
			set[name] = mesh
			counted += triangles_of(mesh)
		answer[kind] = set
		answer[kind + "_triangles"] = counted
	answer["stand_in_msec"] = Time.get_ticks_msec() - started
	_pl()
	return answer


## [method stand_ins] before the meshes are made: `{"light": {name: [surface
## arrays, ...]}, "shadow": {...}}`, each kind only when asked for -- the very
## arrays each stand-in's surfaces are added from ([method _mesh_of]), which a
## stand-in file stores ([method stand_in_bytes], sprint 60).
static func stand_in_arrays(meshes: Dictionary[String, Mesh], light: bool,
		shadow: bool) -> Dictionary:
	var lights: Dictionary = {}
	var shadows: Dictionary = {}
	for name: String in meshes:
		var mesh: ArrayMesh = meshes[name] as ArrayMesh
		if mesh == null:
			continue
		# Read once for both (a surface's arrays are a copy each time).
		var surfaces: Array[Array] = _surfaces(mesh)
		if surfaces.is_empty():
			continue
		var full: int = triangles_of(mesh)
		if light:
			var lit: Array[Array] = _light_arrays(surfaces, full)
			if not lit.is_empty():
				lights[name] = lit
		if shadow:
			var cast: Array[Array] = _shadow_arrays(surfaces, full)
			if not cast.is_empty():
				shadows[name] = cast
	var answer: Dictionary = {}
	if light:
		answer["light"] = lights
	if shadow:
		answer["shadow"] = shadows
	return answer


## Audit phase 3: *meshes* (node name -> Mesh, null for a hidden part) as the stand-in file of a capped body holds
## them ([method stand_in_bytes]): `{"made": {"full": {name: [surface arrays]}, "light": {...}, "shadow": {...}},
## "problems", "full_triangles", "light_triangles", "shadow_triangles", "full_error", "light_error"}`.
##
## `full` is the body simplified to at most *body_limit* triangles in all ([method cap_parts]); `light` (when
## *want_light*) is that body simplified again to *light_limit* triangles in all, where a part it cannot shrink -- or
## that the cap leaves as it is -- is left out (the part keeps its full mesh, as everywhere); `shadow` (when
## *want_shadow*) is [method stand_in_arrays]' shadow stand-in of the capped parts. `light_triangles` counts what a
## small body draws in all (a part without a light mesh at its full count), which is what *light_limit* bounds.
## Pure and deterministic: the same meshes give the same arrays.
static func capped_body(meshes: Dictionary[String, Mesh], want_light: bool, want_shadow: bool,
		body_limit: int = BODY_TRIANGLES, light_limit: int = LIGHT_TRIANGLES) -> Dictionary:
	var problems: PackedStringArray = PackedStringArray()
	var parts: Dictionary = {}
	for name: String in meshes:
		var mesh: ArrayMesh = meshes[name] as ArrayMesh
		if mesh == null:
			continue
		var surfaces: Array[Array] = _surfaces(mesh)
		if surfaces.is_empty():
			problems.append("part %s is not indexed triangle surfaces" % name)
			continue
		parts[name] = surfaces
	if parts.is_empty() and problems.is_empty():
		problems.append("no part to cap")
	if not problems.is_empty():
		return {"problems": problems}
	var full: Dictionary = cap_parts(parts, body_limit)
	var full_problems: PackedStringArray = full["problems"]
	problems.append_array(full_problems)
	if not problems.is_empty():
		return {"problems": problems}
	var made: Dictionary = {"full": full["parts"]}
	var answer: Dictionary = {"problems": problems, "made": made, "full_triangles": full["triangles"],
		"full_error": full["error"], "full_cell": full["cell"], "full_spanning": full["spanning"], "light_cell": 0.0, "light_triangles": 0, "shadow_triangles": 0, "light_error": 0.0}
	var capped: Dictionary[String, Mesh] = {}
	for name: String in full["parts"]:
		var surfaces: Array[Array] = []
		surfaces.assign(DictRead.as_array(DictRead.as_dict(full["parts"])[name]))
		capped[name] = _mesh_of(surfaces)
	if want_light:
		var small: Dictionary = cap_parts(DictRead.as_dict(full["parts"]), light_limit)
		var small_problems: PackedStringArray = small["problems"]
		problems.append_array(small_problems)
		if not small_problems.is_empty():
			return {"problems": problems}
		var lights: Dictionary = {}
		var drawn: int = 0
		var shrunk: Dictionary = DictRead.as_dict(small["parts"])
		for name: String in shrunk:
			var surfaces: Array[Array] = []
			surfaces.assign(DictRead.as_array(shrunk[name]))
			var count: int = _triangles_of_surfaces(surfaces)
			drawn += count
			if count < triangles_of(capped[name] as ArrayMesh):
				lights[name] = surfaces
		made["light"] = lights
		answer["light_triangles"] = drawn
		answer["light_error"] = small["error"]
		answer["light_cell"] = small["cell"]
	if want_shadow:
		var shadows: Dictionary = DictRead.as_dict(stand_in_arrays(capped, false, true).get("shadow", {}))
		made["shadow"] = shadows
		var counted: int = 0
		for name: String in capped:
			counted += _triangles_of_surfaces(DictRead.as_array(shadows[name])) if shadows.has(name) \
				else triangles_of(capped[name] as ArrayMesh)
		answer["shadow_triangles"] = counted
	return answer


## *parts* (node name -> [surface arrays], indexed triangles) simplified to at most *limit* triangles in all: the
## smallest error bound at which the whole stays within the limit, found by bisection, so the cut falls on the
## surfaces that lose least, not evenly. `{"parts": {name: [arrays]}, "triangles", "error", "problems"}`; a body
## already within the limit comes back unchanged with error 0. A *limit* below one triangle is refused by name.
##
## Each surface is simplified as a welded copy ([class Welded]): vertices sharing a position are one, so the
## hard-surface models' flat-shaded creases and texture-island borders (one vertex set per face or island, which
## meshoptimizer treats as seams it will not collapse across: those models stay at a quarter of their triangles
## however large the error) no longer hold the count up. [method SurfaceTool.generate_lod] simplifies it (error
## relative to the surface's own size, never below [constant CAP_FLOOR_SHARE] of its triangles); each surviving
## triangle then takes its attributes from the original triangle it lies on ([method Welded.rebuild]), so the
## texture follows the island it is in and a crease keeps its normal. Every simplified surface comes back with its
## own vertices, every attribute kept. Pure and deterministic.
static func cap_parts(parts: Dictionary, limit: int, max_error: float = CAP_ERROR_MAX) -> Dictionary:
	var problems: PackedStringArray = PackedStringArray()
	if limit < 1:
		problems.append("cap_parts: the limit %d is not a triangle count" % limit)
		return {"problems": problems}
	var welds: Array[Welded] = []
	var names: Array[String] = []
	var total: int = 0
	for name: String in parts:
		var surfaces: Array[Array] = []
		surfaces.assign(DictRead.as_array(parts[name]))
		for arrays: Array in surfaces:
			total += _index_count(arrays) / 3
	if total <= limit:
		return {"parts": parts, "triangles": total, "error": 0.0, "cell": 0.0, "spanning": 0, "problems": problems}
	for name: String in parts:
		var surfaces: Array[Array] = []
		surfaces.assign(DictRead.as_array(parts[name]))
		for arrays: Array in surfaces:
			var weld: Welded = Welded.create(arrays, problems, name)
			if weld == null:
				return {"problems": problems}
			welds.append(weld)
			names.append(name)
	var low: float = 0.00001
	var high: float = max_error
	var cell: float = 0.0
	var clustered: Array[PackedInt32Array] = []
	if _count_at(welds, high) > limit:
		# A surface meshoptimizer will not take further (open and non-manifold shells keep their vertices): at the
		# bound it was given, its triangles are merged by a grid of cells, as coarse as the limit needs.
		var coarse: Array[PackedInt32Array] = []
		for weld: Welded in welds:
			coarse.append(_lod_of(weld, high))
		var cells_low: float = 0.0005
		var cells_high: float = 0.5
		if _cluster_count(welds, coarse, cells_high) > limit:
			problems.append("cap_parts: %d triangles do not go under %d at any error or cell size" % [total, limit])
			return {"problems": problems}
		while cells_high / cells_low > 1.01:
			var middle: float = sqrt(cells_low * cells_high)
			if _cluster_count(welds, coarse, middle) <= limit:
				cells_high = middle
			else:
				cells_low = middle
		cell = cells_high
		for index: int in welds.size():
			clustered.append(welds[index].clustered(coarse[index], cell))
	elif _count_at(welds, low) <= limit:
		high = low
	else:
		while high / low > 1.003:
			var middle: float = sqrt(low * high)
			if _count_at(welds, middle) <= limit:
				high = middle
			else:
				low = middle
	var out: Dictionary = {}
	var kept: int = 0
	var spanning: int = 0
	for index: int in welds.size():
		var pick: PackedInt32Array = clustered[index] if cell > 0.0 else _lod_of(welds[index], high)
		spanning += welds[index].spanning(pick)
		var compact: Array = welds[index].rebuild(pick)
		if compact.size() != Mesh.ARRAY_MAX:
			problems.append("cap_parts: part %s: a kept triangle has no original triangle around it" % names[index])
			return {"problems": problems}
		kept += _index_count(compact) / 3
		var list: Array = DictRead.as_array(out.get(names[index], []))
		list.append(compact)
		out[names[index]] = list
	return {"parts": out, "triangles": kept, "error": high, "cell": cell, "spanning": spanning, "problems": problems}


## The triangles the grid of [method Welded.clustered] with cells of *cell* keeps of the index lists *picks*.
static func _cluster_count(welds: Array[Welded], picks: Array[PackedInt32Array], cell: float) -> int:
	var count: int = 0
	for index: int in welds.size():
		count += welds[index].clustered(picks[index], cell).size() / 3
	return count


## The triangles [method cap_parts] would keep at *error* (the welded index lists only).
static func _count_at(welds: Array[Welded], error: float) -> int:
	var count: int = 0
	for weld: Welded in welds:
		count += _lod_of(weld, error).size() / 3
	return count


## One welded surface's index list at *error*; all its own triangles when nothing comes back (a collapsed surface).
static func _lod_of(weld: Welded, error: float) -> PackedInt32Array:
	var pick: PackedInt32Array = weld.tool.generate_lod(error, weld.floor_indices)
	return weld.indices if pick.is_empty() else pick


## One surface of [method cap_parts]: the original arrays, the welded copy ([member positions], [member indices]:
## vertices with the same position joined whatever their texture coordinates and normals -- `create`'s *seams* is
## false, so the welded surface has no UV seams and a simplified triangle may span two atlas islands --, triangles
## that collapse by it dropped), the
## [SurfaceTool] over it that [method SurfaceTool.generate_lod] reads, and the original triangles at each welded
## vertex that [method rebuild] searches.
class Welded extends RefCounted:
	var arrays: Array = []
	var weld: PackedInt32Array = PackedInt32Array()
	var positions: PackedVector3Array = PackedVector3Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var tool: SurfaceTool = null
	## The fewest indices a simplification of this surface keeps ([constant CAP_FLOOR_SHARE]).
	var floor_indices: int = 36
	## Start of each welded vertex's run in [member around], and the original triangles (by number) around it.
	var first: PackedInt32Array = PackedInt32Array()
	var around: PackedInt32Array = PackedInt32Array()

	## The welded copy of *surface* (one arrays list of indexed triangles), or null with the reason in *problems*.
	static func create(surface: Array, problems: PackedStringArray, name: String, seams: bool = false) -> Welded:
		var out: Welded = Welded.new()
		out.arrays = surface
		var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var original: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
		var uvs: PackedVector2Array = PackedVector2Array()
		if surface[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
			uvs = surface[Mesh.ARRAY_TEX_UV]
		if vertices.is_empty() or original.is_empty() or original.size() % 3 != 0:
			problems.append("cap_parts: part %s is not indexed triangle surfaces" % name)
			return null
		for slot: int in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1,
				Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			if typeof(surface[slot]) != TYPE_NIL:
				problems.append("cap_parts: part %s has a skin or custom data, which it does not simplify" % name)
				return null
		for vertex: int in vertices.size():
			if not vertices[vertex].is_finite():
				problems.append("cap_parts: part %s has a non-finite position (vertex %d)" % [name, vertex])
				return null
		if typeof(surface[Mesh.ARRAY_NORMAL]) == TYPE_PACKED_VECTOR3_ARRAY:
			var normals: PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
			for vertex: int in normals.size():
				if not normals[vertex].is_finite():
					problems.append("cap_parts: part %s has a non-finite normal (vertex %d)" % [name, vertex])
					return null
		if not uvs.is_empty() and uvs.size() != vertices.size():
			problems.append("cap_parts: part %s has %d texture coordinates for %d vertices" % [name, uvs.size(), vertices.size()])
			return null
		out.weld.resize(vertices.size())
		var seen: Dictionary = {}
		for vertex: int in vertices.size():
			var key: Array = [vertices[vertex], uvs[vertex] if seams and not uvs.is_empty() else Vector2.ZERO]
			if not seen.has(key):
				seen[key] = out.positions.size()
				out.positions.append(vertices[vertex])
			out.weld[vertex] = seen[key]
		for corner: int in range(0, original.size(), 3):
			var a: int = out.weld[original[corner]]
			var b: int = out.weld[original[corner + 1]]
			var c: int = out.weld[original[corner + 2]]
			if a != b and b != c and a != c:
				out.indices.append_array(PackedInt32Array([a, b, c]))
		if out.indices.is_empty():
			problems.append("cap_parts: part %s has no triangle left after joining its vertices" % name)
			return null
		var only_positions: Array = []
		only_positions.resize(Mesh.ARRAY_MAX)
		only_positions[Mesh.ARRAY_VERTEX] = out.positions
		only_positions[Mesh.ARRAY_INDEX] = out.indices
		out.tool = SurfaceTool.new()
		out.tool.create_from_arrays(only_positions)
		out.floor_indices = mini(out.indices.size(), 3 * maxi(CAP_FLOOR_TRIANGLES,
			int(out.indices.size() / 3 * CAP_FLOOR_SHARE)))
		var counts: PackedInt32Array = PackedInt32Array()
		counts.resize(out.positions.size() + 1)
		for corner: int in original.size():
			counts[out.weld[original[corner]] + 1] += 1
		for vertex: int in out.positions.size():
			counts[vertex + 1] += counts[vertex]
		out.first = counts.duplicate()
		out.around.resize(original.size())
		var fill: PackedInt32Array = counts.slice(0, out.positions.size())
		for corner: int in original.size():
			var welded: int = out.weld[original[corner]]
			out.around[fill[welded]] = corner / 3
			fill[welded] += 1
		return out

	## *pick* (welded triangles) with the vertices in one cell of a grid (cells of *cell* of the surface's longest side)
	## merged into the one nearest the cell's centre, and the triangles that fold by it dropped. A surface that
	## would vanish gets the next finer grid (half the cells) that leaves it a triangle, or is left as it is.
	func clustered(pick: PackedInt32Array, cell: float) -> PackedInt32Array:
		var size: float = cell
		for _attempt: int in 8:
			var out: PackedInt32Array = _clustered(pick, size)
			if not out.is_empty():
				return out
			size *= 0.5
		return pick

	func _clustered(pick: PackedInt32Array, cell: float) -> PackedInt32Array:
		var low: Vector3 = positions[0]
		var high: Vector3 = positions[0]
		for point: Vector3 in positions:
			low = low.min(point)
			high = high.max(point)
		var span: Vector3 = high - low
		var size: float = maxf(maxf(span.x, span.y), maxf(span.z, 1e-9)) * cell
		var chosen: Dictionary[Vector3i, int] = {}
		var closest: Dictionary[Vector3i, float] = {}
		var cell_of: Dictionary[int, Vector3i] = {}
		for id: int in pick:
			if cell_of.has(id):
				continue
			var key: Vector3i = Vector3i(((positions[id] - low) / size).floor())
			var centre: Vector3 = low + (Vector3(key) + Vector3(0.5, 0.5, 0.5)) * size
			var away: float = positions[id].distance_squared_to(centre)
			cell_of[id] = key
			if not chosen.has(key) or away < closest[key] or (away == closest[key] and id < chosen[key]):
				chosen[key] = id
				closest[key] = away
		var out: PackedInt32Array = PackedInt32Array()
		for corner: int in range(0, pick.size(), 3):
			var a: int = chosen[cell_of[pick[corner]]]
			var b: int = chosen[cell_of[pick[corner + 1]]]
			var c: int = chosen[cell_of[pick[corner + 2]]]
			if a != b and b != c and a != c:
				out.append_array(PackedInt32Array([a, b, c]))
		return out

	## The surface arrays of the triangles *pick* (welded indices): each takes its attributes from the original
	## triangle that lies on its plane around its corners (the best aligned, then the one sharing most corners),
	## a corner that is one of that triangle's own taking the vertex as it is, any other corner the attributes
	## interpolated on it. Vertices are joined where every attribute is the same.
	func rebuild(pick: PackedInt32Array) -> Array:
		var original: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var slots: Array[int] = []
		for slot: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV,
				Mesh.ARRAY_TEX_UV2]:
			if typeof(arrays[slot]) != TYPE_NIL:
				slots.append(slot)
		var out_vertices: PackedVector3Array = PackedVector3Array()
		var out_data: Dictionary = {}
		for slot: int in slots:
			out_data[slot] = []
		for corner: int in range(0, pick.size(), 3):
			var ids: PackedInt32Array = PackedInt32Array([pick[corner], pick[corner + 1], pick[corner + 2]])
			var normal: Vector3 = (positions[ids[1]] - positions[ids[0]]).cross(positions[ids[2]] - positions[ids[0]])
			normal = normal.normalized()
			var best: int = -1
			var best_score: float = -INF
			for id: int in ids:
				for run: int in range(first[id], first[id + 1]):
					var triangle: int = around[run]
					var o0: int = original[triangle * 3]
					var o1: int = original[triangle * 3 + 1]
					var o2: int = original[triangle * 3 + 2]
					var tn: Vector3 = (vertices[o1] - vertices[o0]).cross(vertices[o2] - vertices[o0]).normalized()
					var shared: int = 0
					for own: int in [weld[o0], weld[o1], weld[o2]]:
						shared += 1 if own in ids else 0
					var score: float = tn.dot(normal) + 0.5 * shared
					if best < 0 or score > best_score:
						best_score = score
						best = triangle
			if best < 0:
				# A welded vertex of a kept triangle always has an original triangle around it; an empty answer (the
				# caller refuses it by name) rather than a read outside the arrays if that ever fails.
				return []
			var o: PackedInt32Array = PackedInt32Array([original[best * 3], original[best * 3 + 1], original[best * 3 + 2]])
			for id: int in ids:
				var own: int = -1
				for k: int in 3:
					if weld[o[k]] == id:
						own = o[k]
				var point: Vector3 = positions[id]
				var weights: Vector3 = Vector3.ZERO
				if own < 0:
					weights = _barycentric(point, vertices[o[0]], vertices[o[1]], vertices[o[2]])
				out_vertices.append(point)
				for slot: int in slots:
					DictRead.as_array(out_data[slot]).append(_attribute(slot, own, o, weights))
		var made: Array = []
		made.resize(Mesh.ARRAY_MAX)
		made[Mesh.ARRAY_VERTEX] = out_vertices
		for slot: int in slots:
			made[slot] = _pack(slot, DictRead.as_array(out_data[slot]))
		var seq: PackedInt32Array = PackedInt32Array()
		seq.resize(out_vertices.size())
		for i: int in seq.size():
			seq[i] = i
		made[Mesh.ARRAY_INDEX] = seq
		var tidy: SurfaceTool = SurfaceTool.new()
		tidy.create_from_arrays(made)
		tidy.index()
		return tidy.commit_to_arrays()

	## How many of the triangles *pick* (welded indices) span texture islands: no island of the original surface
	## touches all three corners. An island is a connected set of original triangles joined where vertices have the
	## same position and the same texture coordinates (normal creases do not split it). Such a triangle takes its
	## texture from one island ([method rebuild]) while part of what it covers belongs to another. For the measure
	## in the notes and the tests; a surface without texture coordinates has one island.
	func spanning(pick: PackedInt32Array) -> int:
		var uvs: PackedVector2Array = PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
			uvs = arrays[Mesh.ARRAY_TEX_UV]
		if uvs.is_empty():
			return 0
		var original: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var joined: PackedInt32Array = PackedInt32Array()
		joined.resize(vertices.size())
		var seen: Dictionary = {}
		for vertex: int in vertices.size():
			var key: Array = [vertices[vertex], uvs[vertex]]
			if not seen.has(key):
				seen[key] = seen.size()
			joined[vertex] = seen[key]
		var parent: PackedInt32Array = PackedInt32Array()
		parent.resize(seen.size())
		for v: int in seen.size():
			parent[v] = v
		for corner: int in range(0, original.size(), 3):
			for k: int in [1, 2]:
				var ra: int = _root(parent, joined[original[corner]])
				var rb: int = _root(parent, joined[original[corner + k]])
				if ra != rb:
					parent[maxi(ra, rb)] = mini(ra, rb)
		var island_of: PackedInt32Array = PackedInt32Array()
		island_of.resize(original.size() / 3)
		for triangle: int in island_of.size():
			island_of[triangle] = _root(parent, joined[original[triangle * 3]])
		var count: int = 0
		for corner: int in range(0, pick.size(), 3):
			var shared: bool = false
			for run: int in range(first[pick[corner]], first[pick[corner] + 1]):
				var island: int = island_of[around[run]]
				if _touches(pick[corner + 1], island, island_of) and _touches(pick[corner + 2], island, island_of):
					shared = true
					break
			count += 0 if shared else 1
		return count

	static func _root(parent: PackedInt32Array, vertex: int) -> int:
		var at: int = vertex
		while parent[at] != at:
			parent[at] = parent[parent[at]]
			at = parent[at]
		return at

	## Whether an original triangle of *island* is around the welded vertex *id* (*island_of*: island per triangle).
	func _touches(id: int, island: int, island_of: PackedInt32Array) -> bool:
		for run: int in range(first[id], first[id + 1]):
			if island_of[around[run]] == island:
				return true
		return false

	## The clamped barycentric coordinates of *p* on the triangle (a, b, c) projected on its plane.
	static func _barycentric(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
		var v0: Vector3 = b - a
		var v1: Vector3 = c - a
		var v2: Vector3 = p - a
		var d00: float = v0.dot(v0)
		var d01: float = v0.dot(v1)
		var d11: float = v1.dot(v1)
		var d20: float = v2.dot(v0)
		var d21: float = v2.dot(v1)
		var denominator: float = d00 * d11 - d01 * d01
		if absf(denominator) < 1e-20:
			return Vector3(1.0, 0.0, 0.0)
		var v: float = (d11 * d20 - d01 * d21) / denominator
		var w: float = (d00 * d21 - d01 * d20) / denominator
		var u: float = 1.0 - v - w
		var clamped: Vector3 = Vector3(maxf(u, 0.0), maxf(v, 0.0), maxf(w, 0.0))
		var sum: float = clamped.x + clamped.y + clamped.z
		return clamped / sum if sum > 0.0 else Vector3(1.0, 0.0, 0.0)

	## Slot *slot* at the original vertex *own* (when >= 0) or interpolated over the vertices *o* with *weights*.
	func _attribute(slot: int, own: int, o: PackedInt32Array, weights: Vector3) -> Variant:
		match slot:
			Mesh.ARRAY_NORMAL:
				var normals: PackedVector3Array = arrays[slot]
				if own >= 0:
					return normals[own]
				return (normals[o[0]] * weights.x + normals[o[1]] * weights.y + normals[o[2]] * weights.z).normalized()
			Mesh.ARRAY_TANGENT:
				var tangents: PackedFloat32Array = arrays[slot]
				if own >= 0:
					return Vector4(tangents[own * 4], tangents[own * 4 + 1], tangents[own * 4 + 2], tangents[own * 4 + 3])
				var mixed: Vector3 = Vector3.ZERO
				for k: int in 3:
					mixed += Vector3(tangents[o[k] * 4], tangents[o[k] * 4 + 1], tangents[o[k] * 4 + 2]) * weights[k]
				mixed = mixed.normalized()
				return Vector4(mixed.x, mixed.y, mixed.z, tangents[o[0] * 4 + 3])
			Mesh.ARRAY_COLOR:
				var colors: PackedColorArray = arrays[slot]
				if own >= 0:
					return colors[own]
				return colors[o[0]] * weights.x + colors[o[1]] * weights.y + colors[o[2]] * weights.z
		var uvs: PackedVector2Array = arrays[slot]
		if own >= 0:
			return uvs[own]
		return uvs[o[0]] * weights.x + uvs[o[1]] * weights.y + uvs[o[2]] * weights.z

	static func _pack(slot: int, values: Array) -> Variant:
		match slot:
			Mesh.ARRAY_NORMAL:
				return PackedVector3Array(values)
			Mesh.ARRAY_TANGENT:
				var floats: PackedFloat32Array = PackedFloat32Array()
				for value: Vector4 in values:
					floats.append_array(PackedFloat32Array([value.x, value.y, value.z, value.w]))
				return floats
			Mesh.ARRAY_COLOR:
				return PackedColorArray(values)
		return PackedVector2Array(values)


static func _index_count(arrays: Array) -> int:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	return indices.size()


static func _triangles_of_surfaces(surfaces: Array) -> int:
	var count: int = 0
	for arrays: Variant in surfaces:
		count += _index_count(DictRead.as_array(arrays)) / 3
	return count


## A mesh of indexed-triangle surfaces added from *surfaces* (one arrays list
## each), or null when there is none.
static func _mesh_of(surfaces: Array[Array]) -> ArrayMesh:
	if surfaces.is_empty():
		return null
	var out: ArrayMesh = ArrayMesh.new()
	for arrays: Array in surfaces:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## *mesh* with fewer triangles over its own vertices ([constant LIGHT_SHARE],
## [constant LIGHT_ERROR]), the vertices kept exactly as they are (every seam,
## hard edge and UV as authored). Null when nothing is gained ([constant
## KEEP_AT_MOST]) or a surface is not indexed triangles.
static func light_mesh(mesh: ArrayMesh) -> ArrayMesh:
	var surfaces: Array[Array] = _surfaces(mesh)
	return null if surfaces.is_empty() else _mesh_of(_light_arrays(surfaces, triangles_of(mesh)))


## *mesh*'s shadow stand-in: positions alone, welded (a vertex split for a UV
## or normal seam is one point again), then simplified towards [constant
## PROXY_SHARE] of the triangles within [constant PROXY_ERROR] ([method
## _simplified]). Same winding, same frame. Null when nothing is gained or a
## surface is not indexed triangles.
static func shadow_mesh(mesh: ArrayMesh) -> ArrayMesh:
	var surfaces: Array[Array] = _surfaces(mesh)
	return null if surfaces.is_empty() else _mesh_of(_shadow_arrays(surfaces, triangles_of(mesh)))


## Every surface's arrays, or none when one is not indexed triangles.
static func _surfaces(mesh: ArrayMesh) -> Array[Array]:
	var surfaces: Array[Array] = []
	for surface: int in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES \
				or mesh.surface_get_array_index_len(surface) == 0:
			return []
		surfaces.append(mesh.surface_get_arrays(surface))
	return surfaces


## [method light_mesh]'s surface arrays from the surfaces' arrays (left as
## they are) and the mesh's *full* triangle count; none when nothing is gained.
static func _light_arrays(surfaces: Array[Array], full_triangles: int) -> Array[Array]:
	var out: Array[Array] = []
	var kept: int = 0
	for surface: int in surfaces.size():
		var arrays: Array = surfaces[surface].duplicate()
		var pick: PackedInt32Array = _simplified(arrays, LIGHT_SHARE, LIGHT_ERROR)
		kept += pick.size()
		arrays[Mesh.ARRAY_INDEX] = pick
		# Only the vertices the level uses: a round trip through SurfaceTool
		# drops the rest and joins nothing that differs in any attribute.
		var tool: SurfaceTool = SurfaceTool.new()
		tool.create_from_arrays(arrays)
		tool.deindex()
		tool.index()
		out.append(tool.commit_to_arrays())
	if kept > KEEP_AT_MOST * 3 * full_triangles:
		return []
	return out


## [method shadow_mesh]'s surface arrays from the surfaces' arrays (left as
## they are) and the mesh's *full* triangle count; none when nothing is gained.
static func _shadow_arrays(surfaces: Array[Array], full_triangles: int) -> Array[Array]:
	var welded: Array[Array] = []
	for arrays: Array in surfaces:
		var bare: Array = []
		bare.resize(Mesh.ARRAY_MAX)
		bare[Mesh.ARRAY_VERTEX] = arrays[Mesh.ARRAY_VERTEX]
		bare[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
		var weld: SurfaceTool = SurfaceTool.new()
		weld.create_from_arrays(bare)
		weld.deindex()
		weld.index()
		welded.append(weld.commit_to_arrays())
	var out: Array[Array] = []
	var kept: int = 0
	for surface: int in welded.size():
		var arrays: Array = welded[surface]
		var pick: PackedInt32Array = _simplified(arrays, PROXY_SHARE, PROXY_ERROR)
		kept += pick.size()
		arrays[Mesh.ARRAY_INDEX] = pick
		out.append(arrays)
	if kept > KEEP_AT_MOST * 3 * full_triangles:
		return []
	return out


## How many triangles *mesh* draws (its surfaces' index lists).
static func triangles_of(mesh: ArrayMesh) -> int:
	var count: int = 0
	for surface: int in mesh.get_surface_count():
		count += mesh.surface_get_array_index_len(surface) / 3
	return count


## A surface's (*arrays*) index list simplified towards *share* of its
## triangles, stopping where going further would move the surface by more
## than *error* of its size (SurfaceTool.generate_lod: meshoptimizer on the
## indexed surface, every attribute seam and open border kept); the full list
## when nothing comes back.
static func _simplified(arrays: Array, share: float, error: float) -> PackedInt32Array:
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool: SurfaceTool = SurfaceTool.new()
	tool.create_from_arrays(arrays)
	var pick: PackedInt32Array = tool.generate_lod(error, maxi(3, int(full.size() * share) / 3 * 3))
	return full if pick.is_empty() else pick


## Read and check one model's record, meshes and textures -- pure, nothing
## printed, so the suite can walk every refusal. Answers `{"problems":
## PackedStringArray}` plus, when that is empty, `meshes`, `material`,
## `triangles`, `textures` (a summary) and `msec`.
##
## *bones* are every bone of the model in node-name form, which a /2 record's
## skin joints are checked against. *folder* is the record's folder under
## *dir*: *model* itself (the default) or a variant `<model>@<tag>`, which
## must carry a unit rule ([constant UNITS_FIELD]). *share* (an instance's [class Share]; a fresh one when null)
## lets records with identical files share the pages and meshes built from them.
static func load_model(dir: String, model: String,
		parts: PackedStringArray,
		bones: PackedStringArray = PackedStringArray(), folder: String = "", share: Share = null) -> Dictionary:
	_pe("hd.other")
	var answer: Dictionary = _load_model(dir, model, parts, bones, folder, share)
	_pl()
	return answer


## [method load_model]'s body (W1b: split off so the profile can time the part no leaf phase names).
static func _load_model(dir: String, model: String,
		parts: PackedStringArray,
		bones: PackedStringArray = PackedStringArray(), folder: String = "", share: Share = null) -> Dictionary:
	var started: int = Time.get_ticks_msec()
	if share == null:
		share = Share.new()
	var problems: PackedStringArray = PackedStringArray()
	if folder.is_empty():
		folder = model
	var at: String = dir.path_join(folder)
	# A [JSON] of its own rather than CacheLoader.read_json: the reason is
	# reported with the refusal, not printed as an engine error.
	var json: JSON = JSON.new()
	var record_text: String = _read_text(at.path_join(RECORD_NAME))
	_pe("hd.parse")
	var parsed: Error = json.parse(record_text)
	_pl()
	if parsed != OK or typeof(json.data) != TYPE_DICTIONARY:
		problems.append("%s does not parse as a JSON object (line %d: %s)"
			% [RECORD_NAME, json.get_error_line(), json.get_error_message()])
		return {"problems": problems}
	var record: Dictionary = DictRead.as_dict(json.data)
	var schema: String = _text(record, "schema")
	var skinned: bool = schema == SCHEMA_SKINNED
	if schema != SCHEMA and not skinned:
		problems.append("schema is not %s or %s" % [SCHEMA, SCHEMA_SKINNED])
	if _text(record, "model") != model:
		problems.append("model is '%s', the folder is %s"
			% [_text(record, "model"), folder])
	var rule: Array = unit_rule(record, problems)
	if folder != model:
		if not folder.begins_with(model + VARIANT_MARK) or folder.length() == model.length() + 1:
			problems.append("the folder %s is not %s%s<tag>" % [folder, model, VARIANT_MARK])
		elif not record.has(UNITS_FIELD):
			problems.append("a variant record needs %s" % UNITS_FIELD)
	if _text(record, "source").is_empty():
		problems.append("no source")
	var limit: int = DEFAULT_MAX_TEXTURE
	if record.has("max_texture_size"):
		var asked: Variant = record["max_texture_size"]
		var whole: bool = typeof(asked) == TYPE_FLOAT \
			and DictRead.as_float(asked) == floorf(DictRead.as_float(asked))
		limit = int(DictRead.as_float(asked)) if whole else -1
		if limit < MIN_TEXTURE or limit > MAX_TEXTURE:
			problems.append("max_texture_size is not a whole number in %d..%d"
				% [MIN_TEXTURE, MAX_TEXTURE])
	if record.has(PAINT_FIELD) and typeof(record[PAINT_FIELD]) != TYPE_BOOL:
		problems.append("%s is not true or false" % PAINT_FIELD)
	if record.has(STAND_IN_FIELD) and typeof(record[STAND_IN_FIELD]) != TYPE_BOOL:
		problems.append("%s is not true or false" % STAND_IN_FIELD)
	# Sprint 59: the light meshes may also come from a file beside the record.
	var light_file: String = _text(record, LIGHT_FIELD)
	if record.has(LIGHT_FIELD) and typeof(record[LIGHT_FIELD]) != TYPE_BOOL and light_file.is_empty():
		problems.append("%s is not true, false or a file name" % LIGHT_FIELD)
	elif not light_file.is_empty() and not FileAccess.file_exists(at.path_join(light_file)):
		problems.append("%s: no file %s" % [LIGHT_FIELD, light_file])
	# Sprint 60: the stand-ins prebuilt in a file beside the record.
	var stand_in_file: String = _text(record, STAND_IN_FILE_FIELD)
	# Audit phase 3: the file is read first, for it may hold the capped body ("Capped bodies" in the header), which
	# stands in for the meshes file.
	var stand_in_data: Dictionary = {}
	if record.has(STAND_IN_FILE_FIELD) and stand_in_file.is_empty():
		problems.append("%s is not a file name" % STAND_IN_FILE_FIELD)
	elif not stand_in_file.is_empty() and not FileAccess.file_exists(at.path_join(stand_in_file)):
		problems.append("%s: no file %s" % [STAND_IN_FILE_FIELD, stand_in_file])
	elif not stand_in_file.is_empty():
		stand_in_data = _stand_in_file_data(at.path_join(stand_in_file), problems, share)
	var capped: bool = DictRead.as_dict(stand_in_data.get("kinds", {})).has("full")
	if record.has(STAND_IN_MESHES_FIELD) and stand_in_file.is_empty():
		problems.append("%s needs %s" % [STAND_IN_MESHES_FIELD, STAND_IN_FILE_FIELD])
	elif record.has(STAND_IN_MESHES_FIELD) and not capped and not stand_in_data.is_empty():
		problems.append("%s needs a stand-in file with the full kind" % STAND_IN_MESHES_FIELD)
	if not stand_in_file.is_empty() and problems.is_empty() and not capped and _text(record, "meshes").is_empty():
		# The stand-ins stand for the rigid parts, and the file is tied to their meshes file.
		problems.append("%s needs meshes" % STAND_IN_FILE_FIELD)
	var maps: Dictionary = DictRead.as_dict(record["textures"]) \
		if typeof(record.get("textures")) == TYPE_DICTIONARY else {}
	var map_paths: Dictionary[String, String] = {}
	# Sprint 99: a map given as a shared page plus a patch ("Shared pages" above).
	var shared_maps: Dictionary[String, Dictionary] = {}
	for key: String in REQUIRED_MAPS + OPTIONAL_MAPS:
		if typeof(maps.get(key)) == TYPE_DICTIONARY:
			var shared: Dictionary = shared_page_entry(dir, at, key, DictRead.as_dict(maps[key]), problems)
			if not shared.is_empty():
				shared_maps[key] = shared
			continue
		var file: String = _text(maps, key)
		if file.is_empty():
			if REQUIRED_MAPS.has(key):
				problems.append("textures.%s is not named" % key)
		elif file.contains("\\") or file.is_absolute_path():
			problems.append("textures.%s: %s is not a relative path with / (from the record's folder)" % [key, file])
		elif not at.path_join(file).simplify_path().begins_with(dir.simplify_path().trim_suffix("/") + "/"):
			problems.append("textures.%s: %s is outside the models folder" % [key, file])
		elif not FileAccess.file_exists(at.path_join(file)):
			problems.append("textures.%s: no file %s" % [key, file])
		else:
			# A page may be shared by reference ("../pages/<sha256>.dds"): one file, one upload ([method _read_page]).
			map_paths[key] = at.path_join(file).simplify_path()
	var mesh_file: String = _text(record, "meshes")
	# A /2 record may leave the rigid parts out; one that names them is checked
	# like a /1. A record whose stand-in file holds the capped body may leave them out too (audit phase 3), but if it
	# names the key it names a file.
	if mesh_file.is_empty():
		if (not skinned and not capped) or record.has("meshes"):
			problems.append("meshes is not named")
	elif not FileAccess.file_exists(at.path_join(mesh_file)):
		problems.append("meshes: no file %s" % mesh_file)
	if capped and skinned:
		problems.append("%s holds a capped body and the record is skinned (%s)" % [stand_in_file, SCHEMA_SKINNED])
	var skin_file: String = _text(record, "skin")
	if not skinned:
		if record.has("skin"):
			problems.append("skin needs %s" % SCHEMA_SKINNED)
	elif skin_file.is_empty():
		problems.append("skin is not named")
	elif not FileAccess.file_exists(at.path_join(skin_file)):
		problems.append("skin: no file %s" % skin_file)
	if not problems.is_empty():
		return {"problems": problems}

	var meshes: Dictionary[String, Mesh] = {}
	var mesh_key: String = ""
	var glb_sha: String = ""
	if capped:
		# The capped body replaces the glTF's geometry: that file is not read (so not uploaded), only checked against
		# the file it was made from when the record still names it.
		var made_from: String = DictRead.as_string(stand_in_data.get("meshes_sha256", ""))
		if not mesh_file.is_empty() and made_from != _sha256(at.path_join(mesh_file)):
			problems.append("%s was made for another %s" % [stand_in_file, mesh_file])
		# The record (written by the converter) and the file name the same glTF.
		var recorded: String = _text(record, STAND_IN_MESHES_FIELD)
		if record.has(STAND_IN_MESHES_FIELD) and recorded.is_empty():
			problems.append("%s is not a sha256" % STAND_IN_MESHES_FIELD)
		elif not recorded.is_empty() and made_from != recorded:
			problems.append("%s was made for another glTF than the record's %s says" % [stand_in_file, STAND_IN_MESHES_FIELD])
		elif recorded.is_empty() and mesh_file.is_empty() and not made_from.is_empty():
			problems.append("%s was made for a glTF (%s) and the record has no %s" % [stand_in_file, made_from.left(12), STAND_IN_MESHES_FIELD])
		var full: Dictionary = DictRead.as_dict(DictRead.as_dict(stand_in_data["kinds"])["full"])
		for name: String in full:
			meshes[name] = full[name]
		mesh_key = "full|" + DictRead.as_string(stand_in_data["sha256"])
	elif not mesh_file.is_empty():
		glb_sha = _sha256(at.path_join(mesh_file))
		meshes = _read_meshes_shared(at.path_join(mesh_file), glb_sha, problems, share)
		mesh_key = "glb|" + glb_sha
	# The file the parts are named in, for the messages below.
	var body_file: String = stand_in_file if capped else mesh_file
	var skin: Dictionary = {}
	if skinned:
		skin = _read_skin(at.path_join(skin_file), model, bones, problems)
	for name: String in meshes:
		if not parts.has(name):
			problems.append("%s has a part %s the body does not draw"
				% [body_file, name])
	var hidden: Array = DictRead.as_array(record["hidden"]) \
		if typeof(record.get("hidden")) == TYPE_ARRAY else []
	if record.has("hidden") and typeof(record["hidden"]) != TYPE_ARRAY:
		problems.append("hidden is not a list")
	for entry: Variant in hidden:
		var name: String = DictRead.as_string(entry) \
			if typeof(entry) == TYPE_STRING else ""
		if not parts.has(name):
			problems.append("hidden names '%s', not a part the body draws"
				% str(entry))
		elif meshes.has(name):
			problems.append("%s is both hidden and in %s" % [name, body_file])
		else:
			# The node stays -- it is posed, and part_position reads it -- and
			# draws nothing.
			meshes[name] = null
	var weighted: PackedStringArray = PackedStringArray()
	if skin.get("weighted") is PackedStringArray:
		weighted = skin["weighted"]
	for part: String in parts:
		if not meshes.has(part):
			if weighted.has(part):
				# The skin covers it; the node stays, posed, and draws nothing.
				meshes[part] = null
			elif skinned:
				problems.append(("part %s is in neither meshes nor hidden, and %s "
					+ "weights no vertex to it") % [part, skin_file])
			else:
				problems.append("%s has no part %s and hidden does not name it"
					% [body_file, part])
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(SHADER) as Shader
	if model == "PC_003":
		material.set_meta(CLOAK_META, true)
	if material.shader == null:
		problems.append("%s does not load" % SHADER)
	material.set_shader_parameter(&"ambient", Vector3(AMBIENT, AMBIENT, AMBIENT))
	var paint: Variant = record.get(PAINT_FIELD, false)
	if typeof(paint) == TYPE_BOOL and paint:
		material.set_meta(PAINT_META, true)
	var summary: PackedStringArray = PackedStringArray()
	for key: String in REQUIRED_MAPS + OPTIONAL_MAPS:
		var page: ImageTexture = null
		if map_paths.has(key):
			page = _read_page(map_paths[key], limit, key, problems, summary, share)
		elif shared_maps.has(key):
			page = _read_shared_page(shared_maps[key], limit, key, problems, summary, share)
		if page != null:
			material.set_shader_parameter(StringName(key + "_map"), page)
	if not problems.is_empty():
		return {"problems": problems}
	var triangles: int = 0
	for name: String in meshes:
		var mesh: ArrayMesh = meshes[name] as ArrayMesh
		if mesh == null:
			continue
		for surface: int in mesh.get_surface_count():
			triangles += mesh.surface_get_array_index_len(surface) / 3
	var light_meshes: Dictionary[String, Mesh] = {}
	if not light_file.is_empty():
		light_meshes = _read_light(at.path_join(light_file), meshes, problems)
	var filed: Dictionary = {}
	if not stand_in_file.is_empty():
		filed = _stand_in_sets_for(stand_in_file, stand_in_data, meshes, mesh_file, glb_sha, problems)
		# The file holds each kind the record turns on, and the light meshes come from one place only.
		if is_same(record.get(STAND_IN_FIELD, false), true) and not filed.has("shadow"):
			problems.append("%s holds no shadow stand-ins and %s is true" % [stand_in_file, STAND_IN_FIELD])
		if is_same(record.get(LIGHT_FIELD, false), true) and not filed.has("light"):
			problems.append("%s holds no light meshes and %s is true" % [stand_in_file, LIGHT_FIELD])
		if not light_file.is_empty() and filed.has("light"):
			problems.append("%s holds light meshes and %s names %s" % [stand_in_file, LIGHT_FIELD, light_file])
	if not problems.is_empty():
		return {"problems": problems}
	var answer: Dictionary = {"problems": problems, "meshes": meshes,
		"material": material, "triangles": triangles,
		"textures": ", ".join(summary), "msec": 0,
		"stand_ins": is_same(record.get(STAND_IN_FIELD, false), true),
		"light_meshes": is_same(record.get(LIGHT_FIELD, false), true) or not light_file.is_empty(),
		"units": rule, "capped": capped}
	if not mesh_key.is_empty():
		# What the stand-ins of this record are a function of: the meshes, and which of them are drawn as nothing.
		var hidden_parts: PackedStringArray = PackedStringArray()
		for name: String in meshes:
			if meshes[name] == null:
				hidden_parts.append(name)
		hidden_parts.sort()
		answer["mesh_key"] = mesh_key + "|" + ",".join(hidden_parts)
	if not light_file.is_empty():
		answer["light_file"] = light_file
		answer["light_file_meshes"] = light_meshes
	if not stand_in_file.is_empty():
		answer["stand_in_file"] = stand_in_file
		answer["stand_in_file_meshes"] = filed
	if skinned:
		var skin_mesh: ArrayMesh = skin["mesh"]
		for surface: int in skin_mesh.get_surface_count():
			triangles += skin_mesh.surface_get_array_index_len(surface) / 3
		answer["triangles"] = triangles
		answer["skin"] = skin
	answer["msec"] = Time.get_ticks_msec() - started
	return answer


## The one skinned mesh of a /2 record's glTF, as `{"mesh": ArrayMesh, "skin":
## Skin, "joints": PackedStringArray}` -- the skin a fresh one, named binds in
## joint order, the glTF's own bind poses untouched. Every joint must be a bone
## of the model (*bones*, node-name form) and bound once. Embedded images are
## discarded unread, as for the rigid parts.
static func _read_skin(path: String, model: String, bones: PackedStringArray,
		problems: PackedStringArray) -> Dictionary:
	var file: String = path.get_file()
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES
	_pe("hd.parse")
	var appended: Error = document.append_from_file(path, state)
	_pl()
	if appended != OK:
		problems.append("%s does not load as glTF" % file)
		return {}
	_pe("hd.gltf_scene")
	var scene: Node = document.generate_scene(state)
	_pl()
	if scene == null:
		problems.append("%s holds no scene" % file)
		return {}
	var found: Array[MeshInstance3D] = []
	var pending: Array[Node] = [scene]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		pending.append_array(node.get_children())
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance != null and instance.mesh != null and instance.skin != null:
			found.append(instance)
	var answer: Dictionary = {}
	if found.is_empty():
		problems.append("%s holds no skinned mesh" % file)
	elif found.size() > 1:
		problems.append("%s holds %d skinned meshes" % [file, found.size()])
	else:
		answer = _skin_of(found[0], file, model, bones, problems)
	scene.free()
	return answer


## [method _read_skin]'s checks on the one skinned instance (still in its scene,
## for the skeleton that names an unnamed bind's bone).
static func _skin_of(instance: MeshInstance3D, file: String, model: String,
		bones: PackedStringArray, problems: PackedStringArray) -> Dictionary:
	var mesh: ArrayMesh = instance.mesh as ArrayMesh
	var source: Skin = instance.skin
	var skeleton: Skeleton3D = instance.get_node_or_null(instance.skeleton) \
		as Skeleton3D
	if mesh == null:
		problems.append("%s: the skinned mesh is not an ArrayMesh" % file)
		return {}
	var skin: Skin = Skin.new()
	var joints: PackedStringArray = PackedStringArray()
	for bind: int in source.get_bind_count():
		var joint: String = String(source.get_bind_name(bind))
		if joint.is_empty() and skeleton != null:
			joint = skeleton.get_bone_name(source.get_bind_bone(bind))
		if not bones.has(joint):
			problems.append("%s: joint '%s' is not a bone of %s" % [file, joint, model])
		elif bones.count(joint) > 1:
			# Two bones that read the same once "." is "_" (CharismaBody's
			# node names): the joint could follow either.
			problems.append("%s: joint '%s' names %d bones of %s"
				% [file, joint, bones.count(joint), model])
		elif joint.contains(":") or joint.contains("/"):
			# Skeleton3D refuses such a bone name, and the joint indices would
			# drift from the binds.
			problems.append("%s: joint '%s' is not a valid bone name" % [file, joint])
		elif joints.has(joint):
			problems.append("%s: joint '%s' is bound twice" % [file, joint])
		joints.append(joint)
		skin.add_named_bind(joint, source.get_bind_pose(bind))
	# Every surface skinned, every vertex weighted, every influence on a bind:
	# a surface without weights, or a vertex whose weights are all zero, is
	# drawn at the skeleton's origin; an index past the binds names no joint.
	var used: Dictionary[int, bool] = {}
	for surface: int in mesh.get_surface_count():
		var format: int = mesh.surface_get_format(surface)
		if format & Mesh.ARRAY_FORMAT_BONES == 0 \
				or format & Mesh.ARRAY_FORMAT_WEIGHTS == 0:
			problems.append("%s: surface %d has no bones or weights" % [file, surface])
			continue
		var arrays: Array = mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per: int = 8 if format & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS else 4
		var unweighted: int = 0
		var beyond: int = 0
		for vertex: int in weights.size() / per:
			var total: float = 0.0
			var invalid: bool = false
			for slot: int in range(vertex * per, vertex * per + per):
				if is_nan(weights[slot]) or is_inf(weights[slot]):
					invalid = true
					continue
				if weights[slot] <= 0.0:
					continue
				total += weights[slot]
				if indices[slot] < 0 or indices[slot] >= joints.size():
					beyond += 1
				else:
					used[indices[slot]] = true
			if invalid or total <= 0.0:
				unweighted += 1
		if beyond > 0:
			problems.append("%s: surface %d has %d influences on joints past the %d bound"
				% [file, surface, beyond, joints.size()])
		if unweighted > 0:
			problems.append("%s: surface %d has %d vertices with no weight"
				% [file, surface, unweighted])
	var weighted: PackedStringArray = PackedStringArray()
	for index: int in used:
		weighted.append(joints[index])
	return {"mesh": mesh, "skin": skin, "joints": joints, "weighted": weighted}


## A record's prebuilt light meshes (`"xxi_light_meshes": "<file>"`): the
## glTF's mesh nodes read as [method _read_meshes] reads the full ones, each
## named as a part of *meshes* that is drawn (not hidden).
static func _read_light(path: String, meshes: Dictionary[String, Mesh],
		problems: PackedStringArray) -> Dictionary[String, Mesh]:
	var light: Dictionary[String, Mesh] = _read_meshes(path, problems)
	if light.is_empty():
		# Never a silent fall back to the simplified meshes.
		problems.append("%s holds no light part" % path.get_file())
	for name: String in light:
		if not meshes.has(name) or meshes[name] == null:
			problems.append("%s has a light part %s with no full mesh" % [path.get_file(), name])
		elif light[name] is not ArrayMesh:
			problems.append("%s: light part %s is not an ArrayMesh" % [path.get_file(), name])
	return light


## A stand-in file's bytes (sprint 60, `"xxi_stand_in_file"`): *made* as [method
## stand_in_arrays] answers it for the record's meshes, which *meshes_sha256*
## (the meshes file's) ties it to. See [constant STAND_IN_MAGIC].
static func stand_in_bytes(made: Dictionary, meshes_sha256: String) -> PackedByteArray:
	# Schema 2 only for a file that holds the capped body, so every other file stays byte for byte what it was.
	var payload: Dictionary = {"schema": STAND_IN_SCHEMA_CAPPED if made.has("full") else STAND_IN_SCHEMA,
		"meshes_sha256": meshes_sha256}
	for kind: String in STAND_IN_KINDS:
		if made.has(kind):
			payload[kind] = made[kind]
	var raw: PackedByteArray = var_to_bytes(payload)
	var out: PackedByteArray = STAND_IN_MAGIC.to_ascii_buffer()
	var size: PackedByteArray = PackedByteArray()
	size.resize(4)
	size.encode_u32(0, raw.size())
	out.append_array(size)
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## A record's prebuilt stand-ins (`"xxi_stand_in_file"`, [method stand_in_bytes]) as `{"light": {name: ArrayMesh},
## "shadow": {...}}`, each kind the file holds: its surfaces added from the stored arrays exactly as [method
## stand_ins] adds the ones it builds, so they draw the same. The file must have been made for the meshes file at
## *mesh_path* (its sha256), and each part must be one of *meshes* that is drawn. Data only: [method bytes_to_var]
## decodes no object. (The capped `full` kind is [method _stand_in_file_data]'s; load_model takes it from there.)
static func _read_stand_in_file(path: String, mesh_path: String, meshes: Dictionary[String, Mesh],
		problems: PackedStringArray) -> Dictionary:
	var data: Dictionary = _stand_in_file_data(path, problems, Share.new())
	if data.is_empty():
		return {}
	return _stand_in_sets_for(path.get_file(), data, meshes, mesh_path.get_file(), _sha256(mesh_path),
		problems)


## A stand-in file read and decoded (audit phase 3): `{"sha256": the file's, "meshes_sha256": what it was made for,
## "kinds": {kind: {part: ArrayMesh}}}` for each kind it holds (`light`, `shadow`, and `full` in a schema 2 file),
## every part checked to be indexed triangle surfaces, or `{}` with the fault in *problems*. Answered from *share*
## when a file with the same sha256 was read before: records with identical files share the meshes.
static func _stand_in_file_data(path: String, problems: PackedStringArray, share: Share) -> Dictionary:
	var file: String = path.get_file()
	var sha: String = _sha256(path)
	if share.stand_in_files.has(sha):
		share.file_hits += 1
		return share.stand_in_files[sha]
	var bytes: PackedByteArray = _read_bytes(path)
	var magic: PackedByteArray = STAND_IN_MAGIC.to_ascii_buffer()
	if bytes.size() < magic.size() + 4 or bytes.slice(0, magic.size()) != magic:
		problems.append("%s is not a stand-in file" % file)
		return {}
	var size: int = bytes.decode_u32(magic.size())
	if size <= 0 or size > STAND_IN_MAX_BYTES:
		problems.append("%s: payload size %d out of range" % [file, size])
		return {}
	_pe("hd.parse")
	var raw: PackedByteArray = bytes.slice(magic.size() + 4).decompress(size, FileAccess.COMPRESSION_ZSTD)
	var payload: Variant = bytes_to_var(raw) if raw.size() == size else null
	_pl()
	if typeof(payload) != TYPE_DICTIONARY:
		problems.append("%s does not decode" % file)
		return {}
	var data: Dictionary = payload
	var schema: Variant = data.get("schema")
	var capped_schema: bool = is_same(schema, STAND_IN_SCHEMA_CAPPED)
	if not capped_schema and not is_same(schema, STAND_IN_SCHEMA):
		problems.append("%s: schema is not %s or %s" % [file, STAND_IN_SCHEMA, STAND_IN_SCHEMA_CAPPED])
		return {}
	if typeof(data.get("meshes_sha256")) != TYPE_STRING:
		problems.append("%s does not name the meshes file it was made for" % file)
		return {}
	var faults: int = problems.size()
	var kinds: Dictionary = {}
	for kind: String in STAND_IN_KINDS:
		if not data.has(kind):
			continue
		if kind == "full" and not capped_schema:
			problems.append("%s: a schema 1 file holds no full kind" % file)
			continue
		# An empty set is a kind with nothing to gain on any part, as [method stand_ins] would build it.
		if typeof(data[kind]) != TYPE_DICTIONARY:
			problems.append("%s: %s is not a set of parts" % [file, kind])
			continue
		var set: Dictionary[String, Mesh] = {}
		var parts: Dictionary = data[kind]
		for name: Variant in parts:
			var part: String = DictRead.as_string(name) if typeof(name) == TYPE_STRING else ""
			_pe("hd.mesh")
			var mesh: ArrayMesh = _stand_in_mesh(parts[name]) if not part.is_empty() else null
			_pl()
			if mesh == null:
				problems.append("%s: %s part %s is not indexed triangle surfaces" % [file, kind, str(name)])
				continue
			set[part] = mesh
		kinds[kind] = set
	if kinds.is_empty() and problems.size() == faults:
		problems.append("%s holds no stand-ins" % file)
	if capped_schema and problems.size() == faults:
		# The unit budget is enforced on what is loaded, not only on what the converter says it made. A schema 1
		# `light` kind is not counted: those files hold the old, uncapped light meshes (about 60 % of the body), and
		# they load as they always did.
		var budgets: Dictionary[String, int] = {"full": BODY_TRIANGLES, "light": LIGHT_TRIANGLES}
		for kind: String in budgets:
			if not kinds.has(kind):
				continue
			var held: int = 0
			var set_of: Dictionary = DictRead.as_dict(kinds[kind])
			for part: Variant in set_of:
				var mesh: ArrayMesh = set_of[part]
				held += triangles_of(mesh)
			if held > budgets[kind]:
				problems.append("%s: the %s kind holds %d triangles, over the %d a unit body may draw"
					% [file, kind, held, budgets[kind]])
	if problems.size() > faults:
		return {}
	var answer: Dictionary = {"sha256": sha, "meshes_sha256": DictRead.as_string(data["meshes_sha256"]), "kinds": kinds}
	share.stand_in_files[sha] = answer
	share.file_reads += 1
	return answer


## The `light` and `shadow` kinds of a decoded stand-in file ([method _stand_in_file_data]) as [method
## _read_stand_in_file] answers them: each part must be one of *meshes* that is drawn, and the file must have been
## made for the meshes file *mesh_file* whose sha256 is *mesh_sha* (`""` when there is no such file to check: the
## capped body, which load_model checked itself). *name* is the file's name for the messages.
static func _stand_in_sets_for(name: String, data: Dictionary, meshes: Dictionary[String, Mesh], mesh_file: String,
		mesh_sha: String, problems: PackedStringArray) -> Dictionary:
	if data.is_empty():
		return {}
	if not mesh_sha.is_empty() and not is_same(data.get("meshes_sha256"), mesh_sha):
		problems.append("%s was made for another %s" % [name.get_file(), mesh_file.get_file()])
		return {}
	var answer: Dictionary = {}
	var kinds: Dictionary = DictRead.as_dict(data["kinds"])
	for kind: String in ["light", "shadow"]:
		if not kinds.has(kind):
			continue
		var set: Dictionary[String, Mesh] = {}
		var stored: Dictionary = DictRead.as_dict(kinds[kind])
		for part: String in stored:
			if not meshes.has(part) or meshes[part] == null:
				problems.append("%s has a %s part '%s' with no full mesh" % [name.get_file(), kind, part])
				continue
			set[part] = stored[part]
		answer[kind] = set
	return answer


## One stored part ([method _stand_in_file_data]): a list of surface arrays,
## each with positions and an index list of whole triangles within them. Null
## when one is not; the engine checks the other arrays' lengths as it adds them.
static func _stand_in_mesh(stored: Variant) -> ArrayMesh:
	if typeof(stored) != TYPE_ARRAY or DictRead.as_array(stored).is_empty():
		return null
	var surfaces: Array[Array] = []
	for entry: Variant in DictRead.as_array(stored):
		if typeof(entry) != TYPE_ARRAY:
			return null
		var arrays: Array = entry
		if arrays.size() != Mesh.ARRAY_MAX or typeof(arrays[Mesh.ARRAY_VERTEX]) != TYPE_PACKED_VECTOR3_ARRAY \
				or typeof(arrays[Mesh.ARRAY_INDEX]) != TYPE_PACKED_INT32_ARRAY:
			return null
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty() or indices.size() % 3 != 0 or vertices.is_empty():
			return null
		# Every index within the vertices (sorted in the engine: cheaper than a loop here).
		var sorted: PackedInt32Array = indices.duplicate()
		sorted.sort()
		if sorted[0] < 0 or sorted[sorted.size() - 1] >= vertices.size():
			return null
		surfaces.append(arrays)
	var mesh: ArrayMesh = _mesh_of(surfaces)
	return mesh if mesh.get_surface_count() == surfaces.size() else null


## [method _read_meshes] through *share*: a glTF with the sha256 *sha* already read is not parsed (nor its geometry
## uploaded) again; every call answers a dictionary of its own (a record sets its hidden parts to null in it).
static func _read_meshes_shared(path: String, sha: String, problems: PackedStringArray,
		share: Share) -> Dictionary[String, Mesh]:
	var out: Dictionary[String, Mesh] = {}
	if share.glb_meshes.has(sha):
		share.glb_hits += 1
		var kept: Dictionary = share.glb_meshes[sha]
		for name: String in kept:
			out[name] = kept[name]
		return out
	var faults: int = problems.size()
	var read: Dictionary[String, Mesh] = _read_meshes(path, problems)
	if problems.size() == faults:
		share.glb_reads += 1
		var keep: Dictionary = {}
		for name: String in read:
			keep[name] = read[name]
		share.glb_meshes[sha] = keep
	return read


## The glTF's mesh nodes by name. Its embedded images are discarded unread:
## the record's own maps are what is drawn.
static func _read_meshes(path: String,
		problems: PackedStringArray) -> Dictionary[String, Mesh]:
	var meshes: Dictionary[String, Mesh] = {}
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	state.handle_binary_image = GLTFState.HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES
	_pe("hd.parse")
	var appended: Error = document.append_from_file(path, state)
	_pl()
	if appended != OK:
		problems.append("%s does not load as glTF" % path.get_file())
		return meshes
	_pe("hd.gltf_scene")
	var scene: Node = document.generate_scene(state)
	_pl()
	if scene == null:
		problems.append("%s holds no scene" % path.get_file())
		return meshes
	var pending: Array[Node] = [scene]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		pending.append_array(node.get_children())
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance == null or instance.mesh == null:
			continue
		var name: String = String(instance.name)
		# Only the mesh is drawn, on the bone's node; a transform on the glTF
		# node or its parents would be lost silently, so it is refused.
		# The root's own included: the importer makes a lone top-level node
		# (an exporter's wrapper) the scene root.
		var placed: Transform3D = Transform3D.IDENTITY
		var walk: Node = instance
		while walk is Node3D:
			placed = (walk as Node3D).transform * placed
			if walk == scene:
				break
			walk = walk.get_parent()
		if meshes.has(name):
			problems.append("%s names the part %s twice" % [path.get_file(), name])
		elif not placed.is_equal_approx(Transform3D.IDENTITY):
			problems.append(("%s: part %s carries a node transform; its vertices "
				+ "must be in its bone's frame") % [path.get_file(), name])
		elif instance.mesh.get_surface_count() == 0:
			problems.append("%s: part %s has no surface" % [path.get_file(), name])
		else:
			meshes[name] = instance.mesh
	scene.free()
	return meshes


## One map, at most *limit* on its longer side, mipmapped and -- where the
## engine has the compressor -- block-compressed (BC1/BC3, BC5 for normals).
## *summary* gets `<key> <side> BC|raw` (`BC dds` for a prebuilt page).
## Sprint 60: a page named `<file>.dds` ([constant PAGE_FILE]) is read as it is ([method _read_dds]).
static func _read_page(path: String, limit: int, key: String,
		problems: PackedStringArray, summary: PackedStringArray, share: Share = null) -> ImageTexture:
	# Audit phase 3: a page is uploaded once per (sha256 of its file, map kind, size limit).
	var address: String = "" if share == null else "%s|%s|%d" % [_page_sha(share, path), key, limit]
	var again: ImageTexture = _shared_page(share, address, summary)
	if again != null:
		return again
	var made: PackedStringArray = PackedStringArray()
	var texture: ImageTexture = null
	if path.get_extension().to_lower() == PAGE_FILE:
		texture = _read_dds(path, limit, key, problems, made)
	else:
		var image: Image = page_image(path, limit, key)
		if image == null:
			problems.append("%s does not decode as PNG" % path.get_file())
			return null
		made.append("%s %d %s" % [key, image.get_width(), "BC" if image.is_compressed() else "raw"])
		texture = _make_texture(image, "%s %s" % [path.get_file(), key])
	if texture != null:
		_share_page(share, address, texture, made)
		summary.append_array(made)
	return texture


## The page [member Share.pages] holds at *address* (its summary added to *summary*), or null (no share, no address
## yet).
static func _shared_page(share: Share, address: String, summary: PackedStringArray) -> ImageTexture:
	if share == null or not share.pages.has(address):
		return null
	share.page_hits += 1
	var held: Dictionary = share.pages[address]
	summary.append(DictRead.as_string(held["summary"]))
	return held["texture"]


static func _share_page(share: Share, address: String, texture: ImageTexture, made: PackedStringArray) -> void:
	if share == null:
		return
	share.page_uploads += 1
	share.pages[address] = {"texture": texture, "summary": "; ".join(made)}


## The page [method _read_page] builds from the PNG at *path* (null when it
## does not decode): at most *limit* on its longer side, mipmapped and -- where
## the engine has the compressor -- block-compressed. Public so that a pack's
## prebuilt page (a DDS) is made by exactly this code (sprint 60).
static func page_image(path: String, limit: int, key: String) -> Image:
	var image: Image = Image.new()
	var png: PackedByteArray = _read_bytes(path)
	_pe("hd.image")
	var decoded: Error = image.load_png_from_buffer(png)
	_pl()
	if decoded != OK:
		return null
	return page_from(image, limit, key)


## [method page_image]'s work on a decoded *image* (changed in place and
## answered): the size limit, the mipmaps, the compression.
static func page_from(image: Image, limit: int, key: String) -> Image:
	_pe("hd.image")
	var longest: int = maxi(image.get_width(), image.get_height())
	if longest > limit:
		image.resize(maxi(1, image.get_width() * limit / longest),
			maxi(1, image.get_height() * limit / longest),
			Image.INTERPOLATE_LANCZOS)
	var normal: bool = key == "normal"
	image.generate_mipmaps(normal)
	var source: Image.CompressSource = Image.COMPRESS_SOURCE_NORMAL if normal \
		else Image.COMPRESS_SOURCE_SRGB if key in ["albedo", "emission"] \
		else Image.COMPRESS_SOURCE_GENERIC
	# Kept uncompressed (the size limit still holds) where it is unavailable.
	var _compressed: Error = image.compress(Image.COMPRESS_S3TC, source)
	_pl()
	return image


## A prebuilt page (sprint 60): a DDS holding exactly what [method page_image]
## makes of the source PNG -- block-compressed (BC5 for the normal map; BC1,
## BC3, BC4 or BC5 for the others, as the compressor picks by the channels the
## page uses; or BC7, `Image.FORMAT_BPTC_RGBA`, which W1c (audit 2026-12-16)
## allows for the others because BC1 cannot hold the 2048 ORM page of a marine:
## BC7 is the same size as BC3) with its mipmaps, at most *limit* on its longer side -- so the
## load skips the PNG decode, the mipmaps and the compressor, and draws the
## same texels. Refused, never converted: a page in another format would not be
## what the PNG route draws. Nothing ties the page to its PNG here: the pack
## tool records the PNG's sha256 in the manifest entry's `source`, and a page
## is remade whenever its PNG changes.
static func _read_dds(path: String, limit: int, key: String,
		problems: PackedStringArray, summary: PackedStringArray) -> ImageTexture:
	var image: Image = Image.new()
	var dds: PackedByteArray = _read_bytes(path)
	_pe("hd.image")
	var decoded: Error = image.load_dds_from_buffer(dds)
	_pl()
	if decoded != OK:
		problems.append("%s does not decode as DDS" % path.get_file())
		return null
	# What the compressor makes of such a page: BC5 for a normal map; for the others BC1 or BC3 by alpha, or
	# BC4 / BC5 when the page uses one or two channels (the creature's ORM is BC5).
	var faults: int = problems.size()
	var wanted: Array[Image.Format] = [Image.FORMAT_RGTC_RG]
	if key != "normal":
		wanted.assign([Image.FORMAT_DXT1, Image.FORMAT_DXT5, Image.FORMAT_RGTC_R, Image.FORMAT_RGTC_RG,
			Image.FORMAT_BPTC_RGBA])
	if not wanted.has(image.get_format()):
		problems.append("%s: format %d is not a %s page's block compression (%s)"
			% [path.get_file(), image.get_format(), key, "BC5" if key == "normal" else "BC1, BC3, BC4, BC5 or BC7"])
	elif not image.has_mipmaps():
		problems.append("%s has no mipmaps" % path.get_file())
	elif maxi(image.get_width(), image.get_height()) > limit:
		problems.append("%s is %dx%d, larger than max_texture_size %d"
			% [path.get_file(), image.get_width(), image.get_height(), limit])
	if problems.size() > faults:
		return null
	summary.append("%s %d BC dds" % [key, image.get_width()])
	return _make_texture(image, "%s %s" % [path.get_file(), key])


## Sprint 99: a map entry that is an object ("Shared pages" in the header),
## checked: `{"base": path, "patch": path, "at": [x, y]}` resolved against the
## record's folder *at* -> `{"base": absolute, "patch": absolute or "", "at":
## Vector2i}`, or `{}` with each fault appended to *problems*. Both files must
## be PNGs inside the models folder *dir*. The patch's fit on the base is
## checked when both are decoded ([method _read_shared_page]).
static func shared_page_entry(dir: String, at: String, key: String, entry: Dictionary,
		problems: PackedStringArray) -> Dictionary:
	var faults: int = problems.size()
	for field: Variant in entry:
		if not SHARED_FIELDS.has(field):
			problems.append("textures.%s: unknown field %s (known: %s)" % [key, str(field), ", ".join(SHARED_FIELDS)])
	var answer: Dictionary = {"base": "", "patch": "", "at": Vector2i.ZERO}
	for field: String in ["base", "patch"]:
		var file: String = _text(entry, field)
		if file.is_empty():
			if field == "base" or entry.has(field):
				problems.append("textures.%s.%s is not a file name" % [key, field])
			continue
		var path: String = at.path_join(file).simplify_path()
		if file.contains("\\") or file.is_absolute_path():
			problems.append("textures.%s.%s: %s is not a relative path with / (from the record's folder)"
				% [key, field, file])
		elif not path.begins_with(dir.simplify_path().trim_suffix("/") + "/"):
			problems.append("textures.%s.%s: %s is outside the models folder" % [key, field, file])
		elif file.get_extension().to_lower() != "png":
			problems.append("textures.%s.%s: %s is not a PNG" % [key, field, file])
		elif not FileAccess.file_exists(path):
			problems.append("textures.%s.%s: no file %s" % [key, field, file])
		else:
			answer[field] = path
	var place: Variant = entry.get("at")
	if entry.has("patch") != entry.has("at"):
		problems.append("textures.%s: patch and at go together" % key)
	elif entry.has("at"):
		var given: Array = DictRead.as_array(place) if typeof(place) == TYPE_ARRAY else []
		var whole: bool = given.size() == 2
		for value: Variant in given:
			whole = whole and typeof(value) == TYPE_FLOAT and DictRead.as_float(value) >= 0.0 \
				and DictRead.as_float(value) == floorf(DictRead.as_float(value))
		if not whole:
			problems.append("textures.%s.at is not [x, y] in whole pixels" % key)
		else:
			answer["at"] = Vector2i(int(DictRead.as_float(given[0])), int(DictRead.as_float(given[1])))
	return answer if problems.size() == faults else {}


## Sprint 99: one shared page ([method shared_page_entry]'s *parts*): the base
## decoded, the patch pasted at its place, then exactly [method page_from] --
## so a patch that holds every texel in which the model's own page differs
## from the base draws that page's texels.
static func _read_shared_page(parts: Dictionary, limit: int, key: String,
		problems: PackedStringArray, summary: PackedStringArray, share: Share = null) -> ImageTexture:
	var base_path: String = DictRead.as_string(parts["base"])
	var patch_file: String = DictRead.as_string(parts["patch"])
	var address: String = "" if share == null else "shared|%s|%s|%s|%s|%d" % [_sha256(base_path),
		_sha256(patch_file) if not patch_file.is_empty() else "", str(parts["at"]), key, limit]
	var again: ImageTexture = _shared_page(share, address, summary)
	if again != null:
		return again
	var image: Image = Image.new()
	var base_png: PackedByteArray = _read_bytes(base_path)
	_pe("hd.image")
	var base_decoded: Error = image.load_png_from_buffer(base_png)
	_pl()
	if base_decoded != OK:
		problems.append("%s does not decode as PNG" % base_path.get_file())
		return null
	var patch_path: String = DictRead.as_string(parts["patch"])
	if not patch_path.is_empty():
		var patch: Image = Image.new()
		var patch_png: PackedByteArray = _read_bytes(patch_path)
		_pe("hd.image")
		var patch_decoded: Error = patch.load_png_from_buffer(patch_png)
		_pl()
		if patch_decoded != OK:
			problems.append("%s does not decode as PNG" % patch_path.get_file())
			return null
		var place: Vector2i = parts["at"]
		if place.x + patch.get_width() > image.get_width() or place.y + patch.get_height() > image.get_height():
			problems.append("%s (%dx%d at %d, %d) does not fit on %s (%dx%d)" % [patch_path.get_file(),
				patch.get_width(), patch.get_height(), place.x, place.y, base_path.get_file(), image.get_width(),
				image.get_height()])
			return null
		if patch.get_format() == Image.FORMAT_RGB8 and image.get_format() == Image.FORMAT_RGBA8:
			patch.convert(Image.FORMAT_RGBA8)  # widened: the pasted texels opaque, as the composed PNG's
		elif patch.get_format() != image.get_format():
			# Any other conversion would drop channels (alpha, colour) the composed PNG keeps.
			problems.append("%s is image format %d, its base %s is %d (same format, or RGB on RGBA)"
				% [patch_path.get_file(), patch.get_format(), base_path.get_file(), image.get_format()])
			return null
		image.blit_rect(patch, Rect2i(Vector2i.ZERO, patch.get_size()), place)
	image = page_from(image, limit, key)
	var made: String = "%s %d %s shared%s" % [key, image.get_width(), "BC" if image.is_compressed() else "raw",
		"+patch" if not patch_path.is_empty() else ""]
	summary.append(made)
	var texture: ImageTexture = _make_texture(image, "%s shared %s" % [base_path.get_file(), key])
	_share_page(share, address, texture, PackedStringArray([made]))
	return texture


## *key*'s value when it is a string, else `""`.
static func _text(record: Dictionary, key: String) -> String:
	var value: Variant = record.get(key)
	return DictRead.as_string(value) if typeof(value) == TYPE_STRING else ""
