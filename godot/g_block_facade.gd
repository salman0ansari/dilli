extends RefCounted
## Render-only G Block reveal kit. Fitted, closed and deliberately opaque.
## The retained wall/route and their collision remain the source of truth.
const SOUTH := Vector2(49.95, -168.67)
const NORTH := Vector2(48.27, -143.37)
const HEIGHTS := [1.75, 5.13, 8.35]
const BAYS := 6
const BACK := 0.020
const FACE := 0.180
const NOSE := 0.246
const SASH := 0.076
const RIM := 0.935
const MOUTH := 0.683
const INNER := 0.646
const RIM_LOW := -1.025
const RIM_HIGH := 1.025
const MOUTH_LOW := -0.815
const MOUTH_HIGH := 0.815
const INNER_LOW := -0.774
const INNER_HIGH := 0.775
const NOSE_HIGH := -0.839
const NOSE_LOW := -0.929
const SASH_MARGIN := 0.045
const MULLION := 0.021

# Local X increases along the documented edge, Y is up, Z is out toward the
# viewer. All new faces are strictly in front of the retained closed wall.
var _u := Vector3(NORTH.x - SOUTH.x, 0.0, NORTH.y - SOUTH.y).normalized()
var _out := Vector3(_u.z, 0.0, -_u.x)

func build(plaster: Variant) -> MeshInstance3D:
	var masonry: BaseMaterial3D = plaster.duplicate() if plaster is BaseMaterial3D else StandardMaterial3D.new()
	masonry.resource_name = "GBlockFittedPlaster"
	masonry.vertex_color_use_as_albedo = true
	masonry.uv1_triplanar = false
	masonry.uv1_scale = Vector3.ONE
	masonry.albedo_color = Color.WHITE
	var paint := _finish("GBlockPaintedSash", 0.64, 0.06, 0.43)
	var glass := _finish("GBlockOpaqueGlazing", 0.24, 0.17, 0.52)
	var stone := _batch(masonry)
	var sash := _batch(paint)
	var pane := _batch(glass)
	var span := SOUTH.distance_to(NORTH)
	for bay in BAYS:
		var x := span * (float(bay) + 0.5) / float(BAYS)
		for level in HEIGHTS.size():
			var at := Vector2(x, HEIGHTS[level])
			var seed := (bay + 1) * 17 + (level + 1) * 43
			_masonry(stone, at, seed)
			_glazing(sash, pane, at, seed)
	var mesh := ArrayMesh.new()
	for batch: SurfaceTool in [stone, sash, pane]:
		batch.index()
		batch.commit(mesh)
	var display := MeshInstance3D.new()
	display.name = "GBlockFittedExterior"
	display.mesh = mesh
	return display

func _finish(label: String, rough: float, metal: float, specular: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = label
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	material.roughness = rough
	material.metallic = metal
	material.metallic_specular = specular
	return material

func _batch(material: Material) -> SurfaceTool:
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	batch.set_material(material)
	return batch

func _variation(seed: int) -> float:
	return float(posmod(seed * 31 + 17, 97)) / 96.0

func _local(at: Vector2, x: float, y: float, z: float) -> Vector3:
	return Vector3(at.x + x, at.y + y, z)

func _metres(p: Vector3) -> Vector3:
	return Vector3(SOUTH.x, 0.0, SOUTH.y) + _axis(p)

func _axis(p: Vector3) -> Vector3:
	return _u * p.x + Vector3.UP * p.y + _out * p.z

func _quad(batch: SurfaceTool, corners: Array[Vector3], outward: Vector3, tints: Array[Color]) -> void:
	var p: Array[Vector3] = []
	for c in corners:
		p.append(_metres(c))
	var n := (p[1] - p[0]).cross(p[3] - p[0]).normalized()
	var forward := n.dot(_axis(outward)) >= 0.0
	if not forward:
		n = -n
	var t := _u - n * _u.dot(n)
	if t.length_squared() < 0.1:
		t = _out - n * _out.dot(n)
	t = t.normalized()
	var v := t.cross(n)
	batch.set_normal(n)
	batch.set_tangent(Plane(t, -1.0))
	for j: int in ([0, 2, 1, 0, 3, 2] if forward else [0, 1, 2, 0, 2, 3]):
		batch.set_color(tints[j].srgb_to_linear())
		batch.set_uv(Vector2(p[j].dot(t), p[j].dot(v)) / 2.4)
		batch.add_vertex(p[j])

func _one(batch: SurfaceTool, corners: Array[Vector3], toward: Vector3, hue: Color) -> void:
	_quad(batch, corners, toward, [hue, hue, hue, hue])

func _rect(at: Vector2, x: Vector2, y: Vector2, depth: float) -> Array[Vector3]:
	return [
		_local(at, x.x, y.x, depth), _local(at, x.x, y.y, depth),
		_local(at, x.y, y.y, depth), _local(at, x.y, y.x, depth),
	]

func _runoff(local: Vector3, at: Vector2, seed: int, plaster: Color) -> Color:
	# Colour only, on the outer surface. Confine deposits to the sill ends;
	# the small asymmetry is deterministic and never changes the mesh.
	var dx := local.x - at.x
	var dy := local.y - at.y
	var side := -1 if dx < 0.0 else 1
	var close := 1.0 - smoothstep(0.02, 0.24, absf(absf(dx) - MOUTH))
	var below := 1.0 - smoothstep(0.025, 0.28, absf(dy - NOSE_LOW))
	var runoff := close * below * lerpf(0.085, 0.18, _variation(seed + side * 9))
	return plaster.lerp(Color("847c6d"), runoff)

func _masonry(batch: SurfaceTool, at: Vector2, seed: int) -> void:
	var plaster := Color("d1c8b8").lerp(Color("ded6c7"), _variation(seed) * 0.52)
	var shade := plaster.darkened(0.10)
	var lintel := plaster.darkened(0.16)
	var rows := [RIM_LOW, NOSE_LOW, MOUTH_LOW + 0.25, RIM_HIGH]
	for side: float in [-1.0, 1.0]:
		var edge := Vector2(minf(side * RIM, side * MOUTH), maxf(side * RIM, side * MOUTH))
		for column in 2:
			var xs := Vector2(lerpf(edge.x, edge.y, float(column) * 0.5), lerpf(edge.x, edge.y, float(column + 1) * 0.5))
			for row in rows.size() - 1:
				var rect := _rect(at, xs, Vector2(rows[row], rows[row + 1]), FACE)
				var colors: Array[Color] = []
				for corner in rect:
					colors.append(_runoff(corner, at, seed, plaster))
				_quad(batch, rect, Vector3.BACK, colors)
		var x := side * RIM
		_one(batch, [_local(at, x, RIM_LOW, BACK), _local(at, x, RIM_HIGH, BACK),
			_local(at, x, RIM_HIGH, FACE), _local(at, x, RIM_LOW, FACE)],
			Vector3(side, 0, 0), shade)
		# A bevel opens toward the viewer; the side meets the recessed sash.
		var mouth := side * MOUTH
		var inner := side * INNER
		_quad(batch, [_local(at, mouth, MOUTH_LOW, FACE), _local(at, mouth, MOUTH_HIGH, FACE),
			_local(at, inner, INNER_HIGH, SASH), _local(at, inner, INNER_LOW, SASH)],
			Vector3(-side, 0, 0), [plaster, plaster, lintel, shade])
		# Ends of the projecting sill; no skin across or beyond the reveal.
		_one(batch, [_local(at, mouth, NOSE_LOW, FACE), _local(at, mouth, MOUTH_LOW, FACE),
			_local(at, mouth, NOSE_HIGH, NOSE), _local(at, mouth, NOSE_LOW, NOSE)],
			Vector3(side, 0, 0), shade)
	_one(batch, _rect(at, Vector2(-MOUTH, MOUTH), Vector2(MOUTH_HIGH, RIM_HIGH), FACE),
		Vector3.BACK, plaster)
	var foot := _rect(at, Vector2(-MOUTH, MOUTH), Vector2(RIM_LOW, NOSE_LOW), FACE)
	var ground_colors: Array[Color] = []
	for corner in foot:
		ground_colors.append(_runoff(corner, at, seed, plaster))
	_quad(batch, foot, Vector3.BACK, ground_colors)
	for edge: float in [RIM_LOW, RIM_HIGH]:
		_one(batch, [_local(at, -RIM, edge, BACK), _local(at, RIM, edge, BACK),
			_local(at, RIM, edge, FACE), _local(at, -RIM, edge, FACE)],
			Vector3(0, signf(edge), 0), shade)
	_quad(batch, [_local(at, -MOUTH, MOUTH_HIGH, FACE), _local(at, -INNER, INNER_HIGH, SASH),
		_local(at, INNER, INNER_HIGH, SASH), _local(at, MOUTH, MOUTH_HIGH, FACE)],
		Vector3.DOWN, [shade, lintel, lintel, shade])
	_quad(batch, [_local(at, -MOUTH, MOUTH_LOW, FACE), _local(at, -INNER, INNER_LOW, SASH),
		_local(at, INNER, INNER_LOW, SASH), _local(at, MOUTH, MOUTH_LOW, FACE)],
		Vector3.UP, [plaster, shade, shade, plaster])
	# The sill slopes out and its underside carries a narrow shadow line.
	_one(batch, [_local(at, -MOUTH, MOUTH_LOW, FACE), _local(at, -MOUTH, NOSE_HIGH, NOSE),
		_local(at, MOUTH, NOSE_HIGH, NOSE), _local(at, MOUTH, MOUTH_LOW, FACE)],
		Vector3.UP, plaster)
	_one(batch, _rect(at, Vector2(-MOUTH, MOUTH), Vector2(NOSE_LOW, NOSE_HIGH), NOSE),
		Vector3.BACK, shade)
	_one(batch, [_local(at, -MOUTH, NOSE_LOW, FACE), _local(at, MOUTH, NOSE_LOW, FACE),
		_local(at, MOUTH, NOSE_LOW, NOSE), _local(at, -MOUTH, NOSE_LOW, NOSE)],
		Vector3.DOWN, lintel)

func _glazing(frame: SurfaceTool, pane: SurfaceTool, at: Vector2, seed: int) -> void:
	var paint := Color("626963").lerp(Color("767870"), _variation(seed + 5))
	var xi := INNER - SASH_MARGIN
	var y0 := INNER_LOW + SASH_MARGIN
	var y1 := INNER_HIGH - SASH_MARGIN
	var split := lerpf(-0.16, -0.08, _variation(seed + 1))
	for outer: Vector2 in [Vector2(-INNER, -xi), Vector2(xi, INNER)]:
		_one(frame, _rect(at, outer, Vector2(INNER_LOW, INNER_HIGH), SASH), Vector3.BACK, paint)
	for outer: Vector2 in [Vector2(INNER_LOW, y0), Vector2(y1, INNER_HIGH)]:
		_one(frame, _rect(at, Vector2(-xi, xi), outer, SASH), Vector3.BACK, paint)
	_one(frame, _rect(at, Vector2(-MULLION, MULLION), Vector2(y0, y1), SASH), Vector3.BACK, paint)
	var unit := 0
	for xs: Vector2 in [Vector2(-xi, -MULLION), Vector2(MULLION, xi)]:
		_one(frame, _rect(at, xs, Vector2(split - MULLION, split + MULLION), SASH), Vector3.BACK, paint)
		for ys: Vector2 in [Vector2(y0, split - MULLION), Vector2(split + MULLION, y1)]:
			var tone := _variation(seed + 2 + unit * 11)
			var depth := lerpf(0.045, 0.061, _variation(seed + 4 + unit * 19))
			var glass := Color("374542").lerp(Color("515a59"), tone)
			var back := _rect(at, xs, ys, depth)
			var front := _rect(at, xs, ys, SASH)
			_quad(pane, back, Vector3.BACK,
				[glass.darkened(0.08), glass.lightened(0.025), glass.lightened(0.025), glass.darkened(0.08)])
			# Returns meet pane and sash exactly. Adjacent panes do not overlap
			# or share a coplanar backplate and all material stays opaque.
			var returns := [Vector3.RIGHT, Vector3.DOWN, Vector3.LEFT, Vector3.UP]
			for edge in 4:
				var after := (edge + 1) % 4
				_one(frame, [front[edge], front[after], back[after], back[edge]], returns[edge], paint.darkened(0.13))
			unit += 1
