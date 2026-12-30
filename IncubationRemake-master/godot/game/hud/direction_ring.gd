class_name DirectionRing
extends Control

## The direction ring -- `dir.LIB` letters around a cell, docs/43 section 4.
##
## The original raises it after a click on a reachable cell (mode 1), on a
## warp cell (mode 3) or on the selected unit itself (mode 2): nine records
## are built around the clicked cell's object (`fcn.00406AA0`), each is
## projected every frame and its letter blitted at the projected point, and
## the next click picks the nearest record (`fcn.00406CA0`). The letter's
## facing is then written by `aChangeUnitViewDirection` after the move or the
## jump, or on its own in mode 2. The X on the ninth record cancels.
##
## **Drawn in 2D**, unlike [GroundSprites]: the engine clamps each letter to
## the 3D window (`0x00418CB9`), which a sprite standing in the world cannot
## do, and the letters are read against the pointer in screen space anyway.
## Under the `canvas_items` stretch a [Camera3D]'s `unproject_position`, a
## mouse event and this layer all speak the plate's own units, so no
## conversion happens here -- `test_hud.gd` pins the projection and the agent
## reports the visible rectangle so a driver can see that it stays true.

## A visible letter was pressed. The host owns what the record does; the ring
## owns its screen-space hit target because the drawn letter may be clamped
## onto the plate, away from the record's unclamped 3D projection.
signal record_pressed(record: int)

## The nine records: eight facings and the cancel.
const RECORDS: int = 9
const CANCEL_RECORD: int = 8

## XXI draws open chevrons on the floor and a small cancel cross.
## The nine controls keep their anchors and their full hit areas, without a
## picture. The tiers keep their meaning: calm, hovered, blocked.
const SIGN_STRAIGHT: int = 18
const SIGN_SMALL: int = 12
const SIGN_EDGE: Color = Color(0.004, 0.024, 0.018, 0.78)
const SIGN_CALM: Color = Color(0.38, 0.82, 0.61, 0.96)
const SIGN_HOVER: Color = Color(0.80, 1.00, 0.90)
const SIGN_WARN: Color = Color(0.94, 0.66, 0.24)
## Lengths and half widths as parts of the ring's radius on the floor.
const ARROW_STRAIGHT: Vector2 = Vector2(0.29, 0.16)
const ARROW_DIAGONAL: Vector2 = Vector2(0.21, 0.12)
## The longest a mark may be on screen, in plate units, so that a close camera
## does not blow it up.
const MARK_MAX_STRAIGHT: float = 16.0
const MARK_MAX_DIAGONAL: float = 11.0
## The dark disc under the cross, and the most it spans on screen.
const CANCEL_DISC: float = 0.16
const CANCEL_DISC_MAX: float = 21.0
const CANCEL_STEPS: int = 16

## Set by the host's HUD while the XXI skin is on; read when a ring is raised.
var xxi_signs: bool = false

var _art: Art = null
var _signs: bool = false
var _camera: Camera3D = null
var _window: Rect2 = Rect2()
var _points: Array[Vector3] = []
var _blocked: Array[bool] = []
var _letters: Array[TextureRect] = []
var _elements: Array[int] = []
var _anchors: Array[Vector2i] = []
var _hovered: int = -1
var _hover_distance: float = INF
var _blink: bool = false
## Which command the ring completes: one of the `RING_MODE_*` values.
var mode: int = HudTables.RING_MODE_NONE
## The cell the ring stands on.
var cell: Vector2i = Vector2i(-1, -1)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


## Raise the ring around *at* for *ring_mode*.
##
## A record is *blocked* -- drawn in the yellow tier and blinking -- when the
## neighbour cell it names is off the map, holds a unit, carries an action
## point in 10..70 or a mine (`0x00418B8C`..`0x00418BF0`).
func place(art: Art, world: World, at: Vector2i, ring_mode: int) -> void:
	take_down()
	_art = art
	if art == null or world == null or not world.state.in_bounds(at.x, at.y):
		return
	mode = ring_mode
	cell = at
	_signs = xxi_signs
	var index: int = world.state.index_of(at.x, at.y)
	var centre: Vector3 = WorldSpace.cell_centre(at.x, at.y,
		world.state.height_at(index))
	for d: int in range(RECORDS):
		var offset: Vector2i = HudTables.RING_OFFSETS[d]
		_points.append(centre + WorldSpace.to_godot_v(Vector3(float(offset.x),
			float(offset.y), -float(HudTables.RING_DROP))))
		_blocked.append(d < CANCEL_RECORD and _neighbour_blocked(world, at, d))
		var element: int = HudTables.RING_CANCEL if d == CANCEL_RECORD \
			else HudTables.RING_LETTERS[d]
		_elements.append(element)
		var letter: TextureRect = TextureRect.new()
		# The plate strips below the ring stop mouse input. A letter clamped onto
		# one of them must therefore be the hit target itself; routing the click
		# through the unclamped world point made the visible edge letter inert.
		# PASS lets mouse motion keep reaching the ring's shared hover path; the
		# pressed-button handler accepts the click before it reaches the plate.
		letter.mouse_filter = Control.MOUSE_FILTER_PASS
		letter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		letter.stretch_mode = TextureRect.STRETCH_KEEP
		letter.gui_input.connect(_on_letter_input.bind(d))
		letter.visible = false
		add_child(letter)
		_letters.append(letter)
		_anchors.append(Vector2i.ZERO)
		_dress(d)
	visible = true


## The look of record *d*'s control, and the anchor that goes with it.
func _dress(d: int) -> void:
	var letter: TextureRect = _letters[d]
	letter.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _signs \
		else CanvasItem.TEXTURE_FILTER_NEAREST
	letter.expand_mode = TextureRect.EXPAND_IGNORE_SIZE if _signs \
		else TextureRect.EXPAND_KEEP_SIZE
	letter.stretch_mode = TextureRect.STRETCH_SCALE if _signs \
		else TextureRect.STRETCH_KEEP
	letter.rotation = 0.0
	letter.pivot_offset = Vector2.ZERO
	var half: int = _sign_size(d) >> 1
	_anchors[d] = Vector2i(half, half) if _signs \
		else _art.sprite_offset(HudTables.LIB_RING, _elements[d])


static func _neighbour_blocked(world: World, at: Vector2i, d: int) -> bool:
	var next: Vector2i = at + Vector2i(Interact.FACING_DX[d], Interact.FACING_DY[d])
	if not world.state.in_bounds(next.x, next.y):
		return true
	var index: int = world.state.index_of(next.x, next.y)
	if world.state.unit_at(index) != MapState.NO_UNIT:
		return true
	var action_point: int = world.state.action_point_at(index)
	if action_point >= 10 and action_point <= 70:
		return true
	return world.state.obstacle_at(index) == MapState.OBSTACLE_MINE


func take_down() -> void:
	for letter: TextureRect in _letters:
		remove_child(letter)
		letter.queue_free()
	_letters.clear()
	_points.clear()
	_camera = null
	queue_redraw()
	_blocked.clear()
	_elements.clear()
	_anchors.clear()
	_hovered = -1
	_hover_distance = INF
	mode = HudTables.RING_MODE_NONE
	cell = Vector2i(-1, -1)
	visible = false


func is_up() -> bool:
	return visible and not _letters.is_empty()


func _on_letter_input(event: InputEvent, record: int) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed \
			or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	record_pressed.emit(record)


## Re-project every letter and choose its tier. *window* is the 3D window in
## the plate's units, *odd* bit 0 of the 100 ms counter.
func update(camera: Camera3D, window: Rect2, odd: bool) -> void:
	if camera == null or _letters.is_empty():
		return
	_blink = odd
	_camera = camera
	_window = window
	queue_redraw()
	# The skin was switched while the ring was up: dress it again.
	if _signs != xxi_signs:
		_signs = xxi_signs
		for d: int in range(RECORDS):
			_dress(d)
	for d: int in range(RECORDS):
		var letter: TextureRect = _letters[d]
		if camera.is_position_behind(_points[d]):
			letter.visible = false
			continue
		var on: Vector2 = camera.unproject_position(_points[d])
		var high: Vector2 = Vector2(HudTables.RING_CLAMP_HIGH,
			HudTables.RING_CLAMP_HIGH)
		if _signs:
			var side: float = float(_sign_size(d))
			letter.texture = null
			letter.size = Vector2(side, side)
			high = -letter.size
		else:
			var element: int = _elements[d] + _tier(d)
			var texture: Texture2D = _art.sprite(HudTables.LIB_RING, element)
			if texture == null:
				letter.visible = false
				continue
			letter.texture = texture
			letter.size = texture.get_size()
		var anchor: Vector2i = _anchors[d]
		var at: Vector2 = on - Vector2(anchor)
		at.x = clampf(at.x, window.position.x + HudTables.RING_CLAMP_LOW,
			window.position.x + window.size.x + high.x)
		at.y = clampf(at.y, window.position.y + HudTables.RING_CLAMP_LOW,
			window.position.y + window.size.y + high.y)
		letter.position = at
		letter.visible = true


## The colour tier of record *d*, `0x00418C51`..`0x00418D60`: the hovered
## record is green, or blinks green when its cell is blocked; a blocked record
## that is not hovered blinks yellow; a free one is plain.
func _tier(d: int) -> int:
	if d == CANCEL_RECORD:
		return HudTables.RING_TIER_HOVER if d == _hovered else 0
	if d == _hovered:
		if _hover_distance > HudTables.RING_HOVER_DISTANCE:
			return HudTables.RING_TIER_HOVER
		if _blocked[d]:
			return HudTables.RING_TIER_HOVER if _blink else 0
		return HudTables.RING_TIER_HOVER
	if _blocked[d]:
		return HudTables.RING_TIER_BLOCKED if _blink else 0
	return 0


static func _sign_size(d: int) -> int:
	return SIGN_STRAIGHT if d < 4 else SIGN_SMALL


func _draw() -> void:
	if not _signs or _camera == null or not is_instance_valid(_camera) \
			or _letters.size() != RECORDS:
		return
	var centre: Vector3 = _points[CANCEL_RECORD]
	var radius: float = (_points[0] - centre).length()
	for d: int in range(RECORDS):
		var letter: TextureRect = _letters[d]
		if not letter.visible:
			continue
		var tier: int = _tier(d)
		var colour: Color = SIGN_CALM
		if tier == HudTables.RING_TIER_HOVER:
			colour = SIGN_HOVER
		elif tier == HudTables.RING_TIER_BLOCKED:
			colour = SIGN_WARN
		var grow: float = 1.18 if d == _hovered else 1.0
		# A mark clamped to the window's edge moves as a whole with its control.
		var shift: Vector2 = _letter_point(d) - _camera.unproject_position(_points[d])
		if d == CANCEL_RECORD:
			_draw_cancel(centre, radius * grow, shift, colour, grow)
			continue
		var out: Vector3 = _points[d] - centre
		out.y = 0.0
		out = out.normalized()
		var across: Vector3 = Vector3(-out.z, 0.0, out.x)
		var measure: Vector2 = (ARROW_STRAIGHT if d < 4 else ARROW_DIAGONAL) * radius * grow
		var tail: Vector3 = _points[d] - out * measure.x * 0.5
		var shape: PackedVector2Array = _project([
			tail + across * measure.y,
			_points[d] + out * measure.x * 0.5,
			tail - across * measure.y], shift)
		if shape.size() != 3:
			continue
		shape = _fit(shape,
			(MARK_MAX_STRAIGHT if d < 4 else MARK_MAX_DIAGONAL) * grow)
		# Leave the cell visible through the arrow. The outer stroke keeps it
		# legible on bright terrain without drawing a plate across the board.
		var stroke: float = 2.0 if d == _hovered else 1.55
		draw_polyline(shape, SIGN_EDGE, stroke + 1.65, true)
		draw_polyline(shape, colour, stroke, true)


## The cross on its dark disc with a thin rim, all lying on the floor.
func _draw_cancel(centre: Vector3, radius: float, shift: Vector2, colour: Color,
		grow: float) -> void:
	var around: Array = []
	for s: int in range(CANCEL_STEPS):
		var a: float = TAU * float(s) / float(CANCEL_STEPS)
		around.append(centre + Vector3(cos(a), 0.0, sin(a)) * radius * CANCEL_DISC)
	var disc: PackedVector2Array = _project(around, shift)
	if disc.size() != CANCEL_STEPS:
		return
	disc = _fit(disc, CANCEL_DISC_MAX * grow)
	if Geometry2D.triangulate_polygon(disc).is_empty():
		return
	draw_colored_polygon(disc, Color(SIGN_EDGE, 0.44))
	var rim: PackedVector2Array = disc.duplicate()
	rim.append(disc[0])
	draw_polyline(rim, Color(colour, 0.58), 1.0, true)
	var middle: Vector2 = Vector2.ZERO
	for point: Vector2 in disc:
		middle += point / float(CANCEL_STEPS)
	# The cross keeps to the floor's turn: its arms end on the disc's own points.
	for s: int in [CANCEL_STEPS >> 3, (CANCEL_STEPS * 3) >> 3]:
		var reach: Vector2 = (disc[s] - middle) * 0.62
		draw_line(middle - reach, middle + reach, SIGN_EDGE, 3.8, true)
		draw_line(middle - reach, middle + reach, colour, 2.1, true)


## *shape* shrunk about its middle to *longest* units at most, then pushed
## back inside the 3D window.
func _fit(shape: PackedVector2Array, longest: float) -> PackedVector2Array:
	var box: Rect2 = Rect2(shape[0], Vector2.ZERO)
	var middle: Vector2 = Vector2.ZERO
	for point: Vector2 in shape:
		box = box.expand(point)
		middle += point / float(shape.size())
	var scale_by: float = minf(1.0, longest / maxf(box.size.x, box.size.y))
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in shape:
		out.append(middle + (point - middle) * scale_by)
	var low: Vector2 = middle + (box.position - middle) * scale_by
	var high: Vector2 = middle + (box.end - middle) * scale_by
	var push: Vector2 = (_window.position - low).max(Vector2.ZERO) \
		+ (_window.end - high).min(Vector2.ZERO)
	for i: int in range(out.size()):
		out[i] += push
	return out


## The floor points on screen, or nothing when one of them is behind the camera.
func _project(points: Array, shift: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector3 in points:
		if _camera.is_position_behind(point):
			return PackedVector2Array()
		out.append(_camera.unproject_position(point) + shift)
	return out


## The record nearest *at* within [constant HudTables.RING_HIT_RADIUS], or -1.
func hit(camera: Camera3D, at: Vector2) -> int:
	if camera == null or _letters.is_empty():
		return -1
	var best: int = -1
	var best_distance: float = HudTables.RING_HIT_RADIUS
	for d: int in range(RECORDS):
		var letter: TextureRect = _letters[d]
		if not letter.visible:
			continue
		# update() may have clamped this letter away from its projected point.
		# Input follows the mark the player can see, at the same sprite anchor
		# the unclamped projection represented.
		var distance: float = _letter_point(d).distance_to(at)
		if distance < best_distance:
			best_distance = distance
			best = d
	return best


## Remember which record the pointer is nearest, for the tiers. Answers
## whether the hovered record changed, which is when the original plays its
## click.
func hover(camera: Camera3D, at: Vector2) -> bool:
	var before: int = _hovered
	_hovered = hit(camera, at)
	_hover_distance = INF
	if _hovered >= 0:
		_hover_distance = _letter_point(_hovered).distance_to(at)
	return _hovered != before


func _letter_point(record: int) -> Vector2:
	return _letters[record].position + Vector2(_anchors[record])


## The facing a record stands for, or -1 for the cancel.
static func facing_of(record: int) -> int:
	if record < 0 or record >= CANCEL_RECORD:
		return -1
	return record


## Where the letters are, for a driver: `record -> [x, y, element]`.
func report() -> Array:
	var out: Array = []
	for d: int in range(_letters.size()):
		var letter: TextureRect = _letters[d]
		out.append([letter.position.x, letter.position.y,
			_elements[d] + _tier(d), letter.visible])
	return out
