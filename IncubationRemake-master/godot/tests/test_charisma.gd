extends TestSuite

## Oracle boundary: **executable Python**.
##
## `tools/inclib/pose.py` is `V100Part::Update` (`0x004A6807`) in Python -- the
## model that draws `tools/out/skeletons/*.png`, the four contact sheets that
## are the by-eye proof of docs/40 sections 5.2 and 6. This suite replays its
## output and requires [CharismaSkeleton] to agree bone by bone.
##
## **There is no native oracle for animation, and that is structural rather
## than an omission.** `tools/wine_visn/` works because VISN lives in
## `Eng3d.dll` and is *exported*; Charisma is statically linked into
## `Incubation.exe`, and `Eng3d.dll`'s 89 exports are all `E3D_*` renderer
## entry points with no `V100`, no skeleton and no animation among them.
## `tools/dbgcall/` can reach code inside a live process, but `V100Part::Update`
## takes a constructed part with a loaded descriptor and a bound movement --
## pointers, not values -- so standing one up is most of a loader.
## `docs/fixtures/charisma.md` records this.
##
## **The tolerance.** This is the project's first diff that is not exact
## integers: `slerp` and `squad` go through libm transcendentals, so Python and
## GDScript cannot promise bit equality. Every error the suite exists to catch
## is two to four orders of magnitude above [constant TOLERANCE], and all of
## them are measured in docs/40:
##
## * a transposed or `(w, x, y, z)` quaternion -- gross, whole limbs;
## * slerp where the engine uses squad -- up to **0.246** per component;
## * dropping the 0.25/0.5 hold rule -- changes **5.2 %** of all intervals;
## * skipping `quat_to_matrix`'s squared-norm division -- mis-scales the 1 169
##   shipped keys that are over 1 % off unit, by up to 40 %;
## * adding the bind translation on the top-level bone -- moves the whole
##   figure, for `P0_000` from z = 29 to z = 129.

const CASES: String = "res://generated/charisma/pose.json"

## **The tolerance is absolute, in engine world units, and it is flat.**
##
## Two earlier attempts are worth recording, because each was wrong in a way
## that looked reasonable:
##
## * a flat **1e-4** failed at 1.2e-4 over 22 890 positions. That was real, and
##   it was mine: the sampler returned `PackedFloat32Array`, so every
##   intermediate quaternion was rounded to single precision while
##   `inclib/pose.py` kept doubles. Widening the arithmetic -- which is also
##   what the original did, on an x87 FPU with 80-bit intermediates -- cut the
##   disagreement ninefold;
## * a **relative** bound then failed at 2.1e-5, on a joint coordinate of
##   magnitude 0.0102 inside a body spanning ~10 000 units. That is
##   cancellation, not error: a coordinate that near zero carries no relative
##   precision to compare. A relative bound measures the wrong thing here.
##
## So: no element of any bone's local matrix, and no joint coordinate, may
## differ from the Python reference by more than [constant TOLERANCE] engine
## world units anywhere. At 1600 units to the metre that is **0.6 micrometres
## of body**, and it is four to six orders of magnitude below every error the
## diff exists to catch -- slerp instead of squad displaces a joint by tens of
## units, a transposed quaternion by hundreds.
const TOLERANCE: float = 1e-3

## The interpolators the fixture must exercise. A fixture of only the two
## linear paths would still look broad and would pin neither `squad` nor the
## cubic Bezier vector -- the two places the engine's maths is not the
## textbook's.
## `presentation_gold.py --emit-aim-cases`, staged by `test_gates.sh`.
const AIM_CASES: String = "res://generated/presentation/aim.json"
const AIM_SCHEMA: String = "incubation.aim-cases/1"
## Nine targets on each of the two captured bodies; a thinner file fails.
const AIM_LEAST_CASES: int = 18
const REQUIRED_KEY_CLASSES: Array[String] = ["LinearRotationKey",
	"LinearVectorKey", "BezierRotationKey", "BezierVectorKey"]


func run(h: TestHarness) -> void:
	h.begin("charisma", TestHarness.ORACLE_PYTHON)
	# **Before the fixture gate**, because this one needs no oracle: a model
	# either builds or it does not.
	_unnamed_part(h)
	_aim(h)
	_hd_models(h)
	if not FileAccess.file_exists(CASES):
		h.check("fixture", false,
			"run python3 tools/charisma_tables.py gog_incubation "
			+ "--emit-pose-cases tests/fixtures/charisma/cases_pose.json")
		return
	var document: Dictionary = CacheLoader.read_json(CASES)
	if document.is_empty():
		h.check("fixture", false, "%s did not parse" % CASES)
		return
	var cases: Array = DictRead.as_array(document["cases"])
	h.check("fixture", not cases.is_empty(), "%d (model, clip) pairs" % cases.size())

	var models: Dictionary[String, CharismaModel] = {}
	var clips: Dictionary[String, CharismaClip] = {}
	var seen_classes: Dictionary[String, bool] = {}
	var pairs: int = 0
	var skipped: int = 0
	var frames: int = 0
	var bones: int = 0
	var worst: float = 0.0
	## The magnitude of the value the worst absolute delta was measured on --
	## without it, "off by 1e-4" says nothing about whether that is close.
	var worst_magnitude: float = 0.0
	var bad: PackedStringArray = PackedStringArray()
	var bad_locals: PackedStringArray = PackedStringArray()
	var ignored_targets: Dictionary[String, bool] = {}

	for entry: Variant in cases:
		var kase: Dictionary = DictRead.as_dict(entry)
		var model_name: String = DictRead.as_string(kase["model"])
		var clip_name: String = DictRead.as_string(kase["animation"])
		for value: Variant in DictRead.as_array(kase["key_classes"]):
			seen_classes[DictRead.as_string(value)] = true
		var model: CharismaModel = _model(models, model_name)
		var clip: CharismaClip = _clip(clips, clip_name)
		if model == null or clip == null:
			# The fixture covers every pairing the selectors can produce; the
			# cache carries only the converted missions' closure. A pair the
			# cache does not have is skipped and counted, never failed --
			# `pairs` is what keeps that from hollowing the suite out.
			skipped += 1
			continue
		pairs += 1

		# docs/40 section 7: a track whose target is no part of this body is an
		# authoring helper and the runtime **ignores** it. Counting them here
		# is what makes "ignored, not fatal" an assertion instead of a hope.
		for target: String in clip.targets():
			if not model.bind_of.has(target):
				ignored_targets[target] = true

		var order: PackedStringArray = _strings(kase["bones"])
		for frame_entry: Variant in DictRead.as_array(kase["frames"]):
			var frame: Dictionary = DictRead.as_dict(frame_entry)
			var want: Array = DictRead.as_array(frame["joints"])
			var posed: CharismaSkeleton = CharismaSkeleton.pose(
				model, clip, DictRead.as_float(frame["time"]))
			frames += 1
			for i: int in range(order.size()):
				var got: Vector3 = posed.joint(order[i])
				bones += 1
				for axis: int in range(3):
					var expected: float = DictRead.as_float(want[i * 3 + axis])
					var delta: float = absf(got[axis] - expected)
					if delta > worst:
						worst = delta
						worst_magnitude = absf(expected)
					if delta > TOLERANCE and bad.size() < 8:
						bad.append("%s/%s @%.3f %s.%d off by %.9f"
							% [model_name, clip_name,
								DictRead.as_float(frame["time"]),
								order[i], axis, delta])

		# The full local matrix of every bone at one frame. A rotation error on
		# a **childless leaf** moves no joint at all, so positions alone would
		# pass it.
		var locals: Array = DictRead.as_array(kase["locals"])
		var at: CharismaSkeleton = CharismaSkeleton.pose(
			model, clip, DictRead.as_float(kase["local_time"]))
		for i: int in range(order.size()):
			var mine: PackedFloat64Array = at.local_matrix(order[i])
			for e: int in range(16):
				var target_value: float = DictRead.as_float(locals[i * 16 + e])
				var off: float = absf(mine[e] - target_value)
				if off > worst:
					worst = off
					worst_magnitude = absf(target_value)
				if off > TOLERANCE and bad_locals.size() < 8:
					bad_locals.append("%s/%s %s[%d] off by %.9f"
						% [model_name, clip_name, order[i], e, off])

	h.check("pairs", pairs >= 24,
		"%d pairs posed against the cache, %d outside its closure"
			% [pairs, skipped])
	h.equal("joints", ", ".join(bad), "",
		"%d bone positions over %d frames, worst delta %.9f"
			% [bones, frames, worst])
	h.equal("locals", ", ".join(bad_locals), "",
		"every bone's full local matrix at one frame per pair")
	h.check("within_tolerance", worst <= TOLERANCE,
		"worst delta %.9f engine units, on a value of %.3f; tolerance %.9f"
			% [worst, worst_magnitude, TOLERANCE])

	# The fixture's own coverage, asserted rather than assumed.
	for key_class: String in REQUIRED_KEY_CLASSES:
		h.check("covers." + key_class, seen_classes.has(key_class),
			"a fixture without it pins neither squad nor the Bezier vector")
	h.check("ignores_helper_tracks", not ignored_targets.is_empty(),
		"%d target(s) with no part, ignored rather than fatal: %s"
			% [ignored_targets.size(),
				", ".join(PackedStringArray(ignored_targets.keys()))])
	_state_machine(h, clips)
	_walking(h)
	_facing(h)
	_stride(h, cases, models, clips)
	_shooting(h, clips)
	_pacing(h)


## How fast a body walks, and that the computer's replay waits for it.
##
## The pace is not a taste setting: `aExecuteMove` crosses a field in **six**
## rendered frames ([constant SliceMain.FRAMES_PER_FIELD], measured off the two
## walk helpers), and gameplay advances animation time by one key unit per
## rendered frame, so a field is six frames of the clip at whatever rate the
## loop runs.
## Both halves of that are asserted here, because the two constants drifted
## apart once already -- 0.16 s a field against 30 fps was the original's
## **epoch bug**, not its design.
func _pacing(h: TestHarness) -> void:
	h.equal("pacing.frames_per_field", SliceMain.FRAMES_PER_FIELD, 6,
		"aExecuteMove divides the step by six and loops six times")
	var derived: float = float(SliceMain.FRAMES_PER_FIELD) \
		/ CharismaState.FRAMES_PER_SECOND
	h.check("pacing.derived",
		absf(SliceMain.WALK_SECONDS_PER_STEP - derived) < 0.000001,
		"%.4f s a field, six frames at %.0f fps"
			% [SliceMain.WALK_SECONDS_PER_STEP, CharismaState.FRAMES_PER_SECOND])

	# And the replay holds for the walk it started. A four-field move outlasts
	# `STEP_SECONDS`, and the next event's rebuild would cut it off half way.
	var events: Array[Dictionary] = [
		AIEvent.make("move", 1, 0, 0, 1, 1, 0, "").to_dict(),
		AIEvent.make("move", 2, 0, 0, 2, 2, 0, "").to_dict(),
	]
	for event: Dictionary in events:
		event["delta"] = {}
	var seen: Array[int] = [0]
	var playback: EventPlayback = EventPlayback.new()
	playback.play(events, func(event: Dictionary) -> float:
		if event.is_empty():
			return 0.0
		seen[0] += 1
		return 1.0 if seen[0] == 1 else 0.0)
	playback.advance(EventPlayback.STEP_SECONDS)
	h.equal("pacing.replay.first", seen[0], 1, "one event shown")
	playback.advance(0.5)
	h.equal("pacing.replay.waits", seen[0], 1,
		"half a second later the walk it asked a second for is still running")
	playback.advance(0.6)
	h.equal("pacing.replay.resumes", seen[0], 2,
		"and the next event follows once the walk is over")


## Which way a body faces, over all eight facings.
##
## This is the check that would have caught units walking backwards.  It is
## pure arithmetic over three things that already exist -- the facing table
## `docs/10` section 5.10, the step-to-facing table `aExecuteMove` confirmed
## natively twice, and the direction a Charisma model is authored facing --
## so it needs no cache and no body, and it fails on any convention but the
## one [method WorldSpace.charisma_yaw_basis] states.
func _facing(h: TestHarness) -> void:
	var steps: Dictionary[int, Vector2i] = {}
	for step: Vector2i in ExecuteMove.FACING_OF_STEP:
		steps[DictRead.as_int(ExecuteMove.FACING_OF_STEP[step])] = step
	h.equal("facing.table", steps.size(), UnitsView.FACING_ANGLES.size(),
		"eight facings, each reached by exactly one step")

	var wrong: PackedStringArray = PackedStringArray()
	var marker: PackedStringArray = PackedStringArray()
	var geometry: PackedStringArray = PackedStringArray()
	var units: UnitsView = UnitsView.new()
	var node: Node3D = Node3D.new()
	var body: CharismaBody = CharismaBody.new()
	node.add_child(body)
	units.add_child(node)
	for facing: int in range(UnitsView.FACING_ANGLES.size()):
		var step: Vector2i = steps[facing]
		# The step as a Godot direction: `cell_centre` sends map +y to -z.
		var want: Vector3 = Vector3(float(step.x), 0.0,
			-float(step.y)).normalized()
		var angle: int = UnitsView.FACING_ANGLES[facing]
		UnitsView.face(node, body, facing)
		var faces: Vector3 = (node.basis * body.basis
			* CharismaBody.AUTHORED_FORWARD).normalized()
		if faces.distance_to(want) > 0.0001:
			wrong.append("facing %d walks %s facing %s"
				% [facing, str(want), str(faces)])
		# And the node itself is left on the engine's own yaw, which is what
		# the ground marker under it is drawn with.
		if not node.basis.is_equal_approx(WorldSpace.yaw_basis(angle)):
			marker.append("facing %d" % facing)
		# The Eng3d half of the same table, and the half that fails on a wrong
		# sign: Eng3d geometry is authored along engine **+Y**, so an object
		# turned by this facing's own angle must point where the step goes.
		# The body's half above cannot catch that on its own -- it went on
		# agreeing while [method WorldSpace.yaw_basis] turned the wrong way,
		# because the correction it carries absorbed the error (docs/97 §47).
		var eng3d: Vector3 = (WorldSpace.yaw_basis(angle)
			* WorldSpace.to_godot(0, 1600, 0)).normalized()
		if eng3d.distance_to(want) > 0.0001:
			geometry.append("facing %d points %s, walks %s"
				% [facing, str(eng3d), str(want)])
	units.free()
	h.equal("facing.body_walks_forwards", ", ".join(wrong), "",
		"all eight facings, body forward against the step it takes")
	h.equal("facing.marker_keeps_engine_yaw", ", ".join(marker), "",
		"the node stays on docs/10 section 5.10's own angle")
	h.equal("facing.eng3d_forward_walks_forwards", ", ".join(geometry), "",
		"all eight facings, an object's +Y against the step it takes")


## The stride a movement clip carries, and that a walk takes it back out.
##
## A movement clip is authored walking: `P0_M0_000` moves its top-level bone
## one map field over its 20 frames, and 94 of the 99 pairings the selectors
## produce stride at all.  [method UnitsView.start_walk] moves the
## node itself, so a clip played untouched adds a second field per loop and the
## body slides out of its own square -- which is why [method CharismaBody.pose]
## takes `in_place`.  Both halves are asserted: that the stride is really there
## in the shipped data, and that cancelling it leaves nothing behind.
func _stride(h: TestHarness, cases: Array,
		models: Dictionary[String, CharismaModel],
		clips: Dictionary[String, CharismaClip]) -> void:
	var strides: int = 0
	var worst_cancelled: float = 0.0
	var worst_free: float = 0.0
	var largest: float = 0.0
	var name: String = ""
	for entry: Variant in cases:
		var kase: Dictionary = DictRead.as_dict(entry)
		var clip_name: String = DictRead.as_string(kase["animation"])
		if not clip_name.contains("_M0_"):
			continue
		var model: CharismaModel = _model(models,
			DictRead.as_string(kase["model"]))
		var clip: CharismaClip = _clip(clips, clip_name)
		if model == null or clip == null or clip.duration <= 0.0:
			continue
		var start: CharismaSkeleton = CharismaSkeleton.pose(model, clip, 0.0)
		var end: CharismaSkeleton = CharismaSkeleton.pose(model, clip,
			clip.duration)
		var travel: Vector2 = CharismaBody.stride(model, start, end)
		if travel.length() > largest:
			largest = travel.length()
			name = "%s/%s" % [DictRead.as_string(kase["model"]), clip_name]
		if travel.length() * CharismaBody.SKELETON_TO_WORLD <= 1000.0:
			continue
		strides += 1
		# Measured on what the body would actually draw. The probe stands in
		# for a mesh on the top-level bone -- half a biped's bones carry none,
		# and which node moves is not the point: every part of a body carries
		# its top-level bone's translation.
		var bone: String = CharismaBody.top_level_bone(model)
		var body: CharismaBody = CharismaBody.new()
		body._model = model
		var probe: MeshInstance3D = MeshInstance3D.new()
		body.add_child(probe)
		body._nodes[bone] = probe
		body.pose(clip, 0.0, true)
		var held: Vector3 = probe.position
		body.pose(clip, clip.duration, true)
		worst_cancelled = maxf(worst_cancelled,
			Vector2(probe.position.x - held.x,
				probe.position.z - held.z).length())
		body.pose(clip, 0.0, false)
		held = probe.position
		body.pose(clip, clip.duration, false)
		worst_free = maxf(worst_free,
			Vector2(probe.position.x - held.x,
				probe.position.z - held.z).length())
		body.free()
	h.check("stride.present", strides > 0,
		"%d movement pairing(s) walk more than 1000 world units; largest %s "
		% [strides, name]
		+ "at %.0f" % (largest * CharismaBody.SKELETON_TO_WORLD))
	h.check("stride.travels_when_played_raw", worst_free > 1.0,
		"a movement clip left alone carries the body %.2f m" % worst_free)
	h.check("stride.cancelled", worst_cancelled < 0.0001,
		"in place, the same clip moves it %.6f m" % worst_cancelled)


## What [CharismaState] plays and when it stops.
##
## The three rules that come from call sites rather than from the letters:
## `S` loops because it is what plays when nothing else does, `M` loops for as
## long as the walk lasts, and `F` plays **once** and halts at its `BREAK`
## note because `fcn.004055E0` registers a stop callback on that text.
func _state_machine(h: TestHarness, clips: Dictionary[String, CharismaClip]) -> void:
	# A clip with a BREAK note and one without, taken from what the cache has
	# rather than constructed, so the test is about shipped data.
	var with_break: CharismaClip = null
	var without: CharismaClip = null
	for clip_name: String in clips:
		var clip: CharismaClip = clips[clip_name]
		if clip == null:
			continue
		if clip.break_time() >= 0.0 and with_break == null:
			with_break = clip
		elif clip.break_time() < 0.0 and clip.duration > 0.0 and without == null:
			without = clip
	h.check("break_note_found", with_break != null,
		"" if with_break == null
			else "%s breaks at %.1f of %.1f"
				% [with_break.name, with_break.break_time(), with_break.duration])
	if with_break == null:
		return

	# A body is not needed to test the clock, and not having one also proves
	# the state machine tolerates a null body -- which is what a unit whose
	# type has no model gets.
	var state: CharismaState = CharismaState.create(null, without, without,
		with_break)
	h.equal("starts_idle", state.mode, CharismaState.Mode.IDLE)
	h.check("idle_is_not_busy", not state.is_busy(), "nothing to wait for")

	var length: float = state.fire()
	h.equal("fire_mode", state.mode, CharismaState.Mode.FIRE)
	h.check("fire_is_busy", state.is_busy(), "a one-shot is running")
	# docs/42 section 1.2 -- the `F` clip runs at speed 6.0, so the note at
	# 17..36 key units is reached in three to six frames, not in 0.85 s.
	var frames_to_break: int = ceili(with_break.break_time()
		/ CharismaState.SPEED_FIGHT)
	h.equal("fire_frames_to_break", state.frames_to_break(), frames_to_break,
		"%s breaks at %.1f: %d frame(s) at speed 6"
			% [with_break.name, with_break.break_time(), frames_to_break])
	h.check("fire_reports_frames_at_speed_6",
		absf(length - float(frames_to_break) / CharismaState.FRAMES_PER_SECOND)
			< 0.000001, "%.3f s to the note" % length)
	h.equal("fire_spin_frames", state.spin_frames(),
		int(with_break.duration / CharismaState.SPEED_FIGHT) / 3,
		"int(len / 6) / 3 -- a third of the clip's length in frames")

	# Advance to the note. It must have stopped, which is the whole
	# difference `BREAK` makes -- and it takes speed 6 into account.
	state.advance(float(frames_to_break) / CharismaState.FRAMES_PER_SECOND)
	h.check("fire_stops_at_break", not state.is_playing(),
		"halted at %.1f, %.1f short of the clip's %.1f"
			% [with_break.break_time(),
				with_break.duration - with_break.break_time(),
				with_break.duration])
	h.check("fire_is_at_break", state.is_at_break(), "stopped at the note")

	# **The pose is held for the shot.** The engine's routine is blocking
	# and the body is its until the resume (docs/42 section 4.9); a body
	# rested the frame its clip stopped snapped to idle frame 0.
	h.check("break_pose_is_held", state.is_busy(),
		"a frame past the note, the body is still the shot's")
	state.advance(1.0 / CharismaState.FRAMES_PER_SECOND)
	h.equal("break_pose_does_not_advance", state._time, with_break.break_time(),
		"the callback halts the animation at the note and leaves it there")
	h.check("break_pose_still_held", state.is_busy(),
		"and it is still held a frame later")

	# `aContCHAnimation` -- the clip runs on past the note to its end.
	var left: int = state.resume_past_break()
	h.equal("resume_reports_remaining_frames", left,
		ceili((with_break.duration - with_break.break_time())
			/ CharismaState.SPEED_FIGHT),
		"the frames from the note to the end at speed 6")
	h.check("resume_plays", state.is_playing(), "the clip advances again")
	state.advance(float(left) / CharismaState.FRAMES_PER_SECOND)
	h.check("resume_plays_out", not state.is_playing(),
		"and stops at its own end, %.1f" % with_break.duration)
	h.equal("resume_reaches_the_end", state._time, with_break.duration)
	h.check("resume_still_held", state.is_busy(),
		"held until the routine rests it")
	state.rest()
	h.check("rest_releases", not state.is_busy(), "the shot is over")
	h.equal("rests_after_fire", state.mode, CharismaState.Mode.IDLE)

	# **One shot may play a clip the unit's weapon did not name.** The
	# close-combat swap is live while `aPlayFightAnimation` runs
	# (`0x0046C186`, docs/21 section 6), so a stab plays the bayonet's `F1`
	# and the body is back on the gun's clip the moment the shot rests.
	state.use_shot_clip(without)
	h.equal("shot_clip_overrides", state.fire_clip(), without)
	h.equal("shot_clip_measures_the_override", state.spin_frames(),
		int(without.duration / CharismaState.SPEED_FIGHT) / 3,
		"the stage is sized from the clip that will play")
	var _override_length: float = state.fire()
	h.equal("shot_clip_is_the_one_playing", state._clip, without)
	state.rest()
	h.equal("shot_clip_is_dropped_at_rest", state.fire_clip(), with_break,
		"the swap lasts one shot in the engine and one shot here")
	# **And the override survives a rebuild.** A stab whose victim dies frees
	# every node mid-shot; the fresh state knows only the gun's `F`, so the
	# override's name has to come back through the lookup and be set as the
	# override again -- or the stabber is in its bind pose for the frame the
	# blood appears in, with the resume answering nothing.
	state.use_shot_clip(without)
	var _stab: float = state.fire()
	state.advance(float(state.frames_to_break())
		/ CharismaState.FRAMES_PER_SECOND)
	var mid_stab: Dictionary = state.playback()
	var rebuilt: CharismaState = CharismaState.create(null, with_break,
		with_break, with_break)
	h.check("shot_clip_is_lost_without_a_lookup", not rebuilt.resume(mid_stab),
		"the gun's clip is not the one the save names")
	rebuilt.clip_lookup = func(name: String) -> CharismaClip:
		return without if name == without.name else null
	h.check("shot_clip_resumes_through_the_lookup", rebuilt.resume(mid_stab))
	h.equal("shot_clip_resumed_as_the_override",
		[rebuilt._clip, rebuilt.fire_clip(), rebuilt.mode, rebuilt.is_busy()],
		[without, without, CharismaState.Mode.FIRE, true])
	rebuilt.rest()
	h.equal("shot_clip_resumed_still_drops_at_rest", rebuilt.fire_clip(),
		with_break)
	state.rest()
	# A **set** override of nothing is an answer, not a fallback: the selector
	# names no clip for that weapon, and the shot then has none.
	state.use_shot_clip(null)
	h.equal("shot_clip_may_be_nothing", state.fire_clip(), null)
	h.equal("shot_clip_nothing_measures_zero", state.frames_to_break(), 0)
	state.rest()

	# **A fire clip with no `BREAK` note.** Four of the 33 shipped `F` clips
	# have none, so running out is a real end and not a safety net -- and it is
	# the only case that tests "F plays once": with a note, the note stops it
	# first and a looping one-shot would pass unnoticed.
	var once: CharismaState = CharismaState.create(null, without, without,
		without)
	var once_length: float = once.fire()
	once.advance((without.duration / CharismaState.SPEED_FIGHT + 1.0)
		/ CharismaState.FRAMES_PER_SECOND)
	h.check("fire_without_break_plays_out", not once.is_playing(),
		"%s has no BREAK and ends at its own %.1f"
			% [without.name, without.duration])
	h.check("fire_without_break_holds", once.is_busy(),
		"and is the shot's until it is rested, like a clip with a note")
	h.equal("fire_without_break_has_nothing_to_resume",
		once.resume_past_break(), 0, "it ran to its end already")
	once.rest()
	h.check("fire_without_break_stops", not once.is_busy(),
		"%s has no BREAK and ends at its own %.1f"
			% [without.name, without.duration])
	h.check("fire_without_break_length",
		absf(once_length - float(ceili(without.duration
			/ CharismaState.SPEED_FIGHT)) / CharismaState.FRAMES_PER_SECOND)
			< 0.000001,
		"a clip with no note reports its whole length at speed 6, %.3f s"
			% once_length)

	# **A type with no `F` clip at all** -- seven of the shipped ones (docs/40
	# section 7.2.1: Spider, Dec'Ther, Norc'Yn, Bea'Ther, Bea'Coo and types 62
	# and 63). `fire()` used to leave the state running with no clip, so
	# `advance()` answered "still running" for ever and the body never came
	# back to its idle. There is nothing to wait for and the length says so.
	var unarmed: CharismaState = CharismaState.create(null, without, without,
		null)
	var nothing: float = unarmed.fire()
	h.equal("null_fire_length", nothing, 0.0, "no clip, no wait")
	h.check("null_fire_is_not_busy", not unarmed.is_busy(),
		"a body with no `F` is free from the first frame")
	h.check("null_fire_does_not_spin", not unarmed.advance(1.0),
		"and `advance` agrees with `is_busy` about it")

	# An absent clip is normal -- nine unit types have one, and two have no
	# clip at all. It must hold, not crash and not spin.
	var bare: CharismaState = CharismaState.create(null, null, null, null)
	bare.fire()
	bare.advance(1.0)
	bare.walk()
	bare.advance(1.0)
	h.check("null_clips_survive", true,
		"a type with no clip holds its bind pose")

	# docs/42 section 6 -- the idle is a scheduler's, not a loop's: a fresh
	# body holds its bind pose, a started `S` plays **once** at speed 1.5
	# (two thirds of its length in frames), holds its last frame, and the
	# free snaps it back to bind. `rest()` after a shot is the bind pose too.
	var idle: CharismaState = CharismaState.create(null, without, without,
		with_break)
	h.check("idle_starts_in_bind", not idle.is_idling() and not idle.is_playing(),
		"no clip attached until a slot starts one")
	var idle_length: float = idle.start_idle(without)
	h.equal("idle_start_reports_length", idle_length, without.duration,
		"the countdown the slot stores is the clip's length")
	h.check("idle_plays_once", idle.is_playing() and idle.is_idling(), "")
	var frame: float = 1.0 / CharismaState.FRAMES_PER_SECOND
	var half: int = ceili(without.duration / CharismaState.SPEED_IDLE / 2.0)
	for _i: int in range(half):
		idle.advance(frame)
	h.check("idle_advances_1_5_a_frame",
		absf(idle._time - minf(float(half) * CharismaState.SPEED_IDLE,
			without.duration)) < 0.001,
		"%.1f key units after %d frames" % [idle._time, half])
	for _i: int in range(ceili(without.duration / CharismaState.SPEED_IDLE) + 2):
		idle.advance(frame)
	h.check("idle_holds_its_last_frame",
		not idle.is_playing() and idle.is_idling()
			and absf(idle._time - without.duration) < 0.001,
		"finished at %.1f and still attached" % idle._time)
	idle.detach_idle()
	h.check("idle_free_snaps_to_bind", not idle.is_idling(),
		"aFreeCHAnimation: the bind pose on the next step")
	idle.fire()
	idle.rest()
	h.check("rest_is_the_bind_pose", not idle.is_idling() and not idle.is_playing(),
		"aStopCHAnimation detaches the clip; no loop takes over")


func _strings(value: Variant) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for item: Variant in DictRead.as_array(value):
		out.append(DictRead.as_string(item))
	return out


func _model(cache: Dictionary[String, CharismaModel],
		model_name: String) -> CharismaModel:
	if cache.has(model_name):
		return cache[model_name]
	var document: Dictionary = _read("models/%s.json" % model_name)
	var model: CharismaModel = null if document.is_empty() \
		else CharismaModel.from_document(document)
	cache[model_name] = model
	return model


func _clip(cache: Dictionary[String, CharismaClip],
		clip_name: String) -> CharismaClip:
	if cache.has(clip_name):
		return cache[clip_name]
	var document: Dictionary = _read("animations/%s.json" % clip_name)
	var clip: CharismaClip = null if document.is_empty() \
		else CharismaClip.from_document(document)
	cache[clip_name] = clip
	return clip


## Read one document out of the published cache.
##
## The fixture covers every pairing the selectors can produce, but the cache
## only carries the closure of the converted missions -- so a pair that is not
## there is skipped, not a failure. What must not happen is the reverse: a
## cache entry the suite fails to load, which `pairs` and `joints` would catch.
func _read(relative: String) -> Dictionary:
	# Through [CacheFixture] rather than [method CacheLoader.locate]: the
	# cache is found and checked once for the whole run there, and this reads
	# two hundred documents.
	var path: String = CacheFixture.cache_dir() + "/" + relative
	if not FileAccess.file_exists(path):
		return {}
	return CacheLoader.read_json(path)


## One shot, end to end, at the level the game drives: turn the body, play the
## clip, hold the struck pose, and come back to the idle.
##
## **The defect this pins.** [method UnitsView.animate] used to rest the body on
## the frame the `BREAK` note stopped the clip, so the pose the engine holds was
## thrown away as soon as it was struck and a shot read as nothing having
## happened. The second half is the type with no `F` clip, which the same edit
## covers: it is never busy for a frame, so an edge test never returned it to
## its idle and it stayed in `FIRE` for the rest of the mission.
func _shooting(h: TestHarness, clips: Dictionary[String, CharismaClip]) -> void:
	var with_break: CharismaClip = null
	var without: CharismaClip = null
	for clip_name: String in clips:
		var clip: CharismaClip = clips[clip_name]
		if clip == null:
			continue
		if clip.break_time() >= 0.0 and with_break == null:
			with_break = clip
		elif clip.break_time() < 0.0 and clip.duration > 0.0 and without == null:
			without = clip
	var loaded: Dictionary = CacheFixture.load_mission("_C_140")
	if with_break == null or without == null or loaded.is_empty():
		h.check("shot.fixture", false, "no clips, or no _C_140 in the cache")
		return
	var world: World = loaded["world"]
	var slot: int = -1
	for candidate: int in world.unit_slots():
		var view: Dictionary = world.unit_view(candidate)
		if not view.is_empty() and DictRead.as_int(view["player"]) == 0:
			slot = candidate
			break
	if slot < 0:
		h.check("shot.unit", false, "no player unit on _C_140")
		return

	var units: UnitsView = UnitsView.new()
	units.shown_ref = world
	var node: Node3D = Node3D.new()
	node.name = "unit_%d" % slot
	units.add_child(node)
	units.states[slot] = CharismaState.create(null, without, without, with_break)

	# A target four fields east of the shooter: far enough that the neighbour
	# step table [method UnitsView._facing_of] reads would not answer at all,
	# which is why the turn goes through `Combat.direction` instead.
	var view: Dictionary = world.unit_view(slot)
	var x: int = DictRead.as_int(view["x"])
	var y: int = DictRead.as_int(view["y"])
	var step: int = 4 if x + 4 < world.resource.width else -4
	var length: float = units.fire(slot, x + step, y)
	h.equal("shot.mode", units.states[slot].mode, CharismaState.Mode.FIRE,
		"the body is playing its combat clip")
	h.check("shot.length", length > 0.0,
		"%.3f s of clip and held pose" % length)
	var facing: int = Combat.direction(x, y, x + step, y)
	h.check("shot.faces_the_target",
		node.basis.is_equal_approx(WorldSpace.yaw_basis(
			UnitsView.FACING_ANGLES[facing])),
		"turned to facing %d, four fields away" % facing)
	_aimed_body(h, world, slot, x, y, step)

	# Driven the way `_process` drives it: fixed steps, and the body is not
	# free until the whole reported length has passed.
	var elapsed: float = 0.0
	var tick: float = 1.0 / CharismaState.FRAMES_PER_SECOND
	while elapsed < length - tick:
		units.animate(tick, world)
		elapsed += tick
		if units.states[slot].mode != CharismaState.Mode.FIRE:
			break
	h.check("shot.holds_for_its_length",
		units.states[slot].mode == CharismaState.Mode.FIRE,
		"%.3f s in, the body is still the shot's" % elapsed)
	for _i: int in range(3):
		units.animate(tick, world)
		elapsed += tick
	# The body is the shot's until the routine rests it (docs/42 section
	# 4.9): the note holds the pose, nothing on a timer takes it away.
	h.equal("shot.held_past_the_note", units.states[slot].mode,
		CharismaState.Mode.FIRE,
		"%.3f s in, the pose is still the shot's" % elapsed)
	units.rest(slot)
	h.equal("shot.returns_to_the_idle", units.states[slot].mode,
		CharismaState.Mode.IDLE,
		"rested by the shot's end -- which is what plays when nothing else does")

	# The type with no `F`: nothing to wait for, and back to the idle on the
	# very next frame rather than never.
	units.states[slot] = CharismaState.create(null, without, without, null)
	h.equal("shot.null_clip_length", units.fire(slot, x + step, y), 0.0,
		"a type with no combat clip asks for no time at all")
	h.check("shot.null_clip_is_not_busy", not units.any_busy(),
		"and nothing is waiting on it")
	units.animate(tick, world)
	h.equal("shot.null_clip_returns_to_the_idle", units.states[slot].mode,
		CharismaState.Mode.IDLE,
		"the body a missing clip left in FIRE for ever comes back")
	# **The aim record's lifetime.** An aim that outlived its clip would leave
	# the unit idling turned off its octant.
	units.states[slot] = CharismaState.create(null, without, without, with_break)
	var _held: float = units.fire(slot, x + step, y + 1)
	h.check("shot.aim_is_raised", units.aim_count() == 1
		and units.aim_mode_of(slot) != AttackAim.MODE_NONE,
		"mode %s at (%d, %d) -> (%d, %d)"
			% [units.aim_mode_of(slot), x, y, x + step, y + 1])
	units.rest(slot)
	h.equal("shot.rest_drops_the_aim", units.aim_count(), 0,
		"the shot's end takes the aim with it")
	units.states[slot] = CharismaState.create(null, without, without, null)
	var _none: float = units.fire(slot, x + step, y + 1)
	units.animate(tick, world)
	h.equal("shot.the_null_clip_drops_it_too", units.aim_count(), 0,
		"a type with no combat clip rests itself, and clears with it")
	units.free()


## The walk: a body between two cells while it runs, and **on** its last cell
## when it stops.
##
## The second half is why this exists. `finish_walks` at first only called
## `rest()` on the state and never touched the node, so a finished walk left
## the body wherever the previous interpolated frame put it -- short of its
## destination. For the player that off-centre idle sits there until the next
## command; for `EventPlayback.skip()` it strands bodies between cells, which is
## exactly the state `skip()` promises cannot happen. Nothing else in the
## suite looks at a unit node's position.
func _walking(h: TestHarness) -> void:
	var loaded: Dictionary = CacheFixture.load_mission("_C_140")
	if loaded.is_empty():
		h.check("walk.mission", false, "_C_140 is not in the cache")
		return
	var world: World = loaded["world"]
	var slot: int = -1
	for candidate: int in world.unit_slots():
		var view: Dictionary = world.unit_view(candidate)
		if not view.is_empty() and DictRead.as_int(view["player"]) == 0:
			slot = candidate
			break
	if slot < 0:
		h.check("walk.unit", false, "no player unit on _C_140")
		return

	var units: UnitsView = UnitsView.new()
	units.name = "unit_%d_holder" % slot
	var node: Node3D = Node3D.new()
	node.name = "unit_%d" % slot
	units.add_child(node)

	# Three cells in a row from the unit's own, which is somewhere standable.
	# The step is chosen to stay in the row: `+1` on a cell index is `+1` in x
	# only while x stays below the width, and past it the index wraps onto the
	# next row -- which the first version of this test did, landing the body a
	# full map width away and blaming the code.
	var view: Dictionary = world.unit_view(slot)
	var x: int = DictRead.as_int(view["x"])
	var y: int = DictRead.as_int(view["y"])
	var width: int = world.resource.width
	var step: int = 1 if x + 2 < width else -1
	var cells: PackedInt32Array = PackedInt32Array([
		y * width + x, y * width + x + step, y * width + x + step * 2])
	var last: Vector3 = WorldSpace.cell_centre(x + step * 2, y,
		world.state.height_at(cells[2]))

	# The node starts **on its first cell**. Leaving it at the origin made
	# `walk.moves` pass for free -- the origin is metres from any cell centre,
	# so "it is not where it started" was true before the walk ran at all.
	var first: Vector3 = WorldSpace.cell_centre(x, y,
		world.state.height_at(cells[0]))
	node.position = first
	units.shown_ref = world
	node.position = Vector3(99.0, 99.0, 99.0)
	units.start_walk(slot, cells, width, 1.0)
	h.check("walk.started", units.is_walking(), "three cells over one second")
	# **On its first cell before a single frame is drawn.** `_advance_walk`
	# writes the position on the frame *after* the walk starts, so the body was
	# left wherever the rebuild put it for one rendered frame -- and for the
	# computer's replay that is where the unit stands at the end of the whole
	# turn, which made an alien appear at its destination and then walk to it.
	h.check("walk.starts_on_its_first_cell",
		node.position.distance_to(first) < 0.001,
		"%.3f m from the source centre" % node.position.distance_to(first))
	units.animate(0.5, world)
	var midway: Vector3 = node.position
	h.check("walk.moves", midway.distance_to(first) > 0.1,
		"half way along, the body has left its first cell")
	h.check("walk.not_arrived", midway.distance_to(last) > 0.1,
		"and has not reached the last one")

	units.finish_walks(world)
	h.check("walk.stopped", not units.is_walking(), "the walk is over")
	h.check("walk.lands_on_the_last_cell",
		node.position.distance_to(last) < 0.001,
		"%.3f m from the destination centre" % node.position.distance_to(last))
	units.free()


## `PC_011.cho` has a part with **no name at all**, and it must still build.
##
## Part 2 of that model is authored with an empty name and the mesh `PC_011_`;
## Godot refuses an empty node name outright (`Condition "p_name.is_empty()"
## is true`), so the body used to be built with an engine error printed for it
## and the mesh left unnamed. Unit type 61 selects this model and `_C_118` is
## the one shipped mission that places one, so `[`/`]` or *Instant Action*
## reaches it.
func _unnamed_part(h: TestHarness) -> void:
	var cache_dir: String = CacheFixture.cache_dir()
	var document: Dictionary = CacheFixture.read_json(
		"%s/models/PC_011.json" % cache_dir)
	if document.is_empty():
		h.check("unnamed.model_present", false,
			"no PC_011: " + CacheFixture.missing_hint())
		return
	var model: CharismaModel = CharismaModel.from_document(document)
	var empty: int = 0
	for bone: String in model.bones:
		if bone.is_empty():
			empty += 1
	h.equal("unnamed.the_shipped_model_has_one", empty, 1,
		"authored data, not a converter defect")

	var library: CharismaLibrary = CharismaLibrary.open(cache_dir,
		CacheFixture.texture_index("A00"), "_C_118")
	var body: CharismaBody = CharismaBody.create(model, library)
	if body == null:
		h.check("unnamed.body_builds", false,
			"no mesh for PC_011 in this cache")
		return
	var blank: PackedStringArray = PackedStringArray()
	for child: Node in body.get_children():
		if String(child.name).is_empty():
			blank.append("(empty)")
	h.equal("unnamed.no_node_is_unnamed", blank, PackedStringArray(),
		"an unnamed part takes a positional name and is still drawn")
	h.check("unnamed.the_part_is_still_drawn",
		body.get_child_count() >= empty,
		"%d node(s) built" % body.get_child_count())
	body.free()


## The `--hd` model override ([HdModels]): a good record replaces every part's
## mesh on the same nodes; each kind of bad record is refused by name; an
## inactive or refused override leaves the 1997 body exactly as it was.
func _hd_models(h: TestHarness) -> void:
	var cache_dir: String = CacheFixture.cache_dir()
	var document: Dictionary = CacheFixture.read_json(
		"%s/models/P0_000.json" % cache_dir)
	if document.is_empty():
		h.check("hd_models.model_present", false,
			"no P0_000: " + CacheFixture.missing_hint())
		return
	var model: CharismaModel = CharismaModel.from_document(document)
	var library: CharismaLibrary = CharismaLibrary.open(cache_dir,
		CacheFixture.texture_index("A00"), "_C_158")
	var plain: CharismaBody = CharismaBody.create(model, library)
	if plain == null or not plain.has_part("M"):
		h.check("hd_models.body_builds", false, "no P0_000 mesh with an M part")
		if plain != null:
			plain.free()
		return
	var names: PackedStringArray = PackedStringArray()
	for child: Node in plain.get_children():
		names.append(String(child.name))
	var root: String = "user://test_hd_models"
	var at: String = root + "/P0_000"
	var _made: Error = DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(at))
	var written: PackedStringArray = PackedStringArray()
	for map: String in ["albedo", "orm", "normal"]:
		var image: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
		image.fill(Color(0.5, 0.5, 1.0))
		h.equal("hd_models.fixture_" + map, image.save_png(
			"%s/%s.png" % [at, map]), OK)
		written.append("%s/%s.png" % [at, map])
	# Every part but the muzzle marker, then the same plus one the body lacks.
	var parts: PackedStringArray = names.duplicate()
	parts.remove_at(parts.find("M"))
	h.equal("hd_models.fixture_glb", _write_parts(at + "/parts.glb", parts), OK)
	var extra: PackedStringArray = parts.duplicate()
	extra.append("Tail")
	h.equal("hd_models.fixture_extra", _write_parts(at + "/extra.glb", extra), OK)
	h.equal("hd_models.fixture_moved", _write_parts(at + "/moved.glb", parts,
		"Kopf"), OK)
	h.equal("hd_models.fixture_turned", _write_parts(at + "/turned.glb", parts,
		"", true), OK)
	written.append_array(PackedStringArray([at + "/parts.glb",
		at + "/extra.glb", at + "/moved.glb", at + "/turned.glb",
		at + "/" + HdModels.RECORD_NAME]))
	var good: Dictionary = {"schema": HdModels.SCHEMA, "model": "P0_000",
		"source": "test_charisma.gd", "meshes": "parts.glb", "hidden": ["M"],
		"textures": {"albedo": "albedo.png", "orm": "orm.png",
			"normal": "normal.png"}}

	var accepted: Dictionary = _hd_record(at, good, names)
	var meshes: Dictionary = DictRead.as_dict(accepted.get("meshes", {}))
	h.equal("hd_models.accepted", [accepted["problems"], meshes.size(),
		meshes.get("M", 0) == null], [PackedStringArray(), names.size(), true],
		"every part, the muzzle marker drawn as nothing")
	var material: ShaderMaterial = null
	if accepted.get("material") is ShaderMaterial:
		material = accepted["material"]
	h.check("hd_models.material_carries_the_maps", material != null
		and material.shader != null
		and material.get_shader_parameter(&"albedo_map") is Texture2D
		and material.get_shader_parameter(&"normal_map") is Texture2D
		and material.get_shader_parameter(&"orm_map") is Texture2D)
	# Sprint 49c: the painted material is opt-in per record (`xxi_paint`), absent means off.
	h.check("hd_models.paint_absent_is_off", material != null
		and is_same(material.get_meta(HdModels.PAINT_META, false), false))
	for asked: bool in [true, false]:
		var opted: Dictionary = good.duplicate(true)
		opted[HdModels.PAINT_FIELD] = asked
		var answer_opted: Dictionary = _hd_record(at, opted, names)
		var opted_material: ShaderMaterial = null
		if answer_opted.get("material") is ShaderMaterial:
			opted_material = answer_opted["material"]
		h.check("hd_models.paint_%s" % ("on" if asked else "off"), opted_material != null
			and is_same(opted_material.get_meta(HdModels.PAINT_META, false), asked))

	# Each refusal names what is wrong.
	var refusals: Array = [
		["not_json", null, "does not parse"],
		["schema", {"schema": "xxi.hd_model/0"}, "schema"],
		["model", {"model": "P0_001"}, "the folder is P0_000"],
		["source", {"source": ""}, "no source"],
		["meshes_missing", {"meshes": "gone.glb"}, "meshes: no file gone.glb"],
		["albedo", {"textures": {"orm": "orm.png", "normal": "normal.png"}},
			"textures.albedo is not named"],
		["normal_file", {"textures": {"albedo": "albedo.png", "orm": "orm.png",
			"normal": "gone.png"}}, "textures.normal: no file gone.png"],
		["size", {"max_texture_size": 7}, "max_texture_size"],
		["part_missing", {"hidden": []}, "has no part M"],
		["hidden_unknown", {"hidden": ["M", "Nope"]}, "hidden names 'Nope'"],
		["hidden_twice", {"hidden": ["M", "Kopf"]}, "Kopf is both hidden"],
		["part_extra", {"meshes": "extra.glb"}, "a part Tail the body does not draw"],
		["part_moved", {"meshes": "moved.glb"}, "part Kopf carries a node transform"],
		["root_turned", {"meshes": "turned.glb"}, "carries a node transform"],
		# Wrong JSON types are refused, never narrowed.
		["textures_type", {"textures": "albedo.png"}, "textures.albedo is not named"],
		["meshes_type", {"meshes": 3}, "meshes is not named"],
		["hidden_type", {"hidden": "M"}, "hidden is not a list"],
		["hidden_entry", {"hidden": ["M", 4]}, "hidden names '4"],
		["size_fraction", {"max_texture_size": 2048.5}, "max_texture_size"],
		["size_text", {"max_texture_size": "2048"}, "max_texture_size"],
		["paint_type", {"xxi_paint": 1}, "xxi_paint is not true or false"],
		["stand_ins_type", {"xxi_stand_ins": "yes"}, "xxi_stand_ins is not true or false"],
		["light_meshes_type", {"xxi_light_meshes": 1}, "xxi_light_meshes is not true, false or a file name"],
		# Sprint 59: a prebuilt light-mesh file and the unit rule.
		["light_file_missing", {"xxi_light_meshes": "gone.glb"}, "xxi_light_meshes: no file gone.glb"],
		["units_type", {"xxi_units": {"type": 23}}, "xxi_units is not a non-empty list"],
		["units_empty", {"xxi_units": []}, "xxi_units is not a non-empty list"],
		["units_entry", {"xxi_units": [23]}, "is not an object with type or name"],
		["units_blank", {"xxi_units": [{}]}, "is not an object with type or name"],
		["units_key", {"xxi_units": [{"slot": 2}]}, "xxi_units: unknown key slot"],
		["units_fraction", {"xxi_units": [{"type": 23.5}]}, "type 23.5 is not a whole number"],
		["units_negative", {"xxi_units": [{"type": -1}]}, "is not a whole number"],
		["units_huge", {"xxi_units": [{"type": 1e30}]}, "is not a whole number"],
		["units_text", {"xxi_units": [{"type": "23"}]}, "type 23 is not a whole number"],
		["units_name", {"xxi_units": [{"name": ""}]}, "name  is not a non-empty string"],
	]
	for refusal: Array in refusals:
		var record: Variant = null
		if refusal[1] != null:
			var changed: Dictionary = good.duplicate(true)
			changed.merge(DictRead.as_dict(refusal[1]), true)
			record = changed
		var answer: Dictionary = _hd_record(at, record, names)
		var problems: PackedStringArray = answer["problems"]
		var want: String = DictRead.as_string(refusal[2])
		h.check("hd_models.refused_" + DictRead.as_string(refusal[0]),
			"; ".join(problems).contains(want) and not answer.has("meshes"),
			"%s: %s" % [want, "; ".join(problems)])

	# Through the body: inactive, active, refused.
	var _good: Dictionary = _hd_record(at, good, names)
	var models: HdModels = HdModels.open(root)
	var off: CharismaBody = CharismaBody.create(model, library, models)
	models.active = true
	var on: CharismaBody = CharismaBody.create(model, library, models)
	var same_meshes: bool = true
	var replaced: bool = true
	for child: Node in plain.get_children():
		var a: MeshInstance3D = child as MeshInstance3D
		var b: MeshInstance3D = off.get_node(NodePath(child.name)) as MeshInstance3D
		var c: MeshInstance3D = on.get_node(NodePath(child.name)) as MeshInstance3D
		same_meshes = same_meshes and b.mesh == a.mesh \
			and b.layers == SunShadow.BODY_LAYER and b.material_override == null
		replaced = replaced and c.mesh != a.mesh \
			and c.layers == HdModels.LAYER and c.material_override is ShaderMaterial
	h.check("hd_models.inactive_is_the_1997_body", same_meshes)
	h.check("hd_models.active_replaces_every_part", replaced)
	plain.pose(null, 0.0)
	on.pose(null, 0.0)
	h.equal("hd_models.same_pivots", [on.part_position("M"),
		on.part_position("Kopf")], [plain.part_position("M"),
		plain.part_position("Kopf")], "same nodes, same pose, same muzzle")
	var bad: Dictionary = good.duplicate(true)
	bad["meshes"] = "extra.glb"
	var _bad: Dictionary = _hd_record(at, bad, names)
	var refused_models: HdModels = HdModels.open(root)
	refused_models.active = true
	var fallback: CharismaBody = CharismaBody.create(model, library,
		refused_models)
	var kopf: MeshInstance3D = fallback.get_node(^"Kopf") as MeshInstance3D
	h.check("hd_models.refused_draws_the_1997_body",
		kopf.mesh == library.mesh(model.mesh_of("Kopf"))
		and kopf.layers == SunShadow.BODY_LAYER)
	h.equal("hd_models.folder", [
		HdModels.folder(PackedStringArray([HdModels.MODELS_ARG + root]), ""),
		HdModels.folder(PackedStringArray([HdModels.MODELS_ARG + root]), "/h"),
		HdModels.folder(PackedStringArray(), "user://no_such_hd")],
		["", root, ""], "nothing without --hd; --hd-models picks the folder")
	# Sprint 56: the stand-ins and the light meshes are opt-in per record, each on its own; the good record asks
	# for neither, so the body is the plain replacement (and the fixture's boxes would gain nothing anyway).
	var opted_in: Dictionary = good.duplicate(true)
	opted_in[HdModels.STAND_IN_FIELD] = true
	opted_in[HdModels.LIGHT_FIELD] = true
	var both_asked: Dictionary = _hd_record(at, opted_in, names)
	h.equal("hd_models.stand_ins_opt_in", [DictRead.as_bool(_good.get("stand_ins", true)),
		DictRead.as_bool(_good.get("light_meshes", true)), DictRead.as_bool(both_asked.get("stand_ins", false)),
		DictRead.as_bool(both_asked.get("light_meshes", false))], [false, false, true, true])
	# The gate in replacement(): which kinds are built ([light, shadow]) for a record and the `--xxi-off=` names.
	var gates: Array = []
	var shadow_only: Dictionary = good.duplicate(true)
	shadow_only[HdModels.STAND_IN_FIELD] = true
	var off_light: String = XxiLighting.OFF_ARG + HdModels.OFF_LIGHT_MESH
	var off_both: String = off_light + "," + HdModels.OFF_SHADOW_PROXY
	for case: Array in [[opted_in, ""], [opted_in, off_light], [opted_in, off_both], [shadow_only, ""], [good, ""]]:
		var _written: Dictionary = _hd_record(at, case[0], names)
		var case_args: PackedStringArray = PackedStringArray()
		if not DictRead.as_string(case[1]).is_empty():
			case_args.append(DictRead.as_string(case[1]))
		var gated: HdModels = HdModels.open(root, case_args)
		gated.active = true
		var answer_gated: Dictionary = gated.replacement("P0_000", names)
		gates.append([answer_gated.has("light"), answer_gated.has("shadow")])
	h.equal("hd_models.stand_ins_gate", gates, [[true, true], [false, true], [false, false], [false, true],
		[false, false]], "both asked; light off; both off; stand-ins only asked; neither asked")
	var _rewritten: Dictionary = _hd_record(at, good, names)
	h.check("hd_models.boxes_get_no_stand_in", not on.has_light_meshes()
		and (on.get_node(^"Kopf") as MeshInstance3D).get_child_count() == 0)
	_hd_stand_ins(h, model, library, material)
	written.append_array(_hd_units(h, at, root, model, library, names, good))
	written.append_array(_hd_prebuilt(h, at, root, names, good))
	written.append_array(_hd_capped(h, at, root, names, good))
	written.append_array(_hd_capped_refused(h, at, root, names, good))
	_hd_capped_uv(h)
	_hd_preload_off(h, root)
	written.append_array(_hd_shared(h, at, root, names, good))
	_hd_follow(h, model, library, material)
	written.append_array(_hd_skinned(h, at, root, model, library, plain, names,
		good))
	for body: CharismaBody in [plain, off, on, fallback]:
		body.free()
	written.append_array(PackedStringArray([at, root]))
	for path: String in written:
		var _removed: Error = DirAccess.remove_absolute(
			ProjectSettings.globalize_path(path))


## Sprint 56: a replaced part's light mesh and shadow stand-in ([method HdModels.stand_ins]) -- fewer triangles
## over the part's own vertices, a positions-only stand-in, nothing for a part with nothing to gain, nothing when
## both are left out -- and a body's use of them: the stand-in drawn shadows-only under its part, which casts none;
## the light mesh swapped in and back; the switch's hysteresis; the `--xxi-off=` names.
func _hd_stand_ins(h: TestHarness, model: CharismaModel, library: CharismaLibrary,
		material: Material) -> void:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radial_segments = 96
	sphere.rings = 48
	var dense: ArrayMesh = ArrayMesh.new()
	dense.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sphere.get_mesh_arrays())
	var full: int = HdModels.triangles_of(dense)
	var light: ArrayMesh = HdModels.light_mesh(dense)
	var shadow: ArrayMesh = HdModels.shadow_mesh(dense)
	var full_points: Dictionary[Vector3, bool] = {}
	var dense_points: PackedVector3Array = dense.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for point: Vector3 in dense_points:
		full_points[point] = true
	var own_points: bool = light != null
	if light != null:
		var light_points: PackedVector3Array = light.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point: Vector3 in light_points:
			own_points = own_points and full_points.has(point)
	h.check("hd_models.light_mesh", light != null and HdModels.triangles_of(light) < full
		and own_points and dense.get_aabb().grow(0.001).encloses(light.get_aabb())
		and light.get_aabb().size.length() > 0.9 * dense.get_aabb().size.length(),
		"fewer triangles over the part's own vertices, about the same box")
	var bare: bool = shadow != null
	if shadow != null:
		var arrays: Array = shadow.surface_get_arrays(0)
		for kind: int in Mesh.ARRAY_MAX:
			var wanted: bool = kind == Mesh.ARRAY_VERTEX or kind == Mesh.ARRAY_INDEX
			bare = bare and (arrays[kind] != null) == wanted
	h.check("hd_models.shadow_mesh", bare and HdModels.triangles_of(shadow) < full,
		"positions and indices only, fewer triangles")
	var box: ArrayMesh = ArrayMesh.new()
	box.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	h.check("hd_models.nothing_to_gain", HdModels.light_mesh(box) == null
		and HdModels.shadow_mesh(box) == null)
	var parts: Dictionary[String, Mesh] = {"Kopf": dense, "M": null}
	var both: Dictionary = HdModels.stand_ins(parts, true, true)
	var none: Dictionary = HdModels.stand_ins(parts, false, false)
	h.equal("hd_models.stand_ins", [DictRead.as_dict(both["light"]).keys(),
		DictRead.as_dict(both["shadow"]).keys(), none.has("light"), none.has("shadow")],
		[["Kopf"], ["Kopf"], false, false], "the meshed part only; nothing when both are off")
	var off: HdModels = HdModels.open("user://no_such_models", PackedStringArray([
		XxiLighting.OFF_ARG + HdModels.OFF_LIGHT_MESH + "," + HdModels.OFF_SHADOW_PROXY]))
	h.equal("hd_models.off_names", [XxiLighting.OFF_PARTS.has(HdModels.OFF_LIGHT_MESH),
		XxiLighting.OFF_PARTS.has(HdModels.OFF_SHADOW_PROXY), off._off],
		[true, true, PackedStringArray([HdModels.OFF_LIGHT_MESH, HdModels.OFF_SHADOW_PROXY])])
	h.equal("hd_models.light_wanted", [HdModels.light_wanted(100.0, false),
		HdModels.light_wanted(HdModels.LIGHT_BELOW + 1.0, false),
		HdModels.light_wanted(HdModels.LIGHT_BELOW + 1.0, true),
		HdModels.light_wanted(HdModels.FULL_ABOVE + 1.0, true)], [true, false, true, false],
		"light below, full above, the last choice between")
	# Through a body: the stand-in under Kopf, the light mesh in and out; every other part as it was.
	var body: CharismaBody = CharismaBody.create(model, library)
	var meshes: Dictionary[String, Mesh] = {}
	for child: Node in body.get_children():
		meshes[String(child.name)] = dense
	body._replace({"meshes": meshes, "material": material, "light": {"Kopf": light},
		"shadow": {"Kopf": shadow}})
	var kopf: MeshInstance3D = body.get_node(^"Kopf") as MeshInstance3D
	var stand_in: MeshInstance3D = kopf.get_node_or_null(NodePath(HdModels.PROXY_NAME)) as MeshInstance3D
	var others_cast: bool = true
	for child: Node in body.get_children():
		var part: MeshInstance3D = child as MeshInstance3D
		if part != kopf:
			others_cast = others_cast and part.get_child_count() == 0 \
				and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	h.check("hd_models.body_shadow_stand_in", stand_in != null and stand_in.mesh == shadow
		and stand_in.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		and stand_in.layers == HdModels.LAYER and stand_in.material_override == material
		and kopf.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and others_cast)
	var models: HdModels = HdModels.open("user://no_such_models")
	models.light_shown = true
	models.watch(body)
	var lit: bool = kopf.mesh == light
	body.show_light(false)
	h.check("hd_models.body_light_mesh", body.has_light_meshes() and lit and kopf.mesh == dense)
	# The switch's scale: a 75 degree camera (projection y scale 1.303) on a 960 px view puts some 63 px on a metre
	# at 10 m (light) and some 313 at 2 m (full); no camera, nothing changes.
	var focal: float = 1.0 / tan(deg_to_rad(37.5))
	h.equal("hd_models.screen_scale", [snappedf(HdModels.screen_scale(focal, 960, 10.0), 0.1),
		HdModels.light_wanted(HdModels.screen_scale(focal, 960, 10.0), false),
		HdModels.light_wanted(HdModels.screen_scale(focal, 960, 2.0), true)], [62.6, true, false])
	models.follow(null)
	h.check("hd_models.follow_no_camera", models.light_shown and kopf.mesh == dense)
	body.free()


## Sprint 59: per-unit records ([method HdModels.record_for]) -- a rule limits a record to named units (by type,
## by name), any other unit of the model keeps its 1997 body, a record without a rule dresses every unit as
## before; variant folders `<MODEL>@<tag>` give two units of one model two looks, tried in tag order before the
## plain record; a variant without a rule, or in a misnamed folder, is refused. And a prebuilt light-mesh file
## (`"xxi_light_meshes": "<file>"`), used in place of the simplified meshes. Answers the files it wrote.
func _hd_units(h: TestHarness, at: String, root: String, model: CharismaModel, library: CharismaLibrary,
		names: PackedStringArray, good: Dictionary) -> PackedStringArray:
	var written: PackedStringArray = PackedStringArray([at + "/light.glb", at + "/light_bad.glb",
		at + "/light_empty.gltf"])
	var bratt: Dictionary = {"type_id": 23, "name": "Sgt. Bratt"}
	var plain: Dictionary = {"type_id": 0, "name": "Human Soldier (1)"}
	var rock: Dictionary = {"type_id": 0, "name": "Rock"}
	var knox: Dictionary = {"type_id": 0, "name": "Knox"}
	h.check("hd_units.rule_matches", HdModels.rule_matches([{"type": 23}], bratt)
		and not HdModels.rule_matches([{"type": 23}], plain)
		and HdModels.rule_matches([{"name": "Rock"}, {"type": 23}], rock)
		and not HdModels.rule_matches([{"type": 0, "name": "Knox"}], rock)
		and HdModels.rule_matches([{"type": 0, "name": "Knox"}], knox)
		and not HdModels.rule_matches([{"type": 23}], {}), "any matcher, every key of it")
	var ruled: Dictionary = good.duplicate(true)
	ruled[HdModels.UNITS_FIELD] = [{"type": 23}]
	var ruled_answer: Dictionary = _hd_record(at, ruled, names)
	h.equal("hd_units.rule_read", [ruled_answer["problems"], ruled_answer.get("units")],
		[PackedStringArray(), [{"type": 23}]], "a whole-number type, narrowed from the JSON float")
	var models: HdModels = HdModels.open(root)
	models.active = true
	var picked: Array = [models.record_for("P0_000", bratt), models.record_for("P0_000", plain),
		models.record_for("P0_000", {}), not models.replacement("P0_000", names, PackedStringArray(), bratt).is_empty(),
		models.replacement("P0_000", names, PackedStringArray(), plain).is_empty()]
	h.equal("hd_units.ruled_record", picked, ["P0_000", "", "", true, true],
		"the ruled record dresses type 23 only; another unit, or one with no identity, gets none")
	# Sprint 112: the units left as the 1997 bodies are named once, in one line, and only while active.
	var first_line: String = models.take_kept_line()
	var _again: Dictionary = models.replacement("P0_000", names, PackedStringArray(), plain)
	var _creature: Dictionary = models.replacement("PC_000", names, PackedStringArray(), {"type_id": 50})
	var _twice: Dictionary = models.replacement("PC_000", names, PackedStringArray(), {"type_id": 50})
	var second_line: String = models.take_kept_line()
	var third_line: String = models.take_kept_line()
	var idle: HdModels = HdModels.open(root)
	var _inactive: Dictionary = idle.replacement("PC_000", names, PackedStringArray(), {"type_id": 50})
	h.equal("hd_units.kept_line", [first_line, second_line, third_line, idle.take_kept_line()],
		["hd models: no record dresses 1 more body kind(s), drawn as the 1997 ones: P0_000 (type 0)",
		"hd models: no record dresses 1 more body kind(s), drawn as the 1997 ones: PC_000 (type 50)", "", ""],
		"each undressed model and type once (Bratt, dressed, is not named); nothing new, or inactive: no line")
	var plain_body: CharismaBody = CharismaBody.create(model, library, models, plain)
	var bratt_body: CharismaBody = CharismaBody.create(model, library, models, bratt)
	var kopf_plain: MeshInstance3D = plain_body.get_node(^"Kopf") as MeshInstance3D
	var kopf_bratt: MeshInstance3D = bratt_body.get_node(^"Kopf") as MeshInstance3D
	h.check("hd_units.bodies", kopf_plain.mesh == library.mesh(model.mesh_of("Kopf"))
		and kopf_plain.layers == SunShadow.BODY_LAYER and kopf_bratt.layers == HdModels.LAYER,
		"the plain marine draws its 1997 body, Bratt the replacement")
	# No rule: every unit, as before the rule existed.
	var _unruled: Dictionary = _hd_record(at, good, names)
	var open_models: HdModels = HdModels.open(root)
	open_models.active = true
	h.equal("hd_units.no_rule_dresses_all", [open_models.record_for("P0_000", bratt),
		open_models.record_for("P0_000", plain), open_models.record_for("P0_000", {})], ["P0_000", "P0_000", "P0_000"])
	# Two variants (two looks for two squad members) before the plain record.
	var variants: Array = [["P0_000@a_rock", [{"name": "Rock"}], 64], ["P0_000@b_knox", [{"name": "Knox"}], 128],
		["P0_000@c_norule", [], 64]]
	# Removed before the light-file checks and the skinned suite below, which read the same folder.
	var variant_files: PackedStringArray = PackedStringArray()
	for variant: Array in variants:
		var folder: String = root + "/" + DictRead.as_string(variant[0])
		var _made: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		for file: String in ["albedo.png", "orm.png", "normal.png", "parts.glb"]:
			var _copied: Error = DirAccess.copy_absolute(ProjectSettings.globalize_path(at + "/" + file),
				ProjectSettings.globalize_path(folder + "/" + file))
			variant_files.insert(0, folder + "/" + file)
		var record: Dictionary = good.duplicate(true)
		record["max_texture_size"] = variant[2]
		if not DictRead.as_array(variant[1]).is_empty():
			record[HdModels.UNITS_FIELD] = variant[1]
		var _answer: Dictionary = _hd_record(folder, record, names)
		variant_files.insert(0, folder + "/" + HdModels.RECORD_NAME)
		variant_files.append(folder)
	var split: HdModels = HdModels.open(root)
	split.active = true
	var rock_look: Dictionary = split.replacement("P0_000", names, PackedStringArray(), rock)
	var knox_look: Dictionary = split.replacement("P0_000", names, PackedStringArray(), knox)
	var plain_look: Dictionary = split.replacement("P0_000", names, PackedStringArray(), plain)
	h.equal("hd_units.variants", [split.record_for("P0_000", rock), split.record_for("P0_000", knox),
		split.record_for("P0_000", plain), rock_look.is_empty(), knox_look.is_empty()],
		["P0_000@a_rock", "P0_000@b_knox", "P0_000@c_norule", false, false],
		"Rock and Knox each their own record (both accepted); the next unit reaches the rule-less variant, refused")
	var norule: PackedStringArray = HdModels.load_model(root, "P0_000", names, PackedStringArray(),
		"P0_000@c_norule")["problems"]
	h.check("hd_units.variant_without_rule_refused", plain_look.is_empty()
		and "; ".join(norule).contains("a variant record needs xxi_units"), "; ".join(norule))
	var misnamed: PackedStringArray = HdModels.load_model(root, "P0_001", names, PackedStringArray(),
		"P0_000@a_rock")["problems"]
	h.check("hd_units.variant_folder_named", "; ".join(misnamed).contains("is not P0_001@<tag>"), "; ".join(misnamed))
	for path: String in variant_files:
		var _removed: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# A prebuilt light-mesh file stands in for the simplified meshes (the fixture's boxes would gain nothing).
	h.equal("hd_units.fixture_light", _write_parts(at + "/light.glb", PackedStringArray(["Kopf"])), OK)
	h.equal("hd_units.fixture_light_bad", _write_parts(at + "/light_bad.glb", PackedStringArray(["Kopf", "M"])), OK)
	var lit: Dictionary = good.duplicate(true)
	lit[HdModels.LIGHT_FIELD] = "light.glb"
	var lit_answer: Dictionary = _hd_record(at, lit, names)
	var from_file: Dictionary = DictRead.as_dict(lit_answer.get("light_file_meshes", {}))
	var lights: Array = []
	for args: PackedStringArray in [PackedStringArray(), PackedStringArray([XxiLighting.OFF_ARG + HdModels.OFF_LIGHT_MESH])]:
		var filed: HdModels = HdModels.open(root, args)
		filed.active = true
		var answer_filed: Dictionary = filed.replacement("P0_000", names, PackedStringArray(), plain)
		lights.append(DictRead.as_dict(answer_filed.get("light", {})).keys())
	h.equal("hd_units.light_file", [lit_answer["problems"], from_file.keys(), DictRead.as_bool(lit_answer["light_meshes"]),
		lights], [PackedStringArray(), ["Kopf"], true, [["Kopf"], []]], "read from the file; --xxi-off=bodylod leaves it out")
	# Sprint 99: a screen's body (`follow` false: the Upgrade Menu, the upgrade base's marines) is replaced the same
	# way but never watched, so it keeps the full meshes whatever the mission camera last chose.
	var chooser: HdModels = HdModels.open(root)
	chooser.active = true
	var mission_body: CharismaBody = CharismaBody.create(model, library, chooser, plain)
	var screen_body: CharismaBody = CharismaBody.create(model, library, chooser, plain, false)
	# From full to light: the watched body switches, the screen body does not.
	chooser.follow_scale(HdModels.LIGHT_BELOW - 50.0)
	var mission_kopf: MeshInstance3D = mission_body.get_node(^"Kopf") as MeshInstance3D
	var screen_kopf: MeshInstance3D = screen_body.get_node(^"Kopf") as MeshInstance3D
	var full_kopf: Mesh = DictRead.as_dict(chooser.replacement("P0_000", names, PackedStringArray(),
		plain)["meshes"])["Kopf"]
	h.equal("hd_units.screen_body_full_meshes", [mission_body.has_light_meshes(), screen_body.has_light_meshes(),
		mission_kopf.mesh != full_kopf, screen_kopf.mesh == full_kopf, screen_kopf.layers == HdModels.LAYER,
		chooser._watched.size(), chooser.light_shown], [true, true, true, true, true, 1, true],
		"the mission body follows the light choice, the screen body keeps its full mesh and is not watched")
	mission_body.free()
	screen_body.free()
	lit[HdModels.LIGHT_FIELD] = "light_bad.glb"
	var hidden_light: PackedStringArray = _hd_record(at, lit, names)["problems"]
	h.check("hd_units.light_file_hidden_part", "; ".join(hidden_light).contains("light part M with no full mesh"),
		"; ".join(hidden_light))
	# A valid glTF with one plain node and no mesh (and no buffer: the exporter's empty scene writes an empty
	# buffer, which the importer reports as an engine error).
	var empty_file: FileAccess = FileAccess.open(at + "/light_empty.gltf", FileAccess.WRITE)
	empty_file.store_string(JSON.stringify({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
		"nodes": [{"name": "Empty"}]}))
	empty_file.close()
	lit[HdModels.LIGHT_FIELD] = "light_empty.gltf"
	var empty_light: PackedStringArray = _hd_record(at, lit, names)["problems"]
	h.check("hd_units.light_file_empty", "; ".join(empty_light).contains("light_empty.gltf holds no light part"),
		"; ".join(empty_light))
	var _restored: Dictionary = _hd_record(at, good, names)
	plain_body.free()
	bratt_body.free()
	return written


## Sprint 60: prebuilt files beside a record. Pages as DDS ([method HdModels._read_dds]: block-compressed with
## mipmaps, read as they are, refused in another format, without mipmaps or over the size limit) and the stand-in
## file ([method HdModels.stand_in_bytes]: the very arrays [method HdModels.stand_ins] adds its surfaces from, tied
## to the meshes file, each kind taken in place of building it, `--xxi-off=` still obeyed; refused for another
## meshes file, a hidden part, a bad index, a kind the record asks for that it lacks, beside a light-mesh glTF).
## The pages are made from raw blocks, so no compressor is needed. Answers the files it wrote.
func _hd_prebuilt(h: TestHarness, at: String, root: String, names: PackedStringArray,
		good: Dictionary) -> PackedStringArray:
	var written: PackedStringArray = PackedStringArray()
	for page: Array in [["albedo", Image.FORMAT_DXT1, 8, true], ["orm", Image.FORMAT_RGTC_RG, 8, true],
			["normal", Image.FORMAT_RGTC_RG, 8, true], ["normal_bc1", Image.FORMAT_DXT1, 8, true],
			["albedo_flat", Image.FORMAT_DXT1, 8, false], ["albedo_big", Image.FORMAT_DXT1, 128, true]]:
		var side: int = page[2]
		var format: Image.Format = page[1]
		var mipmapped: bool = page[3]
		var data: PackedByteArray = PackedByteArray()
		data.resize(Image.create_empty(side, side, mipmapped, format).get_data_size())
		for i: int in data.size():
			data[i] = (i * 37 + 11) % 256
		var image: Image = Image.create_from_data(side, side, mipmapped, format, data)
		h.equal("hd_prebuilt.fixture_" + DictRead.as_string(page[0]),
			image.save_dds("%s/%s.dds" % [at, page[0]]), OK)
		written.insert(0, "%s/%s.dds" % [at, page[0]])
	var dds: Dictionary = good.duplicate(true)
	dds["textures"] = {"albedo": "albedo.dds", "orm": "orm.dds", "normal": "normal.dds"}
	var paged: Dictionary = _hd_record(at, dds, names)
	var pages: Array = []
	if paged.get("material") is ShaderMaterial:
		var material: ShaderMaterial = paged["material"]
		for key: String in ["albedo", "orm", "normal"]:
			var bound: Variant = material.get_shader_parameter(StringName(key + "_map"))
			var texture: ImageTexture = bound if bound is ImageTexture else null
			pages.append([texture.get_width(), texture.get_format()] if texture != null else [])
	h.equal("hd_prebuilt.pages", [paged["problems"], DictRead.as_string(paged.get("textures", "")), pages],
		[PackedStringArray(), "albedo 8 BC dds, orm 8 BC dds, normal 8 BC dds",
		[[8, Image.FORMAT_DXT1], [8, Image.FORMAT_RGTC_RG], [8, Image.FORMAT_RGTC_RG]]], "read as they are")
	for refusal: Array in [["normal", "normal_bc1.dds", 0, "is not a normal page's block compression (BC5)"],
			["albedo", "albedo_flat.dds", 0, "albedo_flat.dds has no mipmaps"],
			["albedo", "albedo_big.dds", 64, "albedo_big.dds is 128x128, larger than max_texture_size 64"]]:
		var bad: Dictionary = dds.duplicate(true)
		bad["textures"][refusal[0]] = refusal[1]
		if DictRead.as_int(refusal[2]) > 0:
			bad["max_texture_size"] = refusal[2]
		var problems: PackedStringArray = _hd_record(at, bad, names)["problems"]
		h.check("hd_prebuilt.page_refused_" + DictRead.as_string(refusal[1]).get_basename(),
			"; ".join(problems).contains(DictRead.as_string(refusal[3])), "; ".join(problems))
	# The stand-in file, over parts whose Kopf has something to gain (a dense sphere).
	h.equal("hd_prebuilt.fixture_dense", _write_dense_parts(at + "/dense.glb", names), OK)
	var problems_read: PackedStringArray = PackedStringArray()
	var dense: Dictionary[String, Mesh] = HdModels._read_meshes(at + "/dense.glb", problems_read)
	var made: Dictionary = HdModels.stand_in_arrays(dense, true, true)
	var built: Dictionary = HdModels.stand_ins(dense, true, true)
	var files: Dictionary = {
		"stand.bin": HdModels.stand_in_bytes(made, FileAccess.get_sha256(at + "/dense.glb")),
		"stand_other.bin": HdModels.stand_in_bytes(made, FileAccess.get_sha256(at + "/parts.glb")),
		"stand_light.bin": HdModels.stand_in_bytes({"light": made["light"]}, FileAccess.get_sha256(at + "/dense.glb")),
		"stand_hidden.bin": HdModels.stand_in_bytes({"light": {"M": DictRead.as_dict(made["light"])["Kopf"]}},
			FileAccess.get_sha256(at + "/dense.glb")),
		"stand_junk.bin": "not a stand-in file".to_ascii_buffer()}
	# One index past the vertices.
	var broken: Array = DictRead.as_array(DictRead.as_dict(made["shadow"])["Kopf"]).duplicate(true)
	var first: Array = broken[0]
	var indices: PackedInt32Array = first[Mesh.ARRAY_INDEX]
	var vertices: PackedVector3Array = first[Mesh.ARRAY_VERTEX]
	indices[0] = vertices.size()
	first[Mesh.ARRAY_INDEX] = indices
	files["stand_index.bin"] = HdModels.stand_in_bytes({"shadow": {"Kopf": broken}},
		FileAccess.get_sha256(at + "/dense.glb"))
	for file: String in files:
		var out: FileAccess = FileAccess.open(at + "/" + file, FileAccess.WRITE)
		var bytes: PackedByteArray = files[file]
		var _stored: bool = out.store_buffer(bytes)
		out.close()
		written.insert(0, at + "/" + file)
	written.insert(0, at + "/dense.glb")
	var stood: Dictionary = good.duplicate(true)
	stood["meshes"] = "dense.glb"
	stood[HdModels.STAND_IN_FIELD] = true
	stood[HdModels.LIGHT_FIELD] = true
	stood[HdModels.STAND_IN_FILE_FIELD] = "stand.bin"
	var stood_answer: Dictionary = _hd_record(at, stood, names)
	var same: bool = stood_answer.has("stand_in_file_meshes")
	if same:
		var filed: Dictionary = stood_answer["stand_in_file_meshes"]
		for kind: String in ["light", "shadow"]:
			var one: ArrayMesh = DictRead.as_dict(built[kind])["Kopf"]
			var two: ArrayMesh = DictRead.as_dict(filed.get(kind, {})).get("Kopf")
			same = same and two != null and one.get_surface_count() == two.get_surface_count() \
				and DictRead.as_dict(filed[kind]).keys() == DictRead.as_dict(built[kind]).keys()
			if same:
				for surface: int in one.get_surface_count():
					same = same and one.surface_get_format(surface) == two.surface_get_format(surface) \
						and one.surface_get_arrays(surface) == two.surface_get_arrays(surface)
	var stood_problems: PackedStringArray = stood_answer["problems"]
	h.check("hd_prebuilt.stand_in_file", stood_problems.is_empty() and same,
		"the same parts, surface formats and arrays as the built stand-ins")
	var kinds: Array = []
	for args: PackedStringArray in [PackedStringArray(), PackedStringArray([XxiLighting.OFF_ARG
			+ HdModels.OFF_LIGHT_MESH + "," + HdModels.OFF_SHADOW_PROXY])]:
		var models: HdModels = HdModels.open(root, args)
		models.active = true
		var answer: Dictionary = models.replacement("P0_000", names)
		kinds.append([DictRead.as_dict(answer.get("light", {})).keys(), DictRead.as_dict(answer.get("shadow", {})).keys()])
	h.equal("hd_prebuilt.stand_in_file_gate", kinds, [[["Kopf"], ["Kopf"]], [[], []]],
		"taken from the file; --xxi-off= leaves both out")
	# A kind with nothing to gain on any part is an empty set, as stand_ins() builds it.
	var empty_out: FileAccess = FileAccess.open(at + "/stand_empty.bin", FileAccess.WRITE)
	var _stored_empty: bool = empty_out.store_buffer(HdModels.stand_in_bytes({"light": {}, "shadow": made["shadow"]},
		FileAccess.get_sha256(at + "/dense.glb")))
	empty_out.close()
	written.insert(0, at + "/stand_empty.bin")
	var emptied: Dictionary = stood.duplicate(true)
	emptied[HdModels.STAND_IN_FILE_FIELD] = "stand_empty.bin"
	var emptied_answer: Dictionary = _hd_record(at, emptied, names)
	var emptied_meshes: Dictionary = DictRead.as_dict(emptied_answer.get("stand_in_file_meshes", {}))
	h.equal("hd_prebuilt.stand_in_file_empty_kind", [emptied_answer["problems"],
		DictRead.as_dict(emptied_meshes.get("light", {"x": 0})).size(), DictRead.as_dict(emptied_meshes.get("shadow", {})).keys()],
		[PackedStringArray(), 0, ["Kopf"]], "accepted: no light mesh, the shadow stand-in from the file")
	for refusal: Array in [
			["type", {HdModels.STAND_IN_FILE_FIELD: 3}, "xxi_stand_in_file is not a file name"],
			["missing", {HdModels.STAND_IN_FILE_FIELD: "gone.bin"}, "xxi_stand_in_file: no file gone.bin"],
			["other_meshes", {HdModels.STAND_IN_FILE_FIELD: "stand_other.bin"}, "stand_other.bin was made for another dense.glb"],
			["junk", {HdModels.STAND_IN_FILE_FIELD: "stand_junk.bin"}, "stand_junk.bin is not a stand-in file"],
			["kind", {HdModels.STAND_IN_FILE_FIELD: "stand_light.bin"}, "stand_light.bin holds no shadow stand-ins"],
			["hidden", {HdModels.STAND_IN_FILE_FIELD: "stand_hidden.bin", HdModels.STAND_IN_FIELD: false},
				"has a light part 'M' with no full mesh"],
			["index", {HdModels.STAND_IN_FILE_FIELD: "stand_index.bin", HdModels.LIGHT_FIELD: false},
				"shadow part Kopf is not indexed triangle surfaces"],
			["beside_glb", {HdModels.LIGHT_FIELD: "dense.glb"}, "stand.bin holds light meshes and xxi_light_meshes names"]]:
		var bad: Dictionary = stood.duplicate(true)
		bad.merge(DictRead.as_dict(refusal[1]), true)
		var problems: PackedStringArray = _hd_record(at, bad, names)["problems"]
		h.check("hd_prebuilt.stand_in_refused_" + DictRead.as_string(refusal[0]),
			"; ".join(problems).contains(DictRead.as_string(refusal[2])), "; ".join(problems))
	var _restored: Dictionary = _hd_record(at, good, names)
	return written


## Audit phase 3: capped bodies and sharing. [method HdModels.capped_body] holds its triangle limits (full, light) and
## is deterministic; a schema 2 stand-in file with the `full` kind is a body of its own (the record names no meshes,
## the glTF is not read), a schema 1 file is written exactly as before; records with the same page or meshes files
## share one upload / one build per [HdModels.Share]; a capped body is refused beside a skin and for another meshes
## file. Answers the files it wrote.
func _hd_capped(h: TestHarness, at: String, root: String, names: PackedStringArray,
		good: Dictionary) -> PackedStringArray:
	var written: PackedStringArray = PackedStringArray()
	var problems_read: PackedStringArray = PackedStringArray()
	var dense: Dictionary[String, Mesh] = HdModels._read_meshes(at + "/dense.glb", problems_read)
	var total: int = 0
	for part: String in dense:
		total += HdModels.triangles_of(dense[part] as ArrayMesh)
	var limit: int = total / 2
	var light_limit: int = limit / 3
	var capped: Dictionary = HdModels.capped_body(dense, true, true, limit, light_limit)
	var capped_again: Dictionary = HdModels.capped_body(dense, true, true, limit, light_limit)
	var capped_problems: PackedStringArray = capped["problems"]
	h.check("hd_capped.limits", capped_problems.is_empty()
		and DictRead.as_int(capped["full_triangles"]) <= limit and DictRead.as_int(capped["full_triangles"]) > 0
		and DictRead.as_int(capped["light_triangles"]) <= light_limit,
		"%d of %d, light %d of %d: %s" % [DictRead.as_int(capped.get("full_triangles", -1)), limit,
		DictRead.as_int(capped.get("light_triangles", -1)), light_limit, "; ".join(capped_problems)])
	h.check("hd_capped.deterministic", var_to_bytes(capped.get("made", {})) == var_to_bytes(capped_again.get("made", {})))
	var unchanged: Dictionary = DictRead.as_dict(DictRead.as_dict(
		HdModels.capped_body(dense, false, false, total * 2)["made"])["full"])
	h.check("hd_capped.within_limit_unchanged", DictRead.as_int(HdModels.cap_parts({}, total)["triangles"]) == 0
		and unchanged.size() == dense.size())
	var refused_limit: PackedStringArray = HdModels.cap_parts({}, 0)["problems"]
	h.check("hd_capped.limit_refused", "; ".join(refused_limit).contains("is not a triangle count"))
	# Schema 1 for a file without the full kind (as ever), schema 2 for one with it.
	var made: Dictionary = capped["made"]
	var old_bytes: PackedByteArray = HdModels.stand_in_bytes({"light": made["light"]}, "x")
	var new_bytes: PackedByteArray = HdModels.stand_in_bytes(made, "x")
	var magic: int = HdModels.STAND_IN_MAGIC.length() + 4
	var old_schema: Dictionary = bytes_to_var(old_bytes.slice(magic).decompress(old_bytes.decode_u32(magic - 4),
		FileAccess.COMPRESSION_ZSTD))
	var new_schema: Dictionary = bytes_to_var(new_bytes.slice(magic).decompress(new_bytes.decode_u32(magic - 4),
		FileAccess.COMPRESSION_ZSTD))
	h.equal("hd_capped.schemas", [old_schema["schema"], new_schema["schema"]],
		[HdModels.STAND_IN_SCHEMA, HdModels.STAND_IN_SCHEMA_CAPPED])
	# A capped record: no meshes, no glTF on disk to read.
	var files: Dictionary = {
		"capped.bin": HdModels.stand_in_bytes(made, ""),
		"capped_glb.bin": HdModels.stand_in_bytes(made, FileAccess.get_sha256(at + "/dense.glb")),
		"capped_other.bin": HdModels.stand_in_bytes(made, FileAccess.get_sha256(at + "/parts.glb"))}
	for file: String in files:
		var out: FileAccess = FileAccess.open(at + "/" + file, FileAccess.WRITE)
		var bytes: PackedByteArray = files[file]
		var _stored: bool = out.store_buffer(bytes)
		out.close()
		written.insert(0, at + "/" + file)
	var body: Dictionary = good.duplicate(true)
	body.erase("meshes")
	body[HdModels.STAND_IN_FIELD] = true
	body[HdModels.LIGHT_FIELD] = true
	body[HdModels.STAND_IN_FILE_FIELD] = "capped.bin"
	var share: HdModels.Share = HdModels.Share.new()
	var made_json: FileAccess = FileAccess.open(at + "/" + HdModels.RECORD_NAME, FileAccess.WRITE)
	made_json.store_string(JSON.stringify(body))
	made_json.close()
	var answer: Dictionary = HdModels.load_model(root, at.get_file(), names, PackedStringArray(), "", share)
	var answer_problems: PackedStringArray = answer["problems"]
	var kept: Dictionary = DictRead.as_dict(answer.get("meshes", {}))
	h.check("hd_capped.record", answer_problems.is_empty() and DictRead.as_bool(answer.get("capped", false))
		and DictRead.as_int(answer["triangles"]) == DictRead.as_int(capped["full_triangles"])
		and DictRead.as_dict(answer.get("light", {})).size() <= dense.size(),
		"; ".join(answer_problems))
	h.check("hd_capped.glb_not_read", share.glb_reads == 0 and kept.size() > 0,
		"reads %d" % share.glb_reads)
	var again: Dictionary = HdModels.load_model(root, at.get_file(), names, PackedStringArray(), "", share)
	var again_problems: PackedStringArray = again["problems"]
	h.check("hd_capped.shared", share.page_uploads == 3 and share.page_hits == 3 and share.file_reads == 1
		and share.file_hits >= 1 and again_problems.is_empty(),
		"uploads %d hits %d files %d/%d" % [share.page_uploads, share.page_hits, share.file_reads, share.file_hits])
	# Sharing without a capped body: one glTF read for two loads, and the old files load as before.
	var plain_share: HdModels.Share = HdModels.Share.new()
	var plain_record: Dictionary = good.duplicate(true)
	plain_record["meshes"] = "dense.glb"
	var plain_json: FileAccess = FileAccess.open(at + "/" + HdModels.RECORD_NAME, FileAccess.WRITE)
	plain_json.store_string(JSON.stringify(plain_record))
	plain_json.close()
	var first: Dictionary = HdModels.load_model(root, at.get_file(), names, PackedStringArray(), "", plain_share)
	var second: Dictionary = HdModels.load_model(root, at.get_file(), names, PackedStringArray(), "", plain_share)
	var first_problems: PackedStringArray = first["problems"]
	var second_problems: PackedStringArray = second["problems"]
	var first_meshes: Dictionary = first["meshes"]
	var second_meshes: Dictionary = second["meshes"]
	h.check("hd_capped.glb_shared", plain_share.glb_reads == 1 and plain_share.glb_hits == 1
		and not DictRead.as_bool(first.get("capped", true)) and first_problems.is_empty()
		and second_problems.is_empty() and is_same(first_meshes["Kopf"], second_meshes["Kopf"]),
		"reads %d hits %d" % [plain_share.glb_reads, plain_share.glb_hits])
	# Refusals by name.
	for refusal: Array in [
			["other_meshes", {"meshes": "dense.glb", HdModels.STAND_IN_FILE_FIELD: "capped_other.bin"},
				"capped_other.bin was made for another dense.glb"],
			["old_meshes_ok", {"meshes": "dense.glb", HdModels.STAND_IN_FILE_FIELD: "capped_glb.bin"}, ""]]:
		var bad: Dictionary = body.duplicate(true)
		bad.merge(DictRead.as_dict(refusal[1]), true)
		var problems: PackedStringArray = _hd_record(at, bad, names)["problems"]
		var joined: String = "; ".join(problems)
		var wanted: String = DictRead.as_string(refusal[2])
		h.check("hd_capped.refused_" + DictRead.as_string(refusal[0]),
			joined.contains(wanted) if not wanted.is_empty() else joined.is_empty(), joined)
	var _restored: Dictionary = _hd_record(at, good, names)
	return written


## Audit phase 3, the loader's refusals on a stand-in file: a `full` kind over [constant HdModels.BODY_TRIANGLES] and a
## `light` kind over [constant HdModels.LIGHT_TRIANGLES] (schema 2), a `full` kind in a schema 1 file, a capped body
## beside a skin, a file whose meshes sha256 is not the record's [constant HdModels.STAND_IN_MESHES_FIELD], and the
## sharing of one file by records that hide different parts. Answers the files it wrote.
func _hd_capped_refused(h: TestHarness, at: String, root: String, names: PackedStringArray,
		good: Dictionary) -> PackedStringArray:
	var written: PackedStringArray = PackedStringArray()
	var read_problems: PackedStringArray = PackedStringArray()
	var dense: Dictionary[String, Mesh] = HdModels._read_meshes(at + "/dense.glb", read_problems)
	var total: int = 0
	for part: String in dense:
		total += HdModels.triangles_of(dense[part] as ArrayMesh)
	var made: Dictionary = DictRead.as_dict(HdModels.capped_body(dense, false, false, total / 2)["made"])
	var small: Array = _grid_surface(4, false)
	var over_full: Array = _grid_surface(101, false)   # 20,402 triangles
	var over_light: Array = _grid_surface(64, false)   # 8,192 triangles
	var glb_sha: String = FileAccess.get_sha256(at + "/dense.glb")
	var files: Dictionary = {
		"over_full.bin": HdModels.stand_in_bytes({"full": {"Kopf": [over_full]}}, ""),
		"over_light.bin": HdModels.stand_in_bytes({"full": {"Kopf": [small]}, "light": {"Kopf": [over_light]}}, ""),
		"at_limit_light.bin": HdModels.stand_in_bytes({"full": {"Kopf": [small]},
			"light": {"Kopf": [_grid_surface(63, false)]}}, ""),   # 7,938 triangles: inside
		"schema1_full.bin": _stand_in_raw({"schema": HdModels.STAND_IN_SCHEMA, "meshes_sha256": "",
			"full": {"Kopf": [small]}}),
		"schema1_light_big.bin": _stand_in_raw({"schema": HdModels.STAND_IN_SCHEMA, "meshes_sha256": "",
			"light": {"Kopf": [over_light]}}),
		"sha_file.bin": HdModels.stand_in_bytes(made, glb_sha),
		"sha_none.bin": HdModels.stand_in_bytes(made, "")}
	for file: String in files:
		var out: FileAccess = FileAccess.open(at + "/" + file, FileAccess.WRITE)
		var bytes: PackedByteArray = files[file]
		var _stored: bool = out.store_buffer(bytes)
		out.close()
		written.insert(0, at + "/" + file)
	var body: Dictionary = good.duplicate(true)
	body.erase("meshes")
	var skinned_body: Dictionary = body.duplicate(true)
	skinned_body["schema"] = HdModels.SCHEMA_SKINNED
	skinned_body["skin"] = "skin.json"
	for refusal: Array in [
			["oversized_full", {HdModels.STAND_IN_FILE_FIELD: "over_full.bin"},
				"the full kind holds 20402 triangles, over the 20000"],
			["oversized_light", {HdModels.STAND_IN_FILE_FIELD: "over_light.bin"},
				"the light kind holds 8192 triangles, over the 8000"],
			["light_inside_limit", {HdModels.STAND_IN_FILE_FIELD: "at_limit_light.bin"}, "has no part"],
			["schema1_full", {HdModels.STAND_IN_FILE_FIELD: "schema1_full.bin"}, "a schema 1 file holds no full kind"],
			# Old schema 1 light files (the uncapped light meshes) are not held to the capped body's budget.
			["schema1_light_not_capped", {HdModels.STAND_IN_FILE_FIELD: "schema1_light_big.bin"},
				"xxi_stand_in_file needs meshes"],
			["sha_matches", {HdModels.STAND_IN_FILE_FIELD: "sha_file.bin", HdModels.STAND_IN_MESHES_FIELD: glb_sha}, ""],
			["sha_other", {HdModels.STAND_IN_FILE_FIELD: "sha_file.bin", HdModels.STAND_IN_MESHES_FIELD: "0".repeat(64)},
				"was made for another glTF than the record's xxi_stand_in_meshes_sha256"],
			["sha_file_empty", {HdModels.STAND_IN_FILE_FIELD: "sha_none.bin", HdModels.STAND_IN_MESHES_FIELD: glb_sha},
				"was made for another glTF than the record's"],
			["sha_record_missing", {HdModels.STAND_IN_FILE_FIELD: "sha_file.bin"},
				"the record has no xxi_stand_in_meshes_sha256"],
			["sha_old_files_load", {HdModels.STAND_IN_FILE_FIELD: "sha_none.bin"}, ""],
			["sha_field_type", {HdModels.STAND_IN_FILE_FIELD: "sha_file.bin", HdModels.STAND_IN_MESHES_FIELD: 5},
				"xxi_stand_in_meshes_sha256 is not a sha256"],
			["sha_field_alone", {HdModels.STAND_IN_MESHES_FIELD: glb_sha, "meshes": "parts.glb"},
				"xxi_stand_in_meshes_sha256 needs xxi_stand_in_file"]]:
		var record: Dictionary = body.duplicate(true)
		record.merge(DictRead.as_dict(refusal[1]), true)
		var problems: PackedStringArray = _hd_record(at, record, names)["problems"]
		var joined: String = "; ".join(problems)
		var wanted: String = DictRead.as_string(refusal[2])
		h.check("hd_capped.refused_" + DictRead.as_string(refusal[0]),
			joined.contains(wanted) if not wanted.is_empty() else joined.is_empty(), joined)
	var skinned_problems: PackedStringArray = _hd_record(at, DictRead.as_dict(skinned_body).merged(
		{HdModels.STAND_IN_FILE_FIELD: "sha_none.bin"}, true), names)["problems"]
	h.check("hd_capped.refused_skinned_capped", "; ".join(skinned_problems).contains(
		"sha_none.bin holds a capped body and the record is skinned"), "; ".join(skinned_problems))
	# One file, two records that hide different parts (the second model has one more part, hidden): the same meshes
	# are shared, the stand-in keys differ.
	var share: HdModels.Share = HdModels.Share.new()
	var plain_record: Dictionary = body.duplicate(true)
	plain_record[HdModels.STAND_IN_FILE_FIELD] = "sha_none.bin"
	var _a: Dictionary = _hd_record(at, plain_record, names)
	var wider: PackedStringArray = names.duplicate()
	wider.append("Zusatz")
	var hide_more: Dictionary = plain_record.duplicate(true)
	hide_more["hidden"] = ["M", "Zusatz"]
	var json: FileAccess = FileAccess.open(at + "/" + HdModels.RECORD_NAME, FileAccess.WRITE)
	json.store_string(JSON.stringify(plain_record))
	json.close()
	var first: Dictionary = HdModels.load_model(root, at.get_file(), names, PackedStringArray(), "", share)
	var json_more: FileAccess = FileAccess.open(at + "/" + HdModels.RECORD_NAME, FileAccess.WRITE)
	json_more.store_string(JSON.stringify(hide_more))
	json_more.close()
	var second: Dictionary = HdModels.load_model(root, at.get_file(), wider, PackedStringArray(), "", share)
	var first_problems: PackedStringArray = first["problems"]
	var second_problems: PackedStringArray = second["problems"]
	var first_meshes: Dictionary = first.get("meshes", {})
	var second_meshes: Dictionary = second.get("meshes", {})
	h.check("hd_capped.hidden_differs", first_problems.is_empty() and second_problems.is_empty()
		and first_meshes.has("Kopf") and second_meshes.has("Kopf") and is_same(first_meshes["Kopf"], second_meshes["Kopf"])
		and second_meshes.get("Zusatz", 0) == null and not first_meshes.has("Zusatz")
		and DictRead.as_string(first.get("mesh_key", "")) != DictRead.as_string(second.get("mesh_key", "")),
		"%s | %s | %s vs %s" % ["; ".join(first_problems), "; ".join(second_problems),
		first.get("mesh_key", ""), second.get("mesh_key", "")])
	h.check("hd_capped.hidden_shares_file", share.file_reads == 1 and share.file_hits >= 1,
		"reads %d hits %d" % [share.file_reads, share.file_hits])
	var _restored: Dictionary = _hd_record(at, good, names)
	return written


## The bytes of a stand-in file with *payload* as it is, whatever its schema ([method HdModels.stand_in_bytes] picks
## the schema itself): the magic, the payload's size, the zstd payload.
func _stand_in_raw(payload: Dictionary) -> PackedByteArray:
	var raw: PackedByteArray = var_to_bytes(payload)
	var out: PackedByteArray = HdModels.STAND_IN_MAGIC.to_ascii_buffer()
	var size: PackedByteArray = PackedByteArray()
	size.resize(4)
	size.encode_u32(0, raw.size())
	out.append_array(size)
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## One flat surface of *cells* x *cells* quads (2 * cells * cells triangles) in the plane z = 0 over [0, 1] squared,
## normal +Z. With *islands* it is two texture islands that share their border in space but not in the atlas: the
## left half (x <= 0.5) has u in [0, 0.4], the right half u in [0.6, 1.0] (the border column is two vertex sets);
## without, one island with u = x. v = y.
func _grid_surface(cells: int, islands: bool) -> Array:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var half: int = cells / 2
	var sides: Array = [[0, half], [half, cells]] if islands else [[0, cells]]
	for side: Array in sides:
		var base: int = vertices.size()
		var first_column: int = side[0]
		var last_column: int = side[1]
		var columns: int = last_column - first_column + 1
		for column: int in columns:
			for row: int in cells + 1:
				var x: float = float(first_column + column) / float(cells)
				var y: float = float(row) / float(cells)
				var u: float = x
				if islands:
					u = x * 0.8 if first_column == 0 else 0.6 + (x - 0.5) * 0.8
				vertices.append(Vector3(x, y, 0.0))
				normals.append(Vector3(0.0, 0.0, 1.0))
				uvs.append(Vector2(u, y))
		for column: int in columns - 1:
			for row: int in cells:
				var a: int = base + column * (cells + 1) + row
				var b: int = a + 1
				var c: int = a + cells + 1
				var d: int = c + 1
				indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Audit phase 3, texture fidelity of a capped mesh ([method HdModels.cap_parts]) on a two-island fixture: every
## output triangle takes its three corners' texture coordinates from one source triangle, so each lies inside that
## triangle's UV bounds (none in the gap between the islands, where no texel belongs to the surface), and
## [method HdModels.Welded.spanning] counts a triangle over two islands. Non-finite input is refused by name.
func _hd_capped_uv(h: TestHarness) -> void:
	var fixture: Array = _grid_surface(24, true)
	var source_uvs: PackedVector2Array = fixture[Mesh.ARRAY_TEX_UV]
	var source_indices: PackedInt32Array = fixture[Mesh.ARRAY_INDEX]
	var limit: int = 150
	var capped: Dictionary = HdModels.cap_parts({"Flaeche": [fixture]}, limit)
	var capped_problems: PackedStringArray = capped["problems"]
	h.check("hd_capped.uv_capped", capped_problems.is_empty() and DictRead.as_int(capped["triangles"]) <= limit
		and DictRead.as_int(capped["triangles"]) > 0, "%s: %s" % [capped.get("triangles", -1), "; ".join(capped_problems)])
	if not capped_problems.is_empty():
		return
	var boxes: Array[Rect2] = []
	for corner: int in range(0, source_indices.size(), 3):
		var box: Rect2 = Rect2(source_uvs[source_indices[corner]], Vector2.ZERO)
		box = box.expand(source_uvs[source_indices[corner + 1]]).expand(source_uvs[source_indices[corner + 2]])
		boxes.append(box.grow(0.00001))
	var surfaces: Array = DictRead.as_array(DictRead.as_dict(capped["parts"])["Flaeche"])
	var checked: int = 0
	var strays: int = 0
	var gap: int = 0
	for arrays: Array in surfaces:
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for corner: int in range(0, indices.size(), 3):
			var corners: Array[Vector2] = [uvs[indices[corner]], uvs[indices[corner + 1]], uvs[indices[corner + 2]]]
			var inside: bool = false
			for box: Rect2 in boxes:
				if box.has_point(corners[0]) and box.has_point(corners[1]) and box.has_point(corners[2]):
					inside = true
					break
			checked += 1
			strays += 0 if inside else 1
			for uv: Vector2 in corners:
				gap += 1 if uv.x > 0.40001 and uv.x < 0.59999 else 0
	h.check("hd_capped.uv_from_one_source_triangle", checked > 0 and strays == 0 and gap == 0,
		"%d triangles, %d with corners outside any one source triangle's UV bounds, %d corners in the gap" % [checked, strays, gap])
	# The measure itself: all of the source's own triangles span nothing; a triangle over both halves does.
	var problems: PackedStringArray = PackedStringArray()
	var welded: HdModels.Welded = HdModels.Welded.create(fixture, problems, "Flaeche")
	var left: int = welded.positions.find(Vector3(0.0, 0.0, 0.0))
	var right: int = welded.positions.find(Vector3(1.0, 0.0, 0.0))
	var top: int = welded.positions.find(Vector3(1.0, 1.0, 0.0))
	h.check("hd_capped.spanning_measure", problems.is_empty() and welded.spanning(welded.indices) == 0
		and welded.spanning(PackedInt32Array([left, right, top])) == 1
		and DictRead.as_int(capped["spanning"]) >= 0,
		"%s own %d, across %d, capped %d" % ["; ".join(problems), welded.spanning(welded.indices),
		welded.spanning(PackedInt32Array([left, right, top])), DictRead.as_int(capped["spanning"])])
	var one_island: Dictionary = HdModels.cap_parts({"Flaeche": [_grid_surface(24, false)]}, limit)
	h.equal("hd_capped.spanning_one_island", one_island["spanning"], 0)
	# Non-finite input is refused by name, not simplified into a NaN body.
	var broken_positions: Array = _grid_surface(4, false)
	var vertices: PackedVector3Array = broken_positions[Mesh.ARRAY_VERTEX]
	vertices[3] = Vector3(NAN, 0.0, 0.0)
	broken_positions[Mesh.ARRAY_VERTEX] = vertices
	var broken_normals: Array = _grid_surface(4, false)
	var normals: PackedVector3Array = broken_normals[Mesh.ARRAY_NORMAL]
	normals[2] = Vector3(0.0, INF, 0.0)
	broken_normals[Mesh.ARRAY_NORMAL] = normals
	var refusals: PackedStringArray = PackedStringArray()
	var refused_positions: Dictionary = HdModels.cap_parts({"Kaputt": [broken_positions]}, 10)
	var refused_normals: Dictionary = HdModels.cap_parts({"Kaputt": [broken_normals]}, 10)
	var positions_problems: PackedStringArray = refused_positions["problems"]
	var normals_problems: PackedStringArray = refused_normals["problems"]
	refusals.append_array(positions_problems)
	refusals.append_array(normals_problems)
	h.check("hd_capped.non_finite_refused", "; ".join(refusals).contains("part Kaputt has a non-finite position (vertex 3)")
		and "; ".join(refusals).contains("part Kaputt has a non-finite normal (vertex 2)"), "; ".join(refusals))


## Audit phase 3, flags off: the preload hooks do nothing without `--hd` bodies ([method UnitsView.preload_hd] with no
## [HdModels], and with one that is not active: nothing loaded, nothing counted), and [method
## CharismaLibrary.kinds_of_player] lists a selector's entries for one player, sorted, and nothing for a library
## without a selector table.
func _hd_preload_off(h: TestHarness, root: String) -> void:
	var view: Dictionary = {"type_id": 23, "weapon": 0, "player": 0, "name": ""}
	var units: UnitsView = UnitsView.new()
	var none: int = units.preload_hd([view])
	var idle: HdModels = HdModels.open(root)
	units.hd_models = idle
	var inactive: int = units.preload_hd([view])
	h.equal("hd_preload.flags_off_nothing", [none, inactive, idle.loaded_count()], [0, 0, 0],
		"no HdModels; HdModels not active; no record loaded")
	units.hd_models = null
	units.free()
	var library: CharismaLibrary = CharismaLibrary.new()
	h.equal("hd_preload.kinds_without_table", library.kinds_of_player(CharismaLibrary.SELECTOR_MODEL, 3).size(), 0)
	library._selectors = {CharismaLibrary.SELECTOR_MODEL: {"entries": {"52,1,3": [], "50,0,3": [], "23,0,0": [],
		"9,9,3,7": []}}}
	var kinds: Array[Dictionary] = library.kinds_of_player(CharismaLibrary.SELECTOR_MODEL, 3)
	h.equal("hd_preload.kinds_of_player", kinds, [{"type_id": 50, "weapon": 0, "player": 3, "name": ""},
		{"type_id": 52, "weapon": 1, "player": 3, "name": ""}], "sorted by key, one player, malformed keys left out")
	h.equal("hd_preload.kinds_other_selector", library.kinds_of_player(CharismaLibrary.SELECTOR_MOVE, 3).size(), 0)
	var program: LclProgram = LclProgram.new()
	for row: Array in [["InsertUnit", [255, 50, 0, 0, 1, 1, 0]], ["InsertUnitWithGroup", [255, 51, 0, 0, 1, 1, 2]],
			["RoofUnit", [1, 1, 0, 52]], ["GroundUnit", [1, 1, 2, 2, 55]], ["Spores", [1, 9, 56]],
			["InsertUnit", [255, 50, 0, 0, 2, 2, 0]], ["SetGameControl", [1, 1]]]:
		var numbers: Array = row[1]
		program.instructions.append({"name": row[0], "num": PackedInt32Array(numbers)})
	h.equal("hd_preload.script_spawns", CharismaLibrary.script_spawns(program), [Vector2i(255, 50), Vector2i(255, 51),
		Vector2i(255, 52), Vector2i(255, 55), Vector2i(255, 56)], "every spawn command once, others ignored")
	h.equal("hd_preload.script_spawns_none", CharismaLibrary.script_spawns(null).size(), 0)


## [method _write_parts]'s boxes, but the head a dense sphere (a part a stand-in gains on).
func _write_dense_parts(path: String, names: PackedStringArray) -> Error:
	var scene: Node3D = Node3D.new()
	for name: String in names:
		if name == "M":
			continue
		var part: MeshInstance3D = MeshInstance3D.new()
		if name == "Kopf":
			var sphere: SphereMesh = SphereMesh.new()
			sphere.radius = 0.1
			sphere.height = 0.2
			sphere.radial_segments = 64
			sphere.rings = 32
			part.mesh = sphere
		else:
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(0.1, 0.1, 0.1)
			part.mesh = box
		part.name = name
		scene.add_child(part)
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var appended: Error = document.append_from_scene(scene, state)
	scene.free()
	if appended != OK:
		return appended
	return document.write_to_filesystem(state, path)


## Sprint 59, the integration of [method HdModels.follow]'s decision with real bodies: [method
## HdModels.largest_scale] over a real projection's frustum (a 50 degree camera on a 960 px view at the origin,
## looking down -Z) and [method HdModels.follow_scale] swapping every watched body's meshes. The frustum filter, the
## depth sign, a body cut by the frame's edge, the hysteresis band and the swap; the suite runs before the scene tree
## exists, so the tree reads in follow() itself (the camera's frustum, transform and window, the bodies' positions)
## are left to the in-game proofs.
func _hd_follow(h: TestHarness, model: CharismaModel, library: CharismaLibrary, material: Material) -> void:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radial_segments = 64
	sphere.rings = 32
	var dense: ArrayMesh = ArrayMesh.new()
	dense.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sphere.get_mesh_arrays())
	var light: ArrayMesh = HdModels.light_mesh(dense)
	var bodies: Array[CharismaBody] = []
	var models: HdModels = HdModels.open("user://no_such_models")
	for i: int in 2:
		var body: CharismaBody = CharismaBody.create(model, library)
		var meshes: Dictionary[String, Mesh] = {}
		for child: Node in body.get_children():
			meshes[String(child.name)] = dense
		body._replace({"meshes": meshes, "material": material, "light": {"Kopf": light}})
		models.watch(body)
		bodies.append(body)
	var projection: Projection = Projection.create_perspective(50.0, 4.0 / 3.0, 0.05, 200.0)
	var eye: Transform3D = Transform3D.IDENTITY
	var planes: Array[Plane] = []
	for plane: int in [Projection.PLANE_NEAR, Projection.PLANE_FAR, Projection.PLANE_LEFT, Projection.PLANE_TOP,
			Projection.PLANE_RIGHT, Projection.PLANE_BOTTOM]:
		planes.append(eye * projection.get_projection_plane(plane))
	var view: Transform3D = eye.affine_inverse()
	var focal: float = projection.y.y
	# 0.5 * focal * 960 = 1029 px per metre at 1 m: light below 150 (deeper than 6.86 m), full above 165 (nearer
	# than 6.24 m).
	var steps: Array = [
		["far", [Vector3(0.0, -0.5, -10.0)], true],
		["band_from_light", [Vector3(0.0, -0.5, -6.5)], true],
		["near", [Vector3(0.0, -0.5, -6.0)], false],
		["band_from_full", [Vector3(0.0, -0.5, -6.5)], false],
		["behind_ignored", [Vector3(0.0, -0.5, -10.0), Vector3(0.0, -0.5, 1.0)], true],
		["outside_ignored", [Vector3(0.0, -0.5, -10.0), Vector3(5.0, -0.5, -2.0)], true],
		["inside_counts", [Vector3(0.0, -0.5, -10.0), Vector3(0.5, -0.5, -2.0)], false],
		["nothing_in_view", [Vector3(5.0, -0.5, -2.0)], false],
		["far_again", [Vector3(0.0, -0.5, -10.0)], true],
		["head_in_frame", [Vector3(0.0, -0.5, -10.0), Vector3(0.0, -1.85, -3.0)], false],
	]
	var got: Array = []
	var want: Array = []
	for step: Array in steps:
		var points: Array = step[1]
		var feet: PackedVector3Array = PackedVector3Array(points)
		models.follow_scale(HdModels.largest_scale(planes, view, focal, 960, 0.05, feet))
		var all_follow: bool = true
		for body: CharismaBody in bodies:
			var kopf: MeshInstance3D = body.get_node(^"Kopf") as MeshInstance3D
			all_follow = all_follow and kopf.mesh == (light if models.light_shown else dense)
		got.append([step[0], models.light_shown, all_follow])
		want.append([step[0], step[2], true])
	h.equal("hd_follow.decisions", got, want, "every watched body follows the choice, step by step")
	# The frustum the test builds is the one the camera's is: the feet below the frame's bottom, the head inside.
	h.check("hd_follow.feet_below_the_frame", HdModels.largest_scale(planes, view, focal, 960, 0.05,
		PackedVector3Array([Vector3(0.0, -1.85, -3.0)])) > 300.0 and not planes[5].is_point_over(Vector3(0.0, -0.5, -3.0))
		and planes[5].is_point_over(Vector3(0.0, -1.85, -3.0)), "counted by its middle or head")
	for body: CharismaBody in bodies:
		body.free()


## The skinned replacement (`xxi.hd_model/2`): what it accepts, each refusal by
## name, and a body whose skeleton is posed with exactly what its part nodes
## get. *good* is the /1 record the rigid checks use; *at*'s maps are written.
## Answers the fixture paths it wrote, for the caller to remove.
func _hd_skinned(h: TestHarness, at: String, root: String, model: CharismaModel,
		library: CharismaLibrary, plain: CharismaBody,
		names: PackedStringArray, good: Dictionary) -> PackedStringArray:
	var bones: PackedStringArray = PackedStringArray()
	for bone: String in model.bones:
		bones.append(bone.replace(".", "_"))
	var joints: PackedStringArray = PackedStringArray(
		["Kopf", "Bip01 Kopf", "Oberkoerper"])
	var parts: PackedStringArray = names.duplicate()
	parts.remove_at(parts.find("M"))
	var written: PackedStringArray = PackedStringArray([at + "/skin.glb",
		at + "/stray.glb", at + "/twin.glb", at + "/bare.glb",
		at + "/unweighted.glb", at + "/twice.glb", at + "/parts.glb",
		at + "/beyond.glb", at + "/zero.glb", at + "/mixed.glb"])
	h.equal("hd_skinned.fixture_skin", _write_skinned(at + "/skin.glb", joints),
		OK)
	h.equal("hd_skinned.fixture_stray", _write_skinned(at + "/stray.glb",
		PackedStringArray(["Kopf", "Tail"])), OK)
	h.equal("hd_skinned.fixture_twin", _write_skinned(at + "/twin.glb", joints,
		2), OK)
	h.equal("hd_skinned.fixture_bare", _write_parts(at + "/bare.glb",
		PackedStringArray(["Kopf"])), OK)
	h.equal("hd_skinned.fixture_unweighted", _write_skinned(at + "/unweighted.glb",
		joints, 1, false), OK)
	h.equal("hd_skinned.fixture_twice", _write_skinned(at + "/twice.glb",
		joints, 1, true, true), OK)
	h.equal("hd_skinned.fixture_parts", _write_parts(at + "/parts.glb", parts), OK)
	h.equal("hd_skinned.fixture_beyond", _write_skinned(at + "/beyond.glb", joints,
		1, true, false, [0, 1, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0]), OK)
	h.equal("hd_skinned.fixture_zero", _write_skinned(at + "/zero.glb", joints,
		1, true, false, [], [0.5, 0.5, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0,
			0.0, 0.0, 0.0, 0.0]), OK)
	h.equal("hd_skinned.fixture_mixed", _write_skinned(at + "/mixed.glb", joints,
		1, true, false, [], [], true), OK)
	var record: Dictionary = good.duplicate(true)
	record["schema"] = HdModels.SCHEMA_SKINNED
	record["skin"] = "skin.glb"
	record.erase("meshes")
	# The fixture weights vertices to Kopf (and the unmeshed Bip01 Kopf) only:
	# every other part is hidden, as a part must be covered somehow.
	var uncovered: PackedStringArray = names.duplicate()
	uncovered.remove_at(uncovered.find("Kopf"))
	record["hidden"] = Array(uncovered)

	var accepted: Dictionary = _hd_record(at, record, names, bones)
	var skin: Dictionary = DictRead.as_dict(accepted.get("skin", {}))
	var accepted_problems: PackedStringArray = accepted["problems"]
	var binds: int = 0
	if skin.get("skin") is Skin:
		var made: Skin = skin["skin"]
		binds = made.get_bind_count()
	h.equal("hd_skinned.accepted", [accepted_problems,
		skin.get("joints", PackedStringArray()), binds,
		skin.get("mesh") is ArrayMesh and DictRead.as_int(accepted["triangles"]) > 0],
		[PackedStringArray(), joints, 3, true],
		"one skinned mesh, three joints, no rigid part needed")

	var refusals: Array = [
		["rigid_names_skin", {"schema": HdModels.SCHEMA}, "skin needs xxi.hd_model/2"],
		["skin_not_named", {"skin": null}, "skin is not named"],
		["skin_missing", {"skin": "gone.glb"}, "skin: no file gone.glb"],
		["no_skinned_mesh", {"skin": "bare.glb"}, "bare.glb holds no skinned mesh"],
		["two_skinned_meshes", {"skin": "twin.glb"}, "twin.glb holds 2 skinned meshes"],
		["joint_not_a_bone", {"skin": "stray.glb"},
			"stray.glb: joint 'Tail' is not a bone of P0_000"],
		["joint_twice", {"skin": "twice.glb"},
			"twice.glb: joint 'Kopf' is bound twice"],
		["no_weights", {"skin": "unweighted.glb"}, "has no bones or weights"],
		["meshes_named_but_missing", {"meshes": "gone.glb"}, "meshes: no file gone.glb"],
		# Oberkoerper is a joint, but no vertex is weighted to it.
		["part_uncovered", {"hidden": ["M"]},
			"part Oberkoerper is in neither meshes nor hidden, and skin.glb weights no vertex to it"],
		["joint_past_the_binds", {"skin": "beyond.glb"},
			"beyond.glb: surface 0 has 1 influences on joints past the 3 bound"],
		["vertex_without_weight", {"skin": "zero.glb"},
			"zero.glb: surface 0 has 1 vertices with no weight"],
		["unweighted_primitive", {"skin": "mixed.glb"},
			"mixed.glb: surface 1 has no bones or weights"],
	]
	for refusal: Array in refusals:
		var changed: Dictionary = record.duplicate(true)
		var edit: Dictionary = DictRead.as_dict(refusal[1])
		for key: String in edit:
			if edit[key] == null:
				changed.erase(key)
			else:
				changed[key] = edit[key]
		var answer: Dictionary = _hd_record(at, changed, names, bones)
		var problems: PackedStringArray = answer["problems"]
		var want: String = DictRead.as_string(refusal[2])
		h.check("hd_skinned.refused_" + DictRead.as_string(refusal[0]),
			"; ".join(problems).contains(want) and not answer.has("skin"),
			"%s: %s" % [want, "; ".join(problems)])
	# Two bones that read the same once "." is "_": the joint is refused.
	var doubled: PackedStringArray = bones.duplicate()
	doubled.append("Kopf")
	var clash: Dictionary = _hd_record(at, record, names, doubled)
	var clash_problems: PackedStringArray = clash["problems"]
	h.check("hd_skinned.refused_joint_names_two_bones",
		"; ".join(clash_problems).contains("joint 'Kopf' names 2 bones of P0_000")
		and not clash.has("skin"), "; ".join(clash_problems))
	# Rigid parts beside the skin are accepted and still drawn.
	var mixed: Dictionary = record.duplicate(true)
	mixed["meshes"] = "parts.glb"
	mixed["hidden"] = ["M"]
	var beside: Dictionary = _hd_record(at, mixed, names, bones)
	var beside_problems: PackedStringArray = beside["problems"]
	h.check("hd_skinned.rigid_parts_beside_the_skin", beside_problems.is_empty()
		and DictRead.as_dict(beside["meshes"]).get("Kopf") is Mesh,
		"; ".join(beside_problems))

	# Through the body. Inactive (any preset but ENHANCED) is the 1997 body.
	var _record: Dictionary = _hd_record(at, record, names, bones)
	var models: HdModels = HdModels.open(root)
	var off: CharismaBody = CharismaBody.create(model, library, models)
	var kopf_off: MeshInstance3D = off.get_node(^"Kopf") as MeshInstance3D
	h.check("hd_skinned.inactive_is_the_1997_body",
		off.get_node_or_null(^"HdSkeleton") == null
		and kopf_off.mesh == library.mesh(model.mesh_of("Kopf"))
		and kopf_off.layers == SunShadow.BODY_LAYER)
	off.free()
	models.active = true
	# A preset switch rebuilds every body (main.gd): build, free and build
	# again, and no node may be left behind.
	var before: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var first: CharismaBody = CharismaBody.create(model, library, models)
	var first_skinned: bool = first.get_node_or_null(^"HdSkeleton/HdSkin") != null
	first.free()
	models.active = false
	var plain_again: CharismaBody = CharismaBody.create(model, library, models)
	plain_again.free()
	models.active = true
	h.equal("hd_skinned.rebuild_leaves_no_node", [first_skinned,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)], [true, before],
		"skinned, then 1997, each built and freed")
	# A joint the skeleton refuses as a name leaves the 1997 body whole.
	var guarded: CharismaBody = CharismaBody.create(model, library)
	var refused_skin: Dictionary = {"joints": PackedStringArray(["Kopf:x"]),
		"mesh": ArrayMesh.new(), "skin": Skin.new(), "weighted": PackedStringArray()}
	var all_null: Dictionary = {}
	for name: String in names:
		all_null[name] = null
	guarded._replace({"meshes": all_null, "material": ShaderMaterial.new(),
		"skin": refused_skin})
	var kopf_guarded: MeshInstance3D = guarded.get_node(^"Kopf") as MeshInstance3D
	h.check("hd_skinned.unbuildable_skeleton_keeps_the_1997_body",
		guarded.get_node_or_null(^"HdSkeleton") == null
		and kopf_guarded.mesh == library.mesh(model.mesh_of("Kopf"))
		and guarded._joints.is_empty())
	guarded.free()
	var skinned: CharismaBody = CharismaBody.create(model, library, models)
	var drawn: MeshInstance3D = skinned.get_node_or_null(^"HdSkeleton/HdSkin") \
		as MeshInstance3D
	var skeleton: Skeleton3D = skinned.get_node_or_null(^"HdSkeleton") as Skeleton3D
	h.check("hd_skinned.body_has_the_skin", drawn != null and skeleton != null
		and drawn.layers == HdModels.LAYER and drawn.skin != null
		and drawn.material_override is ShaderMaterial
		and skeleton.get_bone_count() == joints.size()
		and skeleton.transform.is_equal_approx(Transform3D.IDENTITY)
		# The skin is drawn on this skeleton only when the path names it.
		and drawn.get_node_or_null(drawn.skeleton) == skeleton)
	var nothing: bool = true
	for bone: String in skinned._nodes:
		var node: MeshInstance3D = skinned._nodes[bone]
		nothing = nothing and node.mesh == null and node.layers == HdModels.LAYER
	h.check("hd_skinned.part_nodes_draw_nothing", nothing)
	if drawn == null or skeleton == null:
		skinned.free()
		return written
	var clip: CharismaClip = CharismaClip.from_document(
		CacheFixture.read_json("%s/animations/P0_M0_000.json"
			% CacheFixture.cache_dir()))
	for pose: Array in [["bind", null, 0.0], ["mid-clip", clip, clip.duration * 0.5]]:
		var label: String = DictRead.as_string(pose[0])
		var played: CharismaClip = pose[1]
		var time: float = DictRead.as_float(pose[2])
		plain.pose(played, time)
		skinned.pose(played, time)
		h.equal("hd_skinned.same_pivots_" + label, [skinned.part_position("M"),
			skinned.part_position("Kopf")], [plain.part_position("M"),
			plain.part_position("Kopf")], "the nodes are posed as without a skin")
		var head: MeshInstance3D = skinned._nodes["Kopf"]
		var posed: Skeleton3D = skeleton
		h.check("hd_skinned.meshed_joint_is_its_node_" + label,
			posed.get_bone_pose(0).is_equal_approx(head.transform),
			"%s vs %s" % [posed.get_bone_pose(0), head.transform])
		var expected: Transform3D = skinned._bone_transform(
			CharismaSkeleton.pose(model, played, time), "Bip01 Kopf", Vector2.ZERO)
		h.check("hd_skinned.unmeshed_joint_is_the_helper_" + label,
			posed.get_bone_pose(1).is_equal_approx(expected),
			"%s vs %s" % [posed.get_bone_pose(1), expected])
	# The drawn vertices follow the joints. The renderer's own readback
	# (bake_mesh_from_current_skeleton_pose) has no registered skin in a
	# headless run, so the skinning sum is taken here the way the renderer
	# takes it: the vertex's bind index from the mesh, the bind's name to the
	# skeleton bone, that bone's global pose times the bind pose. The
	# fixture's third vertex is weighted 1.0 to Kopf: drawn, it must sit where
	# the Kopf part node carries it, and not where it rests -- a skeleton path,
	# bind name or bind convention that went wrong would not give that.
	var arrays: Array = (drawn.mesh as ArrayMesh).surface_get_arrays(0)
	var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bound: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var corner: int = -1
	for index: int in rest.size():
		if rest[index].is_equal_approx(Vector3(0.0, 0.1, 0.0)):
			corner = index
	var got: Vector3 = Vector3.INF
	var want: Vector3 = Vector3.ZERO
	if corner >= 0:
		var bind: int = bound[corner * 4]
		var bone: int = skeleton.find_bone(drawn.skin.get_bind_name(bind))
		got = skeleton.get_bone_global_pose(bone) * drawn.skin.get_bind_pose(bind) 			* rest[corner]
		want = skinned._nodes["Kopf"].transform * rest[corner]
	h.check("hd_skinned.vertices_follow_the_joint", corner >= 0
		and drawn.get_node_or_null(drawn.skeleton) == skeleton
		and got.is_equal_approx(want) and not got.is_equal_approx(rest[corner]),
		"rest %s -> drawn %s, want %s" % [rest[corner] if corner >= 0 else Vector3.INF,
			got, want])
	skinned.free()
	return written


## A glTF holding *meshes* skinned meshes (one triangle each) on a skin over
## parentless joint nodes named *joints*, binds at identity, written by hand:
## the engine's own exporter drops a Skeleton3D's skin. *weighted* false leaves
## the joint indices and weights out; *repeat* lists the first joint twice;
## *joint_bytes* / *weights* replace the three vertices' JOINTS_0 / WEIGHTS_0;
## *plain* adds a second primitive without them.
func _write_skinned(path: String, joints: PackedStringArray, meshes: int = 1,
		weighted: bool = true, repeat: bool = false, joint_bytes: Array = [],
		weights: Array = [], plain: bool = false) -> Error:
	if joint_bytes.is_empty():
		joint_bytes = [0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0]
	if weights.is_empty():
		weights = [0.5, 0.5, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0]
	var data: StreamPeerBuffer = StreamPeerBuffer.new()
	for corner: Vector3 in [Vector3(0, 0, 0), Vector3(0.1, 0, 0), Vector3(0, 0.1, 0)]:
		data.put_float(corner.x)
		data.put_float(corner.y)
		data.put_float(corner.z)
	for byte: Variant in joint_bytes:
		data.put_u8(DictRead.as_int(byte))
	for weight: Variant in weights:
		data.put_float(DictRead.as_float(weight))
	for index: int in [0, 1, 2, 0]:
		data.put_u16(index)
	for bind: int in joints.size():
		for cell: int in 16:
			data.put_float(1.0 if cell % 5 == 0 else 0.0)
	var nodes: Array = [{"children": range(1, 1 + joints.size() + meshes)}]
	for joint: String in joints:
		nodes.append({"name": joint})
	for index: int in meshes:
		nodes.append({"name": "Body%d" % index, "mesh": 0, "skin": 0})
	var listed: Array = range(1, 1 + joints.size())
	if repeat:
		listed[1] = 1
	var attributes: Dictionary = {"POSITION": 0}
	if weighted:
		attributes["JOINTS_0"] = 1
		attributes["WEIGHTS_0"] = 2
	var json: Dictionary = {"asset": {"version": "2.0"}, "scene": 0,
		"scenes": [{"nodes": [0]}], "nodes": nodes, "skins": [{"joints": listed,
			"inverseBindMatrices": 4}],
		"meshes": [{"primitives": [{"attributes": attributes, "indices": 3}]
			+ ([{"attributes": {"POSITION": 0}, "indices": 3}] if plain else [])}],
		"buffers": [{"byteLength": data.data_array.size()}],
		"bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": 36},
			{"buffer": 0, "byteOffset": 36, "byteLength": 12},
			{"buffer": 0, "byteOffset": 48, "byteLength": 48},
			{"buffer": 0, "byteOffset": 96, "byteLength": 6},
			{"buffer": 0, "byteOffset": 104, "byteLength": 64 * joints.size()}],
		"accessors": [
			{"bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3",
				"min": [0, 0, 0], "max": [0.1, 0.1, 0]},
			{"bufferView": 1, "componentType": 5121, "count": 3, "type": "VEC4"},
			{"bufferView": 2, "componentType": 5126, "count": 3, "type": "VEC4"},
			{"bufferView": 3, "componentType": 5123, "count": 3, "type": "SCALAR"},
			{"bufferView": 4, "componentType": 5126, "count": joints.size(),
				"type": "MAT4"}]}
	var text: PackedByteArray = JSON.stringify(json).to_utf8_buffer()
	while text.size() % 4 != 0:
		text.append(0x20)
	var binary: PackedByteArray = data.data_array
	while binary.size() % 4 != 0:
		binary.append(0)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_32(0x46546C67)
	file.store_32(2)
	file.store_32(12 + 8 + text.size() + 8 + binary.size())
	file.store_32(text.size())
	file.store_32(0x4E4F534A)
	file.store_buffer(text)
	file.store_32(binary.size())
	file.store_32(0x004E4942)
	file.store_buffer(binary)
	file.close()
	return OK


## Write *record* (null: a file that is not JSON) and load it.
func _hd_record(at: String, record: Variant, names: PackedStringArray,
		bones: PackedStringArray = PackedStringArray()) -> Dictionary:
	var file: FileAccess = FileAccess.open(at + "/" + HdModels.RECORD_NAME,
		FileAccess.WRITE)
	file.store_string("{" if record == null else JSON.stringify(record))
	file.close()
	return HdModels.load_model(at.get_base_dir(), at.get_file(), names, bones)


## A glTF holding one small box per name, as a replacement's parts; *moved*
## names a part placed off its bone's frame, and *turned* turns the one node
## all the parts hang under (an exporter's wrapper).
func _write_parts(path: String, names: PackedStringArray,
		moved: String = "", turned: bool = false) -> Error:
	var scene: Node3D = Node3D.new()
	if turned:
		scene.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	for name: String in names:
		var part: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.1, 0.1, 0.1)
		part.mesh = box
		part.name = name
		if name == moved:
			part.position = Vector3(0.0, 0.3, 0.0)
		scene.add_child(part)
	var document: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var appended: Error = document.append_from_scene(scene, state)
	scene.free()
	if appended != OK:
		return appended
	return document.write_to_filesystem(state, path)


## `aAttackUnit`'s body aim (docs/22 section 7.1 step 5): which of the four
## classes does what, and the look-at `0x0042CAC0` builds.
func _aim(h: TestHarness) -> void:
	var at: Vector3i = Vector3i(0, 0, 1000)
	var level_to: Vector3i = Vector3i(3200 * 4, 3200, 1000 + 3200)
	var high_to: Vector3i = Vector3i(3200 * 4, 3200, 1000 + 3201)
	var height: int = 2400
	var raised: Vector3i = Vector3i(high_to.x, high_to.y, high_to.z + height / 2)
	var cases: Array = [
		["class_1_near_is_level", 0, 0, level_to, AttackAim.MODE_LOOK,
			Vector3i(level_to.x, level_to.y, at.z)],
		["class_1_far_half_height_weapon", 1, 5, high_to, AttackAim.MODE_LOOK,
			raised],
		["class_1_far_weapon_46_does_nothing", 2, 46, high_to,
			AttackAim.MODE_NONE, at],
		["class_1_far_fixed_part_aim", 3, 42, high_to, AttackAim.MODE_PART,
			Vector3i(high_to.x, high_to.y, high_to.z + 9600)],
		["class_1_far_other_weapon_aims_the_part", 21, 0, high_to,
			AttackAim.MODE_PART, raised],
		["class_2_far_looks_half_way_up", 30, 0, high_to, AttackAim.MODE_LOOK,
			raised],
		["class_3_far_stays_level", 55, 0, high_to, AttackAim.MODE_LOOK,
			Vector3i(high_to.x, high_to.y, at.z)],
		["class_4_never_aims", 62, 0, level_to, AttackAim.MODE_NONE, at],
	]
	for entry: Variant in cases:
		var c: Array = entry
		var type_id: int = c[1]
		var weapon: int = c[2]
		var to_cell: Vector3i = c[3]
		var plan: Dictionary = AttackAim.plan(type_id, weapon, at, to_cell,
			height)
		h.equal("aim.plan.%s" % c[0], [plan["mode"], plan["target"]],
			[c[4], c[5]])

	# **The convention, pinned against the octant builder.** A level look-at
	# along an octant must be exactly the body `0x0042C900` places for that
	# facing: `look * charisma_offset == charisma_yaw_basis(angle)`.
	var worst: float = 0.0
	for facing: int in range(UnitsView.FACING_ANGLES.size()):
		var angle: int = UnitsView.FACING_ANGLES[facing]
		var turn: float = float(angle) / 4096.0 * TAU
		var to: Vector3i = Vector3i(roundi(sin(turn) * 32000.0),
			roundi(cos(turn) * 32000.0), 0)
		var look: Basis = AttackAim.look_basis(Vector3i.ZERO, to,
			Basis.IDENTITY) * WorldSpace.charisma_offset()
		var want: Basis = WorldSpace.charisma_yaw_basis(angle)
		for axis: int in range(3):
			worst = maxf(worst, (look[axis] - want[axis]).length())
	h.check("aim.level_look_is_the_octant_placement", worst < 1e-3,
		"worst column error %.5f over the eight facings" % worst)
	# The body's authored forward lies on the exact line, pitch included, and
	# the frame stays upright and right-handed.
	for to: Vector3i in [Vector3i(12800, 3200, 0), Vector3i(-3200, 9600, 6400),
			Vector3i(4000, -7000, -5000)]:
		var body_basis: Basis = AttackAim.look_basis(Vector3i.ZERO, to,
			Basis.IDENTITY) * WorldSpace.charisma_offset()
		var forward: Vector3 = body_basis * CharismaBody.AUTHORED_FORWARD
		var line: Vector3 = WorldSpace.to_godot_v(Vector3(to)).normalized()
		h.check("aim.forward_on_the_line.%d_%d_%d" % [to.x, to.y, to.z],
			forward.distance_to(line) < 1e-4
				and (body_basis * Vector3.UP).y > 0.0
				and absf(body_basis.determinant() - 1.0) < 1e-4,
			"forward %s, line %s" % [forward, line])
	# The engine placement the octant builder writes is what the body draws:
	# `engine_matrix(P)` -- no transpose -- is `charisma_yaw_basis`.
	var placement_worst: float = 0.0
	for angle: int in UnitsView.FACING_ANGLES:
		var drawn: Basis = WorldSpace.engine_matrix(
			AttackAim.placement_for(angle, Vector3i.ZERO)).basis
		var want_basis: Basis = WorldSpace.charisma_yaw_basis(angle)
		for axis: int in range(3):
			placement_worst = maxf(placement_worst,
				(drawn[axis] - want_basis[axis]).length())
	h.check("aim.placement_is_the_octant_body", placement_worst < 1e-5,
		"worst column error %s over the eight facings" % str(placement_worst))
	_spine_aim_cases(h)
	h.equal("aim.a_target_overhead_keeps_the_facing",
		AttackAim.look_basis(Vector3i.ZERO, Vector3i(0, 0, 5000),
			WorldSpace.yaw_basis(1024)), WorldSpace.yaw_basis(1024))


## `0x0042CD80` against the running original: every captured target's
## inputs through [method AttackAim.spine_local], held to the matrix the
## engine wrote (`presentation_gold.py --emit-aim-cases`).
func _spine_aim_cases(h: TestHarness) -> void:
	if not FileAccess.file_exists(AIM_CASES):
		h.check("aim.spine_fixture", false,
			"run python3 tools/presentation_gold.py --emit-aim-cases "
			+ "tests/fixtures/presentation/cases_aim.json")
		return
	var document: Dictionary = CacheLoader.read_json(AIM_CASES)
	if not h.equal("aim.spine_schema", document.get("schema"), AIM_SCHEMA):
		return
	var tolerance: float = DictRead.as_float(document["tolerance"])
	var cases: Array = DictRead.as_array(document["cases"])
	var worst: float = 0.0
	var matched: int = 0
	for entry: Variant in cases:
		var c: Dictionary = entry
		var target: PackedInt32Array = DictRead.to_int32(c["target"])
		var got: PackedFloat64Array = AttackAim.spine_local(
			PackedFloat64Array(DictRead.as_array(c["placement"])),
			PackedFloat64Array(DictRead.as_array(c["parent_world"])),
			PackedFloat64Array(DictRead.as_array(c["local"])),
			Vector3i(target[0], target[1], target[2]))
		var want: PackedFloat64Array = PackedFloat64Array(
			DictRead.as_array(c["written"]))
		var diff: float = 0.0
		for k: int in range(16):
			diff = maxf(diff, absf(got[k] - want[k]))
		worst = maxf(worst, diff)
		if diff < tolerance:
			matched += 1
	h.check("aim.spine_matches_the_engine",
		cases.size() >= AIM_LEAST_CASES and matched == cases.size(),
		"%d/%d within %s, worst %s" % [matched, cases.size(), str(tolerance),
			str(worst)])


## The aim on a real body, through [method UnitsView.fire]: the whole model
## turned onto the exact line (a level target, one field off the octant's
## axis), the node left on the octant, and the octant back once the shot
## rests. Then the spine hold of [method CharismaBody.aim_spine]: the chest
## moves, the feet do not, and a release puts the pose back.
func _aimed_body(h: TestHarness, world: World, slot: int, x: int, y: int,
		step: int) -> void:
	var cache_dir: String = CacheFixture.cache_dir()
	var document: Dictionary = CacheFixture.read_json(
		"%s/models/P0_000.json" % cache_dir)
	if document.is_empty():
		h.check("aimed.model_present", false, "the cache carries no P0_000")
		return
	var model: CharismaModel = CharismaModel.from_document(document)
	var library: CharismaLibrary = CharismaLibrary.open(cache_dir,
		CacheFixture.texture_index("A00"), "_C_140")
	var body: CharismaBody = CharismaBody.create(model, library)
	if body == null:
		h.check("aimed.body_builds", false, "no mesh for P0_000 in this cache")
		return
	var units: UnitsView = UnitsView.new()
	units.shown_ref = world
	var node: Node3D = Node3D.new()
	node.name = "unit_%d" % slot
	units.add_child(node)
	node.add_child(body)
	units.bodies[slot] = body
	var clip: CharismaClip = null
	units.states[slot] = CharismaState.create(body, clip, clip, clip)
	# A target within a field of the shooter's height, one field off the
	# octant's axis: the level look-at, not class 1's spine aim.
	var here: int = DictRead.as_int(world.cell_view(x, y)["height"])
	var tx: int = -1
	var ty: int = -1
	for dy: int in [1, -1, 2, -2]:
		for dx: int in [step, -step]:
			var cell: Dictionary = world.cell_view(x + dx, y + dy)
			if tx < 0 and not cell.is_empty() and absi(DictRead.as_int(
					cell["height"]) - here) <= AttackAim.NEAR_HEIGHT:
				tx = x + dx
				ty = y + dy
	if tx < 0:
		h.check("aimed.level_target", false, "no level cell off the axis")
		units.free()
		return
	var _length: float = units.fire(slot, tx, ty)
	var from: Vector3i = Vector3i(x, y, 0) * WorldSpace.WORLD_UNITS_PER_FIELD
	var line: Vector3 = WorldSpace.to_godot_v(Vector3(
		(tx - x) * WorldSpace.WORLD_UNITS_PER_FIELD,
		(ty - y) * WorldSpace.WORLD_UNITS_PER_FIELD, 0.0)).normalized()
	var forward: Vector3 = (node.basis * body.basis) \
		* CharismaBody.AUTHORED_FORWARD
	h.check("aimed.the_body_is_on_the_line",
		units.aim_mode_of(slot) == AttackAim.MODE_LOOK
			and forward.distance_to(line) < 1e-4,
		"mode %s, forward %s, line %s" % [units.aim_mode_of(slot), forward,
			line])
	var facing: int = Combat.direction(x, y, tx, ty)
	h.check("aimed.the_node_keeps_the_octant",
		node.basis.is_equal_approx(WorldSpace.yaw_basis(
			UnitsView.FACING_ANGLES[facing])), "the ground marker's frame")
	units.rest(slot)
	var rested: Vector3 = (node.basis * body.basis) \
		* CharismaBody.AUTHORED_FORWARD
	var octant: Vector3 = WorldSpace.charisma_yaw_basis(UnitsView.FACING_ANGLES[
		facing]) * CharismaBody.AUTHORED_FORWARD
	h.check("aimed.rest_puts_the_octant_back",
		units.aim_count() == 0 and rested.distance_to(octant) < 1e-4,
		"forward %s, octant %s" % [rested, octant])

	# The spine hold, on the same body.
	body.pose(null, 0.0)
	var head: Vector3 = body.part_position("Kopf")
	var foot: Vector3 = body.part_position("Fuss_R")
	var held: Dictionary[String, PackedFloat64Array] = body.aim_spine(
		AttackAim.placement_for(0, from), from + Vector3i(0, 16000, 9600))
	# **No pose in between**: a clip standing at its note poses nothing, so
	# the hold has to redraw the pose itself -- else a body rebuilt mid-shot
	# stands untilted until the resume.
	h.check("aimed.the_spine_is_held",
		held.has("Bip01 Wirbelsäule")
			and body.part_position("Kopf").distance_to(head) > 0.01
			and body.part_position("Fuss_R").distance_to(foot) < 1e-6,
		"held %s; the head moved %.3f m" % [held.keys(),
			body.part_position("Kopf").distance_to(head)])
	body.release_aim()
	h.check("aimed.release_restores_the_pose",
		body.part_position("Kopf").distance_to(head) < 1e-6,
		"0x004960F5 detaches the movement")
	# The rebuild's order: the state poses the fresh body first, the held
	# rotation arrives after it, and nothing poses again before the resume.
	body.pose(null, 0.0)
	body.hold_rotations(held)
	h.check("aimed.a_rebuilt_body_takes_the_hold_at_once",
		body.part_position("Kopf").distance_to(head) > 0.01,
		"the head moved %.3f m" % body.part_position("Kopf").distance_to(head))
	body.release_aim()
	units.free()


## Sprint 99: shared pages ("Shared pages" in [HdModels]' header) -- a map given as a base page in a `_shared` folder
## plus a patch pasted at its place loads as the very page the composed PNG gives (same texels after the size limit,
## mipmaps and compression); a base alone is the base; each fault is refused by name. Answers the files it wrote.
func _hd_shared(h: TestHarness, at: String, root: String, names: PackedStringArray,
		good: Dictionary) -> PackedStringArray:
	var shared: String = root + "/_shared"
	var _made: Error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shared))
	var written: PackedStringArray = PackedStringArray()
	var colours: Dictionary[String, Color] = {"albedo": Color(0.8, 0.2, 0.1), "orm": Color(1.0, 0.6, 0.0),
		"normal": Color(0.5, 0.5, 1.0)}
	var composed: Dictionary = {}
	var based: Dictionary = {}
	var plain_full: Dictionary = {}
	var plain_base: Dictionary = {}
	for map: String in colours:
		var base: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGB8)
		base.fill(colours[map])
		var patch: Image = Image.create_empty(3, 2, false, Image.FORMAT_RGB8)
		patch.fill(Color(0.1, 0.9, 0.3))
		var full: Image = base.duplicate() as Image
		full.blit_rect(patch, Rect2i(0, 0, 3, 2), Vector2i(12, 13))
		h.equal("hd_shared.fixture_" + map, [base.save_png("%s/%s.png" % [shared, map]),
			patch.save_png("%s/%s_patch.png" % [at, map]), full.save_png("%s/%s_full.png" % [at, map])], [OK, OK, OK])
		written.append_array(PackedStringArray(["%s/%s.png" % [shared, map], "%s/%s_patch.png" % [at, map],
			"%s/%s_full.png" % [at, map]]))
		composed[map] = {"base": "../_shared/%s.png" % map, "patch": "%s_patch.png" % map, "at": [12, 13]}
		based[map] = {"base": "../_shared/%s.png" % map}
		plain_full[map] = "%s_full.png" % map
		plain_base[map] = "../_shared/%s.png" % map
	# A faulty patch: RGBA on the RGB base (would lose its alpha). (Bytes that are no PNG are refused as on the plain
	# path, but the engine's decoder prints errors that the suite's runtime gate counts, so no case here.)
	var rgba: Image = Image.create_empty(3, 2, false, Image.FORMAT_RGBA8)
	rgba.fill(Color(0.1, 0.9, 0.3, 0.5))
	h.equal("hd_shared.fixture_rgba", rgba.save_png(at + "/albedo_rgba.png"), OK)
	written.append(at + "/albedo_rgba.png")
	written.append(shared)
	# Per record form: its problems, its texture summary, and each map's texels as uploaded.
	var faults: Array[String] = []
	var summaries: Array[String] = []
	var texels: Array[Array] = []
	for maps: Dictionary in [composed, plain_full, based, plain_base]:
		var record: Dictionary = good.duplicate(true)
		record["textures"] = maps
		var answer: Dictionary = _hd_record(at, record, names)
		var problems: PackedStringArray = answer["problems"]
		faults.append("; ".join(problems))
		summaries.append(DictRead.as_string(answer.get("textures", "")))
		var material: ShaderMaterial = null
		if answer.get("material") is ShaderMaterial:
			material = answer["material"]
		var datas: Array[PackedByteArray] = []
		for map: String in colours:
			var page: Texture2D = null
			if material != null and material.get_shader_parameter(StringName(map + "_map")) is Texture2D:
				page = material.get_shader_parameter(StringName(map + "_map"))
			datas.append(page.get_image().get_data() if page != null else PackedByteArray())
		texels.append(datas)
	var same: bool = true
	for i: int in colours.size():
		var made: PackedByteArray = texels[0][i]
		same = same and not made.is_empty() and made == texels[1][i] and texels[2][i] == texels[3][i] \
			and made != texels[2][i]
	h.check("hd_shared.composed_is_the_page", faults[0].is_empty() and faults[2].is_empty() and same
		and summaries[0].contains("albedo 16") and summaries[0].contains("shared+patch")
		and not summaries[2].contains("+patch"),
		"base + patch = the composed PNG's page; base alone = the base's page: %s / %s / %s / %s"
		% [faults[0], faults[2], summaries[0], summaries[2]])
	# Each fault named; the albedo entry changed, the others composed as above.
	var refusals: Array = [
		["outside", {"base": "../../elsewhere.png"}, "is outside the models folder"],
		["not_png", {"base": "../_shared/albedo.dds"}, "is not a PNG"],
		["missing", {"base": "../_shared/gone.png"}, "textures.albedo.base: no file"],
		["no_base", {"patch": "albedo_patch.png", "at": [12, 13]}, "textures.albedo.base is not a file name"],
		["patch_alone", {"base": "../_shared/albedo.png", "patch": "albedo_patch.png"}, "patch and at go together"],
		["at_fraction", {"base": "../_shared/albedo.png", "patch": "albedo_patch.png", "at": [12.5, 13]},
			"textures.albedo.at is not [x, y]"],
		["at_negative", {"base": "../_shared/albedo.png", "patch": "albedo_patch.png", "at": [-1, 13]},
			"textures.albedo.at is not [x, y]"],
		["unknown", {"base": "../_shared/albedo.png", "page": 1}, "unknown field page"],
		["no_fit", {"base": "../_shared/albedo.png", "patch": "albedo_patch.png", "at": [14, 13]}, "does not fit on"],
		["patch_format", {"base": "../_shared/albedo.png", "patch": "albedo_rgba.png", "at": [12, 13]},
			"albedo_rgba.png is image format"],
		["patch_dds", {"base": "../_shared/albedo.png", "patch": "albedo_patch.dds", "at": [12, 13]},
			"textures.albedo.patch: albedo_patch.dds is not a PNG"],
		["backslash", {"base": "..\\_shared\\albedo.png"}, "is not a relative path with /"],
		["absolute", {"base": ProjectSettings.globalize_path(shared + "/albedo.png")},
			"is not a relative path with /"],
	]
	for refusal: Array in refusals:
		var record: Dictionary = good.duplicate(true)
		var maps: Dictionary = composed.duplicate(true)
		maps["albedo"] = refusal[1]
		record["textures"] = maps
		var problems: PackedStringArray = _hd_record(at, record, names)["problems"]
		var want: String = DictRead.as_string(refusal[2])
		h.check("hd_shared.refused_" + DictRead.as_string(refusal[0]), "; ".join(problems).contains(want),
			"%s: %s" % [want, "; ".join(problems)])
	var _restored: Dictionary = _hd_record(at, good, names)
	return written
