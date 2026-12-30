extends TestSuite

## Oracle boundary: specification-only. Sprint 140's `--xxi-deck` trial ([XxiDeck], and the `deck` hook of [GroundSprites])
## is the remake's own presentation; what is checked is the contract that lets it ride dark and show what 1997 shows:
## * **The flags.** `--xxi-deck=`, `--xxi-deck-band=` and the five `dk*` parts of `--xxi-off=` are read as written; without
##   `--hd` or with a pack that cannot be read the layer is null (or that one sign is skipped), never a half-built one.
## * **The mapping.** Cell state -> kind and the band's 1997 element -> level are the tables of the module's header.
## * **The same marks as 1997.** On a real mission (`_C_140`), in six situations (digits, bands, near marks, deployment,
##   the far view, everything at once), a [GroundSprites] with the deck and one without lay the same Sprite3Ds on the same
##   cells with the same `drawn_at` records; the deck only takes a covered sprite's texture and hangs one decal under it.
## * **Parts.** Each `dk*` part, an inactive deck and a missing sign each hand the marks back to the 1997 sprites.
## * **It moves with the mark** (platform ride, blink) and **it composes digits** (the clamped number).
## * **The leader sign (sprint 149).** A pack's `leader` entry and `leader_types` give the squad commander one more sign; its pulse, offset
##   and selected-fade keys are clamped as written, and a pack without them makes the decals it always made.
## * **No reach into the game.** A refresh with the deck leaves the world's canonical hash, the selected unit and the
##   move query as they were.
##
## The pack is a synthetic one written under `user://` at test time (8x8 and 16x8 signs, 8x12 digits) and removed at the end.

const NOBODY: Vector2i = Vector2i(-1, -1)
const TREATMENTS: Array[String] = ["a", "b", "c", "d"]
const PLAIN_KEYS: Array[String] = ["own", "hover", "warp", "deploy", "defend", "jam", "panic"]
## The nine kinds, written here on purpose (not read from [constant XxiDeck.KINDS]).
const KINDS: Array[String] = ["own", "hover", "digit", "warp", "deploy", "band", "defend", "jam", "panic"]
## The five parts of the 1997 marks; the sixth deck part (sprint 149's leader sign) is [constant LEAD], not a 1997 mark.
const PARTS: Array[String] = ["dkown", "dkhover", "dkcell", "dkband", "dkunit"]
const LEAD: String = "dklead"
## The unit type the synthetic leader packs name.
const LEADER_TYPE: int = 22

var _root: String = ""


## What one [method _compare] found: the overlay without the deck, the one with it, and what each kind came to.
class Outcome extends RefCounted:
	## kind -> number of 1997 marks of that kind (the plain overlay).
	var marks: Dictionary = {}
	## kind -> number of those the deck replaced.
	var decals: Dictionary = {}
	var plain: GroundSprites = null
	var decked: GroundSprites = null

	func count(table: Dictionary, kind: String) -> int:
		return DictRead.as_int(table.get(kind, 0))

	func release() -> void:
		if is_instance_valid(plain):
			plain.free()
		if is_instance_valid(decked):
			decked.free()
		plain = null
		decked = null


## The arguments of one [method GroundSprites.refresh].
class Situation extends RefCounted:
	var label: String = ""
	var selected: int = -1
	var query: MoveMapResult = null
	var hover: Vector2i = Vector2i(-1, -1)
	var bands: Dictionary[Vector2i, int] = {}
	var player: int = 0
	var far: bool = false
	var deploying: bool = false


func run(h: TestHarness) -> void:
	h.begin("xxi_deck", TestHarness.ORACLE_SPEC)
	_root = "user://xxi_deck_t140_%d" % OS.get_process_id()
	_remove_tree(_root)
	_write_pack(_root.path_join("full"), PackedStringArray(), true)
	_write_pack(_root.path_join("partial"), PackedStringArray(["jam", "panic", "band_d_3"]), false)
	_write_pack(_root.path_join("footprint"), PackedStringArray(), true, true)
	_write_bad_packs()
	_write_hostile_packs()
	_write_r5_packs()
	_write_r7_packs()
	_write_leader_packs()
	_calm(h)
	_flags(h)
	_mapping(h)
	_pack_cases(h)
	_decals(h)
	_digits(h)
	_live(h)
	_hostile(h)
	_digit_set(h)
	_footprint(h)
	_round5(h)
	_round7(h)
	_leader(h)
	_deck_scene(h)
	_remove_tree(_root)
	h.check("pack.removed_at_the_end", not DirAccess.dir_exists_absolute(_root), _root)


# --- the synthetic pack ---------------------------------------------------------------------------------------------

static func _all_keys() -> PackedStringArray:
	var keys: PackedStringArray = PackedStringArray(PLAIN_KEYS)
	for treatment: String in TREATMENTS:
		for level: int in range(1, 6):
			keys.append("band_%s_%d" % [treatment, level])
	return keys


## The row of `deck.json` for a key: every cell 1.0 wide unless the band says otherwise; the three modes all appear.
static func _spec(key: String) -> Dictionary:
	var row: Dictionary = {"file": "sign.png", "cells": 1.0, "mode": "cell", "dy": 0.0, "gain": 1.0}
	match key:
		"own":
			row["dy"] = 0.25
		"defend", "jam":
			row["mode"] = "yaw"
			row["dy"] = 0.5
		"panic":
			row["mode"] = "tag"
			row["dy"] = 0.3
	if key.begins_with("band_b"):
		row["file"] = "wide.png"
		row["cells"] = 1.9
		row["mode"] = "yaw"
		row["dy"] = 0.55
	elif key.begins_with("band_c"):
		row["cells"] = 1.5
		row["mode"] = "tag"
		row["dy"] = 0.9
	elif key.begins_with("band_d"):
		row["mode"] = "yaw"
		row["cells"] = 1.7
		row["dy"] = 0.85
	return row


static func _png(path: String, width: int, height: int, colour: Color) -> void:
	var image: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(colour)
	var _err: Error = image.save_png(path)


static func _text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	var _stored: bool = file.store_string(text)
	file.close()


static func _folder(path: String) -> String:
	var _err: Error = DirAccess.make_dir_recursive_absolute(path)
	return path


## A pack with every key of [method _all_keys] but *skip*, the ten digits when *with_digits* and the optional `digit_cell`
## footprint (an 8x8 sign, cells 1.0, mode cell) when *with_footprint*.
func _write_pack(dir: String, skip: PackedStringArray, with_digits: bool, with_footprint: bool = false) -> void:
	var _made: String = _folder(dir.path_join("digits"))
	_png(dir.path_join("sign.png"), 8, 8, Color(0.2, 0.8, 0.5, 1.0))
	_png(dir.path_join("wide.png"), 16, 8, Color(0.9, 0.4, 0.2, 1.0))
	var entries: Dictionary = {}
	for key: String in _all_keys():
		if not skip.has(key):
			entries[key] = _spec(key)
	if with_footprint:
		entries["digit_cell"] = _spec("digit_cell")
	var files: Array = []
	if with_digits:
		for digit: int in range(10):
			_png(dir.path_join("digits/%d.png" % digit), 8, 12, Color(0.8, 0.9, 0.3, 1.0))
			files.append("digits/%d.png" % digit)
	var doc: Dictionary = {"schema": "xxi_deck/1", "entries": entries,
		"digits": {"files": files, "height_cells": 0.5, "gap_cells": 0.05, "mode": "yaw", "gain": 1.0}}
	_text(dir.path_join("deck.json"), JSON.stringify(doc))


func _write_bad_packs() -> void:
	var good: Dictionary = _spec("own")
	var bad_schema: String = _folder(_root.path_join("badschema"))
	_text(bad_schema.path_join("deck.json"), JSON.stringify({"schema": "xxi_deck/2", "entries": {"own": good}}))
	var not_object: String = _folder(_root.path_join("notobject"))
	_text(not_object.path_join("deck.json"), "[1, 2, 3]")
	var nothing: String = _folder(_root.path_join("nothing"))
	_text(nothing.path_join("deck.json"), JSON.stringify({"schema": "xxi_deck/1", "entries": {}}))
	# Every row unusable and no digits: no sign at all.
	var all_bad: String = _folder(_root.path_join("allbad"))
	_png(all_bad.path_join("sign.png"), 8, 8, Color.WHITE)
	var zero: Dictionary = _spec("hover")
	zero["cells"] = 0.0
	_text(all_bad.path_join("deck.json"), JSON.stringify({"schema": "xxi_deck/1", "entries": {"hover": zero}}))
	# One good row among four unusable ones (no size, a file that is not there, a mode that is not one, no file) and a
	# digit list of nine files.
	var unusable_dir: String = _root.path_join("unusable")
	var digit_dir: String = _folder(unusable_dir.path_join("digits"))
	_png(unusable_dir.path_join("sign.png"), 8, 8, Color.WHITE)
	var missing: Dictionary = _spec("warp")
	missing["file"] = "nothere.png"
	var odd_mode: Dictionary = _spec("deploy")
	odd_mode["mode"] = "bogus"
	var files: Array = []
	for digit: int in range(9):
		_png(digit_dir.path_join("%d.png" % digit), 8, 12, Color.WHITE)
		files.append("digits/%d.png" % digit)
	_text(unusable_dir.path_join("deck.json"), JSON.stringify({"schema": "xxi_deck/1", "entries": {
		"own": good, "hover": zero, "warp": missing, "deploy": odd_mode, "defend": {"cells": 1.0}},
		"digits": {"files": files}}))


static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	for file: String in DirAccess.get_files_at(path):
		var _gone: Error = DirAccess.remove_absolute(path.path_join(file))
	var _removed: Error = DirAccess.remove_absolute(path)


## An opened deck from *dir*, active, or null (a failed check).
func _deck(h: TestHarness, dir: String, band: String, off: PackedStringArray) -> XxiDeck:
	var deck: XxiDeck = XxiDeck.new()
	var error: String = deck.open(dir)
	if not h.check("pack.opens_" + dir.get_file(), error.is_empty(), error):
		return null
	deck.band_treatment = band
	deck.set_off(off)
	deck.set_active(true)
	return deck


# --- 0 sprint 311: the calmed own-cell sign --------------------------------------------------------------------------

## Off (the pack's picture) against on ([method XxiDeck.calm_image]): the colour under the ceiling, the middle of each side
## cut away, the corners kept, the source not written; a dim picture keeps its colours. Sprint 315: the dark rim and the
## heavier stroke, and which keys [method XxiDeck._sign_material] calms.
func _calm(h: TestHarness) -> void:
	var bright: Color = Color8(84, 235, 190, 255)
	var raw: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
	raw.fill(bright)
	# The tone and the cut alone (stroke and rim off): the 64 px picture is smaller than the rim's reach.
	var own: Dictionary = XxiDeck.CALM["own"].duplicate()
	own["stroke"] = 0.0
	own["outline"] = 0.0
	var out: Image = XxiDeck.calm_image(raw, own)
	var corner: Color = out.get_pixel(2, 2)
	var luma: float = 255.0 * (0.2126 * corner.r + 0.7152 * corner.g + 0.0722 * corner.b)
	h.check("calm.peak", luma > 100.0 and luma <= 130.0, "corner Y %.1f" % luma)
	h.equal("calm.corner_alpha", corner.a8, 255)
	h.equal("calm.side_middle_cut", out.get_pixel(32, 2).a8, 0)
	h.equal("calm.centre_cut", out.get_pixel(32, 32).a8, 0)
	h.equal("calm.source_kept", raw.get_pixel(2, 2), bright)
	var deploy: Image = XxiDeck.calm_image(raw, XxiDeck.CALM["deploy"])
	h.equal("calm.deploy_shape_kept", deploy.get_pixel(32, 2).a8, 255)
	raw.fill(Color8(40, 60, 50, 200))
	h.equal("calm.dim_kept", XxiDeck.calm_image(raw, XxiDeck.CALM["deploy"]).get_pixel(5, 5), raw.get_pixel(5, 5))
	_calm_rim(h)
	_calm_keys(h)


## A bright 20 px square on a clear 128 px picture: the stroke grows it, a dark rim wraps that, the far corner stays clear, the
## square's own middle stays at the calm level, and the peak (the brightest pixel) does not rise.
func _calm_rim(h: TestHarness) -> void:
	var look: Dictionary = XxiDeck.CALM["deploy"].duplicate()
	look["stroke"] = 4.0
	look["outline"] = 8.0
	var raw: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	raw.fill(Color8(0, 0, 0, 0))
	raw.fill_rect(Rect2i(54, 54, 20, 20), Color8(84, 235, 190, 255))
	var out: Image = XxiDeck.calm_image(raw, look)
	var middle: Color = out.get_pixel(64, 64)
	var peak: float = 255.0 * (0.2126 * middle.r + 0.7152 * middle.g + 0.0722 * middle.b)
	h.check("calm.rim.peak_kept", peak > 100.0 and peak <= 130.0, "square Y %.1f" % peak)
	var grown: Color = out.get_pixel(54 - 3, 64)
	h.check("calm.rim.stroke_grows", grown.a8 > 200 and absf(grown.g - middle.g) < 0.05, "3 px out: a %d" % grown.a8)
	var rim: Color = out.get_pixel(54 - 9, 64)
	var rim_luma: float = 255.0 * (0.2126 * rim.r + 0.7152 * rim.g + 0.0722 * rim.b)
	h.check("calm.rim.dark", rim.a8 > 100 and rim_luma < 30.0, "9 px out: a %d Y %.1f" % [rim.a8, rim_luma])
	h.equal("calm.rim.reach_ends", out.get_pixel(54 - 15, 64).a8, 0)
	h.equal("calm.rim.corner_clear", out.get_pixel(2, 2).a8, 0)
	h.equal("calm.rim.source_kept", raw.get_pixel(54 - 3, 64).a8, 0)
	var flat: Dictionary = look.duplicate()
	flat["stroke"] = 0.0
	flat["outline"] = 0.0
	h.equal("calm.rim.off_is_plain", XxiDeck.calm_image(raw, flat).get_pixel(54 - 3, 64).a8, 0)


## [method XxiDeck._sign_material]: exactly the keys of [constant XxiDeck.CALM] (`own` and `deploy`) hand the shader the calmed
## copy of the pack's picture ([method XxiDeck.calm_image]); any other key (`hover`, `warp`) hands it the pack's picture as it is.
## The check reads one pixel, (2, 2), of the shader's texture against the pack's: the calming tones a bright pixel down, so it
## differs for a calmed key and is equal for the rest. It says nothing about the rim, which `_calm_rim` covers.
func _calm_keys(h: TestHarness) -> void:
	var deck: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if deck == null:
		return
	var entries: Dictionary[String, Dictionary] = deck._entries
	for key: String in ["own", "deploy", "hover", "warp"]:
		var spec: Dictionary = entries[key]
		var image: Image = spec["image"]
		var material: ShaderMaterial = deck._sign_material(key, spec)
		var texture: ImageTexture = material.get_shader_parameter("tex")
		var shown: Image = texture.get_image()
		var changed: bool = shown.get_pixel(2, 2) != image.get_pixel(2, 2)
		h.equal("calm.key_" + key, changed, XxiDeck.CALM.has(key), "calmed exactly the keys of CALM")


# --- 1 flags and arguments ------------------------------------------------------------------------------------------

func _flags(h: TestHarness) -> void:
	var full: String = _root.path_join("full")
	h.equal("flags.dir_absent", XxiDeck.dir_from_args(PackedStringArray(["--hd=x", "--xxi-deck-band=b"])), "",
		"the band argument is not the deck argument")
	h.equal("flags.dir", XxiDeck.dir_from_args(PackedStringArray(["--xxi-deck=/a/b"])), "/a/b")
	h.equal("flags.dir_last_wins", XxiDeck.dir_from_args(PackedStringArray(["--xxi-deck=/a", "--xxi-deck=/b"])), "/b")
	h.equal("flags.band_absent", XxiDeck.band_from_args(PackedStringArray(["--xxi-deck=/a"])), "")
	h.equal("flags.band", XxiDeck.band_from_args(PackedStringArray(["--xxi-deck-band= b "])), "b", "stripped")
	h.equal("flags.band_last_wins", XxiDeck.band_from_args(PackedStringArray(["--xxi-deck-band=a", "--xxi-deck-band=c"])), "c")
	# --xxi-off=: only this layer's five parts come out, in the order given.
	var mixed: PackedStringArray = PackedStringArray(["--xxi-off=dkown,dkband,mkreach"])
	h.equal("flags.parts_off_only_dk", XxiDeck.parts_off(mixed), PackedStringArray(["dkown", "dkband"]),
		"mkreach belongs to the marker layer")
	h.equal("flags.parts_off_none", XxiDeck.parts_off(PackedStringArray(["--xxi-off=mkreach,ao"])), PackedStringArray())
	h.equal("flags.parts_off_no_argument", XxiDeck.parts_off(PackedStringArray()), PackedStringArray())
	var every: PackedStringArray = PackedStringArray(["--xxi-off=dkown,dkhover,dkcell,dkband,dkunit"])
	h.equal("flags.parts_off_all_five", XxiDeck.parts_off(every), PackedStringArray(PARTS))
	var parsed: Dictionary = XxiLighting.parse_off(every)
	h.equal("flags.lighting_knows_the_five", [DictRead.to_strings(parsed["unknown"]), DictRead.to_strings(parsed["off"]).size()],
		[PackedStringArray(), 5], "--xxi-off= names none of them unknown")
	var listed: bool = true
	for part: String in PARTS:
		listed = listed and XxiLighting.OFF_PARTS.has(part) and XxiDeck.OFF_PARTS.has(part)
	h.check("flags.off_parts_listed_in_both", listed and XxiDeck.OFF_PARTS.size() == 6 and XxiDeck.OFF_PARTS.has(LEAD)
		and XxiLighting.OFF_PARTS.has(LEAD), "six deck parts: %s" % str(XxiDeck.OFF_PARTS))
	var lead_args: PackedStringArray = PackedStringArray(["--xxi-off=dklead"])
	h.equal("flags.parts_off_dklead", XxiDeck.parts_off(lead_args), PackedStringArray([LEAD]), "the leader sign's part is this layer's")
	var lead_parsed: Dictionary = XxiLighting.parse_off(lead_args)
	h.equal("flags.lighting_knows_dklead", [DictRead.to_strings(lead_parsed["unknown"]), DictRead.to_strings(lead_parsed["off"]).size()],
		[PackedStringArray(), 1], "--xxi-off=dklead names nothing unknown")
	# from_args.
	var args: PackedStringArray = PackedStringArray(["--xxi-deck=" + full, "--xxi-off=dkown,dkband,mkreach",
		"--xxi-deck-band=b"])
	h.check("flags.no_hd_no_deck", XxiDeck.from_args(args, "") == null, "hd_dir empty: ignored")
	h.check("flags.no_argument_no_deck", XxiDeck.from_args(PackedStringArray(["--hd=x"]), "C:/hd") == null)
	var deck: XxiDeck = XxiDeck.from_args(args, "C:/hd")
	if not h.check("flags.deck_from_args", deck != null, "a readable pack with --hd"):
		return
	h.equal("flags.starts_inactive", deck.active, false, "main.gd sets it from the preset")
	h.equal("flags.band_taken", deck.band_treatment, "b")
	deck.set_active(true)
	h.equal("flags.off_parts_kept", [deck.covers("own"), deck.covers("band", 44), deck.covers("hover"),
		deck.covers("digit"), deck.covers("jam")], [false, false, true, true, true],
		"dkown and dkband were named, so those two are not covered")
	deck.set_active(false)
	var any_covered: bool = false
	var any_decal: bool = false
	for kind: String in KINDS:
		any_covered = any_covered or deck.covers(kind, 45)
		var decal: MeshInstance3D = deck.make_decal(kind, 45)
		if decal != null:
			any_decal = true
			decal.free()
	h.check("flags.inactive_covers_nothing", not any_covered and not any_decal, "set_active(false)")
	var plain_args: PackedStringArray = PackedStringArray(["--xxi-deck=" + full])
	var default_deck: XxiDeck = XxiDeck.from_args(plain_args, "C:/hd")
	h.equal("flags.band_default_d", default_deck.band_treatment if default_deck != null else "?", "d")
	var wrong: XxiDeck = XxiDeck.from_args(PackedStringArray(["--xxi-deck=" + full, "--xxi-deck-band=z"]), "C:/hd")
	h.equal("flags.invalid_band_keeps_default", wrong.band_treatment if wrong != null else "?", "d")
	var empty_band: XxiDeck = XxiDeck.from_args(PackedStringArray(["--xxi-deck=" + full, "--xxi-deck-band="]), "C:/hd")
	h.equal("flags.empty_band_keeps_default", empty_band.band_treatment if empty_band != null else "?", "d")
	# A pack that cannot be read: refused by name, nothing attached.
	var bad_packs: Array[String] = ["badschema", "notobject", "nothing", "allbad", "absent"]
	for bad: String in bad_packs:
		var path: String = _root.path_join(bad)
		var attempt: XxiDeck = XxiDeck.new()
		var error: String = attempt.open(path)
		h.check("flags.refused_" + bad, not error.is_empty(), "open said: '%s'" % error)
		h.check("flags.null_for_" + bad, XxiDeck.from_args(PackedStringArray(["--xxi-deck=" + path]), "C:/hd") == null)
	var schema: XxiDeck = XxiDeck.new()
	h.check("flags.schema_named", schema.open(_root.path_join("badschema")).contains("schema"),
		"the refusal names the schema")
	var missing: XxiDeck = XxiDeck.new()
	h.equal("flags.missing_file_named", missing.open(_root.path_join("absent")), "no deck.json")
	var nothing: XxiDeck = XxiDeck.new()
	h.check("flags.empty_pack_named", nothing.open(_root.path_join("nothing")).contains("no usable sign"))
	# One usable row among unusable ones: the pack opens, only the usable sign is covered; nine digit files are no digits.
	var some: XxiDeck = XxiDeck.new()
	h.equal("flags.unusable_rows_skipped_open", some.open(_root.path_join("unusable")), "")
	some.set_active(true)
	h.equal("flags.unusable_rows_skipped", [some.covers("own"), some.covers("hover"), some.covers("warp"),
		some.covers("deploy"), some.covers("defend"), some.covers("digit")],
		[true, false, false, false, false, false],
		"a zero size, a missing file, an unknown mode, a row without a file, nine digits: the 1997 sprite stays")


# --- 2 the pure mapping ---------------------------------------------------------------------------------------------

func _mapping(h: TestHarness) -> void:
	var want: Dictionary = {10: "digit", 30: "band", 31: "band", 32: "band", 33: "band", 34: "band", 50: "own", 60: "warp",
		70: "deploy", 71: "deploy", 72: "deploy", 73: "deploy"}
	var wrong: PackedStringArray = PackedStringArray()
	for state: int in range(-1, 130):
		var expected: String = DictRead.as_string(want.get(state, ""))
		if XxiDeck.kind_for_state(state) != expected:
			wrong.append("%d: '%s' want '%s'" % [state, XxiDeck.kind_for_state(state), expected])
	h.check("map.kind_for_state_every_state", wrong.is_empty(), "; ".join(wrong.slice(0, 3)))
	h.equal("map.kind_for_state_edges", [XxiDeck.kind_for_state(29), XxiDeck.kind_for_state(35), XxiDeck.kind_for_state(49),
		XxiDeck.kind_for_state(51), XxiDeck.kind_for_state(69), XxiDeck.kind_for_state(74), XxiDeck.kind_for_state(100),
		XxiDeck.kind_for_state(1), XxiDeck.kind_for_state(27)], ["", "", "", "", "", "", "", "", ""],
		"35 (special object), 51 and 100 (the path) and the plain cell are never signs")
	var levels: Array[int] = []
	var elements: Array[int] = [42, 43, 44, 45, 46, 47, 48, 0, -1, 100]
	for element: int in elements:
		levels.append(XxiDeck.band_level(element))
	h.equal("map.band_level", levels, [0, 1, 2, 3, 4, 5, 0, 0, 0, 0], "43..47 -> 1..5")
	# The table's own elements: the band states' 1997 sprites are mp[43..47], state 30 the first.
	var first: Array = HudTables.sprite_for_state(30, 0)
	var last: Array = HudTables.sprite_for_state(34, 0)
	h.equal("map.band_elements_are_the_1997_ones", [DictRead.as_int(first[1]), DictRead.as_int(last[1])], [43, 47])
	h.equal("map.kinds_listed", XxiDeck.KINDS, KINDS, "nine kinds")
	var parts: Dictionary = {"own": "dkown", "hover": "dkhover", "digit": "dkcell", "warp": "dkcell", "deploy": "dkcell",
		"band": "dkband", "defend": "dkunit", "jam": "dkunit", "panic": "dkunit"}
	var part_wrong: PackedStringArray = PackedStringArray()
	for kind: String in parts:
		if XxiDeck.part_of(kind) != DictRead.as_string(parts[kind]):
			part_wrong.append(kind)
	h.check("map.part_of_each_kind", part_wrong.is_empty(), str(part_wrong))
	h.equal("map.part_of_unknown", [XxiDeck.part_of(""), XxiDeck.part_of("flag"), XxiDeck.part_of("path")], ["", "", ""])
	var deck: XxiDeck = XxiDeck.new()
	h.equal("map.key_for_plain_kinds", [deck.key_for("own", 51), deck.key_for("hover", 48), deck.key_for("warp", 17),
		deck.key_for("deploy", 18), deck.key_for("defend", 49), deck.key_for("jam", 50), deck.key_for("panic", 54)],
		["own", "hover", "warp", "deploy", "defend", "jam", "panic"])
	h.equal("map.key_for_digit", deck.key_for("digit", 7), "", "the digit has no key: its number is composed")
	h.equal("map.key_for_band_default", [deck.key_for("band", 43), deck.key_for("band", 47), deck.key_for("band", 45)],
		["band_d_1", "band_d_5", "band_d_3"], "treatment d by default")
	deck.band_treatment = "a"
	h.equal("map.key_for_band_treatment", [deck.key_for("band", 43), deck.key_for("band", 47)], ["band_a_1", "band_a_5"])
	h.equal("map.key_for_band_outside", [deck.key_for("band", 42), deck.key_for("band", 48), deck.key_for("band", 0)],
		["", "", ""], "no level, no key")


# --- the pack's cover and the signs' make ----------------------------------------------------------------------------

## The test's own table of the part a kind belongs to.
static func _part(kind: String) -> String:
	match kind:
		"own":
			return "dkown"
		"hover":
			return "dkhover"
		"digit", "warp", "deploy":
			return "dkcell"
		"band":
			return "dkband"
		"defend", "jam", "panic":
			return "dkunit"
	return ""


## The pack key a 1997 mark of *kind* (its element) is expected to draw.
static func _key_of(kind: String, element: int, treatment: String) -> String:
	if kind == "digit":
		return "digit"
	if kind == "band":
		return "band_%s_%d" % [treatment, element - 42]
	return kind


func _pack_cases(h: TestHarness) -> void:
	var deck: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if deck == null:
		return
	var wrong: PackedStringArray = PackedStringArray()
	for kind: String in KINDS:
		if kind != "band" and not deck.covers(kind, 7):
			wrong.append(kind)
	for element: int in range(43, 48):
		if not deck.covers("band", element):
			wrong.append("band %d" % element)
	h.check("cover.full_pack_covers_every_kind", wrong.is_empty(), str(wrong))
	h.equal("cover.band_outside_levels", [deck.covers("band", 42), deck.covers("band", 48), deck.covers("band")],
		[false, false, false], "no level 0 or 6 sign")
	h.equal("cover.unknown_kind", [deck.covers(""), deck.covers("flag", 3), deck.covers("path", 51)], [false, false, false])
	# Each part off on its own; then all of them; then none again.
	for part: String in PARTS:
		deck.set_off(PackedStringArray([part]))
		var broken: PackedStringArray = PackedStringArray()
		for kind: String in KINDS:
			var element: int = 45 if kind == "band" else 3
			if deck.covers(kind, element) != (_part(kind) != part):
				broken.append(kind)
		h.check("cover.part_" + part, broken.is_empty(), "only that part's kinds go: %s" % str(broken))
	deck.set_off(PackedStringArray(PARTS))
	var left: PackedStringArray = PackedStringArray()
	for kind: String in KINDS:
		if deck.covers(kind, 45):
			left.append(kind)
	h.check("cover.all_five_off", left.is_empty(), str(left))
	deck.set_off(PackedStringArray())
	h.check("cover.off_cleared", deck.covers("own") and deck.covers("band", 43))
	# A pack with signs missing: those marks stay the 1997 sprites.
	var partial: XxiDeck = _deck(h, _root.path_join("partial"), "d", PackedStringArray())
	if partial != null:
		h.equal("cover.missing_signs", [partial.covers("jam"), partial.covers("panic"), partial.covers("digit"),
			partial.covers("band", 45), partial.covers("band", 44), partial.covers("own"), partial.covers("defend")],
			[false, false, false, false, true, true, true], "no jam, panic, digits or band_d_3")
		partial.band_treatment = "a"
		h.check("cover.missing_sign_is_per_treatment", partial.covers("band", 45), "band_a_3 is in the pack")
	# Inactive: nothing, whatever the pack.
	deck.set_active(false)
	h.check("cover.inactive", not deck.covers("own") and deck.make_decal("own", 51) == null
		and deck.make_decal("digit", 5) == null and deck.make_decal("band", 45) == null)


func _decals(h: TestHarness) -> void:
	var deck: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if deck == null:
		return
	var field: float = WorldSpace.FIELD_METRES
	var made: Array[MeshInstance3D] = []
	for kind: String in KINDS:
		var element: int = 45 if kind == "band" else 7
		var decal: MeshInstance3D = deck.make_decal(kind, element)
		if not h.check("decal.made_" + kind, decal != null):
			continue
		made.append(decal)
		h.equal("decal.no_shadow_" + kind, decal.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var material: ShaderMaterial = decal.material_override as ShaderMaterial
		h.check("decal.has_a_shader_material_" + kind, material != null and material.shader != null)
	# Names, sizes, offsets, modes: the pack's rows as the spec reads them.
	var own: MeshInstance3D = deck.make_decal("own", 51)
	var own_mesh: PlaneMesh = own.mesh as PlaneMesh
	h.equal("decal.own_name", String(own.name), "Deck_own")
	h.check("decal.own_size", own_mesh != null and own_mesh.size.is_equal_approx(Vector2(1.0 * field, 1.0 * field)),
		str(own_mesh.size if own_mesh != null else Vector2.ZERO))
	h.check("decal.cell_mode_shifts_along_the_map", own.position.is_equal_approx(Vector3(0.0, 0.0, -0.25 * field)),
		"dy 0.25 cells towards +map-y: %s" % str(own.position))
	var defend: MeshInstance3D = deck.make_decal("defend", 49)
	h.check("decal.yaw_mode_stays_on_the_origin", defend.position == Vector3.ZERO, "the shader does the shift")
	var defend_material: ShaderMaterial = defend.material_override as ShaderMaterial
	h.equal("decal.yaw_mode_parameters", [DictRead.as_int(defend_material.get_shader_parameter("mode")),
		DictRead.as_float(defend_material.get_shader_parameter("dy_m"))], [1, 0.5 * field])
	var panic: MeshInstance3D = deck.make_decal("panic", 54)
	var panic_material: ShaderMaterial = panic.material_override as ShaderMaterial
	h.equal("decal.tag_mode_parameter", DictRead.as_int(panic_material.get_shader_parameter("mode")), 2)
	h.equal("decal.cell_mode_parameter", DictRead.as_int((own.material_override as ShaderMaterial).get_shader_parameter("mode")), 0)
	var names: PackedStringArray = PackedStringArray()
	for treatment: String in TREATMENTS:
		deck.band_treatment = treatment
		for level: int in range(1, 6):
			var band: MeshInstance3D = deck.make_decal("band", 42 + level)
			names.append(String(band.name) if band != null else "null")
			if band != null:
				band.free()
	var want_names: PackedStringArray = PackedStringArray()
	for treatment: String in TREATMENTS:
		for level: int in range(1, 6):
			want_names.append("Deck_band_%s_%d" % [treatment, level])
	h.equal("decal.band_names", names, want_names, "the treatment and the level in the sign's name")
	deck.band_treatment = "b"
	var wide: MeshInstance3D = deck.make_decal("band", 44)
	var wide_mesh: PlaneMesh = wide.mesh as PlaneMesh
	h.check("decal.size_keeps_the_image_ratio", wide_mesh != null
		and wide_mesh.size.is_equal_approx(Vector2(1.9 * field, 0.95 * field)), str(wide_mesh.size if wide_mesh != null else Vector2.ZERO))
	var again: MeshInstance3D = deck.make_decal("band", 44)
	h.check("decal.same_sign_shares_mesh_and_material", again.mesh == wide.mesh and again.material_override == wide.material_override)
	h.check("decal.outside_band_is_none", deck.make_decal("band", 48) == null and deck.make_decal("band", 42) == null)
	h.check("decal.unknown_kind_is_none", deck.make_decal("", 1) == null and deck.make_decal("flag", 1) == null)
	for node: MeshInstance3D in made:
		node.free()
	var rest: Array[MeshInstance3D] = [own, defend, panic, wide, again]
	for node: MeshInstance3D in rest:
		node.free()


# --- 6 digits compose -----------------------------------------------------------------------------------------------

func _digits(h: TestHarness) -> void:
	var deck: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if deck == null:
		return
	var nodes: Dictionary[int, MeshInstance3D] = {}
	var widths: Dictionary[int, float] = {}
	var numbers: Array[int] = [0, 7, 12, 99, 100, 150, 1000, -4]
	for number: int in numbers:
		var decal: MeshInstance3D = deck.make_decal("digit", number)
		if not h.check("digit.made_%d" % number, decal != null):
			continue
		nodes[number] = decal
		var mesh: PlaneMesh = decal.mesh as PlaneMesh
		widths[number] = mesh.size.x if mesh != null else -1.0
		h.equal("digit.name_%d" % number, String(decal.name), "Deck_digit")
	if nodes.size() != numbers.size():
		return
	# height_cells 0.5 -> 1 m, the chip 0.75 m; 8x12 glyphs, padding 2 px: one digit 12x16, two (gap 1 px) 21x16.
	h.check("digit.one_digit_width", is_equal_approx(widths[0], 0.75 * 12.0 / 16.0) and is_equal_approx(widths[7], widths[0]), str(widths))
	h.check("digit.width_grows_with_the_count", widths[12] > widths[7] and is_equal_approx(widths[12], 0.75 * 21.0 / 16.0), str(widths))
	h.check("digit.clamped_to_99", is_equal_approx(widths[100], widths[99]) and is_equal_approx(widths[150], widths[99])
		and is_equal_approx(widths[1000], widths[99]) and is_equal_approx(widths[99], widths[12]),
		"no third digit: %s" % str(widths))
	h.check("digit.negative_clamped_to_0", is_equal_approx(widths[-4], widths[0]))
	h.check("digit.clamped_numbers_share_the_99_mesh", nodes[150].mesh == nodes[99].mesh and nodes[100].mesh == nodes[99].mesh
		and nodes[-4].mesh == nodes[0].mesh and nodes[12].mesh != nodes[99].mesh, "composed once per (clamped) number")
	var texture_widths: Array[int] = []
	var picks: Array[int] = [7, 12, 150]
	for number: int in picks:
		var material: ShaderMaterial = nodes[number].material_override as ShaderMaterial
		var texture: Texture2D = material.get_shader_parameter("tex")
		texture_widths.append(texture.get_width() if texture != null else -1)
	h.equal("digit.composed_image_widths", texture_widths, [12, 21, 21], "the glyphs side by side with the one pixel gap, on the chip")
	var yaw: ShaderMaterial = nodes[12].material_override as ShaderMaterial
	h.equal("digit.mode_from_the_pack", DictRead.as_int(yaw.get_shader_parameter("mode")), 1, "digits.mode yaw")
	var again: MeshInstance3D = deck.make_decal("digit", 12)
	h.check("digit.same_number_shares_mesh_and_material", again != null and again.mesh == nodes[12].mesh
		and again.material_override == nodes[12].material_override)
	h.equal("digit.reopen", deck.open(_root.path_join("full")), "")
	h.check("digit.reopen_empty", deck._number_images.is_empty() and deck._number_meshes.is_empty()
		and deck._number_materials.is_empty())
	if again != null:
		again.free()
	for number: int in nodes:
		nodes[number].free()


# --- 8 an untrusted deck.json: wrong types ---------------------------------------------------------------------------

## The ten digit file names of a pack folder.
static func _digit_names() -> Array:
	var names: Array = []
	for digit: int in range(10):
		names.append("digits/%d.png" % digit)
	return names


## The ten glyphs of *dir*/digits, 8 px wide and *height* px tall; the glyph *odd* (when 0..9) is *odd_height* tall instead.
func _write_digits(dir: String, height: int, odd: int = -1, odd_height: int = 0) -> void:
	var _made: String = _folder(dir.path_join("digits"))
	for digit: int in range(10):
		_png(dir.path_join("digits/%d.png" % digit), 8, odd_height if digit == odd else height, Color(0.8, 0.9, 0.3, 1.0))


## One pack folder *name* with the 8x8 sign and *doc* as its `deck.json` (a Dictionary, or any value the test wants written).
func _hostile_pack(name: String, doc: Variant, with_digits: bool = false) -> void:
	var dir: String = _folder(_root.path_join(name))
	_png(dir.path_join("sign.png"), 8, 8, Color(0.2, 0.8, 0.5, 1.0))
	if with_digits:
		_write_digits(dir, 12)
	_text(dir.path_join("deck.json"), JSON.stringify(doc))


func _write_hostile_packs() -> void:
	var schema: String = "xxi_deck/1"
	var good: Dictionary = _spec("hover")
	# "cells" a string: that sign is skipped, the sign after it stays.
	var text_cells: Dictionary = _spec("own")
	text_cells["cells"] = "1.5"
	_hostile_pack("h_cells", {"schema": schema, "entries": {"own": text_cells, "hover": good}})
	_hostile_pack("h_cells_only", {"schema": schema, "entries": {"own": text_cells}})
	# "entries" an array instead of an object; once with a good digit set beside it.
	_hostile_pack("h_entries", {"schema": schema, "entries": []})
	_hostile_pack("h_entries_digits", {"schema": schema, "entries": [], "digits": {"files": _digit_names(), "height_cells": 0.5}}, true)
	# "digits.files" a list of numbers, beside a good sign.
	_hostile_pack("h_digit_files", {"schema": schema, "entries": {"hover": good}, "digits": {"files": [1, 2]}})
	# "mode" a number: on a sign, and on the digits.
	var number_mode: Dictionary = _spec("own")
	number_mode["mode"] = 5
	_hostile_pack("h_mode", {"schema": schema, "entries": {"own": number_mode, "hover": good}})
	_hostile_pack("h_digit_mode", {"schema": schema, "entries": {"hover": good},
		"digits": {"files": _digit_names(), "height_cells": 0.5, "mode": 5}}, true)
	# "schema" a number.
	_hostile_pack("h_schema", {"schema": 5, "entries": {"hover": good}})
	# Everything else a row can get wrong: the row is no object, "file" a number, "dy" and "gain" the wrong type (those two are
	# the fallback, the sign stays usable), the digit block's own numbers as text.
	var number_file: Dictionary = _spec("hover")
	number_file["file"] = 7
	var odd_numbers: Dictionary = _spec("warp")
	odd_numbers["dy"] = "high"
	odd_numbers["gain"] = [1]
	_hostile_pack("h_misc", {"schema": schema, "entries": {"own": "text", "hover": number_file, "warp": odd_numbers,
		"deploy": good}, "digits": {"files": "no list", "height_cells": "tall", "gap_cells": [], "gain": "x"}})
	# A digit set with one glyph shorter, the short one last and first; and that set with no sign beside it.
	var plain_signs: Dictionary = {"own": _spec("own"), "hover": good}
	_hostile_pack("u_last", {"schema": schema, "entries": plain_signs, "digits": {"files": _digit_names()}})
	_write_digits(_root.path_join("u_last"), 12, 9, 10)
	_hostile_pack("u_first", {"schema": schema, "entries": plain_signs, "digits": {"files": _digit_names()}})
	_write_digits(_root.path_join("u_first"), 12, 0, 10)
	_hostile_pack("u_only", {"schema": schema, "entries": {}, "digits": {"files": _digit_names()}})
	_write_digits(_root.path_join("u_only"), 12, 4, 13)


## The pack *name*, opened: the reason it gave, and whether `from_args` would take it. Returns the active deck or null.
func _open_hostile(h: TestHarness, name: String, taken: bool) -> XxiDeck:
	var path: String = _root.path_join(name)
	var deck: XxiDeck = XxiDeck.new()
	var error: String = deck.open(path)
	var from_args: XxiDeck = XxiDeck.from_args(PackedStringArray(["--xxi-deck=" + path]), "C:/hd")
	if taken:
		h.check("hostile.%s_opens" % name, error.is_empty() and from_args != null, "open said '%s'" % error)
	else:
		h.check("hostile.%s_refused_by_name" % name, not error.is_empty() and from_args == null, "open said '%s'" % error)
	if error.is_empty():
		deck.set_active(true)
		return deck
	return null


func _hostile(h: TestHarness) -> void:
	# cells: "1.5" -- the sign is skipped, its sibling stays; alone, the pack has no sign.
	var cells: XxiDeck = _open_hostile(h, "h_cells", true)
	if cells != null:
		h.equal("hostile.cells_text", [cells.covers("own"), cells.covers("hover"), cells.make_decal("own", 51) == null],
			[false, true, true], "the text size is no size: the 1997 sprite stays")
	var cells_only: XxiDeck = _open_hostile(h, "h_cells_only", false)
	h.check("hostile.cells_only_gives_nothing", cells_only == null)
	# entries: [] -- no sign; with a digit set beside it the digits alone make a pack.
	var entries: XxiDeck = _open_hostile(h, "h_entries", false)
	h.check("hostile.entries_array_gives_nothing", entries == null)
	var entries_digits: XxiDeck = _open_hostile(h, "h_entries_digits", true)
	if entries_digits != null:
		h.equal("hostile.entries_array_digits_alone", [entries_digits.covers("digit"), entries_digits.covers("own")], [true, false],
			"no signs, ten digits")
	var reason: String = XxiDeck.new().open(_root.path_join("h_entries"))
	h.check("hostile.entries_array_reason_named", reason.contains("no usable sign"), reason)
	# digits.files: [1, 2] -- no digit set, the sign beside it stays.
	var files: XxiDeck = _open_hostile(h, "h_digit_files", true)
	if files != null:
		h.equal("hostile.digit_files_numbers", [files.covers("digit"), files.covers("hover"), files.make_decal("digit", 5) == null],
			[false, true, true], "numbers are no file names: the movement digits stay the 1997 sprites")
	# mode: 5 -- a number is no mode: that sign does not come in (the way a mode that is a wrong word does not).
	var mode: XxiDeck = _open_hostile(h, "h_mode", true)
	if mode != null:
		h.equal("hostile.mode_number", [mode.covers("own"), mode.covers("hover")], [false, true],
			"a number is no mode name: the 1997 sprite stays (like the unknown word 'bogus')")
	# digits.mode: 5 -- the digits' mode is the default one (yaw), the set is still taken.
	var digit_mode: XxiDeck = _open_hostile(h, "h_digit_mode", true)
	if digit_mode != null:
		var decal: MeshInstance3D = digit_mode.make_decal("digit", 5)
		if h.check("hostile.digit_mode_number_covers", decal != null):
			h.equal("hostile.digit_mode_number_is_yaw", DictRead.as_int((decal.material_override as ShaderMaterial).get_shader_parameter("mode")),
				XxiDeck.MODE_YAW, "the digits' mode falls back to the default")
			decal.free()
	# schema: 5.
	var schema: XxiDeck = XxiDeck.new()
	var schema_reason: String = schema.open(_root.path_join("h_schema"))
	h.check("hostile.schema_number_named", schema_reason.contains("schema"), schema_reason)
	h.check("hostile.schema_number_null", XxiDeck.from_args(PackedStringArray(["--xxi-deck=" + _root.path_join("h_schema")]), "C:/hd") == null)
	# The rest at once: a row that is no object, a file that is a number, wrong-typed dy/gain, a digit block of text.
	var misc: XxiDeck = _open_hostile(h, "h_misc", true)
	if misc != null:
		h.equal("hostile.misc_covers", [misc.covers("own"), misc.covers("hover"), misc.covers("warp"), misc.covers("deploy"),
			misc.covers("digit")], [false, false, true, true, false], "the row that is text and the file that is a number go; the rest stays")
		var warp: MeshInstance3D = misc.make_decal("warp", 17)
		if h.check("hostile.misc_warp_made", warp != null):
			var material: ShaderMaterial = warp.material_override as ShaderMaterial
			h.equal("hostile.misc_wrong_dy_gain_are_the_fallback", [warp.position, DictRead.as_float(material.get_shader_parameter("gain"))],
				[Vector3.ZERO, 1.0], "dy 'high' is 0.0, gain [1] is 1.0")
			warp.free()
		var digit_block: MeshInstance3D = misc.make_decal("digit", 5)
		h.check("hostile.misc_digit_block_of_text_has_no_digits", digit_block == null)


# --- 9 the digit set must be ten PNGs of one height --------------------------------------------------------------------

func _digit_set(h: TestHarness) -> void:
	for name: String in ["u_last", "u_first"]:
		var deck: XxiDeck = _open_hostile(h, name, true)
		if deck == null:
			continue
		h.equal("digits_uneven.%s_dropped_the_rest_stays" % name, [deck.covers("digit"), deck.covers("own"), deck.covers("hover"),
			deck.make_decal("digit", 7) == null], [false, true, true, true], "no digits; the other signs work")
		var own: MeshInstance3D = deck.make_decal("own", 51)
		h.check("digits_uneven.%s_other_sign_is_made" % name, own != null)
		if own != null:
			own.free()
	var alone: XxiDeck = _open_hostile(h, "u_only", false)
	h.check("digits_uneven.only_the_digits_is_no_pack", alone == null, "an uneven set and no sign: nothing usable")
	# The even set of the same size stays whole (the control).
	var even: XxiDeck = _open_hostile(h, "h_entries_digits", true)
	if even != null:
		h.check("digits_uneven.even_set_control", even.covers("digit"))


# --- 10 the digit's footprint (`digit_cell`) ---------------------------------------------------------------------------

func _footprint(h: TestHarness) -> void:
	var field: float = WorldSpace.FIELD_METRES
	var deck: XxiDeck = _deck(h, _root.path_join("footprint"), "d", PackedStringArray())
	if deck == null:
		return
	var one: MeshInstance3D = deck.make_decal("digit", 5)
	if not h.check("footprint.digit_made", one != null):
		return
	h.equal("footprint.digit_keeps_its_name", String(one.name), "Deck_digit")
	var foot: MeshInstance3D = one.get_child(0) as MeshInstance3D if one.get_child_count() > 0 else null
	h.check("footprint.exactly_one_child", one.get_child_count() == 1 and foot != null, "%d children" % one.get_child_count())
	if foot != null:
		h.equal("footprint.name", String(foot.name), "Deck_digit_cell")
		var foot_mesh: PlaneMesh = foot.mesh as PlaneMesh
		h.check("footprint.mesh_is_two_by_two_metres", foot_mesh != null and foot_mesh.size == Vector2(2.0, 2.0)
			and foot_mesh.size.is_equal_approx(Vector2(1.0 * field, 1.0 * field)), "FIELD_METRES %s: %s" % [field, str(foot_mesh.size if foot_mesh != null else Vector2.ZERO)])
		h.check("footprint.on_the_cell_floor", foot.position == Vector3.ZERO and foot.get_child_count() == 0)
		h.equal("footprint.no_shadow", foot.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var foot_material: ShaderMaterial = foot.material_override as ShaderMaterial
		h.check("footprint.has_a_shader_material", foot_material != null and foot_material.shader != null)
		h.equal("footprint.cell_mode", DictRead.as_int(foot_material.get_shader_parameter("mode")) if foot_material != null else -1, XxiDeck.MODE_CELL)
	# A number of two digits: one footprint under the whole number, the same size (not the number's width).
	var twelve: MeshInstance3D = deck.make_decal("digit", 12)
	var wide: MeshInstance3D = deck.make_decal("digit", 150)
	if h.check("footprint.numbers_made", twelve != null and wide != null):
		var twelve_foot: MeshInstance3D = twelve.get_child(0) as MeshInstance3D if twelve.get_child_count() > 0 else null
		var wide_foot: MeshInstance3D = wide.get_child(0) as MeshInstance3D if wide.get_child_count() > 0 else null
		h.check("footprint.twelve_has_one", twelve.get_child_count() == 1 and twelve_foot != null and String(twelve_foot.name) == "Deck_digit_cell",
			"%d children" % twelve.get_child_count())
		h.check("footprint.clamped_number_has_one", wide.get_child_count() == 1 and wide_foot != null)
		var number_mesh: PlaneMesh = twelve.mesh as PlaneMesh
		var twelve_mesh: PlaneMesh = twelve_foot.mesh as PlaneMesh if twelve_foot != null else null
		h.check("footprint.under_the_whole_number", number_mesh != null and twelve_mesh != null
			and twelve_mesh.size == Vector2(2.0, 2.0) and number_mesh.size.x < twelve_mesh.size.x,
			"number %s, footprint %s" % [str(number_mesh.size if number_mesh != null else Vector2.ZERO), str(twelve_mesh.size if twelve_mesh != null else Vector2.ZERO)])
		h.check("footprint.shared_between_numbers", foot != null and twelve_foot != null and wide_foot != null
			and foot.mesh == twelve_foot.mesh and twelve_foot.mesh == wide_foot.mesh
			and foot.material_override == twelve_foot.material_override, "one mesh and one material for the footprint")
		twelve.free()
		wide.free()
	# Every other kind is as it was: no child on any other decal.
	var children: PackedStringArray = PackedStringArray()
	for kind: String in KINDS:
		if kind == "digit":
			continue
		var decal: MeshInstance3D = deck.make_decal(kind, 45 if kind == "band" else 7)
		if decal != null:
			if decal.get_child_count() != 0:
				children.append(kind)
			decal.free()
	h.check("footprint.no_other_kind_has_a_child", children.is_empty(), str(children))
	# Without the entry, no footprint; with the cell part off or the deck inactive, no decal at all.
	var plain: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if plain != null:
		var bare: MeshInstance3D = plain.make_decal("digit", 5)
		h.check("footprint.absent_without_the_entry", bare != null and bare.get_child_count() == 0)
		if bare != null:
			bare.free()
	deck.set_off(PackedStringArray(["dkcell"]))
	h.check("footprint.goes_with_dkcell", deck.make_decal("digit", 5) == null)
	deck.set_off(PackedStringArray())
	deck.set_active(false)
	h.check("footprint.goes_with_an_inactive_deck", deck.make_decal("digit", 5) == null)
	deck.set_active(true)
	h.check("footprint.is_no_kind_of_its_own", not deck.covers("digit_cell") and deck.make_decal("digit_cell", 7) == null,
		"`digit_cell` is a pack key under the digit, not a mark GroundSprites can name")
	one.free()
	# The footprint is not a sign of its own: a pack of the footprint alone covers no digits.
	var only: String = _folder(_root.path_join("footprint_only"))
	_png(only.path_join("sign.png"), 8, 8, Color.WHITE)
	_text(only.path_join("deck.json"), JSON.stringify({"schema": "xxi_deck/1", "entries": {"digit_cell": _spec("digit_cell")}}))
	var alone: XxiDeck = _open_hostile(h, "footprint_only", true)
	if alone != null:
		h.check("footprint.alone_covers_no_digit", not alone.covers("digit") and alone.make_decal("digit", 5) == null)


# --- 11 a mission scene: the footprint on a ground, and the same instance toggled -----------------------------------------

## One refresh of *ground* with *s*'s arguments. The children it let go are only queued for deletion, and nothing here runs
## a frame, so they are freed here.
static func _refresh(art: Art, world: World, ground: GroundSprites, s: Situation) -> void:
	var old: Array[Node] = ground.get_children()
	ground.refresh(art, world, s.selected, s.query, s.hover, s.bands, s.player, s.far, true, s.deploying)
	for node: Node in old:
		if is_instance_valid(node):
			node.free()


static func _snapshot(ground: GroundSprites) -> Dictionary[Vector2i, Array]:
	var out: Dictionary[Vector2i, Array] = {}
	for cell: Vector2i in ground.deck_cells():
		out[cell] = ground.deck_drawn_at(cell).duplicate()
	return out


## *snap* without the signs of *kind*.
static func _without(snap: Dictionary[Vector2i, Array], kind: String) -> Dictionary[Vector2i, Array]:
	var out: Dictionary[Vector2i, Array] = {}
	for cell: Vector2i in snap:
		var kept: Array = []
		for named: Variant in snap[cell]:
			if DictRead.as_string(named) != kind:
				kept.append(named)
		if not kept.is_empty():
			out[cell] = kept
	return out


static func _count_kind(snap: Dictionary[Vector2i, Array], kind: String) -> int:
	var n: int = 0
	for cell: Vector2i in snap:
		for named: Variant in snap[cell]:
			n += 1 if DictRead.as_string(named) == kind else 0
	return n


## A Sprite3D has a decal child exactly when it has no texture; the number of those with a decal.
static func _decaled(ground: GroundSprites) -> int:
	var n: int = 0
	for child: Node in ground.get_children():
		var mark: Sprite3D = child as Sprite3D
		if mark != null and mark.get_child_count() > 0:
			n += 1
	return n


## The ground as plain 1997: the same cells, records and sprites as *plain*, every texture kept, no decal, no deck cell.
func _is_plain(h: TestHarness, label: String, ground: GroundSprites, plain: GroundSprites) -> void:
	h.equal(label + ".drawn_cells", ground.drawn_cells(), plain.drawn_cells())
	var records_equal: bool = true
	for cell: Vector2i in plain.drawn_cells():
		records_equal = records_equal and ground.drawn_at(cell) == plain.drawn_at(cell)
	h.check(label + ".drawn_at", records_equal)
	h.equal(label + ".child_count", ground.get_child_count(), plain.get_child_count())
	var problems: PackedStringArray = PackedStringArray()
	for i: int in range(mini(ground.get_child_count(), plain.get_child_count())):
		var g: Sprite3D = ground.get_child(i) as Sprite3D
		var p: Sprite3D = plain.get_child(i) as Sprite3D
		if g == null or p == null:
			problems.append("child %d is no Sprite3D" % i)
			continue
		if g.texture == null or p.texture == null or g.texture.get_size() != p.texture.get_size():
			problems.append("child %d lost its texture" % i)
		if g.get_child_count() != 0:
			problems.append("child %d has %d children" % [i, g.get_child_count()])
		if not (g.position.is_equal_approx(p.position) and g.visible == p.visible):
			problems.append("child %d moved" % i)
	h.check(label + ".textures_kept_no_decals", problems.is_empty(), "; ".join(problems.slice(0, 3)))
	h.check(label + ".deck_cells_empty", ground.deck_cells().is_empty() and _decaled(ground) == 0)


func _deck_scene(h: TestHarness) -> void:
	var loaded: Dictionary = CacheFixture.load_mission("_C_140")
	if loaded.is_empty():
		h.check("scene.cache", false, "no _C_140 in the cache")
		return
	var world: World = loaded["world"]
	var art: Art = Art.open(CacheFixture.paths())
	for slot: int in world.unit_slots():
		var seen: Dictionary = world.unit_view(slot)
		if DictRead.as_int(seen["hp"]) > 0:
			var _ok: bool = world.apply_unit_record(slot, {"visibility": Visibility.FULL})
	var slot: int = _first_of_player(world, 0)
	var enemy: int = _first_of_player(world, UnitState.PLAYER_ALIEN)
	if not h.check("scene.units", slot >= 0 and enemy >= 0, "a marine %d and an alien %d" % [slot, enemy]):
		return
	var query: MoveMapResult = world.submit_move_query(MoveQueryCommand.create(slot))
	var own: Vector2i = _unit_cell(world, slot)
	var hover: Vector2i = NOBODY
	for y: int in range(query.height):
		for x: int in range(query.width):
			if hover.x < 0 and query.is_reachable(x, y) and Vector2i(x, y) != own:
				hover = Vector2i(x, y)
	var bands: Dictionary[Vector2i, int] = {}
	var levels: Array[int] = [30, 31, 32, 33, 34]
	for other: int in world.unit_slots():
		var view: Dictionary = world.unit_view(other)
		var cell: Vector2i = Vector2i(DictRead.as_int(view["x"]), DictRead.as_int(view["y"]))
		if DictRead.as_int(view["hp"]) > 0 and not bands.has(cell) and not levels.is_empty() and cell != own:
			bands[cell] = levels.pop_front()
	var s: Situation = _sit("toggle", slot, query, hover)
	s.bands = bands

	# The footprint on a real ground: the sprite counts are the full pack's, the footprint hangs under each digit's decal.
	var footprint: XxiDeck = _deck(h, _root.path_join("footprint"), "d", PackedStringArray())
	if footprint != null:
		var f: Outcome = _compare(h, art, world, _sit("f_footprint", slot, query, hover), footprint, PackedStringArray(), PackedStringArray())
		var digits: int = f.count(f.marks, "digit")
		var feet: int = 0
		var strays: int = 0
		var deep_sprites: int = 0
		for child: Node in f.decked.get_children():
			deep_sprites += 1 if child.get_child_count() > 1 else 0
			for decal: Node in child.get_children():
				for foot: Node in decal.get_children():
					feet += 1 if String(foot.name) == "Deck_digit_cell" and String(decal.name) == "Deck_digit" else 0
					strays += 0 if String(foot.name) == "Deck_digit_cell" else 1
		h.check("f_footprint.one_footprint_under_each_digit", digits >= 1 and feet == digits and strays == 0,
			"%d digits, %d footprints, %d strays" % [digits, feet, strays])
		h.check("f_footprint.decals_hang_from_the_decal_not_the_sprite", deep_sprites == 0, "%d sprites with more than the one decal" % deep_sprites)
		f.release()

	# The same instance toggled: deck on, off, on; then the band part off, deck off, on, parts clear.
	var deck: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if deck == null:
		return
	var plain: GroundSprites = GroundSprites.new()
	_refresh(art, world, plain, s)
	var ground: GroundSprites = GroundSprites.new()
	ground.deck = deck
	_refresh(art, world, ground, s)
	var first: Dictionary[Vector2i, Array] = _snapshot(ground)
	h.check("toggle.first_refresh_laid_the_signs", _count_kind(first, "digit") >= 1 and _count_kind(first, "hover") == 1
		and _count_kind(first, "own") == 1 and _count_kind(first, "band") >= 1 and ground.get_child_count() == plain.get_child_count(),
		str(first.size()))
	var decaled_first: int = _decaled(ground)
	h.check("toggle.first_refresh_decals", decaled_first >= 4, "%d sprites carry a decal" % decaled_first)
	deck.set_active(false)
	_refresh(art, world, ground, s)
	_is_plain(h, "toggle.off", ground, plain)
	deck.set_active(true)
	_refresh(art, world, ground, s)
	h.equal("toggle.on_again_same_cells", _snapshot(ground), first)
	h.check("toggle.on_again_decals_back", _decaled(ground) == decaled_first and ground.get_child_count() == plain.get_child_count(),
		"%d / %d" % [_decaled(ground), decaled_first])
	var records_equal: bool = ground.drawn_cells() == plain.drawn_cells()
	for cell: Vector2i in plain.drawn_cells():
		records_equal = records_equal and ground.drawn_at(cell) == plain.drawn_at(cell)
	h.check("toggle.on_again_same_1997_records", records_equal, "the deck changes no record")
	# The band part, toggled on the same instance.
	deck.set_off(PackedStringArray(["dkband"]))
	_refresh(art, world, ground, s)
	var no_band: Dictionary[Vector2i, Array] = _snapshot(ground)
	h.equal("toggle.band_off_is_the_first_without_bands", no_band, _without(first, "band"))
	h.check("toggle.band_off_bands_stay_1997", _count_kind(no_band, "band") == 0 and _count_kind(first, "band") >= 1
		and _decaled(ground) == decaled_first - _count_kind(first, "band")
		and ground.get_child_count() == plain.get_child_count(), "%d decals" % _decaled(ground))
	deck.set_active(false)
	_refresh(art, world, ground, s)
	_is_plain(h, "toggle.band_off_then_off", ground, plain)
	deck.set_active(true)
	_refresh(art, world, ground, s)
	h.equal("toggle.band_off_then_on", _snapshot(ground), no_band)
	deck.set_off(PackedStringArray())
	_refresh(art, world, ground, s)
	h.equal("toggle.parts_cleared_all_back", _snapshot(ground), first)
	h.equal("toggle.parts_cleared_decals", _decaled(ground), decaled_first)
	# And once more off, to leave nothing in the instance but 1997.
	deck.set_active(false)
	_refresh(art, world, ground, s)
	_is_plain(h, "toggle.off_at_the_end", ground, plain)
	plain.free()
	ground.free()


# --- 3, 4, 5, 7 on a real mission -----------------------------------------------------------------------------------

static func _first_of_player(world: World, player: int) -> int:
	for slot: int in world.unit_slots():
		var view: Dictionary = world.unit_view(slot)
		if DictRead.as_int(view["player"]) == player and DictRead.as_int(view["hp"]) > 0:
			return slot
	return -1


static func _unit_cell(world: World, slot: int) -> Vector2i:
	var view: Dictionary = world.unit_view(slot)
	return Vector2i(DictRead.as_int(view["x"]), DictRead.as_int(view["y"]))


static func _sit(label: String, selected: int, query: MoveMapResult, hover: Vector2i, player: int = 0, far: bool = false,
		deploying: bool = false) -> Situation:
	var s: Situation = Situation.new()
	s.label = label
	s.selected = selected
	s.query = query
	s.hover = hover
	s.player = player
	s.far = far
	s.deploying = deploying
	return s


## The 1997 element's kind, from the table of the module's header and the cell's state (`mp1` carries the digit, the warp
## and the deployment dot under different states, so the state tells them apart).
static func _kind_of(lib: String, element: int, state: int) -> String:
	if lib == "mp":
		if element >= 43 and element <= 47:
			return "band"
		match element:
			48:
				return "hover"
			49:
				return "defend"
			50:
				return "jam"
			51:
				return "own"
			54:
				return "panic"
		return ""
	if lib == "mp1":
		if state == 10:
			return "digit"
		if state == 60:
			return "warp"
		if state >= 70 and state <= 73:
			return "deploy"
	return ""


func _live(h: TestHarness) -> void:
	var loaded: Dictionary = CacheFixture.load_mission("_C_140")
	if loaded.is_empty():
		h.check("live.cache", false, "no _C_140 in the cache")
		return
	var world: World = loaded["world"]
	var art: Art = Art.open(CacheFixture.paths())
	var full: String = _root.path_join("full")
	var deck: XxiDeck = _deck(h, full, "d", PackedStringArray())
	if deck == null:
		return
	# Everyone is seen, so a band can stand on any body.
	for slot: int in world.unit_slots():
		var seen: Dictionary = world.unit_view(slot)
		if DictRead.as_int(seen["hp"]) > 0:
			var _ok: bool = world.apply_unit_record(slot, {"visibility": Visibility.FULL})
	var slot: int = _first_of_player(world, 0)
	var enemy: int = _first_of_player(world, UnitState.PLAYER_ALIEN)
	if not h.check("live.units", slot >= 0 and enemy >= 0, "a marine %d and an alien %d on _C_140" % [slot, enemy]):
		return
	var query: MoveMapResult = world.submit_move_query(MoveQueryCommand.create(slot))
	var own: Vector2i = _unit_cell(world, slot)
	var hover: Vector2i = NOBODY
	for y: int in range(query.height):
		for x: int in range(query.width):
			if hover.x < 0 and query.is_reachable(x, y) and Vector2i(x, y) != own:
				hover = Vector2i(x, y)
	h.check("live.reachable_cell", hover.x >= 0, "the selected marine can walk somewhere")
	# No reachable cell may carry a number the deck would read as a 1997 marker element.
	var most: int = 0
	for y: int in range(query.height):
		for x: int in range(query.width):
			if query.is_reachable(x, y):
				most = maxi(most, query.mp_left_at(x, y))
	h.check("live.digits_stay_below_the_marker_elements", most < 43, "largest movement-point digit %d" % most)

	# (a) a soldier selected, the pointer on a reachable cell: digits, the pointer's frame, the own cell.
	var a: Outcome = _compare(h, art, world, _sit("a_selected", slot, query, hover), deck, PackedStringArray(), PackedStringArray())
	h.check("a_selected.has_digits_hover_and_own", a.count(a.marks, "digit") >= 1 and a.count(a.marks, "hover") == 1
		and a.count(a.marks, "own") == 1, str(a.marks))
	h.equal("a_selected.every_mark_a_deck_sign", a.decals, a.marks, "the full pack covers every kind drawn here")
	h.equal("a_selected.digits_are_the_fill", a.count(a.marks, "digit"), query.reachable_count() - 1 + query.warp_count(),
		"the fill's cells but the mover's own")
	_moves(h, a, own, hover)
	a.release()
	var a2: Outcome = _compare(h, art, world, _sit("a_no_pointer", slot, query, NOBODY), deck, PackedStringArray(), PackedStringArray())
	h.check("a_no_pointer.own_cell_only", a2.count(a2.marks, "own") == 1 and a2.count(a2.marks, "digit") == 0
		and a2.count(a2.marks, "hover") == 0, "the digits wait for the pointer: %s" % str(a2.marks))
	a2.release()

	# (b) bands: one per level over bodies (the aimed enemy gets 33), the pointer on the enemy. All four treatments.
	var enemy_cell: Vector2i = _unit_cell(world, enemy)
	var bands: Dictionary[Vector2i, int] = {enemy_cell: 33}
	var levels: Array[int] = [30, 31, 32, 34]
	for other: int in world.unit_slots():
		var view: Dictionary = world.unit_view(other)
		var cell: Vector2i = Vector2i(DictRead.as_int(view["x"]), DictRead.as_int(view["y"]))
		if DictRead.as_int(view["hp"]) > 0 and not bands.has(cell) and not levels.is_empty() and cell != own:
			bands[cell] = levels.pop_front()
	for treatment: String in TREATMENTS:
		var banded: XxiDeck = _deck(h, full, treatment, PackedStringArray())
		if banded == null:
			continue
		var s: Situation = _sit("b_bands_" + treatment, slot, query, enemy_cell)
		s.bands = bands
		var b: Outcome = _compare(h, art, world, s, banded, PackedStringArray(), PackedStringArray())
		h.check("b_bands_%s.one_sign_per_banded_body" % treatment, b.count(b.marks, "band") == bands.size()
			and b.count(b.decals, "band") == bands.size() and b.count(b.marks, "digit") == 0
			and b.count(b.marks, "hover") == 1, "%d bands: %s" % [bands.size(), str(b.marks)])
		if treatment == "d":
			_blink(h, b, enemy_cell, "Deck_band_d_4", "the hovered band")
		b.release()
	h.check("b_bands.five_levels_when_the_mission_has_five_bodies", bands.size() >= 5 or world.unit_slots().size() < 5,
		"%d bands" % bands.size())

	# (c) near marks and (d)/(e) need the deployment cells and the warp, set on a world of their own below.
	_scene_with_everything(h, art, deck)


## The mission loaded afresh with the deployment cells, a warp cell, a victory-point letter and the near marks put in
## place, then the rest of the situations on it.
func _scene_with_everything(h: TestHarness, art: Art, deck: XxiDeck) -> void:
	var loaded: Dictionary = CacheFixture.load_mission("_C_140")
	var world: World = loaded["world"]
	var full: String = _root.path_join("full")
	for slot: int in world.unit_slots():
		var seen: Dictionary = world.unit_view(slot)
		if DictRead.as_int(seen["hp"]) > 0:
			var _ok: bool = world.apply_unit_record(slot, {"visibility": Visibility.FULL})
	var cells_before: int = world.deployment_cells(0).size()
	# Deployment cells: action point == player + 1 (World.DEPLOYMENT_ACTION_POINT_BIAS), one per player along row 1.
	for player: int in range(4):
		world.state.set_action_point(world.state.index_of(1 + player, 1), player + 1)
	var deploy_ok: bool = true
	for player: int in range(4):
		deploy_ok = deploy_ok and world.deployment_cells(player).has(Vector2i(1 + player, 1))
	h.check("deploy.cells_in_place", deploy_ok, "the mission itself has %d for player 0; the test adds one per player" % cells_before)
	var letter_cell: Vector2i = Vector2i(world.resource.width - 2, 2)
	world.state.set_action_point(world.state.index_of(letter_cell.x, letter_cell.y), 80)
	var letter: int = HudTables.vp_letter(80)
	h.check("far.letter_is_no_deck_element", letter >= 0 and (letter < 43 or letter > 54), "vp letter element %d" % letter)

	var slot: int = _first_of_player(world, 0)
	var query: MoveMapResult = world.submit_move_query(MoveQueryCommand.create(slot))
	var own: Vector2i = _unit_cell(world, slot)
	var hover: Vector2i = NOBODY
	for y: int in range(query.height):
		for x: int in range(query.width):
			if hover.x < 0 and query.is_reachable(x, y) and Vector2i(x, y) != own:
				hover = Vector2i(x, y)
	# A warp cell: the query's own copy with one cell turned to state 60.
	var warp_cell: Vector2i = Vector2i(world.resource.width - 1, world.resource.height - 1)
	var states: PackedByteArray = query.states()
	states[query.index_of(warp_cell.x, warp_cell.y)] = MoveMapResult.STATE_WARP
	var warp_query: MoveMapResult = MoveMapResult.create(query.width, query.height, query.mp, states, query.mp_left(), false, 0)
	h.check("warp.cell_in_place", warp_query.is_warp_target(warp_cell.x, warp_cell.y), str(warp_cell))

	# (d) the deployment cells, each player's state 70..73.
	for player: int in range(4):
		var s: Situation = _sit("d_deploy_p%d" % player, -1, null, NOBODY, player, false, true)
		var d: Outcome = _compare(h, art, world, s, deck, PackedStringArray(), PackedStringArray())
		h.check("d_deploy_p%d.dot_on_the_cell" % player, d.count(d.marks, "deploy") >= 1
			and d.count(d.decals, "deploy") == d.count(d.marks, "deploy")
			and d.decked.deck_drawn_at(Vector2i(1 + player, 1)).has("deploy"), str(d.marks))
		d.release()
	var idle: Outcome = _compare(h, art, world, _sit("d_not_deploying", -1, null, NOBODY, 0, false, false), deck,
		PackedStringArray(), PackedStringArray())
	h.check("d_not_deploying.no_dots", idle.count(idle.marks, "deploy") == 0 and idle.decked.deck_cells().is_empty(),
		"the place interface is not up: %s" % str(idle.marks))
	idle.release()

	# (c) near marks. Units by slot: the first marine defends, the second panics with a jammed weapon, the third (if any)
	# has a jam only.
	var marines: Array[int] = []
	for other: int in world.unit_slots():
		var view: Dictionary = world.unit_view(other)
		if DictRead.as_int(view["player"]) == 0 and DictRead.as_int(view["hp"]) > 0:
			marines.append(other)
	if not h.check("near.marines", marines.size() >= 2, "%d marines on _C_140" % marines.size()):
		return
	var _d: bool = world.apply_unit_record(marines[0], {"action_state": HudTables.ACTION_DEFENDING, "malfunction": 0})
	var _p: bool = world.apply_unit_record(marines[1], {"action_state": HudTables.ACTION_PANIC, "malfunction": 1})
	var jams: int = 1
	if marines.size() >= 3:
		var _j: bool = world.apply_unit_record(marines[2], {"action_state": 0, "malfunction": 1})
		jams += 1
	var near: Outcome = _compare(h, art, world, _sit("c_near_marks", -1, null, NOBODY), deck, PackedStringArray(), PackedStringArray())
	h.equal("c_near_marks.counts", [near.count(near.marks, "defend"), near.count(near.marks, "panic"), near.count(near.marks, "jam")],
		[1, 1, jams], "defending, panic, jam; nothing else on the floor")
	h.equal("c_near_marks.all_signs", near.decals, near.marks)
	near.release()
	var also: Outcome = _compare(h, art, world, _sit("c_near_and_own", marines[0], query, NOBODY), deck, PackedStringArray(), PackedStringArray())
	h.check("c_near_and_own.two_signs_on_one_cell", also.decked.deck_drawn_at(_unit_cell(world, marines[0])) == ["own", "defend"],
		str(also.decked.deck_drawn_at(_unit_cell(world, marines[0]))))
	also.release()

	# (e) the far view: flags and letters are never deck signs.
	var far: Outcome = _compare(h, art, world, _sit("e_far", -1, null, NOBODY, 0, true), deck, PackedStringArray(), PackedStringArray())
	var flags: int = 0
	var letters: int = 0
	for cell: Vector2i in far.plain.drawn_cells():
		for sprite: Variant in far.plain.drawn_at(cell):
			var pair: Array = DictRead.as_array(sprite)
			flags += 1 if DictRead.as_string(pair[0]) == HudTables.LIB_FAR else 0
			letters += 1 if DictRead.as_string(pair[0]) == "mp" and DictRead.as_int(pair[1]) == letter else 0
	h.check("e_far.flags_and_a_letter_drawn", flags >= marines.size() and letters >= 1, "%d flags, %d letters" % [flags, letters])
	h.check("e_far.no_deck_signs_at_all", far.decked.deck_cells().is_empty() and far.decals.is_empty(),
		"%s / %s" % [str(far.decals), str(far.decked.deck_cells())])
	far.release()
	var far_selected: Outcome = _compare(h, art, world, _sit("e_far_selected", slot, query, hover, 0, true), deck,
		PackedStringArray(), PackedStringArray())
	h.check("e_far_selected.selection_marks_as_in_1997", far_selected.count(far_selected.marks, "own") == 1,
		"the overlay draws the selection's cells in the far view too (as 1997), flags stay sprites: %s" % str(far_selected.marks))
	far_selected.release()

	# Everything at once: digits, the pointer's frame, the own cell, a warp, deployment, bands, the three near marks.
	var enemy: int = _first_of_player(world, UnitState.PLAYER_ALIEN)
	var bands: Dictionary[Vector2i, int] = {}
	var next_state: int = 30
	for other: int in world.unit_slots():
		var view: Dictionary = world.unit_view(other)
		var cell: Vector2i = Vector2i(DictRead.as_int(view["x"]), DictRead.as_int(view["y"]))
		if DictRead.as_int(view["hp"]) > 0 and DictRead.as_int(view["player"]) != 0 and not bands.has(cell) and next_state <= 34:
			bands[cell] = next_state
			next_state += 1
	h.check("all.bands", enemy >= 0 and not bands.is_empty(), "%d bands" % bands.size())
	var all: Situation = _sit("all", slot, warp_query, hover, 0, false, true)
	all.bands = bands
	var every: Outcome = _compare(h, art, world, all, deck, PackedStringArray(), PackedStringArray())
	var missing_kinds: PackedStringArray = PackedStringArray()
	for kind: String in KINDS:
		if every.count(every.marks, kind) == 0:
			missing_kinds.append(kind)
	h.check("all.every_kind_on_the_floor", missing_kinds.is_empty(), "never drawn here: %s" % str(missing_kinds))
	h.equal("all.every_mark_a_deck_sign", every.decals, every.marks)
	every.release()

	# 4. Parts, an inactive deck and a missing sign hand the marks back, each on its own.
	for part: String in PARTS:
		var off_deck: XxiDeck = _deck(h, full, "d", PackedStringArray([part]))
		if off_deck == null:
			continue
		all.label = "parts_" + part
		var p: Outcome = _compare(h, art, world, all, off_deck, PackedStringArray([part]), PackedStringArray())
		var kinds_of_part: int = 0
		var replaced: int = 0
		for kind: String in KINDS:
			if _part(kind) == part:
				kinds_of_part += p.count(p.marks, kind)
				replaced += p.count(p.decals, kind)
		h.check("parts_%s.that_part_left_to_1997" % part, kinds_of_part >= 1 and replaced == 0,
			"%d marks of the part, %d replaced" % [kinds_of_part, replaced])
		h.check("parts_%s.the_rest_is_still_signs" % part, p.decked.deck_cells().size() >= 1 and _others_replaced(p, part),
			str(p.decals))
		p.release()
	var band_off: XxiDeck = _deck(h, full, "d", PackedStringArray(["dkband"]))
	if band_off != null:
		all.label = "parts_dkband"
		var no_band: Outcome = _compare(h, art, world, all, band_off, PackedStringArray(["dkband"]), PackedStringArray())
		var bare: bool = no_band.count(no_band.marks, "band") >= 1
		for cell: Vector2i in bands:
			for kind: Variant in no_band.decked.deck_drawn_at(cell):
				bare = bare and DictRead.as_string(kind) != "band"
		h.check("parts_dkband.band_cells_have_no_decal", bare, "the band cells keep their 1997 sprites")
		no_band.release()
	var all_off: XxiDeck = _deck(h, full, "d", PackedStringArray(PARTS))
	if all_off != null:
		all.label = "parts_all"
		var nothing: Outcome = _compare(h, art, world, all, all_off, PackedStringArray(PARTS), PackedStringArray())
		h.check("parts_all.nothing_replaced", nothing.decals.is_empty() and nothing.decked.deck_cells().is_empty()
			and not nothing.marks.is_empty(), str(nothing.decals))
		nothing.release()
	var idle_deck: XxiDeck = _deck(h, full, "d", PackedStringArray())
	if idle_deck != null:
		idle_deck.set_active(false)
		all.label = "inactive"
		var inactive: Outcome = _compare(h, art, world, all, idle_deck, PackedStringArray(), PackedStringArray())
		h.check("inactive.identical_to_plain", inactive.decals.is_empty() and inactive.decked.deck_cells().is_empty()
			and not inactive.marks.is_empty(), str(inactive.decals))
		inactive.release()
	var partial: XxiDeck = _deck(h, _root.path_join("partial"), "d", PackedStringArray())
	if partial != null:
		all.label = "partial"
		var some: Outcome = _compare(h, art, world, all, partial, PackedStringArray(),
			PackedStringArray(["jam", "panic", "digit", "band_d_3"]))
		h.check("partial.missing_signs_stay_1997", some.count(some.marks, "jam") >= 1 and some.count(some.decals, "jam") == 0
			and some.count(some.decals, "panic") == 0 and some.count(some.decals, "digit") == 0
			and some.count(some.decals, "own") == 1 and some.count(some.decals, "band") == some.count(some.marks, "band") - 1,
			"marks %s, signs %s" % [str(some.marks), str(some.decals)])
		some.release()


## Every kind of every other part was replaced as often as it was drawn.
func _others_replaced(outcome: Outcome, part: String) -> bool:
	for kind: String in KINDS:
		if _part(kind) != part and outcome.count(outcome.decals, kind) != outcome.count(outcome.marks, kind):
			return false
	return true


## One situation, drawn twice with the same arguments: without the deck and with it. Every check of 3 and 7 is here.
func _compare(h: TestHarness, art: Art, world: World, s: Situation, deck: XxiDeck, off: PackedStringArray,
		missing: PackedStringArray) -> Outcome:
	var out: Outcome = Outcome.new()
	var label: String = s.label
	# 7: what the game holds before.
	var hash_before: String = world.canonical_hash_hex()
	var view_before: Dictionary = {}
	var query_before: MoveMapResult = null
	if s.selected >= 0 and world.has_unit(s.selected):
		view_before = world.unit_view(s.selected)
		query_before = world.submit_move_query(MoveQueryCommand.create(s.selected))
	var held_states: PackedByteArray = s.query.states() if s.query != null else PackedByteArray()
	var plain: GroundSprites = GroundSprites.new()
	plain.refresh(art, world, s.selected, s.query, s.hover, s.bands, s.player, s.far, true, s.deploying)
	var decked: GroundSprites = GroundSprites.new()
	decked.deck = deck
	decked.refresh(art, world, s.selected, s.query, s.hover, s.bands, s.player, s.far, true, s.deploying)
	out.plain = plain
	out.decked = decked

	# Same cells, same records, same number of marks, same blink list (by what tick does, in _blink).
	h.equal(label + ".drawn_cells_equal", decked.drawn_cells(), plain.drawn_cells())
	var records_equal: bool = true
	for cell: Vector2i in plain.drawn_cells():
		records_equal = records_equal and decked.drawn_at(cell) == plain.drawn_at(cell)
	h.check(label + ".drawn_at_equal", records_equal, "every cell's [library, element] list")
	h.equal(label + ".child_count_equal", decked.get_child_count(), plain.get_child_count())
	h.check(label + ".plain_has_no_deck", plain.deck_cells().is_empty(), "deck is null by default")

	# Which cell each Sprite3D is on: the cell centre's x and z (the lift and the height are y).
	var at: Dictionary[Vector2, Vector2i] = {}
	for cell: Vector2i in plain.drawn_cells():
		var centre: Vector3 = WorldSpace.cell_centre(cell.x, cell.y, 0)
		at[Vector2(centre.x, centre.z)] = cell
	var states: Dictionary[Vector2i, int] = GroundSprites.cell_states(world, s.selected, s.query, s.bands,
		s.player if s.deploying and s.player >= 0 and s.player <= HudTables.FAR_PLAYER_MAX else -1)
	var problems: PackedStringArray = PackedStringArray()
	var placed: Dictionary[Vector2i, int] = {}
	var expected: Dictionary[Vector2i, Array] = {}
	var count: int = mini(plain.get_child_count(), decked.get_child_count())
	for i: int in range(count):
		var p: Sprite3D = plain.get_child(i) as Sprite3D
		var d: Sprite3D = decked.get_child(i) as Sprite3D
		if p == null or d == null:
			problems.append("child %d is not a Sprite3D" % i)
			continue
		var key: Vector2 = Vector2(p.position.x, p.position.z)
		if not at.has(key):
			problems.append("child %d is on no drawn cell" % i)
			continue
		var cell: Vector2i = at[key]
		var nth: int = placed[cell] if placed.has(cell) else 0
		placed[cell] = nth + 1
		var records: Array = plain.drawn_at(cell)
		if nth >= records.size():
			problems.append("%s has more sprites than records" % str(cell))
			continue
		var pair: Array = DictRead.as_array(records[nth])
		var lib: String = DictRead.as_string(pair[0])
		var element: int = DictRead.as_int(pair[1])
		var kind: String = _kind_of(lib, element, DictRead.as_int(states.get(cell, 0)))
		var sign_key: String = _key_of(kind, element, deck.band_treatment)
		var covered: bool = not kind.is_empty() and deck.active and not off.has(_part(kind)) and not missing.has(sign_key)
		if not kind.is_empty():
			out.marks[kind] = out.count(out.marks, kind) + 1
		# The sprite itself is the 1997 one in both.
		if p.texture == null:
			problems.append("plain mark %d on %s has no texture" % [i, str(cell)])
		if not (d.position.is_equal_approx(p.position) and d.offset.is_equal_approx(p.offset)
				and is_equal_approx(d.pixel_size, p.pixel_size) and d.visible == p.visible
				and d.no_depth_test == p.no_depth_test and d.fixed_size == p.fixed_size and d.centered == p.centered):
			problems.append("mark %d on %s differs from the plain sprite" % [i, str(cell)])
		if covered:
			out.decals[kind] = out.count(out.decals, kind) + 1
			var list: Array = expected[cell] if expected.has(cell) else []
			list.append(kind)
			expected[cell] = list
			if d.texture != null:
				problems.append("%s %s keeps its 1997 texture" % [kind, str(cell)])
			var decal: MeshInstance3D = d.get_child(0) as MeshInstance3D if d.get_child_count() > 0 else null
			if d.get_child_count() != 1 or decal == null:
				problems.append("%s %s has %d children, want one MeshInstance3D" % [kind, str(cell), d.get_child_count()])
			else:
				var want_name: String = "Deck_" + sign_key
				if String(decal.name) != want_name:
					problems.append("%s %s decal is '%s', want '%s'" % [kind, str(cell), decal.name, want_name])
				if kind == "digit":
					var reference: MeshInstance3D = deck.make_decal("digit", element)
					if reference == null or decal.mesh != reference.mesh:
						problems.append("digit %s is not the number %d" % [str(cell), element])
					if reference != null:
						reference.free()
		else:
			if d.texture == null or p.texture == null or d.texture.get_size() != p.texture.get_size():
				problems.append("%s%s %s lost its 1997 texture" % [lib, str(element), str(cell)])
			if d.get_child_count() != 0:
				problems.append("%s%s %s has a decal it should not" % [lib, str(element), str(cell)])
	h.check(label + ".every_mark_is_1997_or_one_deck_sign", problems.is_empty(), "; ".join(problems.slice(0, 3)))
	# The kinds the deck says it laid are exactly those.
	var got_cells: Array[Vector2i] = decked.deck_cells()
	var same_cells: bool = got_cells.size() == expected.size()
	var same_kinds: bool = true
	for cell: Vector2i in expected:
		same_cells = same_cells and got_cells.has(cell)
		same_kinds = same_kinds and decked.deck_drawn_at(cell) == expected[cell]
	h.check(label + ".deck_cells_are_the_covered_marks", same_cells and same_kinds,
		"%d cells expected, deck says %d" % [expected.size(), got_cells.size()])
	h.check(label + ".no_deck_sign_without_a_decal", decked.deck_drawn_at(Vector2i(-7, -7)).is_empty())

	# 7: the game after.
	h.equal(label + ".world_hash_unchanged", world.canonical_hash_hex(), hash_before)
	if query_before != null:
		h.equal(label + ".unit_unchanged", world.unit_view(s.selected), view_before)
		var query_after: MoveMapResult = world.submit_move_query(MoveQueryCommand.create(s.selected))
		h.check(label + ".move_query_unchanged", query_after.states() == query_before.states()
			and query_after.mp_left() == query_before.mp_left(), "the fill is the fill it was")
	if s.query != null:
		h.check(label + ".query_object_unchanged", s.query.states() == held_states)
	return out


## The marks of a ground on a cell, drawing order.
static func _marks_at(ground: GroundSprites, cell: Vector2i) -> Array[Sprite3D]:
	var out: Array[Sprite3D] = []
	var centre: Vector3 = WorldSpace.cell_centre(cell.x, cell.y, 0)
	for child: Node in ground.get_children():
		var mark: Sprite3D = child as Sprite3D
		if mark != null and is_equal_approx(mark.position.x, centre.x) and is_equal_approx(mark.position.z, centre.z):
			out.append(mark)
	return out


static func _decal_of(mark: Sprite3D) -> MeshInstance3D:
	for child: Node in mark.get_children():
		var decal: MeshInstance3D = child as MeshInstance3D
		if decal != null:
			return decal
	return null


## The mark on *cell* whose decal is named *decal_name*, or null.
static func _sprite_named(ground: GroundSprites, cell: Vector2i, decal_name: String) -> Sprite3D:
	for mark: Sprite3D in _marks_at(ground, cell):
		var decal: MeshInstance3D = _decal_of(mark)
		if decal != null and String(decal.name) == decal_name:
			return mark
	return null


## Where a node is in the world: its own transform times its parents' (the overlays hang from no tree here -- the suites run
## inside `_initialize`, before the root is in one, so `global_position` and `is_visible_in_tree()` answer nothing).
static func _world_of(node: Node3D) -> Vector3:
	var at: Transform3D = node.transform
	var up: Node3D = node.get_parent() as Node3D
	while up != null:
		at = up.transform * at
		up = up.get_parent() as Node3D
	return at.origin


## What `is_visible_in_tree()` would say: the node and every Node3D above it are visible.
static func _shown(node: Node3D) -> bool:
	var up: Node3D = node
	while up != null:
		if not up.visible:
			return false
		up = up.get_parent() as Node3D
	return true


# --- 5 moves with the mark ------------------------------------------------------------------------------------------

func _moves(h: TestHarness, out: Outcome, own: Vector2i, hover: Vector2i) -> void:
	var sprite: Sprite3D = _sprite_named(out.decked, own, "Deck_own")
	if not h.check("moves.own_sign_found", sprite != null, "the selected soldier's cell"):
		return
	var index: int = _marks_at(out.decked, own).find(sprite)
	var twin: Sprite3D = _marks_at(out.plain, own)[index] if index >= 0 else null
	var decal: MeshInstance3D = _decal_of(sprite)
	var local_before: Vector3 = decal.position
	var at_before: Vector3 = _world_of(sprite)
	h.check("moves.decal_rides_on_its_sprite", _world_of(decal).is_equal_approx(_world_of(sprite) + local_before),
		"%s on %s" % [str(_world_of(decal)), str(_world_of(sprite))])
	var one_field: Vector3i = Vector3i(WorldSpace.WORLD_UNITS_PER_FIELD, 0, 0)
	var moved_deck: int = out.decked.shift_cells([own] as Array[Vector2i], one_field)
	var moved_plain: int = out.plain.shift_cells([own] as Array[Vector2i], one_field)
	h.check("moves.shift_counts_equal", moved_deck >= 1 and moved_deck == moved_plain, "%d / %d" % [moved_deck, moved_plain])
	var by: Vector3 = Vector3(WorldSpace.FIELD_METRES, 0.0, 0.0)
	h.check("moves.sprite_moved_a_field", _world_of(sprite).is_equal_approx(at_before + by), str(_world_of(sprite)))
	h.check("moves.decal_moved_with_it", _world_of(decal).is_equal_approx(at_before + by + local_before)
		and decal.position.is_equal_approx(local_before), "the decal's own offset is untouched, its parent carried it")
	h.check("moves.plain_sprite_moved_the_same", twin != null and _world_of(twin).is_equal_approx(at_before + by))
	var _back: int = out.decked.shift_cells([own] as Array[Vector2i], Vector3i.ZERO)
	h.check("moves.zero_puts_it_back", _world_of(sprite).is_equal_approx(at_before)
		and _world_of(decal).is_equal_approx(at_before + local_before))
	h.equal("moves.a_cell_without_marks", out.decked.shift_cells([Vector2i(-3, -3)] as Array[Vector2i], one_field), 0)
	_blink(h, out, hover, "Deck_digit", "the hovered digit")


## The blink: tick(true) hides the hovered mark and so its decal, tick(false) shows both again; the other marks stay.
func _blink(h: TestHarness, out: Outcome, cell: Vector2i, decal_name: String, what: String) -> void:
	var sprite: Sprite3D = _sprite_named(out.decked, cell, decal_name)
	var frame: Sprite3D = _sprite_named(out.decked, cell, "Deck_hover")
	if not h.check("blink.found_" + decal_name, sprite != null, what):
		return
	var decal: MeshInstance3D = _decal_of(sprite)
	var index: int = _marks_at(out.decked, cell).find(sprite)
	var twin: Sprite3D = _marks_at(out.plain, cell)[index] if index >= 0 else null
	h.check("blink.shown_at_first_" + decal_name, sprite.visible and _shown(decal), what)
	out.decked.tick(true)
	out.plain.tick(true)
	h.check("blink.odd_hides_the_sprite_and_its_decal_" + decal_name, not sprite.visible and not _shown(decal), what)
	h.check("blink.the_frame_stays_" + decal_name, frame == null or (frame.visible and _shown(_decal_of(frame))),
		"the pointer's frame is not on the blink list")
	h.check("blink.the_1997_sprite_blinks_the_same_" + decal_name, twin != null and not twin.visible, "the plain overlay's twin")
	out.decked.tick(false)
	out.plain.tick(false)
	h.check("blink.even_shows_it_again_" + decal_name, sprite.visible and _shown(decal)
		and twin != null and twin.visible, what)


# --- 11 round 5: the sign hangs from the target frame, the far side fades, the digits keep a readable size --------------

func _write_r5_packs() -> void:
	var schema: String = "xxi_deck/1"
	var entries: Dictionary = {}
	for key: String in _all_keys():
		entries[key] = _spec(key)
	var band: Dictionary = _spec("band_d_3")
	band["edge_cells"] = 0.55
	entries["band_d_3"] = band
	var hover: Dictionary = _spec("hover")
	hover["far_fade"] = 0.4
	entries["hover"] = hover
	_hostile_pack("r5_good", {"schema": schema, "entries": entries, "digits": {"files": _digit_names(), "height_cells": 0.5,
		"persp_k": 0.7, "scale_min": 0.4, "scale_max": 2.5}}, true)
	var bad_band: Dictionary = _spec("band_d_3")
	bad_band["edge_cells"] = [1]
	var bad_hover: Dictionary = _spec("hover")
	bad_hover["far_fade"] = "x"
	_hostile_pack("r5_bad", {"schema": schema, "entries": {"band_d_3": bad_band, "hover": bad_hover}, "digits": {"files": _digit_names(),
		"persp_k": "x", "scale_min": {}, "scale_max": null}}, true)
	var wild_band: Dictionary = _spec("band_d_3")
	wild_band["edge_cells"] = -2.0
	var wild_hover: Dictionary = _spec("hover")
	wild_hover["far_fade"] = 7.0
	_hostile_pack("r5_range", {"schema": schema, "entries": {"band_d_3": wild_band, "hover": wild_hover}, "digits": {"files": _digit_names(),
		"persp_k": 5.0, "scale_min": -3.0, "scale_max": 99.0}}, true)
	var huge_band: Dictionary = _spec("band_d_3")
	huge_band["edge_cells"] = 99.0
	var low_hover: Dictionary = _spec("hover")
	low_hover["far_fade"] = -3.0
	_hostile_pack("r5_range2", {"schema": schema, "entries": {"band_d_3": huge_band, "hover": low_hover}, "digits": {"files": _digit_names(),
		"persp_k": -1.0, "scale_min": 5.0, "scale_max": 0.2}}, true)


static func _param(decal: MeshInstance3D, name: String) -> float:
	var value: Variant = (decal.material_override as ShaderMaterial).get_shader_parameter(name)
	return 0.0 if value == null else DictRead.as_float(value)   # a parameter never set reads null (the shader's default then rules)


func _r5_values(h: TestHarness, name: String, expected: Array) -> void:
	var deck: XxiDeck = _open_hostile(h, name, true)
	if deck == null:
		return
	deck.band_treatment = "d"
	var band: MeshInstance3D = deck.make_decal("band", 45)
	var hover: MeshInstance3D = deck.make_decal("hover", 0)
	var digit: MeshInstance3D = deck.make_decal("digit", 7)
	if h.check("round5.%s_decals" % name, band != null and hover != null and digit != null):
		var got: Array = [_param(band, "edge_m"), _param(hover, "far_fade"), _param(digit, "persp_k"), _param(digit, "scale_min"),
			_param(digit, "scale_max"), _param(band, "persp_k")]
		var same: bool = got.size() == expected.size()
		for i: int in mini(got.size(), expected.size()):
			same = same and is_equal_approx(DictRead.as_float(got[i]), DictRead.as_float(expected[i]))
		h.check("round5.%s_values" % name, same, "edge_m, far_fade, persp_k, scale_min, scale_max, band persp_k: %s vs %s" % [str(got), str(expected)])
	for node: MeshInstance3D in [band, hover, digit]:
		if node != null:
			node.free()


func _round5(h: TestHarness) -> void:
	var field: float = WorldSpace.FIELD_METRES
	# the written values
	_r5_values(h, "r5_good", [0.55 * field, 0.4, 0.7, 0.4, 2.5, 0.0])
	# wrong types: every value is its fallback (no edge, no fade, no digit scaling)
	_r5_values(h, "r5_bad", [0.0, 1.0, 0.0, 0.5, 2.0, 0.0])
	# out of range: clamped (edge never negative, fade within 0..1, k within 0..1, scales within 0.1..1 and 1..4)
	_r5_values(h, "r5_range", [0.0, 1.0, 1.0, 0.1, 4.0, 0.0])
	# and the other ends: a huge edge is capped at 2 cells, a negative fade and k are 0, scale_min above 1 is 1, scale_max below 1 is 1
	_r5_values(h, "r5_range2", [2.0 * field, 0.0, 0.0, 1.0, 1.0, 0.0])
	# the old packs (full): no edge, no fade, the plain digits
	var plain: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if plain != null:
		var band: MeshInstance3D = plain.make_decal("band", 45)
		var digit: MeshInstance3D = plain.make_decal("digit", 3)
		var hover: MeshInstance3D = plain.make_decal("hover", 0)
		if h.check("round5.old_pack_decals", band != null and digit != null and hover != null):
			h.equal("round5.old_pack_is_unchanged", [_param(band, "edge_m"), _param(digit, "persp_k"), _param(hover, "far_fade")], [0.0, 0.0, 1.0])
		for node: MeshInstance3D in [band, digit, hover]:
			if node != null:
				node.free()
	# the shader declares what the deck sets
	var good: XxiDeck = _open_hostile(h, "r5_good", true)
	if good != null:
		var decal: MeshInstance3D = good.make_decal("digit", 1)
		if decal != null:
			var shader: Shader = (decal.material_override as ShaderMaterial).shader
			var names: PackedStringArray = PackedStringArray()
			for u: Dictionary in shader.get_shader_uniform_list():
				names.append(str(u["name"]))
			for want: String in ["edge_m", "persp_k", "scale_min", "scale_max", "far_fade"]:
				h.check("round5.shader_declares_" + want, names.has(want), str(names))
			decal.free()
	# the shader's camera maths, mirrored: a camera pitched down 40 degrees at 12 m above a floor at y = 2 (a platform)
	var cam: Transform3D = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-40.0)), Vector3(3.0, 14.0, 5.0))
	var forward: Vector3 = -cam.basis.z
	var focus: float = XxiDeck.persp_focus(cam, 2.0)
	var hit: Vector3 = cam.origin + forward * ((2.0 - cam.origin.y) / forward.y)
	h.check("round5.focus_is_the_distance_to_the_floor_point_at_the_screen_centre", focus > 0.0 and is_equal_approx(focus, cam.origin.distance_to(hit)),
		"focus %f, centre ray hits the floor at %f" % [focus, cam.origin.distance_to(hit)])
	var view: Transform3D = cam.affine_inverse()
	var ahead: Vector3 = hit + Vector3(0.0, 0.0, -3.0)
	var behind: Vector3 = hit + Vector3(0.0, 0.0, 3.0)
	var depth_ahead: float = -(view * ahead).z
	var depth_behind: float = -(view * behind).z
	h.check("round5.view_depth_is_positive_in_front_of_the_camera", depth_ahead > 0.0 and depth_behind > 0.0 and depth_ahead > focus and depth_behind < focus,
		"focus %f, depth of a floor point 3 m farther %f, 3 m nearer %f" % [focus, depth_ahead, depth_behind])
	h.check("round5.far_digits_grow_near_digits_shrink", XxiDeck.persp_scale(depth_ahead, focus, 0.7, 0.5, 2.0) > 1.0
		and XxiDeck.persp_scale(depth_behind, focus, 0.7, 0.5, 2.0) < 1.0)
	h.equal("round5.a_level_camera_keeps_the_plain_size", XxiDeck.persp_focus(Transform3D(Basis.IDENTITY, Vector3(0.0, 5.0, 0.0)), 0.0), 0.0)
	h.equal("round5.a_camera_below_the_floor_keeps_the_plain_size", XxiDeck.persp_focus(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-40.0)), Vector3(0.0, 1.0, 0.0)), 2.0), 0.0)
	# the size clamp, with the limits the pack hands the deck (r5_good: k 0.7, 0.4 .. 2.5): the nearest digit is at most 1.6 times the farthest
	var limits: XxiDeck = _open_hostile(h, "r5_good", true)
	if limits != null:
		var sample: MeshInstance3D = limits.make_decal("digit", 2)
		if sample != null:
			var k: float = _param(sample, "persp_k")
			var lo: float = _param(sample, "scale_min")
			var hi: float = _param(sample, "scale_max")
			for ratio: float in [3.0, 4.0]:
				var near: float = 1.0 / sqrt(ratio)
				var far: float = near * ratio
				var on_near: float = XxiDeck.persp_scale(near, 1.0, k, lo, hi) / near
				var on_far: float = XxiDeck.persp_scale(far, 1.0, k, lo, hi) / far
				h.check("round5.digit_size_ratio_%d" % int(ratio), on_near / on_far <= 1.6 and on_near / on_far >= 1.0, "near/far on screen = %f" % (on_near / on_far))
			h.check("round5.k_zero_keeps_the_plain_perspective", XxiDeck.persp_scale(0.5, 1.0, 0.0, lo, hi) == 1.0)
			h.check("round5.scale_is_clamped", is_equal_approx(XxiDeck.persp_scale(0.01, 1.0, k, lo, hi), lo) and is_equal_approx(XxiDeck.persp_scale(100.0, 1.0, k, lo, hi), hi),
				"floor %f and ceiling %f by depth" % [lo, hi])
			sample.free()


# --- round 7: the hit sign is joined to the target frame's near corner --------------------------------------------------

func _write_r7_packs() -> void:
	var schema: String = "xxi_deck/1"
	var join: Dictionary = _spec("band_d_3")
	join["edge_cells"] = 0.5275
	join["join_u"] = 0.1
	join["join_v"] = 0.2
	_hostile_pack("r7_good", {"schema": schema, "entries": {"band_d_3": join}})
	var no_edge: Dictionary = _spec("band_d_3")
	no_edge["join_u"] = 0.1
	no_edge["join_v"] = 0.2
	_hostile_pack("r7_no_edge", {"schema": schema, "entries": {"band_d_3": no_edge}})
	var bad_type: Dictionary = _spec("band_d_3")
	bad_type["edge_cells"] = 0.5275
	bad_type["join_u"] = "0.1"
	bad_type["join_v"] = [0.2]
	_hostile_pack("r7_bad", {"schema": schema, "entries": {"band_d_3": bad_type}})
	var wild: Dictionary = _spec("band_d_3")
	wild["edge_cells"] = 0.5275
	wild["join_u"] = 1.7
	wild["join_v"] = -0.3
	_hostile_pack("r7_range", {"schema": schema, "entries": {"band_d_3": wild}})
	var one_only: Dictionary = _spec("band_d_3")
	one_only["edge_cells"] = 0.5275
	one_only["join_u"] = 0.3
	_hostile_pack("r7_half", {"schema": schema, "entries": {"band_d_3": one_only}})
	var not_yaw: Dictionary = _spec("band_d_3")
	not_yaw["mode"] = "cell"
	not_yaw["edge_cells"] = 0.5275
	not_yaw["join_u"] = 0.1
	not_yaw["join_v"] = 0.2
	_hostile_pack("r7_cell_mode", {"schema": schema, "entries": {"band_d_3": not_yaw}})


func _r7_join(h: TestHarness, name: String) -> Array:
	var deck: XxiDeck = _open_hostile(h, name, true)
	if deck == null:
		return []
	deck.band_treatment = "d"
	var band: MeshInstance3D = deck.make_decal("band", 45)
	if not h.check("round7.%s_decal" % name, band != null):
		return []
	var out: Array = [_param(band, "join_on")]
	var join_m: Variant = (band.material_override as ShaderMaterial).get_shader_parameter("join_m")
	out.append(join_m if join_m is Vector2 else Vector2.ZERO)
	var mesh: PlaneMesh = band.mesh as PlaneMesh
	out.append(mesh.size)
	band.free()
	return out


func _round7(h: TestHarness) -> void:
	var good: Array = _r7_join(h, "r7_good")
	if h.check("round7.good_pack_reads", good.size() == 3):
		var size: Vector2 = good[2]
		var want: Vector2 = Vector2((0.1 - 0.5) * size.x, (0.2 - 0.5) * size.y)
		var got: Vector2 = good[1]
		h.check("round7.join_on_and_point_in_mesh_metres", is_equal_approx(DictRead.as_float(good[0]), 1.0) and got.is_equal_approx(want), "%s vs %s" % [str(got), str(want)])
	for name: String in ["r7_no_edge", "r7_bad", "r7_range", "r7_half", "r7_cell_mode"]:
		var off: Array = _r7_join(h, name)
		if h.check("round7.%s_reads" % name, off.size() == 3):
			h.check("round7.%s_no_join" % name, is_equal_approx(DictRead.as_float(off[0]), 0.0), "join_on %s" % str(off[0]))
	# an older pack: no join, the shift of round 5 stays
	var plain: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if plain != null:
		var band: MeshInstance3D = plain.make_decal("band", 45)
		if h.check("round7.old_pack_decal", band != null):
			h.check("round7.old_pack_has_no_join", is_equal_approx(_param(band, "join_on"), 0.0))
			band.free()
	# the shader declares what the deck sets
	var deck: XxiDeck = _open_hostile(h, "r7_good", true)
	if deck != null:
		deck.band_treatment = "d"
		var decal: MeshInstance3D = deck.make_decal("band", 45)
		if decal != null:
			var names: PackedStringArray = PackedStringArray()
			for u: Dictionary in (decal.material_override as ShaderMaterial).shader.get_shader_uniform_list():
				names.append(str(u["name"]))
			for want_name: String in ["join_on", "join_m"]:
				h.check("round7.shader_declares_" + want_name, names.has(want_name), str(names))
			decal.free()
	# the corner the sign hangs from (mirror of the shader): a camera looking along -z has back = +z, right = +x: the near corner is (+e, +e) at lateral +e;
	# turned 45 degrees the near corner is the single nearest one, straight ahead (lateral 0), at e * sqrt(2); always the largest extent along back
	var e: float = 0.5275
	var straight: Vector2 = XxiDeck.corner_join(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), e)
	h.check("round7.corner_axis_aligned_camera", straight.is_equal_approx(Vector2(e, e)), str(straight))
	var back45: Vector3 = Vector3(1.0, 0.0, 1.0).normalized()
	var right45: Vector3 = Vector3(1.0, 0.0, -1.0).normalized()
	var diag: Vector2 = XxiDeck.corner_join(back45, right45, e)
	h.check("round7.corner_diagonal_camera", is_equal_approx(diag.x, 0.0) and is_equal_approx(diag.y, e * sqrt(2.0)), str(diag))
	for deg: int in range(0, 360, 15):
		var a: float = deg_to_rad(float(deg))
		var back: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var right: Vector3 = Vector3(cos(a), 0.0, -sin(a))
		var c: Vector2 = XxiDeck.corner_join(back, right, e)
		var best: float = -1000.0
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				best = maxf(best, (sx * back.x + sz * back.z) * e)
		h.check("round7.corner_is_the_nearest_at_%d" % deg, is_equal_approx(c.y, best) and is_equal_approx(c.y, e * (absf(back.x) + absf(back.z))),
			"extent %f, best %f" % [c.y, best])


# --- 12 the leader sign (sprint 149) -------------------------------------------------------------------------------------

## The `leader` row: a plain cell-mode sign (1 cell, dy 0) with *extra* keys over it.
static func _leader_row(extra: Dictionary) -> Dictionary:
	var row: Dictionary = _spec("leader")
	row.merge(extra, true)
	return row


## One pack folder *name*: the `own` sign, the `leader` row (unless *with_leader* is false) and `leader_types` *types* (not written when null).
func _leader_pack(name: String, row: Dictionary, types: Variant, with_leader: bool = true) -> void:
	var entries: Dictionary = {"own": _spec("own")}
	if with_leader:
		entries["leader"] = row
	var doc: Dictionary = {"schema": "xxi_deck/1", "entries": entries}
	if types != null:
		doc["leader_types"] = types
	_hostile_pack(name, doc)


func _write_leader_packs() -> void:
	var types: Array = [LEADER_TYPE]
	_leader_pack("l_good", _leader_row({"pulse": 0.3, "pulse_s": 4.0, "foot": [0.5, -0.25], "sel_fade": 0.35}), types)
	_leader_pack("l_plain", _leader_row({}), types)
	_leader_pack("l_notypes", _leader_row({}), null)
	_leader_pack("l_noentry", {}, types, false)
	_leader_pack("l_wild", _leader_row({"pulse": 9.0, "pulse_s": 99.0, "foot": [5.0, -5.0], "sel_fade": 7.0}), types)
	_leader_pack("l_low", _leader_row({"pulse": -1.0, "pulse_s": 0.01, "foot": [-1.5, 0.2], "sel_fade": -2.0}), types)
	_leader_pack("l_foot_text", _leader_row({"foot": "x"}), types)
	_leader_pack("l_foot_one", _leader_row({"foot": [1.0]}), types)
	_leader_pack("l_foot_three", _leader_row({"foot": [0.1, 0.2, 0.3]}), types)
	_leader_pack("l_foot_object", _leader_row({"foot": {"x": 0.5}}), types)
	_leader_pack("l_types_mixed", _leader_row({}), [LEADER_TYPE, 5.0, "x", null])
	_leader_pack("l_types_text", _leader_row({}), "22")
	# The 1997 signs and a leader sign for the scene: the full pack's rows and digits, plus the leader (no offset) and the types of
	# the unit the scene picks (written by [method _leader_scene]).


## The shader's `alpha_mul` on a decal: a parameter never set (every sign but a faded leader) is the shader's default, 1.
static func _alpha(decal: MeshInstance3D) -> float:
	var value: Variant = (decal.material_override as ShaderMaterial).get_shader_parameter("alpha_mul")
	return 1.0 if value == null else DictRead.as_float(value)


func _leader(h: TestHarness) -> void:
	var field: float = WorldSpace.FIELD_METRES
	var half: float = field * 0.5
	h.equal("leader.part_of_kind", XxiDeck.part_of("leader"), LEAD, "the leader sign belongs to dklead")
	h.check("leader.is_no_1997_kind", not XxiDeck.KINDS.has("leader") and XxiDeck.KIND_LEADER == "leader", str(XxiDeck.KINDS))
	# The pack of every key: leader keys read as written.
	var good: XxiDeck = _open_hostile(h, "l_good", true)
	if good != null:
		h.equal("leader.good_leads_its_types", [good.leads(LEADER_TYPE), good.leads(1), good.leads(-1)], [true, false, false],
			"leader_types [22]")
		h.check("leader.good_covers_the_leader", good.covers("leader"), "the pack has a leader entry")
		h.check("leader.good_foot_read", good.leader_foot().is_equal_approx(Vector2(0.5, -0.25)), str(good.leader_foot()))
		var sign_node: MeshInstance3D = good.make_leader(false)
		if h.check("leader.good_decal_made", sign_node != null):
			h.equal("leader.good_decal_name", String(sign_node.name), "Deck_leader")
			h.equal("leader.good_decal_no_shadow", sign_node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			h.check("leader.good_decal_pulse_params", is_equal_approx(_param(sign_node, "pulse_amp"), 0.3)
				and is_equal_approx(_param(sign_node, "pulse_s"), 4.0), "pulse 0.3, 4 s")
			h.check("leader.unselected_is_not_faded", is_equal_approx(_alpha(sign_node), 1.0), "alpha_mul %f" % _alpha(sign_node))
			h.check("leader.cell_mode_on_the_origin", sign_node.position == Vector3.ZERO, "dy 0 cell mode: %s" % str(sign_node.position))
			var shown: MeshInstance3D = good.make_leader(true)
			var shown_again: MeshInstance3D = good.make_leader(true)
			if h.check("leader.selected_decals_made", shown != null and shown_again != null):
				h.check("leader.selected_alpha_is_sel_fade", is_equal_approx(_alpha(shown), 0.35) and is_equal_approx(_alpha(shown_again), 0.35),
					"sel_fade 0.35: %f" % _alpha(shown))
				h.check("leader.selected_decals_share_one_material", shown.material_override == shown_again.material_override
					and shown.material_override != sign_node.material_override, "one duplicated material for every selected leader")
				h.check("leader.selected_keeps_pulse_and_picture", is_equal_approx(_param(shown, "pulse_amp"), 0.3)
					and is_equal_approx(_param(shown, "pulse_s"), 4.0) and shown.mesh == sign_node.mesh,
					"only the alpha differs from the unselected sign")
				h.check("leader.fading_leaves_the_unselected_material_alone", is_equal_approx(_alpha(sign_node), 1.0)
					and is_equal_approx(_alpha(good.make_leader(false)), 1.0), "the duplicate is a copy")
				shown.free()
				shown_again.free()
			var again: MeshInstance3D = good.make_leader(false)
			h.check("leader.unselected_shares_its_material", again != null and again.material_override == sign_node.material_override)
			if again != null:
				again.free()
			sign_node.free()
		# The other signs of the same pack: no pulse, no fade.
		var own: MeshInstance3D = good.make_decal("own", 51)
		if h.check("leader.other_sign_made", own != null):
			h.check("leader.other_sign_has_no_pulse_or_fade", is_equal_approx(_param(own, "pulse_amp"), 0.0) and is_equal_approx(_alpha(own), 1.0),
				"pulse_amp %f alpha_mul %f" % [_param(own, "pulse_amp"), _alpha(own)])
			own.free()
		# The shader declares what the deck sets.
		var probe: MeshInstance3D = good.make_leader(false)
		if probe != null:
			var names: PackedStringArray = PackedStringArray()
			for u: Dictionary in (probe.material_override as ShaderMaterial).shader.get_shader_uniform_list():
				names.append(str(u["name"]))
			for want_name: String in ["pulse_amp", "pulse_s", "alpha_mul"]:
				h.check("leader.shader_declares_" + want_name, names.has(want_name), str(names))
			probe.free()
		# The part off, the deck inactive: no sign, nothing led.
		good.set_off(PackedStringArray([LEAD]))
		h.check("leader.part_off_no_lead_no_decal", not good.leads(LEADER_TYPE) and not good.covers("leader") and good.make_leader(false) == null
			and good.make_leader(true) == null, "dklead off")
		h.check("leader.part_off_keeps_the_other_signs", good.covers("own"), "only dklead went")
		good.set_off(PackedStringArray(PARTS))
		h.check("leader.the_five_1997_parts_off_keep_it", good.leads(LEADER_TYPE) and good.make_leader(false) != null,
			"dklead is not one of the five")
		good.set_off(PackedStringArray())
		h.check("leader.part_cleared", good.leads(LEADER_TYPE))
		good.set_active(false)
		h.check("leader.inactive_no_lead_no_decal", not good.leads(LEADER_TYPE) and good.make_leader(false) == null)
	# No leader_types: nobody is led. No leader entry: nobody is led and there is no sign to make.
	var notypes: XxiDeck = _open_hostile(h, "l_notypes", true)
	if notypes != null:
		h.equal("leader.no_types_leads_nobody", [notypes.leads(LEADER_TYPE), notypes.leads(0), notypes.leads(1)], [false, false, false],
			"an entry without leader_types")
	var noentry: XxiDeck = _open_hostile(h, "l_noentry", true)
	if noentry != null:
		h.check("leader.no_entry_no_lead_no_decal", not noentry.leads(LEADER_TYPE) and not noentry.covers("leader")
			and noentry.make_leader(false) == null and noentry.make_leader(true) == null, "leader_types [22] without a leader row")
		h.equal("leader.no_entry_zero_foot", noentry.leader_foot(), Vector2.ZERO)
	var mixed: XxiDeck = _open_hostile(h, "l_types_mixed", true)
	if mixed != null:
		h.equal("leader.types_numbers_only", [mixed.leads(LEADER_TYPE), mixed.leads(5), mixed.leads(0), mixed.leads(1)], [true, true, false, false],
			"22 and 5.0 are types, 'x' and null are not")
	var text_types: XxiDeck = _open_hostile(h, "l_types_text", true)
	if text_types != null:
		h.equal("leader.types_text_leads_nobody", [text_types.leads(LEADER_TYPE), text_types.leads(22 + 1)], [false, false], "leader_types '22' is no list")
	# Defaults: no pulse (2.5 s period is only the shader's resting value), no fade, no offset.
	var plain: XxiDeck = _open_hostile(h, "l_plain", true)
	if plain != null:
		var own_plain: MeshInstance3D = plain.make_leader(false)
		var plain_selected: MeshInstance3D = plain.make_leader(true)
		if h.check("leader.plain_decals_made", own_plain != null and plain_selected != null):
			h.check("leader.plain_has_no_pulse", is_equal_approx(_param(own_plain, "pulse_amp"), 0.0), str(_param(own_plain, "pulse_amp")))
			h.check("leader.plain_period_default_2_5", is_equal_approx(_param(own_plain, "pulse_s"), 2.5), str(_param(own_plain, "pulse_s")))
			h.check("leader.without_sel_fade_selected_is_the_unselected_material", plain_selected.material_override == own_plain.material_override
				and is_equal_approx(_alpha(plain_selected), 1.0), "sel_fade defaults to 1: no fade")
		h.equal("leader.plain_zero_foot", plain.leader_foot(), Vector2.ZERO)
		if own_plain != null:
			own_plain.free()
		if plain_selected != null:
			plain_selected.free()
	# Clamps: pulse 0..0.5, period 0.5..10 s, offset half a field, fade 0..1.
	var wild: XxiDeck = _open_hostile(h, "l_wild", true)
	if wild != null:
		var high: MeshInstance3D = wild.make_leader(true)
		if h.check("leader.wild_decal_made", high != null):
			h.check("leader.pulse_clamped_to_half", is_equal_approx(_param(high, "pulse_amp"), 0.5), str(_param(high, "pulse_amp")))
			h.check("leader.period_clamped_to_ten", is_equal_approx(_param(high, "pulse_s"), 10.0), str(_param(high, "pulse_s")))
			h.check("leader.fade_above_one_is_none", is_equal_approx(_alpha(high), 1.0), "sel_fade 7 -> 1: %f" % _alpha(high))
			high.free()
		h.check("leader.foot_clamped_to_half_a_field", wild.leader_foot().is_equal_approx(Vector2(half, -half)), "%s, half %f" % [str(wild.leader_foot()), half])
	var low: XxiDeck = _open_hostile(h, "l_low", true)
	if low != null:
		var floor_node: MeshInstance3D = low.make_leader(true)
		if h.check("leader.low_decal_made", floor_node != null):
			h.check("leader.pulse_clamped_to_zero", is_equal_approx(_param(floor_node, "pulse_amp"), 0.0), str(_param(floor_node, "pulse_amp")))
			h.check("leader.period_clamped_to_half_a_second", is_equal_approx(_param(floor_node, "pulse_s"), 0.5), str(_param(floor_node, "pulse_s")))
			var raw: Variant = (floor_node.material_override as ShaderMaterial).get_shader_parameter("alpha_mul")
			h.check("leader.fade_below_zero_is_zero", raw != null and is_equal_approx(DictRead.as_float(raw), 0.0), "sel_fade -2 -> 0: %s" % str(raw))
			floor_node.free()
		h.check("leader.foot_clamped_each_axis", low.leader_foot().is_equal_approx(Vector2(-half, 0.2)), "%s" % str(low.leader_foot()))
	# A foot that is not a pair of numbers is no offset.
	for name: String in ["l_foot_text", "l_foot_one", "l_foot_three", "l_foot_object"]:
		var odd: XxiDeck = _open_hostile(h, name, true)
		if odd != null:
			h.check("leader.%s_is_no_offset" % name, odd.leader_foot() == Vector2.ZERO and odd.leads(LEADER_TYPE), "%s" % str(odd.leader_foot()))
	# A pack with no leader key at all: the decals it always made. No pulse, no fade, nobody led.
	var full: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if full != null:
		var carried: PackedStringArray = PackedStringArray()
		for kind: String in KINDS:
			var decal: MeshInstance3D = full.make_decal(kind, 45 if kind == "band" else 7)
			if decal == null:
				carried.append(kind + ": none")
				continue
			if not is_equal_approx(_param(decal, "pulse_amp"), 0.0) or not is_equal_approx(_alpha(decal), 1.0):
				carried.append(kind)
			decal.free()
		h.check("leader.old_pack_signs_carry_no_pulse_or_fade", carried.is_empty(), str(carried))
		h.check("leader.old_pack_leads_nobody", not full.leads(LEADER_TYPE) and not full.leads(1) and full.make_leader(false) == null
			and full.make_leader(true) == null and full.leader_foot() == Vector2.ZERO)
	_leader_scene(h)


## A real mission with the leader sign: one holder under every friendly unit of the pack's type, the 1997 marks as without it, and
## the holders ride with `shift_cells`.
func _leader_scene(h: TestHarness) -> void:
	var loaded: Dictionary = CacheFixture.load_mission("_C_140")
	if loaded.is_empty():
		h.check("leader_scene.cache", false, "no _C_140 in the cache")
		return
	var world: World = loaded["world"]
	var art: Art = Art.open(CacheFixture.paths())
	for each: int in world.unit_slots():
		var seen: Dictionary = world.unit_view(each)
		if DictRead.as_int(seen["hp"]) > 0:
			var _ok: bool = world.apply_unit_record(each, {"visibility": Visibility.FULL})
	var slot: int = _first_of_player(world, 0)
	if not h.check("leader_scene.unit", slot >= 0, "a marine on _C_140"):
		return
	var type_id: int = DictRead.as_int(world.unit_view(slot)["type_id"])
	var query: MoveMapResult = world.submit_move_query(MoveQueryCommand.create(slot))
	var own: Vector2i = _unit_cell(world, slot)
	var s: Situation = _sit("leader_scene", slot, query, NOBODY)
	# The pack: the full pack's signs and digits, plus the leader row (no offset, 35% while selected) for the selected marine's type.
	var dir: String = _root.path_join("l_scene")
	_write_pack(dir, PackedStringArray(), true)
	var doc: Dictionary = DictRead.as_dict(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("deck.json"))))
	var entries: Dictionary = DictRead.as_dict(doc["entries"])
	entries["leader"] = _leader_row({"sel_fade": 0.35})
	doc["entries"] = entries
	doc["leader_types"] = [type_id]
	_text(dir.path_join("deck.json"), JSON.stringify(doc))
	var led: XxiDeck = _deck(h, dir, "d", PackedStringArray())
	var old: XxiDeck = _deck(h, _root.path_join("full"), "d", PackedStringArray())
	if led == null or old == null:
		return
	# The cells the holders belong on: every living friendly unit of that type that the ground draws (not on a special-object cell).
	var states: Dictionary[Vector2i, int] = GroundSprites.cell_states(world, s.selected, s.query, s.bands, -1)
	var expected: Array[Vector2i] = []
	for other: int in world.unit_slots():
		var view: Dictionary = world.unit_view(other)
		var cell: Vector2i = Vector2i(DictRead.as_int(view["x"]), DictRead.as_int(view["y"]))
		if DictRead.as_int(view["hp"]) > 0 and DictRead.as_int(view["player"]) == 0 and DictRead.as_int(view["type_id"]) == type_id \
				and states.get(cell, 0) != HudTables.STATE_SPECIAL_OBJECT:
			expected.append(cell)
	h.check("leader_scene.own_cell_is_led", expected.has(own), "the selected marine is of the pack's type")
	var with_leader: GroundSprites = GroundSprites.new()
	with_leader.deck = led
	_refresh(art, world, with_leader, s)
	var without: GroundSprites = GroundSprites.new()
	without.deck = old
	_refresh(art, world, without, s)
	var holders: Array[Node3D] = _holders(with_leader)
	h.equal("leader_scene.one_holder_per_led_unit", holders.size(), expected.size(), "%d led units" % expected.size())
	h.check("leader_scene.old_pack_has_no_holder", _holders(without).is_empty(), "no leader keys, no holder")
	var at_cells: Array[Vector2i] = []
	var shapes_ok: bool = true
	for holder: Node3D in holders:
		var centre: Vector3 = _world_of(holder)
		for cell: Vector2i in expected:
			var want: Vector3 = WorldSpace.cell_centre(cell.x, cell.y, 0)
			if is_equal_approx(centre.x, want.x) and is_equal_approx(centre.z, want.z):
				at_cells.append(cell)
		shapes_ok = shapes_ok and holder.get_child_count() == 1 and holder.get_child(0) is MeshInstance3D \
			and String(holder.get_child(0).name) == "Deck_leader"
	h.check("leader_scene.holders_on_the_units_cells", at_cells.size() == expected.size() and (expected.is_empty() or at_cells.has(own)),
		"%s vs %s" % [str(at_cells), str(expected)])
	h.check("leader_scene.holder_holds_one_leader_decal", shapes_ok)
	# The selected unit's own holder is faded, every other one is not.
	var faded: int = 0
	var plain_count: int = 0
	for holder: Node3D in holders:
		var decal: MeshInstance3D = holder.get_child(0) as MeshInstance3D
		if decal == null:
			continue
		if is_equal_approx(_alpha(decal), 0.35):
			faded += 1
		elif is_equal_approx(_alpha(decal), 1.0):
			plain_count += 1
	h.equal("leader_scene.only_the_selected_one_fades", [faded, plain_count], [1, expected.size() - 1], "own cell %s" % str(own))
	# The 1997 marks are those of the same pack without leader keys: same Sprite3Ds, positions, decals and records.
	h.equal("leader_scene.drawn_cells_equal", with_leader.drawn_cells(), without.drawn_cells())
	var records_equal: bool = true
	for cell: Vector2i in without.drawn_cells():
		records_equal = records_equal and with_leader.drawn_at(cell) == without.drawn_at(cell)
	h.check("leader_scene.drawn_at_equal", records_equal, "the leader is no 1997 record")
	var marks_a: Array[Sprite3D] = _sprites(with_leader)
	var marks_b: Array[Sprite3D] = _sprites(without)
	h.equal("leader_scene.sprite_count_equal", marks_a.size(), marks_b.size())
	var problems: PackedStringArray = PackedStringArray()
	for i: int in mini(marks_a.size(), marks_b.size()):
		var a: Sprite3D = marks_a[i]
		var b: Sprite3D = marks_b[i]
		var da: MeshInstance3D = _decal_of(a)
		var db: MeshInstance3D = _decal_of(b)
		if not a.position.is_equal_approx(b.position) or a.visible != b.visible or a.get_child_count() != b.get_child_count() \
				or (da == null) != (db == null) or (da != null and String(da.name) != String(db.name)) \
				or (a.texture == null) != (b.texture == null):
			problems.append("mark %d" % i)
	h.check("leader_scene.1997_marks_unchanged", problems.is_empty(), "; ".join(problems.slice(0, 3)))
	var base: Array = without.deck_drawn_at(own).duplicate()
	base.append("leader")
	h.equal("leader_scene.deck_record_gains_the_leader", with_leader.deck_drawn_at(own), base, "the own cell: the 1997 signs, then the leader")
	h.equal("leader_scene.deck_cells_equal_plus_leaders", with_leader.deck_cells().size() - without.deck_cells().size(),
		expected.filter(func(c: Vector2i) -> bool: return not without.deck_cells().has(c)).size(), "a led unit's cell with no other sign joins the list")
	# The ride: the holder moves with the cell's marks by the ride offset, and back.
	var holder_own: Node3D = null
	for holder: Node3D in holders:
		var c: Vector3 = _world_of(holder)
		var want: Vector3 = WorldSpace.cell_centre(own.x, own.y, 0)
		if is_equal_approx(c.x, want.x) and is_equal_approx(c.z, want.z):
			holder_own = holder
	if h.check("leader_scene.own_holder_found", holder_own != null):
		var before: Vector3 = _world_of(holder_own)
		var one_field: Vector3i = Vector3i(WorldSpace.WORLD_UNITS_PER_FIELD, 0, 0)
		var moved_led: int = with_leader.shift_cells([own] as Array[Vector2i], one_field)
		var moved_old: int = without.shift_cells([own] as Array[Vector2i], one_field)
		h.equal("leader_scene.shift_counts_one_more", moved_led, moved_old + 1, "the holder rides with the marks")
		h.check("leader_scene.holder_moved_a_field", _world_of(holder_own).is_equal_approx(before + Vector3(WorldSpace.FIELD_METRES, 0.0, 0.0)),
			str(_world_of(holder_own)))
		var _back: int = with_leader.shift_cells([own] as Array[Vector2i], Vector3i.ZERO)
		h.check("leader_scene.zero_puts_the_holder_back", _world_of(holder_own).is_equal_approx(before), str(_world_of(holder_own)))
	# The far view and an inactive deck draw no holder.
	var far: GroundSprites = GroundSprites.new()
	far.deck = led
	_refresh(art, world, far, _sit("leader_far", slot, query, NOBODY, 0, true))
	h.check("leader_scene.far_view_no_holder", _holders(far).is_empty(), "the far view draws flags")
	led.set_active(false)
	_refresh(art, world, with_leader, s)
	h.check("leader_scene.inactive_deck_no_holder", _holders(with_leader).is_empty() and with_leader.deck_cells().is_empty())
	led.set_active(true)
	led.set_off(PackedStringArray([LEAD]))
	_refresh(art, world, with_leader, s)
	h.check("leader_scene.dklead_off_no_holder", _holders(with_leader).is_empty() and with_leader.deck_cells().size() == without.deck_cells().size(),
		"dklead off: the 1997 signs stay")
	far.free()
	without.free()
	with_leader.free()


## The leader holders of a ground (its Node3D children that are no Sprite3D).
static func _holders(ground: GroundSprites) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child: Node in ground.get_children():
		var node: Node3D = child as Node3D
		if node != null and node is not Sprite3D and String(node.name).contains("DeckLeader"):
			out.append(node)
	return out


## The Sprite3D marks of a ground, drawing order.
static func _sprites(ground: GroundSprites) -> Array[Sprite3D]:
	var out: Array[Sprite3D] = []
	for child: Node in ground.get_children():
		var mark: Sprite3D = child as Sprite3D
		if mark != null:
			out.append(mark)
	return out
