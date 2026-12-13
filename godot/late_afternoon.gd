extends RefCounted
## A single, authored light setup. The positions pick existing display
## headers in B, D and E Block. No street geometry or actual shop data.
## Map origin: the same local metre grid as the exported exterior.
const BAYS := [
	Vector2(256.52, -321.11), Vector2(263.71, -322.39),
	Vector2(414.27, -267.55), Vector2(423.41, -255.92),
	Vector2(451.67, -204.87), Vector2(456.07, -187.63)
]

static func install(street: Node3D, exterior: Node3D, display: ShaderMaterial) -> void:
	var env: Environment
	var sun: DirectionalLight3D
	for child in street.get_children():
		if child is WorldEnvironment:
			env = child.environment
		elif child is DirectionalLight3D:
			sun = child
	if not env or not env.sky or not sun:
		return
	# Longer shadows, still grounded across the near colonnade. Keep the
	# exposure, tonemapper, camera and selected fog falloff untouched.
	sun.rotation_degrees = Vector3(-14.5, -67.0, 0.0)
	sun.light_color = Color(1.0, 0.75, 0.52)
	sun.light_energy = 1.42
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.86
	sun.shadow_blur = 1.12
	sun.directional_shadow_blend_splits = true
	env.ambient_light_energy = 0.62
	env.ambient_light_sky_contribution = 0.8
	env.ambient_light_color = Color(0.61, 0.70, 0.87)
	env.ssao_radius = 0.72
	env.ssao_intensity = 1.88
	env.fog_light_color = Color(0.765, 0.66, 0.59)
	env.fog_light_energy = 0.8
	var sky := env.sky.sky_material as ShaderMaterial
	var clouds := sky != null
	if not clouds:
		sky = ShaderMaterial.new()
		sky.shader = preload("res://shaders/delhi_sky.gdshader")
	sky.set_shader_parameter("late_afternoon", true)
	sky.set_shader_parameter("high_clouds", clouds)
	sky.set_shader_parameter("toward_sun", sun.global_basis.z.normalized())
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky.sky_material = sky
	display.set_shader_parameter("display_energy", 1.44)
	display.set_shader_parameter("reflection_energy", 0.40)
	var spill := Node3D.new()
	spill.name = "DisplaySpill"
	street.add_child(spill)
	for part: MeshInstance3D in exterior.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for i in part.mesh.get_surface_count():
			if part.get_surface_override_material(i) == display:
				_headers(spill, part, i)
	print("DILLI_LATE_AFTERNOON displays=", spill.get_child_count())

static func _headers(spill: Node3D, part: MeshInstance3D, surface: int) -> void:
	# One horizontal top edge per actual display, independent of index
	# order. If the fit ever changes, omit the unmatched light.
	var mesh := part.mesh.surface_get_arrays(surface)
	if mesh[Mesh.ARRAY_INDEX] == null or mesh[Mesh.ARRAY_NORMAL] == null:
		return
	var vertices: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = mesh[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = mesh[Mesh.ARRAY_INDEX]
	if normals.size() != vertices.size() or indices.size() % 3 != 0:
		return
	for i in range(0, indices.size(), 3):
		for j in 3:
			var idx := indices[i + j]
			var a := part.to_global(vertices[idx])
			var b := part.to_global(vertices[indices[i + (j + 1) % 3]])
			if absf(a.y - 2.77) > 0.01 or absf(b.y - 2.77) > 0.01:
				continue
			var mid := (a + b) * 0.5
			var n := (part.global_basis * normals[idx]).normalized()
			for bay in BAYS.size():
				if Vector2(mid.x, mid.z).distance_to(BAYS[bay]) < 0.02 and absf(n.y) < 0.01:
					_pool(spill, bay, mid, n)

static func _pool(spill: Node3D, bay: int, mid: Vector3, n: Vector3) -> void:
	var key := "Shop%d" % bay
	if spill.has_node(key):
		return
	# Small soft pools fall out and down from the cases, not back into
	# the wall. Short throw; no shadow atlas allocations or frame script.
	var lamp := SpotLight3D.new()
	lamp.name = key
	spill.add_child(lamp)
	lamp.global_position = mid + 0.10 * n - Vector3.UP * 0.24
	lamp.look_at(lamp.global_position + n - Vector3.UP * 0.96)
	lamp.light_color = Color(1.0, 0.73, 0.43)
	lamp.shadow_enabled = false
	lamp.light_energy = 6.8
	lamp.light_specular = 0.15
	lamp.spot_range = 4.45
	lamp.spot_angle = 38.0
	lamp.spot_angle_attenuation = 0.72
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 24.0
	lamp.distance_fade_length = 10.0
