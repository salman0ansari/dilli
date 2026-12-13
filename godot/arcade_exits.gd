extends RefCounted
## Fitted, unsurveyed signs. The open sides of two arcade bays face
## existing Inner Circle crossings; neither arrow denotes park access.
const EXITS := [
	{"block": "A", "building": "relation/8478230", "crossing": "way/1234918808",
	 "posts": [Vector2(122.704, -173.945), Vector2(122.385, -171.601)], "at": Vector2(168.30, -170.95)},
	{"block": "B", "building": "way/125439746", "crossing": "way/1234918811",
	 "posts": [Vector2(267.181, -319.568), Vector2(264.902, -319.239)], "at": Vector2(266.51, -277.75)}
]
const TEAL := Color("123b39")
const BRASS := Color("c7a56c")
const BROWN := Color("775739")
const IRON := Color("28332f")
const HEIGHT := 3.24
const ARROW := Color("ffe4a5")
const RANGE := 44.0

static func _numbers(values: Variant, length: int) -> bool:
	if not values is Array or values.size() != length:
		return false
	for n in values:
		if not (n is int or n is float) or not is_finite(n):
			return false
	return true

static func _has_column(boxes: Array, at: Vector2) -> bool:
	var corner := Vector2.ONE * 0.43
	for box in boxes:
		if _numbers(box, 4) and Vector2(box[0], box[1]).distance_to(at - corner) < 0.01:
			if Vector2(box[2], box[3]).distance_to(at + corner) < 0.01:
				return true
	return false

# Never leave a floating plaque on the small export, or silently re-use a
# fitting if the exporter moves a column, drops a crossing or relabels a block.
static func _fits(data: Dictionary, site: Dictionary) -> bool:
	for key in ["features", "obstacles", "crossings"]:
		if not data.get(key) is Array:
			return false
	var facade := false
	for b in data.features:
		if not b is Dictionary or b.get("id") != site.building:
			continue
		if b.get("facade") != "fitted_colonnade" or b.get("public_label") != site.block + " Block":
			return false
		var fit: Variant = b.get("fitting")
		if fit is Dictionary and _numbers([fit.get("soffit_m"), fit.get("setback_m")], 2):
			facade = is_equal_approx(fit.soffit_m, 4.42) and is_equal_approx(fit.setback_m, 3.65)
		break
	if not facade:
		return false
	for p: Vector2 in site.posts:
		if not _has_column(data.obstacles, p):
			return false
	for c in data.crossings:
		if not c is Dictionary or c.get("source_id") != site.crossing:
			continue
		if c.get("road_id") != "way/23133486" or c.get("painted") != true:
			return false
		var at: Variant = c.get("at")
		return _numbers(at, 2) and Vector2(at[0], at[1]).distance_to(site.at) < 0.01
	return false

static func install(street: Node3D, data: Dictionary) -> void:
	var fitting: ImmediateMesh
	for site: Dictionary in EXITS:
		if not _fits(data, site):
			continue
		if fitting == null:
			fitting = _hardware()
		var gap: Vector2 = site.posts[0].lerp(site.posts[1], 0.5)
		var exit: Vector2 = gap.direction_to(site.at)
		var center := gap - exit * 1.56
		var sign := MeshInstance3D.new()
		sign.name = "ArcadeExit" + site.block
		sign.position = Vector3(center.x, HEIGHT, center.y)
		# Local +X is the arrow on *both* faces; the reader on the back
		# sees the same vector pointing left, never mirrored lettering.
		sign.rotation.y = atan2(-exit.y, exit.x)
		sign.mesh = fitting
		sign.visibility_range_end = RANGE
		for side: float in [1.0, -1.0]:
			_letters(sign, side, 0.137, site.block + " BLOCK", 74, Color("ffe6b2"))
			_letters(sign, side, -0.109, "Inner Circle", 100, Color("fff8e3"))
		street.add_child(sign)

static func _letters(sign: Node3D, side: float, y: float, words: String, size: int, color: Color) -> void:
	var text := Label3D.new()
	text.text = words
	text.position = Vector3(-0.254, y, 0.047 * side)
	text.rotation.y = PI if side < 0.0 else 0.0
	text.double_sided = false
	text.shaded = true
	text.pixel_size = 0.0024
	text.font_size = size
	text.outline_size = 0
	text.modulate = color
	text.visibility_range_end = RANGE - 2.0
	sign.add_child(text)

# One opaque, vertex-coloured surface shared by both fittings. Positive
# depths point at the reader of the front. No body, light, or process loop.
static func _hardware() -> ImmediateMesh:
	var result := ImmediateMesh.new()
	var enamel := StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.metallic = 0.18
	enamel.roughness = 0.49
	result.surface_begin(Mesh.PRIMITIVE_TRIANGLES, enamel)
	for x: float in [-0.71, 0.71]:
		# The ceiling rose overlaps the 4.42 m soffit; the painted hanger
		# enters the case. Neither projects into the walking capsule.
		_box(result, IRON, Vector3(x, 1.16, 0), Vector3(0.154, 0.064, 0.154))
		_box(result, BRASS, Vector3(x, 1.116, 0), Vector3(0.095, 0.034, 0.095))
		_box(result, IRON, Vector3(x, 0.73, 0), Vector3(0.034, 0.80, 0.034))
		_box(result, BRASS, Vector3(x, 0.39, 0), Vector3(0.070, 0.09, 0.066))
	_box(result, BROWN, Vector3.ZERO, Vector3(2.12, 0.704, 0.058))
	_box(result, BRASS, Vector3.ZERO, Vector3(2.09, 0.678, 0.068))
	_box(result, TEAL, Vector3.ZERO, Vector3(2.054, 0.642, 0.078))
	_box(result, BRASS, Vector3(0.5, 0, 0), Vector3(0.012, 0.504, 0.084))
	_box(result, ARROW, Vector3(0.726, 0, 0), Vector3(0.284, 0.054, 0.084))
	for side: float in [-1.0, 1.0]:
		_box(result, ARROW, Vector3(0.816, 0.063 * side, 0), Vector3(0.213, 0.055, 0.085), -PI / 4 * side)
		for x: float in [-0.977, 0.977]:
			_box(result, BRASS, Vector3(x, 0.271 * side, 0), Vector3(0.025, 0.025, 0.086), PI / 4)
	result.surface_end()
	return result

static func _box(mesh: ImmediateMesh, color: Color, center: Vector3, size: Vector3, angle := 0.0) -> void:
	var box := BoxMesh.new()
	box.size = size
	var geometry := box.get_mesh_arrays()
	var rotation := Basis(Vector3.BACK, angle)
	mesh.surface_set_color(color.srgb_to_linear())
	for i in geometry[Mesh.ARRAY_INDEX]:
		mesh.surface_set_normal(rotation * geometry[Mesh.ARRAY_NORMAL][i])
		mesh.surface_add_vertex(center + rotation * geometry[Mesh.ARRAY_VERTEX][i])
