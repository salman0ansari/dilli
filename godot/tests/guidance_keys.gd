extends "res://tests/mission_route.gd"
## Follow only the rendered turn words using normal keyboard events.
## No path-vector steering, teleportation or destination distances.
var pressed := KEY_NONE

func _hold(key: Key) -> void:
	if key == pressed:
		return
	for code in [pressed, key]:
		if code != KEY_NONE:
			var event := InputEventKey.new()
			event.physical_keycode = code
			event.keycode = code
			event.pressed = code == key
			Input.parse_input_event(event)
	Input.flush_buffered_events()
	pressed = key

func _read_hud() -> Key:
	var label: String = street.missions.status_label.text
	if label.contains("Straight ahead"):
		return KEY_W
	if label.contains("Turn around") or label.contains(" left · "):
		return KEY_LEFT
	if label.contains(" right · "):
		return KEY_RIGHT
	return KEY_NONE

func _run() -> void:
	if not _require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Use a fresh profile"):
		quit(1)
		return
	routes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	await _load_street()
	if not _require(street.missions != null and street.missions.availability == "all", "Prepare mapped game"):
		quit(1)
		return
	if not await _follow(routes.arrival):
		quit(1)
		return
	for leg in 4:
		_interact()
		if not _require(street.missions.state.active is String, "Expected an active errand"):
			quit(1)
			return
		if leg == 0:
			# A real restart while the first background worker is active.
			# The accepted job is durable; the occupancy grid is not saved.
			street.queue_free()
			await process_frame
			await _load_street()
			_require(street.missions.state.active is String, "Accepted job lost on restart")
			_require(street.missions.walking.build_count == 0, "Rebuilt during load")
			street.missions.present()
			var deadline := Time.get_ticks_msec() + 10000
			while street.missions.walking.pending() and Time.get_ticks_msec() < deadline:
				await physics_frame
				street.missions.present()
			if not _require(not street.missions.walking.pending(), "Timed out restoring advice"):
				quit(1)
				return
			if not await _follow(routes.arrival) or not await _follow([[278.3, -318.75]]):
				quit(1)
				return
		var destination: String = street.missions.state.next.stop
		var initial := _position()
		var turns := 0
		var steps := 0
		var idle := 0
		while not street.missions.status_label.text.contains("E · "):
			await physics_frame
			var key := _read_hud()
			if key != pressed and key in [KEY_LEFT, KEY_RIGHT]:
				turns += 1
			_hold(key)
			if key == KEY_NONE:
				idle += 1
			if key != KEY_NONE and not Input.is_physical_key_pressed(key):
				_require(false, "Keyboard injection failed")
				break
			street._physics_process(1.0 / Engine.physics_ticks_per_second)
			steps += 1
			if idle > 1000 or steps > 6200 or not street.missions.gate_notice.is_empty():
				_require(false, "Unusable directions at %s, HUD: %s" % [_position(), street.missions.status_label.text])
				break
		_hold(KEY_NONE)
		if not _require(street.missions._current_stop() == destination, "Reached wrong stop by following HUD"):
			quit(1)
			return
		print("HUD_WALK ", initial, " to ", destination, " ticks=", steps, " turns=", turns, " waiting=", idle)
		if leg == 1:
			_interact()
			_require(_is_open("central-park") and not _is_open("rajiv-chowk"), "Incorrect unlock")
	_interact()
	_require(_is_open("rajiv-chowk") and street.missions.state.active == null, "No free revisit after hand-in")
	if failure == 0:
		print("DILLI_GUIDANCE_KEYS_OK")
	quit(failure)
