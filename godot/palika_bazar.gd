extends RefCounted
## A closed game exterior at Palika Bazar, not the Metro. Coordinates ©
## OpenStreetMap contributors, ODbL. Fit and sources: docs/palika-bazar.md.
const Border := preload("res://park_borders.gd")
const DOOR := Vector2(234.43, 15.68) # node/12098406066 v3, entrance=main
const FORK := Vector2(236.78, 7.71) # node/14262173255 v1, garden paths
const BOARD := "res://assets/palika-bazar.png"
const TERRACE := "222ed2a2231fb2e33343313f55d2d602a4051afd2891eb04f30345db665e3fc1"
const STONE := Color("fff8e9")
const SLATE := Color("5b5750")
const TRIM := Color("c4b098")
const IRON := Color("282d2c")
const STEEL := Color("b3b3aa")
const OXIDE := Color("843a2b")
const WIDTH := 8.48
const DEPTH := 3.64
const CAP := 3.42

var granite := SurfaceTool.new()
var red := SurfaceTool.new()
var paving := SurfaceTool.new()
var metal := SurfaceTool.new()
var board := SurfaceTool.new()
var sprays := Border.Sprig.new(12098406066)
var body: StaticBody3D

# Path metadata has lengths but no vertex coordinates. Bind solids only
# to the exact checked terrace export, never to a similar-looking path.
func install(street: Node3D, materials: Dictionary) -> void:
	if FileAccess.get_sha256("res://assets/connaught-place.json") != TERRACE:
		return
	var texture: Texture2D
	if ResourceLoader.exists(BOARD):
		texture = street.authored_texture(BOARD)
	elif FileAccess.file_exists(BOARD):
		# A source checkout may have imported the map before this addition.
		var raw := Image.load_from_file(BOARD)
		if raw != null:
			raw.generate_mipmaps()
			texture = ImageTexture.create_from_image(raw)
	if texture == null:
		return
	var front := Vector3(FORK.x - DOOR.x, 0, FORK.y - DOOR.y).normalized()
	body = StaticBody3D.new()
	body.name = "PalikaBazarExterior"
	body.transform = Transform3D(Basis(Vector3.UP.cross(front), Vector3.UP, front), Vector3(DOOR.x, 0, DOOR.y))
	var label := StandardMaterial3D.new()
	label.albedo_texture = texture
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.roughness = 0.43
	var hardware := StandardMaterial3D.new()
	hardware.vertex_color_use_as_albedo = true
	hardware.metallic = 0.43
	hardware.roughness = 0.39
	var leaves := StandardMaterial3D.new()
	leaves.vertex_color_use_as_albedo = true
	leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	var layers := [granite, red, paving, metal, sprays.surface, board]
	var finishes := [materials.get("concrete"), materials.get("sandstone"), materials.get("pavers"),
		hardware, leaves, label]
	for i in layers.size():
		if finishes[i] == null:
			var fallback := StandardMaterial3D.new()
			fallback.vertex_color_use_as_albedo = true
			finishes[i] = fallback
		if layers[i] != sprays.surface:
			layers[i].begin(Mesh.PRIMITIVE_TRIANGLES)
		layers[i].set_material(finishes[i])
	_shell()
	_apron()
	for s: float in [-1.0, 1.0]:
		_wing(s)
	for n in range(-1, 2):
		_lattice(n * 2.60)
	_fascia()
	var exterior := MeshInstance3D.new()
	exterior.name = "Frontage"
	exterior.mesh = ArrayMesh.new()
	for batch: SurfaceTool in layers:
		batch.index()
		batch.commit(exterior.mesh)
	body.add_child(exterior)
	street.add_child(body)

func _quad(batch: SurfaceTool, tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u := a.direction_to(b)
	var n := u.cross(d - a).normalized()
	var v := u.cross(n)
	batch.set_normal(n)
	batch.set_tangent(Plane(u, -1.0))
	batch.set_color(tint.srgb_to_linear())
	for p: Vector3 in [a, c, b, a, d, c]:
		batch.set_uv(Vector2(p.dot(u), p.dot(v)) / 2.4)
		batch.add_vertex(p)

func _box(batch: SurfaceTool, tint: Color, at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	for i in 3:
		var n := basis[i] * size[i] * 0.5
		var u := basis[(i+1)%3] * size[(i+1)%3] * 0.5
		var v := basis[(i+2)%3] * size[(i+2)%3] * 0.5
		for s: float in [-1.0, 1.0]:
			var p := at + n * s
			_quad(batch, tint, p-u*s-v, p+u*s-v, p+u*s+v, p-u*s+v)

func _solid(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var item := CollisionShape3D.new()
	item.position = at
	item.shape = shape
	body.add_child(item)

# The node marks the front of the grille. The unseen depth, side and rear
# cladding are fitted. No floor cut, scene change, lights or usable door.
func _shell() -> void:
	_solid(Vector3(0, CAP/2, -DEPTH/2), Vector3(WIDTH, CAP, DEPTH))
	_box(red, STONE, Vector3(0, 1.52, -1.93), Vector3(WIDTH, 3.04, 3.42))
	_box(granite, SLATE, Vector3(0, 0.18, -1.90), Vector3(8.52, 0.36, 3.54))
	_box(granite, STONE, Vector3(0, 2.39, -1.76), Vector3(8.61, 0.16, 3.92))
	_box(granite, TRIM, Vector3(0, 3.18, -1.90), Vector3(8.53, 0.33, 3.58))
	_box(metal, IRON, Vector3(0, CAP-0.04, -1.59), Vector3(8.73, 0.08, 4.30))
	for i in 13:
		var x := (i-6) * 0.641
		_box(granite, TRIM, Vector3(x, 1.36, -3.648), Vector3(0.607, 1.96, 0.07))
	for side: float in [-1.0, 1.0]:
		for i in 5:
			_box(granite, TRIM, Vector3(side*4.25, 1.34, -0.593-i*0.668), Vector3(0.103, 1.9, 0.634))
		# Recessed fluted piers with two stepped courses at the lintel.
		for x: float in [1.30*side, 3.90*side]:
			_box(granite, STONE, Vector3(x, 1.17, -0.126), Vector3(0.318, 2.34, 0.348))
			_box(granite, SLATE, Vector3(x, 0.177, -0.142), Vector3(0.36, 0.354, 0.484))
			_box(granite, TRIM, Vector3(x, 2.242, -0.103), Vector3(0.386, 0.11, 0.38))
			_box(granite, STONE, Vector3(x, 2.316, -0.095), Vector3(0.421, 0.061, 0.421))
			for j in 4:
				_box(granite, TRIM, Vector3(x+(j-1.5)*0.069, 1.271, 0.049), Vector3(0.021, 1.797, 0.016))

func _apron() -> void:
	# Keep the four original flat tread bands at the approach. This
	# landing meets the garden walk but does not extend to either fork.
	_box(paving, STONE, Vector3(0, 0.017, 3.34), Vector3(10.40, 0.052, 6.76))
	for s: float in [-1.0, 1.0]:
		_box(red, STONE, Vector3(s*5.26, 0.016, 3.34), Vector3(0.12, 0.052, 6.76))
		_box(granite, SLATE, Vector3(s*5.35, 0.016, 3.34), Vector3(0.06, 0.052, 6.76))
		_box(red, STONE, Vector3(s*3.22, 0.016, 6.83), Vector3(4.32, 0.052, 0.22))
	# Flat channel grille, not an extra step.
	_box(metal, IRON, Vector3(0, 0.042, 0.52), Vector3(7.77, 0.009, 0.21))
	for i in 97:
		_box(metal, SLATE, Vector3(0.08*(i-48), 0.049, 0.52), Vector3(0.041, 0.009, 0.195))

func _lattice(x: float) -> void:
	# Two painted cross straps span each moving-looking link; the
	# recessed dark backing and single solid footprint never open.
	_box(metal, IRON, Vector3(x, 1.18, -0.156), Vector3(2.32, 2.30, 0.15))
	for y: float in [0.112, 2.237]:
		_box(metal, OXIDE, Vector3(x, y, -0.051), Vector3(2.28, 0.123, 0.167))
	for s: float in [-1.0, 1.0]:
		_box(metal, OXIDE, Vector3(x+s*1.109, 1.175, -0.046), Vector3(0.062, 2.02, 0.16))
		for y: float in [0.51, 1.85]:
			_box(metal, STEEL, Vector3(x+s*1.103, y, 0.041), Vector3(0.045, 0.144, 0.048))
		_box(metal, IRON, Vector3(x+s*0.023, 1.176, 0.018), Vector3(0.043, 2.02, 0.068))
		_box(metal, STEEL, Vector3(x+s*0.082, 1.082, 0.059), Vector3(0.026, 0.256, 0.045))
		for dy: float in [-0.12, 0.12]:
			_box(metal, STEEL, Vector3(x+s*0.072, 1.082+dy, 0.038), Vector3(0.076, 0.024, 0.055))
	for i in 11:
		var joint := x + (i-5)*0.216
		_box(metal, STEEL, Vector3(joint, 1.176, -0.049), Vector3(0.021, 2.043, 0.032))
		if i == 10: continue
		for j in 5:
			for s: float in [-1.0, 1.0]:
				var dir := Vector2(0.216, s*0.406)
				var centre := Vector3(joint+0.108, 0.364+j*0.406, -0.012+s*0.008)
				_box(metal, STEEL, centre, Vector3(dir.length(), 0.026, 0.013), Basis(Vector3.BACK, dir.angle()))
			_box(metal, SLATE, Vector3(joint+0.108, 0.364+j*0.406, 0.007), Vector3(0.037, 0.037, 0.019))

# Turn each section of the pot rim and the lamp shade about a local axis.
func _turn(base: Vector3, batch: SurfaceTool, ink: Color, profile: Array) -> void:
	for i in 24:
		var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 24)
		var b := Vector3.RIGHT.rotated(Vector3.UP, (i+1) * TAU / 24)
		for j in profile.size() - 1:
			var lo: Vector2 = profile[j]
			var hi: Vector2 = profile[j+1]
			_quad(batch, ink, base+a*lo.x+Vector3.UP*lo.y, base+b*lo.x+Vector3.UP*lo.y,
				base+b*hi.x+Vector3.UP*hi.y, base+a*hi.x+Vector3.UP*hi.y)

func _wing(sign_x: float) -> void:
	var x := sign_x * 4.17
	_solid(Vector3(x, 0.34, 1.275), Vector3(0.72, 0.68, 2.55))
	_box(red, STONE, Vector3(x, 0.32, 1.17), Vector3(0.70, 0.64, 2.73))
	_box(granite, SLATE, Vector3(x, 0.093, 1.225), Vector3(0.72, 0.185, 2.65))
	_box(granite, STONE, Vector3(x, 0.661, 1.22), Vector3(0.76, 0.072, 2.70))
	for i in 5:
		_box(granite, TRIM, Vector3(x, 0.415, 0.29+i*0.49), Vector3(0.704, 0.416, 0.468))
	# Stone return, planter and leaves stay inside the footprint of each cheek.
	_box(granite, STONE, Vector3(x, 1.18, 0.123), Vector3(0.42, 1.12, 0.72))
	_box(granite, TRIM, Vector3(x, 1.16, 0.862), Vector3(0.43, 0.196, 1.394), Basis(Vector3.RIGHT, 0.73))
	_box(metal, IRON, Vector3(x, 1.26, 0.92), Vector3(0.443, 0.036, 1.447), Basis(Vector3.RIGHT, 0.73))
	# Two inset stone cheeks under the angled cap, within the same box.
	for side: float in [-1.0, 1.0]:
		var edge := x + side*0.182
		var a := Vector3(edge, 0.67, 0.46)
		var b := Vector3(edge, 0.67, 1.34)
		var c := Vector3(edge, 0.72, 1.34)
		var d := Vector3(edge, 1.51, 0.46)
		if side < 0:
			_quad(granite, STONE, a, b, c, d)
		else:
			_quad(granite, STONE, b, a, d, c)
	var pot := Vector3(x, 0.696, 2.08)
	_turn(pot, red, Color("ec8450"), [
		Vector2(0.168, 0), Vector2(0.181, 0.062), Vector2(0.227, 0.11),
		Vector2(0.298, 0.432), Vector2(0.322, 0.444), Vector2(0.324, 0.51),
		Vector2(0.274, 0.52), Vector2(0.272, 0.482)])
	_turn(pot, granite, Color("514135"), [Vector2(0.274, 0.485), Vector2(0.006, 0.485)])
	var root := pot + Vector3.UP*0.462
	var rng := sprays.rng
	for i in 19:
		var radial := Vector3.RIGHT.rotated(Vector3.UP, 2.40*i)
		var tip := root + radial*rng.randf_range(0.10, 0.236) + Vector3.UP*rng.randf_range(0.34, 0.71)
		sprays.stem(root, tip, 0.008)
		for j in 17:
			var start := root.lerp(tip, 0.25+j*0.046)
			var end := start + radial.rotated(Vector3.UP, j*2.40)*rng.randf_range(0.081, 0.131)
			end.y += rng.randf_range(-0.073, 0.088)
			var shade := Color("28482e").lerp(Color("9ba630"), rng.randf_range(0.08, 0.94))
			sprays.leaf(start, end, rng.randf_range(0.026, 0.046), shade.srgb_to_linear())
	# A pair of unlit period-style shades; neither emits a game light.
	var lamp := Vector3(sign_x*2.70, CAP, -1.24)
	_turn(lamp, metal, STEEL, [Vector2(0.145, 0), Vector2(0.125, 0.11), Vector2(0.045, 0.144),
		Vector2(0.042, 1.19), Vector2(0.122, 1.234)])
	_turn(lamp, granite, Color("ffefbd"), [Vector2(0.10, 1.228), Vector2(0.21, 1.30),
		Vector2(0.267, 1.40), Vector2(0.277, 1.48)])
	_turn(lamp, metal, IRON, [Vector2(0.255, 1.453), Vector2(0.312, 1.47),
		Vector2(0.312, 1.52), Vector2(0.274, 1.53), Vector2(0.240, 1.62),
		Vector2(0.157, 1.714), Vector2(0.046, 1.745), Vector2(0.003, 1.756)])

func _fascia() -> void:
	_box(metal, IRON, Vector3(0, 2.85, 0.106), Vector3(8.62, 1.076, 0.56))
	_box(metal, STEEL, Vector3(0, 2.85, 0.39), Vector3(8.58, 1.048, 0.084))
	_box(metal, TRIM, Vector3(0, 2.325, 0.194), Vector3(8.66, 0.041, 0.586))
	# One single-sided, depth-tested face, attached to the enamel surround.
	board.set_normal(Vector3.BACK)
	for i: int in [0, 1, 2, 0, 2, 3]:
		var uv := Vector2([0.,1.,1.,0.][i], [0.,0.,1.,1.][i])
		board.set_uv(uv)
		board.add_vertex(Vector3((uv.x-0.5)*8.53, 3.35-uv.y, 0.438))
