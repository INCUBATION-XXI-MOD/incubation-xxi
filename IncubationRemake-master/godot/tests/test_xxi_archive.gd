extends TestSuite

## Oracle boundary: specification-only. Sprint 338: the cutscene, fly-in, static extro and splash screens take the
## XXI archive-footage look only when the game hands them its gate; the 1997 path adds nothing and every way out
## (key or click) still ends the screen with the same message.


func _arm(screen: CampaignScreen, on: bool) -> void:
	if on:
		screen.xxi_gate = func() -> bool: return true


func _count(screen: CampaignScreen) -> int:
	return screen.root().get_child_count()


func _find_shaded(node: Node) -> ColorRect:
	var rect: ColorRect = node as ColorRect
	if rect != null and rect.material is ShaderMaterial:
		return rect
	for child: Node in node.get_children():
		var found: ColorRect = _find_shaded(child)
		if found != null:
			return found
	return null


func run(h: TestHarness) -> void:
	h.begin("xxi_archive", TestHarness.ORACLE_SPEC)
	for full: bool in [true, false]:
		var tag: String = "full" if full else "framed"
		var off: SequenceScreen = SequenceScreen.new()
		off.full = full
		off.setup(null, null, null)
		var on: SequenceScreen = SequenceScreen.new()
		on.full = full
		_arm(on, true)
		on.setup(null, null, null)
		h.check("seq.%s_off_adds_nothing" % tag, _find_shaded(off.root()) == null,
			"no gate: no grade pass")
		if full:
			h.check("seq.full_on_unchanged", _find_shaded(on.root()) == null and _count(on) == _count(off),
				"the full-screen intro and ending are parked: drawn as today")
			off.free()
			on.free()
			continue
		h.check("seq.%s_on_has_grade" % tag, _find_shaded(on.root()) != null, "one grade pass over the picture")
		h.check("seq.%s_on_adds_layers" % tag, _count(on) > _count(off), "decor with the film")
		var pass_area: ColorRect = _find_shaded(on.root())
		if pass_area != null:
			h.check("seq.%s_shader_source" % tag, (pass_area.material as ShaderMaterial).shader.code.contains(
				"hint_screen_texture"), "reads the picture behind it")
			var rect: Rect2 = Rect2(pass_area.anchor_left, pass_area.anchor_top,
				pass_area.anchor_right - pass_area.anchor_left, pass_area.anchor_bottom - pass_area.anchor_top)
			var want: Rect2 = Rect2(Vector2.ZERO, CampaignScreen.PLATE_SIZE) if full else CampaignScreen.PLATE_WINDOW
			h.check("seq.%s_grade_area" % tag, rect.position.is_equal_approx(want.position / CampaignScreen.PLATE_SIZE)
				and rect.size.is_equal_approx(want.size / CampaignScreen.PLATE_SIZE),
				"the grade covers exactly the window the 3D shows through")
		if not full:
			on.hide_caption()
			h.check("seq.framed_caption_hidden_with_pane", not on._caption.visible and not on._xxi_wait.visible,
				"one call takes the caption and its pane down")
		off.free()
		on.free()

	var fly_off: FlyInScreen = FlyInScreen.new()
	fly_off.setup(null, null, null)
	var fly_on: FlyInScreen = FlyInScreen.new()
	_arm(fly_on, true)
	fly_on.setup(null, null, null)
	h.check("fly.unchanged_on", _count(fly_on) == _count(fly_off) and _find_shaded(fly_on.root()) == null,
		"the flight is parked: drawn as today")
	fly_off.free()
	fly_on.free()

	var extro_off: ExtroScreen = ExtroScreen.new()
	extro_off.setup(null, null, null)
	var extro_on: ExtroScreen = ExtroScreen.new()
	_arm(extro_on, true)
	extro_on.setup(null, null, null)
	h.check("extro.row_only_on", _count(extro_on) == _count(extro_off) + 1, "one decor layer on the XXI path")
	var go_off: Button = null
	var go_on: Button = null
	for child: Node in extro_off.root().get_children():
		if child is Button:
			go_off = child
	for child: Node in extro_on.root().get_children():
		if child is Button:
			go_on = child
	h.check("extro.button_kept", go_off != null and go_on != null, "Continue is still a button of the root")
	if go_off != null and go_on != null:
		h.check("extro.hit_area_same", is_equal_approx(go_off.anchor_left, go_on.anchor_left)
			and is_equal_approx(go_off.anchor_top, go_on.anchor_top)
			and is_equal_approx(go_off.anchor_right, go_on.anchor_right)
			and is_equal_approx(go_off.anchor_bottom, go_on.anchor_bottom), "same rectangle, same click target")
		h.check("extro.row_flat", go_on.flat and not go_off.flat, "XXI row is flat glass, 1997 keeps its face")
	extro_off.free()
	extro_on.free()

	for stage: int in [SplashScreen.STAGE_LOGO, SplashScreen.STAGE_TITLE]:
		var tagged: String = "logo" if stage == SplashScreen.STAGE_LOGO else "title"
		var splash_off: SplashScreen = SplashScreen.new()
		splash_off.stage = stage
		splash_off.setup(null, null, null)
		var splash_on: SplashScreen = SplashScreen.new()
		splash_on.stage = stage
		_arm(splash_on, true)
		splash_on.setup(null, null, null)
		h.check("splash.%s_decor_only_on" % tagged, _count(splash_on) == _count(splash_off) + 1,
			"one decor layer on the XXI path")
		splash_off.free()
		splash_on.free()
