extends TestSuite

## Oracle boundary: specification-only. climate_1218, the XXI grade of the mission's 3D view
## ([code]game/fx/xxi_grade.gd[/code]). A suite draws nothing: what is checked is when the layer may exist, where it
## sits among the canvas layers and when it is shown.
## * **The flag.** `grade` is a known `--xxi-off=` part; with it, or without `--hd`, a mission makes no layer.
## * **Under the interface.** Its layer is above the post-AA pass and below the default canvas and the HUD, so no
##   interface pixel is read or covered; the pass takes no mouse and no focus and fills the screen.
## * **Shown.** Only under ENHANCED, and not while the mission's scene root is hidden.
## That the frames with the part off (and the ORIGINAL preset's) are byte-identical to the build before it, and that
## no pixel's luma rises with it on, are checked by `qa/climate_1218`.

const XxiGrade = preload("res://game/fx/xxi_grade.gd")


func run(h: TestHarness) -> void:
	h.begin("xxi_grade", TestHarness.ORACLE_SPEC)
	_flags(h)
	_layer(h)
	_shown(h)


func _flags(h: TestHarness) -> void:
	var none: PackedStringArray = PackedStringArray()
	var off: PackedStringArray = XxiLighting.off_from_args(PackedStringArray(["--xxi-off=grade"]))
	h.check("flags.grade_known", off.has(XxiLighting.OFF_GRADE))
	h.check("flags.on_by_default", XxiGrade.wanted("hd", none))
	h.check("flags.off_by_name", not XxiGrade.wanted("hd", off))
	h.check("flags.never_without_hd", not XxiGrade.wanted("", none))


func _layer(h: TestHarness) -> void:
	var grade: XxiGrade = XxiGrade.new()
	h.check("layer.above_post_aa", grade.layer > XxiPostAa.LAYER)
	h.check("layer.below_every_interface_layer", grade.layer < 0 and grade.layer < MissionHud.HUD_LAYER
		and grade.layer < CampaignScreen.SCREEN_LAYER)
	var rect: ColorRect = grade.get_node("Pass") as ColorRect
	h.equal("layer.takes_no_mouse", rect.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	h.equal("layer.takes_no_focus", rect.focus_mode, Control.FOCUS_NONE)
	h.check("layer.full_screen", is_equal_approx(rect.anchor_right, 1.0) and is_equal_approx(rect.anchor_bottom, 1.0))
	var material: ShaderMaterial = rect.material as ShaderMaterial
	h.check("layer.shader_loaded", material != null and material.shader != null
		and material.shader.code.contains("hint_screen_texture"))
	grade.frame(Rect2(60.0, 34.0, 520.0, 340.0), Vector2(640.0, 480.0))
	var window: Vector4 = material.get_shader_parameter(XxiGrade.PARAM_WINDOW)
	h.check("layer.window_in_screen_uv", window.is_equal_approx(Vector4(0.09375, 34.0 / 480.0, 0.8125, 340.0 / 480.0)),
		str(window))
	grade.free()


func _shown(h: TestHarness) -> void:
	var host: Node3D = Node3D.new()
	var grade: XxiGrade = XxiGrade.new()
	host.add_child(grade)
	grade.follow(host)
	h.check("shown.hidden_until_the_preset_asks", not grade.visible)
	grade.set_active(true)
	h.check("shown.enhanced", grade.visible)
	grade.set_active(false)
	h.check("shown.original_preset_hidden", not grade.visible)
	grade.set_active(true)
	# Out of the tree a Node3D raises no signal of its own.
	host.visible = false
	host.visibility_changed.emit()
	h.check("shown.not_over_a_hidden_mission", not grade.visible)
	host.visible = true
	host.visibility_changed.emit()
	h.check("shown.back_with_the_mission", grade.visible)
	host.free()
