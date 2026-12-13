extends "res://tests/mission_route.gd"
## Isolated navigation QA: real mapped geometry, optional collision changes,
## deliberately disconnected rooms, and same-thread vs wall-clock costs.
const Guide := preload("res://walk_guide.gd")
const TIMEOUT := 12000

func _wait_for(guide: Guide, pos: Vector2, goal: Vector2, park := false, metro := false) -> Dictionary:
	var expires := Time.get_ticks_msec() + TIMEOUT
	var result := guide.hint(pos, goal, park, metro)
	while guide.pending() and Time.get_ticks_msec() < expires:
		await process_frame
		result = guide.hint(pos, goal, park, metro)
	_require(not guide.pending(), "Navigation worker did not finish")
	return result

func _report(tag: String, values: Array[int]) -> void:
	values.sort()
	var n := values.size()
	print("GUIDE_COST ", tag, " n=", n, " median_us=", values[n >> 1],
		" p95_us=", values[ceili(n * 0.95) - 1], " max_us=", values[-1])

func _verify_route(guide: Guide, through_park: bool) -> void:
	var distance := INF
	const Boundary := preload("res://mission_boundary.gd")
	for i in range(1, guide._path.size()):
		var a := guide._path[i - 1]
		var b := guide._path[i]
		for key: String in street.missions.zones:
			if not (through_park and key == "central-park"):
				_require(not Boundary.blocks(a, b, street.missions.zones[key]), "Hint crossed locked " + key)
		for crossing in street.mapped_data.crossings:
			if crossing.road_id == "way/23133486":
				var at := _at(crossing.at)
				distance = minf(distance, Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at))
	if through_park:
		_require(distance <= 1.5, "Park guidance ignored mapped crossings")
		print("GUIDE_CROSSING_OFFSET_M ", distance)

func _access(guide: Guide, arcade: Vector2, park: Vector2, metro: Vector2) -> void:
	var builds := guide.build_count
	for gate in [park, metro]:
		var is_park: bool = gate == park
		_require(guide.hint(arcade, gate, false, false).is_empty(), "Locked area has a hint")
		_require(not guide.hint(arcade, gate, true, true).is_empty(), "Unlocked area not reachable")
		var partial := guide.hint(arcade, gate, true, false)
		_require(partial.is_empty() != is_park, "Independent gate state ignored")
		_require(guide.hint(arcade, gate, false, false).is_empty(), "Relocked goal leaked a plan")
	_require(guide.build_count == builds, "Gate change rebuilt the whole grid")
	for invalid in [Vector2.INF, Vector2(NAN, 0), Vector2(0, 0), Vector2(10000000, 0)]:
		_require(guide.hint(arcade, invalid, false, false).is_empty(), "Accepted invalid destination")
		_require(guide.hint(invalid, arcade, false, false).is_empty(), "Accepted invalid origin")

func _prop(guide: Guide, pos: Vector2, goal: Vector2) -> void:
	var original := guide.hint(pos, goal, false, false)
	if not _require(not original.is_empty(), "Unavailable base route for prop test"):
		return
	var target: Vector2 = original.at
	var mid := pos.lerp(target, 0.5)
	if not _require(pos.distance_to(mid) > 1.65, "Initial leg too short to obstruct"):
		return
	var root_node := Node3D.new()
	var obstacle := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4, 1.8, 1.4)
	collision.shape = box
	obstacle.position = Vector3(mid.x, 0.9, mid.y)
	obstacle.add_child(collision)
	root_node.add_child(obstacle)
	street.add_child(root_node)
	var before := guide.build_count
	var next := await _wait_for(guide, pos, goal)
	if not _require(not next.is_empty() and guide.build_count == before + 1, "Added prop did not rebuild"):
		return
	_require(Geometry2D.get_closest_point_to_segment(mid, pos, next.at).distance_to(mid) > 1.0, "Guided through new box")
	var placement := obstacle.position
	obstacle.position = Vector3(1.0, 0.9, 1.0)
	for frame in 9:
		await physics_frame
	next = await _wait_for(guide, pos, goal)
	_require(guide.build_count == before + 2 and next.get("at") == target, "Moved prop left stale collision")
	obstacle.position = placement
	for frame in 9:
		await physics_frame
	next = await _wait_for(guide, pos, goal)
	_require(guide.build_count == before + 3 and next.get("at") != target, "Returning prop left no collision")
	collision.disabled = true
	for frame in 9:
		await physics_frame
	next = await _wait_for(guide, pos, goal)
	_require(guide.build_count == before + 4 and next.get("at") == target, "Disabled prop still blocking")
	root_node.queue_free()
	await process_frame
	await process_frame
	next = await _wait_for(guide, pos, goal)
	_require(guide.build_count == before + 5 and next.get("at") == target, "Removed prop failed to invalidate")

func _unreachable() -> void:
	var world := Node3D.new()
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 2.0, 40.0)
	collision.shape = box
	wall.add_child(collision)
	world.add_child(wall)
	root.add_child(world)
	var guide := Guide.new()
	guide.attach(world, {"bounds": [-10, -10, 10, 10]}, {})
	var start := Vector2(-4.0, 0.0)
	var goal := Vector2(4.0, 0.0)
	var result := await _wait_for(guide, start, goal)
	_require(result.is_empty(), "Cut through an impassable wall")
	for step in 200:
		_require(guide.hint(start, goal, false, false).is_empty(), "A failed plan leaked later")
	_require(guide.plan_count == 1 and guide.build_count == 1, "An unreachable goal replanned every frame")
	_require(guide.hint(start, Vector2.ZERO, false, false).is_empty(), "Goal hidden in box snapped through collision")
	guide.invalidate()
	guide.hint(start, goal, false, false)
	guide.shutdown()
	_require(not guide.pending(), "Shutdown leaked an active worker")
	world.queue_free()

func _run() -> void:
	if FileAccess.file_exists("user://dilli-progression-v1.txt"):
		push_error("Use an empty temporary profile")
		quit(1)
		return
	await _load_street()
	if not _require(street.missions != null and street.missions.availability == "all", "Complete mapped build required"):
		quit(1)
		return
	var guide: Guide = street.missions.walking
	var start: Vector2 = street.missions.stops["b-block.arcade"]
	var west: Vector2 = street.missions.stops["b-block.west-walk"]
	var park: Vector2 = street.missions.stops["central-park.path"]
	var metro := _at(street.mapped_data.approaches["rajiv-chowk"].at)
	for n in 12:
		street.missions.present()
		await physics_frame
	_require(guide.build_count == 0 and guide.plan_count == 0, "No navigation work allowed for free roam")
	var began := Time.get_ticks_usec()
	var hint := guide.hint(start, west, false, false)
	var pause := Time.get_ticks_usec() - began
	_require(guide.pending() and hint.is_empty(), "First solve blocked caller or sent speculative advice")
	hint = await _wait_for(guide, start, west)
	var total := Time.get_ticks_usec() - began
	print("GUIDE_COST first_snapshot_us=", pause, " first_answer_wall_us=", total)
	if not _require(not hint.is_empty() and not hint.direct, "First route not found or straight through street props"):
		quit(1)
		return
	_verify_route(guide, false)
	var cache: Array[int] = []
	for i in 320:
		await physics_frame
		var p := start.lerp(hint.at, float(i) * 0.001)
		var t := Time.get_ticks_usec()
		var next := guide.hint(p, west, false, false)
		cache.append(Time.get_ticks_usec() - t)
		_require(not next.is_empty(), "Missing steady-state hint")
	_report("walking", cache)
	_require(guide.build_count == 1 and guide.plan_count == 1, "Rebuilt or repeatedly planned while on route")
	var plans: Array[int] = []
	for i in 24:
		var goal := park if i % 2 == 0 else west
		var t := Time.get_ticks_usec()
		hint = guide.hint(start, goal, true, false)
		plans.append(Time.get_ticks_usec() - t)
		if i == 0:
			_verify_route(guide, true)
		_require(not hint.is_empty(), "Switching goals lost a plan")
	_report("new_destination", plans)
	_access(guide, start, park, metro)
	await _prop(guide, start, west)
	await _unreachable()
	if failure == 0:
		print("DILLI_GUIDANCE_CHECKS_OK")
	quit(failure)
