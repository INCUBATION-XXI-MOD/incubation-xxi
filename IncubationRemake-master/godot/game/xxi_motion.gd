class_name XxiMotion
extends RefCounted

## Smooth motion for the XXI picture only (`--xxi-off=motion` leaves it out). Two parts:
##
## * the camera's flight, whose 1997 steps come 20 times a second, is drawn between two steps ([method camera]);
## * a body that changes clip, wraps one, or turns by an octant in one frame is drawn easing into its new pose and
##   heading ([method bodies]): the difference between what was drawn and what is now true fades over a moment, on top of
##   the true motion, which is never delayed.
##
## **Only the drawing.** The rig's integers, the clips' clocks, the walks and the world are never written, and
## [method restore] puts the true transforms back at the start of the next frame, before anything reads a muzzle or a
## part. The unit's node (it carries the ground marker) is never touched, only the body under it.

const OFF_NAME: String = "motion"
## How long a pose and a turn take to ease in, in seconds.
const POSE_SECONDS: float = 0.14
const TURN_SECONDS: float = 0.15
## The least time an ease gets when a shot's flash is near, in seconds.
const LEAST_SECONDS: float = 0.04
## Smaller jumps than these are left alone: ordinary motion between two frames.
const POSE_DEGREES: float = 3.0
const POSE_SHIFT: float = 1.0
const TURN_DEGREES: float = 5.0


## What was drawn for one slot, and what is still fading.
class Slot extends RefCounted:
	var body: CharismaBody = null
	var body_id: int = 0
	var model: CharismaModel = null
	var frame: int = -1
	var clip: CharismaClip = null
	var time: float = 0.0
	var held: Dictionary = {}
	## The skeleton drawn last, its root already without the walk's own travel.
	var drawn: CharismaSkeleton = null
	## Bone -> what is added to the true pose at full strength.
	var turns: Dictionary[String, Quaternion] = {}
	var shifts: Dictionary[String, Vector3] = {}
	var pose_age: float = 0.0
	var pose_length: float = 0.0
	## The body's heading in the units' space.
	var true_look: Quaternion = Quaternion.IDENTITY
	var drawn_look: Quaternion = Quaternion.IDENTITY
	var has_look: bool = false
	var look_offset: Quaternion = Quaternion.IDENTITY
	var look_age: float = 0.0
	var look_length: float = 0.0
	## What [method XxiMotion.restore] undoes.
	var pose_put: bool = false
	var true_posed: CharismaSkeleton = null
	var true_travel: Vector2 = Vector2.ZERO
	var look_put: bool = false
	var true_basis: Basis = Basis.IDENTITY
	var put_basis: Basis = Basis.IDENTITY


var _slots: Dictionary[int, Slot] = {}
var _frame: int = 0
var _units_id: int = 0
# The camera's last drawn frame.
var _rig_id: int = 0
var _was_flying: bool = false
var _last_eye: Vector3i = Vector3i.ZERO
var _last_target: Vector3i = Vector3i.ZERO
var _last_eye_goal: Vector3i = Vector3i.ZERO
var _last_target_goal: Vector3i = Vector3i.ZERO
var _drawn_eye: Vector3 = Vector3.ZERO
var _drawn_target: Vector3 = Vector3.ZERO
var _from_eye: Vector3 = Vector3.ZERO
var _from_target: Vector3 = Vector3.ZERO
var _join: float = 1.0


## The layer, or null when the arguments leave it out.
static func create(args: PackedStringArray) -> XxiMotion:
	return null if XxiLighting.off_from_args(args).has(OFF_NAME) else XxiMotion.new()


## Forget everything drawn, after [method restore].
func clear() -> void:
	restore()
	_slots.clear()
	if _was_flying and is_instance_id_valid(_rig_id):
		(instance_from_id(_rig_id) as CameraRig).reapply()
	_was_flying = false
	_rig_id = 0


# --- the camera -------------------------------------------------------------

## Draw a flying *rig* between its last step and its next. Call after its `advance`; every later write of the rig puts
## the true placement back by itself.
func camera(rig: CameraRig, delta: float) -> void:
	var here_eye: Vector3 = _point(rig._eye)
	var here_target: Vector3 = _point(rig._target)
	var flying: bool = rig.is_flying() and not rig._free_looking
	var same: bool = _rig_id == rig.get_instance_id()
	if flying:
		var part: float = clampf(rig._carry, 0.0, 1.0)
		var eye: Vector3 = here_eye.lerp(_point(CameraRig.flight_step(rig._eye, rig._eye_goal, rig._fast)), part)
		var target: Vector3 = here_target.lerp(
			_point(CameraRig.flight_step(rig._target, rig._target_goal, rig._fast)), part)
		# A flight sent elsewhere on its way starts from where the picture was, not from the step before it.
		if same and _was_flying and (rig._eye_goal != _last_eye_goal or rig._target_goal != _last_target_goal):
			_join = 0.0 if _follows(rig) else 1.0
			_from_eye = _drawn_eye
			_from_target = _drawn_target
		elif not _was_flying:
			_join = 1.0
		if _join < 1.0:
			_join = minf(_join + delta * CameraRig.FRAMES_PER_SECOND, 1.0)
			eye = _from_eye.lerp(eye, _join)
			target = _from_target.lerp(target, _join)
		_place(rig, eye, target)
		_drawn_eye = eye
		_drawn_target = target
	else:
		# A flight that stopped without a last write of the rig would leave the eased view on screen.
		if same and _was_flying:
			rig.reapply()
		_drawn_eye = here_eye
		_drawn_target = here_target
	_rig_id = rig.get_instance_id()
	_was_flying = flying
	_last_eye = rig._eye
	_last_target = rig._target
	_last_eye_goal = rig._eye_goal
	_last_target_goal = rig._target_goal


## Whether the rig is where the last frame left it, or one step on: not a cut.
func _follows(rig: CameraRig) -> bool:
	return (rig._eye == _last_eye and rig._target == _last_target) \
		or (rig._eye == CameraRig.flight_step(_last_eye, rig._eye_goal, rig._fast)
			and rig._target == CameraRig.flight_step(_last_target, rig._target_goal, rig._fast))


static func _point(at: Vector3i) -> Vector3:
	return WorldSpace.to_godot(at.x, at.y, at.z)


## Move the rig's own placement by the difference between the eased and the true step. The rig places itself first, so
## whatever it adds to the plain step (a raised eye, a turned top view, a wall kept clear) stays in the picture.
static func _place(rig: CameraRig, eye: Vector3, target: Vector3) -> void:
	rig.reapply()
	var by_eye: Vector3 = eye - _point(rig._eye)
	var by_target: Vector3 = target - _point(rig._target)
	var was: Vector3 = _point(rig._target) - _point(rig._eye)
	var now: Vector3 = target - eye
	rig.position += by_target
	var camera_node: Camera3D = rig.camera()
	if camera_node == null:
		return
	var turn: Basis = Basis.IDENTITY
	if was.length_squared() > 0.000001 and now.length_squared() > 0.000001:
		turn = Basis(Quaternion(was.normalized(), now.normalized()))
	camera_node.transform = Transform3D(turn * camera_node.transform.basis,
		camera_node.transform.origin + by_eye - by_target)


# --- the bodies -------------------------------------------------------------

## Put back the true pose and heading of every body drawn eased last frame. What the game has written since is newer
## and stays. Call before anything of the frame reads a transform.
func restore() -> void:
	for slot: int in _slots:
		var s: Slot = _slots[slot]
		if is_instance_id_valid(s.body_id):
			if s.pose_put and s.body._posed == s.true_posed:
				s.body.apply(s.true_posed, s.true_travel)
			if s.look_put and s.body.basis == s.put_basis:
				s.body.basis = s.true_basis
		s.pose_put = false
		s.look_put = false


## Draw *units*' bodies for this frame. Call last, after everything that reads or writes a body.
func bodies(units: UnitsView, delta: float) -> void:
	_frame += 1
	if _units_id != units.get_instance_id():
		_slots.clear()
		_units_id = units.get_instance_id()
	for slot: int in _slots.keys():
		if not units.bodies.has(slot):
			var _gone: bool = _slots.erase(slot)
	for slot: int in units.bodies:
		var body: CharismaBody = units.bodies[slot]
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			continue
		if not _slots.has(slot):
			_slots[slot] = Slot.new()
		var s: Slot = _slots[slot]
		var follows: bool = s.frame == _frame - 1 and s.model == body._model
		if not follows:
			s.pose_length = 0.0
			s.look_length = 0.0
			s.has_look = false
			s.drawn = null
		s.body = body
		s.body_id = body.get_instance_id()
		s.model = body._model
		s.frame = _frame
		var room: float = _room(units.states[slot] if units.states.has(slot) else null)
		_pose(s, delta, room)
		_look(s, delta, room)


## How long an ease may last: a shot's body stands true before its flash.
static func _room(state: CharismaState) -> float:
	if state == null or state.mode != CharismaState.Mode.FIRE or not state._running \
			or state._stop_at < 0.0 or state._speed <= 0.0:
		return INF
	return maxf(LEAST_SECONDS,
		0.9 * (state._stop_at - state._time) / (state._speed * CharismaState.FRAMES_PER_SECOND))


func _pose(s: Slot, delta: float, room: float) -> void:
	var body: CharismaBody = s.body
	var posed: CharismaSkeleton = body._posed
	if posed == null:
		s.drawn = null
		s.pose_length = 0.0
		return
	var travel: Vector2 = Vector2.ZERO
	if body._pose_in_place and body._pose_clip != null and body._origin != null:
		travel = CharismaBody.stride(body._model, body._origin, posed)
	var cut: bool = s.drawn != null and (body._pose_clip != s.clip or body._pose_time < s.time
		or body._held_rotations != s.held)
	s.clip = body._pose_clip
	s.time = body._pose_time
	s.held = body._held_rotations.duplicate()
	var fresh: bool = false
	if cut:
		fresh = _measure(s, posed, travel)
		if fresh:
			s.pose_age = 0.0
			s.pose_length = minf(POSE_SECONDS, room)
	if s.pose_length > 0.0:
		s.pose_age += delta
		var left: float = 1.0 - smoothstep(0.0, s.pose_length, s.pose_age)
		if left <= 0.0:
			s.pose_length = 0.0
		else:
			var eased: CharismaSkeleton = _blend(s, posed, travel, left)
			body.apply(eased, Vector2.ZERO)
			# The aim and the next frame read the true pose, never the drawn one.
			body._posed = posed
			s.pose_put = true
			s.true_posed = posed
			s.true_travel = travel
			s.drawn = eased
			return
	s.drawn = posed if travel == Vector2.ZERO else _blend(s, posed, travel, 0.0)


## Measure the drawn pose against the true one; whether the jump is worth easing.
static func _measure(s: Slot, posed: CharismaSkeleton, travel: Vector2) -> bool:
	var turns: Dictionary[String, Quaternion] = {}
	var shifts: Dictionary[String, Vector3] = {}
	var widest: float = 0.0
	var farthest: float = 0.0
	for bone: String in posed._local:
		if not s.drawn._local.has(bone):
			return false
		var to: PackedFloat64Array = posed._local[bone]
		var from: PackedFloat64Array = s.drawn._local[bone]
		var shift: Vector3 = CharismaTrack.mat_translation(from) - _origin_of(posed, bone, travel)
		var turn: Quaternion = Quaternion.IDENTITY
		var a: Basis = _basis_of(from)
		var b: Basis = _basis_of(to)
		if a.determinant() > 0.0001 and b.determinant() > 0.0001:
			turn = (a.get_rotation_quaternion() * b.get_rotation_quaternion().inverse()).normalized()
			widest = maxf(widest, turn.angle_to(Quaternion.IDENTITY))
		farthest = maxf(farthest, shift.length())
		turns[bone] = turn
		shifts[bone] = shift
	if rad_to_deg(widest) < POSE_DEGREES and farthest < POSE_SHIFT:
		return false
	s.turns = turns
	s.shifts = shifts
	return true


## The true pose with *left* of the measured difference still on it.
static func _blend(s: Slot, posed: CharismaSkeleton, travel: Vector2, left: float) -> CharismaSkeleton:
	var out: CharismaSkeleton = CharismaSkeleton.new()
	out._model = posed._model
	out._offset = posed._offset
	out._visible = posed._visible
	for bone: String in posed._local:
		var m: PackedFloat64Array = posed._local[bone].duplicate()
		var at: Vector3 = _origin_of(posed, bone, travel)
		if left > 0.0:
			var turn: Quaternion = Quaternion.IDENTITY.slerp(s.turns[bone], left)
			var turned: Basis = Basis(turn) * _basis_of(m)
			for row: int in 3:
				for column: int in 3:
					m[row * 4 + column] = turned[column][row]
			at += s.shifts[bone] * left
		m[3] = at.x
		m[7] = at.y
		m[11] = at.z
		out._local[bone] = m
	for bone: String in posed._local:
		var _world: PackedFloat64Array = out._accumulate(bone)
	return out


## A bone's local place; the walk's own travel comes off the bones that hang on nothing.
static func _origin_of(posed: CharismaSkeleton, bone: String, travel: Vector2) -> Vector3:
	var at: Vector3 = CharismaTrack.mat_translation(posed._local[bone])
	if not posed._local.has(posed._model.parent_of.get(bone, "")):
		at -= Vector3(travel.x, travel.y, 0.0)
	return at


## The 3x3 of a 16-float row-major matrix, in the engine's own axes.
static func _basis_of(m: PackedFloat64Array) -> Basis:
	return Basis(Vector3(m[0], m[4], m[8]), Vector3(m[1], m[5], m[9]), Vector3(m[2], m[6], m[10]))


func _look(s: Slot, delta: float, room: float) -> void:
	var node: Node3D = s.body.get_parent() as Node3D
	# A tumbling body ([method UnitsView.tumble]) is already moved every frame, and tilted.
	if node == null or node.basis.y.normalized().dot(Vector3.UP) < 0.999 or node.basis.determinant() <= 0.0001 \
			or s.body.basis.determinant() <= 0.0001:
		s.has_look = false
		s.look_length = 0.0
		return
	var whole: Basis = node.basis * s.body.basis
	var look: Quaternion = whole.get_rotation_quaternion()
	if s.has_look and rad_to_deg(look.angle_to(s.true_look)) > TURN_DEGREES:
		s.look_offset = (s.drawn_look * look.inverse()).normalized()
		s.look_age = 0.0
		s.look_length = minf(TURN_SECONDS, room)
	s.true_look = look
	s.drawn_look = look
	s.has_look = true
	if s.look_length <= 0.0:
		return
	s.look_age += delta
	var left: float = 1.0 - smoothstep(0.0, s.look_length, s.look_age)
	if left <= 0.0:
		s.look_length = 0.0
		return
	var offset: Quaternion = Quaternion.IDENTITY.slerp(s.look_offset, left)
	s.drawn_look = (offset * look).normalized()
	s.true_basis = s.body.basis
	s.body.basis = node.basis.inverse() * Basis(offset) * whole
	s.put_basis = s.body.basis
	s.look_put = true
