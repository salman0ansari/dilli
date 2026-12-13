extends "res://tests/e_block.gd"
## Keep the existing controller, route and save assertions. Detour on foot
## under B Block's sign before walking the same curve to D and E.
var seen_d := false

func _review() -> void:
	super._review()
	var args := OS.get_cmdline_user_args()
	var late := args.has("--late-afternoon")
	var clouds := args.has("--illustrative-sky")
	var clear := args.has("--clear-day")
	var env: Environment = street.get_world_3d().environment
	var sun := street.find_children("*", "DirectionalLight3D", true, false)
	var spill := street.get_node_or_null("DisplaySpill")
	if not _require(env != null and sun.size() == 1, "Missing sky or extra sun"): return
	var key := sun[0] as DirectionalLight3D
	_require(key.shadow_enabled, "Sun shadows missing")
	_require(env.tonemap_mode == Environment.TONE_MAPPER_FILMIC and is_equal_approx(env.tonemap_exposure, 1.05), "Exposure changed")
	_require((root.msaa_3d == Viewport.MSAA_4X) == args.has("--msaa4"), "Lost MSAA setting")
	_require((env.fog_mode == Environment.FOG_MODE_DEPTH) == clear, "Wrong haze model")
	if clear:
		_require(env.fog_depth_begin == 6.0 and env.fog_depth_end == 375.0 and is_equal_approx(env.fog_depth_curve, 1.3), "Lost clear-day profile")
	else:
		_require(is_equal_approx(env.fog_density, 0.0035), "Wrong default haze")
	var sky := env.sky.sky_material as ShaderMaterial
	_require((sky != null) == (late or clouds), "Wrong sky material")
	if sky != null:
		var target: Vector3 = sky.get_shader_parameter("toward_sun")
		_require(target.is_equal_approx(key.global_basis.z.normalized()), "Sky and shadow directions disagree")
	if late:
		if not _require(sky != null and sky.get_shader_parameter("late_afternoon") == true, "Missing warm sky"): return
		_require(sky.get_shader_parameter("high_clouds") == clouds, "Lost cloud selection")
		_require(key.global_basis.z.x < -0.8 and key.global_basis.z.y > 0.20 and key.global_basis.z.y < 0.30, "Sun not low in the west")
		if not _require(spill != null and spill.get_child_count() == 6, "Wrong number of fitted displays"): return
		for i in 6:
			var lamp := spill.get_node_or_null("Shop%d" % i) as SpotLight3D
			if not _require(lamp != null and lamp.get_child_count() == 0, "Unexpected display payload"): return
			_require(not lamp.shadow_enabled and lamp.spot_range <= 4.5 and lamp.distance_fade_enabled, "Unbounded display light")
			_require(lamp.distance_fade_begin + lamp.distance_fade_length <= 34.0 and lamp.global_basis.z.y > 0.6, "Light did not fall to the pavement")
	else:
		_require(spill == null and key.rotation_degrees.is_equal_approx(Vector3(-50, -32, 0)), "Daylight changed")
	print("AFTERNOON_CHECK late=", late, " clouds=", clouds, " clear=", clear, " msaa=", root.msaa_3d)

func _follow(points: Array, allow_gate_stop := false) -> bool:
	if not seen_d and points.has(PAVING[-1]):
		var split := points.find(PAVING[-1]) + 1
		if not await super._follow(points.slice(0, split), allow_gate_stop): return false
		seen_d = true
		await super._face("d-block", Vector2(419.9, -260.2), -0.48)
		return await super._follow(points.slice(split), allow_gate_stop)
	return await super._follow(points, allow_gate_stop)

func _face(label: String, target: Vector2, rise := 0.0) -> void:
	if label == "arcade" or label == "setback":
		await super._face(label, target, rise)

func _visit() -> bool:
	await super._face("arrival", Vector2(253.13217, -313.19315), 1.45)
	var detour: Array = routes.arrival + [B_TURN[0], [B.x, B.y], [269.95, -321.52]]
	if not await _walk(detour): return false
	await super._face("b-block", Vector2(258.92, -320.0), -0.55)
	if not await _walk(_reverse(detour)): return false
	return await super._visit() and seen_d
