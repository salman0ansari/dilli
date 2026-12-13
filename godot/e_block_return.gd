extends "res://e_block.gd"
## Radial Road 6: only the closed flank beside the corner relief.
## OSM relation 16792966, © OpenStreetMap contributors, ODbL 1.0.
## Projected geometry and limits of the art fit: docs/e-block-return.md.
const ID := "relation/16792966"
const FAR := Vector2(468.49, -228.55)
const LOWER := [Vector2(447.018, -216.428), Vector2(450.298, -218.208), FAR]
const CHALK := Color("fffdf4")
const RECESS := Color("776e60")
const EDGES := Color("d5c8b0")
const SHADES := [Color("324948"), Color("475751"), Color("5b6257"), Color("344541")]
const PANES := [Color("48616b"), Color("3a4c52"), Color("6d7973"), Color("504c42")]

# The sidecar has different rim and ground alignments. Do not use a chord
# through the lower corner or continue the front colonnade along the side.
static func edges(data: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	if not data.get("buildings") is Array or not fits(data): return out
	for f in data.features:
		if f.get("id") != ID: continue
		if f.roof_outline.size() < 19 or not _near(f.roof_outline[18], FAR) \
				or f.get("status") != "mapped" or f.get("height_m") != 17.0 \
				or f.fitting.get("upper_mass_set_back") != true \
				or not f.fitting.get("cornice_m") is float or not is_equal_approx(f.fitting.cornice_m, 10.3):
			return out
		out.append(Vector3(f.roof_outline[17][0], 0, f.roof_outline[17][1]))
		out.append(Vector3(f.roof_outline[18][0], 0, f.roof_outline[18][1]))
	for b in data.buildings:
		if not b is Dictionary: return PackedVector3Array()
		if b.get("id") != ID: continue
		if out.size() != 2 or b.get("height_m") != 17.0 or b.get("facade") != "estimated_colonnade" \
				or not b.get("outer") is Array or b.outer.size() < 19:
			return PackedVector3Array()
		for i in LOWER.size():
			var pair: Variant = b.outer[16 + i]
			if not _near(pair, LOWER[i]): return PackedVector3Array()
			out.append(Vector3(pair[0], 0, pair[1]))
	if out.size() != 5 or out[1].distance_to(out[4]) > 0.001: return PackedVector3Array()
	return out

func mount(street: Node3D, data: Dictionary, materials: Dictionary) -> void:
	var rim := edges(data)
	if rim.is_empty(): return
	var batches := [stone, pavers, red, grille]
	var keys := ["plaster", "pavers", "sandstone", "paint"]
	for i in batches.size():
		var finish: Material = materials.get(keys[i])
		if not finish:
			var plain := StandardMaterial3D.new()
			plain.vertex_color_use_as_albedo = true
			if batches[i] == grille:
				plain.metallic = 0.12
				plain.roughness = 0.36
			finish = plain
		batches[i].begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[i].set_material(finish)
	_lower(_along(rim[3], rim[2]), 1)
	_lower(_along(rim[4], rim[3]), 6)
	_overhang(_along(rim[1], rim[0]))
	var side := MeshInstance3D.new()
	side.name = "EBlockReturn"
	side.mesh = ArrayMesh.new()
	side.visibility_range_end = 150
	side.visibility_range_end_margin = 5
	for batch: SurfaceTool in batches:
		batch.index()
		batch.commit(side.mesh)
	street.add_child(side)

func _along(a: Vector3, b: Vector3) -> float:
	var x := a.direction_to(b)
	frame = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), a)
	return a.distance_to(b)

func _panel(layer: SurfaceTool, tint: Color, x: float, y: float, w: float, h: float, depth: float) -> void:
	var at := Vector3(x - w * 0.5, y - h * 0.5, depth)
	var u := Vector3.RIGHT * w
	var v := Vector3.UP * h
	_quad(layer, tint, at, at + u, at + u + v, at + v)

func _lip(x: float, y: float, w: float, h: float, depth: float, tint := CHALK) -> void:
	_block(stone, tint, Vector3(x, y, depth * 0.5), Vector3(w, h, depth))

# Both broken lower edges carry the ground wall and the set-back upper mass.
# Below 3.6 m the deepest relief (84 mm) stays inside the existing 90 mm
# collision half-width. The shallow wall apron is not an extra walk.
func _lower(span: float, count: int) -> void:
	var mid := span * 0.5
	_lip(mid, 0.187, span, 0.34, 0.047, Color("756e64"))
	_lip(mid, 0.386, span, 0.064, 0.069, EDGES)
	_lip(mid, 4.19, span, 0.15, 0.125)
	for y: float in [10.58, 13.72, 16.76]:
		_lip(mid, y, span, 0.14, 0.117, EDGES)
		_lip(mid, y + 0.11, span, 0.09, 0.16)
	_block(pavers, Color("e4d9c3"), Vector3(mid, 0.048, 0.658), Vector3(span, 0.058, 1.316))
	_block(red, IVORY, Vector3(mid, 0.048, 1.378), Vector3(span, 0.058, 0.124))
	_block(stone, SLATE, Vector3(mid, 0.048, 1.464), Vector3(span, 0.058, 0.048))
	var step := span / count
	for i in count:
		var x := (i + 0.5) * step
		_fanlight(x, i)
		for y: float in [12.12, 15.18]:
			_sash(x, y, 1.68, 1.74, i)
		for s: float in [-1.0, 1.0]:
			var edge := x + s * (step * 0.5 - 0.092)
			_lip(edge, 2.235, 0.168, 3.624, 0.036, IVORY)
			for y: float in [0.56, 2.70, 4.02]:
				_lip(edge, y, 0.18, 0.12, 0.063, EDGES)

func _fanlight(x: float, bay: int) -> void:
	const SPRING := 2.68
	var centre := Vector3(x, SPRING, 0)
	# Side jambs and stepped sill. No entrance or see-through surface.
	_lip(x, 0.717, 2.42, 0.12, 0.084)
	_lip(x, 0.63, 2.24, 0.062, 0.065, RECESS)
	_panel(grille, Color("202b29"), x, 1.73, 1.95, 1.91, 0.012)
	for s: float in [-1.0, 1.0]:
		_lip(x + s * 1.06, 1.728, 0.18, 1.904, 0.060)
		_lip(x + s * 0.93, 1.728, 0.084, 1.904, 0.039, EDGES)
		_lip(x + s * 1.054, SPRING, 0.342, 0.104, 0.081)
		var leaf := x + s * 0.439
		var paint: Color = SHADES[bay % SHADES.size()]
		_panel(grille, paint, leaf, 1.73, 0.846, 1.81, 0.030)
		# Pitched timber slats leave a shadow line; the sash stays shut.
		for j in 18:
			var a := Vector3(leaf - 0.357, 0.91 + 0.092 * j, 0.068)
			var b := a + Vector3.RIGHT * 0.714
			var tilt := Vector3(0, 0.080, -0.038)
			_quad(grille, paint.lightened(0.13), a, b, b + tilt, a + tilt)
		for y: float in [0.87, 1.704, 2.606]:
			_panel(grille, paint, leaf, y, 0.802, 0.070, 0.071)
		_panel(grille, BRONZE, x + s * 0.061, 1.66, 0.031, 0.18, 0.075)
	_lip(x, SPRING, 1.86, 0.09, 0.056, EDGES)
	# Half-round transom: divided opaque glazing and a bevelled plaster rim.
	for i in 24:
		var u := Vector3.RIGHT.rotated(Vector3.BACK, PI * i / 24.0)
		var v := Vector3.RIGHT.rotated(Vector3.BACK, PI * (i + 1) / 24.0)
		var at := centre + Vector3.BACK * 0.018
		_quad(grille, PANES[bay % PANES.size()], at + u * 0.04, at + u * 0.93, at + v * 0.93, at + v * 0.04)
		for section in [[0.92, 0.97, 0.018, 0.060], [0.97, 1.15, 0.060, 0.060], [1.15, 1.18, 0.060, 0.0]]:
			var inner := centre + Vector3.BACK * float(section[2])
			var outer := centre + Vector3.BACK * float(section[3])
			_quad(stone, EDGES if section[0] != 0.97 else CHALK, inner + u * float(section[0]),
				outer + u * float(section[1]), outer + v * float(section[1]), inner + v * float(section[0]))
		if i % 3 == 0 and i > 0:
			var half := Vector3(-u.y, u.x, 0) * 0.014
			var start := centre + Vector3.BACK * 0.038
			_quad(grille, IVORY, start + u * 0.045 - half, start + u * 0.94 - half,
				start + u * 0.94 + half, start + u * 0.045 + half)
	_lip(x, 3.757, 0.222, 0.30, 0.084)

func _sash(x: float, y: float, w: float, h: float, index: int) -> void:
	_lip(x, y, w + 0.28, h + 0.23, 0.037, EDGES)
	_panel(grille, PANES[index % PANES.size()], x, y, w, h, 0.044)
	_lip(x, y - 0.5 * h - 0.082, w + 0.43, 0.135, 0.143)
	_lip(x, y + 0.5 * h + 0.076, w + 0.37, 0.132, 0.091)
	for s: float in [-1.0, 1.0]:
		_lip(x + s * (w * 0.5 + 0.06), y, 0.12, h, 0.096)
		_panel(stone, CHALK, x + s * w * 0.25, y, 0.048, h, 0.054)
	_panel(stone, CHALK, x, y, 0.096, h, 0.056)
	_panel(stone, IVORY, x, y + h * 0.188, w, 0.068, 0.060)

func _overhang(span: float) -> void:
	var mid := span * 0.5
	# The projected rim stands up to 0.43 m ahead of the kinked wall.
	# Seat the fascia across that depth to close the open underside.
	_block(stone, CHALK, Vector3(mid, 4.48, -0.162), Vector3(span, 0.18, 0.66))
	_lip(mid, 4.60, span, 0.06, 0.108, EDGES)
	for y: float in [5.40, 8.94, 10.19]:
		_lip(mid, y, span, 0.119, 0.164)
		_lip(mid, y + 0.084, span, 0.049, 0.105, EDGES)
	var w := span / 7.0
	for i in 7:
		var x := (i + 0.5) * w
		_sash(x, 7.27, 2.01, 2.37, i + 1)
		_lip(x, 4.992, w - 0.465, 0.49, 0.034, IVORY)
		_panel(stone, EDGES, x, 4.992, w - 0.62, 0.35, 0.041)
		for s: float in [-1.0, 1.0]:
			_lip(x + s * (w * 0.5 - 0.10), 7.20, 0.192, 3.318, 0.078)
			_lip(x + s * (w * 0.5 - 0.10), 8.79, 0.197, 0.13, 0.119)
