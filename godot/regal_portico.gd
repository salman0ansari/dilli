extends "res://palika_stone.gd"
## A closed historical interpretation, not a venue or a navigable surface.
## Plan anchors © OpenStreetMap contributors, ODbL 1.0. Reference and
## reconstruction limits: docs/regal-outer-circle.md.
const SE := Vector3(56.46, 0, 71.44) # way/103176783 v3 vertex 3
const NW := Vector3(41.66, 0, 54.94) # vertex 4
const WIDTH := 21.96
const ARCH := 5.99
const RADIUS := 1.23
const SPRING := 3.69
const ORDER := [-10.49, -8.10, -4.00, -1.79, 1.79, 4.00, 8.10, 10.49]
const CHALK := Color("fffef4")
const STUCCO := Color("efeadb")
const GROOVE := Color("939082")
const SILL := Color("d8d0bc")
const STONE := Color("b2a68e")
const IRON := Color("353938")
const SEAM := Color("4e4b43")
const INSIDE := Color("181c20")
const ROOF_FOOT := 13.936
const ROOF_HEAD := 14.574
const ROOF_FRONT := 1.58
const ROOF_BACK := 1.34
const ROOF_SLOTS := [Vector2(-5.50, -1.0), Vector2(1.0, 5.50)]
# Hand-drawn section outlines in a unit cap height, not a copied font or
# tracing. A and R include genuine counters (their second contour).
const STENCIL := {
	"R": [[Vector2(0, 0), Vector2(0.24, 0), Vector2(0.24, 0.38), Vector2(0.41, 0.38),
		Vector2(0.72, 0), Vector2(1, 0), Vector2(0.68, 0.44), Vector2(0.82, 0.50),
		Vector2(0.94, 0.63), Vector2(0.94, 0.82), Vector2(0.84, 0.94), Vector2(0.70, 1), Vector2(0, 1)],
		[Vector2(0.24, 0.59), Vector2(0.61, 0.59), Vector2(0.71, 0.66), Vector2(0.71, 0.77),
			Vector2(0.59, 0.82), Vector2(0.24, 0.82)]],
	"E": [[Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.22), Vector2(0.23, 0.22),
		Vector2(0.23, 0.42), Vector2(0.77, 0.42), Vector2(0.77, 0.60), Vector2(0.23, 0.60),
		Vector2(0.23, 0.78), Vector2(1, 0.78), Vector2(1, 1), Vector2(0, 1)]],
	"G": [[Vector2(0.31, 0), Vector2(0.76, 0), Vector2(0.93, 0.12), Vector2(1, 0.29),
		Vector2(1, 0.55), Vector2(0.53, 0.55), Vector2(0.53, 0.36), Vector2(0.77, 0.36),
		Vector2(0.77, 0.29), Vector2(0.69, 0.18), Vector2(0.38, 0.18), Vector2(0.24, 0.30),
		Vector2(0.24, 0.68), Vector2(0.37, 0.81), Vector2(0.71, 0.81), Vector2(0.82, 0.72),
		Vector2(0.97, 0.85), Vector2(0.79, 1), Vector2(0.30, 1), Vector2(0.11, 0.87),
		Vector2(0, 0.72), Vector2(0, 0.28), Vector2(0.10, 0.12)]],
	"A": [[Vector2(0, 0), Vector2(0.235, 0), Vector2(0.295, 0.245), Vector2(0.705, 0.245),
		Vector2(0.765, 0), Vector2(1, 0), Vector2(0.625, 1), Vector2(0.375, 1)],
		[Vector2(0.365, 0.435), Vector2(0.635, 0.435), Vector2(0.50, 0.83)]],
	"L": [[Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.22), Vector2(0.23, 0.22), Vector2(0.23, 1), Vector2(0, 1)]],
	"T": [[Vector2(0.38, 0), Vector2(0.62, 0), Vector2(0.62, 0.78), Vector2(1, 0.78),
		Vector2(1, 1), Vector2(0, 1), Vector2(0, 0.78), Vector2(0.38, 0.78)]],
	"H": [[Vector2(0, 0), Vector2(0.23, 0), Vector2(0.23, 0.40), Vector2(0.77, 0.40),
		Vector2(0.77, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0.77, 1), Vector2(0.77, 0.62),
		Vector2(0.23, 0.62), Vector2(0.23, 1), Vector2(0, 1)]],
}

var plaster := SurfaceTool.new()
var metal := SurfaceTool.new()

func install(body: StaticBody3D, surfaces: Dictionary) -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.metallic = 0.14
	paint.roughness = 0.63
	plaster.begin(Mesh.PRIMITIVE_TRIANGLES)
	plaster.set_material(surfaces.get("plaster", paint))
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	metal.set_material(paint)
	_portico()
	_gallery()
	_cornice()

	# Local X goes along the actual short projecting face. The generic
	# street mass stays behind the false backs of the two deep reveals.
	var face := MeshInstance3D.new()
	var x := SE.direction_to(NW)
	face.name = "RegalPortico"
	face.transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (SE + NW) * 0.5)
	face.visibility_range_end = 85.0
	face.mesh = ArrayMesh.new()
	for layer: SurfaceTool in [plaster, metal]:
		layer.index()
		layer.commit(face.mesh)
	var nameplate := Label3D.new()
	nameplate.text = "REGAL"
	nameplate.font_size = 160
	nameplate.pixel_size = 0.00635
	nameplate.modulate = Color("2f2522")
	nameplate.outline_size = 0
	nameplate.double_sided = false
	nameplate.shaded = true
	nameplate.position = Vector3(0, 5.41, 1.38)
	nameplate.visibility_range_end = face.visibility_range_end
	face.add_child(nameplate)
	body.add_child(face)

func _band(x: float, y: float, width: float, height: float, depth: float, colour := STUCCO) -> void:
	_box(plaster, colour, Vector3(x, y, depth * 0.5), Vector3(width, height, depth))

func _panel(x: float, y: float, width: float, height: float, depth: float, colour: Color) -> void:
	var a := Vector3(x-width*0.5, y-height*0.5, depth)
	var b := a + Vector3.RIGHT*width
	_quad(metal, colour, a, b, b + Vector3.UP*height, a + Vector3.UP*height)

func _portico() -> void:
	# Three distinct closed bays. Keep the road and the apron outside
	# the building bare; the view is from across the road.
	for side: float in [-1.0, 1.0]:
		_masonry(1.18 * side, (ARCH-RADIUS) * side)
		_masonry((ARCH+RADIUS) * side, WIDTH*0.5 * side)
		_arch(ARCH * side)
		_band(1.32*side, 2.33, 0.28, 4.66, 0.76, CHALK)
		_band(1.32*side, 4.46, 0.47, 0.24, 0.90, SILL)
		for i in 11:
			_band(10.53*side, 0.30+i*0.532, 0.88 if i%2 == 0 else 0.63, 0.51, 0.70, STUCCO)
	_closed(0.0, 1.18, 4.51, true)
	_band(0, 5.37, 2.36, 1.88, 0.54)
	_band(0, 6.20, WIDTH, 0.33, 0.84, SILL)
	_band(0, 6.10, WIDTH, 0.073, 0.91, GROOVE)
	_band(0, 6.36, WIDTH, 0.18, 1.04, CHALK)
	# An undecorated, typeset place name. No poster images, sponsors,
	# opening notices or emblem.
	_band(0, 5.367, 4.56, 1.71, 1.19, SILL)
	_band(0, 5.415, 4.40, 1.52, 1.35, CHALK)
	_band(0, 4.564, 4.69, 0.108, 1.40, STONE)
	_band(0, 4.70, 4.49, 0.053, 1.39, GROOVE)
	_band(0, 6.21, 4.58, 0.103, 1.45, STUCCO)

func _masonry(a: float, b: float) -> void:
	var w := absf(b-a)
	var x := (a+b)*0.5
	_band(x, 3.105, w, 6.21, 0.54)
	_band(x, 0.22, w, 0.44, 0.68, STONE)
	_band(x, 0.51, w, 0.14, 0.74, SILL)
	_band(x, SPRING-0.29, w, 0.38, 0.596, SILL)
	_band(x, SPRING-0.11, w, 0.11, 0.63, GROOVE)
	_band(x, SPRING, w, 0.17, 0.87, CHALK)
	for i in 6:
		_band(x, 0.79+i*0.43, w, 0.024, 0.55, SILL)

func _arch(x: float) -> void:
	_closed(x, RADIUS, SPRING, false)
	var centre := Vector3(x, SPRING, 0)
	for i in 28:
		var u := Vector3.RIGHT.rotated(Vector3.BACK, PI*i/28.0)
		var v := Vector3.RIGHT.rotated(Vector3.BACK, PI*(i+1)/28.0)
		# Solid tympanum, dark curved reveal, bevel, roll and outer step.
		var back := centre + Vector3.BACK * 0.066
		_quad(metal, INSIDE, back + u*0.04, back + u*RADIUS, back + v*RADIUS, back + v*0.04)
		# Fill only above the soffit, leaving a real inset in front of
		# the existing blank wall rather than a disc painted on its face.
		var a := centre + u*RADIUS + Vector3.BACK*0.54
		var b := centre + v*RADIUS + Vector3.BACK*0.54
		_quad(plaster, STUCCO, b, a, Vector3(a.x, 6.1, a.z), Vector3(b.x, 6.1, b.z))
		var last := Vector2(RADIUS, 0.04)
		for next: Vector2 in [Vector2(RADIUS, 0.54), Vector2(1.285, 0.67), Vector2(1.335, 0.67),
				Vector2(1.355, 0.605), Vector2(1.520, 0.70), Vector2(1.59, 0.77), Vector2(1.59, 0.52)]:
			var tint := STONE if last.y < 0.10 else CHALK
			if last.x > 1.33 and last.x < 1.35: tint = GROOVE
			_quad(plaster, tint, centre + u*last.x + Vector3.BACK*last.y,
				centre + u*next.x + Vector3.BACK*next.y, centre + v*next.x + Vector3.BACK*next.y,
				centre + v*last.x + Vector3.BACK*last.y)
			last = next
	_band(x, SPRING+1.46, 0.32, 0.53, 0.79, SILL)
	for sign_x: float in [-1.0, 1.0]:
		_band(x + sign_x * 1.29, SPRING*0.5, 0.12, SPRING, 0.65, CHALK)

func _closed(x: float, r: float, h: float, central: bool) -> void:
	_panel(x, h*0.5, 2*r, h, 0.06, INSIDE)
	var leaf := r-0.11
	for s: float in [-1.0, 1.0]:
		var cx := x+s*r*0.5
		_panel(cx, 1.45, leaf, 2.83, 0.12, SEAM if central else IRON)
		if central:
			_panel(cx, 1.95, leaf-0.16, 1.65, 0.18, Color("344248"))
			_panel(cx, 0.63, leaf-0.16, 0.73, 0.18, IRON)
			_panel(x+0.16*s, 1.35, 0.064, 0.41, 0.21, Color("9d8053"))
		else:
			for j in 29:
				_panel(cx, 0.12+j*0.093, leaf, 0.037, 0.16, SEAM)
		_panel(cx+s*leaf*0.5, 1.48, 0.065, 2.96, 0.22, SEAM)
	_panel(x, 2.94, 2*r, 0.10, 0.20, SEAM)
	_band(x, 0.046, 2*r, 0.092, 0.94, STONE)

func _gallery() -> void:
	# The existing extrusion ends at 8.4 m. Recess the fitted attic mass
	# towards the pin, inside the mapped projecting bay.
	_box(plaster, STUCCO, Vector3(0, 10.65, -2.89), Vector3(20.53, 5.3, 5.94))
	_band(0, 9.51, WIDTH, 6.15, 0.18, GROOVE)
	for j in ORDER.size()-1:
		var w: float = ORDER[j+1] - ORDER[j]
		var x: float = ORDER[j]+w*0.5
		_window(x, w, j)
	for i in ORDER.size():
		var x: float = ORDER[i]
		if i == 0 or i == ORDER.size()-1:
			_band(x, 9.43, 0.81, 6.03, 1.03, CHALK)
		else:
			_column(x)
		_band(x, 6.54, 0.83, 0.19, 1.14, SILL)
		_band(x, 12.20, 0.83, 0.21, 1.14, CHALK)

func _window(x: float, width: float, i: int) -> void:
	var w := width - 0.52
	var pane := Color("526068") if i%3 == 0 else Color("424e51")
	_panel(x, 9.22, w, 5.41, 0.21, pane)
	var n := 4 if w < 2.0 else 7
	for j in n+1:
		_panel(x-w*0.5+j*w/n, 7.85, 0.065, 2.66, 0.25, STUCCO)
	for h: float in [6.66, 7.28, 7.93, 8.55, 9.15]:
		_panel(x, h, w, 0.095 if h == 7.93 else 0.055, 0.27, STUCCO)
	# The photograph's display frames are empty enamel panels here.
	# Opaque and dark; no fake interior or licensed poster textures.
	var tones := [Color("513b35"), Color("333e43"), Color("354446"), Color("4d3836")]
	_box(metal, SEAM, Vector3(x, 10.60, 0.49), Vector3(w+0.12, 2.79, 0.11))
	_panel(x, 10.60, w-0.09, 2.57, 0.55, tones[i%4])
	for h: float in [9.25, 10.48, 11.95]:
		_box(metal, Color("877a64"), Vector3(x, h, 0.58), Vector3(w+0.12, 0.070, 0.09))

func _column(x: float) -> void:
	var profile := [Vector2(0.35, 6.61), Vector2(0.35, 6.72), Vector2(0.29, 6.78),
		Vector2(0.31, 6.86), Vector2(0.28, 6.92), Vector2(0.254, 11.76),
		Vector2(0.306, 11.80), Vector2(0.294, 11.91), Vector2(0.36, 12.00), Vector2(0.36, 12.13)]
	for j in 20:
		var a := Vector3.RIGHT.rotated(Vector3.UP, -TAU*j/20.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, -TAU*(j+1)/20.0)
		for k in range(1, profile.size()):
			var lo: Vector2 = profile[k-1]
			var hi: Vector2 = profile[k]
			var p := Vector3(x, lo.y, 0.76)
			var q := Vector3(x, hi.y, 0.76)
			_quad(plaster, STUCCO if k in [2, 7] else CHALK, p+a*lo.x, q+a*hi.x, q+b*hi.x, p+b*lo.x)

func _cornice() -> void:
	_band(0, 12.36, WIDTH, 0.18, 1.20, SILL)
	_band(0, 12.65, WIDTH, 0.48, 1.15, STUCCO)
	_band(0, 12.90, WIDTH, 0.098, 1.24, GROOVE)
	_band(0, 13.12, WIDTH, 0.39, 1.43, STUCCO)
	for i in 43:
		_band((i-21)*0.5, 13.29, 0.195, 0.15, 1.59, SILL)
	_band(0, 13.41, WIDTH, 0.14, 1.70, CHALK)
	_band(0, 13.57, WIDTH, 0.20, 1.56, SILL)
	_band(0, 13.72, WIDTH, 0.13, 1.72, CHALK)
	_parapet()

func _parapet() -> void:
	# The 2008 façade photo shows two unglazed openings with solid letters
	# between the sill and coping. Playtest proportions, not measured work.
	_roof_bar(-10.2, 10.2, 13.775, 13.94, 1.08, 1.64, SILL)
	_roof_bar(-10.2, 10.2, 14.57, 14.68, 1.30, 1.62, CHALK)
	_roof_bar(-10.2, -5.5, ROOF_FOOT, ROOF_HEAD, ROOF_BACK, ROOF_FRONT, STUCCO)
	_roof_bar(-1.0, 1.0, ROOF_FOOT, ROOF_HEAD, ROOF_BACK, ROOF_FRONT, STUCCO)
	_roof_bar(5.5, 10.2, ROOF_FOOT, ROOF_HEAD, ROOF_BACK, ROOF_FRONT, STUCCO)
	var words := ["REGAL", "THEATRE"]
	for i in words.size():
		var word: String = words[i]
		var slot: Vector2 = ROOF_SLOTS[i]
		var gap := 0.15
		var width := (slot.y - slot.x - 0.32 - (word.length() - 1) * gap) / word.length()
		for j in word.length():
			_roof_glyph(STENCIL[word[j]], slot.x + 0.16 + (width + gap) * j, width)

func _roof_bar(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, tint: Color) -> void:
	_box(plaster, tint, Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5,
		Vector3(x1 - x0, y1 - y0, z1 - z0))

func _roof_glyph(profiles: Array, x: float, width: float) -> void:
	var levels := PackedFloat32Array()
	var edges: Array[Vector4] = []
	for i in profiles.size():
		var loop := PackedVector2Array(profiles[i])
		var area := 0.0
		for j in loop.size():
			area += loop[j].cross(loop[(j + 1) % loop.size()])
		if (area > 0.0) != (i == 0):
			loop.reverse()
		for j in loop.size():
			var a := _roof_point(loop[j], x, width)
			var b := _roof_point(loop[(j + 1) % loop.size()], x, width)
			if not levels.has(a.y):
				levels.append(a.y)
			if a.y != b.y:
				edges.append(Vector4(a.x, a.y, b.x, b.y))
			_quad(plaster, SILL, Vector3(a.x, a.y, ROOF_FRONT), Vector3(a.x, a.y, ROOF_BACK),
				Vector3(b.x, b.y, ROOF_BACK), Vector3(b.x, b.y, ROOF_FRONT))

	# Between successive corner heights every contour edge is linear. Pair
	# crossings left to right to fill only stone, not counters/interstices.
	levels.sort()
	for i in range(1, levels.size()):
		var y0 := levels[i - 1]
		var y1 := levels[i]
		var hits: Array[Vector3] = []
		for edge in edges:
			if minf(edge.y, edge.w) > y0 or maxf(edge.y, edge.w) < y1:
				continue
			var left := lerpf(edge.x, edge.z, inverse_lerp(edge.y, edge.w, y0))
			var right := lerpf(edge.x, edge.z, inverse_lerp(edge.y, edge.w, y1))
			hits.append(Vector3((left + right) * 0.5, left, right))
		hits.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
		for j in range(0, hits.size(), 2):
			var a := Vector2(hits[j].y, y0)
			var b := Vector2(hits[j + 1].y, y0)
			var c := Vector2(hits[j + 1].z, y1)
			var d := Vector2(hits[j].z, y1)
			_roof_triangle(a, c, b, ROOF_FRONT)
			_roof_triangle(a, d, c, ROOF_FRONT)
			_roof_triangle(a, b, c, ROOF_BACK)
			_roof_triangle(a, c, d, ROOF_BACK)

func _roof_point(p: Vector2, x: float, width: float) -> Vector2:
	return Vector2(x + width * p.x, lerpf(ROOF_FOOT, ROOF_HEAD, p.y))

func _roof_triangle(a: Vector2, b: Vector2, c: Vector2, z: float) -> void:
	if absf((b - a).cross(c - a)) < 0.000001:
		return
	var outward := Vector3.BACK if z == ROOF_FRONT else Vector3.FORWARD
	plaster.set_normal(outward)
	plaster.set_tangent(Plane(Vector3.RIGHT, -outward.z))
	plaster.set_color(STUCCO.srgb_to_linear())
	for p: Vector2 in [a, b, c]:
		plaster.set_uv(Vector2(p.x, -p.y) / 2.4)
		plaster.add_vertex(Vector3(p.x, p.y, z))
