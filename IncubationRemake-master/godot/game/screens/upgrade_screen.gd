class_name UpgradeScreen
extends CampaignScreen

## *Upgrade Menu* -- `Menu_b.lcl`'s `:UpGrade;`, window 2, the one campaign
## window that loads a plate of its own (`plate_6` at `0x0045BFBB`, immediately
## before `[0x510A38] = 2`).
##
## The plate is not a frame but a set of painted panels, and the screen's whole
## layout is those panels: the model window at `(63, 134)` 249x128, the item
## window at `(399, 136)` 186x127 and the column of **six** skill boxes between
## them -- all three measured off `plate_6` itself, whose interior is pure
## black where the game draws. Six, not five: the shipped screen fills five and
## the hover hints `Txtmod_b` 160..165 name six, one per skill of
## `+0x1A..+0x1F`.
##
## What the buttons do is `0x0045A770`'s jump table, decoded from the byte map
## at `0x0045BE50` rather than from the disassembler's switch labels:
##
## | gadget | case | what |
## |---|---|---|
## | 0 | `0x0045A970` | *Buy Item* |
## | 3 | `0x0045ABFB` | the name field |
## | 4 | `0x0045AD2D` | *Select Unit* |
## | 5 | `0x0045ADB9` | *Commend Unit* |
## | 6 / 7 | `0x0045AF03` / `0x0045B07B` | the item arrows |
## | 10 / 11 | `0x0045B2D6` / `0x0045B3C9` | *Select Weapon* / *Select Equipment* |
## | 16 | `0x0045B4BC` | the *i* |
## | 18 | `0x0045B507` | *Undo* |
## | 19 | `0x0045B583` | *Exit* |
## | 20 / 21 | `0x0045B1C0` / `0x0045B23E` | the soldier arrows |
##
## **`Undo` is a snapshot, not a step back.** `0x0045B507` copies 91 bytes from
## `0x00510E00` over the soldier's record and calls `0x0043BD40`, which puts
## the whole economy block back; the snapshot is taken where the window is
## built (`0x0045C054`, with `0x0043BD20` beside it), so it undoes **the whole
## visit to this soldier** and not the last purchase. That is why *Buy Item*
## and *Undo* share a position: gadget 0 and gadget 18 are both written at
## `(405, 384)`. Which of the two that position shows is decided **per
## catalogue row**, not per visit -- see [method buy_offered].
##
## Two things on this screen turn. The item is thirty pre-rendered frames --
## `Libs/Items/item_w{icon}.LIB` and `item_e{icon}.LIB`, which is what
## `aPrintOnlyWeapon` `0x00474150` and `aPrintOnlyEquip` `0x00474080` walk with
## the element count as the wrap. The soldier is a **live model**:
## `aBuildRotatingUnit` `0x00458170` copies the record and starts an animation
## on it, and the engine's camera for it is named `RotatingCamera`.

const ID_TITLE: int = 100
const ID_SELECT_UNIT: int = 101
const ID_SELECT_WEAPON: int = 102
const ID_SELECT_EQUIPMENT: int = 103
const ID_BUY: int = 105
const ID_POINTS: int = 106
const ID_COMMENDATIONS: int = 108
const ID_COMMEND: int = 111
const ID_UNDO: int = 112
const ID_ITEM_COST: int = 121
const ID_RANGE: int = 123
const ID_ACCURACY: int = 125
const ID_DAMAGE: int = 127
const ID_ACTION_POINTS: int = 129
const ID_SKILL_COST: int = 136
const ID_SKILL_LEFT: int = 137
const ID_EXIT: int = 5
## `Txtmod_b` 160..165, one per skill box, in `+0x1A..+0x1F` order but starting
## at *Battle Fitness* -- 160 names the fitness the tall first box shows and
## 161..165 the five proficiencies.
const ID_HINT_FITNESS: int = 160
## `Txtmod_b` 166..173 name **regions of this window** rather than gadgets:
## *Squad information*, *Item to purchase*, *Soldier profile*, *Soldier's
## weapon information*, *Inventory*, *Action points*, *Total skill points,
## skill points available and commendations*, *Unit to upgrade*. Which
## rectangle each one covers is **UNVERIFIED** -- the strings name no
## coordinates and the help mode's own painter has not been read -- so the
## pairing below is this remake's reading of the eight names.
const ID_HINT_SQUAD: int = 166
const ID_HINT_ITEM: int = 167
const ID_HINT_PROFILE: int = 168
const ID_HINT_WEAPON: int = 169
const ID_HINT_INVENTORY: int = 170
const ID_HINT_ACTION_POINTS: int = 171
const ID_HINT_SKILL_POINTS: int = 172
const ID_HINT_UNIT: int = 173
## The seven regions, in step with [constant HINT_IDS]. *Unit to upgrade* is
## not here: it goes on the name field itself, which is a gadget.
const HINT_IDS: Array[int] = [ID_HINT_SQUAD, ID_HINT_PROFILE, ID_HINT_ITEM,
	ID_HINT_WEAPON, ID_HINT_INVENTORY, ID_HINT_ACTION_POINTS,
	ID_HINT_SKILL_POINTS]
const HINT_REGIONS: Array[Rect2] = [
	Rect2(0.0, 66.0, 640.0, 22.0),
	MODEL_WINDOW,
	ITEM_WINDOW,
	Rect2(455.0, 282.0, 175.0, 70.0),
	Rect2(60.0, 270.0, 210.0, 56.0),
	Rect2(125.0, 294.0, 60.0, 20.0),
	Rect2(274.0, 272.0, 40.0, 90.0),
]

## The header pair, both right-aligned captions with their values beside them.
const POINTS_LABEL_AT: Vector2 = Vector2(220.0, 75.0)
const POINTS_VALUE_AT: Vector2 = Vector2(225.0, 75.0)
const MEDALS_LABEL_AT: Vector2 = Vector2(430.0, 75.0)
const MEDALS_VALUE_AT: Vector2 = Vector2(435.0, 75.0)

## `GUI_SetTextButton (3_gdtID, 0_fntID, 110_WinText, 6_Library, 145_x, 95_y,
## 5_Width)` and the centred name over it,
## `GUI_SetText (20_txtID, 1_fntID, 110_WinText, 220_x, 117_y, ..., 1_cX, ...)`.
##
## It is gadget **type 3**, exactly like the action buttons (`0x0043cff0`
## writes the same type byte `0x0043cd10` does), so the field is composed the
## same way -- `6 + (8 x 3) + 7`, three 32x32 pieces between two -- and comes
## to 160 by 32 rather than the 173 this once measured off a screenshot.
const NAME_AT: Vector2 = Vector2(220.0, 117.0)
const NAME_FIELD_WIDTH: int = 5
const NAME_BOX_AT: Vector2 = Vector2(145.0, 95.0)
## The typing box sits inside the plate piece rather than over its border.
const NAME_FIELD_INSET: Vector2 = Vector2(6.0, 4.0)
## `+0x00` is a 16-byte name field with room for a terminator (docs/10 section 5).
const NAME_LIMIT: int = 15

## Measured off `plate_6`: the black interior the model is drawn into, and the
## black interior of the item window.
const MODEL_WINDOW: Rect2 = Rect2(63.0, 134.0, 249.0, 128.0)
const ITEM_WINDOW: Rect2 = Rect2(399.0, 136.0, 186.0, 127.0)
## The six skill boxes, from the bright separators at y 88/144/187/231/272/
## 313/354 across x 315..399.
const SKILL_COLUMN_X: float = 316.0
const SKILL_COLUMN_WIDTH: float = 82.0
const SKILL_BOX_EDGES: Array[float] = [89.0, 145.0, 188.0, 232.0, 273.0,
	314.0, 354.0]

## `GUI_SetIcon` -- the soldier arrows at the model window's left edge and the
## item arrows at the item window's right edge, both `50` over `48`.
const UNIT_PREV_AT: Vector2 = Vector2(68.0, 227.0)
const UNIT_NEXT_AT: Vector2 = Vector2(68.0, 240.0)
const ITEM_PREV_AT: Vector2 = Vector2(570.0, 227.0)
const ITEM_NEXT_AT: Vector2 = Vector2(570.0, 240.0)
const INFO_AT: Vector2 = Vector2(570.0, 350.0)
const ICON_PREV: int = 50
const ICON_NEXT: int = 48
const ICON_INFO: int = 44

const BUY_AT: Vector2 = Vector2(405.0, 384.0)
const SELECT_UNIT_AT: Vector2 = Vector2(60.0, 384.0)
const COMMEND_AT: Vector2 = Vector2(60.0, 416.0)
const SELECT_WEAPON_AT: Vector2 = Vector2(232.0, 384.0)
const SELECT_EQUIPMENT_AT: Vector2 = Vector2(232.0, 416.0)
const EXIT_AT: Vector2 = Vector2(405.0, 416.0)

## The item's own readouts. **The alignment is the `Format` column, not `cX`:**
## `0x00439777` subtracts half the measured width at `Format == 1` and the
## whole of it at `2`, and `cX` is a separate word the printer takes as its own
## argument. The two columns agree in 72 of `Menu_*.lcl`'s 121 `GUI_SetText`
## calls, which is why reading the wrong one showed up in exactly one place --
## `GUI_SetText (8_txtID, 1_fntID, 120_WinText, 500_x, 116_y, 0_Style, 0_cX,
## ..., 1_Format)`, the item's name, which is **centred** on 500 and ran off
## the plate drawn from its left edge.
const ITEM_NAME_AT: Vector2 = Vector2(500.0, 116.0)
const ITEM_RANGE_AT: Vector2 = Vector2(464.0, 325.0)
const ITEM_RANGE_VALUE_X: float = 469.0
const ITEM_ACCURACY_AT: Vector2 = Vector2(464.0, 340.0)
const ITEM_ACCURACY_VALUE_X: float = 469.0
const ITEM_DAMAGE_AT: Vector2 = Vector2(557.0, 325.0)
const ITEM_DAMAGE_VALUE_X: float = 561.0
const ITEM_ACTION_AT: Vector2 = Vector2(557.0, 340.0)
const ITEM_ACTION_VALUE_X: float = 561.0
## `GUI_SetText (9_txtID, ..., 517_x, 290_y, ..., 2_Format)` with its value at
## `15_txtID ... 521_x ... 0_Format`. `21_txtID`'s *Skill points* caption at
## `(517, 305)` has **no** value slot in the layout table, so that one keeps
## the remake's own gap.
const ITEM_COST_AT: Vector2 = Vector2(517.0, 290.0)
const ITEM_COST_VALUE_X: float = 521.0
const ITEM_SKILL_AT: Vector2 = Vector2(517.0, 305.0)
const VALUE_GAP: float = 5.0
## The description box the *i* opens, from the call that opens it:
## `0x00458B2D` and `0x004587A6` both hand `0x00432B70`/`0x00432BD0` the
## rectangle `(405, 140)` by `170 x 110`, which is the item window's interior.
const DESCRIPTION_BOX: Rect2 = Rect2(405.0, 140.0, 170.0, 110.0)

## The inventory strip under the model window, and the skill-point readout
## `GUI_SetText (22, ..., 137_WinText, 304_x, 349_y, 2_cX)` beside it.
const WEAPON_NAME_AT: Vector2 = Vector2(66.0, 278.0)
const WEAPON_ICON_AT: Vector2 = Vector2(66.0, 296.0)
const WEAPON_ICON_SIZE: Vector2 = Vector2(56.0, 24.0)
const AMMO_AT: Vector2 = Vector2(130.0, 300.0)
const CARRIED_AT: Vector2 = Vector2(190.0, 292.0)
const CARRIED_STEP: float = 30.0
const CARRIED_SIZE: Vector2 = Vector2(26.0, 30.0)
const SKILL_LEFT_AT: Vector2 = Vector2(304.0, 349.0)
const SKILL_BAR: Rect2 = Rect2(278.0, 276.0, 12.0, 50.0)
## Ten skill points is `0x00458416`'s cap, so the bar has ten segments.
const SKILL_BAR_SEGMENTS: int = 10

## The portrait corner: the rank where the shipped screen shows it, and the
## hit points under it. The original draws a second, smaller render of the
## soldier here; **which** view that is is UNVERIFIED, so this draws only the
## two numbers -- and where it puts the hit points is UNVERIFIED too, which is
## why they are tucked under the rank rather than out on the plate's frame.
const PORTRAIT_HP_AT: Vector2 = Vector2(105.0, 120.0)
const PORTRAIT_RANK_AT: Vector2 = Vector2(118.0, 105.0)

## The turntables and the small inventory icons.
const WEAPON_TURNTABLE: String = "item_w%d"
const EQUIPMENT_TURNTABLE: String = "item_e%d"
const WEAPON_ICONS: String = "uweapons"
const EQUIPMENT_ICONS: String = "uequip"
const SKILL_ICONS: String = "uicons"

## How fast the two things on this screen turn.
##
## **UNVERIFIED.** The engine advances the item's frame from the GUI's own
## paint loop and wraps it on the library's element count; what that loop's
## rate is has not been measured, and the model's spin comes from a camera this
## remake does not reproduce. Both are named here so a measurement replaces a
## constant rather than a scattering of magic numbers.
const ITEM_SPIN_FPS: float = 15.0
const MODEL_SPIN_DEGREES: float = 45.0
## The turntable's camera: a narrow field from far back, so the body's own
## proportions survive the turn (see [method _build_model_window]).
const MODEL_CAMERA_FOV: float = 30.0
const MODEL_CAMERA_DISTANCE: float = 6.0
const MODEL_CAMERA_PITCH: float = -8.0
## The old 2.1 m camera's 0.95 m eye, carried back along its own pitch so the
## framing is unchanged: `0.95 + (6.0 - 2.1) * tan(8 deg)`.
const MODEL_CAMERA_HEIGHT: float = 1.5

## Sprint 99 part 3, the `--hd` edition only ([member HdModels.active]): the
## model window is drawn at the size it really takes on screen -- window
## pixels, not the plate's units -- times this, and the [TextureRect] filters it
## back down, so the figure is sharp and its edges smooth at any window size.
## The 1997 window ([constant MODEL_WINDOW] times two, which is one screen
## pixel at 1280x960 and blurry above it) is kept whenever the edition is off.
## The camera's field is vertical, so a window of the plate's own aspect frames
## the figure exactly as the 1997 one does.
const WINDOW_SUPERSAMPLE: float = 2.0
## No side of the window's picture beyond this, whatever the display.
const WINDOW_MAX_SIDE: float = 4096.0
## On top of the supersampling: multisampled edges, so the armour's thin plates
## and the rim along them do not sparkle as the figure turns.
const WINDOW_MSAA: Viewport.MSAA = Viewport.MSAA_4X
## Sprint 99 part 3: the window's own lights, on [constant HdModels.LAYER]
## only (a replaced body, nothing else): a cool rim from behind -- one light
## past each shoulder, nearly level so it lines the back, the head and the
## legs' outline rather than the tops of the boots -- so the armour's edges
## read against the window's black, and a low warm key from the front left so
## the body models instead of reading as flat grey (the camera's fill,
## [method HdModels.fill_light], comes from the right). The body's metal
## answers a light from behind only near its outline (where the view grazes
## it), hence the rim's strength. Parented to the camera, so the lights stay
## put while the figure turns; shown only while [member HdModels.active].
const RIM_NAME: String = "HdBodyRim"
## Per light (two rims, then the key): yaw from the camera's own view (180
## would shine straight at the lens), pitch, strength, colour, highlight.
const RIM_YAWS: PackedFloat32Array = [150.0, 212.0, -40.0]
const RIM_PITCHES: PackedFloat32Array = [-12.0, -12.0, -25.0]
const RIM_ENERGIES: PackedFloat32Array = [4.0, 4.0, 0.6]
const RIM_COLOURS: PackedColorArray = [Color(0.80, 0.88, 1.0),
	Color(0.80, 0.88, 1.0), Color(1.0, 0.94, 0.86)]
const RIM_SPECULARS: PackedFloat32Array = [0.8, 0.8, 0.5]
## Sprint 99 part 3: a faint cool glow behind the figure (the window's own
## background, under the figure's picture), so the rim separates against
## something rather than pure black: this colour at the window's centre,
## fading to nothing at [constant GLOW_RADIUS] of its half-size.
const GLOW_COLOUR: Color = Color(0.16, 0.19, 0.24, 0.55)
const GLOW_RADIUS: float = 0.62

## The remake's own lines: what the original says with a greyed button.
const OWN_REFUSED: String = "upgrade.%s"
const OWN_NOBODY: String = "upgrade.nobody"

var host: CampaignHost = null
## The roster slot on show, or [constant Roster.NO_SLOT].
var selected: int = Roster.NO_SLOT
## Which half of the catalogue the item window is showing, and which id.
var item_kind: String = CampaignHost.KIND_WEAPONS
var item_id: int = -1
## Whether the *i* is down, which is what puts the hover hints on the boxes.
var hints: bool = false
## Whether the name box is open for typing. Gadget 3 is a `GUI_SetTextButton`
## and not a label: clicking it renames the soldier, and `0x00458449` greys it
## when the record is the hero's (docs/10 section 5.11).
var _renaming: bool = false

## What [method select] saved and *Undo* puts back -- the record, the purse and
## the medals, which is exactly what `0x0045B507` and `0x0043BD40` restore.
var _saved: UnitState = null
var _saved_points: int = 0
var _saved_medals: int = 0

## Gadget 18's own enable flag -- see [method undo_offered].
var _undo_armed: bool = false

## The four shaded faces the *i*'s description page binds, built once.
##
## [method refresh] rebuilds the whole panel on every click, and building them
## per redraw re-reads `fonts/index.json` and walks the atlas pixel by pixel
## four times over.
var _description_faces: Array[FontFile] = []

## `Data.txt`'s blocks -- the descriptions the *i* shows. Set by [SliceMain];
## a cache made before the converter grew the document leaves it empty and the
## *i* then shows nothing rather than failing.
var descriptions: InfoText = null

## Where the shipped faces are read from, for the description page. Set by
## [SliceMain]; `null` leaves the page in the readable face, which is what a
## screen built with no cache in a suite gets.
var paths: CachePaths = null

## The bodies, when the cache carries them. Set by [SliceMain] before
## [method setup]; without it the model window stays empty and the rest of the
## screen works.
var library: CharismaLibrary = null

## Sprint 99: the `--hd` edition's replacement bodies ([HdModels]), set by
## [SliceMain] with [member library]; null or inactive (any preset but
## ENHANCED) leaves the 1997 body, exactly as before. When set, the model
## window also carries the replaced body's camera-side fill
## ([method HdModels.fill_light]), on that body's layer only.
var hd_models: HdModels = null
var _fill: DirectionalLight3D = null
## Sprint 99 part 3: the window's rim ([method rim_light]) and the picture the
## window is drawn on ([method _fit_window]); null without [member hd_models].
var _rim: Node3D = null
var _glow: TextureRect = null
var _view: TextureRect = null

var _panel: Control = null
var _message: Label = null
var _item_view: TextureRect = null
var _item_frame: float = 0.0
var _viewport: SubViewport = null
var _pivot: Node3D = null
var _figure: CharismaBody = null
## The weapon the window's body was last built for -- `-1` before the first
## build. A purchase that changes the record's weapon changes which body the
## model selector names, so *Buy Item* compares against this and rebuilds
## only then; an equipment purchase or a refusal keeps the body it has.
var _figure_weapon: int = -1
var _spin: float = 0.0

## Sprint 142 (XXI path, off unless `--xxi-menu=` names a pack): the skin that stands in for the 1997 plate. Null = the 1997 screen,
## byte for byte. Set by the host before [method setup]. Under it every control keeps its text, action and sound; only where it
## stands and how it is dressed change ([method _refresh_skinned]).
var skin: XxiUpgradeSkin = null
var _title_label: Label = null
var _unit_arrows: Array[Button] = []
var _item_arrows: Array[Button] = []
var _info_button: Button = null
var _buy_button: Button = null
var _buy_action: String = ""


func plate_name() -> String:
	return PLATE_NONE if skin != null else PLATE_UPGRADE


func build() -> void:
	if skin != null:
		_build_skinned()
		return
	var _title: Label = place_title(label_for(BANK_MISSION, ID_TITLE))
	_build_model_window()
	_build_item_window()
	_panel = gui_layer()
	_message = gui_text("", Vector2(320.0, 366.0), ALIGN_CENTRE, INK_LABEL)

	var _prev: Button = gui_icon("prev_unit", ICON_PREV, UNIT_PREV_AT)
	var _next: Button = gui_icon("next_unit", ICON_NEXT, UNIT_NEXT_AT)
	var _item_prev: Button = gui_icon("prev_item", ICON_PREV, ITEM_PREV_AT)
	var _item_next: Button = gui_icon("next_item", ICON_NEXT, ITEM_NEXT_AT)
	var _info: Button = gui_icon("info", ICON_INFO, INFO_AT)

	var _unit: Button = gui_button("select_unit", BANK_MISSION, ID_SELECT_UNIT,
		SELECT_UNIT_AT)
	var _commend: Button = gui_button("commend", BANK_MISSION, ID_COMMEND,
		COMMEND_AT)
	var _weapons: Button = gui_button("select_weapon", BANK_MISSION,
		ID_SELECT_WEAPON, SELECT_WEAPON_AT)
	var _equipment: Button = gui_button("select_equipment", BANK_MISSION,
		ID_SELECT_EQUIPMENT, SELECT_EQUIPMENT_AT)
	var _exit: Button = gui_button("map", BANK_MISSION, ID_EXIT, EXIT_AT)
	refresh()


## The window the soldier turns in: a [SubViewport] with a camera of its own,
## because the body is a `Node3D` and this screen is a [CanvasLayer].
func _build_model_window() -> void:
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	# **A world of its own.** A [SubViewport] shares its parent's [World3D] by
	# default, and the parent here is the root -- so the camera below rendered
	# the campaign map with a marine standing in the middle of the city.
	_viewport.own_world_3d = true
	_viewport.size = window_pixels(Vector2.ZERO, false)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_pivot = Node3D.new()
	_pivot.name = "RotatingUnit"
	_viewport.add_child(_pivot)
	var camera: Camera3D = Camera3D.new()
	camera.name = "RotatingCamera"
	camera.current = true
	# A standing marine is about 1.8 m in Godot space
	# ([constant WorldSpace.WORLD_UNITS_PER_METRE]), and the window is 249x128
	# of the plate's units -- so it is nearly twice as wide as it is tall and
	# the figure is framed on its height. The engine's own camera is not
	# reproduced -- see [constant MODEL_SPIN_DEGREES].
	#
	# **A long lens, from far back.** The first camera stood 2.1 m from the
	# figure at Godot's default 75-degree field, and a rifle swinging towards
	# the viewer as the body turned was drawn as a blade twice its length --
	# the near end of a 0.6 m barrel was a third closer than the far end. At
	# 30 degrees from 6 m the same frame holds the same height
	# (`tan(15) * 6.0 == tan(37.5) * 2.1`) and the weapon keeps its shape at
	# every yaw (2026-09-12, checked against P0_001 at eight yaws).
	camera.fov = MODEL_CAMERA_FOV
	# Under the XXI skin the figure fills a tall bay, so the same lens stands nearer (see [constant XxiUpgradeSkin.CAMERA_DISTANCE]).
	camera.position = Vector3(0.0, MODEL_CAMERA_HEIGHT, MODEL_CAMERA_DISTANCE) if skin == null \
		else Vector3(0.0, XxiUpgradeSkin.CAMERA_HEIGHT, XxiUpgradeSkin.CAMERA_DISTANCE)
	camera.rotation_degrees = Vector3(MODEL_CAMERA_PITCH, 0.0, 0.0)
	_viewport.add_child(camera)
	_viewport.add_child(SunShadow.fill())
	# Lights [constant HdModels.LAYER] alone, which only a replaced body is on;
	# shown while the replacement is ([method hd_changed]).
	if hd_models != null:
		_fill = HdModels.fill_light()
		_fill.visible = hd_models.active
		camera.add_child(_fill)
		_rim = rim_light()
		_rim.visible = hd_models.active
		camera.add_child(_rim)
	var view: TextureRect = TextureRect.new()
	view.texture = _viewport.get_texture()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	place_on_plate(view, MODEL_WINDOW.position, MODEL_WINDOW.size)
	root().add_child(_viewport)
	if hd_models != null:
		_glow = window_glow()
		_glow.visible = hd_models.active and skin == null
		place_on_plate(_glow, MODEL_WINDOW.position, MODEL_WINDOW.size)
		root().add_child(_glow)
	root().add_child(view)
	if hd_models != null or skin != null:
		_view = view


## The model window's picture size: the 1997 one (the plate's units times two)
## unless *hd*, then *on_screen* -- the window's size in real window pixels --
## times [constant WINDOW_SUPERSAMPLE], no side past [constant
## WINDOW_MAX_SIDE]. Nothing measured yet (a zero size) keeps the 1997 one.
static func window_pixels(on_screen: Vector2, hd: bool) -> Vector2i:
	var old: Vector2i = Vector2i(int(MODEL_WINDOW.size.x * 2.0),
		int(MODEL_WINDOW.size.y * 2.0))
	var shown: Vector2 = on_screen.abs()
	if not hd or shown.x < 1.0 or shown.y < 1.0:
		return old
	var want: Vector2 = shown * WINDOW_SUPERSAMPLE
	var side: float = maxf(want.x, want.y)
	if side > WINDOW_MAX_SIDE:
		want *= WINDOW_MAX_SIDE / side
	want = want.round()
	return Vector2i(maxi(1, int(want.x)), maxi(1, int(want.y)))


## The window's own lights (see [constant RIM_YAWS]): one node holding them,
## to be parented to the window's camera and shown or hidden as one.
static func rim_light() -> Node3D:
	var rim: Node3D = Node3D.new()
	rim.name = RIM_NAME
	for index: int in range(RIM_YAWS.size()):
		var light: DirectionalLight3D = DirectionalLight3D.new()
		light.light_cull_mask = HdModels.LAYER
		light.light_color = RIM_COLOURS[index]
		light.light_energy = RIM_ENERGIES[index]
		light.light_specular = RIM_SPECULARS[index]
		light.shadow_enabled = false
		light.rotation_degrees = Vector3(RIM_PITCHES[index], RIM_YAWS[index], 0.0)
		rim.add_child(light)
	return rim


## The faint glow behind the figure ([constant GLOW_COLOUR]): a radial
## gradient, laid under the window's picture.
static func window_glow() -> TextureRect:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, GLOW_COLOUR)
	gradient.set_color(1, Color(GLOW_COLOUR, 0.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5 + 0.5 * GLOW_RADIUS, 0.5)
	texture.width = 256
	texture.height = 128
	var glow: TextureRect = TextureRect.new()
	glow.name = "HdBodyGlow"
	glow.texture = texture
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	return glow


## Sprint 99 part 3: keep the model window's picture at the size the window
## really takes on screen while the edition is on, and at the 1997 size when
## it is not (once a frame from [method _process]: a window resized to the same
## aspect changes the screen's scale, not the control's own size, so no
## `resized` would say so). Without [member hd_models] nothing is done.
func _fit_window() -> void:
	if _view == null or _viewport == null or (hd_models == null and skin == null):
		return
	# Under the XXI skin the window is drawn at its real size whatever body stands in it.
	var hd_on: bool = skin != null or hd_models.active
	var on_screen: Vector2 = Vector2.ZERO
	if hd_on and _view.is_inside_tree():
		var to_window: Transform2D = _view.get_viewport().get_final_transform() \
			* _view.get_global_transform_with_canvas()
		on_screen = to_window.get_scale() * _view.size
	var want: Vector2i = window_pixels(on_screen, hd_on)
	if _viewport.size != want:
		_viewport.size = want
	var msaa: Viewport.MSAA = WINDOW_MSAA if hd_on else Viewport.MSAA_DISABLED
	if _viewport.msaa_3d != msaa:
		_viewport.msaa_3d = msaa


func _build_item_window() -> void:
	_item_view = TextureRect.new()
	_item_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_view.stretch_mode = TextureRect.STRETCH_SCALE
	# Placed at the **turntable's own size**, not stretched to the window: the
	# frames are 80x60 in the plate's own units and the window is 186x127, so a
	# gun that filled the frame was drawing itself two and a half times life
	# size. Where inside the window the original blits it is **UNVERIFIED**;
	# centred is this remake's choice.
	place_on_plate(_item_view, ITEM_WINDOW.position, ITEM_WINDOW.size)
	root().add_child(_item_view)


## Put *texture* in the item window at its own size, centred.
func _fit_item(texture: Texture2D) -> void:
	_item_view.texture = texture
	if texture == null:
		return
	var size: Vector2 = texture.get_size()
	if skin != null:
		# Enlarged to the lit well (a clean filter), never past what the well holds beside its arrows.
		var well: Rect2 = skin.rect_of("item_window")
		well.size.x = maxf(10.0, skin.rect_of("item_arrows").position.x - well.position.x - 2.0)
		var room: Vector2 = well.size - Vector2(8.0, 4.0)
		var grown: float = clampf(minf(room.x / size.x, room.y / size.y), 0.1, 3.2)
		_item_view.material = skin.item_material()
		XxiUpgradeSkin.place(_item_view, Vector2(well.get_center().x - size.x * grown * 0.5,
			well.get_center().y - size.y * grown * 0.5), size * grown)
		return
	place_on_plate(_item_view,
		ITEM_WINDOW.position + (ITEM_WINDOW.size - size) * 0.5, size)


# -- what is on show -----------------------------------------------------------

## Open on one soldier, and take the snapshot *Undo* restores.
##
## `0x0045C054` copies the record and `0x0043BD20` the economy block, both at
## the point the window is built -- so a soldier changed and then left is
## changed, and *Undo* only ever reaches back to the moment this was called.
func select(slot: int) -> void:
	selected = slot
	_renaming = false
	# `0x0045C075` -- the build disables gadget 18, so a fresh visit offers
	# nothing to undo.
	_undo_armed = false
	var unit: UnitState = _unit()
	_saved = unit
	_saved_points = host.state.points(0) if host != null and host.state != null \
		else 0
	_saved_medals = host.state.commendations[0] \
		if host != null and host.state != null else 0
	if unit != null and item_id < 0:
		item_kind = CampaignHost.KIND_WEAPONS
		item_id = unit.weapon
	_rebuild_body()
	refresh()


func _unit() -> UnitState:
	if host == null or host.state == null:
		return null
	return host.state.roster.record(selected)


## Step to the next or previous occupied slot -- gadgets 20 and 21, which
## rebuild the whole window and so take a fresh snapshot.
func step_unit(by: int) -> void:
	if host == null or host.state == null:
		return
	var slots: PackedInt32Array = host.state.roster.occupied_slots()
	if slots.is_empty():
		return
	var at: int = slots.find(selected)
	if at < 0:
		at = 0
	else:
		at = posmod(at + by, slots.size())
	# XXI skin: an arrow that lands where it started (a squad of one) keeps *Undo*.
	if skin != null and slots[at] == selected:
		return
	select(slots[at])


## Step through the catalogue half the item window is showing -- gadgets 6
## and 7.
func step_item(by: int) -> void:
	var rows: Array[Dictionary] = host.catalogue_rows(item_kind, _unit())
	if rows.is_empty():
		return
	var at: int = -1
	for index: int in range(rows.size()):
		if DictRead.as_int(rows[index]["id"]) == item_id:
			at = index
			break
	at = posmod(at + by, rows.size()) if at >= 0 else 0
	show_item(item_kind, DictRead.as_int(rows[at]["id"]))


## What the Item List chose.
func show_item(kind: String, id: int) -> void:
	item_kind = kind
	item_id = id
	_item_frame = 0.0
	refresh()


# -- the buttons ---------------------------------------------------------------

## *Buy Item* -- the purse, then the skill points, then the record.
func buy() -> void:
	# `0x0045A970` enables gadget 18 **before** the switch reaches the
	# purchase, so a refused one arms *Undo* too.
	_undo_armed = true
	var outcome: Dictionary = host.buy(item_kind, selected, item_id)
	var result: String = DictRead.as_string(outcome["result"])
	if result != Upgrade.OK:
		say(strings_own(OWN_REFUSED % result))
	else:
		say("")
		var unit: UnitState = _unit()
		if unit != null and unit.weapon != _figure_weapon:
			_rebuild_body()
	refresh()


## *Undo* -- `0x0045B507`.
func undo() -> void:
	if _saved == null or host == null or host.state == null:
		return
	host.state.restore_unit(0, selected, _saved, _saved_points, _saved_medals)
	say("")
	_rebuild_body()
	refresh()


## *Commend Unit* -- case 3 of `0x0045A770`.
func commend() -> void:
	if host == null or host.state == null:
		return
	if not host.state.commend(0, selected):
		say(strings_own(OWN_REFUSED % "commend"))
	else:
		# `0x0045AEC3`, past the decrement `aDecDecorations` guards. The
		# engine cannot reach the arm with nothing to award -- `0x00458270`
		# greys gadget 5 -- so a refusal arms nothing here either.
		_undo_armed = true
		say("")
	refresh()


## Whether the visit has changed anything -- which is what *Undo* puts back.
##
## **Not** the gate that shows the button. That is [method undo_offered], and
## the two differ: the engine's *Undo* is a gadget flag, not a diff.
func is_dirty() -> bool:
	var unit: UnitState = _unit()
	if unit == null or _saved == null:
		return false
	return unit.weapon != _saved.weapon or unit.tp != _saved.tp \
		or unit.decorations != _saved.decorations \
		or unit.equipment != _saved.equipment or unit.name != _saved.name


## Whether the shared button position shows *Buy Item* -- gadget 0's own gate
## in the item window's refresh, `0x00457B00` (equipment) and `0x00457DA0`
## (weapons).
##
## Both are called from every catalogue arrow, from the *Buy Item* arm, from
## *Undo* and from the window's build, and both gate gadget 0 on the **row
## that is up** rather than on the visit. Three tests, all of them the row's:
##
## * the soldier does not carry it already -- `0x00458037` against the unit
##   record's `+0x3F` weapon id, `0x00457C51` against the equipment flag at
##   `+0x21 + row`;
## * the price fits the purse -- `0x00458061` reads the weapon's `+0x3E` and
##   `0x00457C85` the item's `+0x20`, each against the player's equipment
##   points. It is the **full** price even for a weapon swap, which
##   [method CampaignState.buy_weapon] charges only the difference of
##   (`0x0045A970` refunds the old one first). That asymmetry is the engine's
##   own: the greying is what keeps the cheaper arithmetic out of reach, so
##   the two are consistent only when read together;
## * and the skills are within reach -- `0x0047A600` / `0x0047A6E0`'s
##   shortfall times twelve against the record's `+0x18`.
##
## [method CampaignHost.catalogue_rows] already measures all three per row,
## which is also what colours the Item List, so the button asks it rather than
## repeating the arithmetic.
func buy_offered() -> bool:
	if host == null or item_id < 0:
		return false
	for row: Dictionary in host.catalogue_rows(item_kind, _unit()):
		if DictRead.as_int(row["id"]) != item_id:
			continue
		return DictRead.as_bool(row["affordable"]) \
			and not DictRead.as_bool(row["carried"])
	return false


## Whether that position shows *Undo* instead.
##
## Gadget 18 is a flag of its own and not a diff: *Buy Item* and *Commend
## Unit* enable it (`0x0045A970`, `0x0045AEC3`), the window's build disables
## it (`0x0045C075`), and the refresh above disables it again the moment a
## row the soldier **can** buy comes up (`0x00457D07`, `0x004580E3`). So
## stepping off a purchase onto something still affordable puts *Buy Item*
## back, and *Undo* is what the position shows when there is nothing to buy
## here and something has been bought since the window opened.
##
## *Undo* itself does not clear the flag -- `0x0045B507` writes neither
## gadget, and a second *Undo* restores the same snapshot.
func undo_offered() -> bool:
	return _undo_armed and not buy_offered()


func say(line: String) -> void:
	if _message != null:
		_message.text = line


# -- drawing -------------------------------------------------------------------

func refresh() -> void:
	if host == null or host.state == null or _panel == null:
		return
	if skin != null:
		_refresh_skinned()
		return
	clear_children(_panel)
	var unit: UnitState = _unit()
	var _points: Label = gui_text(label_for(BANK_MISSION, ID_POINTS),
		POINTS_LABEL_AT, ALIGN_RIGHT, INK_LABEL, _panel)
	var _points_value: Label = gui_text(str(host.state.points(0)),
		POINTS_VALUE_AT, ALIGN_LEFT, INK_VALUE, _panel, FNT_VALUE)
	var _medals: Label = gui_text(label_for(BANK_MISSION, ID_COMMENDATIONS),
		MEDALS_LABEL_AT, ALIGN_RIGHT, INK_LABEL, _panel)
	var _medals_value: Label = gui_text(str(host.state.commendations[0]),
		MEDALS_VALUE_AT, ALIGN_LEFT, INK_VALUE, _panel, FNT_VALUE)
	_draw_action_button()
	if unit == null:
		var _nobody: Label = gui_text(strings_own(OWN_NOBODY), NAME_AT,
			ALIGN_CENTRE, INK_LABEL, _panel)
		_fit_item(null)
		return
	_draw_hints()
	_draw_name(unit)
	_draw_portrait(unit)
	_draw_skills(unit)
	_draw_inventory(unit)
	_draw_item(unit)


## `Txtmod_b` 166..173 over the regions they name. Added before everything
## else so a widget drawn afterwards sits on top of its own region.
func _draw_hints() -> void:
	for index: int in range(HINT_IDS.size()):
		var line: String = label_for(BANK_MISSION, HINT_IDS[index])
		var _area: Control = hint_region(HINT_REGIONS[index], line, _panel)


## *Buy Item* and *Undo* share `(405, 384)`; the item window's refresh shows
## one. See [method buy_offered] and [method undo_offered] for whose flag is
## whose.
func _draw_action_button() -> void:
	var offered: bool = buy_offered()
	if offered:
		# The refresh's own write, `0x00457D07` / `0x004580E3`: a row the
		# soldier can buy disables gadget 18.
		_undo_armed = false
	elif _undo_armed:
		var _undo: Button = gui_text_button("undo",
			label_for(BANK_MISSION, ID_UNDO), BUY_AT, GUI_BUTTON_WIDTH,
			_panel)
		return
	# Greyed rather than gone when neither is offered, which is what the
	# engine leaves behind: both gadgets are still drawn, both disabled.
	var buy_button: Button = gui_text_button("buy",
		label_for(BANK_MISSION, ID_BUY), BUY_AT, GUI_BUTTON_WIDTH, _panel)
	buy_button.disabled = not offered


func _draw_name(unit: UnitState) -> void:
	# The field is the gadget, so it is built as one even when it cannot be
	# typed in: a hero's name sits on the same composed panel, greyed only in
	# that clicking it does nothing (`0x00458449`).
	var box: Button = gui_text_button("rename", "", NAME_BOX_AT,
		NAME_FIELD_WIDTH, _panel, Art.BUTTON_BASE_FIELD)
	box.disabled = not Upgrade.may_rename(unit)
	box.tooltip_text = label_for(BANK_MISSION, ID_HINT_UNIT)
	if _renaming and Upgrade.may_rename(unit):
		_draw_name_field(unit, box)
		return
	# **Centred in the field, not hung off `GUI_SetText`'s y.** That column is
	# the printer's *baseline* -- `aPrintGadget` hands `0x00439610` the
	# gadget's y plus 20 for a 31-tall face, which is a baseline and not a top
	# -- and `gui_text` addresses a box's top edge, so 117 dropped the name
	# onto the field's bottom rail. The field is 32 units tall and the name
	# belongs in the middle of it either way.
	var name_line: Label = make_label(unit.name, 0, FNT_VALUE)
	name_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_line.add_theme_color_override("font_color", INK_ROSTER)
	name_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place_on_plate(name_line, NAME_BOX_AT, _face_size(box))
	_panel.add_child(name_line)


## The name box with the caret in it. `text_submitted` is what the original's
## `GUI_GetTextButton` returns on `Enter`; leaving the field keeps whatever is
## typed, because the box is the only place the name lives while it is open.
func _draw_name_field(unit: UnitState, box: Button) -> void:
	var field: LineEdit = LineEdit.new()
	field.text = unit.name
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.max_length = NAME_LIMIT
	field.flat = true
	var chosen: FontFile = face(FNT_VALUE)
	if chosen != null:
		field.add_theme_font_override("font", chosen)
	field.add_theme_color_override("font_color", INK_ROSTER)
	field.text_submitted.connect(commit_rename)
	# **A lambda, not `bind`.** `Callable.bind` freezes its argument where the
	# connection is made -- one line under `field.text = unit.name` -- so a
	# bound `field.text` hands `commit_rename` the *old* name and everything
	# typed is dropped the moment the focus leaves. Read the box when it
	# fires.
	field.focus_exited.connect(func() -> void:
		if is_instance_valid(field):
			commit_rename(field.text))
	var span: Vector2 = _face_size(box)
	place_on_plate(field, NAME_BOX_AT + NAME_FIELD_INSET,
		span - NAME_FIELD_INSET * 2.0)
	_panel.add_child(field)
	_focus_field.call_deferred(field)


## Put the caret in the box on the next frame.
##
## **Deferred and guarded.** The caret can only be taken once the field is in
## the tree, and by the next frame it may not be: the suites build this screen
## with no tree at all and free it in the same frame, where `grab_focus` is an
## engine error -- and `run_tests.sh` fails a run on an error line whatever the
## checks say.
static func _focus_field(field: LineEdit) -> void:
	if not is_instance_valid(field) or not field.is_inside_tree():
		return
	field.grab_focus()
	field.select_all()


## How big a composed face came out, back in the plate's own units.
static func _face_size(box: Control) -> Vector2:
	return Vector2(box.anchor_right - box.anchor_left,
		box.anchor_bottom - box.anchor_top) * PLATE_SIZE


## Open the box. Called for the `rename` action the box emits.
func begin_rename() -> void:
	var unit: UnitState = _unit()
	if unit == null or not Upgrade.may_rename(unit):
		say(strings_own(OWN_REFUSED % "rename"))
		return
	_renaming = true
	refresh()


## Close the box and keep what was typed. A name the rules refuse -- a hero's,
## or an empty one -- leaves the record alone and the box shut.
func commit_rename(typed: String) -> void:
	if not _renaming:
		return
	_renaming = false
	if host != null and host.state != null:
		var _done: bool = host.state.rename_unit(selected, typed)
	refresh()


## Whether the name box is open for typing. For the suites and the agent.
func is_renaming() -> bool:
	return _renaming


func _draw_portrait(unit: UnitState) -> void:
	var _hp: Label = gui_text("%d/%d" % [unit.hp, _hit_point_ceiling(unit)],
		PORTRAIT_HP_AT, ALIGN_CENTRE, INK_VALUE, _panel)
	var _rank: Label = gui_text(str(unit.ep / Roster.EP_PER_RANK),
		PORTRAIT_RANK_AT, ALIGN_LEFT, INK_ROSTER, _panel)


## `0x00475240` -- the type's `hp_max` plus `EP / 12`, never above 15, which
## is what the recompute restores to. It read the type's column alone, so a
## rank-10 soldier showed `15/5`.
func _hit_point_ceiling(unit: UnitState) -> int:
	var row: Dictionary = host.row_for("units", unit.type_id)
	var base: int = DictRead.as_int(row.get("hp_max", 0))
	if base <= 0:
		return unit.hp
	if unit.player == UnitState.PLAYER_ALIEN:
		return base
	return mini(Interact.MAX_HIT_POINTS_CAP,
		base + unit.ep / Interact.EXPERIENCE_PER_HIT_POINT)


## The six boxes: an icon, the value, and the hint `Txtmod_b` 160..165 names,
## which is on the box rather than beside it -- a caption drawn next to a
## 82-unit column ran across half the plate.
func _draw_skills(unit: UnitState) -> void:
	for index: int in range(SKILL_BOX_EDGES.size() - 1):
		var top: float = SKILL_BOX_EDGES[index]
		var height: float = SKILL_BOX_EDGES[index + 1] - top
		var icon: TextureRect = gui_sprite(SKILL_ICONS, index,
			Vector2(SKILL_COLUMN_X, top + 2.0),
			Vector2(SKILL_COLUMN_WIDTH, height - 16.0), _panel)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var value: int = _skill_shown(unit, index)
		var _number: Label = gui_text(str(value),
			Vector2(SKILL_COLUMN_X + SKILL_COLUMN_WIDTH * 0.5,
				top + height - 14.0), ALIGN_CENTRE, INK_ROSTER, _panel)
		var _hint: Control = hint_region(
			Rect2(SKILL_COLUMN_X, top, SKILL_COLUMN_WIDTH, height),
			label_for(BANK_MISSION, ID_HINT_FITNESS + index), _panel)


## Box 0 is *Battle Fitness*, `+0x19`; the five below it are the skills of
## `+0x1B`, `+0x1C`, `+0x1D`, `+0x1E`, `+0x1F` -- the proficiencies, in the
## order the hints name them and **not** in the record's, whose first byte is
## CON.
func _skill_shown(unit: UnitState, box: int) -> int:
	if box == 0:
		return unit.fp
	var order: Array[int] = [UnitState.SKILL_LW, UnitState.SKILL_HW,
		UnitState.SKILL_TS, UnitState.SKILL_MS, UnitState.SKILL_LS]
	var skill: int = order[box - 1]
	return unit.skills[skill] if skill < unit.skills.size() else 0


func _draw_inventory(unit: UnitState) -> void:
	var weapon: Dictionary = host.row_for(CampaignHost.KIND_WEAPONS,
		unit.weapon)
	if not weapon.is_empty():
		var _name: Label = gui_text(DictRead.as_string(weapon["name"]),
			WEAPON_NAME_AT, ALIGN_LEFT, INK_VALUE, _panel)
		var _icon: TextureRect = gui_sprite(WEAPON_ICONS,
			DictRead.as_int(weapon["icon"]), WEAPON_ICON_AT,
			WEAPON_ICON_SIZE, _panel)
		var _ammo: Label = gui_text("%d/%d" % [unit.ammo,
			DictRead.as_int(weapon["mun"])], AMMO_AT, ALIGN_LEFT, INK_LABEL,
			_panel)
	var at: int = 0
	for held: int in unit.equipment:
		var item: Dictionary = host.row_for(CampaignHost.KIND_EQUIPMENT, held)
		if item.is_empty():
			continue
		var _picture: TextureRect = gui_sprite(EQUIPMENT_ICONS,
			DictRead.as_int(item["icon"]),
			CARRIED_AT + Vector2(float(at) * CARRIED_STEP, 0.0), CARRIED_SIZE,
			_panel)
		at += 1
	var left: int = Upgrade.skill_points(unit)
	var _caption: Label = gui_text(label_for(BANK_MISSION, ID_SKILL_LEFT),
		SKILL_LEFT_AT, ALIGN_RIGHT, INK_LABEL, _panel)
	var _value: Label = gui_text(str(left),
		SKILL_LEFT_AT + Vector2(VALUE_GAP, 0.0), ALIGN_LEFT, INK_VALUE,
		_panel, FNT_VALUE)
	_draw_skill_bar(left)


## The segmented bar beside the inventory: ten cells, one per attainable skill
## point (`0x00458416` stops *Commend Unit* at 120, which is ten).
func _draw_skill_bar(points: int) -> void:
	var step: float = SKILL_BAR.size.y / float(SKILL_BAR_SEGMENTS)
	for index: int in range(SKILL_BAR_SEGMENTS):
		var cell: ColorRect = ColorRect.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.color = INK_ROSTER if index < points else INK_DISABLED
		place_on_plate(cell,
			Vector2(SKILL_BAR.position.x,
				SKILL_BAR.position.y + SKILL_BAR.size.y - step * float(index + 1)),
			Vector2(SKILL_BAR.size.x, step - 1.0))
		_panel.add_child(cell)


func _draw_item(unit: UnitState) -> void:
	var row: Dictionary = host.row_for(item_kind, item_id)
	if row.is_empty():
		_fit_item(null)
		return
	if hints:
		_draw_description(row)
		return
	var _name: Label = gui_text(DictRead.as_string(row["name"]), ITEM_NAME_AT,
		ALIGN_CENTRE, INK_VALUE, _panel, FNT_VALUE)
	var skills: int = host.skill_cost(item_kind, row, unit)
	_pair(ID_ITEM_COST, str(DictRead.as_int(row["cost"])), ITEM_COST_AT,
		ITEM_COST_VALUE_X)
	_pair(ID_SKILL_COST, str(skills), ITEM_SKILL_AT)
	if item_kind == CampaignHost.KIND_WEAPONS:
		_pair(ID_RANGE, "%d-%d" % [DictRead.as_int(row["range_min"]),
			DictRead.as_int(row["range_max"])], ITEM_RANGE_AT,
			ITEM_RANGE_VALUE_X)
		_pair(ID_ACCURACY, "%d%%" % DictRead.as_int(row["hit"]),
			ITEM_ACCURACY_AT, ITEM_ACCURACY_VALUE_X)
		_pair(ID_DAMAGE, str(DictRead.as_int(row["damage"])), ITEM_DAMAGE_AT,
			ITEM_DAMAGE_VALUE_X)
		_pair(ID_ACTION_POINTS, str(DictRead.as_int(row["ap"])),
			ITEM_ACTION_AT, ITEM_ACTION_VALUE_X)
	_item_frame = 0.0


## One right-aligned caption with its value beside it, which is how every
## readout on this plate is written.
func _pair(id: int, value: String, at: Vector2, value_x: float = -1.0) -> void:
	var _caption: Label = gui_text(label_for(BANK_MISSION, id), at,
		ALIGN_RIGHT, INK_LABEL, _panel)
	var x: float = value_x if value_x >= 0.0 else at.x + VALUE_GAP
	var _value: Label = gui_text(value, Vector2(x, at.y),
		ALIGN_LEFT, INK_VALUE, _panel, FNT_VALUE)


## The *i* down: the item's own description, where its picture was.
##
## `0x0045B4BC` toggles `0x00510A54`; at 1 the item window stops loading its
## shape library (`0x00458BFE`) and `0x00432B70` (equipment) or `0x00432BD0`
## (a weapon) opens an info page instead. Both read a **letter out of the
## record** -- `+0x29` of the 42-byte equipment record, `+0x40` of the 65-byte
## weapon one, which `Info.lcl` writes as `SetEquipInfo`'s and
## `SetWeaponInfo2`'s last string and the cache carries as `key` -- refuse when
## it is `#`, and ask `DATA/TXT/<language>/Info/Data.txt` for the block that
## letter names plus a digit for the family: `0` a unit, `1` equipment, `2` a
## weapon. So `Scan Module`'s `A` is block `A1`.
func _draw_description(row: Dictionary) -> void:
	var name_text: String = DictRead.as_string(row.get("name", ""))
	# The name goes red in the info mode, which is what the shipped screen
	# shows -- the alert step of the same ramp the block's own spans use.
	if skin == null:
		var _title: Label = gui_text(name_text, ITEM_NAME_AT, ALIGN_CENTRE,
			INK_ITEM, _panel, FNT_VALUE)
	var spans: Array = _description_spans(row)
	if spans.is_empty():
		return
	# **The same renderer the briefing uses.** `Data.txt` is docs/24's markup
	# like any other block, so the face pairing, the ramps and the shade all
	# belong in one place rather than being set up a second time here.
	if _description_faces.is_empty() and font != null:
		_description_faces = BriefingText.game_faces(paths)
	var page: BriefingText = BriefingText.create(paths, font != null,
		XxiUpgradeSkin.DESCRIPTION_PX if skin != null else readable_size(FNT_LABEL), _description_faces)
	page.scroll_active = false
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if skin != null:
		XxiUpgradeSkin.place_rect(page, skin.rect_of("hero_window").grow(-5.0).grow_individual(0.0, 0.0, -30.0, 0.0))
	else:
		place_on_plate(page, DESCRIPTION_BOX.position, DESCRIPTION_BOX.size)
	_panel.add_child(page)
	page.show_block(spans)


## The block `Data.txt` holds for this row, or nothing.
func _description_spans(row: Dictionary) -> Array:
	if descriptions == null or row.is_empty():
		return []
	var letter: String = DictRead.as_string(row.get("key", ""))
	if letter == "" or letter == descriptions.no_page():
		return []
	var digit: String = descriptions.family_digit(
		"weapons" if item_kind == CampaignHost.KIND_WEAPONS else "equipment")
	if digit == "":
		return []
	return descriptions.spans(letter + digit)


# -- the two things that turn --------------------------------------------------

func _process(delta: float) -> void:
	_spin_item(delta)
	_spin_model(delta)
	_fit_window()


func _spin_item(delta: float) -> void:
	if _item_view == null or art == null:
		return
	# `0x00458bfe` loads the item's shape library only while the info mode is
	# 0, so the help mode has no picture in this window at all.
	var library_name: String = "" if hints else _turntable_name()
	if library_name == "":
		_fit_item(null)
		return
	var frames: int = art.sprite_count(library_name)
	if frames <= 0:
		_fit_item(null)
		return
	_item_frame = fmod(_item_frame + delta * ITEM_SPIN_FPS, float(frames))
	_fit_item(art.sprite(library_name, int(_item_frame)))


## `item_w{icon}` or `item_e{icon}` -- the **icon** column and not the id, so
## the four weapons that share a picture share a turntable.
func _turntable_name() -> String:
	if host == null or item_id < 0:
		return ""
	var row: Dictionary = host.row_for(item_kind, item_id)
	if row.is_empty():
		return ""
	var icon: int = DictRead.as_int(row["icon"])
	return (WEAPON_TURNTABLE if item_kind == CampaignHost.KIND_WEAPONS
		else EQUIPMENT_TURNTABLE) % icon


func _spin_model(delta: float) -> void:
	if _pivot == null:
		return
	_spin = fmod(_spin + delta * MODEL_SPIN_DEGREES, 360.0)
	_pivot.rotation_degrees = Vector3(0.0, _spin, 0.0)


## Sprint 99: the preset changed whether [member hd_models] replaces bodies
## ([SliceMain] calls this): the fill follows and the figure is built again.
func hd_changed() -> void:
	if _fill != null and hd_models != null:
		_fill.visible = hd_models.active
	if _rim != null and hd_models != null:
		_rim.visible = hd_models.active
	if _glow != null and hd_models != null:
		_glow.visible = hd_models.active and skin == null
	_fit_window()
	_rebuild_body()


## Put the selected soldier's body in the window.
##
## Null is an ordinary answer: a cache converted without the Charisma tables
## carries no bodies, and the window is then empty rather than the screen
## failing to open.
func _rebuild_body() -> void:
	if _pivot == null:
		return
	if _figure != null:
		_pivot.remove_child(_figure)
		_figure.queue_free()
		_figure = null
	var unit: UnitState = _unit()
	_figure_weapon = unit.weapon if unit != null else -1
	if unit == null or library == null or not library.is_ready():
		return
	var model_name: String = library.name_for(CharismaLibrary.SELECTOR_MODEL,
		unit.type_id, unit.weapon, unit.player)
	var model: CharismaModel = library.model(model_name)
	if model == null:
		return
	# Sprint 99: dressed as the mission dresses the same soldier (his view picks
	# the record), full meshes always -- no mission camera chooses here.
	_figure = CharismaBody.create(model, library, hd_models, unit.view(), false)
	if _figure == null:
		return
	_pivot.add_child(_figure)
	# The idle clip's first frame. The engine starts a real animation on the
	# copied record (`0x00458170` calls `0x00406500` on it); this stands the
	# body in the pose that animation opens with, which is the one thing about
	# it that is not a guess.
	var clip: CharismaClip = library.clips_for(unit.type_id, unit.weapon,
		unit.player)[0]
	if clip != null:
		_figure.pose(clip, 0.0)


# -- the XXI skin ----------------------------------------------------------------

## Under the skin the 1997 plate is not drawn; the skin is the backdrop and says where each control goes ([method
## XxiUpgradeSkin.arrange]). Every control the 1997 screen has is built, with its own text, action and sound.
func _build_skinned() -> void:
	skin.attach(root())
	_title_label = place_title(label_for(BANK_MISSION, ID_TITLE))
	skin.adopt_title(_title_label)
	skin.set_captions(label_for(BANK_MISSION, ID_POINTS), label_for(BANK_MISSION, ID_COMMENDATIONS))
	_build_model_window()
	_build_item_window()
	_panel = gui_layer()
	_message = Label.new()
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skin.dress(_message, 14, XxiUpgradeSkin.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	root().add_child(_message)
	_unit_arrows = [gui_icon("prev_unit", ICON_PREV, Vector2.ZERO), gui_icon("next_unit", ICON_NEXT, Vector2.ZERO)]
	_item_arrows = [gui_icon("prev_item", ICON_PREV, Vector2.ZERO), gui_icon("next_item", ICON_NEXT, Vector2.ZERO)]
	_info_button = gui_icon("info", ICON_INFO, Vector2.ZERO)
	# The keys in the 1997 order (the shared Buy Item / Undo key goes in at the fifth place on each refresh), in the bottom bar.
	for entry: Array in [["select_unit", ID_SELECT_UNIT], ["commend", ID_COMMEND], ["select_weapon", ID_SELECT_WEAPON],
			["select_equipment", ID_SELECT_EQUIPMENT], ["map", ID_EXIT]]:
		var key: Button = make_button(DictRead.as_string(entry[0]), label_for(BANK_MISSION, DictRead.as_int(entry[1])))
		key.clip_text = true
		_buttons_row().add_child(key)
	# The keys' faces are drawn by the skin's overlay; the buttons (their text, their clicks) stand above it.
	root().move_child(_buttons_row(), root().get_child_count() - 1)
	_place_skinned()
	refresh()
	skin.laid_out.connect(_on_skin_laid_out)


## The skin's keys are drawn by the skin; the shipped faces are not put on them.
func _dress_when_sized(button: Button) -> void:
	if skin == null:
		super(button)


func _lay_out_buttons() -> void:
	if skin == null:
		super()
		return
	var row: Array[Button] = []
	for child: Node in _buttons_row().get_children():
		var button: Button = child as Button
		if button != null:
			row.append(button)
	skin.lay_out_keys(row, _buy_button)


## The canvas changed: every placed control follows the new plan.
func _on_skin_laid_out() -> void:
	_place_skinned()
	refresh()


## Where the controls that outlive a refresh stand: the figure's window, the title, the message line and the arrows.
func _place_skinned() -> void:
	if skin == null or skin.plan().is_empty():
		return
	var window: Rect2 = skin.rect_of("window")
	if _view != null:
		XxiUpgradeSkin.place_rect(_view, window)
	if _title_label != null:
		XxiUpgradeSkin.place_rect(_title_label, skin.rect_of("title"))
	if _message != null:
		XxiUpgradeSkin.place_rect(_message, skin.rect_of("message"))
	_stack_arrows(_unit_arrows, skin.rect_of("unit_arrows"), [ICON_PREV, ICON_NEXT])
	_stack_arrows(_item_arrows, skin.rect_of("item_arrows_info" if hints else "item_arrows"), [ICON_PREV, ICON_NEXT])
	if _info_button != null:
		var size: Vector2 = _icon_size(ICON_INFO)
		var info: Rect2 = skin.rect_of("info_info" if hints else "info")
		XxiUpgradeSkin.place(_info_button, info.end - size, size)


## An up arrow over a down arrow in *area*, each the 1997 element at [constant XxiUpgradeSkin.ARROW_SCALE].
func _stack_arrows(arrows: Array[Button], area: Rect2, icons: Array[int]) -> void:
	var y: float = area.position.y
	for index: int in range(mini(arrows.size(), icons.size())):
		var size: Vector2 = _icon_size(icons[index])
		XxiUpgradeSkin.place(arrows[index], Vector2(area.end.x - size.x, y), size)
		y += size.y + 3.0


func _icon_size(index: int) -> Vector2:
	var picture: Texture2D = art.sprite(Art.BUTTON_LIBRARY, index) if art != null else null
	var natural: Vector2 = picture.get_size() if picture != null else Vector2(16.0, 16.0)
	return natural * XxiUpgradeSkin.ARROW_SCALE


## One dressed label of the skin at *area*.
func _s_label(text: String, area: Rect2, px: int, ink: Color, h_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
		v_align: VerticalAlignment = VERTICAL_ALIGNMENT_CENTER, plain: bool = false) -> Label:
	var line: Label = Label.new()
	line.text = text
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skin.dress(line, px, ink, h_align, v_align, plain)
	XxiUpgradeSkin.place_rect(line, area)
	_panel.add_child(line)
	return line


## A hover hint (`Txtmod_b` 160..173) over *area*.
func _s_hint(area: Rect2, id: int) -> void:
	var hint: Control = hint_region(area, label_for(BANK_MISSION, id), _panel)
	XxiUpgradeSkin.place_rect(hint, area)


## One 1997 sprite in *area*, kept in proportion.
func _s_sprite(library: String, index: int, area: Rect2) -> TextureRect:
	var picture: TextureRect = gui_sprite(library, index, Vector2.ZERO, Vector2.ONE, _panel)
	XxiUpgradeSkin.place_rect(picture, area)
	return picture


## One readout field: the 1997 caption in plain type over its value in the display face; every field the same size, a weapon's and an
## item's alike.
func _s_pair(id: int, value: String, field: Rect2) -> void:
	var caption: String = label_for(BANK_MISSION, id)
	var _caption: Label = _s_label(caption, Rect2(field.position.x + 7.0, field.position.y + 3.0, field.size.x - 12.0, 16.0),
		_caption_px(field.size.x - 12.0), skin.colour("soft"),
		HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_CENTER, true)
	var _value: Label = _s_label(value, Rect2(field.position.x + 7.0, field.position.y + 17.0, field.size.x - 12.0,
		field.size.y - 20.0), skin.fit_px(value, field.size.x - 12.0, XxiUpgradeSkin.FIELD_VALUE_PX, 12), XxiUpgradeSkin.SIGN_WHITE)


## One size for all the readout captions: the longest of the six fits the field.
func _caption_px(width: float) -> int:
	var px: int = XxiUpgradeSkin.FIELD_CAPTION_PX
	for id: int in [ID_ITEM_COST, ID_SKILL_COST, ID_RANGE, ID_ACCURACY, ID_DAMAGE, ID_ACTION_POINTS]:
		px = mini(px, skin.fit_px(label_for(BANK_MISSION, id), width, XxiUpgradeSkin.FIELD_CAPTION_PX, 9, true))
	return px


## The whole screen again, on the skin's plan: the same controls as [method refresh] builds, the same strings.
func _refresh_skinned() -> void:
	clear_children(_panel)
	var unit: UnitState = _unit()
	var cells: Array[Rect2] = skin.rects_of("cells")
	var tone: Color = skin.colour("label")
	var white: Color = XxiUpgradeSkin.SIGN_WHITE
	var _points: Label = _s_label(label_for(BANK_MISSION, ID_POINTS), skin.rect_of("points_caption"),
		XxiUpgradeSkin.CAPTION_PX, tone, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER, true)
	var points_text: String = str(host.state.points(0))
	var points_area: Rect2 = skin.rect_of("points_value")
	var _points_value: Label = _s_label(points_text, points_area,
		skin.fit_px(points_text, points_area.size.x, XxiUpgradeSkin.FIGURE_PX, 11), Color(0.75, 1.0, 0.84), HORIZONTAL_ALIGNMENT_LEFT)
	var _medals: Label = _s_label(label_for(BANK_MISSION, ID_COMMENDATIONS), skin.rect_of("medals_caption"),
		XxiUpgradeSkin.CAPTION_PX, tone, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_CENTER, true)
	var medals_text: String = str(host.state.commendations[0])
	var medals_area: Rect2 = skin.rect_of("medals_value")
	var _medals_value: Label = _s_label(medals_text, medals_area,
		skin.fit_px(medals_text, medals_area.size.x, XxiUpgradeSkin.MEDALS_PX, 11), Color(0.75, 1.0, 0.84), HORIZONTAL_ALIGNMENT_LEFT)
	_skin_action_button()
	var view: Dictionary = {"has_unit": unit != null, "fields": 0, "left": 0, "rows": [], "roster": []}
	view["roster"] = _roster_view()
	if unit == null:
		var _nobody: Label = _s_label(strings_own(OWN_NOBODY), skin.rect_of("name"), 14, tone,
			HORIZONTAL_ALIGNMENT_CENTER)
		_fit_item(null)
		skin.set_view(view)
		return
	_s_hint(skin.rect_of("roster"), ID_HINT_SQUAD)
	_s_hint(skin.rect_of("figure"), ID_HINT_PROFILE)
	_s_hint(skin.rect_of("well"), ID_HINT_ITEM)
	var readouts: Rect2 = Rect2()
	for field: Rect2 in skin.rects_of("fields"):
		readouts = field if readouts.size == Vector2.ZERO else readouts.merge(field)
	_s_hint(readouts, ID_HINT_WEAPON)
	_s_hint(skin.rect_of("weapon"), ID_HINT_INVENTORY)
	_s_hint(skin.rect_of("weapon_ammo"), ID_HINT_ACTION_POINTS)
	_s_hint(skin.rect_of("left_cell"), ID_HINT_SKILL_POINTS)
	_skin_name(unit)
	var rank: Rect2 = skin.rect_of("rank")
	var _rank_value: Label = _s_label(str(unit.ep / Roster.EP_PER_RANK), rank, 20, white, HORIZONTAL_ALIGNMENT_CENTER)
	var hp: Rect2 = skin.rect_of("hp")
	var _hp_value: Label = _s_label("%d/%d" % [unit.hp, _hit_point_ceiling(unit)],
		Rect2(hp.position.x + 20.0, hp.position.y, hp.size.x - 22.0, hp.size.y - 6.0), 19, white, HORIZONTAL_ALIGNMENT_CENTER)
	view["hp"] = unit.hp
	view["hp_max"] = _hit_point_ceiling(unit)
	var icons: Array[Rect2] = skin.rects_of("icons")
	var numbers: Array[Rect2] = skin.rects_of("numbers")
	for index: int in range(cells.size()):
		var cell: Rect2 = cells[index]
		var _icon: TextureRect = _s_sprite(SKILL_ICONS, index, icons[index])
		var _number: Label = _s_label(str(_skill_shown(unit, index)), numbers[index], XxiUpgradeSkin.SKILL_PX, white,
			HORIZONTAL_ALIGNMENT_CENTER)
		_s_hint(cell, ID_HINT_FITNESS + index)
	_skin_inventory(unit, view)
	_skin_item(unit, view)
	skin.set_view(view)
	_s_rows(unit)
	_place_skinned()


## *Buy Item* or *Undo* (they share one place), as the fifth key of the bottom bar; greyed when neither is offered.
func _skin_action_button() -> void:
	var offered: bool = buy_offered()
	var action: String = "buy"
	var text: String = label_for(BANK_MISSION, ID_BUY)
	if offered:
		_undo_armed = false
	elif _undo_armed:
		action = "undo"
		text = label_for(BANK_MISSION, ID_UNDO)
	# Rename commits on focus loss, between mouse down and release. Keep
	# the pressed key attached unless its bound action actually changes.
	if _buy_button != null and _buy_action == action:
		_buy_button.text = text
		_buy_button.disabled = action == "buy" and not offered
		_lay_out_buttons()
		return
	_buy_action = action
	if _buy_button != null:
		_buttons_row().remove_child(_buy_button)
		_buy_button.queue_free()
	_buy_button = make_button(action, text)
	_buy_button.clip_text = true
	_buy_button.disabled = action == "buy" and not offered
	_buttons_row().add_child(_buy_button)
	_buttons_row().move_child(_buy_button, mini(4, _buttons_row().get_child_count() - 1))
	_lay_out_buttons()


## The name field: the gadget is a button over the large header (clicking it renames the soldier, greyed for the hero), with the name
## drawn in it.
func _skin_name(unit: UnitState) -> void:
	var area: Rect2 = skin.rect_of("name")
	var box: Button = Button.new()
	box.flat = true
	var none: StyleBoxEmpty = StyleBoxEmpty.new()
	for slot: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		box.add_theme_stylebox_override(slot, none)
	box.pressed.connect(_on_pressed.bind("rename"))
	arm_sounds(box)
	box.disabled = not Upgrade.may_rename(unit)
	box.tooltip_text = label_for(BANK_MISSION, ID_HINT_UNIT)
	XxiUpgradeSkin.place_rect(box, area)
	_panel.add_child(box)
	if _renaming and Upgrade.may_rename(unit):
		var field: LineEdit = LineEdit.new()
		field.text = unit.name
		field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.max_length = NAME_LIMIT
		field.flat = true
		field.add_theme_font_override("font", skin.face())
		field.add_theme_font_size_override("font_size", XxiUpgradeSkin.NAME_PX)
		field.add_theme_color_override("font_color", XxiUpgradeSkin.SIGN_WHITE)
		field.text_submitted.connect(commit_rename)
		field.focus_exited.connect(func() -> void:
			if is_instance_valid(field):
				commit_rename(field.text))
		XxiUpgradeSkin.place_rect(field, area.grow(-3.0))
		_panel.add_child(field)
		_focus_field.call_deferred(field)
		return
	var px: int = skin.fit_px(unit.name, area.size.x - 14.0, XxiUpgradeSkin.NAME_PX, XxiUpgradeSkin.NAME_FLOOR_PX)
	var _name_line: Label = _s_label(unit.name, area, px, XxiUpgradeSkin.SIGN_WHITE, HORIZONTAL_ALIGNMENT_CENTER)


## Keep the normal spacing until the last icon would cross into the catalogue.
static func carried_slot(strip: Rect2, index: int, count: int) -> Rect2:
	var step: float = minf(34.0, (strip.size.x + 4.0) / float(maxi(count, 1)))
	var width: float = step - 4.0
	return Rect2(strip.position.x + float(index) * step, strip.position.y, width, minf(strip.size.y, 22.0))


## The weapon strip and the skill points left.
func _skin_inventory(unit: UnitState, view: Dictionary) -> void:
	var weapon: Dictionary = host.row_for(CampaignHost.KIND_WEAPONS, unit.weapon)
	var white: Color = XxiUpgradeSkin.SIGN_WHITE
	if not weapon.is_empty():
		var name_area: Rect2 = skin.rect_of("weapon_name")
		var weapon_name: String = DictRead.as_string(weapon["name"])
		var _name: Label = _s_label(weapon_name, name_area, skin.fit_px(weapon_name, name_area.size.x, 15, 11), white)
		var icon: TextureRect = _s_sprite(WEAPON_ICONS, DictRead.as_int(weapon["icon"]), skin.rect_of("weapon_icon"))
		icon.modulate = Color(1.45, 1.45, 1.45, 1.0)
		var _ammo: Label = _s_label("%d/%d" % [unit.ammo, DictRead.as_int(weapon["mun"])], skin.rect_of("weapon_ammo"),
			21, XxiUpgradeSkin.SIGN_WHITE)
	var carried: Rect2 = skin.rect_of("carried")
	var icons: Array[int] = []
	for held: int in unit.equipment:
		var item: Dictionary = host.row_for(CampaignHost.KIND_EQUIPMENT, held)
		if item.is_empty():
			continue
		icons.append(DictRead.as_int(item["icon"]))
	for at: int in range(icons.size()):
		var picture: TextureRect = _s_sprite(EQUIPMENT_ICONS, icons[at], carried_slot(carried, at, icons.size()))
		picture.modulate = Color(1.35, 1.35, 1.35, 1.0)
	var left: int = Upgrade.skill_points(unit)
	var cell: Rect2 = skin.rect_of("left_cell")
	var caption: String = label_for(BANK_MISSION, ID_SKILL_LEFT)
	var room: float = cell.size.x - 58.0
	var _caption_label: Label = _s_label(caption, Rect2(cell.position.x + 8.0, cell.position.y + 3.0, room, 22.0),
		skin.fit_px(caption, room, XxiUpgradeSkin.CAPTION_PX, 8, true), skin.colour("soft"), HORIZONTAL_ALIGNMENT_LEFT,
		VERTICAL_ALIGNMENT_CENTER, true)
	var _value: Label = _s_label(str(left), Rect2(cell.end.x - 46.0, cell.position.y + 3.0, 38.0, 22.0),
		XxiUpgradeSkin.SKILL_PX, white, HORIZONTAL_ALIGNMENT_RIGHT)
	view["left"] = left


## A click on a row of the list puts that item on show, as its arrows and the Item List do; buying stays with *Buy Item*.
func _s_rows(unit: UnitState) -> void:
	var rows: Array[Dictionary] = host.catalogue_rows(item_kind, unit)
	var boxes: Dictionary = skin.list_boxes()
	var none: StyleBoxEmpty = StyleBoxEmpty.new()
	for index: int in boxes:
		var box: Button = Button.new()
		box.flat = true
		box.focus_mode = Control.FOCUS_NONE
		for slot: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			box.add_theme_stylebox_override(slot, none)
		box.pressed.connect(show_item.bind(item_kind, DictRead.as_int(rows[index]["id"])))
		var area: Rect2 = boxes[index]
		XxiUpgradeSkin.place_rect(box, area)
		_panel.add_child(box)


## The item panel: its name, readouts, the catalogue list of the kind on show.
func _skin_item(unit: UnitState, view: Dictionary) -> void:
	var row: Dictionary = host.row_for(item_kind, item_id)
	var fields: Array[Rect2] = skin.rects_of("fields")
	var head: Rect2 = skin.rect_of("list_head")
	var kind_id: int = ID_SELECT_WEAPON if item_kind == CampaignHost.KIND_WEAPONS else ID_SELECT_EQUIPMENT
	var _head_label: Label = _s_label(label_for(BANK_MISSION, kind_id), head, 15, skin.colour("soft"))
	var rows: Array[Dictionary] = []
	for entry: Dictionary in host.catalogue_rows(item_kind, unit):
		rows.append({"name": DictRead.as_string(entry["name"]), "cost": DictRead.as_int(entry["cost"]),
			"carried": DictRead.as_bool(entry["carried"]), "affordable": DictRead.as_bool(entry["affordable"]),
			"selected": DictRead.as_int(entry["id"]) == item_id})
	view["rows"] = rows
	if row.is_empty():
		_fit_item(null)
		return
	var title: Rect2 = skin.rect_of("item_name")
	var item_name: String = DictRead.as_string(row["name"])
	var ink: Color = XxiUpgradeSkin.AMBER if hints else XxiUpgradeSkin.SIGN_WHITE
	view["info"] = hints
	var _name: Label = _s_label(item_name, title, skin.fit_px(item_name, title.size.x - 14.0, XxiUpgradeSkin.ITEM_NAME_PX, 12), ink,
		HORIZONTAL_ALIGNMENT_CENTER)
	if hints:
		_draw_description(row)
		return
	var skills: int = host.skill_cost(item_kind, row, unit)
	if item_kind == CampaignHost.KIND_WEAPONS:
		_s_pair(ID_ITEM_COST, str(DictRead.as_int(row["cost"])), fields[0])
		_s_pair(ID_SKILL_COST, str(skills), fields[1])
		_s_pair(ID_RANGE, "%d-%d" % [DictRead.as_int(row["range_min"]), DictRead.as_int(row["range_max"])], fields[2])
		_s_pair(ID_ACCURACY, "%d%%" % DictRead.as_int(row["hit"]), fields[3])
		_s_pair(ID_DAMAGE, str(DictRead.as_int(row["damage"])), fields[4])
		_s_pair(ID_ACTION_POINTS, str(DictRead.as_int(row["ap"])), fields[5])
		view["fields"] = 6
	else:
		# An item with two readouts: the first two fields of the weapon's six, the same size.
		view["fields"] = 2
		_s_pair(ID_ITEM_COST, str(DictRead.as_int(row["cost"])), fields[0])
		_s_pair(ID_SKILL_COST, str(skills), fields[1])
	_item_frame = 0.0


## The squad for the roster column: each occupied slot's name, rank and weapon sign, the one on show marked. Display only.
func _roster_view() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for slot: int in host.state.roster.occupied_slots():
		var record: UnitState = host.state.roster.record(slot)
		if record == null:
			continue
		var weapon: Dictionary = host.row_for(CampaignHost.KIND_WEAPONS, record.weapon)
		var icon: Texture2D = null
		if not weapon.is_empty() and art != null:
			icon = art.sprite(WEAPON_ICONS, DictRead.as_int(weapon["icon"]))
		out.append({"name": record.name, "rank": record.ep / Roster.EP_PER_RANK, "icon": icon, "selected": slot == selected})
	return out
