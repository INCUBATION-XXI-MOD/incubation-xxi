class_name OptionsScreen
extends CampaignScreen

signal volume_changed(channel: String, hundredths: int)

## The options -- the six that are connected, and not one that is not.
##
## The original has eight, and `Txtmod_h` 50..58 are their hover hints:
## *Toggle Speaker Position*, *Set Music Volume*, *Set FX Volume*, *Set
## Difficulty Level*, *Enemy Move on/off*, *Select Cursor and Animation Level*,
## *Select Animation Resolution*, *Set Speech Volume*. Three of those have
## nothing behind them in this remake -- there is no speaker layout, no cursor
## level and no animation-resolution switch -- and docs/92 section 7.1 classes
## a control that does nothing as a defect in the remake's own interface
## rather than as a period detail. So they are **absent**, and the five that
## remain are joined by two the original had no icon for: the gore level of
## `Game.opt`'s dword 10, and the `Faithful` preset section 7.1 puts in front
## of the whole first list of reproduced defects. Speech was on the absent
## list while the remake had no unit speech; docs/99 section 8 shipped it,
## and the row came back on 2026-09-13.
##
## **Difficulty is where it is writable and nowhere else.** `Txtmod_h` 58 says
## it aloud -- *Set Difficulty Level (only in main map during campaign)* -- and
## the remake has a second reason: [member TurnState.ai_level] is item 5 of the
## canonical hash, so writing it into a running mission would move the hash of
## a game in progress and a slot saved before the change would stop matching
## the world it restores. Off the campaign map the row still appears and still
## does something: it sets what the **next** new campaign starts at. In a
## paused mission it is left out entirely.

## `Txtmod_h`'s option hints, which are the captions here.
const ID_MUSIC: int = 51
const ID_FX: int = 52
const ID_SPEECH: int = 57
const ID_DIFFICULTY: int = 53
## The one that names the restriction aloud.
const ID_DIFFICULTY_ON_MAP: int = 58

## The remake's own, for the two the original has no icon for and for the
## values every row shows beside its caption.
const OWN_DIFFICULTY: String = "shell.difficulty.%d"
const OWN_GORE: String = "shell.gore"
const OWN_GORE_LEVEL: String = "shell.gore.%d"
const OWN_FAITHFUL: String = "shell.faithful"
const OWN_FONT: String = "shell.font"
const OWN_FONT_GAME: String = "shell.font.game"
const OWN_FONT_READABLE: String = "shell.font.readable"
const OWN_GRAPHICS: String = "shell.graphics"
const OWN_GRAPHICS_PRESET: String = "shell.graphics.%d"
const OWN_LANGUAGE: String = "shell.language"
const OWN_ON: String = "shell.on"
const OWN_OFF: String = "shell.off"


var settings: GameSettings = null
## The live campaign difficulty when the player is on the campaign map, or
## [constant NO_CAMPAIGN] anywhere else. Set by the host, because whether the
## difficulty is campaign state or a default is the host's decision and not
## this screen's (docs/92 section 7.15 S6).
const NO_CAMPAIGN: int = -1
var campaign_difficulty: int = NO_CAMPAIGN
## True in the pause shell, where the difficulty row is left out altogether.
var in_mission: bool = false
## The language in use, and every language the cache offers (the base
## first). **A row when there are two or more and the player is out of a
## mission, a line otherwise**: a selector with one entry is an inert
## control, and a switch reloads the whole scene, which would drop an
## unsaved mission -- so in the pause shell the line stays a line, gated the
## way the difficulty row is (docs/92 section 7.6).
var language: String = Localization.FALLBACK_LANGUAGE
var languages: PackedStringArray = PackedStringArray()

## `Menu_a.lcl`'s *Leveloptions* writes a setting as two gadgets: a
## right-aligned caption (`GUI_SetText ... 2_Format`) and, beside it, the
## changeable value on its **own** small field -- `GUI_SetButton`/
## `GUI_SetTextButton (..., 6_Library, ..., 2_Width)`, which is `32 + 32` = 64
## units of the name field's pieces. Only the value is a gadget; the caption is
## text. Enumerated settings keep that shape; the two volumes use sliders so
## the whole range is visible and any level can be reached directly.
## Eleven rows at their longest -- three volumes, difficulty, gore,
## `Faithful`, font, graphics, controls and language -- have to end above
## *Back*, so they start under the title and sit one unit apart (a field is
## [constant CampaignScreen.GUI_BUTTON_HEIGHT], 31, tall).
const ROW_AT: Vector2 = Vector2(60.0, 64.0)
const ROW_STEP: float = 32.0
const VALUE_X: float = 300.0
const VALUE_WIDTH: int = 4
## Six of the field face's 32-unit pieces, exactly as a wide settings field.
const VOLUME_SLIDER_WIDTH: float = 192.0
const VOLUME_SLIDER_PIECES: int = 6
## `buttons.LIB` 48/49: the small green arrow and its lit twin.
const VOLUME_GRABBER: int = 48
## The field is 32 px including its metal frame; 22 px is its green interior.
const VOLUME_GRABBER_HEIGHT: int = 22
const VOLUME_FRAME_INSET: float = 4.0
const VOLUME_VALUE_X: float = 504.0
const CAPTION_DROP: float = 8.0

const XXI_FILL: Color = Color(0.28, 0.62, 0.44, 0.90)
const XXI_FILL_HALF: float = 4.0
## Sprint 318, XXI only: the settings pane, in plate units. Nine rows without the difficulty, one more with it
## (the language row or line is always the last of them).
const XXI_PANE_AT: Vector2 = Vector2(50.0, 64.0)
const XXI_PANE_WIDTH: float = 520.0
const XXI_PANE_PAD: float = 4.0
const XXI_ROWS_BASE: int = 9
const XXI_VOLUME_ROWS: int = 3
## XXI: the rows start a little lower, so the title does not touch the pane.
const XXI_ROW_DROP: float = 8.0
## XXI: a value field is as wide as a volume slider.
const XXI_VALUE_WIDTH: int = 6
## XXI: the green inside of a field face lies below the middle of the whole face (plate units).
const XXI_VALUE_SINK: float = 4.0

var _rows: Control = null
var _row_index: int = 0
var _volume_grabber_normal: Texture2D = null
var _volume_grabber_lit: Texture2D = null
## The XXI pane layer under the rows; null while this screen is drawn the 1997 way.
var _xxi_under: Control = null
## The heading, kept because [method dress_title] has no undo: a switch of the layer replaces it.
var _title: Label = null


func build() -> void:
	_place_heading()
	_xxi_panes()
	_rows = gui_layer()
	refresh()

	add_button("back", BANK_MISSION, ID_BACK, 0)


func _place_heading() -> void:
	_title = make_label(strings_own(OWN_OPTIONS))
	_title.position = Vector2(8.0, 0.0)
	dress_title(_title)
	body().add_child(_title)


## The graphics row on this very screen switches the layer (main's `apply_graphics` gets here through [method
## refresh_xxi_backdrop]), but the heading and the panes are dressed when they are built and [method refresh]
## rebuilds the rows only: without this the panes stayed over the 1997 plate after ENHANCED was left, and a
## screen opened outside ENHANCED never got them.
func xxi_layer_changed(enabled: bool) -> void:
	if _rows == null or enabled == (_xxi_under != null):
		return
	body().remove_child(_title)
	_title.queue_free()
	_place_heading()
	if enabled:
		_xxi_panes()
		# Under the rows, where [method build] puts them.
		if _xxi_under != null:
			root().move_child(_xxi_under, _rows.get_index())
	else:
		root().remove_child(_xxi_under)
		_xxi_under.queue_free()
		_xxi_under = null
	# The rows too, for a caller that does not refresh by itself (the agent's `graphics` verb).
	refresh()


## Sprint 318 (round 2), XXI only: one pane under the three volumes alone, with the plate left visible behind the
## game settings; a hairline under each setting row that stops before its control, so the eye runs from caption
## to field.
func _xxi_panes() -> void:
	var under: Control = xxi_layer()
	if under == null:
		return
	_xxi_under = under
	var count: int = XXI_ROWS_BASE + (0 if in_mission else 1)
	var _pane: ColorRect = xxi_pane(Rect2(XXI_PANE_AT + Vector2(0.0, XXI_ROW_DROP - XXI_PANE_PAD),
		Vector2(XXI_PANE_WIDTH, ROW_STEP * float(count) + 2.0 * XXI_PANE_PAD)), under, XXI_ACCENT)
	for index: int in range(1, count):
		var y: float = ROW_AT.y + XXI_ROW_DROP + ROW_STEP * float(index) - XXI_EDGE
		var _guide: ColorRect = xxi_rule(Vector2(ROW_AT.x, y),
			VALUE_X - ROW_AT.x - XXI_ROW_INSET, under)


func refresh() -> void:
	if _rows == null or settings == null:
		return
	clear_children(_rows)
	_row_index = 0

	_add_volume_row("music", label_for(BANK_SQUAD, ID_MUSIC),
		settings.music_volume)
	_add_volume_row("fx", label_for(BANK_SQUAD, ID_FX), settings.fx_volume)
	_add_volume_row("speech", label_for(BANK_SQUAD, ID_SPEECH),
		settings.speech_volume)
	if not in_mission:
		var on_map: bool = campaign_difficulty != NO_CAMPAIGN
		var level: int = campaign_difficulty if on_map else settings.difficulty
		# **The short caption, with the long one as the hint.** `Txtmod_h` 58
		# is *Set Difficulty Level (only in main map during campaign)*, and
		# the caption column ends where the value field begins: the
		# parenthetical ran under the field and was cut mid-word. It is the
		# sentence a hover hint is for, which is what `Txtmod_h` 50..58 are in
		# the original anyway.
		_add_row("difficulty", label_for(BANK_SQUAD, ID_DIFFICULTY),
			_named(OWN_DIFFICULTY, level),
			"" if on_map else label_for(BANK_SQUAD, ID_DIFFICULTY_ON_MAP))
	_add_row("gore", strings_own(OWN_GORE),
		_named(OWN_GORE_LEVEL, settings.gore_level))
	_add_row("faithful", strings_own(OWN_FAITHFUL),
		strings_own(OWN_ON if settings.faithful else OWN_OFF))
	# The shipped bitmap font cannot be scaled or antialiased, so at anything
	# past the 640x480 base it is drawn at hard-edged multiples. The period
	# look is one click away and the readable one is the default -- see
	# [member GameSettings.game_font].
	_add_row("font", strings_own(OWN_FONT),
		strings_own(OWN_FONT_GAME if settings.game_font
			else OWN_FONT_READABLE))
	# The original's picture is the default -- [member GameSettings.graphics].
	_add_row("graphics", strings_own(OWN_GRAPHICS),
		_named(OWN_GRAPHICS_PRESET, settings.graphics))
	_add_row("controls", strings_own("touch.controls"),
		strings_own("touch.mode.%d" % settings.control_mode), strings_own("touch.help"))
	# A language switch reloads the scene. The map can hold unsaved
	# progress even when no mission is running.
	var live_map: bool = campaign_difficulty != NO_CAMPAIGN and xxi_read()
	if languages.size() > 1 and not in_mission and not live_map:
		_add_row("language", strings_own(OWN_LANGUAGE), language)
		return
	# Keep the active language visible when switching is unavailable.
	var _language: Label = gui_text("%s: %s" % [strings_own(OWN_LANGUAGE),
		language], Vector2(ROW_AT.x, _row_top() + CAPTION_DROP), ALIGN_LEFT, INK_LABEL, _rows)
	if xxi_read():
		# Round two: a read-only line, so it is quieter than the rows with a field.
		_language.add_theme_color_override("font_color", XXI_INK_DISABLED)


## One setting: the caption as text, the value on its own field.
##
## Clicking the field cycles an enumerated value. *hint* is what the field
## says on hover, for a row whose caption cannot say all of it.
func _add_row(action: String, caption: String, value: String,
		hint: String = "") -> void:
	var top: float = _row_top()
	var _caption: Label = gui_text(caption,
		Vector2(ROW_AT.x, top + CAPTION_DROP), ALIGN_LEFT, INK_LABEL, _rows)
	var field: Button = gui_text_button("option:" + action, value,
		Vector2(VALUE_X, top), XXI_VALUE_WIDTH if xxi_read() else VALUE_WIDTH, _rows, Art.BUTTON_BASE_FIELD)
	if xxi_read():
		_sink_value(field)
		# The face pieces come out a little wider than a slider: same right edge.
		field.anchor_right = (VALUE_X + VOLUME_SLIDER_WIDTH - 2.5) / PLATE_SIZE.x
		field.add_theme_color_override("font_color", XXI_INK_ITEM)
		field.add_theme_color_override("font_hover_color", XXI_INK_HOVER)
		field.add_theme_color_override("font_focus_color", XXI_INK_HOVER)
	if hint != "":
		var _hint: HintControl = hint_over(field, hint)
	_row_index += 1


## Where the next row starts, in plate units.
func _row_top() -> float:
	return ROW_AT.y + ROW_STEP * float(_row_index) + (XXI_ROW_DROP if xxi_read() else 0.0)


## XXI: put a field's value in the middle of the green inside, which follows the window's size.
func _sink_value(field: Button) -> void:
	field.resized.connect(func() -> void:
		var drop: float = XXI_VALUE_SINK * field.size.y / float(face_height(Art.BUTTON_BASE_FIELD))
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			var box: StyleBox = field.get_theme_stylebox(state)
			if box is StyleBoxTexture:
				box.content_margin_top = drop)


## One audio setting: a direct manipulation control and its live percentage.
##
## The host applies and persists every stepped value. The label changes here,
## beside the thumb the player is looking at, so a silent channel still gives
## an immediate and unambiguous answer.
func _add_volume_row(channel: String, caption: String,
		hundredths: int) -> void:
	var top: float = _row_top()
	var _caption: Label = gui_text(caption,
		Vector2(ROW_AT.x, top + CAPTION_DROP), ALIGN_LEFT, INK_LABEL, _rows)
	var slider: HSlider = HSlider.new()
	slider.name = "%s_volume" % channel
	slider.min_value = GameSettings.VOLUME_MIN
	slider.max_value = GameSettings.VOLUME_MAX
	slider.step = GameSettings.VOLUME_STEP
	slider.value = clampi(hundredths, GameSettings.VOLUME_MIN,
		GameSettings.VOLUME_MAX)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var inset: float = _dress_volume_slider(slider)
	place_on_plate(slider, Vector2(VALUE_X + inset, top),
		Vector2(VOLUME_SLIDER_WIDTH - 2.0 * inset, GUI_BUTTON_HEIGHT))
	_rows.add_child(slider)
	var value: Label = gui_text(_volume_text(roundi(slider.value)),
		Vector2(VOLUME_VALUE_X, top + CAPTION_DROP), ALIGN_LEFT, INK_VALUE,
		_rows)
	if xxi_read():
		# A fixed right edge for the live readout, whatever the localised "off" string is.
		var right: float = XXI_PANE_AT.x + XXI_PANE_WIDTH - 2.0 * XXI_PANE_PAD
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		place_on_plate(value, Vector2(VOLUME_VALUE_X, top + CAPTION_DROP),
			Vector2(right - VOLUME_VALUE_X, TEXT_LINE_HEIGHT))
	slider.value_changed.connect(
		_on_volume_changed.bind(channel, value))
	_row_index += 1


func _on_volume_changed(raw: float, channel: String, value: Label) -> void:
	var hundredths: int = roundi(raw)
	value.text = _volume_text(hundredths)
	volume_changed.emit(channel, hundredths)


## Replace Godot's bright theme with the same shipped pieces every other
## setting on this screen uses. The empty progress styles are intentional:
## the arrow says where the value is, while a modern coloured fill would sit
## on top of the period field and bring the visual mismatch back.
func _dress_volume_slider(slider: HSlider) -> float:
	if art == null:
		return 0.0
	var track: Texture2D = art.button_face(Art.BUTTON_BASE_FIELD,
		VOLUME_SLIDER_PIECES, false)
	var grabber: Texture2D = _volume_grabber(false)
	if track == null or grabber == null:
		return 0.0
	var inset: float = VOLUME_FRAME_INSET
	var track_box: StyleBoxTexture = _face_box(track, Art.BUTTON_BASE_FIELD)
	# HSlider asks its track style for a minimum height. A button stretches the
	# same box over its own rectangle, but without these margins the slider
	# collapses the 32-pixel face into a hairline.
	track_box.content_margin_top = track.get_height() * 0.5
	track_box.content_margin_bottom = track.get_height() * 0.5
	# HSlider already keeps the whole arrow inside its own range. Inset that
	# range by the metal edge and expand the background back out, so the
	# endpoint leaves the field's frame visible.
	track_box.expand_margin_left = inset
	track_box.expand_margin_right = inset
	slider.add_theme_stylebox_override("slider", track_box)
	slider.add_theme_stylebox_override("grabber_area", _volume_fill(track.get_height()))
	slider.add_theme_stylebox_override("grabber_area_highlight",
		_volume_fill(track.get_height()))
	slider.add_theme_icon_override("grabber", grabber)
	slider.add_theme_icon_override("grabber_disabled", grabber)
	var lit: Texture2D = _volume_grabber(true)
	slider.add_theme_icon_override("grabber_highlight",
		lit if lit != null else grabber)
	return inset


## Nothing on the 1997 path; a mint bar up to the thumb on the XXI path.
func _volume_fill(track_height: int) -> StyleBox:
	if not xxi_read():
		return StyleBoxEmpty.new()
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = XXI_FILL
	# The slider draws this as tall as its track; pull it in to a bar.
	var trim: float = minf(XXI_FILL_HALF - track_height * 0.5, 0.0)
	fill.expand_margin_top = trim
	fill.expand_margin_bottom = trim
	return fill


## Scale the shipped arrow with nearest-neighbour sampling: it fills the
## field inside its metal frame without blurring the indexed pixel art. Kept
## per screen so rebuilding a row does not rebuild the same texture.
func _volume_grabber(lit: bool) -> Texture2D:
	if lit and _volume_grabber_lit != null:
		return _volume_grabber_lit
	if not lit and _volume_grabber_normal != null:
		return _volume_grabber_normal
	var index: int = VOLUME_GRABBER + (Art.ICON_LIT_OFFSET if lit else 0)
	var source: Texture2D = art.sprite(Art.BUTTON_LIBRARY, index)
	if source == null or source.get_height() <= 0:
		return null
	var image: Image = source.get_image().duplicate() as Image
	# An `--hd` sprite keeps its extra pixels; the layout stays native.
	var factor: int = Art.pixel_scale(source, image)
	var width: int = roundi(float(source.get_width())
		* float(VOLUME_GRABBER_HEIGHT) / float(source.get_height()))
	image.resize(width * factor, VOLUME_GRABBER_HEIGHT * factor,
		Image.INTERPOLATE_NEAREST)
	var scaled: ImageTexture = ImageTexture.create_from_image(image)
	if factor > 1:
		scaled.set_size_override(Vector2i(width, VOLUME_GRABBER_HEIGHT))
	if lit:
		_volume_grabber_lit = scaled
	else:
		_volume_grabber_normal = scaled
	return scaled


## How loud the row is, as a share of the range rather than as attenuation.
##
## It read `-40.0 dB`, which is the floor and inaudible, and nothing on the
## screen said so; a player who clicked once from full volume saw a number
## change and heard the game go quiet with no way to read why.
func _volume_text(hundredths: int) -> String:
	var span: int = GameSettings.VOLUME_MAX - GameSettings.VOLUME_MIN
	var share: int = roundi(float(
		hundredths - GameSettings.VOLUME_MIN) * 100.0 / float(span))
	if share <= 0:
		return strings_own(OWN_OFF)
	return "%d%%" % share


## The name of one enumerated value. **No numeric fallback**: every value that
## reaches here has been clamped into range, so a missing key is a missing
## string and must come back as the marker the suites gate on rather than as a
## number that reads like a caption.
func _named(key_pattern: String, value: int) -> String:
	return strings_own(key_pattern % value)
