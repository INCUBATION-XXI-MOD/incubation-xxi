extends RefCounted
## XXI start on a screen too small for the 1280 x 960 window: shrink it (4:3 kept) into the
## usable area and centre it. Fullscreen, maximised, a window larger than 1280 x 960 and a
## smaller one that fits are left alone. Presentation only.

const DESIGN: Vector2i = Vector2i(1280, 960)


## Where the client area goes, or an empty rect when nothing has to change. *deco* is the
## frame and title bar (outer size minus client size), *lead* its left and top part.
static func fitted(usable: Rect2i, client: Vector2i, deco: Vector2i, lead: Vector2i) -> Rect2i:
	var room: Vector2i = usable.size - deco
	if room.x <= 0 or room.y <= 0 or (client.x <= room.x and client.y <= room.y):
		return Rect2i()
	var scale: float = minf(float(room.x) / float(client.x), float(room.y) / float(client.y))
	var size: Vector2i = Vector2i((Vector2(client) * scale).floor())
	return Rect2i(usable.position + (usable.size - size - deco) / 2 + lead, size)


## The whole rule. Windows itself cuts a new window that is taller than the screen, so the
## window seen at start may be smaller than DESIGN: it is refitted when it still sticks out.
static func plan(usable: Rect2i, size: Vector2i, deco: Vector2i, lead: Vector2i) -> Rect2i:
	var outer: Vector2i = size + deco
	if size.x > DESIGN.x or size.y > DESIGN.y \
			or (size != DESIGN and outer.x <= usable.size.x and outer.y <= usable.size.y):
		return Rect2i()
	return fitted(usable, DESIGN, deco, lead)


## *usable* replaces the screen's usable area (tests).
static func apply(window: Window, usable: Rect2i = Rect2i()) -> void:
	if DisplayServer.get_name() == "headless" or window.mode != Window.MODE_WINDOWED:
		return
	var area: Rect2i = usable
	if not area.has_area():
		area = DisplayServer.screen_get_usable_rect(window.current_screen)
	var deco: Vector2i = (window.get_size_with_decorations() - window.size).max(Vector2i.ZERO)
	var lead: Vector2i = (window.position - window.get_position_with_decorations()).max(Vector2i.ZERO)
	var fit: Rect2i = plan(area, window.size, deco, lead)
	if not fit.has_area():
		return
	print("window: %s does not fit %s, now %s" % [window.size, area.size, fit.size])
	window.size = fit.size
	window.position = fit.position
