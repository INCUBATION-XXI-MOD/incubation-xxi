extends TestSuite

## The XXI screen chrome follows a change of preset on the screen that is already up
## ([method SliceMain.apply_graphics], [method SliceMain.screen_needs_rebuild]).
##
## Oracle boundary: **specification-only**. The menus' glass rows and dressed titles are the remake's own presentation
## (docs/92 section 7.15) and no engine behaviour exists to diff against. Known issue as the testers met it: after
## Enhanced was switched to Original with a menu on screen (the `F10` key or the agent's `graphics` verb reach it; the
## Options screen has its own [method CampaignScreen.xxi_layer_changed]), the glass rows and the sentence-cased title
## stayed over the 1997 plate, because [method CampaignScreen.dress_title] and [method CampaignScreen.xxi_menu_row] have no undo
## and the main menu's hook only moved its backdrop. The reset is the one [method SliceMain._reapply_font] already uses:
## build the shell screen again under the new reading.
##
## What a headless suite can say is the **decision**: which change of reading rebuilds which screen, and that a run that
## never reads XXI (every start without `--hd`, which is the flags-off path) can never rebuild anything. The rebuild
## itself is [method SliceMain._show_shell_screen], which `_reapply_font` and the language switch already drive; the
## gate shows the pixels (cold ORIGINAL against Enhanced switched to Original on the same menu).


func run(h: TestHarness) -> void:
	h.begin("screen_layer_switch", TestHarness.ORACLE_SPEC)
	_flips(h)
	_decision(h)


## The reading is compared with the one the screens were last built under, and only a **change** counts.
func _flips(h: TestHarness) -> void:
	var main: SliceMain = SliceMain.new()
	h.check("flip.the_first_off_is_no_change", not main._screens_read_flipped(false),
		"a start without --hd reads false forever and must never flip")
	h.check("flip.off_stays_off", not main._screens_read_flipped(false))
	h.check("flip.on_is_a_change", main._screens_read_flipped(true))
	h.check("flip.on_again_is_not", not main._screens_read_flipped(true))
	h.check("flip.back_to_off_is_a_change", main._screens_read_flipped(false),
		"Enhanced left for Original: the case the testers met")
	h.check("flip.and_off_again_is_not", not main._screens_read_flipped(false))
	main.free()


func _decision(h: TestHarness) -> void:
	var menu: MainMenuScreen = MainMenuScreen.new()
	var options: OptionsScreen = OptionsScreen.new()
	h.check("decide.a_flip_rebuilds_the_menu_that_is_up",
		SliceMain.screen_needs_rebuild(true, menu, true))
	h.check("decide.no_flip_rebuilds_nothing",
		not SliceMain.screen_needs_rebuild(false, menu, true),
		"every start without --hd lands here, so the flags-off run draws exactly what it drew")
	h.check("decide.no_screen_rebuilds_nothing", not SliceMain.screen_needs_rebuild(true, null, true))
	h.check("decide.a_screen_outside_the_shell_is_left_alone",
		not SliceMain.screen_needs_rebuild(true, menu, false),
		"campaign screens are not rebuilt from a preset key; see the notes")
	h.check("decide.options_follows_itself",
		not SliceMain.screen_needs_rebuild(true, options, true),
		"its own xxi_layer_changed swaps panes and heading, and the click that flipped it is still being answered")
	menu.free()
	options.free()
