extends "res://tests/mission_route.gd"
## All voluntary detours are walked, not teleported. Only a destination is
## supplied for active jobs; the live guide selects each intermediate turn.
var first_job := true
var first_park := true

func _load_street() -> void:
	await super._load_street()
	_require(street.missions.walking.build_count == 0, "Free exploration created a navigation grid")

func _follow(points: Array, allow_gate_stop: bool = false) -> bool:
	var actor: Node3D = street.missions
	var guide = actor.walking
	if allow_gate_stop or not (actor.state.get("active") is String):
		var before: int = guide.plan_count
		var ok := await super._follow(points, allow_gate_stop)
		_require(guide.plan_count == before, "Free exploration requested a route")
		return ok
	var destination: String = actor.state.next.stop
	var goal: Vector2 = actor.stops[destination]
	if destination == "b-block.west-walk" and first_job:
		first_job = false
		if not await super._follow([[278.3, -318.75]]):
			return false
	elif destination == "central-park.path" and first_park:
		first_park = false
		if not await super._follow([[273.12, -318.11]]):
			return false
	elif destination == "b-block.arcade" and _position().distance_to(_at(routes.park[-1])) <= 1.1:
		if not await super._follow([[245.85, -227.4]]):
			return false
	elif destination == "b-block.arcade":
		if not await super._follow([[181.4, -274.7]]):
			return false
	var began := Time.get_ticks_msec()
	print("WALK_FROM ", _position(), " TO ", goal)
	var stalled := 0
	var ticks := 0
	while _position().distance_to(goal) > 0.16:
		await physics_frame
		ticks += 1
		if ticks > 11000:
			return _require(false, "Exceeded physical walk budget")
		var tip: Dictionary = guide.hint(_position(), goal, _is_open("central-park"), _is_open("rajiv-chowk"))
		if tip.is_empty():
			if guide.pending() and Time.get_ticks_msec() - began < 5000:
				continue
			return _require(false, "Guide offered no waypoint at %s" % [_position()])
		var target: Vector2 = tip.at
		var residual := target - _position()
		var speed := minf(4.2, residual.length() * float(Engine.physics_ticks_per_second))
		var direction := residual.normalized()
		var player: CharacterBody3D = street.walker
		player.velocity = Vector3(direction.x * speed, -0.65, direction.y * speed)
		street.move_player()
		if residual.length() - _position().distance_to(target) < 0.004:
			stalled += 1
		else:
			stalled = 0
		if stalled > 15:
			return _require(false, "Guide stalled at %s toward %s" % [_position(), target])
		if not actor.gate_notice.is_empty():
			return _require(false, "Guide traversed a locked border")
	print("GUIDE_JOB_OK ", destination, " ticks=", ticks, " plans=", guide.plan_count, " builds=", guide.build_count)
	_require(guide.build_count == 1, "Access changes rebuilt static collision")
	return true
