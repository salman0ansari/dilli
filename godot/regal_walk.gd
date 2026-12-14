extends "res://palika_stone.gd"
## Ground-level walk on the Palika side of Outer Circle. Not a crossing.
## X east, Z south, metres. Map geometry © OpenStreetMap contributors,
## ODbL 1.0; reconstructed widening and source limits: docs/regal-outer-circle.md
## and docs/jeevan-bharati.md.
const Mohan := preload("res://mohan_singh_overlook.gd")
const HALF := 0.78
const END_PAD := 1.05
const VISTA := Vector2(64.095690, 47.831665)
const PIN := Vector2(27.65, 81.08) # node/4543453289 v4, inside way/103176783
# First point: old end cap centre. Up to 1.40 m inward around the fitted
# width of Radial Road 2, then way/1233744938 v5 vertices 22..27 and a
# stop part-way to 28. The flared walk is not a survey of pavement width.
const LINE := [
	Vector2(65.621310, -29.950804), Vector2(60.254708, -26.681850),
	Vector2(39.728652, -15.118985), Vector2(33.570321, -11.916144),
	Vector2(30.291808, -10.265104), Vector2(29.156462, -9.678618),
	Vector2(26.51, -6.49), Vector2(25.30, -2.25), Vector2(25.38, 1.52),
	Vector2(26.22, 4.63), Vector2(26.47, 5.52), Vector2(28.47, 8.78), VISTA
]

# Follow the same sidewalk through vertices 28..31; the cap sits at
# vertex 32. This player stop is before the cap, not at the building.
const LIC := Vector2(118.704987, 99.915336)
const FULL := LINE + [
	Vector2(108.54, 96.55), Vector2(111.39, 99.42),
	Vector2(113.55, 100.73), Vector2(116.08, 100.80), LIC
]

# The sidewalk crosses X = cut again south of the original walkable
# area. Project both sides onto the old wall; HALF is perpendicular.
static func slot(cut: float) -> Vector2:
	var axis := VISTA.direction_to(FULL[LINE.size()])
	var z := VISTA.y + (cut - VISTA.x) * axis.y / axis.x
	return Vector2(z - HALF / axis.x, z + HALF / axis.x)

# Join the sides at bisectors. A single strip between each pair of joints
# keeps the arm of the path closed even at a sharply changing heading.
static func sides(mouth: PackedVector2Array) -> Array[PackedVector2Array]:
	var road := PackedVector2Array([mouth[1]])
	var bank := PackedVector2Array([mouth[2]])
	for i in range(1, FULL.size()):
		var p: Vector2 = FULL[i]
		var before: Vector2 = FULL[i-1].direction_to(p)
		var after := before
		if i + 1 < FULL.size():
			after = p.direction_to(FULL[i+1])
		else:
			p += before * END_PAD
		var tangent := (before + after).normalized()
		var edge := Vector2(tangent.y, -tangent.x) * (HALF / tangent.dot(before))
		road.append(p - edge)
		bank.append(p + edge)
	return [road, bank]

static func outline(mouth: PackedVector2Array) -> PackedVector2Array:
	var pair := sides(mouth)
	pair[1].reverse()
	return PackedVector2Array([mouth[0]]) + pair[0] + pair[1] + PackedVector2Array([mouth[-1]])

func install(body: StaticBody3D, mouth: PackedVector2Array, surfaces: Dictionary, preview_mohan := false) -> void:
	var pair := sides(mouth)
	var road := pair[0]
	var bank := pair[1]
	var mohan: Mohan = null
	if preview_mohan:
		mohan = Mohan.new()
		if not mohan.prepare(road, surfaces):
			mohan.free()
			mohan = null
	var pavers := SurfaceTool.new()
	var kerb := SurfaceTool.new()
	var fallback := StandardMaterial3D.new()
	fallback.vertex_color_use_as_albedo = true
	for layer: SurfaceTool in [pavers, kerb]:
		layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	pavers.set_material(surfaces.get("pavers", fallback))
	kerb.set_material(surfaces.get("concrete", fallback))
	for i in range(1, road.size()):
		for side_index in pair.size():
			var side := pair[side_index]
			if side_index != 0 or mohan == null or i < Mohan.ENTRY_LEG or i > Mohan.EXIT_LEG:
				_limit(body, kerb, side[i - 1], side[i])
			elif i == Mohan.ENTRY_LEG:
				_limit(body, kerb, side[i - 1], Mohan.OPEN_A)
			elif i == Mohan.EXIT_LEG:
				_limit(body, kerb, Mohan.OPEN_B, side[i])
		var a := (road[i-1] + bank[i-1]) * 0.5
		var b := (road[i] + bank[i]) * 0.5
		_panel(body, a, b, Vector3(a.distance_to(b) + 1.16, 0.4, 2.05), -0.2)
		# Blend back into the actual mapped pavers at vertex 22. Only
		# the shoulder beyond the former cap needs new surface material.
		if i <= 6:
			_quad(pavers, Color("f2eee2"), _xyz(road[i-1]), _xyz(road[i]), _xyz(bank[i]), _xyz(bank[i-1]))
	_limit(body, kerb, road[-1], bank[-1])
	var mesh := ArrayMesh.new()
	for layer: SurfaceTool in [pavers, kerb]:
		layer.index()
		layer.commit(mesh)
	var paving := MeshInstance3D.new()
	paving.name = "OuterCircleWalk"
	paving.mesh = mesh
	body.add_child(paving)
	preload("res://regal_portico.gd").new().install(body, surfaces)
	if mohan != null:
		body.add_child(mohan)

func _xyz(p: Vector2, y := 0.036) -> Vector3:
	return Vector3(p.x, y, p.y)

func _panel(body: StaticBody3D, a: Vector2, b: Vector2, size: Vector3, y: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var panel := CollisionShape3D.new()
	panel.shape = shape
	panel.position = _xyz((a+b)*0.5, y)
	panel.rotation.y = -a.direction_to(b).angle()
	body.add_child(panel)

func _limit(body: StaticBody3D, kerb: SurfaceTool, a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	_panel(body, a, b, Vector3(length + 0.14, 2.0, 0.14), 1)
	var basis := Basis(Vector3.UP, -a.direction_to(b).angle())
	var at := _xyz((a+b)*0.5, 0)
	_box(kerb, Color("746557"), at + Vector3.UP * 0.044, Vector3(length + 0.07, 0.124, 0.13), basis)
	_box(kerb, Color("cfc5ad"), at + Vector3.UP * 0.115, Vector3(length + 0.075, 0.025, 0.14), basis)


# Outside the old A* bounds, retrace the bend rather than directing a
# player from the far side of the lawn straight across the museum grounds.
static func home(p: Vector2, joint: PackedVector2Array) -> PackedVector2Array:
	var path := PackedVector2Array([p])
	if Geometry2D.is_point_in_polygon(p, joint):
		return path
	var best := INF
	var corner := 0
	for i in range(1, FULL.size()):
		var close := Geometry2D.get_closest_point_to_segment(p, FULL[i-1], FULL[i])
		var gap := p.distance_squared_to(close)
		if gap < best:
			best = gap
			corner = i-1
	for i in range(corner, -1, -1):
		if path[-1].distance_to(FULL[i]) > 0.01:
			path.append(FULL[i])
	return path

static func clear_of_sides(p: Vector2, q: Vector2, rim: PackedVector2Array) -> bool:
	# Used only to advance early past one of the bent sidewalk's short
	# legs. The open edge at the old west cut is deliberately not included.
	for i in range(1, rim.size()):
		var edge := Geometry2D.get_closest_points_between_segments(p, q, rim[i-1], rim[i])
		if edge[0].distance_to(edge[1]) < 0.44:
			return false
	return true
