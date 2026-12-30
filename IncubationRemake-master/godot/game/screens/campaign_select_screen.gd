class_name CampaignSelectScreen
extends CampaignScreen

## Which of the two campaigns a new game runs -- docs/27 section 8.
##
## `tables/campaign.json` carries both as records: campaign 1 opens at `_C_100`
## on `_C_XXX` and seeds Bratt, West and Maxon; campaign 2 opens at `_C_140` on
## `_C_YYY` and seeds **nothing**, because `aCreateUnitPoolForCampaign(2)` is a
## bare `return TRUE` -- its opening squad is the four units the mission places
## itself.
##
## The original front end never offered both at once, so no LCL bank contains
## names for this selector. The GOG distribution does: `Graphics/Title.bmp`
## names the base game and `Install/Title.bmp` names the expansion. The
## converter bakes those two pictures as the cards below, while the readable
## captions use the same product names through the remake's localisation seam.

## Kept for unnamed save-slot metadata; the selector itself uses product names.
const OWN_CAMPAIGN: String = "shell.campaign"
const CAMPAIGN_TITLE: Dictionary = {
	1: "shell.campaign.base",
	2: "shell.campaign.wilderness",
}
const CAMPAIGN_COVER: Dictionary = {
	1: "title",
	2: "wilderness_title",
}

## A remake-owned layout, because the original had no two-product chooser.
## Both cards fit inside `plate_1`'s frame and keep the bottom action row clear.
## Our own cover pictures (12-26), `<hd>/ui/campaign_cover/<campaign>.png`, for a card whose plate is absent.
const OWN_COVER_DIR: String = "ui/campaign_cover"
const CARD_AT: Vector2 = Vector2(60.0, 78.0)
const CARD_SIZE: Vector2 = Vector2(248.0, 282.0)
const CARD_GAP: float = 24.0
const CARD_INSET: float = 6.0
const COVER_ASPECT: float = 4.0 / 3.0
# Keep the base cover where `KEEP_ASPECT_CENTERED` used to draw it inside the
# old 202-unit area. Wilderness is 632x455 rather than 4:3, so `STRETCH_SCALE`
# changes it by only about four percent and makes both campaign covers occupy
# exactly the same rectangle without cropping either picture.
const COVER_TOP: float = 18.5
const COVER_HEIGHT: float = (CARD_SIZE.x - CARD_INSET * 2.0) / COVER_ASPECT
const CAPTION_TOP: float = 218.0

const XXI_FILL_GROUND: Color = Color(0.06, 0.13, 0.10, 0.95)
const XXI_FILL_RIM: Color = Color(0.40, 0.68, 0.52)
const XXI_NUMERAL_SIZE: int = 64

var host: CampaignHost = null
var _hd_chooser: bool = false
var _heading: Label = null
var _card_layer: Control = null


func xxi_backdrop_group() -> String:
	return "soldier"


func xxi_layer_changed(enabled: bool) -> void:
	# setup() calls once before build. Switch appearance only on a preset change.
	if _card_layer == null or enabled == _hd_chooser:
		return
	for part: Control in [_heading, _card_layer]:
		part.get_parent().remove_child(part)
		part.queue_free()
	clear_children(_buttons_row())
	build()
	_lay_out_buttons()


func build() -> void:
	_hd_chooser = xxi_read()
	_heading = place_title(label_for(BANK_MENU, MainMenuScreen.ID_START_CAMPAIGN))
	if _hd_chooser:
		_heading.clip_text = true
		var display: Font = xxi_colony_font(true)
		if display != null:
			_heading.add_theme_font_override("font", display)
			_heading.add_theme_font_size_override("font_size", XXI_TITLE_SIZE + 5)

	_card_layer = gui_layer()
	var numbers: Array = CampaignState.FIRST_MISSION.keys()
	numbers.sort()
	var buttons: Array[Button] = []
	for index: int in range(numbers.size()):
		var number: int = numbers[index]
		buttons.append(_campaign_card(number, index, _card_layer))
	if buttons.size() == 2:
		buttons[0].focus_neighbor_left = buttons[0].get_path_to(buttons[1])
		buttons[0].focus_neighbor_right = buttons[0].get_path_to(buttons[1])
		buttons[1].focus_neighbor_left = buttons[1].get_path_to(buttons[0])
		buttons[1].focus_neighbor_right = buttons[1].get_path_to(buttons[0])

	add_button("back", BANK_MISSION, ID_BACK, 0)


## The same secondary action as Instant Action. Keep the original Back
## button instance, its caption, signal and sounds.
func _lay_out_buttons() -> void:
	if not _hd_chooser:
		super()
		return
	var key: Button = _buttons_row().get_child(0) as Button
	var chosen: Font = xxi_colony_font(true)
	if chosen == null:
		chosen = ThemeDB.fallback_font
	var points: int = 16
	while points > 9 and chosen.get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT,
			-1.0, points).x > 148.0:
		points -= 1
	place_on_plate(key, Vector2(79, 420), Vector2(168, 29))
	key.clip_text = true
	key.alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_theme_font_override("font", chosen)
	key.add_theme_font_size_override("font_size", points)
	var dark: Color = Color(0.018, 0.068, 0.052, 0.98)
	var off: Color = Color(0.03, 0.055, 0.047, 0.94)
	for state_name: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.set_corner_radius_all(2)
		box.set_border_width_all(1)
		box.content_margin_left = 4.0
		box.content_margin_right = 4.0
		box.bg_color = dark
		box.border_color = XXI_PANE_EDGE
		match state_name:
			"hover":
				box.bg_color = Color(0.10, 0.33, 0.24)
				box.border_color = XXI_ACCENT
			"pressed":
				box.bg_color = Color(0.045, 0.16, 0.12)
				box.border_color = XXI_INK_LABEL
			"disabled":
				box.bg_color = off
				box.border_color = Color(XXI_PANE_EDGE, 0.29)
			"focus":
				box.draw_center = false
				box.border_color = XXI_INK_ITEM
		key.add_theme_stylebox_override(state_name, box)
	key.add_theme_color_override("font_color", XXI_INK_LABEL)
	key.add_theme_color_override("font_hover_color", Color.WHITE)
	key.add_theme_color_override("font_pressed_color", XXI_ACCENT)
	key.add_theme_color_override("font_disabled_color", Color(0.59, 0.68, 0.64))


func _campaign_card(number: int, index: int, into: Control) -> Button:
	# The slot follows the plate layout, but the card inside it does not inherit
	# a non-4:3 window's independent x/y stretch. That keeps the cover, caption
	# and border one proportional object instead of preserving only the cover.
	var slot: AspectRatioContainer = AspectRatioContainer.new()
	slot.name = "CampaignCardSlot%d" % number
	slot.ratio = CARD_SIZE.x / CARD_SIZE.y
	slot.stretch_mode = AspectRatioContainer.STRETCH_FIT
	slot.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	slot.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place_on_plate(slot,
		CARD_AT + Vector2((CARD_SIZE.x + CARD_GAP) * float(index), 0.0),
		CARD_SIZE)
	into.add_child(slot)

	var card: Button = Button.new()
	card.name = "CampaignCard%d" % number
	card.focus_mode = Control.FOCUS_ALL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.clip_contents = true
	card.tooltip_text = _campaign_title(number)
	card.pressed.connect(_on_pressed.bind("start:%d" % number))
	arm_sounds(card)
	card.add_theme_stylebox_override("normal",
		_card_style(Color(0.0, 0.0, 0.02, 0.70), INK_DISABLED, 1))
	card.add_theme_stylebox_override("hover",
		_card_style(Color(0.03, 0.08, 0.03, 0.82), INK_ROSTER, 2))
	card.add_theme_stylebox_override("pressed",
		_card_style(Color(0.05, 0.12, 0.05, 0.90), INK_VALUE, 2))
	card.add_theme_stylebox_override("focus",
		_card_style(Color(0.0, 0.0, 0.0, 0.0), INK_ROSTER, 3))
	slot.add_child(card)

	var cover: TextureRect = TextureRect.new()
	cover.name = "CampaignCover%d" % number
	cover.texture = art.plate(DictRead.as_string(
		CAMPAIGN_COVER.get(number, ""))) if art != null else null
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_SCALE
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.anchor_right = 1.0
	cover.offset_left = CARD_INSET
	cover.offset_top = COVER_TOP
	cover.offset_right = -CARD_INSET
	cover.offset_bottom = COVER_TOP + COVER_HEIGHT
	card.add_child(cover)
	if cover.texture == null and xxi_read():
		cover.texture = _own_cover(number)
		if cover.texture == null:
			_fill_card(card, index)
		else:
			cover.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var caption: Label = make_label(_campaign_title(number), 0, FNT_LABEL)
	caption.name = "CampaignTitle%d" % number
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_color_override("font_color", INK_TITLE)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.anchor_right = 1.0
	caption.anchor_bottom = 1.0
	caption.offset_left = CARD_INSET
	caption.offset_top = CAPTION_TOP
	caption.offset_right = -CARD_INSET
	caption.offset_bottom = -CARD_INSET
	card.add_child(caption)
	if _hd_chooser:
		_finish_campaign_card(card, caption)
	return card


## The two original covers and both card slots keep their aspect and bounds.
## A mint edge marks either mouse hover or keyboard focus, without obscuring the cover.
func _finish_campaign_card(card: Button, caption: Label) -> void:
	card.add_theme_stylebox_override("normal",
		_card_style(Color(0.012, 0.040, 0.030, 0.94), XXI_PANE_EDGE, 1))
	card.add_theme_stylebox_override("hover",
		_card_style(Color(0.075, 0.26, 0.18), XXI_ACCENT, 2))
	card.add_theme_stylebox_override("pressed",
		_card_style(Color(0.045, 0.16, 0.12), XXI_INK_LABEL, 2))
	var ring: StyleBoxFlat = _card_style(Color.TRANSPARENT, XXI_INK_ITEM, 2)
	ring.draw_center = false
	card.add_theme_stylebox_override("focus", ring)
	caption.offset_top = COVER_TOP + COVER_HEIGHT + 7.0
	caption.offset_left = 12.0
	caption.offset_right = -12.0
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.max_lines_visible = 2
	caption.add_theme_color_override("font_color", XXI_INK_LABEL)
	caption.add_theme_font_size_override("font_size", 15)


## The cover of [constant OWN_COVER_DIR] for campaign *number* under the `--hd=` tree; null when there is none.
func _own_cover(number: int) -> Texture2D:
	var cli: PackedStringArray = OS.get_cmdline_args()
	cli.append_array(OS.get_cmdline_user_args())
	var hd: String = CacheLoader.hd_dir(cli)
	if hd.is_empty():
		return null
	var path: String = hd.path_join(OWN_COVER_DIR).path_join("%d.png" % number)
	if not FileAccess.file_exists(path):
		return null
	var image: Image = Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	var _chain: Error = image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## The XXI card without a cover picture: a framed steel field with the campaign's numeral, drawn in code.
func _fill_card(card: Button, index: int) -> void:
	var field: Panel = Panel.new()
	field.name = "CampaignFill"
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.anchor_right = 1.0
	field.offset_left = CARD_INSET
	field.offset_top = COVER_TOP
	field.offset_right = -CARD_INSET
	field.offset_bottom = COVER_TOP + COVER_HEIGHT
	field.add_theme_stylebox_override("panel",
		_card_style(XXI_FILL_GROUND, XXI_FILL_RIM, 2))
	card.add_child(field)
	var numeral: Label = make_label("I".repeat(index + 1), 0, FNT_TITLE)
	numeral.name = "CampaignNumeral"
	numeral.mouse_filter = Control.MOUSE_FILTER_IGNORE
	numeral.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numeral.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	numeral.set_anchors_preset(Control.PRESET_FULL_RECT)
	numeral.add_theme_font_size_override("font_size", XXI_NUMERAL_SIZE)
	numeral.add_theme_color_override("font_color", XXI_FILL_RIM)
	dress_display(numeral)
	field.add_child(numeral)


func _campaign_title(number: int) -> String:
	var key: String = DictRead.as_string(CAMPAIGN_TITLE.get(number, ""))
	if key != "":
		return strings_own(key)
	var pattern: String = strings_own(OWN_CAMPAIGN)
	return pattern % number if pattern.contains("%d") else pattern


static func _card_style(background: Color, border: Color,
		width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	return style
