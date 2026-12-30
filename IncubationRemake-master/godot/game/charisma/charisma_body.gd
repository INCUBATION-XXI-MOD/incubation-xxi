class_name CharismaBody
extends Node3D

## One unit's body: a [MeshInstance3D] per meshed part, posed by a clip.
##
## A `.cho` holds no geometry (docs/40 section 8) -- a part names a mesh, and
## the mesh comes from `geometry/units.json` through [CharismaLibrary], built
## once and shared by every body that draws it.
##
## **The mesh nodes are flat, not nested under one another.** The plan called
## for meshes hung on the bone hierarchy; that is what a renderer does when it
## wants the engine to compose the parent chain for it. [CharismaSkeleton]
## already accumulates every bone's world matrix -- because the diff against
## `inclib/pose.py` is stated in world matrices -- so nesting would compose the
## chain a second time, in a second convention, for the same answer. Each part
## is therefore a direct child carrying its bone's world transform.
##
## That is also why the conversion out of engine space happens exactly once per
## part, in [method WorldSpace.engine_matrix], and nowhere else: the whole pose
## is computed in the engine's row-major `M * v` representation and only the
## final placement is Godot's.
##
## **Bodies are not authoritative.** A body draws what [World] says; it is
## never asked where a unit is.

## Bone translations are in **1/16 of a world unit**; a mesh's vertices are in
## world units. Multiply one by this to reach the other.
##
## docs/40 never states the skeleton's unit relative to the geometry's, and the
## two are genuinely different: `P0_000`'s whole skeleton spans 171 units while
## a single torso mesh is 536 tall, so drawn raw a marine is a 10 cm pile of
## 30 cm parts.
##
## The factor is **measured, not assumed**, and it is measured off the one
## thing that must be true of a standing figure -- its lowest vertex touches
## the ground. Solving `min(16 * z_bone + z_meshmin) = 0` over every meshed
## part gives 16.01 for `P0_000`, and at exactly 16 the lowest vertex of
## `P0_000`, `P0_003`, `P1_000` and `P1_003` sits at **z = -0.1** world units
## -- 0.06 mm, from four independent models -- with body heights of 1.83 m to
## 1.91 m against the 1.8 m the type's own height column implies. `PC_000`
## lands at 9.3. `charisma_tables.py --check` asserts this.
##
## 16 is `1 << 4`, the same fixed-point shift docs/30 section 2.5 records for
## `.3DW` positions, which is corroboration rather than coincidence.
##
## **Where the engine applies it**: not `StdModel`'s scale (docs/40 section
## 6.2: that defaults to 1 and no shipped file changes it) but the
## Charisma-to-Eng3d bridge, `V100Part`'s `0x004A625C`, which multiplies each
## translation by 16.0 (`0x004B38EC`); every placement divides by 16 on the
## way in (`0x0042C890`, `0x0042CAC0`, `0x0042CD80`). docs/40 section 5.3.
const SKELETON_TO_WORLD: float = 16.0

## Which way a body is authored facing, as a Godot direction (engine **-Y**).
##
## Measured three ways that share no code:
##
## * the walk cycle **strides** that way -- `P0_M0_000` carries its top-level
##   bone -3238 world units in Y and -57 in X over its 20 frames, and all 94
##   striding (model, movement clip) pairings the selectors produce head that
##   way to within **1.9 degrees** (`charisma_tables.py --check`);
## * the bind pose puts the weapon hand out in front of the chest at
##   `y = -1266` and the toes of both feet ahead of their ankles, both in -Y;
## * with it, `docs/10` section 5.10's eight facings come out right under a
##   plain **half turn** on top of the object's own heading, and under nothing
##   else -- see [method WorldSpace.charisma_yaw_basis], which is that half
##   turn and the whole of the difference from Eng3d geometry.
##
## Engine -Y is Godot +Z, which is Godot's own forward with the sign it takes
## after [method WorldSpace.to_godot_v].
const AUTHORED_FORWARD: Vector3 = Vector3(0.0, 0.0, 1.0)

## Bone name -> the node drawing its mesh. Bones without a mesh -- more than
## half of a biped's -- get no node at all.
var _nodes: Dictionary[String, MeshInstance3D] = {}
var _model: CharismaModel = null
## The clip whose start [member _origin] holds, so a walk poses the skeleton
## twice on the frame it begins and once on every frame after it.
var _origin_clip: CharismaClip = null
var _origin: CharismaSkeleton = null
## Bone -> the rotation an attached aim holds it at ([method aim_spine]).
var _held_rotations: Dictionary[String, PackedFloat64Array] = {}
## The skeleton [method apply] last drew, for an aim to be computed from the
## pose the body is actually holding (`0x0042CD80` reads the live parts).
var _posed: CharismaSkeleton = null
## [method pose]'s last arguments, so a held rotation that changes can redraw
## the pose it changes **now** -- see [method hold_rotations].
var _pose_clip: CharismaClip = null
var _pose_time: float = 0.0
var _pose_in_place: bool = false
var _has_posed: bool = false
## A /2 replacement's skeleton ([method _replace]): one parentless bone per
## skin joint, in joint order, each posed by [method apply] with the matrix its
## [member _joints] bone's part node would get. Null without a skin.
var _skeleton: Skeleton3D = null
## The model bone each skeleton bone follows, in skeleton order.
var _joints: PackedStringArray = PackedStringArray()
## Sprint 56, a replacement's light meshes ([method HdModels.light_mesh]): the
## part nodes that have one, with it and with their full mesh, and which of
## the two they draw ([method show_light]).
var _light_meshes: Dictionary[MeshInstance3D, Mesh] = {}
var _full_meshes: Dictionary[MeshInstance3D, Mesh] = {}
var _light_shown: bool = false
## Sprint 109: a part's child that draws whichever of its meshes it draws ([method follow_mesh]; one per part, a
## child of it, so freed with it).
var _followers: Dictionary[MeshInstance3D, MeshInstance3D] = {}


## Build the body of `model`, unposed. Returns null when the model names no
## mesh the cache carries, so the caller can fall back visibly.
##
## *hd_models* is the `--hd` edition's replacement bodies ([HdModels]), which
## the mission's [UnitsView] passes, and since sprint 99 the Upgrade Menu's
## turning figure and the upgrade base's marines ([BackdropBodies]); the
## cutscenes keep the 1997 bodies (their whole-shot models have no record).
## *unit* is the unit's view, whose type and name pick the replacement record
## for it ([method HdModels.record_for]).
##
## *follow* (sprint 99): whether the body's light meshes follow the mission
## camera's choice ([method HdModels.watch]). A screen outside the mission,
## which nothing calls [method HdModels.follow] for, passes false: its body
## always draws the full meshes.
static func create(model: CharismaModel, library: CharismaLibrary,
		hd_models: HdModels = null, unit: Dictionary = {},
		follow: bool = true) -> CharismaBody:
	var body: CharismaBody = CharismaBody.new()
	body._model = model
	body.name = "body_" + model.name
	for bone: String in model.bones:
		var mesh_name: String = model.mesh_of(bone)
		if mesh_name == "":
			continue
		var mesh: ArrayMesh = library.mesh(mesh_name)
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.mesh = mesh
		# Lit by the sun's body light, whose map holds no body -- docs/92
		# section 7.29.
		instance.layers = SunShadow.BODY_LAYER
		# Bone names carry spaces and dots (`Bip01 L Finger0`); Godot node
		# names may not contain `.`, and a clash would be renamed silently.
		#
		# **And one shipped part has no name at all.** `PC_011.cho`'s part 2 is
		# authored with an empty name and the mesh `PC_011_`, and Godot refuses
		# an empty node name outright -- `Condition "p_name.is_empty()" is
		# true`. The geometry is real and is drawn, under a positional name
		# instead. What an unnamed part cannot do is be driven by an animation
		# track, because a track binds by name and will never match this one;
		# it therefore holds its bind transform, which is what the engine's own
		# name lookup does with it too.
		var node_name: String = bone.replace(".", "_")
		if node_name.is_empty():
			node_name = "part_%d" % body._nodes.size()
		instance.name = node_name
		body.add_child(instance)
		body._nodes[bone] = instance
	if body._nodes.is_empty():
		# Freed rather than dropped: this is a `Node3D` and it was never
		# parented, so nothing else would ever free it -- and the caller takes
		# this path on every rebuild for a type the cache carries no mesh for.
		body.free()
		return null
	if hd_models != null and hd_models.active:
		body._replace(hd_models.replacement(model.name, body._node_names(),
			body._bone_names(), unit))
		if follow and body.has_light_meshes():
			hd_models.watch(body)
	return body


## Every part's node name, as a replacement's meshes are named.
func _node_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for bone: String in _nodes:
		names.append(String(_nodes[bone].name))
	return names


## Every bone of the model, meshed or not, in node-name form, as a skinned
## replacement's joints are named.
func _bone_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for bone: String in _model.bones:
		if not bone.is_empty():
			names.append(bone.replace(".", "_"))
	return names


## Draw [method HdModels.replacement]'s meshes in place of the 1997 ones: the
## same nodes, so the same pivots, poses and part positions. An empty
## *replacement*, or one that does not name every node, leaves the body as
## it was built.
func _replace(replacement: Dictionary) -> void:
	if replacement.is_empty():
		return
	var meshes: Dictionary = DictRead.as_dict(replacement["meshes"])
	var material: Material = replacement["material"]
	for name: String in _node_names():
		if not meshes.has(name):
			push_warning("hd model %s has no part %s; drawing the 1997 body"
				% [_model.name, name])
			return
	# The skin is built first, so a skeleton that cannot be built leaves every
	# part exactly as the 1997 body drew it.
	var skeleton: Skeleton3D = null
	if replacement.has("skin"):
		skeleton = _skin_skeleton(DictRead.as_dict(replacement["skin"]), material)
		if skeleton == null:
			return
	for bone: String in _nodes:
		var instance: MeshInstance3D = _nodes[bone]
		instance.mesh = meshes[String(instance.name)]
		instance.material_override = material
		instance.layers = HdModels.LAYER
	if skeleton != null:
		_skeleton = skeleton
		add_child(_skeleton)
	_stand_ins(DictRead.as_dict(replacement.get("light", {})),
		DictRead.as_dict(replacement.get("shadow", {})), material)


## Sprint 56: a part with a shadow stand-in ([method HdModels.shadow_mesh])
## casts none itself; the stand-in, a child of the part node -- so posed, shown
## and hidden with it -- casts it, drawn shadows-only on the same layer with
## the same material. A part with a light mesh keeps both meshes for
## [method show_light]. Nodes, transforms and part positions are untouched.
func _stand_ins(lights: Dictionary, shadows: Dictionary, material: Material) -> void:
	for bone: String in _nodes:
		var instance: MeshInstance3D = _nodes[bone]
		var name: String = String(instance.name)
		if lights.get(name) is Mesh:
			var light: Mesh = lights[name]
			_light_meshes[instance] = light
			_full_meshes[instance] = instance.mesh
		if shadows.get(name) is Mesh:
			var cast: Mesh = shadows[name]
			var stand_in: MeshInstance3D = MeshInstance3D.new()
			stand_in.name = HdModels.PROXY_NAME
			stand_in.mesh = cast
			stand_in.material_override = material
			stand_in.layers = HdModels.LAYER
			stand_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.add_child(stand_in)


## Sprint 106: part `instance`'s full mesh whichever of its meshes [method show_light] has put on it (its only
## mesh when it has no light mesh).
func full_mesh(instance: MeshInstance3D) -> Mesh:
	return _full_meshes.get(instance, instance.mesh)


## Sprint 109: part `instance`'s light mesh ([method show_light]), null when it has none.
func light_mesh(instance: MeshInstance3D) -> Mesh:
	return _light_meshes.get(instance, null)


## Sprint 109: `follower` (a child of part `instance`, e.g. [XxiUnits]' back-face caster) draws the mesh the part
## draws now and, through [method show_light], from now on: a far body's light mesh, a near body's full one. A
## second follower of the same part replaces the first.
func follow_mesh(instance: MeshInstance3D, follower: MeshInstance3D) -> void:
	follower.mesh = instance.mesh
	if _light_meshes.has(instance):
		_followers[instance] = follower


## Whether any part has a light mesh ([method show_light]).
func has_light_meshes() -> bool:
	return not _light_meshes.is_empty()


## Draw the parts' light meshes (*on*) or their full ones; [method
## HdModels.follow] decides. A part's followers ([method follow_mesh]) draw the same.
func show_light(on: bool) -> void:
	if on == _light_shown:
		return
	_light_shown = on
	for instance: MeshInstance3D in _light_meshes:
		instance.mesh = _light_meshes[instance] if on else _full_meshes[instance]
		if _followers.has(instance):
			_followers[instance].mesh = instance.mesh


## One skeleton, one parentless bone per joint, drawn by one skinned mesh; the
## part nodes stay (posed, read by part_position) and draw nothing unless the
## record also gave them rigid meshes. Null, with a warning, when a joint does
## not name exactly one bone or the skeleton refuses its name -- the loader
## refuses both first ([method HdModels.load_model]), so this is the guard
## that keeps a joint and its bone index from drifting apart.
func _skin_skeleton(skin: Dictionary, material: Material) -> Skeleton3D:
	var by_node: Dictionary[String, String] = {}
	var clashing: Dictionary[String, bool] = {}
	for bone: String in _model.bones:
		var key: String = bone.replace(".", "_")
		if by_node.has(key):
			clashing[key] = true
		by_node[key] = bone
	var skeleton: Skeleton3D = Skeleton3D.new()
	skeleton.name = "HdSkeleton"
	var joints: PackedStringArray = PackedStringArray()
	for joint: String in DictRead.as_array(skin["joints"]):
		var refused: String = ""
		if not by_node.has(joint) or clashing.has(joint):
			refused = "does not name exactly one bone"
		elif joint.contains(":") or joint.contains("/") \
				or skeleton.add_bone(joint) != joints.size():
			refused = "is refused as a bone name"
		if not refused.is_empty():
			push_warning("hd model %s: joint '%s' %s; drawing the 1997 body"
				% [_model.name, joint, refused])
			skeleton.free()
			return null
		joints.append(by_node[joint])
	_joints = joints
	var drawn: MeshInstance3D = MeshInstance3D.new()
	drawn.name = "HdSkin"
	drawn.mesh = skin["mesh"]
	drawn.skin = skin["skin"]
	drawn.material_override = material
	drawn.layers = HdModels.LAYER
	# Named, not left to a default: a MeshInstance3D made in code has an empty
	# skeleton path, and with one it draws its vertices unskinned (measured).
	drawn.skeleton = ^".."
	skeleton.add_child(drawn)
	return skeleton


## How many parts this body actually draws, for a measurement to report.
func part_count() -> int:
	return _nodes.size()


## Whether this body draws a part by that name.
func has_part(bone: String) -> bool:
	return _nodes.has(bone)


## Where one part sits **now**, in world space, at whatever pose the body is
## holding this frame.
##
## `aBlob_CreateTracerBullet` asks for exactly this: `0x0042C660` takes the
## part named by the creator's own argument, adds the object's position to the
## part's own and scales by the 16 of docs/40 section 5.3 -- which is what
## [constant SKELETON_TO_WORLD] already did when the pose was applied, so the
## node's own transform is the answer.
func part_position(bone: String) -> Vector3:
	if not _nodes.has(bone):
		return Vector3.ZERO
	var node: MeshInstance3D = _nodes[bone]
	if node.is_inside_tree():
		return node.global_position
	# **Outside the tree the chain has to be walked.** A suite builds a
	# [UnitsView] without parenting it, and the part sits under the body which
	# sits under the unit's own node -- so the body's own offset alone is the
	# pose without the cell, which is a whole map away.
	var at: Vector3 = node.position
	var parent: Node = node.get_parent()
	while parent is Node3D:
		at = (parent as Node3D).transform * at
		parent = parent.get_parent()
	return at


## Put the body in one pose.
##
## A part whose bone the pose does not know keeps its last transform rather
## than jumping to the origin -- that can only happen if a body and a clip
## disagree about the skeleton, which the converter's closure prevents, and
## snapping a limb to the model's feet would be a louder wrong answer than
## leaving it where it was.
## `travel` is the clip's own stride, in the pose's own units, and it is
## **subtracted**: see [method pose].
func apply(pose: CharismaSkeleton, travel: Vector2 = Vector2.ZERO) -> void:
	_posed = pose
	for bone: String in _nodes:
		var instance: MeshInstance3D = _nodes[bone]
		instance.transform = _bone_transform(pose, bone, travel)
		# docs/40 section 6: a Visibility track that has gone to zero switches
		# the part off. No gameplay clip has one -- the 272 tracks that dip to
		# zero are all in `Video/` -- so this is always true on the bodies this
		# slice draws, and it is here because a channel the runtime silently
		# ignored would be a bug waiting for the cutscene slice.
		instance.visible = pose.is_visible(bone)
	# A skinned replacement's joints get exactly what their part node would.
	for index: int in _joints.size():
		var placed: Transform3D = _bone_transform(pose, _joints[index], travel)
		_skeleton.set_bone_pose_position(index, placed.origin)
		_skeleton.set_bone_pose_rotation(index, placed.basis.get_rotation_quaternion())
		_skeleton.set_bone_pose_scale(index, placed.basis.get_scale())


## *bone*'s transform in the pose, in the body's own frame: what a part node
## carries, and what a skinned joint is set to.
func _bone_transform(pose: CharismaSkeleton, bone: String,
		travel: Vector2) -> Transform3D:
	var world: PackedFloat64Array = pose.world_matrix(bone)
	# The stride comes off before the scale, because it is measured in the
	# same units the pose is. Z is left alone: the walk cycle's own rise
	# and fall is not travel, and `charisma_tables.py`'s ground check pins
	# it.
	world[3] -= travel.x
	world[7] -= travel.y
	# Scaling the *world* translation is exactly equivalent to scaling
	# every local one, because a rotation does not change a length and
	# `t_world = R_parent * t_local + t_parent` is linear in the
	# translations. So the bridge is applied once, here, and the pose
	# itself stays in the engine's own units -- which is what keeps it
	# diffable against `inclib/pose.py` element for element.
	world[3] *= SKELETON_TO_WORLD
	world[7] *= SKELETON_TO_WORLD
	world[11] *= SKELETON_TO_WORLD
	return WorldSpace.engine_matrix(world)


## Pose the body with `clip` at `time`, or in its bind pose when `clip` is null.
##
## A null clip is not a failure: nine unit types get fewer than three clips and
## two get none at all (docs/40 section 7.2 as amended), so a body that stands
## in its bind pose is the engine's own behaviour for them.
## `in_place` removes the clip's own travel, which the caller must ask for
## whenever **it** is the one moving the unit.
##
## A movement clip is not animated in place: `P0_M0_000` walks its top-level
## bone one map field (3238 world units against a field's 3200) over its 20
## frames, and 94 of the 99 pairings the selectors produce stride at all --
## the shortest by 0.43 of a field, the longest by 3.5.
## [method UnitsView.start_walk] interpolates the unit's node between cells
## itself, so playing the clip untouched adds a second field of travel per
## loop and the body slides away from its own marker. Only the movement family
## is cancelled, and only because the node moves under it: idle and combat
## clips carry at most 126 world units of authored sway (8 cm), which is
## theirs to keep.
func pose(clip: CharismaClip, time: float, in_place: bool = false) -> void:
	_pose_clip = clip
	_pose_time = time
	_pose_in_place = in_place
	_has_posed = true
	var posed: CharismaSkeleton = CharismaSkeleton.pose(_model, clip, time,
		_held_rotations)
	var travel: Vector2 = Vector2.ZERO
	if in_place and clip != null:
		if clip != _origin_clip:
			_origin_clip = clip
			_origin = CharismaSkeleton.pose(_model, clip, 0.0)
		travel = stride(_model, _origin, posed)
	apply(posed, travel)


## How far a clip has carried its own top-level bone between two of its poses,
## in the pose's units, on the ground plane only.
##
## Static and pure so the suite can measure a stride without standing a body
## up. The top-level bone is the one whose `.cho` parent is the `ROOT` sentinel
## (docs/40 section 6.2) and there is exactly one -- `charisma_tables.py`
## checks that over all 2331 poses -- so a model without one is a cache that
## did not survive conversion, and no stride is the honest answer for it.
static func stride(model: CharismaModel, from: CharismaSkeleton,
		to: CharismaSkeleton) -> Vector2:
	var bone: String = top_level_bone(model)
	if bone == "":
		return Vector2.ZERO
	var a: PackedFloat64Array = from.world_matrix(bone)
	var b: PackedFloat64Array = to.world_matrix(bone)
	return Vector2(b[3] - a[3], b[7] - a[7])


## The model's top-level bone, or `""` when it has none.
static func top_level_bone(model: CharismaModel) -> String:
	for bone: String in model.bones:
		if model.is_top_level(bone):
			return bone
	return ""


## `0x0042CD80` on this body: the part [constant AttackAim.PART] is looked up
## and its **parent** is the bone turned -- the spine, `Bip01 Wirbelsäule` on
## a marine -- so the chest, arms, head and weapon square to the target while
## hips and legs keep the clip. Computed once from the pose the body holds now
## and held, relative to that bone's parent, until [method release_aim]; the
## fire clip's own rotation track on the spine never displaces it (measured,
## docs/40 section 6.4).
##
## *placement* is the engine placement the body stands at
## ([method AttackAim.placement_for]). Answers `{bone: rotation}`, empty when
## the model has no such part -- `root->find` fails and the engine attaches
## nothing -- for the caller to hold across a rebuild.
func aim_spine(placement: PackedFloat64Array,
		target: Vector3i) -> Dictionary[String, PackedFloat64Array]:
	var held: Dictionary[String, PackedFloat64Array] = {}
	if _model == null:
		return held
	var spine: String = _model.parent_of.get(AttackAim.PART, "")
	if spine == "":
		return held
	var pose: CharismaSkeleton = _posed if _posed != null \
		else CharismaSkeleton.pose(_model, null, 0.0)
	var parent: String = _model.parent_of.get(spine, "")
	var parent_world: PackedFloat64Array = pose.world_matrix(parent) \
		if parent != "" else CharismaTrack.identity()
	held[spine] = AttackAim.spine_local(placement, parent_world,
		pose.local_matrix(spine), target)
	hold_rotations(held)
	return held


## Hold *rotations* ([method aim_spine]'s answer), and redraw the pose the
## body holds with them at once.
##
## **At once, not on the next pose**: a shot's clip stands still at its
## `BREAK` note through the camera, the flight and the impact, so nothing
## poses the body there -- and a rebuild in that window (the target dying)
## builds a fresh body the state poses *before* the aim is held again. The
## spine then stood untilted for the second until the resume.
func hold_rotations(rotations: Dictionary[String, PackedFloat64Array]) -> void:
	_held_rotations = rotations.duplicate()
	_repose()


## `0x004960F5`: the aim's movement released, the bone back on its clip --
## on the next update, which in the engine is the next frame.
func release_aim() -> void:
	if _held_rotations.is_empty():
		return
	_held_rotations.clear()
	_repose()


func _repose() -> void:
	if _has_posed:
		pose(_pose_clip, _pose_time, _pose_in_place)
