extends "res://tests/mission_route.gd"
## Regression coverage for false denials far outside the park, real locked
## edges and defensive exits. The companion mission_route.gd covers hand-ins
## and free revisits after reload, using the same mapped scene and bridge.

func _step(a: Vector2, b: Vector2) -> bool:
	return street.missions.allow_walk(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y))

func _gate(area: String, outside: Vector2, inside: Vector2) -> void:
	_require(not _is_open(area), "Expected a freshly locked area: " + area)
	_require(street.missions._zone_at(outside) == "b-block", "Wrong outside zone at %s" % outside)
	_require(street.missions._zone_at(inside) == area, "Wrong inside zone at %s" % inside)
	_require(not _step(outside, inside), "Entered locked " + area)
	_require(not street.missions.gate_notice.is_empty(), "Missing gate notice")
	_require(_step(inside, outside), "Could not escape locked " + area)
	_require(street.missions.gate_notice.is_empty(), "An exit retained a gate warning")
	# Both mapped outer rings have positive signed area in projected x,z.
	# Probe every edge along its outward normal independently of _zone_at,
	# including seams where a world-scale is_equal_approx would skip a step.
	var polygon: PackedVector2Array = street.missions.zones[area]
	var entries := 0
	var exits := 0
	var tangents := 0
	var contacts := 0
	for i in polygon.size():
		var a := polygon[i - 1]
		var b := polygon[i]
		var midpoint := (a + b) * 0.5
		var along := a.direction_to(b)
		var normal := Vector2(along.y, -along.x) * 0.00045
		var outer := midpoint + normal
		var inner := midpoint - normal
		if not _step(outer, inner):
			entries += 1
		if _step(inner, outer):
			exits += 1
		var offset := along * 0.03
		if _step(outer - offset, outer + offset) and _step(outer + offset, outer - offset):
			tangents += 1
		if _step(a, b) and _step(b, a):
			contacts += 1
	print("GATE_CHECK ", area, " edges=", polygon.size(), " short_denials=", entries,
		" short_exits=", exits, " tangent_pairs=", tangents, " contact_pairs=", contacts)
	_require(entries == polygon.size(), "Short step entered locked " + area)
	_require(exits == polygon.size(), "Blocked a short exit at " + area)
	_require(tangents == polygon.size(), "Blocked a legal step alongside " + area)
	_require(contacts == polygon.size(), "Blocked travel on a boundary edge at " + area)

func _run() -> void:
	if not _require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Use a disposable empty profile"):
		quit(1)
		return
	await _load_street()
	if not _require(street.missions != null and street.missions.availability == "all" and not street.missions.state.is_empty(), "Complete mapped game required"):
		quit(1)
		return
	# Reproducible 6 cm keyboard step on B Block, over 43 m north of
	# the most northerly park vertex. Both points are outside both gates.
	var a := Vector2(262.29745483398438, -316.14346313476562)
	var b := Vector2(262.35632324218750, -316.15502929687500)
	_require(street.missions._zone_at(a) == "b-block", "Wrong starting zone")
	_require(street.missions._zone_at(b) == "b-block", "B Block endpoint incorrectly inside a locked zone")
	_require(_step(a, b), "B Block step falsely blocked")
	var player: CharacterBody3D = street.walker
	player.global_position = Vector3(a.x, player.global_position.y, a.y)
	await physics_frame
	var velocity := (b - a) * Engine.physics_ticks_per_second
	player.velocity = Vector3(velocity.x, -0.65, velocity.y)
	street.move_player()
	print("B_BLOCK_STEP %.6f m · %s" % [_position().distance_to(a), street.missions.gate_notice])
	_require(_position().distance_to(b) < 0.0001, "Physical B Block step rejected")
	_require(street.missions.gate_notice.is_empty(), "B Block shows a stale denial")
	_gate("central-park", Vector2(245.89, -263.77), Vector2(244.85, -236.47))
	_gate("rajiv-chowk", Vector2(199.2, -254.55), Vector2(197.12376, -257.07665))
	_require(not _step(Vector2(292, -280), Vector2(292, -30)), "Outside-to-outside tunnel through locked park")
	_require(_step(b, a), "A genuine gate refusal later blocked B Block")
	_require(street.missions.gate_notice.is_empty(), "Real denial persisted on B Block")
	if failure == 0:
		print("DILLI_TEST_MISSION_BOUNDARIES_OK")
	quit(failure)
