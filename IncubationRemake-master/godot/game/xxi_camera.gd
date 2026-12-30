class_name XxiCamera
extends RefCounted

## Sprint 46, `--xxi-camera`: in the XXI edition a mission opens with the
## camera [constant START_NOTCHES] of the remake's own wheel notches nearer to
## the squad than the 1997 `(8, 7, 0)` placement (the owner's decision of
## 2026-11-19; the measurements behind "two" are
## `XXI_Century_Mod_Build/qa/sprint40/NOTES.md` part A: at the 1997 start a
## marine is about 0.085 of the picture's height, and on `_C_141` the start is
## already the farthest the box allows).
##
## **Only where the view starts.** The placement, its target, its quadrant,
## the box, [constant CameraRig.ZOOM_STEP] and [constant CameraRig.MIN_DISTANCE]
## are untouched; the notches are [method CameraRig.zoom_by]'s own, taken
## through [method CameraRig.zoom_in_undoably], so the same number of notches
## out gives the 1997 start to the unit. Opt-in, *enhanced* preset only (main
## asks [method GraphicsMode.shadows], as the other XXI layers do), so the
## ORIGINAL and SMOOTH presets keep the 1997 framing. Presentation only: the
## camera is outside the canonical hash, and nothing here adds to a save.
## `--xxi-off=camera` leaves it out ([XxiLighting.parse_off]'s names).

const ARG: String = "--xxi-camera"
const OFF_PART: String = "camera"
## The owner's two notches (2026-11-19).
const START_NOTCHES: int = 2


## Whether `args` ask for the nearer start: [constant ARG] and no
## `--xxi-off=camera`.
static func requested(args: PackedStringArray) -> bool:
	if not args.has(ARG):
		return false
	var off: PackedStringArray = XxiLighting.parse_off(args)["off"]
	return not off.has(OFF_PART)


## Bring the rig's settled start in by [constant START_NOTCHES]; the notches
## taken.
static func start_nearer(rig: CameraRig) -> int:
	if rig == null:
		return 0
	return rig.zoom_in_undoably(START_NOTCHES)


# --- sprint 70: a per-mission opening view -----------------------------------
#
# `--xxi-camera-views=FILE` (with [constant ARG]) names a small JSON file of
# opening views, one per mission:
#
#     {"schema": "incubation.xxi_camera_views/1",
#      "missions": {"_C_140": {"turn": 1, "notches": 3, "pan": [0, 8]}}}
#
# Every value is a move the player has with the game's own camera controls,
# made in the order a player would make it, from the 1997 placement that
# [method SliceMain._frame_units] has just settled: `turn` quarter turns
# ([method CameraRig.rotate_step], the arrow keys; positive is RIGHT), each
# flown and settled; then `notches` wheel notches in ([method
# CameraRig.zoom_in_undoably], so the same notches out land on the turned
# placement to the unit); then `pan` [right, ahead] in eighths of a field
# ([method CameraRig.pan] at the original's 640-pixel width: one unit is one
# pixel of the middle-button drag there, 400 world units). A turn or a pan the
# rig refuses is not made, as for the player. No free look, no other view mode,
# no new distance or angle. A mission with no entry (or no file) opens exactly
# as without it: [method start_nearer]. Presentation only: nothing here is in
# [method CameraRig.state] beyond what the player's own moves put there, and
# the camera is outside the canonical hash.

const VIEWS_ARG: String = "--xxi-camera-views="
const VIEWS_SCHEMA: String = "incubation.xxi_camera_views/1"
## The bounds of an entry: a half turn either way covers all four quadrants.
const TURN_LIMIT: int = 2
## Six wheel notches are 1.15^6, about 2.3 times nearer than the 1997 start:
## on `_C_140` (6.8 m at two notches) that is already a marine filling half the
## picture, and [constant CameraRig.MIN_DISTANCE] stops the zoom further in
## anyway. A bound against typos, not a camera rule.
const NOTCH_LIMIT: int = 6
## Four fields either way (eighths of a field).
const PAN_LIMIT: int = 32
## The reference width [method CameraRig.pan] scales a drag to.
const PAN_WIDTH: float = 640.0
const ENTRY_KEYS: PackedStringArray = ["turn", "notches", "pan"]


## The views file `args` name; "" for none.
static func views_path_from_args(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg.begins_with(VIEWS_ARG):
			return arg.trim_prefix(VIEWS_ARG)
	return ""


## Whether `value` is a JSON number holding a whole value in `[lo, hi]`.
static func _whole_in(value: Variant, lo: int, hi: int) -> bool:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return false
	var number: float = DictRead.as_float(value)
	return number == floorf(number) and number >= float(lo) and number <= float(hi)


## One mission's entry, checked: `{"turn": int, "notches": int, "pan":
## Vector2i}`, or `{"error": reason}`. Absent keys take the plain opening's
## values (no turn, [constant START_NOTCHES], no pan); an unknown key, a value
## out of bounds or not a whole number refuses the whole entry.
static func entry_from(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {"error": "an entry is not an object"}
	var data: Dictionary = DictRead.as_dict(raw)
	for key: Variant in data.keys():
		if not key is String or not ENTRY_KEYS.has(DictRead.as_string(key)):
			return {"error": "unknown key %s" % str(key)}
	var turn: Variant = data.get("turn", 0)
	if not _whole_in(turn, -TURN_LIMIT, TURN_LIMIT):
		return {"error": "turn must be a whole number in -%d..%d" % [TURN_LIMIT, TURN_LIMIT]}
	var notches: Variant = data.get("notches", START_NOTCHES)
	if not _whole_in(notches, 0, NOTCH_LIMIT):
		return {"error": "notches must be a whole number in 0..%d" % NOTCH_LIMIT}
	var pan: Variant = data.get("pan", [0, 0])
	if not pan is Array or DictRead.as_array(pan).size() != 2:
		return {"error": "pan must be [right, ahead]"}
	var pair: Array = DictRead.as_array(pan)
	for part: Variant in pair:
		if not _whole_in(part, -PAN_LIMIT, PAN_LIMIT):
			return {"error": "pan parts must be whole numbers in -%d..%d" % [PAN_LIMIT, PAN_LIMIT]}
	return {"turn": DictRead.as_int(turn), "notches": DictRead.as_int(notches),
		"pan": Vector2i(DictRead.as_int(pair[0]), DictRead.as_int(pair[1]))}


## The views of a parsed file: mission name -> checked entry, plus the
## refusals. `{"views": {...}, "errors": PackedStringArray}`; a document that is
## not this schema gives no views at all.
static func views_from(document: Variant) -> Dictionary:
	var views: Dictionary = {}
	var errors: PackedStringArray = PackedStringArray()
	if not document is Dictionary:
		errors.append("not a JSON object")
		return {"views": views, "errors": errors}
	var doc: Dictionary = DictRead.as_dict(document)
	if not doc.get("schema", null) is String or DictRead.as_string(doc["schema"]) != VIEWS_SCHEMA:
		errors.append("schema is not %s" % VIEWS_SCHEMA)
		return {"views": views, "errors": errors}
	var missions: Variant = doc.get("missions", {})
	if not missions is Dictionary:
		errors.append("missions is not an object")
		return {"views": views, "errors": errors}
	var table: Dictionary = DictRead.as_dict(missions)
	# A mission name as the cache spells it (`_C_140`, `_S_03`): a typo such as
	# `C_140` or `_c_140` would never match and is refused by name instead.
	var mission_name: RegEx = RegEx.create_from_string("^_[A-Z]_[0-9A-Za-z]+\\z")
	for name: Variant in table.keys():
		if mission_name.search(str(name)) == null:
			errors.append("%s: not a mission name" % str(name))
			continue
		var entry: Dictionary = entry_from(table[name])
		if entry.has("error"):
			errors.append("%s: %s" % [str(name), DictRead.as_string(entry["error"])])
		else:
			views[str(name)] = entry
	return {"views": views, "errors": errors}


## [method views_from] over the file at `path`; unreadable is an error too.
static func load_views(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {"views": {}, "errors": PackedStringArray(["no views file at %s" % path])}
	return views_from(XxiMaterials.parse_json(FileAccess.get_file_as_string(path)))


## Whether [method open_view] made all of `entry` (`made` its answer): a
## refused turn, notch or pan is worth a warning, the view is then not the one
## the file chose.
static func made_as_asked(entry: Dictionary, made: Dictionary) -> bool:
	var pan: Vector2i = DictRead.as_vector2i(entry.get("pan", Vector2i.ZERO))
	return DictRead.as_int(made.get("turned", 0)) == DictRead.as_int(entry.get("turn", 0)) \
		and DictRead.as_int(made.get("notches", 0)) == DictRead.as_int(entry.get("notches", START_NOTCHES)) \
		and DictRead.as_bool(made.get("panned", false)) == (pan != Vector2i.ZERO)


## Take the opening view `entry` (one of [method views_from]'s) from the
## settled 1997 placement, in the player's order; what was made:
## `{"turned": int, "notches": int, "panned": bool}`. Each refused step is
## skipped, as the player's own key would be.
static func open_view(rig: CameraRig, entry: Dictionary) -> Dictionary:
	var made: Dictionary = {"turned": 0, "notches": 0, "panned": false}
	if rig == null or entry.is_empty():
		return made
	var turn: int = DictRead.as_int(entry.get("turn", 0))
	var direction: int = 1 if turn > 0 else -1
	var turned: int = 0
	for _step: int in range(absi(turn)):
		var before: int = rig.quadrant()
		rig.rotate_step(direction)
		rig.settle()
		if rig.quadrant() == before:
			break
		turned += direction
	made["turned"] = turned
	made["notches"] = rig.zoom_in_undoably(DictRead.as_int(entry.get("notches", START_NOTCHES)))
	var pan: Vector2i = DictRead.as_vector2i(entry.get("pan", Vector2i.ZERO))
	if pan != Vector2i.ZERO:
		var was: Vector3i = rig.target_goal()
		# [method CameraRig.pan]'s pixels: y down the screen is back, so ahead is -y.
		rig.pan(Vector2(float(pan.x), float(-pan.y)), PAN_WIDTH)
		made["panned"] = rig.target_goal() != was
	return made
