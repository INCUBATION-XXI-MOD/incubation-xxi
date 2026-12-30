extends RefCounted

## portraits_1218: the new 2D officer portraits for the briefing pictures `Ruther` (Cpt./Maj. Rutherford, `_C_151`) and `Reich`
## (Dr. Reich, `_C_106`, `_C_107`). XXI path only: read when `--xxi-portraits=<dir>` names a pack folder holding `ruther.jpg`
## and/or `reich.jpg` (3:4, like the 135x180 bitmaps); not read without it, off with `--xxi-off=portraits` (or `briefing`).
## Presentation only: the programme's picture rows, sizes, captions and layout are the screen's own; only the texture changes.

const ARG: String = "--xxi-portraits="
const OFF_ARG: String = "--xxi-off="
const OFF_NAMES: PackedStringArray = ["portraits", "briefing"]
## Programme picture name (lower case) -> file in the pack.
const FILES: Dictionary = {"ruther": "ruther.jpg", "reich": "reich.jpg"}

var _textures: Dictionary = {}


## The pack `--xxi-portraits=` names (the last one wins), or "".
static func dir_from_args(args: PackedStringArray) -> String:
	var out: String = ""
	for arg: String in args:
		if arg.begins_with(ARG):
			out = arg.substr(ARG.length())
	return out


## Whether any `--xxi-off=` lists portraits (or the whole briefing skin).
static func is_off(args: PackedStringArray) -> bool:
	for arg: String in args:
		if not arg.begins_with(OFF_ARG):
			continue
		for part: String in arg.substr(OFF_ARG.length()).split(",", false):
			if OFF_NAMES.has(part.strip_edges()):
				return true
	return false


## The portraits in *dir*; the ones that cannot be read are left out (a warning), so the programme's bitmap shows.
func open(dir: String) -> void:
	_textures.clear()
	for key: String in FILES:
		var file: String = FILES[key]
		var path: String = dir.path_join(file)
		if not FileAccess.file_exists(path):
			continue
		var image: Image = Image.load_from_file(path)
		if image == null or image.is_empty():
			push_warning("xxi: portrait %s cannot be read; the programme's bitmap stays" % path)
			continue
		_textures[key] = ImageTexture.create_from_image(image)


## The portrait for programme picture *name* (any case), or null.
func portrait(name: String) -> Texture2D:
	var key: String = name.to_lower()
	if not _textures.has(key):
		return null
	var out: Texture2D = _textures[key]
	return out


func count() -> int:
	return _textures.size()
