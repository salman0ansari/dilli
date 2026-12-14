extends "res://tests/pocket_walks.gd"
## The former west cut and the short continuation share the original pavers.
## Projected positions © OpenStreetMap contributors; see docs/charkha-overlook.md.
const Overlook := preload("res://charkha_overlook.gd")
const WEST := [
	[209.48, -62.12], [201.80, -54.61], [185.90, -72.03], [179.89, -78.67],
	[175.62, -80.88], [171.51, -80.88], [168.35, -80.41], [163.97, -79.18],
	[153.86, -74.14], [148.66, -71.55], [136.46, -65.48], [106.49, -49.93], [66.0, -30.39718]
]
const PIN := Vector2(41.20, -2.08)
const FIRST := Vector2(106.49, -49.93)
const LAST := Vector2(59.87, -27.44)
const RR2 := [Vector2(101.62,-55.98), Vector2(85.41,-47.57), Vector2(56.82,-31.42)]
var site: StaticBody3D
var rim := PackedVector2Array()

func _review() -> void:
	site = street.get_node_or_null("CharkhaOverlook") as StaticBody3D
	if not _require(site != null and Overlook.fits(street.mapped_data), "Missing reviewed terrace"): return
	var stale: Dictionary = street.mapped_data.duplicate(true)
	stale.bounds[0] += 0.01
	_require(not Overlook.fits(stale), "Shifted west cut")
	stale.bounds[0] -= 0.01
	stale.crossings.clear()
	_require(not Overlook.fits(stale) and not Overlook.fits({}), "Stale route")
	_require(_matches(Overlook.PATH, [WEST_RIM[12]] + WEST), "Map trace left the tested route")
	_require(Traces.WEST[11] == Overlook.PATH[0], "Missed the west fork")
	rim = Overlook.outline()
	var seam := Vector2(street.mapped_data.bounds[0], -40.76639493)
	for p in rim:
		_require(p.distance_to(seam) < 25.0 and p.distance_to(LAST) > 6.0, "Beyond approved cap")
		_require(p.distance_to(Geometry2D.get_closest_point_to_segment(p, FIRST, LAST)) <= 1.025, "Side off paving")
	_check_shell()
	_check_art()

func _check_shell() -> void:
	var space := street.get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = 0.33
	shape.height = 1.86
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	var probes := 0
	var clearance := INF
	var end := _at(WEST[-1])
	# Slightly larger than the real capsule, including the seam join.
	for j in 901:
		var p := FIRST.lerp(end, j / 900.0)
		query.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 1.0, p.y))
		if not _require(space.intersect_shape(query, 1).is_empty(), "Blocked walking line at %s" % p): return
		for i in 2:
			clearance = minf(clearance, p.distance_to(Geometry2D.get_closest_point_to_segment(p, RR2[i], RR2[i+1])) - 4.875)
	_require(clearance > 0.52, "Entered the inferred lane")
	# At most 5 cm between probes, including the Outer Circle arm. Check
	# the three retained wall pieces on their full spans, not just near spawn.
	var boundary := PackedVector2Array([Vector2(Overlook.CUT, -359.49936)])
	boundary.append_array(Overlook.Regal.outline(rim))
	# Check the previously solid section up to and beyond each end
	# of the second slot. Its lateral boundaries are already above.
	boundary.append(Vector2(Overlook.CUT, 72.323374))
	var slot := boundary.size() - 1
	boundary.append(Vector2(Overlook.CUT, 74.638058))
	boundary.append(Vector2(Overlook.CUT, 157.72))
	for i in boundary.size() - 1:
		if i == slot: continue
		var a := boundary[i]
		var b := boundary[i+1]
		var steps := ceili(a.distance_to(b) / 0.05)
		var n := a.direction_to(b).orthogonal() * 0.12
		for j in steps+1:
			var point := a.lerp(b, float(j) / steps)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(point.x+n.x, 1, point.y+n.y), Vector3(point.x-n.x, 1, point.y-n.y))
			ray.hit_from_inside = true
			var hit := space.intersect_ray(ray)
			if not _require(not hit.is_empty(), "Gap in wall at %s" % point): return
			probes += 1
	print("OVERLOOK_SHELL centre=901 boundary=", probes, " lane_clearance=", clearance)

func _check_art() -> void:
	var art := site.get_node("Charkha") as MeshInstance3D
	_require(Vector2(art.position.x, art.position.z) == PIN, "Moved artwork toward viewer")
	_require(art.get_aabb().size.is_equal_approx(Vector3(9, 4.7524, 6)), "Changed platform")
	var count := 0
	var bounds := AABB()
	for child: MeshInstance3D in [art, site.get_node("TerraceEdge")]:
		for i in child.mesh.get_surface_count():
			var batch := child.mesh.surface_get_arrays(i)
			var idx: PackedInt32Array = batch[Mesh.ARRAY_INDEX]
			var v: PackedVector3Array = batch[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = batch[Mesh.ARRAY_NORMAL]
			for j in range(0,idx.size(),3):
				var a := v[idx[j]]
				var n := (v[idx[j+2]] - a).cross(v[idx[j+1]] - a).normalized()
				if not _require(n.dot(normals[idx[j]]) > 0.99, "Inverted or degenerate face"): return
				count += 1
			for point in v:
				var q := child.to_global(point)
				var at := Vector2(q.x,q.z)
				if not _require(at.x < 85.0 and at.distance_to(Geometry2D.get_closest_point_to_segment(at,FIRST,LAST)) > 3.0, "Art crossed the old cut or walk"): return
				if child == art and i == 1: bounds = bounds.expand(point)
	_require(absf(bounds.size.x - 7.9248) < 0.001 and absf(bounds.size.y - 3.9624) < 0.001, "Changed monument envelope")
	_require(count > 1000 and count < 16000, "Unexpected mesh budget")
	print("OVERLOOK_ART pin=", PIN, " steel=", bounds.size, " triangles=", count)

func _contact(origin: Vector2, aim: Vector2) -> bool:
	if not await _walk([[origin.x, origin.y]]): return false
	var player: CharacterBody3D = street.walker
	player.look_at(Vector3(aim.x, player.position.y, aim.y), Vector3.UP)
	_forward(true)
	for i in 80:
		await physics_frame
		var before := _position()
		street._physics_process(1.0 / Engine.physics_ticks_per_second)
		walked += before.distance_to(_position())
		if player.is_on_wall(): break
	_forward(false)
	var p := _position()
	var gap := INF
	for i: int in [0, 2]:
		gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, rim[i], rim[i+1])))
	if not _require(player.is_on_wall() and player.is_on_floor() and Geometry2D.is_point_in_polygon(p, rim), "Escaped spur"): return false
	if not _require(absf(gap - 0.39) < 0.025 and street.missions.gate_notice.is_empty(), "Unexpected wall contact"): return false
	print("OVERLOOK_STOP at=", p, " distance=", gap)
	return await _walk([[origin.x, origin.y]])

func _check_advice() -> bool:
	var guide = street.missions.walking
	var goal: Vector2 = street.missions.stops[street.missions.state.next.stop]
	var old := FileAccess.get_sha256(SAVE)
	var result: Dictionary = guide.hint(_position(), goal, false, false)
	while guide.pending():
		await process_frame
		result = guide.hint(_position(), goal, false, false)
	if not _require(result.get("at") == Overlook.REJOIN, "Missing return leg: %s" % result): return false
	if not _walk_back_safe(guide,goal): return false
	if not await _walk([[result.at.x, result.at.y]]): return false
	var next: Dictionary = guide.hint(_position(), goal, false, false)
	if not _require(not next.is_empty() and next.at != result.at and next.metres < result.metres, "No handoff to the ring"): return false
	_require(FileAccess.get_sha256(SAVE) == old and not _is_open("central-park") and not _is_open("rajiv-chowk"), "Detour changed job")
	if failure == 0: print("OVERLOOK_GUIDE_OK rejoin=", _position(), " next=", next.at, " metres=", next.metres)
	return failure == 0

func _walk_back_safe(guide, goal: Vector2) -> bool:
	var park: Vector2 = street.missions.stops["central-park.path"]
	if not _require(guide.hint(_position(), park, false, false).is_empty(), "Locked-area route"): return false
	if not _require(guide.hint(PIN, goal, false, false).is_empty(), "Routed from fenced grounds"): return false
	return _require(guide.hint(_position(), goal, false, false).get("at") == Overlook.REJOIN, "Lost return")

func _visit() -> bool:
	var start := _position()
	var state: Dictionary = street.missions.state.duplicate(true)
	var guide_check := OS.get_cmdline_user_args().has("--check-overlook-guide")
	if not await _walk(routes.arrival): return false
	if guide_check: _interact()
	var trace: Array = routes.park.slice(1,4) + WEST_RIM.slice(0,13) + WEST
	if not await _walk(trace): return false
	var stop := _position()
	print("OVERLOOK_TURN actual_m=", walked, " stop=", stop, " eye=", street.camera.global_position, " range=", stop.distance_to(PIN))
	if not _require(stop.distance_to(PIN) > 37.60 and stop.distance_to(PIN) < 37.80, "Unverified view"): return false
	if guide_check: return await _check_advice()
	await _face("overlook", PIN, 3.1)
	_hold(true)
	await _face("overlook-map", PIN, 3.1)
	if not await _inspect_pins(): return false
	var m: Control = street.pocket_map
	_require(m._spur == Overlook.Regal.outline(rim) and Geometry2D.is_point_in_polygon(stop, m._outline_game), "Off the map")
	_require(not Geometry2D.is_point_in_polygon(PIN, m._outline_game), "Advertised a venue visit")
	_hold(false)
	_interact()
	if not await _contact_cases(): return false
	if not await _walk(_reverse(trace) + _reverse(routes.arrival)): return false
	_require(_position().distance_to(start) < 0.09, "Failed return")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Changed access")
	_require(street.missions.state == state and street.missions.walking.build_count == 0, "Changed jobs")
	_require(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE+".palika-v1"), "Wrote progress")
	if failure == 0: print("OVERLOOK_RETURN_OK metres=", walked, " return=", _position())
	return failure == 0

func _contact_cases() -> bool:
	var axis := FIRST.direction_to(LAST)
	var normal := Vector2(axis.y,-axis.x)
	var near := Overlook.SEAM + axis*22.9 + normal*0.20
	# The old end cap opens onto the new walk. Both retained sides must
	# still stop the player in the taper as well as at the midpoint.
	for s: float in [-1.0, 1.0]:
		if not await _contact(near, near + normal*s): return false
	var centre := Overlook.SEAM + axis*11.5
	for s: float in [-1.0, 1.0]:
		if not await _contact(centre, centre + normal*s): return false
	return true
