extends SceneTree
## The live HUD pack in a viewport of the window's own shape: a click in the side
## frames must not reach the map (`_unhandled_input`), a click in the 3D view must,
## every visible command key must still be pressed and a keyboard key must pass.
## Usage: --script res://tests/shields_1223.gd -- <pack dir> --cache=<cache dir>


class Probe extends Node:
	var clicks: int = 0
	var keys: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.is_pressed():
			clicks += 1
		elif event is InputEventKey and event.is_pressed():
			keys += 1


var _frames: int = 0
var _failed: int = 0
var _checks: int = 0
var _presses: Array[int] = [0]


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1:
		for canvas: Vector2 in [Vector2(768, 480), Vector2(853, 480), Vector2(640, 480), Vector2(720, 480),
				Vector2(1067, 480), Vector2(1120, 480)]:
			_shape(canvas)
		print("shields_1223 checks=%d failed=%d" % [_checks, _failed])
		quit(1 if _failed > 0 or _checks == 0 else 0)
	return false


func _check(name: String, ok: bool, note: String = "") -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("%s %s %s" % ["ok" if ok else "FAIL", name, note])


func _click(view: SubViewport, at: Vector2) -> void:
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		view.push_input(event, true)


func _shape(canvas: Vector2) -> void:
	var name: String = "%dx%d" % [int(canvas.x), int(canvas.y)]
	var loaded: Dictionary = CacheFixture.load_mission("_C_140")
	var cache: CachePaths = CacheFixture.paths()
	var hud: MissionHud = MissionHud.new()
	hud.setup(Art.open(cache), Localization.from_cache(cache), GameFont.load_from(cache, "font_2"),
		GameFont.load_from(cache, MissionHud.TEXT_FONT),
		GameFont.load_from(cache, MissionHud.SMALL_FONT), cache, CacheFixture.balance())
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(canvas)
	root.add_child(view)
	var probe: Probe = Probe.new()
	view.add_child(probe)
	view.add_child(hud)
	var skin: XxiHudSkin = XxiHudSkin.new()
	var refused: String = skin._open(OS.get_cmdline_user_args()[0], "en")
	_check(name + ".pack", refused == "" and not loaded.is_empty(), refused)
	hud.use_skin(skin, true)
	var all_on: Callable = func(_number: int) -> bool: return true
	var world: World = loaded["world"]
	hud.refresh(world, -1, all_on, all_on, Vector2(0.0, -1.0), Vector2(1.0, 0.0), {}, false)
	skin.layout(canvas, null, null)
	var buttons: Array[TextureButton] = []
	for button: TextureButton in skin._all_buttons():
		if button.is_visible_in_tree():
			buttons.append(button)
			button.gui_input.connect(func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.is_pressed():
					_presses[0] += 1)
	var hole: Rect2 = skin._rect(skin._size["viewport"])
	var window: Rect2 = HudTables.window_for(canvas)
	var tried: int = 0
	var leaked: Array[Vector2] = []
	# Where the pack's picture ends: map shown past it must still take the click.
	var pack: Rect2 = skin._wells.get_rect()
	var outside: int = 0
	var blocked: Array[Vector2] = []
	var y: float = 3.0
	while y < canvas.y:
		var x: float = 1.0
		while x < canvas.x:
			var at: Vector2 = Vector2(x, y)
			x += 4.0
			if (at.x >= hole.position.x and at.x <= hole.end.x) or not window.has_point(at):
				continue
			if buttons.any(func(b: TextureButton) -> bool: return b.get_global_rect().grow(1.0).has_point(at)):
				continue
			probe.clicks = 0
			if at.x < pack.position.x - 1.0 or at.x > pack.end.x + 1.0:
				outside += 1
				_click(view, at)
				if probe.clicks == 0:
					blocked.append(at)
				continue
			if at.x < pack.position.x + 1.0 or at.x > pack.end.x - 1.0:
				continue
			tried += 1
			_click(view, at)
			if probe.clicks > 0:
				leaked.append(at)
		y += 8.0
	_check(name + ".frame_click_stops", leaked.is_empty(), "size=%s tried=%d leaked=%d first=%s"
		% [skin._size_key, tried, leaked.size(), leaked[0] if not leaked.is_empty() else Vector2.ZERO])
	_check(name + ".map_past_the_pack_takes_click", blocked.is_empty(), "tried=%d blocked=%d first=%s"
		% [outside, blocked.size(), blocked[0] if not blocked.is_empty() else Vector2.ZERO])
	probe.clicks = 0
	_click(view, hole.get_center())
	_check(name + ".view_click_reaches_map", probe.clicks == 1)
	var missed: int = 0
	for button: TextureButton in buttons:
		_presses[0] = 0
		_click(view, button.get_global_rect().get_center())
		if _presses[0] == 0:
			missed += 1
	_check(name + ".keys_clickable", not buttons.is_empty() and missed == 0,
		"keys=%d missed=%d" % [buttons.size(), missed])
	probe.keys = 0
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_S
	key.pressed = true
	view.push_input(key, true)
	_check(name + ".keyboard_passes", probe.keys == 1)
	view.free()
