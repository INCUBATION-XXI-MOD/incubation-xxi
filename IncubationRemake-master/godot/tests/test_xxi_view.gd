extends TestSuite

## Oracle boundary: specification-only. The XXI camera picture (behind-the-unit pose, top view turns), the switch back
## to the classic look, the deployment hint of both looks and the master limiter.

const XxiAudio = preload("res://game/audio/xxi_audio.gd")
const DT: float = 1.0 / 60.0


func run(h: TestHarness) -> void:
	h.begin("xxi_view", TestHarness.ORACLE_SPEC)
	_look_off(h)
	_top_view(h)
	_hint(h)
	_limiter(h)


static func _rig(xxi: bool) -> CameraRig:
	var heights: PackedInt32Array = PackedInt32Array()
	heights.resize(40 * 40)
	var rig: CameraRig = CameraRig.new()
	rig.setup(40, 40, heights, 30000)
	rig.xxi_controls = xxi
	rig.set_now(Vector3i(26000, 40000, 9000), Vector3i(20000, 30000, 0))
	return rig


static func _rest(rig: CameraRig) -> void:
	for _frame: int in range(400):
		var _flying: bool = rig.advance(DT)


static func _apart(a: CameraRig, b: CameraRig) -> float:
	var one: Transform3D = a.transform * a.camera().transform
	var two: Transform3D = b.transform * b.camera().transform
	return one.origin.distance_to(two.origin) + one.basis.z.distance_to(two.basis.z) + one.basis.y.distance_to(two.basis.y)


func _look_off(h: TestHarness) -> void:
	var plain: CameraRig = _rig(false)
	var xxi: CameraRig = _rig(true)
	for rig: CameraRig in [plain, xxi]:
		var _n: int = rig.view_eyes(Vector3i(30000, 30000, 0), 2880, Vector2i(0, 1))
		_rest(rig)
	h.check("eyes.xxi_stands_behind", _apart(plain, xxi) > 1.0, "%.2f" % _apart(plain, xxi))
	h.equal("eyes.true_eye_untouched", xxi._eye, plain._eye)
	xxi.xxi_controls = false
	h.check("eyes.classic_at_once_when_off", _apart(plain, xxi) < 0.001, "%.4f" % _apart(plain, xxi))
	xxi.xxi_controls = true
	_rest(xxi)
	h.check("eyes.xxi_again", _apart(plain, xxi) > 1.0)
	for rig: CameraRig in [plain, xxi]:
		var _n: int = rig.view_overview()
		_rest(rig)
	xxi.rotate_step(1)
	_rest(xxi)
	h.check("top.turned", _apart(plain, xxi) > 1.0)
	xxi.xxi_controls = false
	h.check("top.classic_at_once_when_off", _apart(plain, xxi) < 0.001, "%.4f" % _apart(plain, xxi))
	plain.free()
	xxi.free()


func _top_view(h: TestHarness) -> void:
	var straight: CameraRig = _rig(true)
	var round_trip: CameraRig = _rig(true)
	_rest(straight)
	_rest(round_trip)
	var before: int = round_trip.quadrant()
	var _n: int = round_trip.view_overview()
	_rest(round_trip)
	round_trip.rotate_step(1)
	_rest(round_trip)
	round_trip.zoom_by(-1.0)
	_rest(round_trip)
	h.equal("top.quadrant_back_with_the_view", round_trip.quadrant(), before)
	for rig: CameraRig in [straight, round_trip]:
		rig.rotate_step(1)
		_rest(rig)
	h.check("top.next_turn_as_without_the_trip", _apart(straight, round_trip) < 0.01,
		"%.4f" % _apart(straight, round_trip))
	straight.free()
	round_trip.free()


func _hint(h: TestHarness) -> void:
	var english: Dictionary = Localization.OWN["deploy.hint"]
	h.equal("hint.classic_unchanged", str(english["English"]),
		"a landing dot places the soldier on the panel; its halves pick another; Enter starts")
	h.check("hint.xxi", Localization.OWN.has("deploy." + SliceMain.DEPLOY_LINE_HINT_XXI))


func _limiter(h: TestHarness) -> void:
	var before: int = AudioServer.get_bus_effect_count(0)
	var layer: XxiAudio = XxiAudio.new()
	layer._limit(true)
	layer._limit(true)
	h.equal("limiter.one", AudioServer.get_bus_effect_count(0), before + 1)
	layer._limit(false)
	h.equal("limiter.gone", AudioServer.get_bus_effect_count(0), before)
	layer.free()
