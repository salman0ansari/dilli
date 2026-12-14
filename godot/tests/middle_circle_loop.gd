extends "res://tests/pocket_walks.gd"
## Scripted W, real player and public exterior, disposable profile only.
const Loop := preload("res://middle_circle_loop.gd")
const LOOKS := [
	[53.289499, -123.336982], [57.972061, -96.889839], [63.62, -158.60]
]
const APPROACH := [
	[177.0, -269.8], [164.8, -256.0], [156.34, -249.74], [153.44, -244.95],
	[151.65, -242.00], [148.56, -236.98], [128.1, -243.8], [116.8, -247.5],
	[97.1, -259.4], [94.8, -260.8], [89.87, -261.29]
]
# Independent checkpoints on both sidewalks and the two mapped
# crossings, with the A-side offsets from the geometry acceptance.
const CIRCUIT := [
	[86.48, -263.19], [84.67, -264.21], [83.10, -265.09], [79.56, -267.08],
	[72.67, -252.09], [62.84, -225.50], [56.66, -201.11], [51.61, -173.33],
	[50.90, -141.60], [54.99, -110.34], [60.30, -86.39], [66.32, -68.45],
	[68.44, -62.94], [74.01, -65.08], [75.74, -65.75], [77.72, -66.41],
	[79.44, -66.92], [71.71, -89.40], [66.05, -113.35], [63.60, -135.79],
	[63.31, -140.70], [63.62, -158.60], [64.02, -164.12], [64.91, -176.24],
	[68.52, -203.58], [73.70, -228.04], [78.51, -239.28], [84.45, -251.30],
	[87.55, -256.96], [87.66, -257.18], [89.87, -261.29],
]
var tile: Loop

func _review() -> void:
	tile = street.get_node_or_null("MiddleCircleLoop") as Loop
	if not _require(tile != null, "Pass --middle-circle on the reviewed terrace export"): return
	var stale: Dictionary = street.mapped_data.duplicate(true)
	stale.crossings.clear()
	var fallback := preload("res://street.gd").new()
	fallback.bind_exterior(stale)
	_require(not fallback.has_node("MiddleCircleLoop"), "Opened for stale layout")
	fallback.free()
	_require(tile.mesh_triangles == 62 and tile.sides.size() == 2, "Incorrect deck")
	_require(tile.north.distance_to(Vector2(-263.515520, -261.727207)) < 0.001, "North slot moved")
	_require(tile.south.distance_to(Vector2(-258.519340, -255.235048)) < 0.001, "A-side slot moved")
	for at in LOOKS:
		_require(tile.contains(_at(at)), "Lookout outside the playable strip")
	for at: Vector2 in [Vector2(62.0, -155.0), Vector2(84.0, -260.0), Vector2(49.11, -156.02), Vector2(70.785, -99.82)]:
		_require(not tile.contains(at), "Road, wall or building advertised as walkable")
	var paving := tile.get_node("MiddleCirclePaving") as MeshInstance3D
	var count := 0
	for surface in 2:
		var batch := paving.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = batch[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = batch[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = batch[Mesh.ARRAY_INDEX]
		count += indices.size() / 3
		for i in range(0, indices.size(), 3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i + 1]]
			var c := vertices[indices[i + 2]]
			_require((c - a).cross(b - a).normalized().dot(normals[indices[i]]) > 0.99, "Inverted deck")
			_require(maxf(a.x, maxf(b.x, c.x)) <= Loop.CUT + 0.001, "Deck overlaps base")
	_require(count == 62, "Unexpected deck faces")
	# Unconnected middle span stays solid when both nearby holes are open.
	for z: float in [-269.0, -260.0, -251.0]:
		var a := Vector3(89.0, 0.95, z)
		var b := Vector3(85.5, 0.95, z)
		var ray := PhysicsRayQueryParameters3D.create(a, b)
		ray.exclude = [street.walker.get_rid()]
		var hit := street.get_world_3d().direct_space_state.intersect_ray(ray)
		_require(not hit.is_empty() and absf(hit.position.x - Loop.CUT) < 0.15, "Wall gap at %s" % z)

func _visit() -> bool:
	var start := _position()
	var state: Dictionary = street.missions.state.duplicate(true)
	var approach_points: Array = routes.arrival + routes.west.slice(1) + APPROACH
	var active := OS.get_cmdline_user_args().has("--check-middle-guide")
	if OS.get_cmdline_user_args().has("--check-middle-seams") and not active:
		# Initialize at the verified mainland handoff. Both actual seam
		# traversals still use the game's normal keyboard controller.
		street.walker.global_position = Vector3(Loop.ANCHOR.x, 0.035, Loop.ANCHOR.y)
		street.walker.velocity = Vector3.ZERO
		for i in 5:
			await physics_frame
			street._physics_process(1.0 / Engine.physics_ticks_per_second)
		print("DILLI_MIDDLE_CIRCLE_SEAM_FIXTURE at=", _position())
		return await _smoke_seams(state)
	if not await _walk(routes.arrival): return false
	if active: _interact()
	if not await _walk(approach_points.slice(routes.arrival.size())): return false
	var distance := walked
	print("DILLI_MIDDLE_CIRCLE_APPROACH metres=", walked, " anchor=", _position())
	if active:
		return await _check_loop_guide()
	if not await _walk(CIRCUIT): return false
	print("DILLI_MIDDLE_CIRCLE_FORWARD metres=", walked - distance)
	_require(walked - distance > 432.0 and walked - distance < 437.0, "Walk length or route changed")
	var reverse := _reverse(CIRCUIT.slice(0, -1)) + [APPROACH[-1]]
	if not await _walk(reverse.slice(0, 10)): return false
	_hold(true)
	await process_frame
	var map: Control = street.pocket_map
	_require(map.visible and map._middle == tile and tile.contains(_position()), "Loop missing from opened map")
	_hold(false)
	if not await _walk(reverse.slice(10)): return false
	if not await _walk(_reverse(approach_points)): return false
	_require(_position().distance_to(start) < 0.09, "Wrong return")
	_require(street.missions.walking.build_count == 0, "Free walk started guidance")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Mainland locks changed")
	_require(street.missions.state == state and not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".palika-v1"), "Free walk touched progression")
	if failure == 0:
		print("DILLI_MIDDLE_CIRCLE_RETURN_OK metres=", walked)
	return failure == 0

func _smoke_seams(state: Dictionary) -> bool:
	# Traverse both portals twice from the synthetic mainland handoff.
	for side: Array in [CIRCUIT.slice(0, 3), [CIRCUIT[-2], CIRCUIT[-3], CIRCUIT[-4]]]:
		if not await _walk(side): return false
		if not _require(tile.contains(_position()) and street.walker.is_on_floor(), "Didn't reach tile side"): return false
		_hold(true)
		await process_frame
		var map: Control = street.pocket_map
		if not _require(map.visible and map._middle == tile, "Map doesn't show landed side"): return false
		_hold(false)
		if not await _walk(_reverse(side.slice(0, -1)) + [APPROACH[-1]]): return false
		if not _require(not tile.contains(_position()), "Didn't return through portal"): return false
		print("DILLI_MIDDLE_CIRCLE_SEAM_BIDIRECTIONAL ", side[-1])
	_require(street.missions.walking.build_count == 0 and street.missions.state == state, "Free roam started guide or changed state")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Mainland locks changed")
	_require(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".palika-v1"), "Wrote progress")
	if failure == 0:
		print("DILLI_MIDDLE_CIRCLE_SEAMS_OK")
	return failure == 0

func _check_loop_guide() -> bool:
	# Verify two directions independently and keep the same accepted errand.
	# Starting both traces & following guidance are ordinary controller input.
	var old_save := FileAccess.get_sha256(SAVE)
	for approach: Array in [CIRCUIT.slice(0, 8), _reverse(CIRCUIT.slice(22, -1))]:
		if not await _walk(approach): return false
		var guide = street.missions.walking
		var goal: Vector2 = street.missions.stops[street.missions.state.next.stop]
		var hints := 0
		while tile.contains(_position()):
			var hint: Dictionary = guide.hint(_position(), goal, false, false)
			var waits := 0
			while guide.pending() and waits < 3600:
				await process_frame
				hint = guide.hint(_position(), goal, false, false)
				waits += 1
			if not _require(not hint.is_empty() and hints < 35, "Guide did not leave the loop"): return false
			var next: Vector2 = hint.at
			if not await _walk([[next.x, next.y]]): return false
			hints += 1
		if not await _walk([APPROACH[-1]]): return false
		_require(guide._rejoin_at == Loop.ANCHOR, "Wrong guide cache key")
	_require(FileAccess.get_sha256(SAVE) == old_save, "Advice advanced the errand")
	if failure == 0:
		print("DILLI_MIDDLE_CIRCLE_GUIDE_OK")
	return failure == 0
