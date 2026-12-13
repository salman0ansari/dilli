extends "res://tests/mission_route.gd"
## Each case needs a fresh profile. The optional model must be local and pinned.
const STEP := 1.0 / 60.0
const UPDATES := 7500

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--journey"):
		# Exercise the unmodified acceptance journey and both reloads. The
		# overridden _load_street checks the actor on each new street instance.
		await super._run()
		return
	if not _require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Use a disposable empty profile"):
		quit(1)
		return
	var start := Time.get_ticks_usec()
	await _load_street()
	var elapsed := (Time.get_ticks_usec() - start) / 1000.0
	var actor := street.get_node_or_null("IllustrativeWalker")
	if actor == null or failure != 0:
		print("DILLI_TEST_WALKER_OFF load_ms=%.1f" % elapsed)
		quit(failure)
		return
	_require(actor.find_children("*", "CollisionObject3D", true, false).is_empty(), "Unexpected collision body")
	_require(actor.find_children("*", "CollisionShape3D", true, false).is_empty(), "Unexpected shape")
	_require(actor.find_children("*", "NavigationObstacle3D", true, false).is_empty(), "Unexpected navigation obstacle")
	_require(actor.find_children("*", "Skeleton3D", true, false).size() == 1, "Duplicate rigs")
	_require(actor.terrace.rail.size() == 405 and absf(actor.terrace.marks[-1] - 60.77987) < 0.001, "Wrong B Block course")
	_require(actor.promenade.rail.size() == 447 and absf(actor.promenade.marks[-1] - 67.03678) < 0.001, "Wrong D Block course")
	actor.set_process(false)
	print("DILLI_WALKER_LOAD_MS %.1f" % elapsed)
	for course: RefCounted in [actor.terrace, actor.promenade]:
		if course == actor.promenade:
			# A second observation point on the other side of the parking aisle.
			street.walker.global_position = Vector3(392.65, 0.068, -251.63)
		actor._place()
		if not _require(course == actor.active, "Wrong local track"): break
		_sweep(actor, course)
		if failure != 0: break
		await _pass_through(actor, course)
		if failure != 0: break
	if failure == 0:
		print("DILLI_TEST_WALKER_OK")
	quit(failure)

func _sweep(actor: Node3D, course: RefCounted) -> void:
	# Sampled shoe reach is just under 0.536 m. Query a slightly larger
	# cylinder, including between the columns, at every simulated step.
	var shape := CylinderShape3D.new()
	shape.radius = 0.55
	shape.height = 1.90
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.exclude = [street.walker.get_rid()]
	var space := street.get_world_3d().direct_space_state
	var unchanged: Dictionary = street.missions.state.duplicate(true)
	var before := _position()
	var peak_step := 0.0
	var peak_turn := 0.0
	var nearest_stop := INF
	var timings := PackedInt64Array()
	var wraps := 0
	for i in UPDATES:
		var a: Vector3 = actor.position
		var yaw: float = actor.rotation.y
		var d: float = course.metres
		var start := Time.get_ticks_usec()
		actor._process(STEP)
		timings.append(Time.get_ticks_usec() - start)
		var b: Vector3 = actor.position
		var xz := Vector2(b.x, b.z)
		query.transform = Transform3D(Basis.IDENTITY, b + Vector3.UP * 0.96)
		if not _require(space.intersect_shape(query, 1).is_empty(), "Walker crossed a collider at " + str(b)): break
		var advance := a.distance_to(b)
		peak_step = maxf(peak_step, advance)
		peak_turn = maxf(peak_turn, absf(angle_difference(yaw, actor.rotation.y)))
		if course.metres < d:
			wraps += 1
		for stop: Vector2 in street.missions.stops.values():
			nearest_stop = minf(nearest_stop, xz.distance_to(stop))
		if not _require(street.missions._zone_at(xz) == "b-block" and actor.visible, "Left the open block"):
			break
		if not _require(advance > 0.019 * course.pace and advance < 0.020 * course.pace and peak_turn < deg_to_rad(1.35), "Step or turn discontinuity"):
			break
		if not _require(absf(actor._motion.current_animation_position - course.seconds) < 0.0001, "Animation out of sync"):
			break
	timings.sort()
	_require(wraps >= 2 and nearest_stop > 3.2, "Incomplete sweep or close approach to story anchor")
	_require(before == _position(), "Actor moved the player")
	_require(unchanged == street.missions.state and street.missions.gate_notice.is_empty(), "Actor altered quest state")
	var guide: RefCounted = street.missions.walking
	_require(guide.build_count == 0 and guide.plan_count == 0, "Unexpected planner activity")
	_require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Unexpected disk save")
	print("DILLI_WALKER_STATS length_m=%.3f updates=%d median_us=%d p95_us=%d peak_us=%d wraps=%d step_m=%.6f turn_deg=%.4f anchor_m=%.4f" % [course.marks[-1], timings.size(), timings[timings.size()/2], timings[timings.size()*95/100], timings[-1], wraps, peak_step, rad_to_deg(peak_turn), nearest_stop])

func _load_street() -> void:
	await super._load_street()
	var args := OS.get_cmdline_user_args()
	var on := args.has("--illustrative-walker") and not args.has("--expect-skipped")
	var actor := street.get_node_or_null("IllustrativeWalker")
	_require(street.illustrative_walker == on and (actor != null) == on, "Wrong optional actor state")
	var label := street.find_child("PlaceCaption", true, false) as Label
	_require(label.text.contains("pedestrian") == on, "Wrong optional credit")
	if on and actor != null:
		_require(actor.visible and actor._motion.is_playing(), "Walker missing on arrival")
	elif not args.has("--illustrative-walker"):
		_require(not ResourceLoader.has_cached("res://background_walk.gd"), "Script loaded by default")

func _pass_through(actor: Node3D, course: RefCounted) -> void:
	# Cross the exact centre with the real CharacterBody and mapped collisions.
	# Only this disposable probe positions the camera, never the runtime actor.
	course.metres = course.marks[296]
	actor._place()
	var here: Vector2 = course.sample()
	var start: Vector2 = course.sample(-1.55)
	var end: Vector2 = course.sample(1.55)
	street.walker.global_position = Vector3(start.x, 0.068, start.y)
	_require(await _follow([[here.x, here.y]]), "Player blocked approaching walker")
	actor._place()
	_require(not actor.visible and _position().distance_to(here) < 0.14, "Camera entered the visible mesh")
	_require(await _follow([[end.x, end.y]]), "Player blocked exiting walker")
	actor._place()
	_require(actor.visible and actor._model.transparency == 0.0, "Actor did not return")
	_require(street.missions.state.active == null and street.missions.gate_notice.is_empty(), "Walk began a mission")
