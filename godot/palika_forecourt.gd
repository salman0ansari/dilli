extends "res://palika_stone.gd"
## Original closed kiosk silhouettes on two mapped retail outlines.
## Coordinate source © OpenStreetMap contributors (ODbL); these shapes and
## the correspondence to historical kiosks are estimates, not surveyed.
const Roofs := preload("res://palika_roofs.gd")
const RIMS := ["way/1306311527", "way/1306311529"]
const CHALK := Color("fff7e5")
const TEAK := Color("d29d66")
const ASH := Color("655149")
const SILL := Color("393835")
const ZINC := Color("425452")
const BONE := Color("dbc99e")
const RISE := 0.155
var wall := SurfaceTool.new()
var plinth := SurfaceTool.new()
var wood := SurfaceTool.new()
var metal := SurfaceTool.new()
var paint := SurfaceTool.new()
var frame := Transform3D.IDENTITY

func install(street: Node3D, exterior: Node3D, data: Dictionary, materials: Dictionary) -> void:
	# The market is itself bound to the exact terrace export. Other maps,
	# missing resources and unverified imports retain both stock towers.
	if not street.has_node("PalikaBazarExterior") or street.has_node("PalikaForecourt"): return
	var district := exterior.get_node_or_null("District") as MeshInstance3D
	if not district or district.global_transform != Transform3D.IDENTITY: return
	var plots := {}
	for building in data.get("buildings", []):
		if building.id not in RIMS: continue
		if building.height_basis != "estimated_unmeasured" or not is_equal_approx(building.height_m, 8.4) \
				or not building.holes.is_empty() or building.outer.size() != 4: return
		plots[building.id] = building.outer
	if plots.size() != 2: return
	# Only the existing hash-checked street may show the LIC skyline.
	# Missing or unrecognised imports keep the generic tower.
	var show_lic := street.has_node("CharkhaOverlook")
	var lowered := Roofs.fitted(district.mesh as ArrayMesh, show_lic)
	if not lowered: return
	var zinc := StandardMaterial3D.new()
	zinc.vertex_color_use_as_albedo = true
	zinc.metallic = 0.35
	zinc.roughness = 0.47
	var enamel := StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.roughness = 0.81
	enamel.metallic = 0.06
	enamel.metallic_specular = 0.16
	var finishes := [materials.get("concrete"), materials.get("sandstone"), materials.get("timber"), zinc, enamel]
	var batches := [wall, plinth, wood, metal, paint]
	for i in batches.size():
		var m: Material = finishes[i]
		if not m: m = enamel
		batches[i].begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[i].set_material(m)
	for i in RIMS.size():
		var ring := PackedVector3Array()
		for p in plots[RIMS[i]]: ring.append(Vector3(p[0], 0, p[1]))
		_kiosk(ring, i == 0)
	var details := MeshInstance3D.new()
	details.name = "PalikaForecourt"
	details.mesh = ArrayMesh.new()
	for layer: SurfaceTool in batches:
		layer.index()
		layer.commit(details.mesh)
	# Both mesh copies and the fitted art are complete before touching the
	# scene. The stock resource and all existing StaticBody3Ds stay intact.
	var skyline: MeshInstance3D
	if show_lic:
		skyline = preload("res://jeevan_bharati.gd").new().build(materials)
	district.mesh = lowered
	if skyline != null: street.add_child(skyline)
	street.add_child(details)

func _part(layer: SurfaceTool, tint: Color, at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	_box(layer, tint, frame * at, size, frame.basis * basis)

func _edge(a: Vector3, b: Vector3) -> float:
	var u := a.direction_to(b)
	frame = Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), (a+b)*0.5)
	return a.distance_to(b)

func _kiosk(points: PackedVector3Array, east: bool) -> void:
	var finish := Color("22736e") if east else Color("884631")
	for i in 4:
		var width := _edge(points[i], points[(i+1)%4])
		# Base, recessed stone courses and upright corner trims. Project
		# at most 88 mm below head height, inside the existing 180 mm ring.
		_part(wall, SILL, Vector3(0,0.104,-0.012), Vector3(width+0.08,0.208,0.124))
		_part(plinth, CHALK, Vector3(0,0.527,-0.014), Vector3(width,0.68,0.066))
		for j in 6:
			var x := width*((j+0.5)/6.0-0.5)
			_part(plinth, BONE, Vector3(x,0.531,-0.045), Vector3(width/6-0.012,0.588,0.021))
		_part(wall, CHALK, Vector3(0,0.89,-0.037), Vector3(width+0.08,0.09,0.095))
		_part(wall, CHALK, Vector3(0,1.704,-0.008), Vector3(width+0.01,1.54,0.052))
		for side: float in [-1.0,1.0]:
			_part(metal, ZINC, Vector3(side*(width/2-0.037),1.68,-0.037), Vector3(0.14,1.49,0.047))
		_part(wood, TEAK, Vector3(0,2.40,-0.03), Vector3(width+0.14,0.15,0.105))
		if i == 0:
			_shutter(width-0.56,finish)
		elif i == 2:
			_rear(width)
		else:
			_screen(width-0.46,finish)
	var front := _edge(points[0], points[1])
	var depth := (points[0].distance_to(points[3])+points[1].distance_to(points[2]))*0.5
	_roof(front,depth,finish)

func _shutter(span: float, colour: Color) -> void:
	_part(metal, SILL, Vector3(0,1.65,-0.043),Vector3(span+0.17,1.45,0.025))
	for j in 22:
		var tone := colour.lightened(0.025*(j%3))
		_part(paint, tone, Vector3(0,1.017+j*0.058,-0.056),Vector3(span,0.057,0.018),Basis(Vector3.RIGHT,-0.17))
		_part(paint, colour.darkened(0.2),Vector3(0,0.994+j*0.058,-0.065),Vector3(span,0.011,0.009))
	for side: float in [-1.0,1.0]:
		_part(metal, BONE,Vector3(side*(span*0.5+0.022),1.646,-0.062),Vector3(0.061,1.351,0.046))
		_part(metal, SILL,Vector3(side*0.663,1.052,-0.073),Vector3(0.182,0.048,0.026))
		_part(metal, BONE,Vector3(side*0.663,1.054,-0.085),Vector3(0.111,0.012,0.006))
	_part(metal, ZINC,Vector3(0,0.966,-0.058),Vector3(span,0.064,0.041))
	_part(metal, colour,Vector3(0,2.321,-0.073),Vector3(span+0.22,0.139,0.18))

# A perforated terracotta screen over a dark, closed return wall.
func _screen(span: float, colour: Color) -> void:
	_part(metal, SILL, Vector3(0,1.65,-0.041),Vector3(span,1.233,0.028))
	var n := floori(span/0.242)
	var pitch := (span-0.10)/n
	for k in n+1:
		var x := (k-n*0.5)*pitch
		_part(wood, TEAK,Vector3(x,1.65,-0.065),Vector3(0.026,1.166,0.032))
	for j in 6:
		_part(wood, TEAK,Vector3(0,1.08+j*0.228,-0.065),Vector3(span-0.076,0.026,0.032))
	for j in 5:
		for k in n:
			var x := (k+0.5-n*0.5)*pitch
			var y := 1.194 + j*0.228
			var tone := BONE if (k+j)%2 == 0 else TEAK
			for i in 4:
				var a := i*PI/2 + PI/4
				var mid := Vector3(x+cos(a)*pitch*0.25, y+sin(a)*0.057,-0.064)
				var bar := Vector2(pitch*0.5,-0.114 if i%2==0 else 0.114)
				_part(plinth, tone, mid, Vector3(bar.length(),0.031,0.028),Basis(Vector3.BACK,bar.angle()))
	for side: float in [-1.0,1.0]:
		_part(metal,colour,Vector3(side*(span/2-0.03),1.65,-0.065),Vector3(0.068,1.239,0.044))

func _rear(width: float) -> void:
	for i in 4:
		var x := (i-1.5)*(width-0.43)/4
		_part(wall, BONE, Vector3(x,1.421,-0.047), Vector3((width-0.48)/4,0.869,0.03))
	_part(metal, SILL, Vector3(0,2.08,-0.049),Vector3(width-0.43,0.36,0.025))
	for i in 7:
		_part(metal, ZINC,Vector3(0,1.942+i*0.046,-0.066),Vector3(width-0.49,0.037,0.035),Basis(Vector3.RIGHT,-0.24))

func _roof(width: float, depth: float, colour: Color) -> void:
	var slope := Basis(Vector3.RIGHT,atan(RISE))
	var centre := depth*0.5-0.186
	var pitch := sqrt(1.0 + RISE*RISE)
	var run := (depth+0.866)*pitch
	var top := Vector3(0,3.21-RISE*centre,centre)
	_part(wood,TEAK, top, Vector3(width+0.60,0.126,run),slope)
	_part(metal,ZINC,top+slope.y*0.059,Vector3(width+0.642,0.041,run+0.047),slope)
	for i in 13:
		var dx := (width+0.57)*(i-6)/12
		_part(metal,ZINC,top+slope.y*0.09+Vector3.RIGHT*dx,Vector3(0.021,0.034,run),slope)
	for s: float in [-1.0,1.0]:
		_part(metal,colour,top+slope.z*s*(run*0.5),Vector3(width+0.64,0.14,0.024),slope)
		_part(metal,BONE,top+slope.z*s*(run*0.5+0.016)+slope.y*0.036,Vector3(width+0.64,0.022,0.024),slope)
		# Sloped side fills are estimates, not extrapolated building levels.
		var at := width*0.5*s
		var a := frame*Vector3(at,2.428,0)
		var b := frame*Vector3(at,2.428,depth)
		var c := frame*Vector3(at,3.19-RISE*depth,depth)
		var d := frame*Vector3(at,3.19,0)
		if s < 0: _quad(wall,CHALK,a,b,c,d)
		else: _quad(wall,CHALK,b,a,d,c)
		_part(wood,TEAK,top+Vector3.RIGHT*at-slope.y*0.115,Vector3(0.126,0.138,run-0.148),slope)
		_part(metal,ZINC,top+Vector3.RIGHT*s*(width*0.5+0.31),Vector3(0.036,0.16,run),slope)
		for j in 4:
			var z := 0.12+j*(depth-0.24)/3
			var h := 0.71-RISE*z
			_part(wood,TEAK,Vector3(at,2.44+h*0.5,z),Vector3(0.075,h,0.083))
	var back := 3.19-RISE*depth
	_part(wall,CHALK,Vector3(0,(back+2.43)*0.5,depth-0.021),Vector3(width,back-2.43,0.052))
	_part(metal,SILL,Vector3(0,2.804,0.016),Vector3(width,0.729,0.058))
	for j in 9:
		_part(wood,TEAK,Vector3(0,2.51+j*0.071,-0.036),Vector3(width-0.044,0.044,0.088),Basis(Vector3.RIGHT,0.18))
	for j in 5:
		var dx := (width-0.127)*(j-2)/4
		_part(wood,ASH,Vector3(dx,2.795,-0.084),Vector3(0.079,0.68,0.057))
		_part(wood,TEAK,Vector3(dx,3.143,-0.243),Vector3(0.085,0.111,0.63),slope)
		_part(metal,ZINC,Vector3(dx,2.871,-0.282),Vector3(0.057,0.068,0.693),Basis(Vector3.RIGHT,0.89))
