extends "res://palika_stone.gd"
## Original, closed visual proxy, not an entrance. Ground anchors
## © OpenStreetMap contributors, ODbL. See docs/jeevan-bharati.md.
const WEST := Vector3(122.75, 0.0, 176.44)
const EAST := Vector3(231.45, 0.0, 213.52)
const BRICK := Color("a45239")
const SHADE := Color("693932")
const GRIT := Color("b86647")
const STEEL := Color("687676")
const RIB := Color("bac1b9")
const DARK := Color("243137")
const BASE := 7.8
const TOP := 43.6
var stone := SurfaceTool.new()
var steel := SurfaceTool.new()
var glass := SurfaceTool.new()

func build(materials: Dictionary) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.metallic = 0.36
	paint.roughness = 0.56
	var glazing := paint.duplicate() as StandardMaterial3D
	glazing.roughness = 0.14
	glazing.metallic = 0.53
	for layer: SurfaceTool in [stone, steel, glass]:
		layer.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone.set_material(materials.get("sandstone", paint))
	steel.set_material(paint)
	glass.set_material(glazing)
	_plinth()
	# The footprint tapers towards the east. A gap between unequal
	# depths lets the skyline show through below the slatted crown.
	_wing(-52.0, -16.0, 13.0, 2.4)
	_wing(17.0, 52.0, 23.0, 3.5)
	_pergola()
	var detail := MeshInstance3D.new()
	var x := EAST.direction_to(WEST)
	detail.name = "JeevanBharati"
	detail.transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), (EAST + WEST)*0.5)
	detail.mesh = ArrayMesh.new()
	for layer: SurfaceTool in [stone, steel, glass]:
		layer.index()
		layer.commit(detail.mesh)
	return detail

func _plinth() -> void:
	_box(stone, SHADE, Vector3(0, 3.91, 0.11), Vector3(114.6, 7.82, 0.35))
	for level in 2:
		var y := 3.86 * level
		_box(steel, DARK, Vector3(0, y+1.98, 0.34), Vector3(111.8, 2.49, 0.16))
		_box(stone, GRIT, Vector3(0, y+3.45, 0.48), Vector3(114.6, 0.84, 0.87))
		for i in 29:
			_box(stone, BRICK, Vector3(3.97*(i-14), y+1.55, 0.54), Vector3(0.48, 3.05, 0.47))
	_box(stone, GRIT, Vector3(57.17, 3.9, -20.60), Vector3(0.86, 7.8, 41.68))

func _wing(lo: float, hi: float, depth: float, setback: float) -> void:
	var mid := (lo+hi)*0.5
	var width := hi-lo
	var height := TOP-BASE
	var y := BASE + height*0.5
	_box(stone, SHADE, Vector3(mid, y, -setback-depth*0.5), Vector3(width, height, depth))
	for x: float in [lo, hi]:
		_box(stone, BRICK, Vector3(x, y, -setback-depth*0.5), Vector3(1.6, height+0.2, depth+1.8))
		_box(stone, GRIT, Vector3(x, y, -setback+1.05), Vector3(1.95, height, 0.42))
		_box(stone, SHADE, Vector3(x, y, -setback-depth-0.88), Vector3(1.95, height, 0.51))
	# Six shallow folds in the curtain wall. No texture, room or window
	# contents. Cool and warm tints break up the bands of reflected sky.
	var bay := (width - 1.6)/6.0
	var pitch := height/10.0
	for i in 6:
		var a := Vector3(lo+0.8+i*bay, BASE, -setback+0.16+float(i%2)*0.75)
		var b := Vector3(a.x+bay, BASE, -setback+0.16+float((i+1)%2)*0.75)
		var axis := a.direction_to(b)
		var frame := Basis(axis, Vector3.UP, axis.cross(Vector3.UP))
		var reach := a.distance_to(b)
		for j in 11:
			var at := (a+b)*0.5 + Vector3.UP*(j*pitch)
			_box(steel, STEEL, at + frame.z*0.02, Vector3(reach+0.05, 0.19, 0.27), frame)
			if j == 10: continue
			for k in 3:
				var u := a.lerp(b, k/3.0) + Vector3.UP*(j*pitch)
				var v := u + (b-a)/3.0
				var tint := Color("304048").lerp(Color("8cabb7"), j/10.0)
				var shift := 0.027*sin(i*6.37+j*4.18+k*3.48) + 0.041*cos(i*2.64)
				_quad(glass, tint.lightened(shift), u, v, v+Vector3.UP*pitch, u+Vector3.UP*pitch)
		for k in 3:
			_box(steel, DARK, a.lerp(b,k/3.0)+Vector3.UP*(height*0.5), Vector3(0.18 if k==0 else 0.088, height, 0.27), frame)
	# Glazing down the exposed side, leaving deep masonry fins at both ends.
	for side: float in [-1.0, 1.0]:
		var x := mid + (width*0.5+0.84)*side
		var z := -setback-depth*0.5
		_box(glass, Color("405a65"), Vector3(x,y,z), Vector3(0.13,height-0.4,depth*0.67))
		for j in 11:
			_box(steel, STEEL, Vector3(x,BASE+j*pitch,z), Vector3(0.21,0.23,depth*0.69))
		for k in 7:
			_box(steel, DARK, Vector3(x, y, z+(k-3)*depth*0.11), Vector3(0.26,height,0.13))
	_box(stone, SHADE, Vector3(mid, TOP+0.4, -setback-depth*0.5), Vector3(width+1.74, 0.82, depth+1.9))

func _pergola() -> void:
	for x: float in [-48.08, 48.08]:
		_box(stone, BRICK, Vector3(x,26.56,-1.41), Vector3(2.42,37.54,3.04))
		_box(stone, GRIT, Vector3(x,26.56,0.29), Vector3(2.72,37.54,0.41))
	_box(stone, GRIT, Vector3(0,26.56,-0.44), Vector3(1.82,37.54,1.74))
	for z: float in [-0.14, -3.84, -7.54]:
		_box(steel, STEEL, Vector3(0,45.57,z), Vector3(98.0,0.98,0.68))
		_box(steel, RIB, Vector3(0,45.92,z), Vector3(98.0,0.18,0.88))
	for i in 61:
		_box(steel, RIB, Vector3((i-30)*1.62,46.48,-3.84), Vector3(0.42,0.89,9.56))
