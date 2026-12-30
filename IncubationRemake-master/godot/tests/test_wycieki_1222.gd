extends TestSuite

## Long-session review of 2026-12-22: what a mission leaves behind when it is taken down
## ([method SliceMain._clear_mission]). Oracle boundary: specification-only, the remake's own teardown.


func run(h: TestHarness) -> void:
	h.begin("wycieki_1222", TestHarness.ORACLE_SPEC)
	var main: SliceMain = SliceMain.new()
	main._fx_hooks = GameBlobHooks.new()
	main._bgb = BgbEmitters.create()
	main._auto_end_pending = true
	main._clear_mission()
	h.check("wycieki.hooks_released", main._fx_hooks == null,
		"the last mission's effect hooks must not stay on the campaign screens")
	h.check("wycieki.emitters_released", main._bgb == null,
		"the last mission's scripted emitters must not stay on the campaign screens")
	h.check("wycieki.auto_end_dropped", not main._auto_end_pending,
		"a pending turn end belongs to the mission that asked for it")
	main.free()
