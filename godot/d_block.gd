extends RefCounted
## Gate 3 exterior, D Block. The public map pins the pavement, not its
## decoration. No station interior, scene transition or new mission trigger.
## © OpenStreetMap contributors (ODbL 1.0). Sources: docs/d-block.md.

const ORIGIN := Vector2(395.33, -249.23) # node/928597607
const LANE := Vector2(403.30, -254.39) # way/720735032 × service aisle
const LINKS := {
	"way/164675823": [21.133, 2.05], "way/720735032": [23.011, 2.05],
	"way/720735033": [46.454, 4.90], "way/1236278172": [195.859, 2.05]
}
const MID := -0.95
const START := 1.64
const END := 7.02
const LIGHT := Color("eee7df")
const SLATE := Color("4f5150")
const STEEL := Color("b0b7b8")
const RIM := Color("393e3c")
const BLUE := Color("197e8d")

var stone := SurfaceTool.new()
var red := SurfaceTool.new()
var tiles := SurfaceTool.new()
var metal := SurfaceTool.new()
var body: StaticBody3D

static func _near(pair: Variant, p: Vector2) -> bool:
	return pair is Array and pair.size() == 2 and pair[0] is float and pair[1] is float \
		and p.distance_to(Vector2(pair[0], pair[1])) < 0.01

# Only fit the exterior on the reviewed export. The crossing remains an
# unmarked surface in the game. A changed alignment needs a new walk.
static func fits(data: Dictionary) -> bool:
	if data.get("origin") != [77.2167, 28.6314] or data.get("axis") != "X east, Y up, Z south":
		return false
	for key in ["features", "crossings", "landmarks", "obstacles"]:
		if not data.get(key) is Array:
			return false
	var links := {}
	var arcade := false
	for f in data.features:
		if not f is Dictionary:
			return false
		var id: Variant = f.get("id")
		if LINKS.has(id):
			if f.get("status") != "mapped" or not f.get("source") is String \
					or not f.source.contains("2026-12-12T23:06:34Z"):
				return false
			if not f.get("length_m") is float or not f.get("width_m") is float \
					or absf(f.length_m - LINKS[id][0]) > 0.002 or not is_equal_approx(f.width_m, LINKS[id][1]):
				return false
			links[id] = true
		elif id == "relation/15671354":
			var rim: Variant = f.get("roof_outline")
			arcade = f.get("facade") == "estimated_colonnade" and rim is Array and rim.size() > 7 \
				and _near(rim[6], Vector2(414.08, -262.52)) and _near(rim[7], Vector2(419.65, -255.16))
	if not arcade or links.size() != LINKS.size():
		return false
	var gate := false
	var crossing := false
	for f in data.landmarks:
		if f is Dictionary and f.get("id") == "node/928597607":
			gate = f.get("category") == "subway_entrance" and _near(f.get("at"), ORIGIN)
	for f in data.crossings:
		if f is Dictionary and f.get("source_id") == "way/164675823":
			crossing = f.get("road_id") == "way/23133486" and f.get("painted") == false \
				and _near(f.get("at"), Vector2(383.40, -241.33))
	# The paving bends beside an existing game bollard, not through it.
	for box in data.obstacles:
		if box is Array and box.size() == 4 and _near(box.slice(0, 2), Vector2(411.07, -259.81)) \
				and _near(box.slice(2), Vector2(411.31, -259.57)):
			return gate and crossing
	return false

func install(street: Node3D, data: Dictionary, materials: Dictionary) -> void:
	if not fits(data):
		return
	var axis := ORIGIN.direction_to(LANE)
	body = StaticBody3D.new()
	body.name = "Gate3Exterior"
	body.position = Vector3(ORIGIN.x, 0, ORIGIN.y)
	body.rotation.y = -axis.angle()
	var layers := [stone, red, tiles, metal]
	var keys := ["concrete", "sandstone", "pavers", "hardware"]
	for i in layers.size():
		var material: Material = materials.get(keys[i])
		if material == null:
			var finish := StandardMaterial3D.new()
			finish.vertex_color_use_as_albedo = true
			if layers[i] == metal:
				finish.roughness = 0.38
				finish.metallic = 0.43
			material = finish
		layers[i].begin(Mesh.PRIMITIVE_TRIANGLES)
		layers[i].set_material(material)
	_pavement()
	_landing()
	_cheek(-1.0)
	_cheek(1.0)
	_lantern()
	var mesh := ArrayMesh.new()
	for layer: SurfaceTool in layers:
		layer.index()
		layer.commit(mesh)
	var model := MeshInstance3D.new()
	model.name = "Porch"
	model.mesh = mesh
	body.add_child(model)
	street.add_child(body)

# A local frame keeps continuous world-scale grain on the cheek panels.
func _quad(layer: SurfaceTool, tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u := a.direction_to(b)
	var n := u.cross(d - a).normalized()
	var v := u.cross(n)
	layer.set_normal(n)
	layer.set_tangent(Plane(u, -1.0))
	layer.set_color(tint.srgb_to_linear())
	for p: Vector3 in [a, c, b, a, d, c]:
		layer.set_uv(Vector2(p.dot(u), p.dot(v)) / 2.4)
		layer.add_vertex(p)

func _panel(layer: SurfaceTool, tint: Color, at: Vector3, u: Vector3, v: Vector3) -> void:
	_quad(layer, tint, at-(u+v)*0.5, at+(u-v)*0.5, at+(u+v)*0.5, at+(v-u)*0.5)

func _box(layer: SurfaceTool, tint: Color, at: Vector3, size: Vector3, tilt := 0.0) -> void:
	var basis := Basis(Vector3.RIGHT, tilt)
	var x := basis.x * size.x
	var y := basis.y * size.y
	var z := basis.z * size.z
	for s: float in [-1.0, 1.0]:
		_panel(layer, tint, at + z * (s * 0.5), x * s, y)
		_panel(layer, tint, at + x * (s * 0.5), -z * s, y)
		_panel(layer, tint, at + y * (s * 0.5), x, -z * s)

func _solid(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var contact := CollisionShape3D.new()
	contact.shape = shape
	contact.position = at
	body.add_child(contact)

# Two separate runs: interrupt all added paving before the service aisle.
# The thin rose borders turn through the existing gap between two posts.
func _strip(from: Vector2, to: Vector2, left: float, right: float, layer: SurfaceTool, tint: Color) -> void:
	_quad(layer, tint, Vector3(from.x, 0.037, from.y + right), Vector3(to.x, 0.037, to.y + right),
		Vector3(to.x, 0.037, to.y + left), Vector3(from.x, 0.037, from.y + left))

func _pavement() -> void:
	var runs := [
		[Vector2(-4.6, 0), Vector2(1.7, 0), Vector2(6.0, 0)],
		[Vector2(13.2, -0.2), Vector2(15.6, -0.44), Vector2(18.76, -1.2),
		 Vector2(19.7, -1.08), Vector2(21.37, -0.65), Vector2(22.52, -0.36)]
	]
	for run: Array in runs:
		for i in run.size() - 1:
			var a: Vector2 = run[i]
			var b: Vector2 = run[i + 1]
			_strip(a, b, -0.78, 0.78, tiles, LIGHT)
			_strip(a, b, -0.82, -0.78, stone, SLATE)
			_strip(a, b, 0.78, 0.82, stone, SLATE)
			_strip(a, b, -0.93, -0.82, red, LIGHT)
			_strip(a, b, 0.82, 0.93, red, LIGHT)
	_strip(Vector2(-4.6, 0), Vector2(1.7, 0), -3.87, -0.93, tiles, Color("d1c7bd"))
	_strip(Vector2(-4.6, 0), Vector2(1.7, 0), 0.93, START, tiles, Color("d1c7bd"))

# The entire short stair ends in a solid plinth. There is no hole in the
# gameplay floor, no below-grade geometry and no navigable station level.
func _landing() -> void:
	for i in 4:
		var z := START + i * 0.34
		var y := 0.04 + (i + 1) * 0.159
		var depth := 0.34 if i < 3 else END - z
		var center := Vector3(MID, y * 0.5, z + depth * 0.5)
		var size := Vector3(3.9, y, depth)
		_box(stone, Color("ccc7bd").darkened(i * 0.022), center, size)
		_solid(center, size)
		_box(stone, SLATE, Vector3(MID, y - 0.031, z - 0.005), Vector3(3.89, 0.042, 0.014))
		for k in 2:
			_panel(metal, RIM, Vector3(MID, y + 0.002, z + 0.036 + 0.035 * k),
				Vector3.RIGHT * 3.81, Vector3.FORWARD * 0.014)
		for k in range(-1, 2):
			_panel(stone, Color("766e63"), Vector3(MID + k * 0.975, y + 0.002, z + depth * 0.5),
				Vector3.RIGHT * 0.007, Vector3.FORWARD * depth)
	# A slightly darker spine and rear coping carry the eye round both sides.
	_box(stone, SLATE, Vector3(MID, 0.91, END - 0.12), Vector3(3.89, 0.49, 0.24))
	_box(stone, LIGHT, Vector3(MID, 1.32, END - 0.12), Vector3(3.89, 0.33, 0.24))
	_box(stone, RIM, Vector3(MID, 1.527, END - 0.12), Vector3(3.90, 0.084, 0.29))
	_solid(Vector3(MID, 1.10, END - 0.12), Vector3(3.89, 0.89, 0.24))

func _tube(a: Vector3, b: Vector3, radius: float, tint := STEEL) -> void:
	var axis := a.direction_to(b)
	var u := Vector3.RIGHT if absf(axis.x) < 0.5 else Vector3.UP
	var v := axis.cross(u)
	var previous := radius * u
	for i in range(1, 13):
		var angle := TAU * i / 12.0
		var current := radius * (u * cos(angle) + v * sin(angle))
		_quad(metal, tint, a + previous, a + current, b + current, b + previous)
		previous = current

func _cheek(s: float) -> void:
	var x := MID + s * 2.095
	var length := END - START
	var half := (START + END) * 0.5
	_box(stone, RIM, Vector3(x, 0.155, half), Vector3(0.30, 0.31, length))
	_solid(Vector3(x, 0.52, half), Vector3(0.30, 1.04, length))
	# Cut each pale facing slab to the slope below a continuous dark cap.
	var profile := [Vector2(START, 1.015), Vector2(3.16, 1.49), Vector2(END, 1.49)]
	for i in 2:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		var count := 2 if i == 0 else 5
		for j in count:
			var a := p.lerp(q, float(j) / count)
			var b := p.lerp(q, float(j + 1) / count)
			var tint := LIGHT.darkened(((j + i * 2) % 3) * 0.023)
			for side: float in [-1.0, 1.0]:
				var edge := x + 0.149 * side
				var lo := a if side < 0 else b
				var hi := b if side < 0 else a
				_quad(stone, tint, Vector3(edge, 0.31, lo.x), Vector3(edge, 0.31, hi.x),
					Vector3(edge, hi.y, hi.x), Vector3(edge, lo.y, lo.x))
			if j > 0:
				_box(stone, Color("948778"), Vector3(x, (0.31 + a.y) * 0.5, a.x),
					Vector3(0.301, a.y - 0.31, 0.008))
		var mid := p.lerp(q, 0.5)
		var tilt := -p.angle_to_point(q)
		_box(stone, SLATE, Vector3(x, mid.y + 0.03, mid.x), Vector3(0.342, 0.076, p.distance_to(q) + 0.012), tilt)
		_box(stone, RIM, Vector3(x, mid.y + 0.073, mid.x), Vector3(0.326, 0.024, p.distance_to(q) + 0.024), tilt)
	_panel(stone, LIGHT, Vector3(x, 0.66, START), Vector3.LEFT * 0.30, Vector3.UP * 0.70)
	_panel(stone, LIGHT, Vector3(x, 0.9, END), Vector3.RIGHT * 0.30, Vector3.UP * 1.18)
	var inside := x - 0.149*s
	var r := inside - 0.115*s
	var a := Vector3(r, 0.787, 1.78)
	var b := Vector3(r, 1.328, 3.18)
	var c := Vector3(r, 1.328, 5.56)
	_tube(a, b, 0.031)
	_tube(b, c, 0.031)
	for pivot: Vector3 in [a, b, c]:
		var at := Vector3(inside, pivot.y, pivot.z)
		_tube(at, pivot, 0.023)
		_tube(at, at - Vector3.RIGHT * s * 0.024, 0.069, SLATE)

# Original enamel faces, not a Metro trademark, advertisement or a copy of
# signage artwork. The number faces out on all sides rather than billboarding.
func _lantern() -> void:
	var root := Vector3(MID - 2.095, 0, 2.84)
	_tube(root + Vector3.UP * 1.39, root + Vector3.UP * 3.96, 0.053)
	_tube(root + Vector3.UP * 1.50, root + Vector3.UP * 1.61, 0.123, RIM)
	var plate := root + Vector3.UP * 2.675
	_box(metal, RIM, plate, Vector3(1.32, 0.496, 0.158))
	_box(metal, BLUE, plate, Vector3(1.27, 0.445, 0.164))
	var lamp := root + Vector3.UP * 3.795
	_box(metal, BLUE, lamp, Vector3(0.834, 0.852, 0.834))
	for s: float in [-1.0, 1.0]:
		_box(metal, STEEL, plate + Vector3.UP * (0.251 * s), Vector3(1.37, 0.042, 0.183))
		_box(metal, RIM, lamp + Vector3.UP * (0.441 * s), Vector3(0.914, 0.049, 0.914))
		_box(metal, STEEL, lamp + Vector3.UP * (0.476 * s), Vector3(0.942, 0.028, 0.942))
		for t: float in [-1.0, 1.0]:
			_box(metal, STEEL, lamp + Vector3(s * 0.403, 0, t * 0.403), Vector3(0.036, 0.84, 0.036))
	for i in 4:
		var angle := i * PI * 0.5
		var out := Vector3.BACK.rotated(Vector3.UP, angle)
		_type("GATE", lamp + out * 0.424 + Vector3.UP * 0.261, angle, 0.19)
		_type("3", lamp + out * 0.424 - Vector3.UP * 0.095, angle, 0.625)
		if i % 2 == 0:
			_type("RAJIV CHOWK", plate + out * 0.088, angle, 0.151)

func _type(words: String, at: Vector3, angle: float, scale_m: float) -> void:
	var face := Label3D.new()
	face.text = words
	face.position = at
	face.rotation.y = angle
	face.double_sided = false
	face.shaded = true
	face.pixel_size = scale_m / 128.0
	face.font_size = 128
	face.outline_size = 0
	face.modulate = Color("fff9e4")
	face.visibility_range_end = 68
	body.add_child(face)
