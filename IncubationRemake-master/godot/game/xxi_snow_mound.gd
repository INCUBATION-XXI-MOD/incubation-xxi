extends RefCounted
## Thickness for the winter props' snow. A surface whose material is named "snow" is a set of flat quads cut out by a
## plain white picture, which read as grey plates. Each quad gets a mound built over it: height from the distance to
## the cut-out's edge (the quad's own border counts as an edge, so the snow rounds over the box), low lumps on top.
## Deterministic (no random numbers); the glb and the collision are as before. `--xxi-off=propsnow` in the caller.

const SHADER: String = "res://game/shaders/xxi_snow_mound.gdshader"
const NODE_NAME: String = "XxiSnowMound"
const CELL: float = 0.06
const MAX_LONG: int = 128
const MAX_SHORT: int = 40
const HIGH: float = 0.16
const ROUND: float = 0.24

static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _snow: ShaderMaterial = null
static var _none: ShaderMaterial = null


static func dress(mi: MeshInstance3D) -> void:
	if mi.mesh == null or mi.has_node(NODE_NAME):
		return
	for s: int in mi.mesh.get_surface_count():
		var std: BaseMaterial3D = mi.mesh.surface_get_material(s) as BaseMaterial3D
		if std == null or std.resource_name != "snow" or std.albedo_texture == null:
			continue
		var key: String = "%d/%d" % [mi.mesh.get_instance_id(), s]
		if not _meshes.has(key):
			_meshes[key] = _build(mi.mesh.surface_get_arrays(s), std.albedo_texture)
		if _meshes[key] == null:
			continue
		if _snow == null:
			_snow = ShaderMaterial.new()
			_snow.shader = load(SHADER) as Shader
			var gone: Shader = Shader.new()
			gone.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nvoid fragment() {\n\tdiscard;\n}\n"
			_none = ShaderMaterial.new()
			_none.shader = gone
		mi.set_surface_override_material(s, _none)
		var mound: MeshInstance3D = MeshInstance3D.new()
		mound.name = NODE_NAME
		mound.mesh = _meshes[key]
		mound.material_override = _snow
		mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mound.layers = mi.layers
		mound.set_meta(&"snow_surface", s)
		mi.add_child(mound)


static func _noise(x: float, z: float) -> float:
	var i: float = floorf(x)
	var j: float = floorf(z)
	var u: float = smoothstep(0.0, 1.0, x - i)
	var v: float = smoothstep(0.0, 1.0, z - j)
	return lerpf(lerpf(_hash(i, j), _hash(i + 1.0, j), u), lerpf(_hash(i, j + 1.0), _hash(i + 1.0, j + 1.0), u), v)


static func _hash(i: float, j: float) -> float:
	return fposmod(sin(i * 127.1 + j * 311.7) * 43758.5453, 1.0)


static func _build(arrays: Array, texture: Texture2D) -> ArrayMesh:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var picture: Image = texture.get_image()
	if picture == null or uvs.size() != verts.size() or index.size() % 6 != 0:
		return null
	if picture.is_compressed() and picture.decompress() != OK:
		return null
	var out_v: PackedVector3Array = PackedVector3Array()
	var out_n: PackedVector3Array = PackedVector3Array()
	var out_c: PackedColorArray = PackedColorArray()
	var out_i: PackedInt32Array = PackedInt32Array()
	for q: int in index.size() / 6:
		# the quad's four corners, picked by their place in the picture
		var ids: Array[int] = []
		for k: int in 6:
			if not ids.has(index[q * 6 + k]):
				ids.append(index[q * 6 + k])
		if ids.size() != 4:
			return null
		ids.sort_custom(func(a: int, b: int) -> bool: return uvs[a].y < uvs[b].y if not is_equal_approx(uvs[a].y, uvs[b].y) else uvs[a].x < uvs[b].x)
		var a: int = ids[0]
		var b: int = ids[1]
		var c: int = ids[2]
		var d: int = ids[3]
		var wide: float = verts[a].distance_to(verts[b])
		var deep: float = verts[a].distance_to(verts[c])
		var nx: int = clampi(ceili(wide / CELL), 4, MAX_LONG if wide >= deep else MAX_SHORT)
		var nz: int = clampi(ceili(deep / CELL), 4, MAX_LONG if deep > wide else MAX_SHORT)
		var w: int = nx + 1
		var count: int = w * (nz + 1)
		var step_x: float = wide / float(nx)
		var step_z: float = deep / float(nz)
		var dist: PackedFloat32Array = PackedFloat32Array()
		dist.resize(count)
		var place: PackedVector3Array = PackedVector3Array()
		place.resize(count)
		for z: int in nz + 1:
			for x: int in w:
				var s: float = float(x) / float(nx)
				var t: float = float(z) / float(nz)
				var uv: Vector2 = uvs[a].lerp(uvs[b], s).lerp(uvs[c].lerp(uvs[d], s), t)
				var at: Vector3 = verts[a].lerp(verts[b], s).lerp(verts[c].lerp(verts[d], s), t)
				var px: int = clampi(int(uv.x * picture.get_width()), 0, picture.get_width() - 1)
				var py: int = clampi(int(uv.y * picture.get_height()), 0, picture.get_height() - 1)
				var inside: bool = picture.get_pixel(px, py).a >= 0.5 and x > 0 and x < nx and z > 0 and z < nz
				dist[z * w + x] = 1000.0 if inside else 0.0
				place[z * w + x] = at
		# two-pass chamfer distance, in metres
		var diag: float = sqrt(step_x * step_x + step_z * step_z)
		for z: int in range(1, nz):
			for x: int in range(1, nx):
				var i: int = z * w + x
				dist[i] = minf(dist[i], minf(minf(dist[i - 1] + step_x, dist[i - w] + step_z), minf(dist[i - w - 1] + diag, dist[i - w + 1] + diag)))
		for z: int in range(nz - 1, 0, -1):
			for x: int in range(nx - 1, 0, -1):
				var i: int = z * w + x
				dist[i] = minf(dist[i], minf(minf(dist[i + 1] + step_x, dist[i + w] + step_z), minf(dist[i + w + 1] + diag, dist[i + w - 1] + diag)))
		var high: PackedFloat32Array = PackedFloat32Array()
		high.resize(count)
		for i: int in count:
			var share: float = clampf(dist[i] / ROUND, 0.0, 1.0)
			var p: Vector3 = place[i]
			var lumps: float = 0.55 + 0.6 * _noise(p.x * 2.3 + 7.1, p.z * 2.3) + 0.25 * _noise(p.x * 7.0, p.z * 7.0 + 3.3)
			high[i] = sqrt(share * (2.0 - share)) * lumps
		var base: int = out_v.size()
		for z: int in nz + 1:
			for x: int in w:
				var i: int = z * w + x
				out_v.append(place[i] + Vector3(0.0, HIGH * high[i] - 0.004, 0.0))
				var gx: float = HIGH * (high[z * w + mini(x + 1, nx)] - high[z * w + maxi(x - 1, 0)]) / (step_x * 2.0)
				var gz: float = HIGH * (high[mini(z + 1, nz) * w + x] - high[maxi(z - 1, 0) * w + x]) / (step_z * 2.0)
				var along_x: Vector3 = (verts[b] - verts[a]).normalized()
				var along_z: Vector3 = (verts[c] - verts[a]).normalized()
				out_n.append((Vector3.UP - along_x * gx - along_z * gz).normalized())
				out_c.append(Color(clampf(high[i], 0.0, 1.0), 0.0, 0.0, 1.0))
		for z: int in nz:
			for x: int in nx:
				var i: int = base + z * w + x
				if high[z * w + x] + high[z * w + x + 1] + high[(z + 1) * w + x] + high[(z + 1) * w + x + 1] <= 0.0:
					continue
				# front faces up whichever way the picture runs on the quad (else the light falls from below)
				if (verts[b] - verts[a]).cross(verts[c] - verts[a]).y < 0.0:
					out_i.append_array(PackedInt32Array([i, i + 1, i + w, i + 1, i + w + 1, i + w]))
				else:
					out_i.append_array(PackedInt32Array([i, i + w, i + 1, i + 1, i + w, i + w + 1]))
	if out_i.is_empty():
		return null
	var made: Array = []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = out_v
	made[Mesh.ARRAY_NORMAL] = out_n
	made[Mesh.ARRAY_COLOR] = out_c
	made[Mesh.ARRAY_INDEX] = out_i
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	return mesh
