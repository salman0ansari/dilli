extends StaticBody3D
## Bounded Middle Circle exterior tile, west of the original playable area.
## Source and fitted dimensions: docs/middle-circle-loop.md.
const Stone := preload("res://palika_stone.gd")
const CUT := 87.49456787109375
const FLOOR_CUT := CUT - 3.65
const HALF := 0.78
const ANCHOR := Vector2(89.87, -261.29)
const G_VIEW := Vector2(63.62, -158.60)
const PHELPS_VIEW := Vector2(53.289499, -123.336982)
const ONKAR_VIEW := Vector2(57.972061, -96.889839)
const ROAD := Color("827b6e")
const WALK := Color("d2c6ad")
const EDGE := Color("8c7e6e")
const SHA := "222ed2a2231fb2e33343313f55d2d602a4051afd2891eb04f30345db665e3fc1"
# ODbL. In order: reversed ways 1514833516/1, 1514833517/1 and
# 1494413074/2; 1466288327/3 v8→0; 1466377052/3 v0→5;
# 1466288326/4 v0→14 (five fitted offsets on the A side).
const LINE := [
	ANCHOR, Vector2(86.48, -263.19), Vector2(84.67, -264.21), Vector2(83.10, -265.09),
	Vector2(79.56, -267.08), Vector2(72.67, -252.09), Vector2(62.84, -225.50),
	Vector2(56.66, -201.11), Vector2(51.61, -173.33), Vector2(50.90, -141.60),
	Vector2(54.99, -110.34), Vector2(60.30, -86.39), Vector2(66.32, -68.45),
	Vector2(68.44, -62.94), Vector2(74.01, -65.08), Vector2(75.74, -65.75),
	Vector2(77.72, -66.41), Vector2(79.44, -66.92), Vector2(71.71, -89.40),
	Vector2(66.05, -113.35), Vector2(63.60, -135.79), Vector2(63.31, -140.70),
	Vector2(63.62, -158.60), Vector2(64.02, -164.12), Vector2(64.91, -176.24),
	Vector2(68.52, -203.58), Vector2(73.70, -228.04), Vector2(78.51, -239.28),
	Vector2(84.45, -251.30), Vector2(87.55, -256.96), Vector2(87.66, -257.18), ANCHOR,
]

var sides: Array[PackedVector2Array] = []
var outline := PackedVector2Array()
var north := Vector2.ZERO
var south := Vector2.ZERO
var mesh_triangles := 0

static func _at_cut(a: Vector2, b: Vector2, x: float) -> Vector2:
	return Vector2(x, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))

static func _trim(line: PackedVector2Array, x: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		if (a.x <= x) != (b.x <= x):
			out.append(_at_cut(a, b, x))
		if b.x <= x:
			out.append(b)
	return out

static func _clip(face: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in face.size():
		var a := face[i]
		var b := face[(i + 1) % face.size()]
		if a.x <= CUT:
			out.append(a)
		if (a.x <= CUT) != (b.x <= CUT):
			out.append(_at_cut(a, b, CUT))
	return out

static func _rim(sign: float) -> PackedVector2Array:
	var side := PackedVector2Array()
	for i in LINE.size():
		var p: Vector2 = LINE[i]
		var previous: Vector2 = p if i == 0 else LINE[i - 1]
		var before := p.direction_to(LINE[i + 1]) if i == 0 else previous.direction_to(p)
		var after := before if i == LINE.size() - 1 else p.direction_to(LINE[i + 1])
		var tangent := (before + after).normalized()
		side.append(p + Vector2(tangent.y, -tangent.x) * (sign * HALF / tangent.dot(before)))
	return side

func contains(at: Vector2) -> bool:
	return not outline.is_empty() and Geometry2D.is_point_in_polygon(at, outline)

func prepare(data: Dictionary, materials: Dictionary) -> bool:
	# Called only after the shared layout check. Never open a wall against a
	# stale base export, a rounded origin, or an unbuilt/incomplete tile.
	if data.get("origin") != [77.2167, 28.6314] or FileAccess.get_sha256("res://assets/connaught-place.json") != SHA:
		return false
	var left := _rim(-1.0)
	var right := _rim(1.0)
	sides = [_trim(left, CUT), _trim(right, CUT)]
	north = Vector2(sides[0][0].y, sides[1][0].y)
	south = Vector2(sides[1][-1].y, sides[0][-1].y)
	if north.distance_to(Vector2(-263.515520, -261.727207)) > 0.001 or south.distance_to(Vector2(-258.519340, -255.235048)) > 0.001:
		return false
	var reversed := sides[1].duplicate()
	reversed.reverse()
	outline = sides[0] + reversed
	if Geometry2D.triangulate_polygon(outline).is_empty():
		return false
	var paving := _batch(materials.get("pavers"))
	var road := _batch(materials.get("asphalt"))
	var kerb := _batch(materials.get("concrete"))
	for i in range(LINE.size() - 1):
		var face := _clip(PackedVector2Array([left[i], left[i + 1], right[i + 1], right[i]]))
		var lane := i < 4 or (i >= 13 and i <= 16)
		for j in range(1, face.size() - 1):
			if lane:
				_surface(road, ROAD, face[0], face[j], face[j + 1])
			else:
				_surface(paving, WALK, face[0], face[j], face[j + 1])
	if mesh_triangles != 62:
		return false
	var stone := Stone.new()
	for side in sides:
		for i in range(1, side.size()):
			var a := side[i - 1]
			var b := side[i]
			var along := a.direction_to(b)
			_box(a, b, Vector3(a.distance_to(b) + 0.12, 2.0, 0.14), 1.0)
			# Do not suggest a raised median along either street crossing.
			if a.distance_to(LINE[2]) > 5.5 and b.distance_to(LINE[2]) > 5.5 and a.distance_to(LINE[15]) > 5.5 and b.distance_to(LINE[15]) > 5.5:
				stone._box(kerb, EDGE, _xyz((a + b) * 0.5, 0.053),
					Vector3(a.distance_to(b) + 0.03, 0.104, 0.12), Basis(Vector3.UP, -along.angle()))
	# Use horizontal boxes with a small overlap under the bends and old
	# floor. The retaining sides, not the floor width, determine access.
	var centre := _trim(PackedVector2Array(LINE), FLOOR_CUT)
	for i in range(1, centre.size()):
		var a := centre[i - 1]
		var b := centre[i]
		_box(a, b, Vector3(a.distance_to(b) + 1.76, 0.4, 2.05), -0.2)
	var mesh := ArrayMesh.new()
	# The two crossings are asphalt patches, not painted markings. The
	# walls here are a game constraint; their dim edge is deliberately low.
	for batch: SurfaceTool in [paving, road, kerb]:
		batch.index()
		batch.commit(mesh)
	_place_mesh(mesh, "MiddleCirclePaving")
	_frontage(materials)
	name = "MiddleCircleLoop"
	return true

func _batch(value: Variant) -> SurfaceTool:
	var layer := SurfaceTool.new()
	layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	if value is BaseMaterial3D:
		var material: BaseMaterial3D = value.duplicate()
		material.vertex_color_use_as_albedo = true
		material.uv1_triplanar = false
		material.uv1_scale = Vector3.ONE
		material.albedo_color = Color.WHITE
		layer.set_material(material)
	else:
		var fallback := StandardMaterial3D.new()
		fallback.vertex_color_use_as_albedo = true
		layer.set_material(fallback)
	return layer

func _surface(batch: SurfaceTool, tint: Color, a: Vector2, b: Vector2, c: Vector2) -> void:
	var cross := (b - a).cross(c - a)
	for p: Vector2 in ([a, b, c] if cross > 0.0 else [a, c, b]):
		batch.set_normal(Vector3.UP)
		batch.set_tangent(Plane(Vector3.RIGHT, -1.0))
		batch.set_uv(p / 2.4)
		batch.set_color(tint.srgb_to_linear())
		batch.add_vertex(_xyz(p, 0.036))
	mesh_triangles += 1

func _xyz(at: Vector2, y: float) -> Vector3:
	return Vector3(at.x, y, at.y)

func _box(a: Vector2, b: Vector2, size: Vector3, height: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var body := CollisionShape3D.new()
	body.shape = shape
	body.position = _xyz((a + b) * 0.5, height)
	body.rotation.y = -a.direction_to(b).angle()
	add_child(body)

func _place_mesh(mesh: ArrayMesh, label: String) -> void:
	var display := MeshInstance3D.new()
	display.name = label
	display.mesh = mesh
	add_child(display)

func _frontage(materials: Dictionary) -> void:
	# An original shallow, closed façade treatment on just one G Block
	# face (way/611101894 v6, verts 21–22). Not a photo or entrance model.
	var trim := _batch(materials.get("plaster"))
	var glass := _batch(materials.get("glass"))
	var mason := Stone.new()
	var north_corner := Vector2(48.27, -143.37)
	var south_corner := Vector2(49.95, -168.67)
	var along := south_corner.direction_to(north_corner)
	var outer := Vector2(along.y, -along.x)
	var frame := Basis(Vector3.UP, -along.angle())
	for bay in 6:
		var at := south_corner.lerp(north_corner, (bay + 0.5) / 6.0)
		for height: float in [1.75, 5.13, 8.35]:
			mason._box(trim, Color("cec5b6"), _xyz(at + outer * 0.075, height),
				Vector3(1.68, 1.94, 0.15), frame)
			mason._box(glass, Color("3b4443"), _xyz(at + outer * 0.16, height + 0.04),
				Vector3(1.35, 1.60, 0.025), frame)
			mason._box(trim, Color("b3aa9c"), _xyz(at + outer * 0.18, height - 0.94),
				Vector3(1.87, 0.13, 0.24), frame)
	var mesh := ArrayMesh.new()
	for batch: SurfaceTool in [trim, glass]:
		batch.index()
		batch.commit(mesh)
	_place_mesh(mesh, "GBlockFittedExterior")

func returns_from(p: Vector2) -> Array[PackedVector2Array]:
	# Both arcs share the same mainland handoff. Check the actual player's
	# connector and all live props in WalkGuide rather than trusting a hint.
	var near := INF
	var leg := 0
	var at := p
	for i in range(1, LINE.size()):
		var q := Geometry2D.get_closest_point_to_segment(p, LINE[i - 1], LINE[i])
		var gap := p.distance_squared_to(q)
		if gap < near:
			near = gap
			leg = i
			at = q
	var north_path := PackedVector2Array([p])
	if p.distance_to(at) > 0.005:
		north_path.append(at)
	var south_path := north_path.duplicate()
	for i in range(leg - 1, -1, -1):
		if north_path[-1].distance_to(LINE[i]) > 0.005:
			north_path.append(LINE[i])
	for i in range(leg, LINE.size()):
		if south_path[-1].distance_to(LINE[i]) > 0.005:
			south_path.append(LINE[i])
	return [north_path, south_path]
