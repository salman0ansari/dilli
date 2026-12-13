extends RefCounted
## Inferred soft planting only. The park, path, and meeting point are mapped;
## the species mix, beds, shoots and their spacing are not survey locations.

const LAWN := preload("res://shaders/park_lawn.gdshader")
const PATH_ID := "way/80499787"
const PARK_ID := "way/164675825"
# SHA-256 of comma-separated east/south centimetres in exported ring order.
# A changed park outline needs a new placement and clearance review.
const RING_SHA256 := "84785a271ea0dd3357c7f750920b00d475ec25fd4636bb047b4218c043ac6f04"
const GOLDEN_ANGLE := 2.39996323
const GRASS_HEIGHT := 0.012

# The two ends of the *interior* part of this straight path are already in
# the sidecar. Require the reviewed fit rather than guessing on other maps.
static func _point(pair: Variant) -> Vector2:
	if pair is Array and pair.size() == 2:
		for n in pair:
			if not (n is int or n is float) or not is_finite(n):
				return Vector2.INF
		return Vector2(pair[0], pair[1])
	return Vector2.INF

static func _same_ring(outer: Variant) -> bool:
	if not outer is Array or outer.size() != 151:
		return false
	var coords := PackedStringArray()
	for pair in outer:
		var point := _point(pair)
		if not point.is_finite():
			return false
		coords.append(str(roundi(point.x * 100)))
		coords.append(str(roundi(point.y * 100)))
	return ",".join(coords).sha256_text() == RING_SHA256

static func fit(data: Dictionary) -> PackedVector2Array:
	var none := PackedVector2Array()
	if not data.get("features") is Array or data.get("axis") != "X east, Y up, Z south":
		return none
	if data.get("origin") != [77.2167, 28.6314] or data.get("units") != "metres":
		return none
	if not data.get("anchors") is Dictionary or not data.get("parks") is Array:
		return none
	var anchor: Variant = data.anchors.get("central-park.path")
	if not anchor is Dictionary or anchor.get("source_id") != PATH_ID \
			or anchor.get("placement") != "mapped_path_endpoint":
		return none
	var end := _point(anchor.get("at"))
	var centre := _point(data.get("circle_center"))
	if end.distance_to(Vector2(244.85, -236.47)) > 0.01 or centre.distance_to(Vector2(292.49, -154.50)) > 0.02:
		return none
	var gate := Vector2.INF
	for park in data.parks:
		if not park is Dictionary or park.get("id") != PARK_ID:
			continue
		if not _same_ring(park.get("outer")) or park.get("holes") != [] or not park.get("gates") is Array:
			return none
		for opening in park.gates:
			if opening is Dictionary and opening.get("path_id") == PATH_ID \
					and opening.get("placement") == "path_intersection":
				gate = _point(opening.get("at"))
	if gate.distance_to(Vector2(237.796, -251.583)) > 0.01:
		return none
	for feature in data.features:
		if not feature is Dictionary or feature.get("id") != PATH_ID:
			continue
		if feature.get("status") != "mapped" or feature.get("kind") != "path":
			return none
		if feature.get("width_m") is float and is_equal_approx(feature.width_m, 2.05):
			return PackedVector2Array([gate, end, centre])
	return none

# Close detail is actual double-sided geometry, not camera-facing cards.
# Darker leaf axils and a lighter fold keep each lance-shaped leaf legible.
class Sprig:
	var surface := SurfaceTool.new()
	var rng := RandomNumberGenerator.new()

	func _init(seed_value: int) -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		rng.seed = seed_value

	func face(a: Vector3, b: Vector3, c: Vector3, ink: Color, tint: Color) -> void:
		var normal := (c - a).cross(b - a).normalized()
		surface.set_normal(normal)
		surface.set_color(ink)
		surface.add_vertex(a)
		surface.set_color(tint)
		surface.add_vertex(b)
		surface.add_vertex(c)

	func stem(base: Vector3, end: Vector3, radius: float) -> void:
		var ink := Color("57432b").srgb_to_linear()
		var axis := base.direction_to(end)
		var across := axis.cross(Vector3.RIGHT).normalized() * radius
		for i in 2:
			face(base - across, base + across, end + across * 0.36, ink, ink)
			face(end + across * 0.36, end - across * 0.36, base - across, ink, ink)
			across = axis.cross(across)

	func leaf(base: Vector3, tip: Vector3, width: float, tint: Color) -> void:
		var side := (tip - base).cross(Vector3.UP).normalized() * width
		var middle := base.lerp(tip, 0.48) + Vector3.UP * width * 0.64
		var rib := middle + Vector3.UP * width * 0.40
		var shade := tint * Color(0.53, 0.60, 0.72)
		for sign_x in [-1.0, 1.0]:
			var rim: Vector3 = middle + side * sign_x
			face(base, rim, rib, shade, tint)
			face(rib, rim, tip, tint, tint * Color(1.25, 1.18, 1.04))

	# Red filaments spiral out from the stem, not a spherical flower.
	func brush(base: Vector3, axis: Vector3) -> void:
		var length := rng.randf_range(0.095, 0.146)
		var normal := axis.cross(Vector3.RIGHT).normalized()
		var red := Color("ac1832").srgb_to_linear()
		var tips := Color("ff503d").srgb_to_linear()
		stem(base, base + axis * length, 0.004)
		for j in 72:
			var t := float(j) / 72.0
			var p := base + axis * (length * t)
			var reach := rng.randf_range(0.022, 0.037) * (0.70 + 0.30 * sin(PI * t))
			var tip := p + normal * reach + axis * rng.randf_range(0.006, 0.021)
			var width := axis.cross(normal) * 0.005
			face(p, tip + width, tip - width, red, tips.lerp(red, rng.randf() * 0.7))
			normal = normal.rotated(axis, GOLDEN_ANGLE)

	func shrub(variant: int) -> void:
		var green := Color("446333").srgb_to_linear()
		var young := Color("9ea84a").srgb_to_linear()
		for i in 13:
			var angle := GOLDEN_ANGLE * i + rng.randf_range(-0.3, 0.3)
			var radial := Vector3(cos(angle), 0, sin(angle))
			var y := 0.29 + 0.026 * i + rng.randf_range(-0.04, 0.04)
			var end := Vector3.UP * y + radial * (0.32 - 0.013 * i)
			var bend := end * 0.43 + radial * 0.067
			stem(Vector3.DOWN * 0.02, bend, 0.011)
			stem(bend, end, 0.007)
			var axis := bend.direction_to(end)
			for j in 20:
				var t := float(j) / 19.0
				var p := bend.lerp(end, t)
				var out := radial.rotated(Vector3.UP, j * GOLDEN_ANGLE)
				var tip := p + out * rng.randf_range(0.064, 0.13) + axis * (0.015 + t * 0.062)
				leaf(p, tip, rng.randf_range(0.011, 0.023), green.lerp(young, t * t * rng.randf() * 0.68))
			if i > 3 and (i + variant) % 3 == 0 and variant != 2:
				brush(end, (axis + radial * 0.93).normalized())

	func clump() -> void:
		var olive := Color("4d6b2c").srgb_to_linear()
		var dry := Color("adb85e").srgb_to_linear()
		for k in 28:
			var theta := k * GOLDEN_ANGLE
			var clear := rng.randf_range(0.05, 0.17)
			var tip := Vector3(cos(theta) * clear, rng.randf_range(0.10, 0.32) - clear * 0.46, sin(theta) * clear)
			leaf(Vector3.DOWN * 0.01, tip, rng.randf_range(0.009, 0.022), olive.lerp(dry, rng.randf() * 0.58))

static func _batch(layer: Node3D, model: Mesh, transforms: Array, reach: float) -> void:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = model
	mesh.instance_count = transforms.size()
	for i in transforms.size():
		mesh.set_instance_transform(i, transforms[i])
	var group := MultiMeshInstance3D.new()
	group.multimesh = mesh
	group.visibility_range_end = reach
	group.visibility_range_end_margin = 3.0
	layer.add_child(group)

# Place the whole garden in path coordinates: +Z into the park and X across.
# Neither the plants nor their draw ranges participate in physics or missions.
static func add_to(parent: Node3D, data: Dictionary, grass: ORMMaterial3D) -> ShaderMaterial:
	var points := fit(data)
	if points.is_empty() or grass == null or grass.normal_texture == null \
			or grass.albedo_texture == null or grass.orm_texture == null:
		return null
	var gate := points[0]
	var axis := gate.direction_to(points[1])
	var forward := Vector3(axis.x, 0.0, axis.y)
	var layer := Node3D.new()
	layer.name = "ParkBorders"
	layer.basis = Basis(Vector3.UP.cross(forward), Vector3.UP, forward)
	layer.position = Vector3(gate.x, GRASS_HEIGHT, gate.y)
	parent.add_child(layer)
	var groups := layout(points)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.86
	for variant in 4:
		var plant := Sprig.new(5421 + variant)
		if variant == 3:
			plant.clump()
		else:
			plant.shrub(variant)
		plant.surface.set_material(material)
		_batch(layer, plant.surface.commit(), groups[variant], 41.0 if variant == 3 else 75.0)

	var lawn := ShaderMaterial.new()
	lawn.shader = LAWN
	lawn.set_shader_parameter("centre", points[2])
	lawn.set_shader_parameter("gate", gate)
	lawn.set_shader_parameter("inward", axis)
	lawn.set_shader_parameter("grass_color", grass.albedo_texture)
	lawn.set_shader_parameter("grass_normal", grass.normal_texture)
	lawn.set_shader_parameter("grass_orm", grass.orm_texture)
	return lawn

static func layout(points: PackedVector2Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 80499787
	var groups := [[], [], [], []]
	# Keep a clear landing inside the gate and at the story junction.
	var usable := points[0].distance_to(points[1]) - 2.5 - 4.3
	for side: int in [-1, 1]:
		for i in 19:
			var along := 2.5 + usable * float(i) / 18.0 + rng.randf_range(-0.06, 0.06)
			var scale := rng.randf_range(0.90, 1.16)
			var at := Vector3(side * rng.randf_range(1.88, 2.06), 0.0, along)
			var basis := Basis(Vector3.UP, TAU * rng.randf()).scaled(Vector3.ONE * scale)
			groups[rng.randi_range(0, 2)].append(Transform3D(basis, at))
		for i in 86:
			var along := 2.4 + (usable + 0.2) * float(i) / 85.0
			var offset := rng.randf_range(1.41, 1.64) + 0.075 * sin(1.6 * along + side)
			var at := Vector3(side * offset, 0.0, along + rng.randf_range(-0.09, 0.09))
			var height := rng.randf_range(0.66, 1.12) + 0.16 * cos(2.1 * along)
			var basis := Basis(Vector3.UP, TAU * rng.randf()).scaled(Vector3(1.08, height, 1.08))
			groups[3].append(Transform3D(basis, at))
	return groups
