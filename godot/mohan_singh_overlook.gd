extends StaticBody3D
## Fitted exterior overlook, never a market entrance or traffic instruction.
## Projected OSM paths © OpenStreetMap contributors, ODbL 1.0.
const Stone := preload("res://palika_stone.gd")
const SHA := "222ed2a2231fb2e33343313f55d2d602a4051afd2891eb04f30345db665e3fc1"
const HALF := 0.78
const ENTRY_LEG := 9
const EXIT_LEG := 11
const FORK := Vector2(26.22, 4.63)
const OPEN_A := Vector2(25.326445, 4.313059)
const OPEN_B := Vector2(25.789682, 5.902678)
const VIEW := Vector2(-27.30, -15.37)
const CAP := Vector2(-27.75, -16.24)
const LOOK := Vector2(-52.403538, 50.309390)
const FACADE_WEST := Vector3(-72.85, 0.0, 60.66)
const FACADE_EAST := Vector3(-51.18, 0.0, 49.69)
# Reversed way/1234918801 v3, reversed way/1484217578 v2,
# way/1234918814 v2, then a clipped start of way/1484217576 v2.
const LINE := [
	FORK, Vector2(16.87, 11.38), Vector2(5.47, 20.97),
	Vector2(3.67, 22.45), Vector2(-1.99, 16.78), Vector2(-7.74, 20.05),
	Vector2(-10.91, 15.04), Vector2(-15.15, 7.24), Vector2(-21.99, -5.37),
	Vector2(-25.07, -11.05), CAP,
]
var sides: Array[PackedVector2Array] = []
var outline := PackedVector2Array()

static func fits(road: PackedVector2Array, map_sha: String) -> bool:
	return map_sha == SHA and road.size() > EXIT_LEG \
		and OPEN_A.distance_to(Geometry2D.get_closest_point_to_segment(OPEN_A, road[ENTRY_LEG - 1], road[ENTRY_LEG])) < 0.001 \
		and OPEN_B.distance_to(Geometry2D.get_closest_point_to_segment(OPEN_B, road[EXIT_LEG - 1], road[EXIT_LEG])) < 0.001

func prepare(road: PackedVector2Array, surfaces: Dictionary) -> bool:
	if not fits(road, FileAccess.get_sha256("res://assets/connaught-place.json")):
		return false
	var a := PackedVector2Array([OPEN_A])
	var b := PackedVector2Array([OPEN_B])
	for i in range(1, LINE.size()):
		var p: Vector2 = LINE[i]
		var previous: Vector2 = LINE[i - 1]
		var before := previous.direction_to(p)
		var after := before if i == LINE.size() - 1 else p.direction_to(LINE[i + 1])
		var line := (before + after).normalized()
		var rim := Vector2(line.y, -line.x) * (HALF / line.dot(before))
		a.append(p - rim)
		b.append(p + rim)
	var reverse := b.duplicate()
	reverse.reverse()
	outline = a + reverse
	if Geometry2D.triangulate_polygon(outline).size() != 60 or not contains(VIEW):
		return false
	sides = [a, b]
	name = "MohanSinghOverlook"
	var stone := Stone.new()
	var kerb := SurfaceTool.new()
	kerb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fallback := StandardMaterial3D.new()
	fallback.vertex_color_use_as_albedo = true
	kerb.set_material(surfaces.get("concrete", fallback))
	for i in range(1, LINE.size()):
		var p: Vector2 = LINE[i - 1]
		var q: Vector2 = LINE[i]
		# Match the old collision plane. Existing pavers and crossing enamel
		# stay visible; no duplicate deck or fabricated crosswalk repaint.
		_panel(p, q, Vector3(p.distance_to(q) + 1.60, 0.4, 2.36), -0.2)
		for side in sides:
			_edge(side[i - 1], side[i])
			if i in [3, 4, 5, 6, 10]:
				_kerb(stone, kerb, side[i - 1], side[i])
	_edge(a[-1], b[-1])
	_kerb(stone, kerb, a[-1], b[-1])
	kerb.index()
	var edge := MeshInstance3D.new()
	edge.name = "MohanOverlookKerbs"
	edge.mesh = kerb.commit()
	add_child(edge)
	_frontage(stone)
	return true

func _panel(a: Vector2, b: Vector2, size: Vector3, y: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var body := CollisionShape3D.new()
	var at := (a + b) * 0.5
	body.shape = shape
	body.position = Vector3(at.x, y, at.y)
	body.rotation.y = -a.direction_to(b).angle()
	add_child(body)

func _edge(a: Vector2, b: Vector2) -> void:
	_panel(a, b, Vector3(a.distance_to(b) + 0.14, 2.0, 0.14), 1.0)

func _kerb(stone: RefCounted, batch: SurfaceTool, a: Vector2, b: Vector2) -> void:
	var p := (a + b) * 0.5
	var length := a.distance_to(b)
	var turn := Basis(Vector3.UP, -a.direction_to(b).angle())
	stone._box(batch, Color("ae9c86"), Vector3(p.x, 0.059, p.y), Vector3(length + 0.05, 0.118, 0.13), turn)

func _frontage(stone: RefCounted) -> void:
	# Original small closed name band on the retained shell's visible face,
	# not a reconstruction of its current elevation or a model of a shop.
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.roughness = 0.84
	var panels := SurfaceTool.new()
	panels.begin(Mesh.PRIMITIVE_TRIANGLES)
	panels.set_material(finish)
	stone._box(panels, Color("514b43"), Vector3(0, 4.75, 0.11), Vector3(18.4, 1.47, 0.22))
	for y: float in [4.00, 5.50]:
		stone._box(panels, Color("a39681"), Vector3(0, y, 0.12), Vector3(18.55, 0.085, 0.24))
	panels.index()
	var fascia := MeshInstance3D.new()
	fascia.name = "MohanSinghFittedFascia"
	var x := FACADE_EAST.direction_to(FACADE_WEST)
	fascia.transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (FACADE_WEST + FACADE_EAST) * 0.5)
	fascia.mesh = panels.commit()
	fascia.visibility_range_end = 110.0
	var signboard := Label3D.new()
	signboard.text = "MOHAN SINGH PLACE"
	signboard.font_size = 154
	signboard.pixel_size = 0.007
	signboard.outline_size = 0
	signboard.double_sided = false
	signboard.shaded = true
	signboard.modulate = Color("f0e4cb")
	signboard.position = Vector3(0, 4.75, 0.24)
	signboard.visibility_range_end = 110.0
	fascia.add_child(signboard)
	add_child(fascia)

func contains(p: Vector2) -> bool:
	return not outline.is_empty() and Geometry2D.is_point_in_polygon(p, outline)

func return_to_regal(p: Vector2) -> PackedVector2Array:
	if not contains(p):
		return PackedVector2Array()
	var best := INF
	var segment := 0
	var projected := p
	for i in range(1, LINE.size()):
		var q := Geometry2D.get_closest_point_to_segment(p, LINE[i - 1], LINE[i])
		if p.distance_squared_to(q) < best:
			best = p.distance_squared_to(q)
			segment = i - 1
			projected = q
	var path := PackedVector2Array([p])
	if p.distance_to(projected) > 0.005:
		path.append(projected)
	for i in range(segment, -1, -1):
		if path[-1].distance_to(LINE[i]) > 0.005:
			path.append(LINE[i])
	return path
