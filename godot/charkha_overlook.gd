extends "res://palika_stone.gd"
## A view from a public sidewalk, not an entrance to the museum. The existing
## GLB contains the paving beyond the west wall. Open only the sidewalk.
## X east, Z south (metres). © OpenStreetMap contributors, ODbL 1.0.
## See docs/charkha-overlook.md for node and fence versions and fit limits.
const Regal := preload("res://regal_walk.gd")
const MiddleCircle := preload("res://middle_circle_loop.gd")
const CUT := 87.49456787109375
const SOURCE := Vector2(106.49, -49.93) # way/1233744938, nodes 17 → 18
const STEP_TURN := Vector2(59.87, -27.44)
const SEAM := Vector2(CUT, -40.76639493)
const REJOIN := Vector2(90.0, -41.975)
const VIEW := Vector2(66.0, -30.39718)
const ART := Vector2(41.20, -2.08) # node/12901223724 v1
const SHA := "222ed2a2231fb2e33343313f55d2d602a4051afd2891eb04f30345db665e3fc1"
const PATH := [
	Vector2(211.89, -64.39), Vector2(209.48, -62.12), Vector2(201.80, -54.61),
	Vector2(185.90, -72.03), Vector2(179.89, -78.67), Vector2(175.62, -80.88),
	Vector2(171.51, -80.88), Vector2(168.35, -80.41), Vector2(163.97, -79.18),
	Vector2(153.86, -74.14), Vector2(148.66, -71.55), Vector2(136.46, -65.48), SOURCE, VIEW
]

static func fits(data: Dictionary) -> bool:
	if data.get("bounds") != [CUT, -359.4993591308594, 497.49456787109375, 157.72000122070312]:
		return false
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(var_to_bytes(data))
	return h.finish().hex_encode() == preload("res://pocket_walks.gd").RINGS[1]

# Clip the two sides to the old west cut. At the far end the assumed
# three-lane width comes close to the path centre. Taper the game boundary
# on that side, not the route. The old cap corners form the next joint.
static func outline() -> PackedVector2Array:
	var along := SOURCE.direction_to(STEP_TURN)
	var inward := Vector2(along.y, -along.x)
	var tip := SEAM + along * 24.4
	var mouth := Vector2(0, 0.92 / -along.x)
	return PackedVector2Array([SEAM - mouth, tip - inward * 0.445, tip + inward * 0.92, SEAM + mouth])

func install(street: Node3D, data: Dictionary) -> bool:
	if not fits(data) or FileAccess.get_sha256("res://assets/connaught-place.json") != SHA: return false
	var root := StaticBody3D.new()
	root.name = "CharkhaOverlook"
	var rim := outline()
	# The same sidewalk crosses the west cut twice. Keep all three
	# remaining spans. The second slot is enclosed on BOTH sides of
	# the cut and has no connection to the southern terrace.
	var slot := Regal.slot(CUT)
	var first := Vector2(CUT, data.bounds[1])
	if OS.get_cmdline_user_args().has("--middle-circle"):
		var loop := MiddleCircle.new()
		if loop.prepare(data, street.mapped_surfaces):
			# Only the two fitted sidewalk gaps; retain the wall
			# between them and all of the original south-side limits.
			_span(root, first, Vector2(CUT, loop.north.x))
			_span(root, Vector2(CUT, loop.north.y), Vector2(CUT, loop.south.x))
			first = Vector2(CUT, loop.south.y)
			street.add_child(loop)
		else:
			loop.free()
	_span(root, first, rim[0])
	_span(root, rim[-1], Vector2(CUT, slot.x))
	_span(root, Vector2(CUT, slot.y), Vector2(CUT, data.bounds[3]))
	for i: int in [0, 2]:
		_span(root, rim[i], rim[i + 1], 0.07)
	var along := SOURCE.direction_to(STEP_TURN)
	# A level subfloor under the original pavers. The two end walls and the
	# rest of the old rectangular ground plane are not moved or resized.
	_box_shape(root, SEAM + along * 12.2, along, Vector3(25.4, 0.4, 2.1), -0.2)
	_exterior(root, street.mapped_surfaces)
	Regal.new().install(root, rim, street.mapped_surfaces, OS.get_cmdline_user_args().has("--mohan-overlook"))
	street.add_child(root)
	return true

func _span(root: StaticBody3D, a: Vector2, b: Vector2, join := 0.0) -> void:
	_box_shape(root, (a + b)*0.5, a.direction_to(b), Vector3(a.distance_to(b)+2.0*join, 2, 0.14), 1)

func _box_shape(root: StaticBody3D, p: Vector2, along: Vector2, size: Vector3, height: float) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var panel := CollisionShape3D.new()
	panel.shape = box
	panel.position = Vector3(p.x, height, p.y)
	panel.rotation.y = -along.angle()
	root.add_child(panel)

# The public-facing portion of way/1393736860 v1. Do not interpret the
# underground parking outline or the site multipolygon as an above-ground
# building. Only the near field of the terrace is suggested.
const FENCE := [
	Vector2(28.38, 2.30), Vector2(28.13, -4.15), Vector2(31.17, -9.00),
	Vector2(58.37, -22.73), Vector2(68.61, -10.67), Vector2(73.74, -14.74)
]
const DECK := 3.15
const LENGTH := 7.9248
const HEIGHT := 3.9624
const PALE := Color("eff2ed")
const BRUSHED := Color("adb9bf")
const SMOKE := Color("657079")
const OXIDE := Color("35434a")
const EDGE := Color("495862")
const IRON := Color("435250")

func _exterior(parent: StaticBody3D, materials: Dictionary) -> void:
	var hardware := StandardMaterial3D.new()
	hardware.vertex_color_use_as_albedo = true
	hardware.metallic = 0.56
	hardware.roughness = 0.42
	var limestone := StandardMaterial3D.new()
	limestone.vertex_color_use_as_albedo = true
	limestone.roughness = 0.90
	var stone := SurfaceTool.new()
	var turf := SurfaceTool.new()
	var iron := SurfaceTool.new()
	for layer: SurfaceTool in [stone, turf, iron]:
		layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone.set_material(materials.get("sandstone", limestone))
	turf.set_material(materials.get("grass", limestone))
	iron.set_material(hardware)
	_bank(turf)
	for i in FENCE.size() - 1:
		_railing(stone, iron, FENCE[i], FENCE[i + 1])
	var site := ArrayMesh.new()
	for layer: SurfaceTool in [stone, turf, iron]:
		layer.index()
		layer.commit(site)
	var plot := MeshInstance3D.new()
	plot.name = "TerraceEdge"
	plot.mesh = site
	parent.add_child(plot)
	# Align to the long west edge of the mapped enclosure. The artwork's
	# centre is fixed at the pin, independent of player position and view.
	var turn := _axes(Vector2(28.38, 2.30).direction_to(Vector2(113.08, 97.52)))
	var platform := SurfaceTool.new()
	platform.begin(Mesh.PRIMITIVE_TRIANGLES)
	platform.set_material(materials.get("sandstone", limestone))
	_box(platform, Color("9d6250"), Vector3(0, -0.42, 0), Vector3(8.84, 0.74, 5.84))
	_box(platform, Color("eee0cc"), Vector3(0, -0.05, 0), Vector3(9, 0.10, 6))
	for side: float in [-1.0, 1.0]:
		_box(platform, Color("674132"), Vector3(0, -0.155, 2.924*side), Vector3(8.85, 0.052, 0.018))
	var steel := SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	steel.set_material(hardware)
	_spinning_wheel(steel)
	var monument := MeshInstance3D.new()
	monument.name = "Charkha"
	monument.mesh = ArrayMesh.new()
	for layer: SurfaceTool in [platform, steel]:
		layer.index()
		layer.commit(monument.mesh)
	monument.transform = Transform3D(turn, Vector3(ART.x, DECK, ART.y))
	parent.add_child(monument)

func _axes(d: Vector2) -> Basis:
	var x := Vector3(d.x, 0, d.y)
	return Basis(x, Vector3.UP, x.cross(Vector3.UP))

func _at(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x, height, p.y)

func _bank(turf: SurfaceTool) -> void:
	# A fitted grass shoulder, not extra walkable terrain. Stop on the
	# sculpture side of the separately mapped internal walk.
	var lip := FENCE.slice(0, 5) + [Vector2(51, -2.90), Vector2(47, 7), Vector2(39, 14.24)]
	for i in lip.size():
		var p: Vector2 = lip[i-1]
		var q: Vector2 = lip[i]
		var a := _at(p.lerp(ART, 0.38), 2.50)
		var b := _at(q.lerp(ART, 0.38), 2.50)
		_quad(turf, Color("cbcdac"), _at(q, 0.32), _at(p, 0.32), a, b)
		_quad(turf, Color("e8e2c1"), b, a, _at(p.lerp(ART, 0.96), 2.50), _at(q.lerp(ART, 0.96), 2.50))

func _railing(stone: SurfaceTool, iron: SurfaceTool, p: Vector2, q: Vector2) -> void:
	var axis := _axes(p.direction_to(q))
	var length := p.distance_to(q)
	var base := _at((p + q) * 0.5, 0)
	var count := ceili(length / 2.66)
	var span := length / count
	_box(stone, Color("8d5849"), base + Vector3.UP * 0.16, Vector3(length, 0.39, 0.28), axis)
	_box(stone, Color("d6ad8e"), base + Vector3.UP * 0.39, Vector3(length, 0.08, 0.34), axis)
	for y: float in [0.51, 1.09, 1.23]:
		_box(iron, IRON, base + Vector3.UP*y, Vector3(length, 0.046, 0.048), axis)
	for i in count + 1:
		var post := _at(p.lerp(q, float(i) / count), 0)
		if i < count or q == FENCE[-1]:
			_box(stone, Color("b47a61"), post + Vector3.UP * 0.22, Vector3(0.34, 0.48, 0.33), axis)
			_box(iron, IRON, post + Vector3.UP * 0.89, Vector3(0.089, 0.91, 0.089), axis)
			_box(iron, BRUSHED, post + Vector3.UP * 1.33, Vector3(0.134, 0.05, 0.134), axis)
		if i == count: break
		for picket in range(1, 12):
			var at := post + axis.x * (span * picket / 12.0)
			_box(iron, IRON, at + Vector3.UP * 0.827, Vector3(0.027, 0.77, 0.027), axis)

func _bar(batch: SurfaceTool, tint: Color, a: Vector3, b: Vector3, width: float, depth: float) -> void:
	var axis := a.direction_to(b)
	var x := Vector3(-axis.y, axis.x, 0).normalized()
	_box(batch, tint, (a+b)*0.5, Vector3(a.distance_to(b), width, depth), Basis(axis, x, axis.cross(x)))

func _spinning_wheel(steel: SurfaceTool) -> void:
	# A fixed sculpture. Twin radial fans, crossed rim ties, axle bearings,
	# winding rail, spindle, drive band and hand crank are fitted artwork.
	var c := Vector3(-1.82, 2.16, 0)
	var radius := HEIGHT - c.y - 0.055
	var end := Vector3(3.26, 1.18, 0)
	for s: float in [-1.0, 1.0]:
		var z := s * 0.79
		_box(steel, OXIDE, Vector3(0, 0.17, z), Vector3(LENGTH, 0.19, 0.21))
		_box(steel, PALE, Vector3(0, 0.26, z), Vector3(LENGTH, 0.055, 0.22))
		_box(steel, BRUSHED, Vector3(s*3.68, 0.12, 0), Vector3(0.26, 0.24, 2.23))
		for side: float in [-1.0, 1.0]:
			_bar(steel, EDGE, Vector3(c.x + side * 0.84, 0.27, z), c + Vector3(0, 0, z), 0.15, 0.17)
			_bar(steel, EDGE, Vector3(end.x + side * 0.40, 0.27, z), end + Vector3(0, 0, z), 0.12, 0.12)
		_box(steel, OXIDE, c + Vector3(0, 0, z), Vector3(0.53, 0.48, 0.22))
		_box(steel, PALE, c + Vector3(0, 0, z * 1.16), Vector3(0.23, 0.23, 0.10))
		_box(steel, BRUSHED, end + Vector3(0, 0, z), Vector3(0.25, 0.28, 0.15))
		for k in 16:
			var angle := k * TAU / 16.0
			var ray := Vector3(cos(angle), sin(angle), 0)
			var next := Vector3(cos(angle+TAU/16.0), sin(angle+TAU/16.0), 0)
			var origin := c + Vector3(0, 0, s * 0.48)
			var p := origin + ray * radius
			_bar(steel, OXIDE if s < 0 else EDGE, origin, p, 0.138, 0.13)
			_bar(steel, OXIDE, p, origin + next * radius, 0.106, 0.10)
			_bar(steel, SMOKE, p, origin + next * radius - Vector3(0, 0, s * 0.96), 0.034, 0.034)
			if s < 0:
				_box(steel, BRUSHED, c + ray * radius, Vector3(0.11, 0.11, 1.12))
	_box(steel, PALE, c, Vector3(0.18, 0.18, 2.32))
	_box(steel, PALE, end, Vector3(0.12, 0.12, 2.78))
	_box(steel, BRUSHED, end, Vector3(0.26, 0.26, 0.92))
	for y: float in [-1.0, 1.0]:
		var angle := atan2(end.y-c.y, end.x-c.x) + y * acos((radius - 0.13) / c.distance_to(end))
		var n := Vector3(cos(angle), sin(angle), 0)
		_bar(steel, OXIDE, c + n * radius, end + n * 0.13, 0.073, 0.062)
	var bend := c + Vector3(-0.43, 0.43, -1.13)
	_bar(steel, PALE, c + Vector3(0, 0, -1.13), bend, 0.102, 0.102)
	_box(steel, SMOKE, bend + Vector3(0, 0, -0.25), Vector3(0.12, 0.12, 0.64))
