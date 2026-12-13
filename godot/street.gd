extends Node3D
## Render checkpoint, not a second simulation. The Rust game remains the
## authority for economy and save files; this runner only verifies visual and
## walking fidelity. It does not use any account, network, or other service.

const MissionWalk = preload("res://mission_walk.gd")
const Shopfront = preload("res://shaders/shopfront.gdshader")
const StreetTrees = preload("res://trees.gd")
const ParkedCars = preload("res://parked.gd")

var missions: Node3D
var pocket_map: Control
var mapped_data: Dictionary = {}
var camera: Camera3D
var walker: CharacterBody3D
var footsteps: AudioStreamPlayer
var captured: bool = false
var pitch: float = 0.0
var scene_name: String = "MATERIAL TEST — not a mapped Delhi block"
var surfaces: Dictionary = {}
var mapped_surfaces: Dictionary = {}
var display_glass := ShaderMaterial.new()
var estimated_landscaping := false
var illustrative_parking := false
var illustrative_sky := false
var illustrative_walker := false
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 4500
	var user_args := OS.get_cmdline_user_args()
	if user_args.has("--msaa4"):
		var view := get_viewport()
		view.use_taa = false
		view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		view.msaa_3d = Viewport.MSAA_4X
		print("DILLI_MSAA_4X_REQUESTED")
	light_street(user_args.has("--illustrative-sky"))
	make_materials()
	if ResourceLoader.exists("res://assets/connaught-place.glb") and FileAccess.file_exists("res://assets/connaught-place.json"):
		var packed := load("res://assets/connaught-place.glb") as PackedScene
		if packed != null:
			var exposed := packed.instantiate() as Node3D
			add_child(exposed)
			if user_args.has("--illustrative-glazing"):
				# Load once, only on request. The display glass has its own shader.
				var panes := load("res://shaders/upper_glass.gdshader") as Shader
				if panes != null:
					var glazing := ShaderMaterial.new()
					glazing.shader = panes
					mapped_surfaces["glass"] = glazing
					print("DILLI_ILLUSTRATIVE_GLAZING")
			var data_value = JSON.parse_string(FileAccess.get_file_as_string("res://assets/connaught-place.json"))
			if data_value is Dictionary:
				mapped_data = data_value
				bind_exterior(data_value)
				preload("res://arcade_exits.gd").install(self, data_value)
				preload("res://a_block.gd").new().install(self, data_value, mapped_surfaces)
				preload("res://central_park_theatre.gd").new().install(self, data_value, mapped_surfaces)
				preload("res://d_block.gd").new().install(self, data_value, mapped_surfaces)
				preload("res://e_block.gd").new().install(self, data_value, mapped_surfaces)
				preload("res://e_block_return.gd").new().mount(self, data_value, mapped_surfaces)
				preload("res://f_block.gd").new().install(self, data_value, mapped_surfaces)
				preload("res://palika_bazar.gd").new().install(self, mapped_surfaces)
				preload("res://palika_forecourt.gd").new().install(self, exposed, data_value, mapped_surfaces)
				scene_name = "CONNAUGHT PLACE / B BLOCK"
				if data_value.get("anchors") is Dictionary:
					scene_name = "CONNAUGHT PLACE / PUBLIC EXTERIOR"
				bind_trees(data_value)
				bind_parked_cars(data_value)
				var start := Vector3(float(data_value.camera[0]), 0.035, float(data_value.camera[2]))
				start_walker(start)
				var seek := Vector3(float(data_value.target[0]), float(data_value.target[1]), float(data_value.target[2]))
				walker.look_at(Vector3(seek.x, start.y, seek.z), Vector3.UP)
				var offset := seek - camera.global_position
				pitch = atan2(offset.y, Vector2(offset.x, offset.z).length())
				camera.rotation.x = pitch
				print("DILLI_MAPPED_EXTERIOR ", data_value.name)
			else:
				start_walker(Vector3(42.8, 0.08, 55.25))
			remap_surfaces(exposed)
			if user_args.has("--late-afternoon") and not mapped_data.is_empty():
				load("res://late_afternoon.gd").install(self, exposed, display_glass)
		else:
			build_fallback_street()
			start_walker(Vector3(42.8, 0.08, 55.25))
	else:
		build_fallback_street()
		start_walker(Vector3(42.8, 0.08, 55.25))

	# A visual-only developer preview. No model, script or route load by default.
	if user_args.has("--illustrative-walker") and not mapped_data.is_empty():
		var extra := load("res://background_walk.gd").new() as Node3D
		if extra.prepare():
			add_child(extra)
			illustrative_walker = true
		else:
			extra.free()

	var hud := show_credit()
	if not mapped_data.is_empty():
		missions = MissionWalk.new()
		add_child(missions)
		missions.attach(mapped_data, walker, hud)
		if user_args.has("--footsteps"):
			footsteps = load("res://footsteps.gd").new() as AudioStreamPlayer
			add_child(footsteps)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	print("DILLI_RENDER_READY")

func show_credit() -> CanvasLayer:
	var hud := CanvasLayer.new()
	var label := Label.new()
	label.name = "PlaceCaption"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color(0.03,0.03,0.03,0.94))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.text = scene_name
	if scene_name.begins_with("CONNAUGHT"):
		label.text += " / © OpenStreetMap contributors"
		if estimated_landscaping:
			label.text += " / illustrative planting"
		if illustrative_parking:
			label.text += " / illustrative parked cars"
		if illustrative_sky:
			label.text += " / illustrative sky"
		if mapped_surfaces.has("glass"):
			label.text += " / illustrative glazing"
		if illustrative_walker:
			label.text += " / illustrative pedestrian"
	hud.add_child(label)
	add_child(hud)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = 14.0
	label.offset_right = -14.0
	label.offset_top = 14.0
	label.offset_bottom = 14.0
	# Preserve the desktop caption verbatim. Stack the source credit once
	# and list all active illustrative features together on small screens.
	var parts := label.text.split(" / illustrative ")
	var compact := parts[0].replace(" / ©", "\n©")
	if parts.size() > 1:
		compact += "\nIllustrative: " + ", ".join(parts.slice(1))
	var resize_caption := _fit_caption.bind(label, label.text, compact)
	label.resized.connect(resize_caption)
	resize_caption.call()
	return hud

func _fit_caption(label: Label, wide: String, compact: String) -> void:
	var target := compact if label.size.x < 540.0 else wide
	if label.text != target:
		label.text = target

func light_street(use_illustrative_sky := false) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sk := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.26, 0.49, 0.68)
	sky_mat.sky_horizon_color = Color(0.79, 0.82, 0.84)
	sky_mat.ground_bottom_color = Color(0.22, 0.23, 0.24)
	sky_mat.ground_horizon_color = Color(0.76, 0.79, 0.80)
	sk.sky_material = sky_mat
	env.sky = sk
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.75
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.5
	env.fog_enabled = true
	env.fog_light_color = Color(0.79, 0.80, 0.80)
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.30
	if OS.get_cmdline_user_args().has("--clear-day"):
		# Keep the covered arcade clear at arm's length, then ease into
		# the same horizon haze across the ring. No screen-space grade.
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 6.0
		env.fog_depth_end = 375.0
		env.fog_depth_curve = 1.30
		env.fog_density = 1.0
		print("DILLI_CLEAR_DAY")
	var environment := WorldEnvironment.new()
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -32.0, 0.0)
	sun.light_color = Color(1.00, 0.90, 0.73)
	sun.light_energy = 1.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 105.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.20
	sun.directional_shadow_split_3 = 0.55
	sun.shadow_blur = 1.3
	add_child(sun)
	if use_illustrative_sky:
		var sky_shader := load("res://shaders/delhi_sky.gdshader") as Shader
		if sky_shader != null:
			var afternoon := ShaderMaterial.new()
			afternoon.shader = sky_shader
			afternoon.set_shader_parameter("toward_sun", sun.global_basis.z.normalized())
			var static_sky := Sky.new()
			static_sky.process_mode = Sky.PROCESS_MODE_QUALITY
			static_sky.radiance_size = Sky.RADIANCE_SIZE_256
			static_sky.sky_material = afternoon
			env.sky = static_sky
			illustrative_sky = true
			print("DILLI_ILLUSTRATIVE_SKY")

func material(tint: Color, roughness: float, asset: String = "", repeat_scale: float = 1.0) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = tint
	out.roughness = roughness
	if not asset.is_empty():
		var prefix := "res://assets/surfaces/" + asset
		if ResourceLoader.exists(prefix + "_albedo.jpg"):
			out.albedo_texture = load(prefix + "_albedo.jpg") as Texture2D
		if ResourceLoader.exists(prefix + "_normal.jpg"):
			out.normal_enabled = true
			out.normal_texture = load(prefix + "_normal.jpg") as Texture2D
			out.normal_scale = 0.82
		if ResourceLoader.exists(prefix + "_rough.jpg"):
			out.roughness_texture = load(prefix + "_rough.jpg") as Texture2D
		out.uv1_triplanar = true
		out.uv1_scale = Vector3.ONE * repeat_scale
	return out

func authored_texture(path: String, normal_map: bool = false) -> Texture2D:
	var imported := load(path) as Texture2D
	if imported == null:
		return null
	var image := imported.get_image()
	if image == null or image.has_mipmaps():
		return imported
	if image.is_compressed() and image.decompress() != OK:
		return imported
	# Godot initially imports procedural PNGs without mips. Keep distant
	# detail stable and renormalize average normals, not n-channel colors.
	if image.generate_mipmaps(normal_map) != OK:
		return imported
	return ImageTexture.create_from_image(image)

func make_materials() -> void:
	display_glass.shader = Shopfront
	surfaces.asphalt = material(Color(0.70,0.70,0.70), 0.93, "asphalt", 0.21)
	surfaces.plaster = material(Color(0.93,0.78,0.60), 0.83, "plaster", 0.65)
	surfaces.plaster_teal = material(Color(0.55,0.67,0.64), 0.83, "plaster", 0.60)
	surfaces.wall_cream = material(Color(0.69,0.66,0.59), 0.91, "plaster", 0.85)
	surfaces.brick = material(Color(0.78,0.64,0.54), 0.95, "brick", 0.67)
	surfaces.concrete = material(Color(0.62,0.62,0.60), 0.92, "plaster", 0.92)
	surfaces.shutter = material(Color(0.29,0.35,0.35), 0.67)
	surfaces.dark_metal = material(Color(0.19,0.20,0.19), 0.68)
	surfaces.door_glass = material(Color(0.18,0.27,0.29), 0.23)
	surfaces.paint = material(Color(0.73,0.66,0.52), 0.92)
	surfaces.coral = material(Color(0.55,0.22,0.18), 0.81, "plaster", 0.81)
	surfaces.foliage = material(Color(0.27,0.41,0.25), 0.93)
	for key in ["asphalt", "plaster", "brick", "shutter", "concrete", "pavers", "sandstone", "timber", "grass"]:
		var prefix: String = "res://assets/generated/" + str(key)
		if ResourceLoader.exists(prefix + "_albedo.png") and ResourceLoader.exists(prefix + "_orm.png"):
			var baked := ORMMaterial3D.new()
			baked.albedo_texture = authored_texture(prefix + "_albedo.png")
			baked.orm_texture = authored_texture(prefix + "_orm.png")
			baked.ao_enabled = true
			baked.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if ResourceLoader.exists(prefix + "_normal.png"):
				baked.normal_enabled = true
				baked.normal_texture = authored_texture(prefix + "_normal.png", true)
			baked.vertex_color_use_as_albedo = true
			mapped_surfaces[key] = baked

func block(pos: Vector3, size: Vector3, m: Material, solid: bool = false) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	visual.mesh = cube
	visual.material_override = m
	visual.position = pos
	add_child(visual)
	if solid:
		hull(pos, size)
	return visual

func hull(pos: Vector3, size: Vector3) -> void:
	var collision := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	collision.position = pos
	collision.add_child(shape)
	add_child(collision)

func build_fallback_street() -> void:
	# Prototype route uses the same metre axes and direction as the final
	# exported East Delhi corridor. No published claims of exact Delhi mapping.
	block(Vector3(77.5,-0.15,58.4), Vector3(88.0,0.30,33.0), surfaces.concrete, true)
	block(Vector3(77.5,0.011,58.0), Vector3(85.0,0.024,7.65), surfaces.asphalt)
	for side: float in [-1.0, 1.0]:
		block(Vector3(77.5,0.06,58.0+side*4.42), Vector3(85.0,0.12,1.2), surfaces.concrete, true)
		for k in range(38):
			var sx := 36.0 + float(k) * 2.22
			block(Vector3(sx,0.125,58.0+side*3.91), Vector3(2.18,0.15,0.18), surfaces.wall_cream)
		for lane in range(16):
			var bx := 38.5 + float(lane) * 5.3
			var bz := 58.0 + side * (7.3 + rng.randf_range(-0.28,0.28))
			facade(bx, bz, side, lane)
	for mark in range(20):
		block(Vector3(40.0+float(mark)*3.82,0.026,58.06), Vector3(1.58,0.006,0.064), surfaces.paint)
	for point in [Vector3(46,0.1,53.9), Vector3(59,0.1,62.2), Vector3(75,0.1,53.9), Vector3(91,0.1,62.2)]:
		civic_lamp(point)
	hull(Vector3(35.5,1.7,58.4), Vector3(0.3,3.4,22.0))
	hull(Vector3(118.7,1.7,58.4), Vector3(0.3,3.4,22.0))

func facade(bx: float, bz: float, side: float, lane: int) -> void:
	var depth := 4.9 + rng.randf_range(0.0, 1.6)
	var width := 4.75 + rng.randf_range(0.0, 0.30)
	var floors := 2 + (1 if lane % 4 == 2 else 0) + (1 if lane % 9 == 1 else 0)
	var height := 2.95 * float(floors)
	var skin: Material = [surfaces.plaster, surfaces.brick, surfaces.plaster_teal, surfaces.wall_cream, surfaces.coral][lane % 5]
	block(Vector3(bx,height*0.5,bz), Vector3(width,height,depth), skin, true)
	var front := bz - side * depth * 0.5
	block(Vector3(bx,height+0.22,bz), Vector3(width+0.14,0.43,depth+0.17), surfaces.wall_cream)
	block(Vector3(bx+0.99,height+0.72,bz+side*1.52), Vector3(1.37,1.09,1.48), surfaces.dark_metal)
	# Shop front has a recessed plane, louvers and a separate concrete chajja.
	block(Vector3(bx,1.35,front-side*0.044), Vector3(width-0.73,2.50,0.13), surfaces.shutter)
	for louver in range(15):
		block(Vector3(bx,0.22+float(louver)*0.154,front-side*0.126), Vector3(width-0.76,0.023,0.055), surfaces.dark_metal)
	block(Vector3(bx,2.79,front-side*0.48), Vector3(width+0.10,0.18,1.18), surfaces.concrete)
	block(Vector3(bx+0.2,2.45,front-side*0.11), Vector3(width*0.80,0.46,0.11), skin)
	for level in range(1,floors):
		var floor_height := 2.95*float(level)
		block(Vector3(bx,floor_height+0.24,front-side*0.48), Vector3(width*0.84,0.21,1.15), surfaces.concrete)
		for bay in [-1.0, 1.0]:
			var dx := bx+float(bay)*1.03
			block(Vector3(dx,floor_height+1.12,front-side*0.079), Vector3(0.93,1.42,0.15), surfaces.dark_metal)
			block(Vector3(dx,floor_height+1.15,front-side*0.173), Vector3(0.78,1.20,0.078), surfaces.door_glass)
			block(Vector3(dx,floor_height+1.14,front-side*0.223), Vector3(0.037,1.20,0.046), surfaces.dark_metal)
			block(Vector3(dx,floor_height+1.43,front-side*0.225), Vector3(0.78,0.045,0.046), surfaces.dark_metal)
		for rail in range(10):
			var rx := bx-width*0.40+float(rail)*width*0.088
			block(Vector3(rx,floor_height+0.66,front-side*0.97), Vector3(0.025,0.77,0.025), surfaces.dark_metal)
		block(Vector3(bx,floor_height+1.03,front-side*0.965), Vector3(width*0.805,0.038,0.041), surfaces.dark_metal)

func civic_lamp(p: Vector3) -> void:
	block(p+Vector3(0.0,2.45,0.0),Vector3(0.11,4.90,0.11),surfaces.dark_metal)
	block(p+Vector3(0.0,4.88,0.53),Vector3(0.09,0.09,1.09),surfaces.dark_metal)
	block(p+Vector3(0.0,4.78,1.05),Vector3(0.23,0.22,0.48),surfaces.wall_cream)

func remap_surfaces(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for i in node.mesh.get_surface_count():
			var existing: Material = node.mesh.surface_get_material(i)
			if existing == null:
				continue
			var id: String = existing.resource_name.to_lower()
			if id == "signage":
				continue
			# Only the mapped flag uses fabric. Keep the two-sided glTF
			# material if the optional thin-cloth shader is not installed.
			if id == "fabric":
				const ClothPath := "res://shaders/flag_cloth.gdshader"
				if ResourceLoader.exists(ClothPath):
					var cloth_shader := load(ClothPath) as Shader
					if cloth_shader != null:
						var cloth := ShaderMaterial.new()
						cloth.shader = cloth_shader
						node.set_surface_override_material(i, cloth)
						continue
			if id == "display_glass":
				node.set_surface_override_material(i, display_glass)
				continue
			if mapped_surfaces.has(id):
				node.set_surface_override_material(i, mapped_surfaces[id])
				continue
			var override: BaseMaterial3D
			if surfaces.has(id):
				override = surfaces[id].duplicate()
				override.uv1_triplanar = false
				override.uv1_scale = Vector3.ONE
				override.albedo_color = Color.WHITE
			else:
				override = existing.duplicate() as BaseMaterial3D
			if override != null:
				override.vertex_color_use_as_albedo = true
				node.set_surface_override_material(i,override)
	for child in node.get_children():
		remap_surfaces(child)

func fence_segment(q: Array, r: Array, height: float, width: float) -> void:
	if q.size() < 2 or r.size() < 2:
		return
	var a := Vector2(float(q[0]), float(q[1]))
	var b := Vector2(float(r[0]), float(r[1]))
	var length := a.distance_to(b)
	if length < 0.08:
		return
	var body := StaticBody3D.new()
	var panel := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(length + 0.03, height, width)
	panel.shape = shape
	body.position = Vector3((a.x + b.x) * 0.5, height * 0.5, (a.y + b.y) * 0.5)
	body.rotation.y = atan2(a.y - b.y, b.x - a.x)
	body.add_child(panel)
	add_child(body)

func building_ring(points: Array) -> void:
	if points.size() < 3:
		return
	for i in points.size():
		fence_segment(points[i], points[(i+1)%points.size()], 3.6, 0.18)

func bind_exterior(data: Dictionary) -> void:
	for building in data.get("buildings",[]):
		building_ring(building.get("outer",[]))
		for hole in building.get("holes",[]):
			building_ring(hole)
	for obstacle in data.get("obstacles",[]):
		if obstacle.size() != 4:
			continue
		var x: float = float(obstacle[0])
		var z: float = float(obstacle[1])
		var w: float = float(obstacle[2])-x
		var d: float = float(obstacle[3])-z
		if w > 0.05 and d > 0.05:
			hull(Vector3(x+w*0.5,1.65,z+d*0.5),Vector3(w,3.3,d))
	for edge in data.get("barriers", []):
		if edge is Array and edge.size() == 2:
			fence_segment(edge[0], edge[1], 1.4, 0.14)
	var bounds: Array = data.get("bounds",[])
	if bounds.size() == 4:
		var low_x: float = float(bounds[0])
		var low_z: float = float(bounds[1])
		var high_x: float = float(bounds[2])
		var high_z: float = float(bounds[3])
		var xx := (low_x+high_x)*0.5
		var zz := (low_z+high_z)*0.5
		hull(Vector3(xx,-0.20,zz),Vector3(high_x-low_x+8.0,0.4,high_z-low_z+8.0))
		for side: float in [low_x,high_x]:
			if side == low_x and preload("res://charkha_overlook.gd").new().install(self, data):
				continue
			hull(Vector3(side,1.0,zz),Vector3(0.14,2.0,high_z-low_z))
		for side: float in [low_z,high_z]:
			hull(Vector3(xx,1.0,side),Vector3(high_x-low_x,2.0,0.14))

func bind_trees(data: Dictionary) -> void:
	if not data.get("tree_sites") is Array or data.tree_sites.is_empty():
		return
	var directory := "res://assets/trees"
	for asset in ["bark_albedo.png", "bark_normal.png", "foliage.png"]:
		var path: String = directory.path_join(asset)
		if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
			return
	var add_estimates := OS.get_cmdline_user_args().has("--estimated-landscaping")
	var grove := StreetTrees.add_to(self, data, add_estimates, directory)
	if grove == null:
		return
	estimated_landscaping = grove.get_meta("estimated_count", 0) > 0
	if estimated_landscaping:
		var borders := preload("res://park_borders.gd")
		var lawn := borders.add_to(self, data, mapped_surfaces.get("grass"))
		if lawn != null:
			mapped_surfaces["grass"] = lawn
	var trunks: PackedVector3Array = grove.get_meta("trunk_disks", PackedVector3Array())
	for disk in trunks:
		var trunk := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = disk.z
		shape.height = 1.8
		collider.shape = shape
		trunk.position = Vector3(disk.x, 0.9, disk.y)
		trunk.add_child(collider)
		add_child(trunk)
	print("DILLI_RENDER_TREES ", grove.get_meta("mapped_count", 0), " mapped, ", grove.get_meta("estimated_count", 0), " estimated")

# Startup-only: the launch flag is fixed before the player spawns. Visual
# silhouettes and their colliders therefore cannot appear around a live player.
func bind_parked_cars(data: Dictionary) -> void:
	if not OS.get_cmdline_user_args().has("--illustrative-parking"):
		return
	var layer := ParkedCars.add_to(self, data, true)
	var boxes: Array = layer.get_meta("parking_boxes", [])
	for box: Dictionary in boxes:
		var at: Vector2 = box.at
		var forward: Vector2 = box.forward
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.0 * float(box.half_width), 1.8, 2.0 * float(box.half_length))
		collider.shape = shape
		body.position = Vector3(at.x, 0.9, at.y)
		body.rotation.y = atan2(forward.x, forward.y)
		body.add_child(collider)
		layer.add_child(body)
	illustrative_parking = not boxes.is_empty()
	print("DILLI_ILLUSTRATIVE_PARKING ", boxes.size())


func start_walker(at: Vector3) -> void:
	walker = CharacterBody3D.new()
	walker.position = at
	walker.rotation.y = -PI/2.0
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.78
	body.shape = capsule
	body.position.y = 0.89
	walker.add_child(body)
	camera = Camera3D.new()
	camera.position.y = 1.65
	camera.fov = 69.0
	camera.near = 0.085
	camera.far = 230.0
	camera.current = true
	walker.add_child(camera)
	add_child(walker)

func _unhandled_input(event: InputEvent) -> void:
	if walker == null:
		return
	if event is InputEventKey and not event.echo and (event.physical_keycode == KEY_M or event.keycode == KEY_M):
		if event.pressed and missions != null and mapped_data.has("bounds"):
			if pocket_map == null:
				# Only allocate and parse the pocket map when requested.
				var sheet := CanvasLayer.new()
				sheet.layer = 2
				add_child(sheet)
				pocket_map = load("res://pocket_map.gd").new() as Control
				sheet.add_child(pocket_map)
				pocket_map.attach(mapped_data, walker, missions)
			pocket_map.open_map()
		elif pocket_map != null:
			pocket_map.close_map()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		captured = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		walker.rotation.y -= event.relative.x * 0.0024
		pitch = clampf(pitch-event.relative.y*0.0022, -1.32, 1.32)
		camera.rotation.x = pitch
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E and missions != null:
			missions.interact()
		if event.keycode != KEY_ESCAPE:
			return
		if captured:
			captured = false
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif footsteps != null:
			footsteps.request_quit()
		else:
			get_tree().quit(0)

func axis(key: int) -> float:
	return 1.0 if Input.is_physical_key_pressed(key) else 0.0

func _physics_process(delta: float) -> void:
	if walker == null:
		return
	walker.rotation.y += (axis(KEY_LEFT)-axis(KEY_RIGHT))*1.62*delta
	pitch = clampf(pitch+(axis(KEY_UP)-axis(KEY_DOWN))*1.26*delta,-1.32,1.32)
	camera.rotation.x = pitch
	var wish := Vector3(axis(KEY_D)-axis(KEY_A),0.0,axis(KEY_S)-axis(KEY_W))
	if wish.length_squared() > 1:
		wish = wish.normalized()
	var direction := walker.basis * wish
	var speed := 5.8 if Input.is_physical_key_pressed(KEY_SHIFT) else 3.6
	walker.velocity.x = direction.x*speed
	walker.velocity.z = direction.z*speed
	walker.velocity.y -= 18.0*delta
	move_player()

func move_player() -> void:
	var before := walker.global_position
	walker.move_and_slide()
	if missions != null:
		if not missions.allow_walk(before, walker.global_position):
			walker.global_position = Vector3(before.x, walker.global_position.y, before.z)
		missions.present()
	if footsteps != null:
		footsteps.travel(walker.global_position - before, walker.is_on_floor(), get_physics_process_delta_time())
