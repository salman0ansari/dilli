extends "res://tests/middle_circle_loop.gd"
## Actual mapped scene and raw runtime meshes; never a visual screenshot test.
const Kit := preload("res://g_block_facade.gd")
const S := Vector2(49.95, -168.67)
const N := Vector2(48.27, -143.37)
const COURSE := [1.75, 5.13, 8.35]
const SURFACES := ["GBlockFittedPlaster", "GBlockPaintedSash", "GBlockOpaqueGlazing"]
var origin := Vector3(S.x, 0.0, S.y)
var edge := Vector3(N.x - S.x, 0.0, N.y - S.y).normalized()
var out := Vector3(edge.z, 0.0, -edge.x)
var triangles: Array[Dictionary] = []
var planes: Dictionary = {}

func _visit() -> bool:
	if not _require(OS.get_cmdline_user_args().has("--check-middle-seams"), "Run the façade probe with the bounded seam fixture"): return false
	if not _mesh() or not _shots() or not _coplanar(): return false
	print("DILLI_G_BLOCK_RUNTIME_GEOMETRY_OK triangles=", triangles.size(), " groups=", planes.size())
	return await super._visit()

func _world(local: Vector3) -> Vector3:
	return origin + edge * local.x + Vector3.UP * local.y + out * local.z

func _in_frame(world: Vector3) -> Vector3:
	var d := world - origin
	return Vector3(d.dot(edge), d.y, d.dot(out))

func _mesh() -> bool:
	var surface := tile.get_node_or_null("GBlockFittedExterior") as MeshInstance3D
	if not _require(surface != null and surface.get_child_count() == 0 and surface.mesh != null
			and surface.position == Vector3.ZERO and surface.mesh.get_surface_count() == 3, "Missing art-only façade kit"): return false
	var mesh := surface.mesh
	var repeat := Kit.new().build(mesh.surface_get_material(0))
	var color_set := {}
	var span := S.distance_to(N)
	var min_corner := Vector2(INF, INF)
	var max_corner := Vector2(-INF, -INF)
	var batch_sizes := PackedInt32Array()
	for batch in mesh.get_surface_count():
		var m := mesh.surface_get_material(batch) as BaseMaterial3D
		if not _require(m != null and m.resource_name == SURFACES[batch]
				and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
				and m.vertex_color_use_as_albedo, "Wrong or transparent façade material"): break
		var arrays := mesh.surface_get_arrays(batch)
		var comparison := repeat.mesh.surface_get_arrays(batch)
		for field: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
			_require(arrays[field] == comparison[field], "Fitted art generation is not repeatable")
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		batch_sizes.append(int(indices.size() / 3.0))
		for i in verts.size():
			var p := _in_frame(verts[i])
			if not _require(p.is_finite() and norms[i].is_finite() and p.x >= 1.1 and p.x <= span - 1.1
					and p.y >= 0.72 and p.y <= 9.38 and p.z >= 0.0195 and p.z <= 0.247,
					"Vertex breaks G wall envelope: %s" % p): break
			min_corner = min_corner.min(Vector2(p.x, p.z))
			max_corner = max_corner.max(Vector2(p.x, p.z))
			if batch == 2:
				color_set[colors[i].to_rgba32()] = true
		for i in range(0, indices.size(), 3):
			var a := verts[indices[i]]
			var b := verts[indices[i + 1]]
			var c := verts[indices[i + 2]]
			var cw := (c - a).cross(b - a)
			if not _require(cw.length_squared() > 1.0e-10 and cw.normalized().dot(norms[indices[i]]) > 0.99,
					"Degenerate or reversed runtime triangle"): break
			triangles.append({"surface": batch, "a": a, "b": b, "c": c})
			_group([_in_frame(a), _in_frame(b), _in_frame(c)])
	repeat.free()
	if not _require(batch_sizes == PackedInt32Array([972, 828, 144]) and color_set.size() >= 16
			and is_equal_approx(span, 25.355717), "Art budget, variation or source frontage changed"): return false
	var fitted := PackedVector2Array()
	for corner: Vector2 in [min_corner, Vector2(max_corner.x, min_corner.y), max_corner, Vector2(min_corner.x, max_corner.y)]:
		var world := _world(Vector3(corner.x, 0.0, corner.y))
		fitted.append(Vector2(world.x, world.z))
	var gap := INF
	for i in fitted.size():
		for j in tile.outline.size():
			var nearest := Geometry2D.get_closest_points_between_segments(fitted[i - 1], fitted[i], tile.outline[j - 1], tile.outline[j])
			gap = minf(gap, nearest[0].distance_to(nearest[1]))
	_require(Geometry2D.intersect_polygons(fitted, tile.outline).is_empty() and gap >= 0.20,
		"Entire render-only envelope must clear the real walk strip")
	print("DILLI_G_BLOCK_MESH_SURFACES tris=", batch_sizes, " glass_colors=", color_set.size(), " strip_gap=", gap,
		" local_fit=", min_corner, "..", max_corner)
	return failure == 0

func _first_ray(at: Vector3, direction: Vector3) -> Dictionary:
	var first := {"surface": -1, "at": Vector3.ZERO, "d": INF}
	for tri in triangles:
		var hit: Variant = Geometry3D.ray_intersects_triangle(at, direction, tri.a, tri.b, tri.c)
		if hit is Vector3:
			var dist: float = at.distance_squared_to(hit)
			if dist < first.d:
				first = {"surface": tri.surface, "at": hit, "d": dist}
	return first

func _shots() -> bool:
	var direct := 0
	for bay in 6:
		var x := S.distance_to(N) * (float(bay) + 0.5) / 6.0
		for level: float in COURSE:
			for dx: float in [-0.29, 0.29]:
				for dy: float in [-0.34, 0.34]:
					var hit := _first_ray(_world(Vector3(x + dx, level + dy, 2.0)), -out)
					if not _require(hit.surface == 2, "Normal check finds a blocked window only: %s" % hit): return false
					var depth := _in_frame(hit.at).z
					if not _require(depth >= 0.0445 and depth <= 0.0615, "Glazing not recessed behind sill and sash"): return false
					direct += 1
			var sill := _first_ray(_world(Vector3(x, level - 0.88, 2.0)), -out)
			if not _require(sill.surface == 0 and absf(_in_frame(sill.at).z - 0.246) < 0.001,
					"Expected a projecting shelf below the panes"): return false
	var oblique := 0
	var hero_x := S.distance_to(N) * 2.5 / 6.0
	var target := _world(Vector3(hero_x - 0.29, 5.47, 0.053))
	for point: Vector2 in [Vector2(63.62, -158.60), Vector2(64.91, -176.24)]:
		var eye := Vector3(point.x, 1.65, point.y)
		var hit := _first_ray(eye, eye.direction_to(target))
		if not _require(tile.contains(point) and hit.surface == 2, "Reported G eye cannot see the chosen opaque pane"): return false
		oblique += 1
	print("DILLI_G_BLOCK_REVEALS panes=", direct, " sills=18 oblique=", oblique)
	return true

func _group(a: Array[Vector3]) -> void:
	var n := (a[1] - a[0]).cross(a[2] - a[0]).normalized()
	var major := 0
	for axis in [1, 2]:
		if absf(n[axis]) > absf(n[major]):
			major = axis
	if n[major] < 0.0:
		n = -n
	var key := Vector4i(roundi(n.x * 1000.0), roundi(n.y * 1000.0), roundi(n.z * 1000.0), roundi(n.dot(a[0]) * 2000.0))
	var p := PackedVector2Array()
	for v in a:
		match major:
			0: p.append(Vector2(v.y, v.z))
			1: p.append(Vector2(v.x, v.z))
			2: p.append(Vector2(v.x, v.y))
	var rect := Rect2(p[0], Vector2.ZERO).expand(p[1]).expand(p[2])
	if not planes.has(key):
		planes[key] = []
	planes[key].append({"polygon": p, "rect": rect})

func _coplanar() -> bool:
	# Allow contact at shared edges but no positive-area coincident triangle.
	for group: Array in planes.values():
		for i in group.size():
			var a: Dictionary = group[i]
			for j in range(i + 1, group.size()):
				var b: Dictionary = group[j]
				var overlap: Rect2 = a.rect.intersection(b.rect)
				if not overlap.has_area() or overlap.get_area() < 0.00002:
					continue
				for piece: PackedVector2Array in Geometry2D.intersect_polygons(a.polygon, b.polygon):
					var area := 0.0
					for k in piece.size():
						area += (piece[k - 1] - piece[0]).cross(piece[k] - piece[0])
					if not _require(absf(area) * 0.5 < 0.00002, "Coplanar triangle overlap above 0.2 cm²: %s" % (absf(area) * 0.5)):
						return false
	return true
