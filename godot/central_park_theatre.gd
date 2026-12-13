extends RefCounted
## Surface only, not a new park entrance. Two public map outlines are kept
## separate from their estimated treatment; see docs/central-park-theatre.md.
const SITE := preload("res://assets/central-park-theatre.tres")
const Borders := preload("res://park_borders.gd")
const SEATS_HASH := "e0d35dc7bffabce44ed4831bed62f6123c60c36ac52780100c9d81162da1e47c"
const STAGE_HASH := "b9fa41d6bf71f1dbb7bf3b1ede84d86f5a759842da4769fe2b4d5375da8800f0"
const BANKS := [Vector2(0.015, 0.285), Vector2(0.37, 0.63), Vector2(0.715, 0.985)]
const ROWS := 5
const PIECES := 12
const DEPTH := 0.60
const RISER := 0.275
const LIP := 0.105
const SAND := Color("ffebdb")
const STONE := Color("ece1d2")
const DARK := Color("655951")
var near_edge: PackedVector2Array
var far_edge: PackedVector2Array
var stage: PackedVector2Array
var brick := SurfaceTool.new()
var cap := SurfaceTool.new()
var lawn := SurfaceTool.new()
var paving := SurfaceTool.new()
var body := StaticBody3D.new()

# The fitted geometry depends on both the original loop and the supplement.
# Changing either outline should trigger a new fit, not block an existing walk.
static func _hash(points: PackedVector2Array) -> String:
	var coords := PackedStringArray()
	for p in points:
		coords.append(str(roundi(p.x * 100)))
		coords.append(str(roundi(p.y * 100)))
	return ",".join(coords).sha256_text()

static func fits(data: Dictionary) -> bool:
	if Borders.fit(data).is_empty():
		return false
	for f in data.features:
		if not f is Dictionary or f.get("id") != "way/164675808":
			continue
		return f.get("kind") == "path" and f.get("status") == "mapped" \
			and f.get("surface_class") == "footway" \
			and f.get("source") is String and f.source.contains("2026-12-12T23:06:34Z") \
			and f.get("width_m") is float and is_equal_approx(f.width_m, 2.05) \
			and f.get("length_m") is float and absf(f.length_m - 234.66) < 0.01
	return false

func install(street: Node3D, data: Dictionary, materials: Dictionary) -> void:
	var seats: PackedVector2Array = SITE.get_meta("seats")
	stage = SITE.get_meta("stage")
	if not fits(data) or _hash(seats) != SEATS_HASH or _hash(stage) != STAGE_HASH:
		body.free()
		return
	near_edge = seats.slice(17, 28)
	far_edge = seats.slice(0, 17)
	far_edge.reverse()
	body.name = "CentralParkTheatre"
	var layers := [brick, cap, lawn, paving]
	var surfaces := ["sandstone", "concrete", "grass", "pavers"]
	for i in layers.size():
		var material: Material = materials.get(surfaces[i])
		if material == null:
			var fallback := StandardMaterial3D.new()
			fallback.vertex_color_use_as_albedo = true
			material = fallback
		layers[i].begin(Mesh.PRIMITIVE_TRIANGLES)
		layers[i].set_material(material)
	_stage()
	for i in BANKS.size():
		_bank(BANKS[i])
		if i > 0:
			_aisle(BANKS[i - 1].y, BANKS[i].x)
	var mesh := ArrayMesh.new()
	for layer: SurfaceTool in layers:
		layer.index()
		layer.commit(mesh)
	var model := MeshInstance3D.new()
	model.name = "Terraces"
	model.mesh = mesh
	body.add_child(model)
	street.add_child(body)

# Sample the two sides independently by arc length. Their vertex counts
# differ; joining corresponding vertex indices would twist the terraces.
static func _along(path: PackedVector2Array, t: float) -> Vector2:
	var metres := 0.0
	for i in path.size() - 1:
		metres += path[i].distance_to(path[i + 1])
	var left := metres * t
	for i in path.size() - 1:
		var distance := path[i].distance_to(path[i + 1])
		if left <= distance:
			return path[i].lerp(path[i + 1], left / distance)
		left -= distance
	return path[-1]

func _seat(t: float, depth: float) -> Vector2:
	return _along(near_edge, t).lerp(_along(far_edge, t), depth)

static func _at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

# World-scale UVs on all horizontal surfaces. A vertical return keeps its
# own grain and faces the outside, regardless of which bank end it closes.
func _face(layer: SurfaceTool, color: Color, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, toward: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var reverse := normal.dot(toward) < 0
	if reverse:
		normal = -normal
	var u := Vector3.RIGHT if normal.y > 0.99 else a.direction_to(b)
	var v := u.cross(normal)
	layer.set_color(color.srgb_to_linear())
	layer.set_normal(normal)
	layer.set_tangent(Plane(u, -1.0))
	var points := [a, b, c] if reverse else [a, c, b]
	if c != d:
		points.append_array([a, c, d] if reverse else [a, d, c])
	for p: Vector3 in points:
		layer.set_uv(Vector2(p.dot(u), p.dot(v)) / 2.4)
		layer.add_vertex(p)

func _top(layer: SurfaceTool, tint: Color, y: float, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	_face(layer, tint, _at(a, y), _at(b, y), _at(c, y), _at(d, y), Vector3.UP)

func _wall(layer: SurfaceTool, tint: Color, a: Vector2, b: Vector2,
		low: float, high: float, facing: Vector2) -> void:
	_face(layer, tint, _at(a, low), _at(b, low), _at(b, high), _at(a, high), _at(facing, 0))

# The stage stays at the same playable grade as other surfaces. Both
# edging bands follow every bend of the mapped outline, not a stock disc.
func _stage() -> void:
	var centre := Vector2(257.6, -178.86)
	var rim := PackedVector2Array()
	for i in stage.size() - 1:
		var a := stage[i]
		var b := stage[i + 1]
		var m := centre.lerp(a, 0.94)
		var n := centre.lerp(b, 0.94)
		var p := centre.lerp(a, 0.915)
		var q := centre.lerp(b, 0.915)
		_top(brick, SAND, 0.043, a, b, n, m)
		_top(cap, DARK, 0.043, m, n, q, p)
		_top(cap, Color("ae9986"), 0.040, p, q, centre, centre)
		rim.append(p)
		_wall(brick, SAND, a, b, 0, 0.043, a - centre)
	_slabs(centre, rim)
	var west := stage.slice(9, 20)
	for i in 40:
		var a := float(i) / 40.0
		var b := float(i + 1) / 40.0
		var p := _along(west, a)
		var q := _along(west, b)
		_top(paving, STONE, 0.03, p.lerp(centre, 0.025), q.lerp(centre, 0.025), _seat(b, 0), _seat(a, 0))

# Clip individual local stone joints to the inner rim. The grout is
# slightly recessed below the surface, never a coplanar decal.
func _slabs(centre: Vector2, rim: PackedVector2Array) -> void:
	var along := stage[9].direction_to(stage[19])
	var across := along.orthogonal()
	var span := Rect2(Vector2.ZERO, Vector2.ZERO)
	var outline := PackedVector2Array()
	for p in rim:
		var offset := p - centre
		var point := Vector2(offset.dot(along), offset.dot(across))
		span = span.expand(point)
		outline.append(point)
	var size := Vector2(1.32, 0.78)
	var gap := Vector2(0.005, 0.005)
	var n := (span.size / size).ceil()
	for row in int(n.y):
		for col in int(n.x) + 1:
			var low := span.position + Vector2(col - 0.5 * (row % 2), row) * size
			var a := low + gap
			var b := low + size - gap
			var slab := PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
			var tone := STONE.darkened(float((row * 13 + col * 7 + row * col) % 11) * 0.007)
			for cut in Geometry2D.intersect_polygons(outline, slab):
				var indices := Geometry2D.triangulate_polygon(cut)
				for i in cut.size():
					cut[i] = centre + along * cut[i].x + across * cut[i].y
				for i in range(0, indices.size(), 3):
					var c := cut[indices[i + 2]]
					_top(cap, tone, 0.043, cut[indices[i]], cut[indices[i + 1]], c, c)

# Two at-grade radial passages. They connect to the inner loop behind the
# seats rather than trying to re-use any non-surface steps in the district.
func _aisle(a: float, b: float) -> void:
	var edges := [a, a + 0.008, b - 0.008, b]
	for i in 3:
		var p: float = edges[i]
		var q: float = edges[i + 1]
		var layer := paving if i == 1 else brick
		_top(layer, Color.WHITE, 0.03, _seat(p, 0), _seat(q, 0), _seat(q, 0.82), _seat(p, 0.82))

# Only the visible tiers are solid. Use short oriented boxes, the same
# primitive the route guide understands, leaving the aprons and aisles open.
func _collider(a: Vector2, b: Vector2, c: Vector2, d: Vector2, height: float) -> void:
	var mid := (a + b + c + d) * 0.25
	var axis := (b + c - a - d).normalized()
	var span := Vector2.ZERO
	for p: Vector2 in [a, b, c, d]:
		var offset := p - mid
		span = span.max(Vector2(offset.dot(axis), offset.cross(axis)).abs())
	var box := BoxShape3D.new()
	box.size = Vector3(2.0 * span.x, height, 2.0 * span.y)
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = _at(mid, height * 0.5)
	collider.rotation.y = -axis.angle()
	body.add_child(collider)

func _bank(limits: Vector2) -> void:
	for row in ROWS:
		var front := row * DEPTH / ROWS
		var back := (row + 1) * DEPTH / ROWS
		var top := 0.125 + (row + 1) * RISER
		var low := 0.0 if row == 0 else top - RISER - 0.032
		for i in PIECES:
			var u := lerpf(limits.x, limits.y, float(i) / PIECES)
			var v := lerpf(limits.x, limits.y, float(i + 1) / PIECES)
			var a := _seat(u, front)
			var b := _seat(v, front)
			var c := _seat(v, back)
			var d := _seat(u, back)
			if i % 2 == 0:
				var end := lerpf(limits.x, limits.y, float(i + 2) / PIECES)
				_collider(a, _seat(end, front), _seat(end, back), d, top)
			var tint := SAND.darkened(float((row * 5 + i * 3) % 7) * 0.014)
			_wall(brick, tint, a, b, low, top - LIP, a - d)
			_wall(cap, DARK, a, b, top - LIP, top - 0.079, a - d)
			_wall(cap, STONE, a, b, top - 0.079, top, a - d)
			# A pale seat course with a narrow mortar joint and a grass shelf.
			var m := a.lerp(d, 0.32)
			var n := b.lerp(c, 0.32)
			_top(cap, DARK, top - 0.014, a, b, n, m)
			_top(cap, STONE, top, a.lerp(b, 0.008), b.lerp(a, 0.008), n.lerp(m, 0.008), m.lerp(n, 0.008))
			_wall(cap, STONE, m, n, top - 0.03, top, d - a)
			_top(lawn, Color.WHITE, top - 0.026, m, n, c, d)
			if i == 0:
				_side(a, d, top, a - b)
			if i == PIECES - 1:
				_side(b, c, top, b - a)
			if row == ROWS - 1:
				_side(c, d, top - 0.026, d - a)

func _side(a: Vector2, b: Vector2, height: float, toward: Vector2) -> void:
	_wall(brick, SAND, a, b, 0, height - LIP, toward)
	_wall(cap, STONE, a, b, height - LIP, height, toward)
