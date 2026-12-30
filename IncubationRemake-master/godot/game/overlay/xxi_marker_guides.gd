class_name XxiMarkerGuides
extends RefCounted

## Sprint 89, `--xxi-markers` part 2 (qa/sprint89/NOTES.md): the geometry of the guides [XxiMarkers] lays on
## the floor beside its discs -- the outline of the acting soldier's reach, the path to the cell under the
## pointer and the line of fire to the aimed-at creature. Static, so a suite can check each step alone.
##
## **It reads the game's own answers and computes no rule.** The reach is the cells the selection's move map
## ([MoveMapResult], the fill the 1997 digits are drawn from) marks reachable; the path is [method
## World.walk_path], the engine's `aWalkMoveMap` over that same fill -- the route [method World.submit_move]
## walks; the line of fire joins two markers already on screen. Everything here is a picture of those values:
## the outline's rounding and inset, the path's smoothing and trimming are drawing, never a cell decision.
##
## Map coordinates here are *cell units*: cell (x, y) covers [x - 0.5, x + 0.5] x [y - 0.5, y + 0.5], so a
## cell's centre is (x, y) and Godot's point is (2 u, h, -2 v) ([method WorldSpace.cell_centre]).

## A hole in the reach (an island of cells it cannot enter: a comrade's cell, a crate) of at most this many
## cells is left out of the outline, so the border stays one line round the area and never frames single cells.
const HOLE_MAX_CELLS: float = 6.0
## The outline's distance inside the reach's border, cell units (0.08 = 16 cm).
const INSET: float = 0.08
## How far from each corner the rounding starts, cell units: long sides stay straight.
const CORNER_REACH: float = 0.32
## Sprint 95: the outline's own reach (qa/sprint89/critique.md: "stair-stepped"): a side up to about one cell long
## (a stair's tread or riser) gets no straight piece, so a staircase of cells reads as one slanted curve;
## sides of two cells and more stay straight in their middle. The path keeps [constant CORNER_REACH].
const OUTLINE_CORNER_REACH: float = 0.58
## The longest piece of a drawn line, cell units, so each piece takes its own cell's floor height.
const STEP: float = 0.25


## The cells of the acting soldier's reach: every cell *query* marks reachable, plus the soldier's own *cell*.
## Empty when the fill marks none (no points left), so a soldier who cannot move gets no outline.
static func reach_cells(query: MoveMapResult, cell: Vector2i) -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	if query == null:
		return cells
	for y: int in range(query.height):
		for x: int in range(query.width):
			if query.state_at(query.index_of(x, y)) == MoveMapResult.STATE_REACHABLE:
				cells[Vector2i(x, y)] = true
	if not cells.is_empty():
		cells[cell] = true
	return cells


## The border of *cells* as closed loops of lattice corners in cell units, the area on each loop's left
## (outer borders anticlockwise, holes clockwise), corners only (no point mid-side); holes of at most
## [constant HOLE_MAX_CELLS] cells are left out. Where two cells touch only at a corner the walk turns left,
## so each keeps its own loop.
static func outline_loops(cells: Dictionary[Vector2i, bool]) -> Array[PackedVector2Array]:
	var edges: Dictionary[Vector2i, Array] = {}
	var order: Array[Vector2i] = []
	for c: Vector2i in cells:
		if not cells.has(Vector2i(c.x, c.y - 1)):
			_edge(edges, order, Vector2i(c.x, c.y), Vector2i(c.x + 1, c.y))
		if not cells.has(Vector2i(c.x + 1, c.y)):
			_edge(edges, order, Vector2i(c.x + 1, c.y), Vector2i(c.x + 1, c.y + 1))
		if not cells.has(Vector2i(c.x, c.y + 1)):
			_edge(edges, order, Vector2i(c.x + 1, c.y + 1), Vector2i(c.x, c.y + 1))
		if not cells.has(Vector2i(c.x - 1, c.y)):
			_edge(edges, order, Vector2i(c.x, c.y + 1), Vector2i(c.x, c.y))
	var loops: Array[PackedVector2Array] = []
	var total: int = 0
	for from: Vector2i in edges:
		total += DictRead.as_array(edges[from]).size()
	for start: Vector2i in order:
		while edges.has(start) and not DictRead.as_array(edges[start]).is_empty():
			var corners: Array[Vector2i] = [start]
			var at: Vector2i = start
			var heading: Vector2i = Vector2i.ZERO
			var closed: bool = false
			# Every cell side is walked once, so a loop never takes more steps than there are sides; a walk
			# that reaches a corner with no way on (which a border of whole cells cannot produce) is dropped.
			for _step: int in total:
				if not edges.has(at) or DictRead.as_array(edges[at]).is_empty():
					break
				var next: Vector2i = _take(edges, at, heading)
				heading = next - at
				at = next
				if at == start:
					closed = true
					break
				corners.append(at)
			if not closed:
				push_warning("XxiMarkerGuides: an outline walk did not close; left out")
				continue
			var loop: PackedVector2Array = _corners_only(corners)
			if loop.size() < 3:
				continue
			var area: float = signed_area(loop)
			if area < 0.0 and -area <= HOLE_MAX_CELLS + 0.01:
				continue
			loops.append(loop)
	return loops


static func _edge(edges: Dictionary[Vector2i, Array], order: Array[Vector2i], from: Vector2i, to: Vector2i) -> void:
	if not edges.has(from):
		edges[from] = []
		order.append(from)
	var out: Array = edges[from]
	out.append(to)


## The edge out of *at* to walk next: the leftmost turn from *heading* (straight on before a right turn).
static func _take(edges: Dictionary[Vector2i, Array], at: Vector2i, heading: Vector2i) -> Vector2i:
	var out: Array = edges[at]
	var best: int = 0
	var best_rank: int = -1
	for i: int in out.size():
		var to: Vector2i = out[i]
		var d: Vector2i = to - at
		var cross: int = heading.x * d.y - heading.y * d.x
		var rank: int = 1
		if heading == Vector2i.ZERO:
			rank = 1
		elif cross > 0:
			rank = 2
		elif cross < 0:
			rank = 0
		if rank > best_rank:
			best_rank = rank
			best = i
	var chosen: Vector2i = out[best]
	out.remove_at(best)
	return chosen


## The loop's corners where its direction turns, as points: lattice corner (i, j) is the point (i - 0.5, j - 0.5).
static func _corners_only(corners: Array[Vector2i]) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = corners.size()
	for k: int in n:
		var before: Vector2i = corners[(k - 1 + n) % n]
		var here: Vector2i = corners[k]
		var after: Vector2i = corners[(k + 1) % n]
		var a: Vector2i = here - before
		var b: Vector2i = after - here
		if a.x * b.y - a.y * b.x != 0:
			out.append(Vector2(here) - Vector2(0.5, 0.5))
	return out


## Twice nothing: the shoelace area of a closed loop (positive anticlockwise).
static func signed_area(loop: PackedVector2Array) -> float:
	var sum: float = 0.0
	var n: int = loop.size()
	for k: int in n:
		var p: Vector2 = loop[k]
		var q: Vector2 = loop[(k + 1) % n]
		sum += p.x * q.y - q.x * p.y
	return sum * 0.5


## A loop of right-angled corners moved *by* cell units to its left (into the area for an outer border).
static func inset(loop: PackedVector2Array, by: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = loop.size()
	for k: int in n:
		var a: Vector2 = (loop[k] - loop[(k - 1 + n) % n]).normalized()
		var b: Vector2 = (loop[(k + 1) % n] - loop[k]).normalized()
		out.append(loop[k] + (Vector2(-a.y, a.x) + Vector2(-b.y, b.x)) * by)
	return out


## Rounded corners: a point *reach* from each corner on every side longer than twice that, then two rounds of
## corner cutting (Chaikin). *closed* loops wrap; an open line keeps its two ends.
static func rounded(points: PackedVector2Array, closed: bool, reach: float) -> PackedVector2Array:
	var n: int = points.size()
	if n < 3:
		return points.duplicate()
	var dense: PackedVector2Array = PackedVector2Array()
	var sides: int = n if closed else n - 1
	for k: int in sides:
		var p: Vector2 = points[k]
		var q: Vector2 = points[(k + 1) % n]
		dense.append(p)
		var length: float = p.distance_to(q)
		if length > reach * 2.0 + 1e-4:
			var dir: Vector2 = (q - p) / length
			dense.append(p + dir * reach)
			dense.append(q - dir * reach)
	if not closed:
		dense.append(points[n - 1])
	for _round: int in 2:
		var cut: PackedVector2Array = PackedVector2Array()
		var m: int = dense.size()
		if not closed:
			cut.append(dense[0])
		var count: int = m if closed else m - 1
		for k: int in count:
			var p: Vector2 = dense[k]
			var q: Vector2 = dense[(k + 1) % m]
			cut.append(p.lerp(q, 0.25))
			cut.append(p.lerp(q, 0.75))
		if not closed:
			cut.append(dense[m - 1])
		dense = cut
	return dense


## *points* with no piece longer than *step* (pieces split evenly). Closed loops get their closing piece too,
## and the first point again at the end.
static func resampled(points: PackedVector2Array, closed: bool, step: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = points.size()
	if n == 0:
		return out
	var sides: int = n if closed else n - 1
	for k: int in sides:
		var p: Vector2 = points[k]
		var q: Vector2 = points[(k + 1) % n]
		var pieces: int = maxi(1, ceili(p.distance_to(q) / step))
		for i: int in pieces:
			out.append(p.lerp(q, float(i) / float(pieces)))
	out.append(points[0] if closed else points[n - 1])
	return out


## The open line *points* with *from_start* and *from_end* cell units cut off its two ends (empty when nothing
## is left).
static func trimmed(points: PackedVector2Array, from_start: float, from_end: float) -> PackedVector2Array:
	var total: float = 0.0
	for k: int in points.size() - 1:
		total += points[k].distance_to(points[k + 1])
	if total <= from_start + from_end + 1e-3:
		return PackedVector2Array()
	var out: PackedVector2Array = PackedVector2Array()
	var walked: float = 0.0
	var a: float = from_start
	var b: float = total - from_end
	for k: int in points.size() - 1:
		var p: Vector2 = points[k]
		var q: Vector2 = points[k + 1]
		var length: float = p.distance_to(q)
		var s0: float = walked
		var s1: float = walked + length
		walked = s1
		if s1 < a or s0 > b or length <= 0.0:
			continue
		var from: Vector2 = p.lerp(q, clampf((a - s0) / length, 0.0, 1.0))
		var to: Vector2 = p.lerp(q, clampf((b - s0) / length, 0.0, 1.0))
		if out.is_empty():
			out.append(from)
		out.append(to)
	return out


## The cells [method World.walk_path] walks from the selection to *target* over *query*, the soldier's cell
## first; empty unless the engine's walk succeeds with nothing in the way (the move would be refused) and
## the target is a reachable cell of the fill. The world is only read: the walk returns a value.
static func path_cells(world: World, query: MoveMapResult, slot: int, target: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if world == null or query == null or slot < 0 or not world.has_unit(slot):
		return cells
	if target.x < 0 or target.y < 0 or target.x >= query.width or target.y >= query.height:
		return cells
	if not query.is_reachable(target.x, target.y):
		return cells
	var walked: Dictionary = world.walk_path(query, slot, target.x, target.y)
	if not DictRead.as_bool(walked["ok"]) or DictRead.as_int(walked["blocked"]) != 0 \
			or DictRead.as_int(walked["steps"]) < 1:
		return cells
	var indices: PackedInt32Array = walked["path"]
	var width: int = world.resource.width
	for k: int in range(indices.size() - 1, -1, -1):
		cells.append(Vector2i(indices[k] % width, indices[k] / width))
	return cells


## The floor height (engine units) under the cell-unit point *p*: its own cell's when that is one of *cells*
## (or *cells* is empty), else the first of its neighbours that is, else *fallback*.
static func height_under(world: World, p: Vector2, cells: Dictionary[Vector2i, bool], fallback: int) -> int:
	var cell: Vector2i = Vector2i(roundi(p.x), roundi(p.y))
	var tries: Array[Vector2i] = [cell]
	if not cells.is_empty() and not cells.has(cell):
		tries = []
		var near: Vector2 = p - Vector2(cell)
		var sx: int = 1 if near.x >= 0.0 else -1
		var sy: int = 1 if near.y >= 0.0 else -1
		for d: Vector2i in [Vector2i(sx, 0), Vector2i(0, sy), Vector2i(sx, sy), Vector2i(-sx, 0), Vector2i(0, -sy)]:
			if cells.has(cell + d):
				tries.append(cell + d)
	for c: Vector2i in tries:
		if world.state.in_bounds(c.x, c.y):
			return world.state.height_at(world.state.index_of(c.x, c.y))
	return fallback


## Godot points for the cell-unit *points*, each at its floor height plus *lift*.
static func on_floor(world: World, points: PackedVector2Array, cells: Dictionary[Vector2i, bool],
		lift: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var last: int = 0
	for p: Vector2 in points:
		last = height_under(world, p, cells, last)
		out.append(Vector3(p.x * WorldSpace.FIELD_METRES, float(last) / WorldSpace.WORLD_UNITS_PER_METRE + lift,
			-p.y * WorldSpace.FIELD_METRES))
	return out


## The outline's lines in Godot space: the border of *cells* inset, rounded, cut into short pieces, each piece
## on its floor. Every loop is closed (its first point again at the end).
static func outline(world: World, cells: Dictionary[Vector2i, bool], lift: float) -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	if world == null:
		return lines
	for loop: PackedVector2Array in outline_loops(cells):
		var smooth: PackedVector2Array = rounded(inset(loop, INSET), true, OUTLINE_CORNER_REACH)
		lines.append(on_floor(world, resampled(smooth, true, STEP), cells, lift))
	return lines


## The path's line in Godot space: the walk's cell centres, rounded, *from_start* metres off the soldier's end
## (out of its ring) and *from_end* off the target's (sprint 95: short of the 1997 pointer there), on the floor.
static func path_line(world: World, cells: Array[Vector2i], from_start: float, from_end: float,
		lift: float) -> PackedVector3Array:
	if world == null or cells.size() < 2:
		return PackedVector3Array()
	var points: PackedVector2Array = PackedVector2Array()
	var on: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in cells:
		points.append(Vector2(c))
		on[c] = true
	var smooth: PackedVector2Array = rounded(points, false, CORNER_REACH) if points.size() > 2 else points
	var cut: PackedVector2Array = trimmed(smooth, from_start / WorldSpace.FIELD_METRES,
		from_end / WorldSpace.FIELD_METRES)
	if cut.size() < 2:
		return PackedVector3Array()
	return on_floor(world, resampled(cut, false, STEP), on, lift)


## A flat ribbon along *line* (Godot points), *half_width* metres to each side: UV.x runs -1 .. 1 across it
## (+1 on the line's left seen from above, the inside of an anticlockwise outline), UV.y the metres along it.
## Lines of fewer than two points are skipped; null when nothing is left.
static func ribbon(lines: Array[PackedVector3Array], half_width: float) -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for line: PackedVector3Array in lines:
		var n: int = line.size()
		if n < 2:
			continue
		var closed: bool = line[0].is_equal_approx(line[n - 1]) and n > 3
		var along: float = 0.0
		var base: int = vertices.size()
		for k: int in n:
			if k > 0:
				along += line[k].distance_to(line[k - 1])
			var prev: Vector3 = line[k - 1] if k > 0 else (line[n - 2] if closed else line[k])
			var next: Vector3 = line[k + 1] if k < n - 1 else (line[1] if closed else line[k])
			var t: Vector3 = next - prev
			t.y = 0.0
			if t.length() < 1e-5:
				t = Vector3(1.0, 0.0, 0.0)
			t = t.normalized()
			var left: Vector3 = Vector3(t.z, 0.0, -t.x)
			vertices.append(line[k] - left * half_width)
			uvs.append(Vector2(-1.0, along))
			vertices.append(line[k] + left * half_width)
			uvs.append(Vector2(1.0, along))
			if k > 0:
				var a: int = base + (k - 1) * 2
				indices.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	if indices.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A line's length in metres (the shader's end fades and its colour run).
static func line_length(line: PackedVector3Array) -> float:
	var total: float = 0.0
	for k: int in range(1, line.size()):
		total += line[k].distance_to(line[k - 1])
	return total
