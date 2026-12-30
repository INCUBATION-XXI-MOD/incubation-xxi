extends TestSuite

## Oracle boundary: specification-only. [XxiMotion] is the remake's own presentation: it eases what is drawn and must
## leave every true value (the rig's integers, the bodies' poses between frames) as they are without it.

const DT: float = 1.0 / 60.0


func run(h: TestHarness) -> void:
	h.begin("xxi_motion", TestHarness.ORACLE_SPEC)
	h.check("switch.known", XxiLighting.OFF_PARTS.has(XxiMotion.OFF_NAME))
	h.check("switch.off", XxiMotion.create(PackedStringArray(["--xxi-off=motion"])) == null)
	h.check("switch.on", XxiMotion.create(PackedStringArray()) != null)
	_camera(h)
	_bodies(h)


static func _rig() -> CameraRig:
	var heights: PackedInt32Array = PackedInt32Array()
	heights.resize(40 * 40)
	var rig: CameraRig = CameraRig.new()
	rig.setup(40, 40, heights, 30000)
	rig.set_now(Vector3i(20000, 40000, 9000), Vector3i(20000, 30000, 0))
	return rig


func _camera(h: TestHarness) -> void:
	var plain: CameraRig = _rig()
	var eased: CameraRig = _rig()
	var motion: XxiMotion = XxiMotion.new()
	for rig: CameraRig in [plain, eased]:
		var _n: int = rig.fly(Vector3i(50000, 60000, 12000), Vector3i(50000, 50000, 0))
	var same: bool = true
	var still_plain: int = 0
	var still_eased: int = 0
	var largest_plain: float = 0.0
	var largest_eased: float = 0.0
	var frames: int = 0
	var at_plain: Vector3 = plain.position
	var at_eased: Vector3 = eased.position
	while plain.is_flying() and frames < 600:
		frames += 1
		var _a: bool = plain.advance(DT)
		var _b: bool = eased.advance(DT)
		motion.camera(eased, DT)
		same = same and plain._eye == eased._eye and plain._target == eased._target \
			and plain.is_flying() == eased.is_flying()
		if plain.position == at_plain:
			still_plain += 1
		if eased.position == at_eased:
			still_eased += 1
		largest_plain = maxf(largest_plain, plain.position.distance_to(at_plain))
		largest_eased = maxf(largest_eased, eased.position.distance_to(at_eased))
		at_plain = plain.position
		at_eased = eased.position
	h.check("camera.flew", frames > 10 and frames < 600, "%d frames" % frames)
	h.check("camera.rig_untouched", same)
	h.check("camera.moves_every_frame", still_plain > frames / 2 and still_eased <= 1,
		"still %d without, %d with" % [still_plain, still_eased])
	h.check("camera.smaller_steps", largest_eased < largest_plain * 0.5,
		"%.3f m without, %.3f m with" % [largest_plain, largest_eased])
	h.check("camera.ends_true", plain.position == eased.position
		and plain.camera().transform == eased.camera().transform)
	# A cut in mid-flight is a cut.
	var _m: int = eased.fly(Vector3i(20000, 40000, 9000), Vector3i(20000, 30000, 0))
	for i: int in 7:
		var _c: bool = eased.advance(DT)
		motion.camera(eased, DT)
	eased.set_now(Vector3i(90000, 90000, 9000), Vector3i(90000, 80000, 0))
	var cut: Vector3 = eased.position
	var _d: bool = eased.advance(DT)
	motion.camera(eased, DT)
	h.check("camera.cut_is_a_cut", eased.position.distance_to(cut) < 0.001)
	# Switched off in mid-flight, the rig's own placement comes back.
	var _o: int = eased.fly(Vector3i(50000, 60000, 12000), Vector3i(50000, 50000, 0))
	for i: int in 8:
		var _e: bool = eased.advance(DT)
		motion.camera(eased, DT)
	motion.clear()
	var off_at: Vector3 = eased.position
	var off_view: Transform3D = eased.camera().transform
	eased.reapply()
	h.check("camera.off_restores", off_at == eased.position and off_view == eased.camera().transform)
	plain.free()
	eased.free()


static func _drawn(body: CharismaBody) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for child: Node in body.get_children():
		if child is MeshInstance3D:
			out.append((child as MeshInstance3D).transform)
	return out


static func _apart(a: Array[Transform3D], b: Array[Transform3D]) -> float:
	var most: float = 0.0
	for i: int in a.size():
		most = maxf(most, a[i].origin.distance_to(b[i].origin))
		most = maxf(most, a[i].basis.get_rotation_quaternion().angle_to(b[i].basis.get_rotation_quaternion()))
	return most


func _bodies(h: TestHarness) -> void:
	var library: CharismaLibrary = CharismaLibrary.open(CacheFixture.cache_dir(),
		CacheFixture.texture_index("A00"), "_C_158")
	var model: CharismaModel = library.model("P0_000")
	var idle: CharismaClip = library.clip("P0_S0_000")
	var walk: CharismaClip = library.clip("P0_M0_000")
	if model == null or idle == null or walk == null:
		h.check("body.in_cache", false, CacheFixture.missing_hint())
		return
	var units: UnitsView = UnitsView.new()
	var node: Node3D = Node3D.new()
	units.add_child(node)
	var body: CharismaBody = CharismaBody.create(model, library)
	node.add_child(body)
	units.bodies[1] = body
	node.basis = WorldSpace.yaw_basis(0)
	body.basis = WorldSpace.charisma_offset()
	var motion: XxiMotion = XxiMotion.new()
	body.pose(idle, 0.0)
	motion.bodies(units, DT)
	motion.restore()
	motion.bodies(units, DT)
	var before: Array[Transform3D] = _drawn(body)
	h.check("body.at_rest_is_true", not motion._slots[1].pose_put and not motion._slots[1].look_put)
	# The clip changes and the unit turns in the same frame.
	motion.restore()
	var time: float = walk.duration * 0.3
	body.pose(walk, time, true)
	node.basis = WorldSpace.yaw_basis(512)
	var turned: Basis = node.basis * body.basis
	var truth: Array[Transform3D] = _drawn(body)
	var jump: float = _apart(before, truth)
	var true_pose: CharismaSkeleton = body._posed
	var true_basis: Basis = body.basis
	var angle: float = rad_to_deg(motion._slots[1].true_look.angle_to(turned.get_rotation_quaternion()))
	h.check("body.jump_is_real", jump > 0.05 and angle > 20.0, "%.3f, %.0f deg" % [jump, angle])
	motion.bodies(units, DT)
	var first: float = _apart(before, _drawn(body))
	h.check("body.starts_from_the_drawn", first < jump * 0.35, "%.3f of %.3f" % [first, jump])
	var restored: bool = true
	var left: float = INF
	var falls: bool = true
	var widest: float = 0.0
	var last: Quaternion = (node.basis * body.basis).get_rotation_quaternion()
	for i: int in 14:
		motion.restore()
		restored = restored and body._posed == true_pose
		restored = restored and _drawn(body) == truth and body.basis == true_basis
		motion.bodies(units, DT)
		var now: float = _apart(truth, _drawn(body))
		falls = falls and now <= left + 0.001
		left = now
		var look: Quaternion = (node.basis * body.basis).get_rotation_quaternion()
		widest = maxf(widest, rad_to_deg(look.angle_to(last)))
		last = look
	h.check("body.true_between_frames", restored)
	h.check("body.eases_in", falls)
	h.check("body.turn_in_parts", widest < angle * 0.35, "%.1f of %.0f deg in one frame" % [widest, angle])
	h.check("body.ends_true", _drawn(body) == truth and body.basis == true_basis and body._posed == true_pose)
	# What the game writes while an eased body stands is kept.
	motion.restore()
	body.pose(idle, 0.0)
	node.basis = WorldSpace.yaw_basis(1536)
	motion.bodies(units, DT)
	body.basis = WorldSpace.charisma_offset() * Basis(Vector3.UP, 0.3)
	var kept: Basis = body.basis
	motion.restore()
	h.check("body.newer_write_stays", body.basis == kept)
	# A rebuilt body carries on from the drawn one.
	motion.bodies(units, DT)
	motion.restore()
	var second: CharismaBody = CharismaBody.create(model, library)
	node.add_child(second)
	second.basis = kept
	second.pose(walk, time, true)
	units.bodies[1] = second
	body.free()
	motion.bodies(units, DT)
	h.check("body.survives_a_rebuild", motion._slots[1].pose_put)
	motion.clear()
	h.check("body.clear_is_true", _drawn(second) == truth, "%.6f" % _apart(truth, _drawn(second)))
	units.free()
