extends RefCounted
## F Block's return along Radial Road 7. Locations © OpenStreetMap
## contributors (ODbL). The paved court, seating, planting and relief are
## original game fittings, not mapped street furniture. See docs/f-block.md.
const Borders := preload("res://park_borders.gd")
const CORNER := Vector2(423.30, -54.75) # node/11399280778
const NEXT := Vector2(441.23, -41.58) # next vertex on way/1306311536
const WALL := [Vector2(421.92, -52.56), Vector2(444.19, -35.98)]
const LENGTHS := {
	"way/1306311536": 188.903, "way/1412259616": 12.618,
	"way/1229190547": 25.359, "way/1232660335": 23.074, "way/24577482": 110.241
}
const OMIT := {
	"way/1175380916": "restricted_access",
	"way/1487225955": "not_public_surface", "way/1488006966": "not_public_surface"
}
const CENTRES := [5.50, 16.65]
const HALF := 2.0
const RADIUS := 0.64
const TOP := 0.785
const SEAT := Vector3(3.60, 0.495, 0.49)
const CREAM := Color("fffaed")
const SLATE := Color("485052")
const IRON := Color("29302d")

var stone := SurfaceTool.new()
var red := SurfaceTool.new()
var paving := SurfaceTool.new()
var wood := SurfaceTool.new()
var metal := SurfaceTool.new()
var shoots := Borders.Sprig.new(1306311536)
var frame := Transform3D.IDENTITY

# Don't put solids on an unreviewed pavement or a different export.
static func fits(data: Dictionary) -> bool:
	if data.get("axis") != "X east, Y up, Z south" or data.get("origin") != [77.2167, 28.6314]:
		return false
	if not data.get("features") is Array: return false
	var seen := {}
	for feature in data.features:
		if not feature is Dictionary: return false
		var id: Variant = feature.get("id")
		if LENGTHS.has(id):
			var width := 7.20 if id == "way/24577482" else 2.05
			if not feature.get("length_m") is float or absf(feature.length_m - LENGTHS[id]) > 0.002 \
					or not feature.get("width_m") is float or not is_equal_approx(feature.width_m, width) \
					or feature.get("painted_crossing") != false or feature.get("status") != "mapped":
				return false
		elif OMIT.has(id):
			if feature.get("status") != "omitted" or feature.get("reason") != OMIT[id]: return false
		elif id == "way/1412503965":
			if feature.get("status") != "mapped" or feature.get("facade") != "estimated_colonnade" \
					or not feature.get("roof_outline") is Array or feature.roof_outline.size() != 10:
				return false
			for i in WALL.size():
				var pair: Variant = feature.roof_outline[5+i]
				if not pair is Array or pair.size() != 2 or not pair[0] is float or not pair[1] is float \
						or Vector2(pair[0], pair[1]).distance_to(WALL[i]) > 0.01:
					return false
		else:
			continue
		if seen.has(id) or not feature.get("source") is String \
				or not feature.source.contains("2026-12-12T23:06:34Z"): return false
		seen[id] = true
	return seen.size() == LENGTHS.size() + OMIT.size() + 1

func install(street: Node3D, data: Dictionary, materials: Dictionary) -> void:
	if not fits(data): return
	var court := StaticBody3D.new()
	court.name = "FBlockPlaza"
	court.position = Vector3(CORNER.x, 0, CORNER.y)
	court.rotation.y = -CORNER.direction_to(NEXT).angle()
	var art := MeshInstance3D.new()
	art.name = "Court"
	art.mesh = ArrayMesh.new()
	var batches := [stone, red, paving, wood, metal, shoots.surface]
	var finishes := ["concrete", "sandstone", "pavers", "timber", "iron", "leaves"]
	for i in batches.size():
		var finish: Material = materials.get(finishes[i])
		if finish == null:
			var fallback := StandardMaterial3D.new()
			fallback.vertex_color_use_as_albedo = true
			if batches[i] == metal:
				fallback.metallic = 0.49
				fallback.roughness = 0.43
			if batches[i] == shoots.surface:
				fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
			finish = fallback
		if batches[i] != shoots.surface: batches[i].begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[i].set_material(finish)
	_apron()
	for i in CENTRES.size():
		var at := Vector3(CENTRES[i], 0, -2.82)
		_island(court, at)
		_plant(at, i)
	_return_wall(court.transform)
	for surface: SurfaceTool in batches:
		surface.index()
		surface.commit(art.mesh)
	court.add_child(art)
	street.add_child(court)

func _quad(layer: SurfaceTool, tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u := a.direction_to(b)
	var normal := u.cross(d-a).normalized()
	var v := u.cross(normal)
	layer.set_normal(frame.basis * normal)
	layer.set_tangent(Plane(frame.basis * u, -1.0))
	layer.set_color(tint.srgb_to_linear())
	for point: Vector3 in [a, c, b, a, d, c]:
		layer.set_uv(Vector2(u.dot(point), v.dot(point)) / 2.4)
		layer.add_vertex(frame * point)

func _box(layer: SurfaceTool, tint: Color, at: Vector3, size: Vector3) -> void:
	for i in 3:
		var n := Vector3.ZERO
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		n[i] = size[i] * 0.5
		u[(i + 1) % 3] = size[(i + 1) % 3] * 0.5
		v[(i + 2) % 3] = size[(i + 2) % 3] * 0.5
		for s: float in [-1.0, 1.0]:
			var p := at + s * n
			_quad(layer, tint, p-u*s-v, p+u*s-v, p+u*s+v, p-u*s+v)

func _apron() -> void:
	# The thin stone bedding meets the existing surface, not the RR7 mesh.
	var edges := [-5.92, -5.73, -5.67, -1.24, -1.18, -1.02]
	var layers := [red, stone, paving, stone, red]
	for i in layers.size():
		var z: float = (edges[i] + edges[i+1]) * 0.5
		var tint := SLATE if layers[i] == stone else CREAM
		_box(layers[i], tint, Vector3(11.1, 0.016, z), Vector3(19.96, 0.064, edges[i+1] - edges[i]))
	for x: float in [1.06, 21.14]:
		_box(stone, SLATE, Vector3(x, 0.016, -3.47), Vector3(0.12, 0.064, 4.90))

func _solid(court: StaticBody3D, at: Vector3, shape: Shape3D) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	court.add_child(collider)

# Sweep a stone profile around two semicircles and their tangents. The
# guide understands the central box and two matching cylindrical ends.
func _island(court: StaticBody3D, at: Vector3) -> void:
	var core := BoxShape3D.new()
	core.size = Vector3(2 * HALF, TOP, 2 * RADIUS)
	_solid(court, at + Vector3.UP * TOP * 0.5, core)
	var cap := CylinderShape3D.new()
	cap.radius = RADIUS
	cap.height = TOP
	var seat := BoxShape3D.new()
	seat.size = SEAT
	for s: float in [-1.0, 1.0]:
		_solid(court, at + Vector3(HALF * s, TOP * 0.5, 0), cap)
		_solid(court, at + Vector3(0, SEAT.y * 0.5, 0.885 * s), seat)
		_bench(at, s)
	var profile := [
		Vector2(0.53, 0.035), Vector2(0.53, 0.118), Vector2(0.595, 0.166),
		Vector2(0.598, 0.627), Vector2(0.585, 0.648), Vector2(0.585, 0.665),
		Vector2(RADIUS, 0.676), Vector2(RADIUS, 0.767), Vector2(0.619, TOP),
		Vector2(0.492, TOP), Vector2(0.492, 0.695)
	]
	var layers := [stone, red, red, red, stone, stone, stone, stone, stone, stone]
	var ring := PackedVector3Array()
	for side: float in [1.0, -1.0]:
		for i in 21:
			var theta := PI * (i / 20.0 - 0.5)
			ring.append(Vector3(cos(theta), 0, sin(theta)) * side)
	for i in ring.size():
		var a := at + Vector3.RIGHT * (HALF if i < 21 else -HALF)
		var b := at + Vector3.RIGHT * (HALF if (i + 1) % ring.size() < 21 else -HALF)
		var u := ring[i]
		var v := ring[(i+1) % ring.size()]
		for j in layers.size():
			var lo: Vector2 = profile[j]
			var hi: Vector2 = profile[j+1]
			_quad(layers[j], SLATE if j == 0 or j == 4 else CREAM,
				a+u*lo.x+Vector3.UP*lo.y, a+u*hi.x+Vector3.UP*hi.y,
				b+v*hi.x+Vector3.UP*hi.y, b+v*lo.x+Vector3.UP*lo.y)
	# Soil cap, one strip per chord.
	for i in 20:
		var p := at + Vector3.UP * 0.709
		var a := Vector3.RIGHT * HALF + ring[i] * 0.494
		var b := Vector3.RIGHT * HALF + ring[i+1] * 0.494
		_quad(stone, Color("493729"), p+a, p + Vector3(-a.x, 0, a.z),
			p + Vector3(-b.x, 0, b.z), p+b)

func _bench(at: Vector3, side: float) -> void:
	var base := at + Vector3.BACK * 0.885 * side
	for x: float in [-1.55, 0, 1.55]:
		_box(metal, IRON, base + Vector3(x, 0.074, 0), Vector3(0.15, 0.062, 0.38))
		_box(metal, IRON, base + Vector3(x, 0.253, 0), Vector3(0.075, 0.31, 0.21))
		_box(metal, IRON, base + Vector3(x, 0.415, 0), Vector3(0.117, 0.048, 0.44))
		for z: float in [-0.151, 0.151]:
			_box(metal, Color("81715c"), base + Vector3(x, 0.106, z), Vector3(0.023, 0.014, 0.023))
	for i in 5:
		var tint := CREAM if i % 2 == 0 else Color("ebd6bf")
		_box(wood, tint, base + Vector3(0, 0.467, (i-2) * 0.10), Vector3(SEAT.x, 0.056, 0.09))

# Each bed has a different small thicket. The folded leaves and woody stems
# use the park's low-level primitives, not its full shrubs or random stream.
func _plant(at: Vector3, index: int) -> void:
	var rng := shoots.rng
	var shade := Color("284326").srgb_to_linear()
	var fresh := Color("93ad4d").srgb_to_linear()
	var bracts := [Color("ea397e"), Color("d64039")]
	var pale := [Color("ff91ab"), Color("ffa35c")]
	for i in 11:
		for row in 3:
			var base := at + Vector3((i-5) * 0.425, 0.695, (row-1) * 0.274)
			var height := rng.randf_range(0.39, 0.67) + (0.216 if row == 1 else -0.094)
			var lean := Vector3(rng.randf_range(-0.064, 0.064), height, (row-1) * 0.055)
			for j in 4:
				var angle := (i+j) * 1.571 + rng.randf_range(-0.38, 0.38)
				var out := Vector3(cos(angle), 0, sin(angle))
				var elbow := base + lean * 0.38 + out * 0.108
				var tip := base + lean * rng.randf_range(0.72, 1.0) + out * 0.175
				shoots.stem(base, elbow, 0.012)
				shoots.stem(elbow, tip, 0.007)
				for k in 16:
					var t := k / 15.0
					var origin := elbow.lerp(tip, t)
					var direction := out.rotated(Vector3.UP, k * 2.40)
					var end := origin + direction * rng.randf_range(0.096, 0.196)
					end.y += rng.randf_range(-0.071, 0.096)
					var tint := shade.lerp(fresh, rng.randf_range(0.04, 0.64) + t * 0.26)
					shoots.leaf(origin, end, rng.randf_range(0.043, 0.078), tint)
				if (i + j + row) % 3 == 0: continue
				for k in 3:
					var bloom := tip + out.rotated(Vector3.UP, k * 2.094) * 0.062
					shoots.stem(tip, bloom + Vector3.UP * 0.046, 0.004)
					for petal in 3:
						var side := out.rotated(Vector3.UP, (k+petal) * 2.094)
						var end := bloom + side * 0.070 + Vector3.UP * rng.randf_range(0.032, 0.087)
						var color: Color = bracts[index].lerp(pale[index], rng.randf())
						shoots.leaf(bloom, end, 0.038, color.srgb_to_linear())

# Shallow blind fretwork above head level on the existing solid side wall.
# Define a separate basis from its two actual projected vertices, not the
# slightly divergent direction of the pavement. No window or entry is cut.
func _return_wall(court: Transform3D) -> void:
	var first := Vector3(WALL[0].x, 0, WALL[0].y)
	var axis := first.direction_to(Vector3(WALL[1].x, 0, WALL[1].y))
	frame = court.affine_inverse() * Transform3D(Basis(axis, Vector3.UP, axis.cross(Vector3.UP)), first)
	var width: float = WALL[0].distance_to(WALL[1])
	var mid := width * 0.5
	_box(stone, CREAM, Vector3(mid, 4.41, -0.065), Vector3(width, 0.216, 0.16))
	_box(stone, CREAM, Vector3(mid, 4.536, -0.145), Vector3(width, 0.105, 0.318))
	_box(red, CREAM, Vector3(mid, 4.633, -0.06), Vector3(width, 0.097, 0.14))
	_box(stone, CREAM, Vector3(mid, 4.741, -0.106), Vector3(width, 0.12, 0.245))
	for i in 7:
		var x := (i + 0.5) * width / 7.0
		var center := Vector3(x, 3.25, 0)
		_box(metal, Color("264541"), center + Vector3.FORWARD * 0.018, Vector3(2.82, 1.17, 0.056))
		for s: float in [-1.0, 1.0]:
			_box(stone, CREAM, center + Vector3(0, s * 0.617, -0.103), Vector3(3.12, 0.116, 0.233))
			_box(stone, CREAM, center + Vector3(s * 1.462, 0, -0.056), Vector3(0.134, 1.128, 0.134))
		for k in 6:
			_box(stone, CREAM, center + Vector3((k-2.5) * 0.56, 0, -0.072), Vector3(0.038, 1.13, 0.070))
		_box(stone, CREAM, center + Vector3(0, 0, -0.074), Vector3(2.80, 0.05, 0.074))
		# Nested diamonds inside every square.
		for j in 5:
			for s: float in [-1.0, 1.0]:
				var p := center + Vector3((j-2) * 0.56, s * 0.28, -0.091)
				for k in 4:
					var u := Vector3.UP.rotated(Vector3.BACK, k * PI * 0.5)
					var v := Vector3.UP.rotated(Vector3.BACK, (k+1) * PI * 0.5)
					_quad(stone, CREAM, p + u * 0.30, p + u * 0.21, p + v * 0.21, p + v * 0.30)
					_quad(red, CREAM, p + u * 0.14, p + u * 0.065, p + v * 0.065, p + v * 0.14)
