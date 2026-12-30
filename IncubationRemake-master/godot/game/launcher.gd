extends SceneTree

## The 21st Century Edition's launcher: the player picks a mode before every
## launch.
##
##     godot --path godot --script res://game/launcher.gd [-- --hd=DIR --cache=DIR]
##
## **ORIGINAL** is the 1997 game itself: the live GOG installation, started
## through `Play_Original_1997.cmd`, which runs GOG's own `Launcher.exe` in the
## game root (it reads `-english -directx` from GOG's registry entry). The live
## `Incubation.exe` must be the known-working one (`LIVE_EXE_SHA256`, the exe
## every Windows crash report on this PC names); nothing of the remake is
## involved and nothing is copied into the installation.
## **HD ENHANCED** starts this remake with `--hd=DIR` and its own settings
## profile, which starts on the ENHANCED preset ([method SliceMain._ready]),
## plus the XXI look's switches listed in `xxi_look.json` beside the HD folder
## ([method xxi_look_args]).
##
## The remake on the original data (`--profile=original`, no `--hd`) is a QA
## reference only, not offered here:
##     godot --path godot -- --profile=original

const QA_ORIGINAL: String = "original"
const HD: String = "hd"
## Where the HD folder sits beside this project in the mod's layout.
const DEFAULT_HD: String = "../../XXI_Century_Mod_Build/godot_hd"
## The live GOG installation (this project sits in it) and the script that
## starts GOG's Launcher.exe there.
const DEFAULT_GAME: String = "../.."
const ORIGINAL_CMD: String = "XXI_Century_Mod_Build/Play_Original_1997.cmd"
## The live `Incubation.exe` that ran on this PC before Sprint 12 (Windows Error
## Reporting names it in every crash report); any other exe is refused.
const LIVE_EXE_SHA256: String = \
	"4895556e5f1503782ef689d9451855ff0daa8067740bf44f5ca67d655958518c"
## Sprint 119 (owner, 2026-11-26): the file beside the HD folder that lists the
## XXI look's switches for the HD start ([method xxi_look_args]).
const XXI_LOOK: String = "xxi_look.json"
## The manifest's `"variant"` that makes an empty `"files"` list valid: the HD
## folder then carries no image or sound derived from the 1997 game, and every
## picture and sound comes from the cache (owner decision 2026-12-21, variant C).
const HD_VARIANT_NO_1997: String = "no-1997-derived"

var _args: PackedStringArray = PackedStringArray()
var _status: Label = null


## The game's user arguments for *mode*. *cache_arg* is a `--cache=DIR` the
## launcher was given, passed on unchanged, or `""`.
static func mode_args(mode: String, hd_dir: String, cache_arg: String) \
		-> PackedStringArray:
	var out: PackedStringArray = PackedStringArray([CacheLoader.PROFILE_ARG + mode])
	if mode == HD:
		out.append(CacheLoader.HD_ARG + hd_dir)
	if not cache_arg.is_empty():
		out.append(cache_arg)
	return out


## The XXI look's switches for the HD start, from [constant XXI_LOOK] in the
## folder that holds *hd_dir*: `"parts"`, each with its own switch `"on": true`,
## `"flags"` (passed as they are) and `"paths"` (switch -> a file or folder,
## relative to that file). Only `--xxi-*` and `--hd-models=` switches:
## presentation, never a rule, a save or the canonical hash. A part that is off,
## names any other switch or a path that is not there passes nothing (that part
## of the HD start stays as before); no file: nothing. A switch two parts name
## is passed once. ORIGINAL never reads it.
static func xxi_look_args(hd_dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var base: String = hd_dir.replace("\\", "/").trim_suffix("/").get_base_dir()
	var parts: Variant = CacheLoader.read_json(base.path_join(XXI_LOOK)).get("parts", {})
	if parts is Dictionary:
		for part: Variant in DictRead.as_dict(parts).values():
			if part is Dictionary:
				for arg: String in _xxi_part(DictRead.as_dict(part), base):
					if not out.has(arg):
						out.append(arg)
	return out


static func _xxi_part(part: Dictionary, base: String) -> PackedStringArray:
	var none: PackedStringArray = PackedStringArray()
	var on: Variant = part.get("on", false)
	var flags: Variant = part.get("flags", [])
	var paths: Variant = part.get("paths", {})
	if not (on is bool and DictRead.as_bool(on) and flags is Array and paths is Dictionary):
		return none
	var out: PackedStringArray = PackedStringArray()
	# A flag names no path (paths go through "paths", which checks they exist).
	for flag: Variant in DictRead.as_array(flags):
		if not (flag is String):
			return none
		var text: String = DictRead.as_string(flag)
		if not text.begins_with("--xxi-") or text.contains("/") or text.contains("\\"):
			return none
		out.append(text)
	var named: Dictionary = DictRead.as_dict(paths)
	for key: Variant in named:
		var value: Variant = named[key]
		if not (key is String and value is String):
			return none
		var flag: String = DictRead.as_string(key)
		var relative: String = DictRead.as_string(value)
		var path: String = (relative if relative.is_absolute_path()
			else base.path_join(relative)).simplify_path()
		if not (flag.ends_with("=") and _xxi_switch(flag)) or relative.strip_edges().is_empty() \
				or not (FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)):
			return none
		out.append(flag + path)
	return out


static func _xxi_switch(arg: String) -> bool:
	return arg.begins_with("--xxi-") or arg.begins_with("--hd-models=")


## Every reason the HD folder cannot be used; empty means the manifest is valid
## and every file it lists is there. The manifest decides, not a `textures/`
## folder: a game page the pack does not list falls back to the cache
## ([method MeshBuilder.load_textures]). An empty `"files"` list is valid only
## with `"variant": "no-1997-derived"` ([constant HD_VARIANT_NO_1997]); without
## it an empty list is still refused. `"layers"`, when present, must be an Array
## (its names are not interpreted: `godot_hd_sync.py` lists the layers it was
## asked for, files of one layer may sit in any folder). A folder the manifest
## needs is checked through the files in it: a missing one makes them missing.
## Also the check of a direct `--hd=DIR` start ([method SliceMain.hd_refusal_for]).
static func hd_problems(hd_dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var manifest: Dictionary = CacheLoader.read_json(
		hd_dir.path_join("hd_manifest.json"))
	# A manifest that is there but unreadable or not an object is the manifest's problem, not a missing folder.
	if not FileAccess.file_exists(hd_dir.path_join("hd_manifest.json")) \
			and not DirAccess.dir_exists_absolute(hd_dir.path_join("textures")):
		out.append("HD files not found: %s has no textures/ folder" % hd_dir)
		return out
	var unusable: String = "HD files unusable: missing or invalid hd_manifest.json in %s" % hd_dir
	var listed: Variant = manifest.get("files")
	if not (listed is Array) or not (manifest.get("layers", []) is Array):
		out.append(unusable)
		return out
	var files: Array = DictRead.as_array(listed)
	var variant: Variant = manifest.get("variant")
	if files.is_empty() and not (variant is String
			and DictRead.as_string(variant) == HD_VARIANT_NO_1997):
		out.append(unusable)
		return out
	var missing: int = 0
	for entry: Variant in files:
		var raw: Variant = DictRead.as_dict(entry).get("path") if entry is Dictionary else null
		if not (raw is String) or DictRead.as_string(raw).strip_edges().is_empty():
			out.append("HD files unusable: invalid path in %s/hd_manifest.json" % hd_dir)
			return out
		var path: String = hd_dir.path_join(DictRead.as_string(raw))
		# An empty override silently falls back to the cache in MeshBuilder.
		if not FileAccess.file_exists(path) or FileAccess.get_size(path) <= 0:
			missing += 1
	if missing > 0:
		out.append("HD files incomplete: %d of %d missing, empty or unreadable in %s"
			% [missing, files.size(), hd_dir])
	return out


## Every reason the live game in *game_dir* cannot be started; empty means
## GOG's Launcher.exe, the start script and the known-working Incubation.exe
## are there. Read-only: nothing in the installation is written.
static func original_problems(game_dir: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for needed: String in ["Launcher.exe", ORIGINAL_CMD]:
		if not FileAccess.file_exists(game_dir.path_join(needed)):
			out.append("Original game: %s not found in %s" % [needed, game_dir])
	var exe: String = game_dir.path_join("Incubation.exe")
	if not FileAccess.file_exists(exe):
		out.append("Original game: Incubation.exe not found in %s" % game_dir)
	elif FileAccess.get_sha256(exe) != LIVE_EXE_SHA256:
		out.append("Original game: Incubation.exe is not the known-working one (sha256 %s...)"
			% LIVE_EXE_SHA256.left(8))
	return out


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	root.title = "Incubation - 21st Century Edition"
	var hd_dir: String = _hd_dir()
	# The same check the game makes at start-up: missing or unsupported data
	# is named here instead of failing after the click.
	var opened: Dictionary = CacheLoader.locate(_args)
	var cache_problem: String = ""
	if not DictRead.as_bool(opened["ok"]):
		push_warning(DictRead.as_string(opened["reason"]))
		cache_problem = "Game data is missing or unsupported. Check the installation."
	var hd_problem: String = "\n".join(hd_problems(hd_dir))
	var runtime_problem: String = "\n".join(original_problems(_game_dir()))

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(440, 0)
	center.add_child(box)
	var title: Label = Label.new()
	title.text = "INCUBATION\n21st Century Edition"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var original: Button = _mode_button(box, "ORIGINAL — 1997 EXPERIENCE",
		"The original 1997 game: your GOG installation, started by GOG's launcher.\nIts own saves and options; no HD file is read.",
		runtime_problem, _launch_original)
	var _hd: Button = _mode_button(box, "HD ENHANCED — MODERN GRAPHICS",
		"HD world textures, interface, effects and cutscene art,\nenhanced lighting and shading.",
		cache_problem if not cache_problem.is_empty() else hd_problem,
		_launch.bind(HD))
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	_status.text = "\n".join(PackedStringArray(
		[runtime_problem, cache_problem, hd_problem])).strip_edges()
	box.add_child(_status)
	root.add_child(center)
	if not original.disabled:
		original.grab_focus.call_deferred()


func _mode_button(box: VBoxContainer, caption: String, detail: String,
		problem: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 44)
	button.disabled = not problem.is_empty()
	button.pressed.connect(action)
	box.add_child(button)
	var label: Label = Label.new()
	label.text = detail
	label.add_theme_font_size_override("font_size", 11)
	label.modulate = Color(1, 1, 1, 0.7)
	box.add_child(label)
	return button


func _hd_dir() -> String:
	var given: String = CacheLoader.hd_dir(_args)
	if not given.is_empty():
		return given
	return ProjectSettings.globalize_path("res://").path_join(DEFAULT_HD).simplify_path()


func _game_dir() -> String:
	return ProjectSettings.globalize_path("res://").path_join(DEFAULT_GAME).simplify_path()


func _launch(mode: String) -> void:
	var engine: PackedStringArray = PackedStringArray()
	# An editor binary needs the project; an exported game is the project.
	if not OS.has_feature("template"):
		engine.append_array(["--path", ProjectSettings.globalize_path("res://")])
	engine.append("--")
	var hd_dir: String = _hd_dir()
	engine.append_array(mode_args(mode, hd_dir, _cache_arg()))
	if mode == HD:
		# The pack may have changed while the chooser was open.
		var problems: PackedStringArray = hd_problems(hd_dir)
		if not problems.is_empty():
			_status.text = "\n".join(problems)
			return
		engine.append_array(xxi_look_args(hd_dir))
	var pid: int = OS.create_process(OS.get_executable_path(), engine)
	if pid <= 0:
		_status.text = "Could not start the game (%s)" % OS.get_executable_path()
		return
	quit()


## The genuine game, checked again at the click: the files may have changed
## since the window opened.
func _launch_original() -> void:
	var problems: PackedStringArray = original_problems(_game_dir())
	if not problems.is_empty():
		_status.text = "\n".join(problems)
		return
	var script: String = _game_dir().path_join(ORIGINAL_CMD).replace("/", "\\")
	var pid: int = OS.create_process("cmd.exe", PackedStringArray(["/c", script]))
	if pid <= 0:
		_status.text = "Could not start the original game (%s)" % script
		return
	quit()


func _cache_arg() -> String:
	for arg: String in _args:
		if arg.begins_with(CacheLoader.CACHE_ARG):
			return arg
	return ""
