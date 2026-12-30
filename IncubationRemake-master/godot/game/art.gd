class_name Art
extends RefCounted

## The screen plates, the briefing pictures and the interface sprites.
##
## All three come out of the cache the converter baked: `art/plates/*.png` and
## `art/briefing/*.png` are the shipped 8-bit BMPs and `ui/<lib>/NNN.png` the
## shape libraries, each drawn with the palette `liblib.find_palette` resolved.
## `art/index.json` says what is there.
##
## Textures are built once and kept: a screen rebuilt on every click would
## otherwise decode the same 640x480 plate each time.

const INDEX_PATH: String = "art/index.json"
const PLATE_DIR: String = "art/plates"
const BRIEFING_DIR: String = "art/briefing"
const UI_DIR: String = "ui"
## What `--hd=DIR` may replace: `<hd>/art/plates/*.png`,
## `<hd>/art/briefing/*.png` and `<hd>/ui/<lib>/NNN.png`, the cache's own
## relative paths. [method button_face] composes HD pieces at their own scale.
const HD_ART_DIRS: PackedStringArray = [PLATE_DIR, BRIEFING_DIR]

## The plate every framed screen sits on -- `GUI\plate_1.bmp`, which `aInitGUI`
## loads at `0x0044B290` and the debriefing at `0x0045D492`.
const PLATE_FRAMED: String = "plate_1"

## The library `Menu_b.lcl`'s `GUI_SetButton` and `GUI_SetIcon` index. Both
## take it as a bare number -- `0_Library` for a button and `30_Library`,
## `44_Library`, `48_Library`, `50_Library`, `52_Library` for the icons -- and
## every one of those is an element of `buttons.LIB`.
const BUTTON_LIBRARY: String = "buttons"
## The three pieces a gadget of type 3 is drawn from, as `aPrintGadget`
## `0x0043a4ab` lays them: **`base + 0` is the left cap, `base + 1` the right
## cap and `base + 2` the fill**, and the fill is repeated `Width - 2` times
## with no overlap at all (`0x0043a334`; the same arithmetic answers
## `0x0043a9d0`, which is what the engine measures the gadget with).
##
## `base` is `GUI_SetButton`'s / `GUI_SetTextButton`'s `Library` column: 0 for
## the action buttons (27x31, 18x31, 31x31) and 6 for the Upgrade Menu's name
## field (three 32x32 panel pieces). So `Width` 6 over base 0 is
## `27 + 4*31 + 18 = 169`, and `Width` 5 over base 6 is `32 + 3*32 + 32 = 160`.
const BUTTON_LEFT: int = 0
const BUTTON_RIGHT: int = 1
const BUTTON_MIDDLE: int = 2
## The lit trio, three along. **Hover and not press:** `0x0043a06d` compares
## the gadget's id with `0x00509a30`, which `0x0043a8b0` writes from the
## hit-test under the *pointer* with no button involved, repainting the one
## that was lit and the one that now is. `GUI_SetIcon`'s type 4 lights the same
## way with a single `base + 1` (`0x0043a259`).
const BUTTON_LIT_OFFSET: int = 3
const ICON_LIT_OFFSET: int = 1
## The `Library` columns the shipped windows ask for.
##
## `GUI_SetListbox` composes exactly as a button does -- `0x0043D610` builds
## the same type-3 gadget -- and `Menu_a.lcl`'s *Leveloptions* names three
## bases for one list: 12 for the top row, 18 for every row between and 24 for
## the last, each a trio of 32x22 pieces with its own lit twin three along.
const BUTTON_BASE_ACTION: int = 0
const BUTTON_BASE_FIELD: int = 6
const BUTTON_BASE_LIST_FIRST: int = 12
const BUTTON_BASE_LIST_MIDDLE: int = 18
const BUTTON_BASE_LIST_LAST: int = 24

var _paths: CachePaths = null
var _index: Dictionary = {}
var _textures: Dictionary = {}
## The `--hd=DIR` override folder, or `""`.
var _hd_dir: String = ""
## library name -> its `sprites` array out of the index.
var _libraries: Dictionary = {}


## *paths* decides, per file, whether a plate or a sprite comes from the
## chosen language's pack or from the neutral art (docs/92 section 7.6).
## *hd_dir*, when not empty, is the `--hd=DIR` folder ([method _hd_image]).
static func open(paths: CachePaths, hd_dir: String = "") -> Art:
	var art: Art = Art.new()
	art._paths = paths
	art._hd_dir = hd_dir
	art._index = CacheLoader.read_json(paths.path(INDEX_PATH))
	for entry: Variant in DictRead.as_array(art._index.get("libraries", [])):
		var row: Dictionary = entry
		art._libraries[DictRead.as_string(row["name"])] = \
			DictRead.as_array(row["sprites"])
	return art


## Whether the cache carries the art at all. A cache from an older converter
## does not, and a screen then draws its frame and its text without pictures
## rather than failing to open.
func has_art() -> bool:
	return not _index.is_empty()


func plate(name: String) -> Texture2D:
	return _texture("%s/%s.png" % [PLATE_DIR, name])


## Whether the converter was told the distribution does not ship this plate
## (`--absent-plate`, recorded in the index). Declared, never inferred: a plate
## that is merely missing is not absent.
func is_absent(name: String) -> bool:
	return DictRead.as_array(_index.get("absent", [])).has(name)


func briefing_picture(name: String) -> Texture2D:
	return _texture("%s/%s.png" % [BRIEFING_DIR, name.to_lower()])


## One sprite out of an interface library, by index.
func sprite(library: String, index: int) -> Texture2D:
	var sprites: Array = DictRead.as_array(_libraries.get(library, []))
	if index < 0 or index >= sprites.size():
		return null
	var row: Dictionary = sprites[index]
	var file: Variant = row["file"]
	if file == null:
		# An empty element: the library has the slot and no pixels. Not a
		# failure -- `lib_extract` records the same shape.
		return null
	return _texture("%s/%s/%s" % [UI_DIR, library, DictRead.as_string(file)])


func sprite_count(library: String) -> int:
	return DictRead.as_array(_libraries.get(library, [])).size()


## The offset a sprite is drawn at -- `delta_x`/`delta_y` out of the library.
func sprite_offset(library: String, index: int) -> Vector2i:
	var sprites: Array = DictRead.as_array(_libraries.get(library, []))
	if index < 0 or index >= sprites.size():
		return Vector2i.ZERO
	var row: Dictionary = sprites[index]
	return Vector2i(DictRead.as_int(row["x"]), DictRead.as_int(row["y"]))


## A button face of *width* middle segments, composed the way `aBuildGUI` draws
## one: the left cap, that many copies of the middle, then the right cap.
##
## **Edge to edge, and *width* is already the middle count.** `0x0043A9D0` is
## the engine's own measurement: it takes the left cap's width, adds the
## middle's `Width - 2` times and the right cap's once, and subtracts nothing
## anywhere. `Menu_b.lcl` writes the count as `6_Width`, so the four middles of
## [constant CampaignScreen.GUI_BUTTON_WIDTH] make 27 + 4*31 + 18 = 169 --
## which is what `screens.button_face_width` pins. An earlier reading here had
## the pieces overlapping by a column, on piece widths that were not these.
##
## Cached under a name of its own, because a composed face is an [Image] walk
## and these screens rebuild on every click.
func button_face(base: int, width: int, lit: bool = false) -> Texture2D:
	var key: String = "composed/button-%d-%d-%s" % [base, width, str(lit)]
	if _textures.has(key):
		return _textures[key]
	var shift: int = base + (BUTTON_LIT_OFFSET if lit else 0)
	var pieces: Array[Texture2D] = [
		sprite(BUTTON_LIBRARY, shift + BUTTON_LEFT),
		sprite(BUTTON_LIBRARY, shift + BUTTON_MIDDLE),
		sprite(BUTTON_LIBRARY, shift + BUTTON_RIGHT)]
	if pieces.has(null):
		_textures[key] = null
		return null
	# `--hd` pieces are composed at their pixel scale and the face is laid out
	# at the native span; a piece at a smaller scale is enlarged to match.
	var scale: int = 1
	for piece: Texture2D in pieces:
		scale = maxi(scale, Art.pixel_scale(piece, piece.get_image()))
	var left: Image = _scaled_image(pieces[0], scale)
	var middle: Image = _scaled_image(pieces[1], scale)
	var right: Image = _scaled_image(pieces[2], scale)
	var fills: int = maxi(width - 2, 0)
	var span: int = left.get_width() + fills * middle.get_width() \
		+ right.get_width()
	var tall: int = maxi(left.get_height(),
		maxi(middle.get_height(), right.get_height()))
	var face: Image = Image.create_empty(span, tall, false,
		Image.FORMAT_RGBA8)
	var at: int = _blit(face, left, 0)
	for _piece: int in range(fills):
		at = _blit(face, middle, at)
	at = _blit(face, right, at)
	var texture: ImageTexture = ImageTexture.create_from_image(face)
	if scale > 1:
		texture.set_size_override(face.get_size() / scale)
	_textures[key] = texture
	return texture


## Draw *piece* into *face* at *at*, and answer where the next one goes.
static func _blit(face: Image, piece: Image, at: int) -> int:
	face.blend_rect(piece, Rect2i(Vector2i.ZERO, piece.get_size()),
		Vector2i(at, 0))
	return at + piece.get_width()


## *texture*'s pixels at *scale* times its layout size (nearest when enlarged).
static func _scaled_image(texture: Texture2D, scale: int) -> Image:
	var image: Image = texture.get_image()
	var size: Vector2i = Vector2i(texture.get_size()) * scale
	if image.get_size() != size:
		# A copy: the headless renderer answers the texture's own image.
		image = image.duplicate() as Image
		image.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
	return image


func _texture(relative: String) -> Texture2D:
	if _textures.has(relative):
		return _textures[relative]
	var path: String = _paths.path(relative)
	if not FileAccess.file_exists(path):
		_textures[relative] = null
		return null
	var image: Image = Image.new()
	var loaded: Error = image.load_png_from_buffer(
		FileAccess.get_file_as_bytes(path))
	if loaded != OK:
		_textures[relative] = null
		return null
	var native: Vector2i = image.get_size()
	var hd: Image = _hd_image(relative, native)
	var texture: ImageTexture = ImageTexture.create_from_image(
		hd if hd != null else image)
	if hd != null:
		# Layout reads the native size: `get_size()`, atlas regions and
		# tiling stay in 640x480 units while the GPU samples the HD pixels.
		texture.set_size_override(native)
	_textures[relative] = texture
	return texture


## `<hd_dir>/<relative>` when the folder holds it as a whole multiple of
## *native* (same factor on both axes, so the aspect and every region in
## native units survive); otherwise `null` and the cache's picture stays.
## A file that is there but unusable is reported, never silently used.
func _hd_image(relative: String, native: Vector2i) -> Image:
	if _hd_dir.is_empty() or not (HD_ART_DIRS.has(relative.get_base_dir())
			or relative.begins_with(UI_DIR + "/")):
		return null
	var path: String = "%s/%s" % [_hd_dir, relative]
	if not FileAccess.file_exists(path):
		return null
	var hd: Image = Image.new()
	if hd.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		push_error("hd: %s does not decode; kept the cache's" % path)
		return null
	var factor: int = hd.get_width() / native.x
	if factor < 1 or hd.get_size() != native * factor:
		push_warning("hd: %s is %dx%d, not a multiple of %dx%d; kept the cache's"
			% [path, hd.get_width(), hd.get_height(), native.x, native.y])
		return null
	return hd


## How many times larger than its layout size a texture's pixels are: 1 for
## a cache picture, the `--hd` factor for an override.
static func pixel_scale(texture: Texture2D, image: Image) -> int:
	return maxi(image.get_width() / maxi(texture.get_width(), 1), 1)
