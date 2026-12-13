extends RefCounted
## A fitted exterior only. See docs/a-block.md for the mapped rim, visual
## references and limits of the reconstruction. No interior, light or body.

# Consecutive vertices of the *upper* outline, not the inset shop footprints.
# Map coordinates © OpenStreetMap contributors (ODbL), data/connaught-place/.
const FIRST := 37
const RIM := [
	Vector2(123.63, -178.85), Vector2(122.64, -171.85), Vector2(121.99, -165.21),
	Vector2(121.65, -158.55), Vector2(121.65, -151.88), Vector2(121.97, -145.22)
]
const ARCH_BAY := 2
const SPRING := 6.52
const RADIUS := 1.84
const STEPS := 50
const LIME := Color("fffdf5")
const REVEAL := Color("d7cbb5")
const SASH := Color("ddd5c3")
const SHADE := Color("33423e")
const HINGE := Color("4b463d")
const ANGLES := [
	Vector2(72, 64), Vector2(26, 18), Vector2(62, 68), Vector2(32, 73),
	Vector2(73, 71), Vector2(44, 38), Vector2(63, 31), Vector2(69, 68)
]
var plaster := SurfaceTool.new()
var joinery := SurfaceTool.new()
var glass := SurfaceTool.new()
var frame := Transform3D.IDENTITY

# Fail closed on a small/old export or a remapped building. Use the actual
# sidecar vertices when making each local X (along) / Y (up) / Z (out) frame.
static func _rim(data: Dictionary) -> PackedVector3Array:
	var rim := PackedVector3Array()
	if not data.get("features") is Array:
		return rim
	for b in data.features:
		if not b is Dictionary or b.get("id") != "relation/8478230":
			continue
		if b.get("public_label") != "A Block" or b.get("facade") != "fitted_colonnade":
			return rim
		var fit: Variant = b.get("fitting")
		if not fit is Dictionary or fit.get("upper_mass_set_back") != false:
			return rim
		var sizes := {"cornice_m": 10.30, "setback_m": 3.65, "soffit_m": 4.42}
		for key in sizes:
			var value: Variant = fit.get(key)
			if not (value is int or value is float) or not is_equal_approx(value, sizes[key]):
				return rim
		var roof: Variant = b.get("roof_outline")
		if not roof is Array or roof.size() < FIRST + RIM.size():
			return rim
		for i in RIM.size():
			var pair: Variant = roof[FIRST + i]
			if not pair is Array or pair.size() != 2:
				return PackedVector3Array()
			for n in pair:
				if not (n is int or n is float) or not is_finite(n):
					return PackedVector3Array()
			if RIM[i].distance_to(Vector2(pair[0], pair[1])) > 0.01:
				return PackedVector3Array()
			rim.append(Vector3(pair[0], 0, pair[1]))
		break
	return rim

func install(street: Node3D, data: Dictionary, materials: Dictionary) -> void:
	var rim := _rim(data)
	if rim.is_empty():
		return
	# Pigment instead of bare grain, retaining the authored normal and ORM.
	var paint := _material(materials.get("timber"))
	paint.albedo_texture = null
	var pane := _material(null)
	pane.metallic = 0.18
	pane.roughness = 0.19
	plaster.begin(Mesh.PRIMITIVE_TRIANGLES)
	joinery.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for i in rim.size() - 1:
		var a := rim[i]
		var b := rim[i + 1]
		var along := b.direction_to(a)
		frame = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), (a + b) * 0.5)
		if i == ARCH_BAY:
			_arch()
		else:
			for side: float in [-1.0, 1.0]:
				_shutters(a.distance_to(b) * side * 0.25, ANGLES[n], n)
				n += 1
	var mesh := ArrayMesh.new()
	plaster.set_material(materials.plaster if materials.has("plaster") else _material(null))
	joinery.set_material(paint)
	glass.set_material(pane)
	for batch: SurfaceTool in [plaster, joinery, glass]:
		batch.index()
		batch.commit(mesh)
	var frontage := MeshInstance3D.new()
	frontage.name = "ABlockFrontage"
	frontage.mesh = mesh
	street.add_child(frontage)

static func _material(source: Material) -> BaseMaterial3D:
	if source is BaseMaterial3D:
		return source.duplicate() as BaseMaterial3D
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	return material

# Corners wind anticlockwise in the local elevation. Submit clockwise
# triangles to Godot with an outward normal and a continuous metre UV basis.
func _quad(batch: SurfaceTool, tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u := a.direction_to(b)
	var normal := u.cross(d - a).normalized()
	var v := u.cross(normal)
	batch.set_normal(frame.basis * normal)
	batch.set_tangent(Plane(frame.basis * u, -1.0))
	batch.set_color(tint.srgb_to_linear())
	for p: Vector3 in [a, c, b, a, d, c]:
		batch.set_uv(Vector2(u.dot(p), v.dot(p)) / 2.4)
		batch.add_vertex(frame * p)

func _panel(batch: SurfaceTool, tint: Color, at: Vector3, across: Vector3, up: Vector3) -> void:
	var u := across * 0.5
	var v := up * 0.5
	_quad(batch, tint, at - u - v, at + u - v, at + u + v, at - u + v)

func _box(batch: SurfaceTool, tint: Color, at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	var x := basis.x * size.x
	var y := basis.y * size.y
	var z := basis.z * size.z
	for s: float in [-1.0, 1.0]:
		_panel(batch, tint, at + z * (s * 0.5), x * s, y)
		_panel(batch, tint, at + x * (s * 0.5), -z * s, y)
		_panel(batch, tint, at + y * (s * 0.5), x, -z * s)

func _arc(radius: float, depth: float, angle: float) -> Vector3:
	return Vector3(radius * cos(angle), SPRING + radius * sin(angle), depth)

# Revolve one edge of a moulding profile about the spring point.
func _band(batch: SurfaceTool, tint: Color, r0: float, z0: float, r1: float, z1: float) -> void:
	for i in STEPS:
		var a := PI * i / STEPS
		var b := PI * (i + 1) / STEPS
		_quad(batch, tint, _arc(r0, z0, a), _arc(r1, z1, a), _arc(r1, z1, b), _arc(r0, z0, b))

func _fanlight() -> void:
	# Discrete, slightly mismatched opaque lights. Every fifth arc segment
	# falls under a glazing bar; shared edges never change the silhouette.
	var smoke := Color("294045")
	var sky := Color("516268")
	for i in STEPS:
		var a := PI * i / STEPS
		var b := PI * (i + 1) / STEPS
		var pane := floori(float(i) * 10.0 / STEPS)
		var upper := smoke.lerp(sky, float((pane * 7 + 3) % 11) / 11.0)
		var inner := smoke.lerp(sky, float(floori(pane * 0.5) * 3 % 5) / 8.0)
		_quad(glass, upper, _arc(0.78, 0.285, a), _arc(RADIUS, 0.285, a),
			_arc(RADIUS, 0.285, b), _arc(0.78, 0.285, b))
		_quad(glass, inner, _arc(0.07, 0.285, a), _arc(0.78, 0.285, a),
			_arc(0.78, 0.285, b), _arc(0.07, 0.285, b))
	for i in range(-3, 3):
		var tint := smoke.lerp(sky, float((i + 3) * 5 % 7) / 13.0)
		_panel(glass, tint, Vector3((i + 0.5) * RADIUS / 3.0, 6.12, 0.285),
			Vector3.RIGHT * (RADIUS / 3.0), Vector3.UP * 0.82)

func _arch() -> void:
	# Project past the two pre-existing stock bays including the 220 mm sill.
	_box(plaster, Color("f6f2e9"), Vector3(0, 6.98, 0.125), Vector3(6.41, 3.80, 0.29))
	_box(plaster, LIME, Vector3(0, 8.86, 0.255), Vector3(6.49, 0.14, 0.28))
	_box(plaster, LIME, Vector3(0, 5.14, 0.24), Vector3(6.52, 0.16, 0.25))
	_fanlight()
	_band(joinery, SASH, 0.75, 0.316, 0.805, 0.316)
	_band(joinery, SASH, 1.78, 0.318, RADIUS, 0.318)
	for i in range(1, 10):
		var angle := PI * i / 10.0
		var start := 0.08 if i % 2 == 0 else 0.76
		_box(joinery, SASH, _arc((RADIUS + start) * 0.5, 0.311, angle),
			Vector3(RADIUS - start, 0.045, 0.038), Basis(Vector3.BACK, angle))
	_box(joinery, SASH, Vector3(0, SPRING, 0.32), Vector3(3.72, 0.11, 0.105))
	_box(joinery, SASH, Vector3(0, SPRING, 0.349), Vector3(0.19, 0.2, 0.075))
	for i in range(-3, 4):
		_box(joinery, SASH, Vector3(i * RADIUS / 3.0, 6.12, 0.321), Vector3(0.067, 0.8, 0.068))
	_box(joinery, SASH, Vector3(0, 5.76, 0.321), Vector3(3.70, 0.085, 0.068))
	# Recess, two raised successive beads and the outer return to the wall.
	_band(plaster, REVEAL, RADIUS, 0.281, RADIUS, 0.43)
	_band(plaster, LIME, RADIUS, 0.43, 1.91, 0.45)
	_band(plaster, REVEAL, 1.91, 0.45, 1.93, 0.395)
	_band(plaster, LIME, 1.93, 0.395, 2.05, 0.41)
	_band(plaster, REVEAL, 2.05, 0.41, 2.08, 0.485)
	_band(plaster, LIME, 2.08, 0.485, 2.15, 0.485)
	_band(plaster, REVEAL, 2.15, 0.485, 2.15, 0.256)
	_box(plaster, LIME, Vector3(0, 8.54, 0.399), Vector3(0.31, 0.44, 0.29))
	for s: float in [-1.0, 1.0]:
		_box(plaster, LIME, Vector3(s * 1.995, 6.10, 0.336), Vector3(0.31, 0.84, 0.212))
		_box(plaster, LIME, Vector3(s * 2.115, 6.10, 0.43), Vector3(0.07, 0.84, 0.11))
		_box(plaster, LIME, Vector3(s * 2.022, SPRING, 0.39), Vector3(0.41, 0.12, 0.26))
		_box(plaster, LIME, Vector3(s * 2.83, 6.98, 0.312), Vector3(0.30, 3.58, 0.198))
		for y: float in [5.36, 8.63]:
			_box(plaster, LIME, Vector3(s * 2.83, y, 0.39), Vector3(0.48, 0.23, 0.24))
	_box(plaster, REVEAL, Vector3(0, 5.55, 0.315), Vector3(4.22, 0.18, 0.218))
	_box(plaster, LIME, Vector3(0, 5.665, 0.415), Vector3(4.54, 0.13, 0.365))

# Each side of one existing 2.46 m window has a pair of real folded
# leaves. The open angle, sun-faded paint and louvre tilt vary with the bay.
func _shutters(x: float, angles: Vector2, n: int) -> void:
	var paint := Color("4f7168").lerp(Color("879282"), float(n * 3 % 7) / 7.0)
	for s: float in [-1.0, 1.0]:
		var angle := deg_to_rad(angles.x if s < 0 else angles.y)
		var pivot := Vector3(x + s * 1.222, 7.63, 0.218)
		# Two jamb straps span the offset from the original frame. The
		# second pair joins the leaves at the fold, not to the glazing.
		for y: float in [-0.56, 0.56]:
			_box(joinery, HINGE, pivot + Vector3(0, y, -0.041), Vector3(0.07, 0.12, 0.121))
		for fold: float in [1.0, -1.0]:
			var axes := Basis(Vector3.UP, fold * s * angle)
			var step := axes.x * (-s * 0.605)
			var center := pivot + step * 0.5
			for edge: float in [-1.0, 1.0]:
				_box(joinery, paint, center + axes.x * (edge * 0.273), Vector3(0.061, 1.65, 0.064), axes)
			for y: float in [-0.774, 0.0, 0.774]:
				_box(joinery, paint, center + Vector3.UP * y, Vector3(0.49, 0.102, 0.059), axes)
			var tilt := axes * Basis(Vector3.RIGHT, deg_to_rad(-33.0 - (n % 3) * 6.0))
			for row in 12:
				var offset := (row % 6 - 2.5) * 0.109 + (-0.385 if row < 6 else 0.385)
				var pos := center + Vector3.UP * offset
				_box(joinery, paint.lerp(SHADE, 0.23), pos, Vector3(0.50, 0.12, 0.018), tilt)
			pivot += step
			if fold > 0.0:
				for y: float in [-0.56, 0.56]:
					_box(joinery, HINGE, pivot + Vector3.UP * y, Vector3(0.078, 0.138, 0.082))
