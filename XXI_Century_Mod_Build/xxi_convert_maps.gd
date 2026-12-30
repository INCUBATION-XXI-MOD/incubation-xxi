extends SceneTree

## Audit phase 3c item 4: the Godot half of xxi_convert_maps.py (run through qa/godot_bg.py, windowed, so the compressor is the game's).
## Reads a list {relative path: {src, source}} (source = "srgb" | "generic": the loader's Image.CompressSource for the uniform), makes
## each picture with XxiScenery.texture_image -- the function the loader itself runs: decode, mipmaps, S3TC -- and saves it as
## <out>/<relative path without extension>.dds. The DDS is read back with Image.load_dds_from_buffer and must have the same format,
## size, mipmap count and the same bytes as the image that was saved; any miss prints `xxi_convert_maps FAIL` and ends the run non-zero.
##   --list=<json> --out=<dir> --report=<json>   report: {relative path: {status: "dds"|"kept", reason, format, width, height, mips, bytes}}
const XxiScenery = preload("res://game/xxi_scenery.gd")
var _args: PackedStringArray = OS.get_cmdline_user_args()
var _fails: int = 0


func _arg(name: String) -> String:
	for arg: String in _args:
		if arg.begins_with("--" + name + "="):
			return arg.substr(name.length() + 3)
	return ""


func _initialize() -> void:
	_run.call_deferred()


func _fail(what: String) -> void:
	_fails += 1
	print("xxi_convert_maps FAIL %s" % what)


func _run() -> void:
	await process_frame
	var list_path: String = _arg("list")
	var out: String = _arg("out")
	var report_path: String = _arg("report")
	if list_path.is_empty() or out.is_empty() or report_path.is_empty():
		_fail("needs --list= --out= --report=")
		quit(2)
		return
	var todo: Dictionary = DictRead.as_dict(JSON.parse_string(FileAccess.get_file_as_string(list_path)))
	var names: Array = todo.keys()
	names.sort()
	var report: Dictionary = {}
	var started: int = Time.get_ticks_msec()
	for rel: Variant in names:
		report[rel] = _one(str(rel), DictRead.as_dict(todo[rel]), out)
	var file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, " ", true) + "\n")
	file.close()
	print("xxi_convert_maps pictures %d, %d ms" % [report.size(), Time.get_ticks_msec() - started])
	print("xxi_convert_maps done, %d failures" % _fails)
	quit(1 if _fails > 0 else 0)


func _one(rel: String, item: Dictionary, out: String) -> Dictionary:
	var source: int = Image.COMPRESS_SOURCE_SRGB if DictRead.as_string(item.get("source", "")) == "srgb" \
		else Image.COMPRESS_SOURCE_GENERIC
	if not ["srgb", "generic"].has(DictRead.as_string(item.get("source", ""))):
		_fail("%s: source %s is neither srgb nor generic" % [rel, item.get("source", "")])
		return {"status": "kept", "reason": "bad source"}
	var problems: PackedStringArray = PackedStringArray()
	var image: Image = XxiScenery.texture_image(DictRead.as_string(item.get("src", "")), source, problems)
	if image == null:
		_fail("%s: %s" % [rel, "; ".join(problems)])
		return {"status": "kept", "reason": "unreadable"}
	if not image.is_compressed() or not problems.is_empty():
		return {"status": "kept", "reason": "; ".join(problems) if not problems.is_empty() else "not block-compressed"}
	if not image.has_mipmaps():
		_fail("%s: no mipmaps" % rel)
		return {"status": "kept", "reason": "no mipmaps"}
	var target: String = out.path_join(rel.get_basename() + ".dds")
	var _made: Error = DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	var saved: Error = image.save_dds(target)
	if saved != OK:
		_fail("%s: save_dds error %d" % [rel, saved])
		return {"status": "kept", "reason": "save_dds failed"}
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(target)
	var back: Image = Image.new()
	if back.load_dds_from_buffer(bytes) != OK:
		_fail("%s: the DDS does not read back" % rel)
	elif back.get_format() != image.get_format() or back.get_width() != image.get_width() \
			or back.get_height() != image.get_height() or back.get_mipmap_count() != image.get_mipmap_count():
		_fail("%s: read back %d %dx%d mips %d, made %d %dx%d mips %d" % [rel, back.get_format(), back.get_width(), back.get_height(),
			back.get_mipmap_count(), image.get_format(), image.get_width(), image.get_height(), image.get_mipmap_count()])
	elif back.get_data() != image.get_data():
		_fail("%s: the DDS holds other texels than the image that was saved" % rel)
	return {"status": "dds", "reason": "", "format": image.get_format(), "width": image.get_width(), "height": image.get_height(),
		"mips": image.get_mipmap_count(), "bytes": bytes.size()}
