extends SceneTree
## Headless engine acceptance test. Uses CharacterBody collisions and the live
## Rust binary against a new isolated profile, not direct sidecar injection.

var street: Node3D
var routes: Dictionary
var failure := 0

func _initialize() -> void:
	call_deferred("_run")

func _require(value: bool, message: String) -> bool:
	if not value:
		push_error(message)
		failure = 1
	return value

func _load_street() -> void:
	street = load("res://street.tscn").instantiate()
	root.add_child(street)
	street.set_physics_process(false)
	await physics_frame
	await physics_frame

func _at(position: Array) -> Vector2:
	return Vector2(position[0], position[1])

func _position() -> Vector2:
	var point: Vector3 = street.walker.global_position
	return Vector2(point.x, point.z)

func _follow(points: Array, allow_gate_stop: bool = false) -> bool:
	var last_distance := INF
	var stalled := 0
	for goal: Array in points:
		last_distance = INF
		stalled = 0
		var target := _at(goal)
		while _position().distance_to(target) > 0.13:
			await physics_frame
			var remaining := target - _position()
			var direction := remaining.normalized()
			var walker: CharacterBody3D = street.walker
			var hz := float(Engine.physics_ticks_per_second)
			var pace := minf(4.2, remaining.length() * hz)
			walker.velocity = Vector3(direction.x * pace, -0.65, direction.y * pace)
			street.move_player()
			var distance := _position().distance_to(target)
			if remaining.length() - distance < 0.005 or absf(last_distance - distance) < 0.005:
				stalled += 1
			else:
				stalled = 0
			last_distance = distance
			if stalled > 30:
				var blocked: String = street.missions.gate_notice
				if allow_gate_stop and not blocked.is_empty():
					print("DILLI_TEST_GATE_BLOCKED ", blocked)
					return false
				return _require(false, "Route obstructed at %s towards %s (gate: %s)" % [_position(), target, blocked])
	return true

func _reverse(points: Array) -> Array:
	var reversed := points.duplicate()
	reversed.reverse()
	return reversed

func _is_open(place: String) -> bool:
	return street.missions.state.get("access", {}).get(place) == "unlocked"

func _interact() -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_E
	street._unhandled_input(key)

func _run() -> void:
	if not _require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Use a disposable empty Godot profile"):
		quit(1)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	if not _require(parsed is Dictionary, "Missing route fixture"):
		quit(1)
		return
	routes = parsed
	await _load_street()
	if not _require(street.missions != null and street.missions.availability == "all" and not street.missions.state.is_empty(), "Prepare the complete mapped build and local mission bridge"):
		quit(1)
		return
	for record in street.mapped_data.get("fixtures", []):
		if record is Dictionary and record.get("kind") == "wayfinding" and record.get("source_id") == "node/928610585":
			_require(street.missions.metro_has_sign, "Fitted wayfinding must replace the close-range floating gate sign")
	var parking := street.get_node_or_null("IllustrativeParking")
	if OS.get_cmdline_user_args().has("--illustrative-parking"):
		if not _require(parking != null and parking.get_meta("estimated_count", 0) > 0, "Expected opt-in parking"):
			quit(1)
			return
		var bodies := 0
		for item in parking.get_children():
			if item is StaticBody3D:
				bodies += 1
		_require(bodies == parking.get_meta("estimated_count", 0), "Every illustrative car must own one collision body")
	else:
		_require(parking == null, "Parking must be off by default")
	_interact() # Too far from the arcade; does not begin a mission.
	_require(street.missions.state.active == null, "Remote interaction accepted")
	_require(await _follow(routes.arrival), "Cannot reach B Block arcade")
	_require(street.missions.state.active == null, "Walking accepted a mission")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "An initial landmark is unlocked")
	_require(not await _follow(routes.park, true), "Central Park accepted entry before the mission")
	# Reverse the route from the outside of the park opening to the arcade.
	var back_to_arcade := _reverse(routes.park)
	back_to_arcade.pop_front()
	_require(await _follow(back_to_arcade), "Cannot return from the locked boundary")
	_interact()
	_require(street.missions.state.get("active") != null, "Explicit arcade interaction did not accept the job")
	_require(await _follow(routes.west), "Cannot reach the west sketchbook pickup")
	_interact()
	_require(not _is_open("central-park"), "Picking up the book unlocked the park")
	_require(await _follow(_reverse(routes.west)), "Cannot return the sketchbook")
	_interact()
	_require(_is_open("central-park") and not _is_open("rajiv-chowk"), "Wrong unlock after sketchbook hand-in")
	_require(street.missions.state.active == null, "A second mission auto-started")
	_require(await _follow(routes.park), "Cannot freely walk into the park without a mission")
	_require(not await _follow(routes.metro, true), "Gate 1 exterior accepted entry before the mission")
	var back_to_park := _reverse(routes.metro)
	back_to_park.pop_front()
	_require(await _follow(back_to_park), "Cannot walk away from the locked Gate 1 boundary")
	_require(await _follow(_reverse(routes.park)), "Cannot freely return from the park")
	_interact()
	_require(street.missions.state.get("active") != null, "Prints mission was not available")
	_require(await _follow(routes.park), "Cannot deliver to the park path")
	_interact()
	_require(not _is_open("rajiv-chowk"), "Delivering the prints unlocked Rajiv Chowk before hand-in")
	_require(await _follow(_reverse(routes.park)), "Cannot take the receipt to the arcade")
	_interact()
	_require(_is_open("rajiv-chowk") and street.missions.state.active == null, "Rajiv Chowk did not unlock after hand-in")
	_require(await _follow(routes.park), "Previously unlocked park failed revisit")
	_require(await _follow(routes.metro), "Cannot visit the unlocked exterior")
	var complete: Variant = street.missions.state.get("snapshot")
	street.queue_free()
	await process_frame
	await _load_street()
	_require(complete == street.missions.state.get("snapshot"), "Restart rolled back or changed progress")
	_require(_is_open("central-park") and _is_open("rajiv-chowk") and street.missions.state.active == null, "Restart lost a free-roam unlock")
	_require(await _follow(routes.arrival), "Starter B Block blocked after reload")
	_require(await _follow(routes.park), "Unlocked park blocked after reload")
	_require(await _follow(routes.metro), "Unlocked Gate 1 exterior blocked after reload")
	_require(street.missions.state.active == null, "Revisiting started a mission")
	if failure == 0:
		print("DILLI_TEST_MAPPED_MISSION_ROUTE_OK")
	quit(failure)
