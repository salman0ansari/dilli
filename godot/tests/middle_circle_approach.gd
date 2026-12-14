extends "res://tests/middle_circle_loop.gd"
## Root checkpoint probe. Standard B Block spawn to the accepted handoff.
## Existing _walk() uses actual W handling only; no position assignment.

func _visit() -> bool:
	var spawn := _position()
	var state: Dictionary = street.missions.state.duplicate(true)
	var t0 := Time.get_ticks_usec()
	var ticks0 := Engine.get_physics_frames()
	if not _require(Engine.physics_ticks_per_second == 60 and Engine.time_scale == 1.0,
			"Expected unchanged physics"): return false
	if not _require(spawn.distance_to(_at(routes.arrival[0])) < 0.03, "Wrong B Block spawn"): return false
	_trace_phase("B_spawn", t0, ticks0)
	if not await _walk(routes.arrival): return false
	_trace_phase("B_arcade", t0, ticks0)
	if not await _walk(routes.west.slice(1)): return false
	_trace_phase("B_west_departure", t0, ticks0)
	if not await _walk(APPROACH.slice(0, 6)): return false
	_trace_phase("RR3_crossed", t0, ticks0)
	if not await _walk(APPROACH.slice(6)): return false
	_trace_phase("mainland_handoff", t0, ticks0)
	_require(_position().distance_to(Loop.ANCHOR) < 0.09 and street.walker.is_on_floor(),
		"Did not reach the verified mainland handoff")
	_require(walked > 219.0 and walked < 225.0, "B approach length changed")
	_require(street.missions.walking.build_count == 0 and street.missions.state == state
		and not _is_open("central-park") and not _is_open("rajiv-chowk")
		and not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".palika-v1"),
		"B approach changed locks, saves or guide")
	if failure == 0:
		print("DILLI_B_TO_MIDDLE_HANDOFF_OK")
	return failure == 0

func _trace_phase(label: String, start: int, ticks0: int) -> void:
	var ticks := Engine.get_physics_frames() - ticks0
	print("DILLI_B_ROUTE_PHASE ", label, " position=", _position(), " metres=", walked,
		" ticks=", ticks, " sim_s=", float(ticks) / Engine.physics_ticks_per_second,
		" wall_s=", (Time.get_ticks_usec() - start) / 1e6)
