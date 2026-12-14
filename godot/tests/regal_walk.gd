extends "res://tests/pocket_walks.gd"
## Player-controller route from B Block. Ground survey is not implied.
## Map positions © OpenStreetMap contributors; see docs/regal-outer-circle.md.
const Overlook := preload("res://charkha_overlook.gd")
const Regal := preload("res://regal_walk.gd")
const WEST := [
	[209.48, -62.12], [201.80, -54.61], [185.90, -72.03], [179.89, -78.67],
	[175.62, -80.88], [171.51, -80.88], [168.35, -80.41], [163.97, -79.18],
	[153.86, -74.14], [148.66, -71.55], [136.46, -65.48], [106.49, -49.93], [66.0, -30.39718]
]
const REAL_RR2 := [
	Vector2(101.62, -55.98), Vector2(85.41, -47.57), Vector2(56.82, -31.42),
	Vector2(37.01, -20.22), Vector2(26.67, -14.87), Vector2(4.11, -3.24)
]
const OUTER := [
	Vector2(94.48, 96.55), Vector2(62.11, 60.90), Vector2(32.31, 29.04),
	Vector2(16.87, 11.38), Vector2(4.11, -3.24)
]
const FENCE := [
	Vector2(113.08, 97.52), Vector2(28.38, 2.30), Vector2(28.13, -4.15),
	Vector2(31.17, -9.00), Vector2(58.37, -22.73), Vector2(68.61, -10.67),
	Vector2(73.74, -14.74)
]
const CENTRE := [
	[65.62131, -29.950804], [60.254708, -26.68185], [39.728652, -15.118985],
	[33.570321, -11.916144], [30.291808, -10.265104], [29.156462, -9.678618],
	[26.51, -6.49], [25.30, -2.25], [25.38, 1.52], [26.22, 4.63], [26.47, 5.52],
	[28.47, 8.78], [64.09569, 47.831665]
]
var site: StaticBody3D
var limits: Array[PackedVector2Array]
var outline: PackedVector2Array

func _distance(p: Vector2, line: Array) -> float:
	var gap := INF
	for i in range(1, line.size()):
		gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i-1], line[i])))
	return gap

func _lane(p: Vector2) -> float:
	return minf(_distance(p, REAL_RR2) - 4.875, _distance(p, OUTER) - 6.5)

func _review() -> void:
	site = street.get_node_or_null("CharkhaOverlook") as StaticBody3D
	if not _require(site != null and site.has_node("OuterCircleWalk"), "Missing outer walk"): return
	_require(_matches(Regal.LINE, CENTRE), "Route diverged")
	limits = Regal.sides(Overlook.outline())
	outline = Regal.outline(Overlook.outline())
	var space := street.get_world_3d().direct_space_state
	var test := CylinderShape3D.new()
	test.radius = 0.44
	test.height = 1.86
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = test
	var road_gap := INF
	var fence_gap := INF
	var mid := INF
	var shots := 0
	for i in range(1, CENTRE.size()):
		var a := _at(CENTRE[i-1])
		var b := _at(CENTRE[i])
		var steps := ceili(a.distance_to(b) / 0.035)
		for j in steps+1:
			var k := float(j)/steps
			var p := a.lerp(b, k)
			mid = minf(mid, _lane(p))
			var left := limits[0][i-1].lerp(limits[0][i], k)
			var right := limits[1][i-1].lerp(limits[1][i], k)
			road_gap = minf(road_gap, _lane(left))
			fence_gap = minf(fence_gap, _distance(right, FENCE))
			query.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 1.0, p.y))
			if not _require(space.intersect_shape(query, 1).is_empty(), "Blocked walk at %s" % p): return
			for edge in [left, right]:
				var to: Vector2 = p.lerp(edge, 1.08)
				var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, 1, p.y), Vector3(to.x, 1, to.y))
				if not _require(space.intersect_ray(ray).get("collider") == site, "Side outlet at %s" % p): return
				shots += 1
	_require(mid > 0.732 and road_gap > 0.051 and fence_gap > 0.74, "Flare reached a lane or fence")
	print("REGAL_LIMITS rays=", shots, " centre=", mid, " lane=", road_gap, " fence=", fence_gap)
	_check_mesh()

func _contact(from: Vector2, aim: Vector2) -> bool:
	if not await _walk([[from.x, from.y]]): return false
	var player: CharacterBody3D = street.walker
	player.look_at(Vector3(aim.x, player.position.y, aim.y), Vector3.UP)
	_forward(true)
	var margin := INF
	for i in 50:
		await physics_frame
		var before := _position()
		street._physics_process(1.0 / Engine.physics_ticks_per_second)
		walked += before.distance_to(_position())
		margin = minf(margin, _lane(_position()) - 0.32)
		if player.is_on_wall(): break
	_forward(false)
	var p := _position()
	if not _require(player.is_on_wall() and player.is_on_floor() and Geometry2D.is_point_in_polygon(p, outline), "Broke the edge at %s" % p): return false
	if not _require(margin > 0.075 and _distance(p, FENCE) > 0.94 and street.missions.gate_notice.is_empty(), "Touched the road, fence or locked zone"): return false
	print("REGAL_CONTACT at=", p, " capsule_lane_gap=", margin)
	return await _walk([[from.x, from.y]])

func _visit() -> bool:
	var start := _position()
	var state: Dictionary = street.missions.state.duplicate(true)
	var guide_check := OS.get_cmdline_user_args().has("--check-regal-guide")
	if not await _walk(routes.arrival): return false
	if guide_check: _interact()
	var trace: Array = routes.park.slice(1, 4) + WEST_RIM.slice(0, 13) + WEST
	if not await _walk(trace): return false
	print("REGAL_CHARKHA actual_m=", walked, " eye=", street.camera.global_position)
	for i in CENTRE.size():
		if not await _walk([CENTRE[i]]): return false
		if i == 1: await _face("flare", _at(CENTRE[2]), -1.53)
		if i == 7 and not guide_check:
			_hold(true)
			if not await _inspect_pins(): return false
			var m_at_bend: Control = street.pocket_map
			_require(m_at_bend._project(_position()).x >= 12.0, "Arrow lost at west edge")
			_hold(false)
		if i == 9: await _face("turn", _at(CENTRE[-1]), -3.9)
	print("REGAL_ARRIVAL metres=", walked, " eye=", street.camera.global_position, " range=", _position().distance_to(Regal.PIN))
	if not _require(absf(_position().distance_to(Regal.PIN)-49.333) < 0.08, "Moved stop"): return false
	if guide_check: return await _guidance()
	await _face("arrival", Regal.PIN, 11.6)
	_hold(true)
	await _face("arrival-map", Regal.PIN, 11.6)
	if not await _inspect_pins(): return false
	var m: Control = street.pocket_map
	_require(m._spur == outline and Geometry2D.is_point_in_polygon(_position(), m._outline_game), "Walk off the map")
	for p: Vector2 in [Regal.PIN, Vector2(41.20, -2.08)]:
		_require(not Geometry2D.is_point_in_polygon(p, m._outline_game), "Advertised an entrance")
	_hold(false)
	_interact()
	for side in limits:
		if not await _contact(Regal.VISTA, side[CENTRE.size()-1]): return false
	for i in range(CENTRE.size()-2, -1, -1):
		var p := _at(CENTRE[i])
		if not await _walk([CENTRE[i]]): return false
		if i in [0, 1, 2, 3, 5, 6, 9, 11]:
			for side in limits:
				if not await _contact(p, side[i]): return false
	if not await _walk(_reverse(trace) + _reverse(routes.arrival)): return false
	_require(_position().distance_to(start) < 0.09, "Failed return")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Changed access")
	_require(street.missions.state == state and street.missions.walking.build_count == 0, "Changed jobs")
	_require(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE+".palika-v1"), "Wrote progress")
	if failure == 0: print("REGAL_RETURN_OK metres=", walked, " return=", _position())
	return failure == 0

func _guidance(first := Vector2(28.47, 8.78), minimum := 8) -> bool:
	var guide = street.missions.walking
	var goal: Vector2 = street.missions.stops[street.missions.state.next.stop]
	var old := FileAccess.get_sha256(SAVE)
	var hint: Dictionary = guide.hint(_position(), goal, false, false)
	while guide.pending():
		await process_frame
		hint = guide.hint(_position(), goal, false, false)
	if not _require(hint.get("at") == first, "First leg didn't turn back along Outer Circle"): return false
	var park: Vector2 = street.missions.stops["central-park.path"]
	if not _require(guide.hint(_position(), park, false, false).is_empty(), "Routed to locked park"): return false
	for offpath: Vector2 in [Regal.PIN, Vector2(41.20,-2.08), Vector2(16.87,11.38), Vector2(22.85,-9.44), Vector2(26.67,-14.87), Vector2(68.77,-16.41)]:
		if not _require(guide.hint(offpath, goal, false, false).is_empty(), "Routed out of bounds at %s" % offpath): return false
	var previous := INF
	var turns := 0
	# Do not use the known route to go home. Follow only the live hints
	# using the player controller, until the mainland grid takes over.
	while Geometry2D.is_point_in_polygon(_position(), outline):
		hint = guide.hint(_position(), goal, false, false)
		if not _require(not hint.is_empty() and hint.metres < previous and turns < 23, "Lost off-grid advice at %s" % _position()): return false
		var to: Vector2 = hint.at
		if not _require(Regal.clear_of_sides(_position(), to, outline), "Advice cut the corner"): return false
		previous = hint.metres
		if not await _walk([[to.x, to.y]]): return false
		turns += 1
	var next: Dictionary = guide.hint(_position(), goal, false, false)
	_require(not next.is_empty() and next.metres < previous and turns >= minimum, "No handoff to original guide")
	_require(not old.is_empty() and FileAccess.get_sha256(SAVE) == old and not FileAccess.file_exists(SAVE+".palika-v1"), "Changed saved job")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Detour changed access")
	if failure == 0: print("REGAL_GUIDE_OK legs=", turns, " rejoin=", _position(), " next=", next.at)
	return failure == 0

func _check_mesh() -> void:
	var face := site.get_node_or_null("RegalPortico") as MeshInstance3D
	var path := site.get_node_or_null("OuterCircleWalk") as MeshInstance3D
	if not _require(face != null and path != null and face.get_child_count() == 1, "Missing frontage"): return
	var midpoint := Vector3(49.06, 0, 63.19)
	var normal := (Vector3(16.5, 0, -14.8)).normalized()
	if not _require(face.position.distance_to(midpoint) < 0.001 and face.basis.z.dot(normal) > 0.9999, "Portico left way/103176783"): return
	var nameplate := face.get_child(0) as Label3D
	if not _require(nameplate != null and nameplate.text == "REGAL" and not nameplate.double_sided and not nameplate.no_depth_test and nameplate.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "Invalid fascia"): return
	var distance := INF
	var counts := []
	for piece: MeshInstance3D in [path, face]:
		_require(piece.mesh.get_surface_count() == 2, "Unexpected batch count")
		var count := 0
		for i in piece.mesh.get_surface_count():
			var batch := piece.mesh.surface_get_arrays(i)
			var idx: PackedInt32Array = batch[Mesh.ARRAY_INDEX]
			var v: PackedVector3Array = batch[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = batch[Mesh.ARRAY_NORMAL]
			for j in range(0, idx.size(), 3):
				var a := v[idx[j]]
				var n := (v[idx[j+2]]-a).cross(v[idx[j+1]]-a).normalized()
				if not _require(n.dot(normals[idx[j]]) > 0.99, "Degenerate or reversed face"): return
				if piece == path and i == 0 and not _require(n.y > 0.999, "Missing pavement top"): return
				count += 1
			if piece != face: continue
			for q in v:
				var p := face.to_global(q)
				distance = minf(distance, _lane(Vector2(p.x, p.z)))
				if not _require(absf(q.x) <= 11.08 and q.y >= -0.001 and q.y < 14.7 and q.z <= 1.73 and q.z >= -6.0, "Projection out of range"): return
		counts.append(count)
	_require(counts[0] == 852 and counts[1] < 8000 and distance > 2.50, "Mesh budget or road clearance")
	print("REGAL_MESH paving=", counts[0], " facade=", counts[1], " lane_clearance=", distance)
