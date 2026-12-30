extends Node3D

## Sprint 177: environment prop prefabs under `--hd` -- ruin, pool corner, plant clumps, hearth: presentation meshes the game
## does not load. A helper package is a `.glb` in `<hd>/props/` and one row in `<hd>/props/placements.json`; this layer
## instances the rows of the shown mission. Spec: pomocnicy/Z44_hd_loader_spec/wynik/SPEC_PROPS.md; what a package must hold:
## qa/sprint177/PACK_HOWTO.md.
##
## Rules this layer keeps:
## * Taken only with `--hd`, only while the preset draws shadows (ENHANCED), and not with `--xxi-off=props`
##   ([constant XxiLighting.OFF_PARTS]). Other presets build nothing; a change of preset hides or shows the node.
## * Presentation only: a sibling of the 1997 scenery node and of [XxiScenery]'s hall, under the mission's scene root, never
##   under the 1997 scenery or the world. It reads two [Callable]s (the enterable cells' centres, a cell's height) and no
##   world, writes no collision body, and is never handed to a save or the canonical hash.
## * Sprint 181, free rows: a row may name `"pos": [x, z]` (Godot metres) instead of a `cell`, with an optional `"y"` (metres,
##   default 0), to dress the margin of the playfield and the walls of a hall (the hall of an A00 mission is the grid's own box:
##   outside the grid nothing is seen, so the dressing hangs on the walls). Its body must not reach an enterable cell's inner
##   square (the rule of every row) and must stand within [constant MAX_BORDER_REACH] of the grid rectangle ([method grid_rect]);
##   a map of unknown size takes none. `"overhead": true` tests only the part of the body that starts below
##   [constant OVERHEAD_FLOOR] metres (catwalks, ducts and gantries that hang above the units' heads). Nothing in the grid
##   changes: the same no-collision, no-save rules.
##   The proposer (xxi_props_place.py) is stricter than this loader on purpose: it keeps a pos row's low part out of the outermost
##   cells' inner squares and its reach into the hall under 2.5 m; the engine only enforces the cells it can enter.
## * Sprint 188, route C: a cell row may carry `"on_object": true` (it stands on the cell of a 1997 object, at that cell's height
##   plus an optional `"y"` metres, which may be negative) and `"hide_original": true` (with it): the special objects keyed by that
##   cell are not drawn while the layer is on, so a wall segment, block or pillar is REPLACED by the prop. Only for static decor:
##   the loader asks the game ([Callable] `static_objects`) which objects the cell holds and takes none unless the cell cannot be
##   entered, has no trigger, unit or start, and every object on it has no moving part (door leaf, lever, hatch); otherwise the
##   whole row is skipped by name. A cell with no hidden object is never touched, a hidden object is only made invisible
##   (`visible = false`, restored when the layer goes off, is freed or the preset drops): grid, collision, pathing, line of sight,
##   saves and the hash read none of it. What a mission SCRIPT does to an object (CrushWall, Bridge, FootBridge, Barrier, a
##   Platform's 3x3 block, a door opened by number, a variable naming a cell) is invisible here: the engine only sees runtime state
##   and pivots, so only the proposer's `object_problem` (xxi_props_place.py) refuses those, and every pack with a hide_original
##   row MUST pass `xxi_props_place.py --check` (godot_hd_sync.py check) before it is used. A node that another layer (the hall look's
##   rect hide) already hid is never recorded here, and this layer shows only the nodes it hid itself.
## * A bad row or file is skipped by name with a warning; the mission always opens. Limits (triangles, images, extensions,
##   vertex colour) are read from the file's own JSON before Godot's importer runs, so a refused file costs a header read.
## * glTF materials and child transforms are kept; a file used twice shares its meshes and textures.
##
## No `class_name`: main preloads it (like [XxiScenery]), so a build needs no class cache refresh.

const Self: GDScript = preload("res://game/xxi_hd_props.gd")
const XxiScenery = preload("res://game/xxi_scenery.gd")

const ARG: String = "--xxi-props="
## The part of `--xxi-off=` that leaves this layer out (also in [constant XxiLighting.OFF_PARTS]).
const OFF_NAME: String = "props"
## `--xxi-off=propsnow` leaves the props' snow as the flat quads of the glb.
const OFF_SNOW: String = "propsnow"
const SnowMound := preload("res://game/xxi_snow_mound.gd")
const PLACEMENTS_FILE: String = "placements.json"
const SCHEMA: String = "xxi.hd_props/1"
## Drawn triangles (a mesh used by two nodes counts twice): one plant file, one hero file, all props of one mission.
const MAX_TRIS_PLANT: int = 4000
const MAX_TRIS_HERO: int = 25000
const MAX_TRIS_MISSION: int = 40000
## Sprint 242 (I00 authored hall): a `shell` row is the authored hall of one mission: one glb at the grid origin (`pos` [0, 0]), its own triangle
## budget, no inner-square test and no reach limit (the hall's floor, walls and roof are the picture, not a prop; nothing walkable changes, the
## grid and the world never see it). `hide` = names (prefix match) of 1997 Scenery children that stay invisible while the shell is on. Its
## materials are swapped for the hall's own shaders ([method _hall_swap]); its COLOR_0 is the baked vertex AO (read by xxi_hall.gdshader), not
## an albedo multiplier. A mission without a shell row is drawn exactly as before.
const MAX_TRIS_SHELL: int = 150000
const MAX_IMAGES: int = 8
const MAX_IMAGE_SIDE: int = 1024
const MAX_NODES: int = 20000
## Free rows (`pos`): the farthest a body may stand from the grid rectangle (metres).
const MAX_BORDER_REACH: float = 60.0
## An `overhead` row is tested only below this height (metres, world y): units and their markers stay under it.
const OVERHEAD_FLOOR: float = 3.5
## A node whose name contains this is the helper's scale figure: never drawn, never counted.
const SKIP_NODE: String = "Scale guide"
## Extensions whose look the Compatibility renderer cannot draw (or that need a decoder): refused. `KHR_materials_specular`
## may ride along and is ignored.
const REFUSED_EXTENSIONS: Array[String] = ["KHR_draco_mesh_compression", "KHR_materials_transmission",
	"KHR_materials_volume", "KHR_materials_clearcoat", "KHR_materials_sheen", "KHR_materials_iridescence",
	"KHR_materials_ior", "KHR_lights_punctual"]
const GLB_MAGIC: int = 0x46546C67
const CHUNK_JSON: int = 0x4E4F534A
const CHUNK_BIN: int = 0x004E4942
const PNG_SIGNATURE: int = 0x89504E47
## The largest JSON chunk read (this loader's own cap; a helper's file of 25 000 triangles has a few hundred KB).
const MAX_JSON_BYTES: int = 16777216
## A JSON number beyond this is not a cell, a yaw, an index or a count.
const MAX_NUMBER: float = 1.0e9

## Whether the layer is drawn now ([method set_active]).
var active: bool = false
## What the first switch on built: props placed, props skipped (by name, with the reason), drawn triangles, mesh nodes.
var placed: int = 0
var skipped: PackedStringArray = PackedStringArray()
var tris_built: int = 0
var meshes_built: int = 0
var tris_shell: int = 0
## s243: true once the shell row itself is placed (kit rows alone do not light a hall that was not drawn)
var shell_placed: bool = false

var _mission: String = ""
var _dir: String = ""
var _rows: Array = []
var _open_cells: Callable = Callable()
var _height_at: Callable = Callable()
## Sprint 181: answers the map's size in cells as a Vector2i (border rows only); an invalid one means "unknown".
var _map_size: Callable = Callable()
## Sprint 188: answers (x, y) with the 1997 objects of that cell a prop may replace (an Array of Node3D; empty when none, or when
## the cell is not plain static decor). Without it a `hide_original` row is skipped.
var _static_objects: Callable = Callable()
## The 1997 objects this layer hides while it is on, and each one's `visible` before (restored when the layer goes off).
## An on_object row lifts or sinks its prop by its own y, at most this many metres (xxi_props_place.py MAX_ON_OBJECT_Y).
const MAX_ON_OBJECT_Y: float = 10.0

var _hidden: Array[Node3D] = []
var _hidden_was: Dictionary = {}
var _built: bool = false
## By file: the template tree (null = refused), its drawn triangles and its local box.
var _templates: Dictionary[String, Node3D] = {}
var _tri_counts: Dictionary[String, int] = {}
var _boxes: Dictionary[String, AABB] = {}
## By file: every triangle's three vertices in template space (for the `overhead` test).
var _faces: Dictionary[String, PackedVector3Array] = {}
## Why a file was refused, by file.
var _reasons: Dictionary[String, String] = {}
## Audit phase 3b: one texture per distinct embedded image of every file this instance read, by [method glb_image_keys]'s key
## (mime type + SHA-256 of the encoded bytes). The importer makes a texture for each image of each file, and the helpers' files
## embed the same few images again and again (107 images, 8 distinct on `_C_140`): [method _share_images] points every material
## at the first texture of a content and lets the copies go. Per instance (a mission's layer), never a `static var`.
var _image_share: Dictionary[String, Texture2D] = {}
## How many image textures were replaced by an earlier one of the same content, and how many distinct contents were kept.
var images_shared: int = 0
var images_kept: int = 0


# --- reading JSON that may be mistyped ---------------------------------------------------------------------------------------
# [DictRead] narrows without checking (a String handed to `as_array` is a script error), and these files come from helpers:
# every read here checks `typeof` first and falls back, so a mistyped field is a skipped row or a refused file, never an error.

static func _s(value: Variant, fallback: String = "") -> String:
	if typeof(value) == TYPE_STRING:
		return DictRead.as_string(value)
	return fallback


## A whole number from a JSON number (a float is cut), `fallback` for anything else, NaN, infinity or an absurd size.
static func _n(value: Variant, fallback: int = 0) -> int:
	if typeof(value) == TYPE_INT:
		return DictRead.as_int(value)
	if typeof(value) == TYPE_FLOAT:
		var number: float = DictRead.as_float(value)
		if is_finite(number) and absf(number) < MAX_NUMBER:
			return int(number)
	return fallback


static func _b(value: Variant, fallback: bool = false) -> bool:
	if typeof(value) == TYPE_BOOL:
		return DictRead.as_bool(value)
	return fallback


static func _a(value: Variant) -> Array:
	if typeof(value) == TYPE_ARRAY:
		return DictRead.as_array(value)
	return []


static func _d(value: Variant) -> Dictionary:
	if typeof(value) == TYPE_DICTIONARY:
		return DictRead.as_dict(value)
	return {}


## The strings of a JSON list; an entry that is not a string is a malformed file (noted in `why`).
static func _strings(value: Variant, why: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for entry: Variant in _a(value):
		if typeof(entry) == TYPE_STRING:
			out.append(_s(entry))
		elif not why.has("a list of names holds a non-string"):
			why.append("a list of names holds a non-string")
	return out


## Whether `value` is a JSON number a cell or a yaw can be made from.
static func _is_number(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	return typeof(value) == TYPE_FLOAT and is_finite(DictRead.as_float(value)) and absf(DictRead.as_float(value)) < MAX_NUMBER


# --- the switch and the folder ----------------------------------------------------------------------------------------

## The props folder this run reads, or "": no `--hd`, `--xxi-off=props`, or no readable `placements.json` of schema
## `xxi.hd_props/1` with a `missions` object there. The folder is `<hd>/props` or, for a scratch pack that is not installed,
## the `--xxi-props=DIR` argument (which also needs `--hd`).
static func dir_from_args(args: PackedStringArray, hd_dir: String) -> String:
	var dir: String = ""
	var named: bool = false
	for arg: String in args:
		if arg.begins_with(ARG):
			dir = arg.substr(ARG.length())
			named = true
	if hd_dir.is_empty():
		if named:
			push_warning("xxi: --xxi-props needs --hd; ignored")
		return ""
	if DictRead.to_strings(XxiLighting.parse_off(args)["off"]).has(OFF_NAME):
		return ""
	if dir.is_empty():
		dir = hd_dir.path_join("props")
	if not FileAccess.file_exists(dir.path_join(PLACEMENTS_FILE)):
		if named:
			push_warning("xxi: --xxi-props=%s has no %s; ignored" % [dir, PLACEMENTS_FILE])
		return ""
	var read: Dictionary = XxiScenery._read_json(dir.path_join(PLACEMENTS_FILE))
	if not _s(read["error"]).is_empty():
		push_warning("xxi: props: %s; ignored" % _s(read["error"]))
		return ""
	var doc: Dictionary = _d(read["data"])
	if _s(doc.get("schema", "")) != SCHEMA or typeof(doc.get("missions", null)) != TYPE_DICTIONARY:
		push_warning("xxi: props: %s is not an %s file with a missions object; ignored" % [dir.path_join(PLACEMENTS_FILE), SCHEMA])
		return ""
	var missions: Dictionary = _d(doc["missions"])
	if missions.is_empty():
		return ""
	print("xxi: props: %d mission(s) with placed props from %s" % [missions.size(), dir])
	return dir


## The props layer of `mission` under `parent` (not yet drawn: [method set_active] builds it), or null: silently when the
## mission has no rows, with a warning when the file cannot be read. `open_cells` answers the enterable cells' centres
## (Godot x, z) as a PackedVector2Array; `height_at` takes (x, y) and answers the cell's engine height as an int, or null
## outside the map. Both are read at the first build only. `map_size` (optional, sprint 181) answers the map's cells wide and
## high as a Vector2i; without it a border row (`pos`) is skipped.
static func create(dir: String, mission: String, parent: Node3D, open_cells: Callable, height_at: Callable,
		map_size: Callable = Callable(), static_objects: Callable = Callable(), table_pass: bool = false) -> Self:
	var read: Dictionary = XxiScenery._read_json(dir.path_join(PLACEMENTS_FILE))
	if not _s(read["error"]).is_empty():
		push_warning("xxi: props: %s" % _s(read["error"]))
		return null
	var missions: Dictionary = _d(_d(read["data"]).get("missions", {}))
	if not missions.has(mission):
		return null
	if typeof(missions[mission]) != TYPE_ARRAY:
		push_warning("xxi: props: %s is not a list of placements; ignored" % mission)
		return null
	var rows: Array = _a(missions[mission])
	if rows.is_empty():
		return null
	var layer: Self = new()
	layer.name = "XxiHdProps"
	layer._mission = mission
	layer._dir = dir
	layer._rows = rows
	layer._open_cells = open_cells
	layer._height_at = height_at
	layer._map_size = map_size
	layer._static_objects = static_objects
	layer._table_pass = table_pass or table_lit()
	layer._snow_dress = not DictRead.to_strings(XxiLighting.parse_off(OS.get_cmdline_user_args())["off"]).has(OFF_SNOW)
	layer.visible = false
	parent.add_child(layer)
	return layer


## Draw the layer (the first `true` builds it) or hide it. Idempotent.
func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	if on and not _built:
		_build()
	visible = on
	_apply_hidden(on)


## What the first switch on built, for the log and the tests.
func summary() -> Dictionary:
	return {"placed": placed, "skipped": skipped.size(), "tris": tris_built, "tris_shell": tris_shell, "meshes": meshes_built}


func _exit_tree() -> void:
	_apply_hidden(false)
	_free_templates()


## Hide the 1997 objects the rows replaced (`on`) or show them again (off). Only a node that was drawn when this layer hid it is
## recorded, so a node another layer (the hall look's rect hide) already hid is never ours to show; when this layer goes off it
## sets its own recorded nodes visible (the order in main.gd runs it after the other layer's restore). A node the game freed
## meanwhile (a crushed wall) is skipped.
func _apply_hidden(on: bool) -> void:
	for node: Node3D in _hidden:
		if not is_instance_valid(node):
			continue
		if on:
			if node.visible:
				_hidden_was[node] = true
				node.visible = false
		elif _hidden_was.has(node):
			node.visible = true
			_hidden_was.erase(node)


# --- the build --------------------------------------------------------------------------------------------------------

func _build() -> void:
	_built = true
	var raw: Variant = _open_cells.call() if _open_cells.is_valid() else null
	var open: PackedVector2Array = PackedVector2Array()
	if raw is PackedVector2Array:
		open = raw
	for i: int in _rows.size():
		var why: String = _place(i, open)
		if not why.is_empty():
			skipped.append(why)
			push_warning("xxi: props: %s: %s; skipped" % [_mission, why])
	_free_templates()
	if shell_placed:
		_apply_shafts()
	print("xxi: props: %s: %d placed, %d skipped, %d triangles, %d meshes" % [_mission, placed, skipped.size(), tris_built, meshes_built])


## Place row `i`: "" when done, else why it is skipped (naming the row and its file).
func _place(i: int, open: PackedVector2Array) -> String:
	if typeof(_rows[i]) != TYPE_DICTIONARY:
		return "row %d is not an object" % i
	var row: Dictionary = _d(_rows[i])
	if typeof(row.get("file", "")) != TYPE_STRING:
		return "row %d: file is not a string" % i
	var file: String = _s(row.get("file", ""))
	var label: String = "row %d (%s)" % [i, file]
	if not XxiScenery._safe_relative(file) or not file.to_lower().ends_with(".glb"):
		return "%s: the file is not a relative .glb path inside the props folder" % label
	var has_pos: bool = row.has("pos")
	if has_pos and row.has("cell"):
		return "%s: a row names a cell or a pos, not both" % label
	if typeof(row.get("on_object", false)) != TYPE_BOOL or typeof(row.get("hide_original", false)) != TYPE_BOOL:
		return "%s: on_object and hide_original must be true or false" % label
	var cell: Array = _a(row.get("cell", []))
	var pos: Array = _a(row.get("pos", []))
	if has_pos:
		if pos.size() != 2 or not _is_number(pos[0]) or not _is_number(pos[1]):
			return "%s: pos is not [x, z]" % label
		if row.has("y") and not _is_number(row["y"]):
			return "%s: y is not a number" % label
		if typeof(row.get("overhead", false)) != TYPE_BOOL:
			return "%s: overhead is not true or false" % label
	elif row.has("overhead") or (row.has("y") and row.get("on_object", false) != true):
		return "%s: y and overhead belong to a pos row (y also to an on_object row)" % label
	elif cell.size() != 2 or not _is_number(cell[0]) or not _is_number(cell[1]):
		return "%s: cell is not [x, y]" % label
	elif row.has("y") and (not _is_number(row["y"]) or absf(DictRead.as_float(row["y"])) > MAX_ON_OBJECT_Y):
		return "%s: y is not a number within +-%d m" % [label, int(MAX_ON_OBJECT_Y)]
	var on_object: bool = _b(row.get("on_object", false))
	var hide_original: bool = _b(row.get("hide_original", false))
	if (on_object or hide_original) and has_pos:
		return "%s: on_object and hide_original belong to a cell row" % label
	if hide_original and not on_object:
		return "%s: hide_original needs on_object" % label
	if not _is_number(row.get("yaw", 0)):
		return "%s: yaw is not a number" % label
	if typeof(row.get("casts", false)) != TYPE_BOOL:
		return "%s: casts is not true or false" % label
	if typeof(row.get("kind", "hero")) != TYPE_STRING:
		return "%s: kind is not text" % label
	var yaw: int = _n(row.get("yaw", 0))
	var casts: bool = _b(row.get("casts", false))
	var kind: String = _s(row.get("kind", "hero"))
	if kind != "hero" and kind != "plant" and kind != "shell":
		return "%s: kind is neither hero nor plant nor shell" % label
	if kind == "shell" and not has_pos:
		return "%s: a shell row needs a pos" % label
	if row.has("hide"):
		if kind != "shell":
			return "%s: hide belongs to a shell row" % label
		if typeof(row["hide"]) != TYPE_ARRAY:
			return "%s: hide is not a list" % label
		for prefix: Variant in _a(row["hide"]):
			if typeof(prefix) != TYPE_STRING or str(prefix).is_empty():
				return "%s: hide holds an empty or non-text name" % label
	var at: Vector3 = Vector3.ZERO
	var grid: Rect2 = Rect2()
	var to_hide: Array[Node3D] = []
	if has_pos:
		var raw_size: Variant = _map_size.call() if _map_size.is_valid() else null
		var size: Vector2i = Vector2i.ZERO
		if raw_size is Vector2i:
			size = raw_size
		if size.x <= 0 or size.y <= 0:
			return "%s: a pos row needs the map's size, which is unknown" % label
		grid = grid_rect(size)
		at = Vector3(DictRead.as_float(pos[0]), DictRead.as_float(row.get("y", 0.0)), DictRead.as_float(pos[1]))
	else:
		var cx: int = _n(cell[0])
		var cy: int = _n(cell[1])
		var height: Variant = _height_at.call(cx, cy) if _height_at.is_valid() else null
		if typeof(height) != TYPE_INT:
			return "%s: cell (%d, %d) is outside the map" % [label, cx, cy]
		at = WorldSpace.cell_centre(cx, cy, _n(height))
		if on_object:
			at.y += DictRead.as_float(row.get("y", 0.0))
		if hide_original:
			var raw_objects: Variant = _static_objects.call(cx, cy) if _static_objects.is_valid() else null
			for node: Variant in _a(raw_objects):
				if node is Node3D and is_instance_valid(node):
					var piece: Node3D = node
					to_hide.append(piece)
			if to_hide.is_empty():
				return "%s: cell (%d, %d) holds no plain static 1997 object to replace" % [label, cx, cy]
	var template: Node3D = _template(file, kind)
	if template == null:
		return "%s: %s" % [label, _s(_reasons.get(file, "refused"))]
	var tris: int = _tri_counts[file]
	if kind == "shell" and tris_shell + tris > MAX_TRIS_SHELL:
		return "%s: %d triangles would take the shell past %d" % [label, tris, MAX_TRIS_SHELL]
	# s243: a hero row of a shell kit ("budget": "shell", the D00 tank stands) shares the shell's 150k budget instead of the 40k of ordinary props
	if row.has("budget") and not (kind == "hero" and typeof(row["budget"]) == TYPE_STRING and str(row["budget"]) == "shell"):
		return "%s: \"budget\" is only \"shell\", on a hero row" % label
	var kit_row: bool = kind == "hero" and row.has("budget")
	if kit_row and tris_shell + tris > MAX_TRIS_SHELL:
		return "%s: %d triangles would take the shell past %d" % [label, tris, MAX_TRIS_SHELL]
	if kind != "shell" and not kit_row and tris_built + tris > MAX_TRIS_MISSION:
		return "%s: %d triangles would take the mission past %d (%d drawn)" % [label, tris, MAX_TRIS_MISSION, tris_built]
	var basis: Basis = WorldSpace.yaw_basis(yaw)
	var body: Rect2 = _world_rect(_boxes[file], basis, at)
	var tested: Rect2 = body
	if has_pos:
		var reach: String = "" if kind == "shell" else reach_problem(body, grid)
		if not reach.is_empty():
			return "%s: %s" % [label, reach]
		if _b(row.get("overhead", false)):
			var low: PackedVector2Array = _low_corners(_faces[file], basis, at, OVERHEAD_FLOOR)
			if low.is_empty():
				tested = Rect2(Vector2(1.0e9, 1.0e9), Vector2.ZERO)
			else:
				tested = Rect2(low[0], low[1] - low[0])
	var hit: int = -1 if kind == "shell" else XxiProps.rect_blocks(tested, open)
	if hit >= 0:
		return "%s: its body reaches the enterable cell at (%.1f, %.1f)" % [label, open[hit].x, open[hit].y]
	var holder: Node3D = Node3D.new()
	holder.name = "prop%d_%s" % [i, file.get_file().get_basename()]
	holder.transform = Transform3D(basis, at)
	var body_node: Node = template.duplicate()
	var set_casts: Array[Node] = [body_node]
	while not set_casts.is_empty():
		var node: Node = set_casts.pop_back()
		if node is MeshInstance3D:
			(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			meshes_built += 1
			if kind == "shell":
				_hall_swap(node as MeshInstance3D)
			elif _table_pass:
				_dress_table(node as MeshInstance3D)
			if kind != "shell" and _snow_dress:
				SnowMound.dress(node as MeshInstance3D)
		set_casts.append_array(node.get_children())
	holder.add_child(body_node)
	add_child(holder)
	for node: Node3D in to_hide:
		if not _hidden.has(node):
			_hidden.append(node)
	placed += 1
	if kind == "shell":
		tris_shell += tris
		shell_placed = true
		var hidden_now: int = _hide_scenery(_a(row.get("hide", [])))
		print("xxi: props: shell %s: %d triangles, %d scenery nodes hidden" % [file, tris, hidden_now])
	elif kit_row:
		tris_shell += tris
	else:
		tris_built += tris
	return ""


## Sprint 217 (prototype): `--xxi-proptable` gives every prop surface the lamp table's pools (and the far-field map's) as a
## second, additive pass (the lamp table's, which `xxi_lightmap` joins in the pass's own shader when it is on); the prop's own StandardMaterial3D and its real lights stay as they are.
const TABLE_ARG: String = "--xxi-proptable"
const TABLE_SHADER: String = "res://game/shaders/xxi_prop_table.gdshader"
var _table_cache: Dictionary[int, BaseMaterial3D] = {}
## Sprint 223: the mission's light file asked for the far-field light (`far_light`): the table pass is built for this layer
## whatever the command line says.
var _table_pass: bool = false
var _snow_dress: bool = true


static func table_lit() -> bool:
	return OS.get_cmdline_user_args().has(TABLE_ARG)


## Sprint 243 (D00 authored halls): a mission listed in SHAFTS draws its shell with the D00 hall shaders (the I00 ones are untouched).
const HALL_SHADER_D00: String = "res://game/shaders/xxi_hall_d00.gdshader"
const HALL_POOL_SHADER_D00: String = "res://game/shaders/xxi_hall_pool_d00.gdshader"


## Sprint 243 (D00 authored hall): the hard top-down skylight shafts of a mission with a shell: footprints on the floor plane (Godot x, z, half x, half z),
## the direction to the light, the colour and the gains (hall surfaces, props). Presentation only; set only when a shell is placed.
const SHAFTS: Dictionary = {
	"_C_116": [Vector4(39.4, -61.6, 2.8, 2.0), Vector4(28.6, -66.0, 3.2, 2.2), Vector4(41.0, -46.0, 2.2, 2.6), Vector4(47.0, -56.0, 2.0, 1.5)],
	"_C_115": [Vector4(16.0, -17.0, 2.6, 1.8), Vector4(38.0, -23.0, 2.4, 2.0), Vector4(24.0, -8.0, 2.2, 2.2), Vector4(50.0, -38.0, 2.4, 2.0)],
	"_C_117": [Vector4(46.0, -62.0, 2.8, 2.0), Vector4(38.0, -56.0, 2.2, 2.2), Vector4(30.0, -46.0, 2.4, 2.6), Vector4(52.0, -72.0, 2.2, 1.6)],
	"_C_118": [Vector4(46.0, -12.0, 1.8, 3.0), Vector4(36.0, -30.0, 3.0, 2.4), Vector4(48.0, -44.0, 2.4, 2.4), Vector4(24.0, -40.0, 2.4, 2.4)],
}
const SHAFT_L: Vector3 = Vector3(0.10, 0.94, 0.12)
const SHAFT_COL: Color = Color(0.95, 0.90, 0.78)
const POOL_RECTS: Dictionary = {"_C_116": Rect2(23.0, -69.0, 12.0, 6.0), "_C_117": Rect2(7.0, -49.0, 36.0, 20.0), "_C_118": Rect2(5.0, -19.0, 38.0, 18.0)}
var _hall_mats: Array[ShaderMaterial] = []


func _apply_shafts() -> void:
	if not SHAFTS.has(_mission):
		return
	var rects: Array = SHAFTS[_mission]
	var packed: PackedVector4Array = PackedVector4Array()
	for r: Vector4 in rects:
		packed.append(r)
	while packed.size() < 4:
		packed.append(Vector4.ZERO)
	var hall_gain: float = _arg_float("--shaft-hall", 10.0)
	var prop_gain: float = _arg_float("--shaft-prop", 5.0)
	if _arg_float("--beam-gain", 0.0) > 0.0:
		_build_beams(rects)
	var targets: Array[ShaderMaterial] = []
	for m: ShaderMaterial in _hall_mats:
		targets.append(m)
	for key: int in _table_cache:
		var np: Material = _table_cache[key].next_pass
		if np is ShaderMaterial:
			targets.append(np as ShaderMaterial)
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for r: Vector4 in rects:
		lo = Vector2(minf(lo.x, r.x - r.z), minf(lo.y, r.y - r.w))
		hi = Vector2(maxf(hi.x, r.x + r.z), maxf(hi.y, r.y + r.w))
	var bounds: Vector4 = Vector4(lo.x - 10.0, lo.y - 10.0, hi.x + 10.0, hi.y + 10.0)
	for m: ShaderMaterial in targets:
		var is_hall: bool = _hall_mats.has(m)
		m.set_shader_parameter("shaft_bounds", bounds)
		m.set_shader_parameter("shafts", packed)
		m.set_shader_parameter("shaft_n", rects.size())
		m.set_shader_parameter("shaft_l", SHAFT_L.normalized())
		m.set_shader_parameter("shaft_col", SHAFT_COL)
		m.set_shader_parameter("shaft_gain", hall_gain if is_hall else prop_gain)
		if is_hall:
			m.set_shader_parameter("shaft_peak", _arg_float("--shaft-peak", 3.2))
			m.set_shader_parameter("shaft_spec", _arg_float("--shaft-spec", 1.0))
			m.set_shader_parameter("spec_cap", _arg_float("--spec-cap", 0.45))
		if is_hall and POOL_RECTS.has(_mission):
			var pr: Rect2 = POOL_RECTS[_mission]
			m.set_shader_parameter("pool_rect", Vector4(pr.position.x, pr.position.y, pr.end.x, pr.end.y))


const BEAM_SHADER: String = "res://game/shaders/xxi_beam.gdshader"


## Sprint 243: one faint additive prism per shaft, from the roof pane (the footprint carried along the light direction) to the floor.
func _build_beams(rects: Array) -> void:
	var sh: Shader = load(BEAM_SHADER)
	var roof: float = 26.0
	var l: Vector3 = SHAFT_L.normalized()
	var off: Vector2 = Vector2(l.x, l.z) / maxf(l.y, 0.2) * roof
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("beam_roof", roof)
	mat.set_shader_parameter("beam_gain", _arg_float("--beam-gain", 0.0))
	for r: Vector4 in rects:
		var bot: Array[Vector3] = []
		var top: Array[Vector3] = []
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			bot.append(Vector3(r.x + c.x * r.z, 0.0, r.y + c.y * r.w))
			top.append(Vector3(r.x + c.x * r.z * 0.92 + off.x, roof, r.y + c.y * r.w * 0.92 + off.y))
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in 4:
			var k2: int = (k + 1) % 4
			var nrm: Vector3 = (bot[k2] - bot[k]).cross(top[k] - bot[k]).normalized()
			for v: Vector3 in [bot[k], bot[k2], top[k2], bot[k], top[k2], top[k]]:
				st.set_normal(nrm)
				st.add_vertex(v)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "ShaftBeam"
		add_child(mi)


static func _arg_float(flag: String, fallback: float) -> float:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(flag + "="):
			var v: String = a.substr(flag.length() + 1)
			if not v.is_valid_float():
				push_warning("xxi: %s: %s is not a number; default kept" % [flag, v])
				return fallback
			return float(v)
	return fallback


## The D00 hall's own cheap materials (s233-s243 values).
func _hall_swap_d00(mi: MeshInstance3D) -> void:
	var mm: Mesh = mi.mesh
	if mm == null:
		return
	var box: AABB = mm.get_aabb()
	for si: int in mm.get_surface_count():
		var bm: Material = mm.surface_get_material(si)
		if not (bm is BaseMaterial3D):
			continue
		var std: BaseMaterial3D = bm as BaseMaterial3D
		var sm: ShaderMaterial = ShaderMaterial.new()
		if str(std.resource_name) == "POOL" or str(std.resource_name) == "Hall_Pool":
			sm.shader = load(HALL_POOL_SHADER_D00)
			sm.set_shader_parameter("albedo_tex", std.albedo_texture)
			sm.set_shader_parameter("emit_tex", std.emission_texture)
		else:
			sm.shader = load(HALL_SHADER_D00)
			if std.albedo_texture != null:
				sm.set_shader_parameter("albedo_tex", std.albedo_texture)
			sm.set_shader_parameter("albedo_color", std.albedo_color)
			var nm: String = str(std.resource_name)
			sm.set_shader_parameter("wet_mode", 1.0 if nm == "Hall_Floor" else (2.0 if nm == "Hall_Wall" else 0.0))
			sm.set_shader_parameter("shaft_mul", 1.0 if (nm == "Hall_Floor" or nm == "Hall_Wall") else 0.22)
			sm.set_shader_parameter("base_dim", 1.25 if nm == "Hall_Wall" else 0.55)
			sm.set_shader_parameter("rough_const", 0.72 if (nm == "Hall_Floor" or nm == "Hall_Wall") else std.roughness)
			if std.emission_enabled:
				sm.set_shader_parameter("emission_color", std.emission * std.emission_energy_multiplier)
		mm.surface_set_material(si, sm)
		if sm.shader.resource_path == HALL_SHADER_D00:
			_hall_mats.append(sm)



## `mi`'s surfaces: each opaque StandardMaterial3D gets a copy whose `next_pass` is the table pass built from its albedo.
func _dress_table(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	for s: int in mi.mesh.get_surface_count():
		var base: Material = mi.mesh.surface_get_material(s)
		if not (base is BaseMaterial3D):
			continue
		var std: BaseMaterial3D = base as BaseMaterial3D
		if std.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var key: int = std.get_instance_id()
		if not _table_cache.has(key):
			var pass_material: ShaderMaterial = ShaderMaterial.new()
			pass_material.shader = load(TABLE_SHADER)
			pass_material.set_shader_parameter("albedo_tex", std.albedo_texture)
			pass_material.set_shader_parameter("albedo_color", std.albedo_color)
			pass_material.set_shader_parameter("metallic", std.metallic)
			var dup: BaseMaterial3D = std.duplicate() as BaseMaterial3D
			dup.next_pass = pass_material
			_table_cache[key] = dup
		mi.set_surface_override_material(s, _table_cache[key])


## Sprint 242: the 1997 Scenery children (siblings of this layer under the mission's scene root) whose name starts with one of `prefixes` stay
## invisible while the shell is on (the layer's usual hide/show switch restores them).
func _hide_scenery(prefixes: Array) -> int:
	var count: int = 0
	var scenery: Node = get_parent().get_node_or_null("Scenery") if get_parent() != null else null
	if scenery == null:
		push_warning("xxi: props: shell: no Scenery node, nothing hidden")
		return 0
	for child: Node in scenery.get_children():
		if not (child is Node3D) or child.name == "Lattice":
			continue
		var cname: String = str(child.name)
		for prefix: Variant in prefixes:
			if typeof(prefix) == TYPE_STRING and cname.begins_with(str(prefix)):
				if not _hidden.has(child):
					_hidden.append(child as Node3D)
					count += 1
				break
	if count == 0:
		push_warning("xxi: props: shell: no Scenery child matches a hide name")
	return count


## Sprint 242: the authored hall's own cheap materials (one pass each: baked albedo + vertex AO + the lamp table's pools + wet specular; the slag
## lake and the haze sheets are unshaded). The glb's material names pick the shader: LAKE, Hall_Steam, POOL/Hall_Pool, else the hall's.
## The numbers (glow 0.34, lake heat, wall and floor tints, sheen) are the tuned values of the s235 r3 hall and the s242 trims (qa/sprint242/NOTES.md).
const HALL_SHADER: String = "res://game/shaders/xxi_hall.gdshader"
const HALL_POOL_SHADER: String = "res://game/shaders/xxi_hall_pool.gdshader"
const HALL_LAKE_SHADER: String = "res://game/shaders/xxi_lake.gdshader"
const HALL_STEAM_SHADER: String = "res://game/shaders/xxi_steam.gdshader"


func _hall_swap(mi: MeshInstance3D) -> void:
	if SHAFTS.has(_mission):
		_hall_swap_d00(mi)
		return
	var mm: Mesh = mi.mesh
	if mm == null:
		return
	for si: int in mm.get_surface_count():
		var bm: Material = mm.surface_get_material(si)
		if not (bm is BaseMaterial3D):
			continue
		var std: BaseMaterial3D = bm as BaseMaterial3D
		var sm: ShaderMaterial = ShaderMaterial.new()
		var nm: String = str(std.resource_name)
		if nm == "POOL" or nm == "Hall_Pool":
			sm.shader = load(HALL_POOL_SHADER)
			sm.set_shader_parameter("albedo_tex", std.albedo_texture)
			sm.set_shader_parameter("emit_tex", std.emission_texture)
		elif nm == "Hall_Steam":
			sm.shader = load(HALL_STEAM_SHADER)
		elif nm == "LAKE":
			sm.shader = load(HALL_LAKE_SHADER)
			sm.set_shader_parameter("albedo_tex", std.albedo_texture)
			sm.set_shader_parameter("emit_tex", std.emission_texture)
			sm.set_shader_parameter("glow_gain", 0.34)
		else:
			sm.shader = load(HALL_SHADER)
			sm.set_shader_parameter("lake_col", Color(1.0, 0.36, 0.07, 1.5))
			if std.albedo_texture != null:
				sm.set_shader_parameter("albedo_tex", std.albedo_texture)
			sm.set_shader_parameter("albedo_color", std.albedo_color)
			sm.set_shader_parameter("lake_h", 7.0)
			if nm == "Hall_Floor" or nm == "Hall_Wall":
				sm.set_shader_parameter("macro_gain", 1.0)
			if nm == "Hall_Wall":
				sm.set_shader_parameter("albedo_color", Color(0.66, 0.78, 1.0, 1.0))
			if nm == "Hall_Floor":
				sm.set_shader_parameter("albedo_color", Color(0.64, 0.64, 0.68, 1.0))
				sm.set_shader_parameter("albedo_floor", 0.012)
				sm.set_shader_parameter("glint_gain", 0.03)
				sm.set_shader_parameter("sheen_gain", 0.22)
			sm.set_shader_parameter("wet_mode", 1.0 if nm == "Hall_Floor" else (2.0 if nm == "Hall_Wall" else 0.0))
			sm.set_shader_parameter("rough_const", 0.72 if (nm == "Hall_Floor" or nm == "Hall_Wall") else std.roughness)
			if std.emission_enabled:
				sm.set_shader_parameter("emission_color", std.emission * std.emission_energy_multiplier)
		mm.surface_set_material(si, sm)


## The grid rectangle (Godot x, z metres): the outer edges of the map's `size` cells, field (0, 0) at the origin, rows running to -z.
static func grid_rect(size: Vector2i) -> Rect2:
	var half: float = WorldSpace.FIELD_METRES * 0.5
	var low: Vector2 = Vector2(-half, -(float(size.y - 1) * WorldSpace.FIELD_METRES + half))
	var high: Vector2 = Vector2(float(size.x - 1) * WorldSpace.FIELD_METRES + half, half)
	return Rect2(low, high - low)


## Why a free body (`body`, Godot x, z) may not stand there, or "": it must be within [constant MAX_BORDER_REACH] metres of `grid`.
static func reach_problem(body: Rect2, grid: Rect2) -> String:
	var gap: Vector2 = Vector2(maxf(maxf(grid.position.x - body.end.x, body.position.x - grid.end.x), 0.0),
		maxf(maxf(grid.position.y - body.end.y, body.position.y - grid.end.y), 0.0))
	if gap.length() > MAX_BORDER_REACH:
		return "its body stands %.0f m from the grid (at most %.0f)" % [gap.length(), MAX_BORDER_REACH]
	return ""


## The x, z corners ([low, high], Godot metres) of the triangles of `faces` (template space, turned by `basis`, put at `at`) that
## start below world height `floor_y`; empty when none does. A triangle that starts below counts whole: a post that reaches the
## floor counts at full width, a brace that leans out counts at its far end (the safe side).
static func _low_corners(faces: PackedVector3Array, basis: Basis, at: Vector3, floor_y: float) -> PackedVector2Array:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	var found: bool = false
	var tri: int = 0
	while tri + 2 < faces.size():
		var a: Vector3 = basis * faces[tri] + at
		var b: Vector3 = basis * faces[tri + 1] + at
		var c: Vector3 = basis * faces[tri + 2] + at
		tri += 3
		if minf(a.y, minf(b.y, c.y)) >= floor_y:
			continue
		found = true
		for p: Vector3 in [a, b, c]:
			low = Vector2(minf(low.x, p.x), minf(low.y, p.z))
			high = Vector2(maxf(high.x, p.x), maxf(high.y, p.z))
	if not found:
		return PackedVector2Array()
	return PackedVector2Array([low, high])


## The x, z rectangle (Godot metres) the template's local box covers once turned by `basis` and put at `at`.
static func _world_rect(box: AABB, basis: Basis, at: Vector3) -> Rect2:
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = Vector2(-INF, -INF)
	for corner: int in 8:
		var point: Vector3 = basis * box.get_endpoint(corner) + at
		low = Vector2(minf(low.x, point.x), minf(low.y, point.z))
		high = Vector2(maxf(high.x, point.x), maxf(high.y, point.z))
	return Rect2(low, high - low)


## The file's template tree (made once), or null with `_reasons[file]` set.
func _template(file: String, kind: String) -> Node3D:
	if _templates.has(file):
		return _templates[file]
	_templates[file] = null
	var path: String = _dir.path_join(file)
	var info: Dictionary = inspect_glb(path, kind == "shell")
	var why: PackedStringArray = DictRead.to_strings(info["why"])
	var tris: int = _n(info["tris"])
	var cap: int = MAX_TRIS_PLANT if kind == "plant" else (MAX_TRIS_SHELL if kind == "shell" else MAX_TRIS_HERO)
	if why.is_empty() and tris > cap:
		why.append("%d triangles, over the %s limit of %d" % [tris, kind, cap])
	if not why.is_empty():
		_reasons[file] = "refused: " + "; ".join(why)
		return null
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var err: Error = doc.append_from_file(path, state)
	var root: Node = doc.generate_scene(state) if err == OK else null
	if root == null:
		_reasons[file] = "the file cannot be read (error %d)" % err
		return null
	var _swapped: int = _share_images(path, state)
	var out: Node3D = Node3D.new()
	out.name = file.get_file().get_basename()
	var box: Array[AABB] = []
	var faces: PackedVector3Array = PackedVector3Array()
	_copy_meshes(root, out, Transform3D.IDENTITY, box, faces)
	root.free()
	if out.get_child_count() == 0 or box.is_empty():
		out.free()
		_reasons[file] = "the file holds no mesh"
		return null
	_templates[file] = out
	_tri_counts[file] = tris
	_boxes[file] = box[0]
	_faces[file] = faces
	return out


## Audit phase 3b: for each embedded image of `path` whose content (see [method glb_image_keys]) this instance has seen, put
## the earlier texture into every material of `state` that holds the new one (any texture slot), so the new texture is
## released with the state. Identical bytes decode to identical pixels, so the picture does not change. Returns the number
## of material slots changed. An image with no key (not embedded, unreadable) is left alone.
func _share_images(path: String, state: GLTFState) -> int:
	var keys: PackedStringArray = glb_image_keys(path)
	var images: Array = state.get_images()
	if keys.size() != images.size():
		return 0
	var swap: Dictionary[int, Texture2D] = {}
	for i: int in images.size():
		var tex_any: Variant = images[i]
		if not tex_any is Texture2D or keys[i].is_empty():
			continue
		var tex: Texture2D = tex_any
		if tex == null:
			continue
		if _image_share.has(keys[i]):
			var kept: Texture2D = _image_share[keys[i]]
			if kept != tex:
				swap[tex.get_instance_id()] = kept
		else:
			_image_share[keys[i]] = tex
			images_kept += 1
	if swap.is_empty():
		return 0
	var done: int = 0
	for material_any: Variant in state.get_materials():
		if not material_any is BaseMaterial3D:
			continue
		var std: BaseMaterial3D = material_any
		for slot: int in BaseMaterial3D.TEXTURE_MAX:
			var param: BaseMaterial3D.TextureParam = slot as BaseMaterial3D.TextureParam
			var held: Texture2D = std.get_texture(param)
			if held != null and swap.has(held.get_instance_id()):
				std.set_texture(param, swap[held.get_instance_id()])
				done += 1
	images_shared += swap.size()
	return done


## Audit phase 3b: one key per image of the glTF binary at `path`, in the file's own order: the image's mime type, a colon and
## the SHA-256 (hex) of its encoded bytes in the binary chunk; "" for an image that is not embedded in buffer 0 or whose
## bytes lie outside the chunk. An unreadable or non-glTF file answers an empty array (the caller shares nothing).
static func glb_image_keys(path: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 20 or f.get_32() != GLB_MAGIC or f.get_32() != 2:
		return out
	var _declared: int = f.get_32()
	var json_text: String = ""
	var bin_start: int = -1
	var bin_size: int = 0
	while f.get_position() + 8 <= f.get_length():
		var size: int = f.get_32()
		var kind: int = f.get_32()
		if size < 0 or size > f.get_length() - f.get_position():
			return out
		if kind == CHUNK_JSON and json_text.is_empty():
			if size > MAX_JSON_BYTES:
				return out
			json_text = f.get_buffer(size).get_string_from_utf8()
		else:
			if kind == CHUNK_BIN and bin_start < 0:
				bin_start = f.get_position()
				bin_size = size
			f.seek(f.get_position() + size)
	var json: JSON = JSON.new()
	if json_text.is_empty() or json.parse(json_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return out
	var doc: Dictionary = _d(json.data)
	var views: Array = _a(doc.get("bufferViews", []))
	for image: Variant in _a(doc.get("images", [])):
		var im: Dictionary = _d(image)
		var key: String = ""
		var view_index: int = _n(im.get("bufferView", -1), -1)
		if not im.has("uri") and bin_start >= 0 and view_index >= 0 and view_index < views.size():
			var view: Dictionary = _d(views[view_index])
			var offset: int = _n(view.get("byteOffset", 0), -1)
			var length: int = _n(view.get("byteLength", 0), -1)
			if _n(view.get("buffer", 0), -1) == 0 and offset >= 0 and length > 0 and offset + length <= bin_size:
				f.seek(bin_start + offset)
				var hasher: HashingContext = HashingContext.new()
				var _started: Error = hasher.start(HashingContext.HASH_SHA256)
				var _fed: Error = hasher.update(f.get_buffer(length))
				key = "%s:%s" % [_s(im.get("mimeType", "")), hasher.finish().hex_encode()]
		out.append(key)
	return out


## Copy `src`'s meshes under `dst` with their local transforms (every node kept so the importer's child transforms stay), minus
## scale guides, cameras and lights. `xf` is `src`'s transform from the template root; `box` holds the union box (one entry) and
## `faces` collects every triangle's vertices in template space.
static func _copy_meshes(src: Node, dst: Node3D, xf: Transform3D, box: Array[AABB], faces: PackedVector3Array) -> void:
	for child: Node in src.get_children():
		if String(child.name).contains(SKIP_NODE) or child is Camera3D or child is Light3D:
			continue
		var local: Transform3D = Transform3D.IDENTITY
		if child is Node3D:
			local = (child as Node3D).transform
		var mesh: Mesh = null
		if child is ImporterMeshInstance3D:
			var imi: ImporterMeshInstance3D = child as ImporterMeshInstance3D
			if imi.mesh != null:
				mesh = imi.mesh.get_mesh()
		elif child is MeshInstance3D:
			mesh = (child as MeshInstance3D).mesh
		var made: Node3D
		if mesh != null:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = mesh
			made = mi
			var part: AABB = (xf * local) * mesh.get_aabb()
			if box.is_empty():
				box.append(part)
			else:
				box[0] = box[0].merge(part)
			_collect_faces(mesh, xf * local, faces)
		else:
			made = Node3D.new()
		made.name = child.name
		made.transform = local
		dst.add_child(made)
		_copy_meshes(child, made, xf * local, box, faces)


## Append the vertices of every triangle of `mesh` (three per triangle, in the template's space) to `faces`.
static func _collect_faces(mesh: Mesh, xf: Transform3D, faces: PackedVector3Array) -> void:
	var array_mesh: ArrayMesh = mesh as ArrayMesh
	for surface: int in mesh.get_surface_count():
		if array_mesh != null and array_mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays: Array = mesh.surface_get_arrays(surface)
		var vertex_any: Variant = arrays[Mesh.ARRAY_VERTEX]
		if not vertex_any is PackedVector3Array:
			continue
		var vertices: PackedVector3Array = vertex_any
		var index_any: Variant = arrays[Mesh.ARRAY_INDEX]
		var indices: PackedInt32Array = PackedInt32Array()
		if index_any is PackedInt32Array:
			indices = index_any
		if not indices.is_empty():
			for i: int in indices.size():
				faces.append(xf * vertices[indices[i]])
		else:
			for i: int in vertices.size():
				faces.append(xf * vertices[i])


func _free_templates() -> void:
	_faces.clear()
	for file: String in _templates:
		var template: Node3D = _templates[file]
		if template != null and is_instance_valid(template):
			template.free()
	_templates.clear()


# --- reading a file's limits --------------------------------------------------------------------------------------------

## What the loader holds a `.glb` to, read from its JSON chunk and the PNG or JPEG headers of its embedded images; Godot's importer is
## not run. `{"why": PackedStringArray (empty = legal), "tris": drawn triangles, "images": int, "side": longest image side}`.
static func inspect_glb(path: String, allow_colour: bool = false) -> Dictionary:
	var out: Dictionary = {"why": PackedStringArray(), "tris": 0, "images": 0, "side": 0}
	var why: PackedStringArray = PackedStringArray()
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		why.append("the file cannot be opened")
		out["why"] = why
		return out
	if f.get_length() < 20 or f.get_32() != GLB_MAGIC or f.get_32() != 2:
		why.append("not a glTF 2 binary")
		out["why"] = why
		return out
	var _declared_length: int = f.get_32()
	var json_text: String = ""
	var bin_start: int = -1
	while f.get_position() + 8 <= f.get_length():
		var size: int = f.get_32()
		var kind: int = f.get_32()
		if size > f.get_length() - f.get_position():
			why.append("a chunk longer than the file")
			out["why"] = why
			return out
		if kind == CHUNK_JSON and json_text.is_empty():
			if size > MAX_JSON_BYTES:
				why.append("a JSON chunk of %d bytes (at most %d)" % [size, MAX_JSON_BYTES])
				out["why"] = why
				return out
			json_text = f.get_buffer(size).get_string_from_utf8()
		else:
			if kind == CHUNK_BIN and bin_start < 0:
				bin_start = f.get_position()
			f.seek(f.get_position() + size)
	var json: JSON = JSON.new()
	if json_text.is_empty() or json.parse(json_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		why.append("no readable JSON chunk")
		out["why"] = why
		return out
	var doc: Dictionary = _d(json.data)
	var used: PackedStringArray = _strings(doc.get("extensionsUsed", []), why)
	used.append_array(_strings(doc.get("extensionsRequired", []), why))
	_refuse_extensions(used, why, "file")
	for key: String in ["skins", "animations", "cameras"]:
		if not _a(doc.get(key, [])).is_empty():
			why.append("has %s" % key)
	for buffer: Variant in _a(doc.get("buffers", [])):
		if _d(buffer).has("uri"):
			why.append("a buffer with an external uri")
	var images: Array = _a(doc.get("images", []))
	out["images"] = images.size()
	if images.size() > MAX_IMAGES:
		why.append("%d images (at most %d)" % [images.size(), MAX_IMAGES])
	var views: Array = _a(doc.get("bufferViews", []))
	var side: int = 0
	f.big_endian = true
	for image: Variant in images:
		var im: Dictionary = _d(image)
		if im.has("uri") or not im.has("bufferView") or bin_start < 0:
			why.append("an image that is not embedded in the binary chunk")
			continue
		var view_index: int = _n(im["bufferView"], -1)
		var view: Dictionary = _d(views[view_index]) if view_index >= 0 and view_index < views.size() else {}
		var offset: int = _n(view.get("byteOffset", 0), -1)
		var at: int = bin_start + offset
		if view.is_empty() or offset < 0 or at + 24 > f.get_length():
			why.append("an image whose buffer view is unreadable")
			continue
		var dims: Vector2i = _image_size(f, at, _n(view.get("byteLength", 0)))
		if dims.x <= 0:
			why.append("an embedded image that is neither PNG nor JPEG")
			continue
		side = maxi(side, maxi(dims.x, dims.y))
	out["side"] = side
	if side > MAX_IMAGE_SIDE:
		why.append("an image %d px on its long side (at most %d)" % [side, MAX_IMAGE_SIDE])
	var materials: Array = _a(doc.get("materials", []))
	for material: Variant in materials:
		var md: Dictionary = _d(material)
		if _s(md.get("alphaMode", "OPAQUE")) == "BLEND":
			why.append("material '%s' is BLEND" % _s(md.get("name", "?")))
		_refuse_extensions(PackedStringArray(_d(md.get("extensions", {})).keys()), why, "material")
	out["tris"] = _drawn_triangles(doc, why, allow_colour)
	out["why"] = why
	return out


## The width and height of the PNG or JPEG whose bytes start at `at` in `f` (`size` bytes long, big-endian reads), or (0, 0).
static func _image_size(f: FileAccess, at: int, size: int) -> Vector2i:
	f.seek(at)
	if f.get_32() == PNG_SIGNATURE:
		f.seek(at + 16)
		return Vector2i(f.get_32(), f.get_32())
	f.seek(at)
	if f.get_16() != 0xFFD8:
		return Vector2i.ZERO
	var end: int = mini(at + size, f.get_length() - 9)
	while f.get_position() < end:
		if f.get_8() != 0xFF:
			continue
		var marker: int = f.get_8()
		if marker == 0xFF or marker == 0x01 or (marker >= 0xD0 and marker <= 0xD8):
			continue
		var length: int = f.get_16()
		if marker >= 0xC0 and marker <= 0xCF and marker != 0xC4 and marker != 0xC8 and marker != 0xCC:
			var _precision: int = f.get_8()
			var high: int = f.get_16()
			return Vector2i(f.get_16(), high)
		f.seek(f.get_position() + length - 2)
	return Vector2i.ZERO


static func _refuse_extensions(names: PackedStringArray, why: PackedStringArray, where: String) -> void:
	for ext: String in names:
		if REFUSED_EXTENSIONS.has(ext):
			var text: String = "%s uses %s" % [where, ext]
			if not why.has(text):
				why.append(text)


## The triangles drawn by the default scene's mesh nodes (a mesh used twice counts twice; scale guides skipped); refusals
## (vertex colour, a mode other than triangles, a skin, too many nodes) go to `why`.
static func _drawn_triangles(doc: Dictionary, why: PackedStringArray, allow_colour: bool = false) -> int:
	var nodes: Array = _a(doc.get("nodes", []))
	var meshes: Array = _a(doc.get("meshes", []))
	var accessors: Array = _a(doc.get("accessors", []))
	var scenes: Array = _a(doc.get("scenes", []))
	var roots: Array = []
	if scenes.is_empty():
		for i: int in nodes.size():
			roots.append(i)
	else:
		var scene_index: int = _n(doc.get("scene", 0), -1)
		if scene_index < 0 or scene_index >= scenes.size():
			why.append("the default scene index is out of range")
			return 0
		roots = _a(_d(scenes[scene_index]).get("nodes", []))
	var tris: int = 0
	var visited: int = 0
	var vertex_colour: bool = false
	var stack: Array = roots.duplicate()
	while not stack.is_empty():
		var index: int = _n(stack.pop_back(), -1)
		if index < 0 or index >= nodes.size():
			continue
		visited += 1
		if visited > MAX_NODES:
			why.append("more than %d nodes" % MAX_NODES)
			break
		var nd: Dictionary = _d(nodes[index])
		if _s(nd.get("name", "")).contains(SKIP_NODE):
			continue
		stack.append_array(_a(nd.get("children", [])))
		if nd.has("skin"):
			why.append("node '%s' has a skin" % _s(nd.get("name", "?")))
		var mesh_index: int = _n(nd.get("mesh", -1), -1)
		if mesh_index < 0 or mesh_index >= meshes.size():
			continue
		for prim: Variant in _a(_d(meshes[mesh_index]).get("primitives", [])):
			var pd: Dictionary = _d(prim)
			if _n(pd.get("mode", 4), -1) != 4:
				why.append("a primitive that is not a list of triangles")
				continue
			var attributes: Dictionary = _d(pd.get("attributes", {}))
			if attributes.has("COLOR_0"):
				vertex_colour = true
			var counted: int = _n(pd["indices"], -1) if pd.has("indices") else _n(attributes.get("POSITION", -1), -1)
			if counted < 0 or counted >= accessors.size():
				continue
			tris += maxi(_n(_d(accessors[counted]).get("count", 0)), 0) / 3
	if vertex_colour and not allow_colour:
		why.append("vertex colour (COLOR_0 multiplies into the albedo)")
	return tris
