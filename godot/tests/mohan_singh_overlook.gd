extends "res://tests/regal_walk.gd"
## Real keyboard W from B spawn when opted in; stock checks never move spawn.
const Site := preload("res://mohan_singh_overlook.gd")
const MAP_PIN := Vector2(-63.371, 79.004)
const JUNCTION := Vector2(-30.82, -22.19) # inside an existing building collider
var branch: Site

func _review() -> void:
	site = street.get_node_or_null("CharkhaOverlook") as StaticBody3D
	if not _require(site != null and site.has_node("OuterCircleWalk") and site.has_node("RegalPortico"),
			"Missing existing Regal route"): return
	var road := Regal.sides(Overlook.outline())[0]
	_require(Site.fits(road, Site.SHA) and not Site.fits(road, "stale"),
		"Reviewed portal pin failed closed incorrectly")
	var shifted := road.duplicate()
	shifted[Site.ENTRY_LEG] += Vector2(0.3, 0)
	_require(not Site.fits(shifted, Site.SHA), "Accepted a shifted existing wall")
	branch = site.get_node_or_null("MohanSinghOverlook") as Site
	var enabled := OS.get_cmdline_user_args().has("--mohan-overlook")
	if not _require((branch != null) == enabled, "Opt-in geometry not matched to launch option"): return
	var fork_next: Vector2 = Site.LINE[1]
	var mouth := _wall_ray(Site.FORK, Site.FORK.lerp(fork_next, 0.28))
	if not enabled:
		_require(mouth.get("collider") == site, "The stock Regal wall opened without opt-in")
		if failure == 0:
			print("DILLI_MOHAN_FLAG_OFF_WALL_CLOSED")
		return
	if not _require(mouth.is_empty(), "Retained curb blocks the approved new fork"): return
	_require(branch.contains(Site.VIEW) and not branch.contains(MAP_PIN)
		and not branch.contains(JUNCTION) and not branch.contains(Vector2(-0.69, 14.50)),
		"Advertised building, stale junction, or island steps as accessible")
	var back := branch.return_to_regal(Site.VIEW)
	_require(back.size() >= 10 and back[-1] == Site.FORK, "Missing return spine")
	var face := branch.get_node_or_null("MohanSinghFittedFascia") as MeshInstance3D
	if not _require(face != null and face.mesh.get_surface_count() == 1 and face.get_child_count() == 1,
			"Wrong closed market exterior fitting"): return
	var plaque := face.get_child(0) as Label3D
	_require(plaque != null and plaque.text == "MOHAN SINGH PLACE" and not plaque.double_sided
			and not plaque.no_depth_test and plaque.billboard == BaseMaterial3D.BILLBOARD_DISABLED
			and face.transform.basis.z.dot(Vector3(-10.97, 0.0, -21.67).normalized()) > 0.9999
			and face.transform.basis.z.dot(Vector3(Site.VIEW.x - face.position.x, 0.0,
				Site.VIEW.y - face.position.z).normalized()) > 0.55
			and face.find_children("*", "CollisionShape3D", true, false).is_empty(),
		"Expected one visible street-facing fascia without an entry or collider")
	var length := 0.0
	var probes := 0
	var shell := CylinderShape3D.new()
	shell.radius = 0.44
	shell.height = 1.70
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = shell
	shape.exclude = [street.walker.get_rid()]
	var space := street.get_world_3d().direct_space_state
	for i in range(1, Site.LINE.size()):
		var a: Vector2 = Site.LINE[i - 1]
		var b: Vector2 = Site.VIEW if i == Site.LINE.size() - 1 else Site.LINE[i]
		length += a.distance_to(b)
		var count := ceili(a.distance_to(b) / 0.18)
		for j in count + 1:
			var p := a.lerp(b, float(j) / count)
			shape.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 1.0, p.y))
			if not _require(space.intersect_shape(shape, 1).is_empty(), "Swept shape blocked at %s" % p):
				return
			var floor := _wall_ray(p, p, 0.20, -0.05)
			if not _require(not floor.is_empty() and absf(floor.position.y) < 0.002,
					"Missing level collision floor at %s" % p): return
			probes += 1
		for side: PackedVector2Array in branch.sides:
			var p := a.lerp(b, 0.5)
			var rim := side[i - 1].lerp(side[i], 0.5)
			if not _require(_wall_ray(p, p.lerp(rim, 1.15)).get("collider") == branch,
					"Unexpected exit from branch leg %d" % i): return
	_require(absf(length - 83.861) < 0.006 and _wall_ray(Site.VIEW, JUNCTION).get("collider") == branch,
		"Moved viewpoint or opened the deliberately blocked cap")
	if failure == 0:
		print("DILLI_MOHAN_GEOMETRY_OK floor_and_shape_probes=", probes, " side_rays=", 2 * (Site.LINE.size() - 1), " length=", length)

func _wall_ray(a: Vector2, b: Vector2, y0 := 0.95, y1 := 0.95) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(a.x, y0, a.y), Vector3(b.x, y1, b.y))
	query.exclude = [street.walker.get_rid()]
	return street.get_world_3d().direct_space_state.intersect_ray(query)

func _visit() -> bool:
	if branch == null or OS.get_cmdline_user_args().has("--check-mohan-geometry"):
		return failure == 0
	var state: Dictionary = street.missions.state.duplicate(true)
	var start := _position()
	var fixed := Engine.get_physics_frames()
	var t0 := Time.get_ticks_usec()
	if not _require(start.distance_to(Vector2(267.9319, -310.9745)) < 0.1, "Wrong ordinary B spawn"): return false
	var known: Array = routes.arrival + routes.park.slice(1, 4) + WEST_RIM.slice(0, 13) + WEST + CENTRE.slice(0, 10)
	if not await _walk(known): return false
	var fork_distance := walked
	print("DILLI_MOHAN_NORMAL_B_TO_FORK metres=", walked, " at=", _position())
	var trace: Array = []
	for p: Vector2 in Site.LINE.slice(1, -1):
		trace.append([p.x, p.y])
	trace.append([Site.VIEW.x, Site.VIEW.y])
	for stop in trace.size():
		if not await _walk([trace[stop]]): return false
		if stop in [1, 8]:
			print("DILLI_MOHAN_MARKED_CROSSING player=", _position(), " grounded=", street.walker.is_on_floor())
	if not _require(branch.contains(_position()) and street.walker.is_on_floor()
			and absf(walked - fork_distance - 83.861) < 0.75, "Wrong reached overlook or length"): return false
	print("DILLI_MOHAN_VIEW_REACHED metres=", walked - fork_distance, " eye=", street.camera.global_position)
	_hold(true)
	await process_frame
	var map: Control = street.pocket_map
	var at: Vector2 = map._project(_position())
	_require(map.visible and map._mohan == branch and at.x > 10.0 and at.x < map._paper.size.x - 10.0,
		"Overlook is off the live pocket map")
	_hold(false)
	_interact()
	var player := street.walker as CharacterBody3D
	player.look_at(Vector3(Site.CAP.x, player.global_position.y, Site.CAP.y), Vector3.UP)
	_forward(true)
	for i in 50:
		await physics_frame
		street._physics_process(1.0 / Engine.physics_ticks_per_second)
		if player.is_on_wall(): break
	_forward(false)
	if not _require(player.is_on_wall() and player.is_on_floor() and branch.contains(_position())
			and _position().distance_to(Site.CAP) > 0.35, "Ordinary W escaped the blocked end"): return false
	print("DILLI_MOHAN_CAP_CONTACT at=", _position())
	if not await _walk(_reverse(trace) + [[Site.FORK.x, Site.FORK.y]] + CENTRE.slice(10)): return false
	_require(street.walker.is_on_floor() and _position().distance_to(Regal.VISTA) < 0.09,
		"Old Regal viewpoint no longer reachable after returning")
	_require(street.missions.state == state and street.missions.gate_notice.is_empty()
		and not _is_open("central-park") and not _is_open("rajiv-chowk")
		and not _is_open("palika-terrace") and street.missions.walking.build_count == 0
		and street.missions.walking.plan_count == 0, "Altered state, locks, or planner during free roam")
	_require(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".palika-v1"),
		"Overlook wrote progression")
	var ticks := Engine.get_physics_frames() - fixed
	if failure == 0:
		print("DILLI_MOHAN_NORMAL_B_OUT_BACK_REGAL_OK metres=", walked, " physics=", ticks,
			" sim_s=", float(ticks) / Engine.physics_ticks_per_second,
			" controller_wall_s=", float(Time.get_ticks_usec() - t0) / 1000000.0)
	return failure == 0
