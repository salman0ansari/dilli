extends "res://tests/mission_route.gd"
## Run AFTER mission_route.gd in its disposable saved profile. The player
## reaches the garden from spawn on foot, without touching access or saves.

var walked := 0.0
var floor_error := 0.0
var solver_error := 0.0
var moves := 0
var probes := 0
var stop_error := 0.0

func _check_edges(ext: Dictionary) -> bool:
	var limits: Dictionary = ext.gameplay_boundary
	var edges: Array = street.mapped_data.barriers
	var ring: Array = ext.outline
	if not _require(limits.count == ring.size() + 1 and limits.first_barrier + limits.count == edges.size(), "Boundary range changed"):
		return false
	var bounds: Array = ext.base_bounds
	var chain := [[bounds[0], bounds[3]]] + ring + [[bounds[2], bounds[3]]]
	var actor: CharacterBody3D = street.walker
	var space := actor.get_world_3d().direct_space_state
	var query := PhysicsPointQueryParameters3D.new()
	for i in int(limits.count):
		var edge: Array = edges[int(limits.first_barrier) + i]
		if not _require(edge == [chain[i], chain[i+1]], "Break in game boundary"):
			return false
		var a := _at(edge[0])
		var b := _at(edge[1])
		var normal := a.direction_to(b).orthogonal()
		# Check both joints plus a dense set of intermediate points, and
		# sweep the player's real capsule across each span without moving it.
		var n := ceili(a.distance_to(b) / 0.25)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			query.position = Vector3(p.x, 0.75, p.y)
			if not _require(not space.intersect_point(query, 1).is_empty(), "Open boundary at %s" % p):
				return false
			probes += 1
		var mid := a.lerp(b, 0.5)
		for side: float in [-1.0, 1.0]:
			var offset := Vector3(normal.x, 0.0, normal.y) * side
			var start := Transform3D(Basis.IDENTITY, Vector3(mid.x, 0.05, mid.y) - offset)
			if not _require(actor.test_move(start, 2.0 * offset), "No capsule collision at %s" % mid):
				return false
	return true

func _trace(points: Array, leg: String) -> bool:
	var actor: CharacterBody3D = street.walker
	var space := actor.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.new()
	down.exclude = [actor.get_rid()]
	for i in points.size():
		var target := _at(points[i])
		while _position().distance_to(target) > 0.0005:
			await physics_frame
			var before := _position()
			var delta := target - before
			var pace := minf(5.8, delta.length() * Engine.physics_ticks_per_second)
			var v := delta.normalized() * pace
			actor.velocity = Vector3(v.x, -0.65, v.y)
			street.move_player()
			var movement := before.distance_to(_position())
			walked += movement
			moves += 1
			# The capsule's solver can settle slightly into a large floor box.
			# Verify actual surface height separately instead of treating feet
			# as the geometry, and require a floor contact on every move.
			down.from = Vector3(_position().x, 0.06, _position().y)
			down.to = down.from - Vector3.UP * 0.12
			var hit := space.intersect_ray(down)
			if not _require(actor.is_on_floor() and not hit.is_empty(), "Floor gap at %s" % _position()):
				return false
			floor_error = maxf(floor_error, absf(hit.position.y))
			solver_error = maxf(solver_error, absf(actor.global_position.y))
			if not _require(floor_error < 0.002 and solver_error < 0.02, "Ground height drift at %s" % _position()):
				return false
			if not _require(movement > 0.0001 and moves < 6500, "Blocked at %s on %s" % [_position(), leg]):
				return false
		if leg == "outward" and i == 0:
			walked = 0.0
		stop_error = maxf(stop_error, _position().distance_to(target))
		await _stop(leg, i)
	return true

func _stop(_leg: String, _i: int) -> void:
	pass

func _run() -> void:
	routes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	var garden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/palika-route.json"))
	await _load_street()
	var ext: Dictionary = street.mapped_data.get("walking_extension", {})
	if not _require(ext.get("id") == "palika-terrace", "Export with --palika-terrace") or not _require(_is_open("central-park") and _is_open("rajiv-chowk"), "Run after mission_route.gd"):
		quit(1)
		return
	var snapshot: Variant = street.missions.state.snapshot
	if not _check_edges(ext) or not await _follow(routes.arrival + routes.park + garden.approach):
		quit(1)
		return
	if not _require(_at(garden.outward[-1]).distance_to(_at(ext.stop.at)) < 0.001, "Destination shifted"):
		quit(1)
		return
	for leg: String in ["outward", "loop", "return"]:
		if not await _trace(garden[leg], leg):
			quit(1)
			return
	_require(_position().distance_to(_at(garden.outward[0])) < 0.005, "Missed south park gate on return")
	_require(absf(walked - 377.42) < 0.03, "Route distance drift")
	_require(street.missions.state.snapshot == snapshot and street.missions.state.active == null, "Visit changed progression")
	if failure == 0:
		print("DILLI_TEST_PALIKA_OK metres=", walked, " steps=", moves, " max_stop_error=", stop_error, " boundary_probes=", probes, " max_floor_error=", floor_error, " max_solver_error=", solver_error)
	quit(failure)
