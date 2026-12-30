extends TestSuite

## fix_napisy: the XXI caption plate and the deployment hint.  Oracle: specification-only.


func run(h: TestHarness) -> void:
	h.begin("fix_napisy", TestHarness.ORACLE_SPEC)
	var texts: FloatingTexts = FloatingTexts.new()
	var caption: Label = texts._caption
	h.check("plate.off_by_default", not caption.has_theme_stylebox_override("normal")
		and caption.get_theme_color("font_color") == FloatingTexts.TEXT_COLOUR)
	texts.use_plate(true)
	h.check("plate.on", caption.has_theme_stylebox_override("normal")
		and caption.get_theme_color("font_color") == FloatingTexts.PLATE_TEXT)
	texts.set_centred_caption("Experience +12")
	h.check("plate.keeps_the_number", texts.caption() == "Experience +12", texts.caption())
	texts.use_plate(false)
	h.check("plate.off_again", not caption.has_theme_stylebox_override("normal")
		and caption.get_theme_color("font_color") == FloatingTexts.TEXT_COLOUR)
	texts.free()
	var source: String = FileAccess.get_file_as_string("res://game/localization.gd")
	h.check("hint.english", source.contains(
		"click a landing dot to place the soldier; click the panel halves to change soldier; Enter starts"))
