class_name XxiRelief
extends Node3D

## Sprint 102 (look development, `--xxi-relief` with `--xxi-light`, off by default): real relief
## as extra geometry, generated from the grids the scenery already has, for a floor that reads at
## play distance through its own lit edges rather than its paint (qa/sprint102/NOTES.md).
##
## A floor page whose material entry names a [constant XxiMaterials.RELIEF] grid gets each of its
## plates -- the page's `plates` divisions, where its painted seams are -- lifted by `height_m` with
## a `bevel_m` chamfer on all four sides, over the whole face (`--xxi-off=rlfplate` leaves them
## out). Drawn with the face's own layered material ([method XxiMaterials.relief_material]): the
## same page, maps, bay variant, grade, lamps and wet pass, so the paint runs on unbroken and the
## chamfers catch the lamps; the entry's sheen terms give each plate its own finish, grime in the
## seams and a polished band along the edges.
##
## Baked once from the scenery as it stands: only the `.3DW` scene clones that are shown take
## part. A special object ([method Scenery.objects_on]: doors, crush walls, lifts, anything a
## script may move or hide) and everything hidden at build time (the ground lattice) are left out.
## Not followed: a scene clone the game later moves with its cell's height
## ([method Scenery.apply_state]) or frees with a deleted land record keeps its plates where it
## stood; a relief grid belongs on a hall floor page that does neither (qa/sprint102/NOTES.md).
##
## **Presentation only.** Plain MeshInstance3D under [XxiLighting], which hides them with itself
## outside the *enhanced* preset: no collision body, nothing the game's picking (an analytic ray
## against units and cells) can hit, never in a save, the hash or the RNG; the plates stay under
## [constant XxiMaterials.RELIEF_HEIGHT_MAX], below everything the game lays on the floor (markers,
## contact discs, blood marks at 0.03 m). Without the switch nothing here is built, and the picture
## is the one before it.

const ARG: String = "--xxi-relief"
const OFF_PLATES: String = "rlfplate"
## A face is a floor above FLAT of |normal.y|.
const FLAT: float = 0.99
## A face's triangles must cover its page rectangle to this share (a parallelogram over its uv),
## else its plates would overhang it and it keeps none.
const COVER_SLACK: float = 0.01
## A plate's chamfer takes at most this share of its narrower side.
const BEVEL_SHARE: float = 0.4

## How many plates were built.
var plates: int = 0


static func requested(args: PackedStringArray) -> bool:
	return args.has(ARG)


## Build the relief of the scenery under `scenery` under a new XxiRelief added to `parent`.
## `materials` holds the relief grids (null: nothing is built); `map_size` is the map's size in
## cells (the cells whose special objects are left out, when `scenery` is a [Scenery]); `off` the
## look's `--xxi-off=` parts.
static func build(parent: Node3D, scenery: Node, materials: XxiMaterials, map_size: Vector2i,
		off: PackedStringArray) -> XxiRelief:
	var made: XxiRelief = XxiRelief.new()
	made.name = "XxiRelief"
	parent.add_child(made)
	made.top_level = true
	made.global_transform = Transform3D.IDENTITY
	if materials == null or off.has(OFF_PLATES):
		return made
	var moving: Dictionary = special_objects(scenery, map_size)
	var faces: Dictionary = {}
	for instance: MeshInstance3D in XxiFixtures.meshes(scenery):
		if not fixed_and_shown(instance, scenery, moving):
			continue
		var place: Transform3D = XxiLighting.placement(instance)
		for surface: int in range(instance.mesh.get_surface_count()):
			if not XxiFixtures.solid(instance, surface):
				continue
			var face: Material = instance.get_active_material(surface)
			var spec: Dictionary = materials.relief_spec(face)
			if spec.is_empty():
				continue
			for tri: Array in surface_triangles(instance.mesh, surface, place):
				var points: PackedVector3Array = tri[0]
				var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
				if absf(normal.y) < FLAT:
					continue
				var key: String = "%d|%s" % [face.get_instance_id(), face_key(tri)]
				if not faces.has(key):
					faces[key] = [face, spec, []]
				DictRead.as_array(DictRead.as_array(faces[key])[2]).append(tri)
	if not faces.is_empty():
		made._build_plates(faces, materials)
	return made


## The special objects standing on any of `map_size`'s cells, as a set (`{node: true}`); empty
## when `scenery` is not a [Scenery].
static func special_objects(scenery: Node, map_size: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	var placed: Scenery = scenery as Scenery
	if placed == null:
		return out
	for cell: int in range(map_size.x * map_size.y):
		for node: Variant in placed.objects_on(cell):
			out[node] = true
	return out


## Whether `instance` and every node above it up to `scenery` are shown, and none of them is one
## of the `moving` special objects ([method special_objects]).
static func fixed_and_shown(instance: Node3D, scenery: Node, moving: Dictionary) -> bool:
	var node: Node = instance
	while node != null and node != scenery:
		if moving.has(node):
			return false
		var shown: Node3D = node as Node3D
		if shown != null and not shown.visible:
			return false
		node = node.get_parent()
	return true


## The triangles of `mesh`'s `surface` in world space (`place`): each `[corners
## (PackedVector3Array), uvs (PackedVector2Array), rect (Color, the face's page rectangle), colour
## (Color, the vertex colour)]`. The page rectangle is the scene builder's CUSTOM0 channel, or,
## for a mesh without one, the triangle's own uv bounds ([method MeshBuilder.face_rect]); a
## surface without a uv per vertex has no page to lift and gives none.
static func surface_triangles(mesh: Mesh, surface: int, place: Transform3D) -> Array[Array]:
	var out: Array[Array] = []
	var arrays: Array = mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = PackedVector2Array()
	if arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array:
		uvs = arrays[Mesh.ARRAY_TEX_UV]
	if uvs.size() != points.size():
		return out
	var rects: PackedFloat32Array = PackedFloat32Array()
	if arrays[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array:
		rects = arrays[Mesh.ARRAY_CUSTOM0]
	var colours: PackedColorArray = PackedColorArray()
	if arrays[Mesh.ARRAY_COLOR] is PackedColorArray:
		colours = arrays[Mesh.ARRAY_COLOR]
	var order: PackedInt32Array = PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] is PackedInt32Array:
		order = arrays[Mesh.ARRAY_INDEX]
	if order.is_empty():
		for i: int in points.size():
			order.append(i)
	var at: int = 0
	while at + 2 < order.size():
		var corners: PackedVector3Array = PackedVector3Array()
		var corner_uvs: PackedVector2Array = PackedVector2Array()
		for k: int in 3:
			var index: int = order[at + k]
			corners.append(place * points[index])
			corner_uvs.append(uvs[index])
		var first: int = order[at]
		var rect: Color = MeshBuilder.face_rect(corner_uvs)
		if rects.size() >= (first + 1) * 4:
			rect = Color(rects[first * 4], rects[first * 4 + 1], rects[first * 4 + 2], rects[first * 4 + 3])
		var colour: Color = colours[first] if first < colours.size() else Color.WHITE
		out.append([corners, corner_uvs, rect, colour])
		at += 3
	return out


## The affine map of a triangle's uv to world: `[origin uv, origin point, d/du, d/dv]`, or an
## empty array when its uv is degenerate.
static func uv_map(tri: Array) -> Array:
	var p: PackedVector3Array = tri[0]
	var q: PackedVector2Array = tri[1]
	var f1: Vector2 = q[1] - q[0]
	var f2: Vector2 = q[2] - q[0]
	var det: float = f1.x * f2.y - f1.y * f2.x
	if absf(det) < 1e-12:
		return []
	var e1: Vector3 = p[1] - p[0]
	var e2: Vector3 = p[2] - p[0]
	return [q[0], p[0], (e1 * f2.y - e2 * f1.y) / det, (e2 * f1.x - e1 * f2.x) / det]


## Where `uv` falls under the affine `map` ([method uv_map]).
static func at_uv(map: Array, uv: Vector2) -> Vector3:
	var origin_uv: Vector2 = map[0]
	var origin: Vector3 = map[1]
	var du: Vector3 = map[2]
	var dv: Vector3 = map[3]
	return origin + du * (uv.x - origin_uv.x) + dv * (uv.y - origin_uv.y)


## A face's key: its page rectangle and the world point at its centre (the two triangles of one
## quad share both; two quads with the same uv do not share the centre).
static func face_key(tri: Array) -> String:
	var map: Array = uv_map(tri)
	var rect: Color = tri[2]
	if map.is_empty():
		return "degenerate"
	var centre: Vector3 = at_uv(map, Vector2(rect.r + rect.b, rect.g + rect.a) * 0.5)
	return "%.3f,%.3f,%.3f,%.3f|%.2f,%.2f,%.2f" % [rect.r, rect.g, rect.b, rect.a, centre.x, centre.y, centre.z]


func _build_plates(faces: Dictionary, materials: XxiMaterials) -> void:
	var tools: Dictionary = {}
	for key: Variant in faces:
		var held: Array = DictRead.as_array(faces[key])
		var face: Material = held[0]
		var spec: Dictionary = held[1]
		var tris: Array = held[2]
		if not tools.has(face.get_instance_id()):
			tools[face.get_instance_id()] = [face, begin()]
		var tool: SurfaceTool = DictRead.as_array(tools[face.get_instance_id()])[1]
		var count: int = face_plates(tool, tris, spec)
		if count < 0:
			push_warning("xxi: relief: a floor face whose triangles do not cover its page rectangle (%s) keeps no plates" % str(key))
			continue
		plates += count
	for id: Variant in tools:
		var pair: Array = DictRead.as_array(tools[id])
		var face: Material = pair[0]
		var tool: SurfaceTool = pair[1]
		var piece: MeshInstance3D = MeshInstance3D.new()
		piece.name = "Plates"
		piece.mesh = tool.commit()
		piece.material_override = materials.relief_material(face)
		# A lift of a centimetre or two throws no shadow worth a shadow map's pass.
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)


## A SurfaceTool for relief pieces: the scene faces' rectangle channel (CUSTOM0), the floor
## face's centre with the plate's own draw in 0..1 (CUSTOM1, [method plate_draw]) and where on its plate a vertex lies (CUSTOM2: metres from the plate's
## first corner along u and v, the plate's size along u and v; the sheen's band reads it).
static func begin() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(MeshBuilder.FACE_RECT_CHANNEL, SurfaceTool.CUSTOM_RGBA_FLOAT)
	tool.set_custom_format(1, SurfaceTool.CUSTOM_RGBA_FLOAT)
	tool.set_custom_format(2, SurfaceTool.CUSTOM_RGBA_FLOAT)
	return tool


## The plates of one floor face (`tris`, its triangles as [method surface_triangles] gives them)
## into `tool`: the face's page rectangle cut at every k / n of the page (`spec.plates`), each plate
## lifted `spec.height_m` along the face's normal with a `spec.bevel_m` chamfer down to the face
## on every side. Returns the plate count, or -1 when the triangles do not cover the rectangle.
static func face_plates(tool: SurfaceTool, tris: Array, spec: Dictionary) -> int:
	if tris.is_empty():
		return 0
	var first: Array = tris[0]
	var map: Array = uv_map(first)
	if map.is_empty():
		return -1
	var rect: Color = first[2]
	var colour: Color = first[3]
	var low: Vector2 = Vector2(minf(rect.r, rect.b), minf(rect.g, rect.a))
	var high: Vector2 = Vector2(maxf(rect.r, rect.b), maxf(rect.g, rect.a))
	var covered: float = 0.0
	for entry: Variant in tris:
		var tri: Array = entry
		var q: PackedVector2Array = tri[1]
		covered += absf((q[1] - q[0]).cross(q[2] - q[0])) * 0.5
	var area: float = (high.x - low.x) * (high.y - low.y)
	if area <= 0.0 or absf(covered - area) > area * COVER_SLACK:
		return -1
	var du: Vector3 = map[2]
	var dv: Vector3 = map[3]
	var points: PackedVector3Array = first[0]
	var up: Vector3 = (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	if up.y < 0.0:
		up = -up
	var lift: Vector3 = up * DictRead.as_float(spec.get("height_m", XxiMaterials.RELIEF_DEFAULT.x))
	var bevel: float = DictRead.as_float(spec.get("bevel_m", XxiMaterials.RELIEF_DEFAULT.y))
	var grid: Vector2i = spec.get("plates", Vector2i.ONE)
	var centre: Vector3 = at_uv(map, (low + high) * 0.5)
	var cuts_u: PackedFloat32Array = cuts(low.x, high.x, grid.x)
	var cuts_v: PackedFloat32Array = cuts(low.y, high.y, grid.y)
	var count: int = 0
	for i: int in range(cuts_u.size() - 1):
		for j: int in range(cuts_v.size() - 1):
			var a: Vector2 = Vector2(cuts_u[i], cuts_v[j])
			var b: Vector2 = Vector2(cuts_u[i + 1], cuts_v[j + 1])
			var width: Vector2 = Vector2((b.x - a.x) * du.length(), (b.y - a.y) * dv.length())
			var inset: float = minf(bevel, minf(width.x, width.y) * BEVEL_SHARE)
			var bu: float = inset / du.length()
			var bv: float = inset / dv.length()
			var base: Array[Vector2] = [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
			var top: Array[Vector2] = [a + Vector2(bu, bv), Vector2(b.x - bu, a.y + bv), b - Vector2(bu, bv),
				Vector2(a.x + bu, b.y - bv)]
			var lifted: Array[Vector3] = []
			var floor_at: Array[Vector3] = []
			for k: int in 4:
				lifted.append(at_uv(map, top[k]) + lift)
				floor_at.append(at_uv(map, base[k]))
			var scale: Vector2 = Vector2(du.length(), dv.length())
			var shared: Array = [rect, colour, centre, a, scale, width, plate_draw(centre, i, j)]
			_face(tool, [lifted[0], lifted[1], lifted[2], lifted[3]], [top[0], top[1], top[2], top[3]], up, shared)
			for k: int in 4:
				var n: int = (k + 1) % 4
				_face(tool, [floor_at[k], floor_at[n], lifted[n], lifted[k]], [base[k], base[n], top[n], top[k]],
					up, shared)
			count += 1
	return count


## A plate's own draw in [0, 1): fixed by its floor face's centre and its place (`i`, `j`) on it, the
## same in every run. Presentation only (never the game's random streams).
static func plate_draw(centre: Vector3, i: int, j: int) -> float:
	var key: Vector4i = Vector4i(roundi(centre.x * 10.0), roundi(centre.z * 10.0), i, j)
	return float(posmod(hash(key), 1009)) / 1009.0


## The cut positions of [low, high] at every k / n of the page, ends included.
static func cuts(low: float, high: float, n: int) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array([low])
	var k: int = floori(low * float(n)) + 1
	while float(k) / float(n) < high - 1e-5:
		var at: float = float(k) / float(n)
		if at > low + 1e-5:
			out.append(at)
		k += 1
	out.append(high)
	return out


## One planar quad (`corners`, `uvs`) as two triangles facing the `up` side, with its own flat
## normal; `shared` is [page rectangle, vertex colour, floor face centre, the plate's first corner
## (uv), metres per uv along u and v, the plate's size (metres), the plate's draw].
static func _face(tool: SurfaceTool, corners: Array, uvs: Array, up: Vector3, shared: Array) -> void:
	var p0: Vector3 = corners[0]
	var p1: Vector3 = corners[1]
	var p2: Vector3 = corners[2]
	var p3: Vector3 = corners[3]
	var normal: Vector3 = (p2 - p0).cross(p3 - p1).normalized()
	if normal.dot(up) < 0.0:
		normal = -normal
	var rect: Color = shared[0]
	var colour: Color = shared[1]
	var centre: Vector3 = shared[2]
	var first: Vector2 = shared[3]
	var scale: Vector2 = shared[4]
	var size: Vector2 = shared[5]
	var draw: float = shared[6]
	# Godot's front faces wind clockwise seen from the front: (b - a) x (c - a) points away from it.
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if (p1 - p0).cross(p2 - p0).dot(normal) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		var uv: Vector2 = uvs[i]
		var corner: Vector3 = corners[i]
		tool.set_normal(normal)
		tool.set_color(colour)
		tool.set_custom(MeshBuilder.FACE_RECT_CHANNEL, rect)
		tool.set_custom(1, Color(centre.x, centre.y, centre.z, draw))
		var on_plate: Vector2 = (uv - first) * scale
		tool.set_custom(2, Color(on_plate.x, on_plate.y, size.x, size.y))
		tool.set_uv(uv)
		tool.add_vertex(corner)
