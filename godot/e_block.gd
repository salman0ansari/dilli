extends RefCounted
## A fitted surface turn between two *separate* mapped walks. No change to
## collision, navigation, player state or access. © OpenStreetMap contributors
## (ODbL); see docs/e-block.md for the precise gap and source boundary.
const RADIAL := Vector2(445.51, -219.15) # way/1236747413, south end
const TURN := Vector2(441.72, -214.84) # way/1551307293, middle vertex
const JOIN := Vector2(442.93, -212.35) # ways 1551307293 and 1551307292
const PATH := [
	Vector2(440.95, -227.37), RADIAL, TURN, JOIN, Vector2(446.58, -202.73),
	Vector2(449.11, -192.15), Vector2(451.26, -177.61), Vector2(451.50, -164.15)
]
const RIM := [Vector2(443.63, -215.07), Vector2(446.91, -216.85)]
const TREES := {
	"node/14103530247": Vector2(446.90, -220.41),
	"node/14103537551": Vector2(440.24, -212.45),
	"node/14103557553": Vector2(445.75, -202.86)
}
const LENGTHS := {
	"way/1236278172": 195.859, "way/1236747413": 27.797,
	"way/1551307292": 54.895, "way/1551307293": 16.119, "way/24577483": 197.183
}
const IVORY := Color("fff9ea")
const SLATE := Color("464b48")
const BRONZE := Color("987b50")
const IRON := Color("333936")
const HEIGHT := 0.080
var stone := SurfaceTool.new()
var pavers := SurfaceTool.new()
var red := SurfaceTool.new()
var grille := SurfaceTool.new()
var frame := Transform3D.IDENTITY

static func _near(pair: Variant, at: Vector2) -> bool:
	return pair is Array and pair.size() == 2 and pair[0] is float and pair[1] is float \
		and Vector2(pair[0], pair[1]).distance_to(at) < 0.01

# Reject a moved end bay, other map revisions or any export that promotes
# the lower link. A relative layer does not establish a public surface path.
static func fits(data: Dictionary) -> bool:
	if data.get("axis") != "X east, Y up, Z south" or data.get("origin") != [77.2167, 28.6314]:
		return false
	if not data.get("features") is Array or not data.get("tree_sites") is Array:
		return false
	var seen := {}
	for f in data.features:
		if not f is Dictionary: return false
		var id: Variant = f.get("id")
		if LENGTHS.has(id):
			var width := 6.50 if id == "way/24577483" else 2.05
			if f.get("status") != "mapped" or not f.get("source") is String \
					or not f.source.contains("2026-12-12T23:06:34Z") or f.get("painted_crossing") != false \
					or not f.get("width_m") is float or not is_equal_approx(f.width_m, width) \
					or not f.get("length_m") is float or absf(f.length_m - LENGTHS[id]) > 0.002:
				return false
		elif id == "way/1487225954":
			if f.get("status") != "omitted" or f.get("reason") != "not_public_surface":
				return false
		elif id == "relation/16792966":
			var roof: Variant = f.get("roof_outline")
			if not roof is Array or roof.size() < 18 or not _near(roof[16], RIM[0]) or not _near(roof[17], RIM[1]):
				return false
			if f.get("facade") != "estimated_colonnade" or not f.get("fitting") is Dictionary \
					or f.fitting.get("columns") != 61 or not f.fitting.get("soffit_m") is float \
					or not is_equal_approx(f.fitting.soffit_m, 4.42):
				return false
		else:
			continue
		if seen.has(id): return false
		seen[id] = true
	if seen.size() != LENGTHS.size() + 2: return false
	for site in data.tree_sites:
		if not site is Dictionary: return false
		var id: Variant = site.get("source_id")
		if TREES.has(id) and site.get("placement") == "mapped_point" and _near(site.get("at"), TREES[id]):
			seen[id] = true
	return seen.size() == LENGTHS.size() + 2 + TREES.size()

func install(street: Node3D, data: Dictionary, materials: Dictionary) -> void:
	if not fits(data): return
	var node := MeshInstance3D.new()
	node.name = "EBlockWalk"
	node.mesh = ArrayMesh.new()
	var batches := [stone, pavers, red, grille]
	var keys := ["concrete", "pavers", "sandstone", "hardware"]
	for i in batches.size():
		var finish: Material = materials.get(keys[i])
		if finish == null:
			var fallback := StandardMaterial3D.new()
			fallback.vertex_color_use_as_albedo = true
			if batches[i] == grille:
				fallback.metallic = 0.47
				fallback.roughness = 0.48
			finish = fallback
		batches[i].begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[i].set_material(finish)
	_paving()
	for at: Vector2 in TREES.values():
		_tree_well(at)
	_end_bay(node)
	for batch: SurfaceTool in batches:
		batch.index()
		batch.commit(node.mesh)
	street.add_child(node)

func _quad(layer: SurfaceTool, color: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u := a.direction_to(b)
	var n := u.cross(d - a).normalized()
	var v := u.cross(n)
	layer.set_normal(frame.basis * n)
	layer.set_tangent(Plane(frame.basis * u, -1.0))
	layer.set_color(color.srgb_to_linear())
	for p: Vector3 in [a, c, b, a, d, c]:
		layer.set_uv(Vector2(u.dot(p), v.dot(p)) / 2.4)
		layer.add_vertex(frame * p)

func _ground(at: Vector2, y := HEIGHT) -> Vector3:
	return Vector3(at.x, y, at.y)

# Each neighbouring pair shares one mitred section. The two outside faces
# drop to the old ground; the physics floor and player capsule stay put.
func _cross_section(i: int) -> Vector2:
	var incoming: Vector2 = PATH[maxi(i - 1, 0)].direction_to(PATH[i])
	var outgoing: Vector2 = PATH[i].direction_to(PATH[mini(i + 1, PATH.size() - 1)])
	var tangent := (incoming + outgoing).normalized()
	return Vector2(tangent.y, -tangent.x) / maxf(tangent.dot(incoming), tangent.dot(outgoing))

func _paving() -> void:
	var edges := [-0.92, -0.82, -0.765, 0.765, 0.82, 0.92]
	var bands := [red, stone, pavers, stone, red]
	var colors := [IVORY, SLATE, Color("eadfcb"), SLATE, IVORY]
	for i in PATH.size() - 1:
		var a: Vector2 = PATH[i]
		var b: Vector2 = PATH[i + 1]
		var u := _cross_section(i)
		var v := _cross_section(i + 1)
		for k in bands.size():
			var p := _ground(a + u * edges[k])
			var q := _ground(b + v * edges[k])
			var r := _ground(b + v * edges[k + 1])
			var s := _ground(a + u * edges[k + 1])
			_quad(bands[k], colors[k], p, q, r, s)
			if k == 0: _skirt(q, p)
			if k == bands.size() - 1: _skirt(s, r)
			if i == 0: _skirt(p, s)
			if i == PATH.size() - 2: _skirt(r, q)
	# Two stone roundels at the direction changes, both off the roadway.
	for elbow: Vector2 in [RADIAL, TURN]:
		var at := _ground(elbow, HEIGHT + 0.004)
		_ring(stone, SLATE, at, 0.53, 0.616)
		_ring(stone, IVORY, at, 0.48, 0.53)
		_ring(red, IVORY, at, 0.434, 0.48)
		for i in 8:
			var x := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0)
			var z := x.cross(Vector3.UP)
			var base := at + x * 0.211
			_quad(stone, SLATE, at + x * 0.12, base + z * 0.083, at + x * 0.413, base - z * 0.083)
		_ring(red, IVORY, at, 0.046, 0.11)

func _skirt(a: Vector3, b: Vector3) -> void:
	_quad(stone, SLATE, a, b, b - Vector3.UP * 0.10, a - Vector3.UP * 0.10)

func _ring(layer: SurfaceTool, color: Color, at: Vector3, inner: float, outer: float) -> void:
	for i in 48:
		var u := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 48.0)
		var v := Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / 48.0)
		_quad(layer, color, at + u * inner, at + u * outer, at + v * outer, at + v * inner)

# Three existing trees are pivots along this walk. Flush radial grilles
# surround the trunks without introducing another decorative obstacle.
func _tree_well(point: Vector2) -> void:
	var at := _ground(point, 0.087)
	_ring(stone, Color("55473c"), at, 0.04, 0.42)
	_ring(grille, IRON, at, 0.42, 0.48)
	_ring(grille, IRON, at, 0.72, 0.76)
	_ring(stone, SLATE, at, 0.76, 0.83)
	_ring(stone, Color("241e1c"), at - Vector3.UP * 0.003, 0.48, 0.72)
	for i in 48:
		var x := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 48.0)
		var z := x.cross(Vector3.UP) * 0.017
		var next := x.rotated(Vector3.UP, TAU / 48.0)
		_skirt(at + next * 0.83, at + x * 0.83)
		_quad(grille, Color("5b625c"), at + x * 0.48 + z, at + x * 0.72 + z,
			at + x * 0.72 - z, at + x * 0.48 - z)

func _block(layer: SurfaceTool, color: Color, at: Vector3, size: Vector3) -> void:
	for i in 3:
		var n := Vector3.ZERO
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		n[i] = size[i] * 0.5
		u[(i + 1) % 3] = size[(i + 1) % 3] * 0.5
		v[(i + 2) % 3] = size[(i + 2) % 3] * 0.5
		for s: float in [-1.0, 1.0]:
			var p := at + s * n
			_quad(layer, color, p - u * s - v, p + u * s - v, p + u * s + v, p - u * s + v)

# The narrow existing end face above the arcade. The round ventilator
# is a solid decorative relief, not glass or a newly modelled opening.
func _end_bay(node: MeshInstance3D) -> void:
	var outside := _ground(RIM[0], 0)
	var inside := _ground(RIM[1], 0)
	var x := inside.direction_to(outside)
	frame = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), inside.lerp(outside, 0.5))
	var width := inside.distance_to(outside)
	for y: float in [4.50, 5.40, 8.94]:
		_block(stone, IVORY, Vector3(0, y, 0.051), Vector3(width, 0.118, 0.23))
		_block(stone, Color("c2b59f"), Vector3(0, y + 0.085, 0.05), Vector3(width, 0.052, 0.14))
	_block(grille, Color("203c3b"), Vector3(0, 4.98, 0.046), Vector3(2.69, 0.612, 0.108))
	for s: float in [-1.0, 1.0]:
		_block(grille, BRONZE, Vector3(0, 4.98 + s * 0.266, 0.103), Vector3(2.618, 0.018, 0.016))
		_block(grille, BRONZE, Vector3(s * 1.30, 4.98, 0.103), Vector3(0.018, 0.52, 0.016))
		_block(stone, IVORY, Vector3(s * 1.67, 7.20, 0.033), Vector3(0.24, 3.36, 0.14))
	var text := Label3D.new()
	text.transform = frame.translated_local(Vector3(0, 4.98, 0.115))
	text.shaded = true
	text.double_sided = false
	text.outline_size = 0
	text.modulate = Color("f8ebcd")
	text.font_size = 128
	text.pixel_size = 0.439 / 128.0
	text.text = "E  B L O C K"
	text.visibility_range_end = 64
	node.add_child(text)
	var wall := frame
	frame = wall.translated_local(Vector3(0, 7.16, 0.04)).rotated_local(Vector3.RIGHT, PI * 0.5)
	_ring(grille, Color("1d2a2a"), Vector3.ZERO, 0.032, 0.721)
	_ring(stone, Color("c2b59f"), Vector3.UP * 0.026, 0.701, 0.774)
	_ring(stone, IVORY, Vector3.UP * 0.048, 0.767, 0.912)
	_ring(stone, SLATE, Vector3.UP * 0.036, 0.906, 0.945)
	_ring(grille, BRONZE, Vector3.UP * 0.031, 0.229, 0.267)
	_ring(grille, BRONZE, Vector3.UP * 0.029, 0.018, 0.075)
	for i in 16:
		var u := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0)
		var v := u.cross(Vector3.UP) * 0.014
		var a := u * 0.06 + Vector3.UP * 0.023
		var b := u * 0.728 + Vector3.UP * 0.023
		_quad(grille, Color("bbb099"), a + v, b + v, b - v, a - v)
	frame = Transform3D.IDENTITY
