extends "res://tests/middle_circle_loop.gd"
## Prospective QA runner. Do not use evidence from this file until it runs
## against the sealed 4cf57291 Middle Circle patch and its unchanged assets.

func _visit() -> bool:
	if not _require(Engine.physics_ticks_per_second == 60 and Engine.time_scale == 1.0,
			"Expected unchanged 60 Hz controller"): return false
	var state: Dictionary = street.missions.state.duplicate(true)
	street.walker.global_position = Vector3(Loop.ANCHOR.x, 0.035, Loop.ANCHOR.y)
	street.walker.velocity = Vector3.ZERO
	for i in 5:
		await physics_frame
		street._physics_process(1.0 / Engine.physics_ticks_per_second)

	var args := OS.get_cmdline_user_args()
	if args.has("--calibrate-middle-clock"):
		var first := CIRCUIT.slice(0, 5)
		var short_trace := first + _reverse(first.slice(0, -1)) + [APPROACH[-1]]
		if not await _timed("calibration", short_trace, false): return false
	else:
		if not await _timed("counterclockwise_north_first", CIRCUIT, true): return false
		var back := _reverse(CIRCUIT.slice(0, -1)) + [APPROACH[-1]]
		if not await _timed("clockwise_south_first", back, true): return false
		print("DILLI_MIDDLE_CIRCLE_FULL_TWO_WAYS_OK")
	_require(street.missions.walking.build_count == 0 and street.missions.state == state,
		"Free roam started guide or changed progression")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"),
		"Free roam bypassed a mainland lock")
	_require(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".palika-v1"),
		"Test altered disposable save")
	if failure == 0:
		print("DILLI_MIDDLE_CIRCUIT_GUARDS_OK")
	return failure == 0

func _timed(label: String, points: Array, expect_full: bool) -> bool:
	# Fixed FPS is process cadence. The actual W controller awaits every
	# physics tick, and physics ticks/route endpoints are independent oracles.
	var start := _position()
	var t0 := Time.get_ticks_usec()
	var tick0 := Engine.get_physics_frames()
	var frame0 := Engine.get_process_frames()
	var d0 := walked
	var trace := []
	for destination: Array in points:
		if not await _walk([destination]): return false
		var p := _position().snapped(Vector2.ONE * 0.0001)
		trace.append([Engine.get_physics_frames() - tick0, p.x, p.y, street.walker.is_on_floor()])
	var ticks := Engine.get_physics_frames() - tick0
	var frames := Engine.get_process_frames() - frame0
	var sim := float(ticks) / Engine.physics_ticks_per_second
	var wall := float(Time.get_ticks_usec() - t0) / 1e6
	var length := walked - d0
	if not _require(_position().distance_to(Loop.ANCHOR) < 0.09 and _position().distance_to(start) < 0.16,
			"Did not return to the same handoff"): return false
	if expect_full:
		if not _require(length >= 432.0 and length <= 437.0 and sim >= 119.0 and sim < 123.0,
				"Unexpected W-only distance or simulated duration"): return false
	print("DILLI_MIDDLE_TIMED phase=", label, " metres=", length, " ticks=", ticks,
		" process_frames=", frames, " sim_s=", sim, " wall_s=", wall,
		" trace_sha=", JSON.stringify(trace).sha256_text())
	return true
