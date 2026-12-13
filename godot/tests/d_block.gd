extends "res://tests/arcade_exits.gd"
## Exterior game walk, not directions for crossing traffic. Map points
## © OpenStreetMap contributors, ODbL 1.0; see docs/d-block.md.
const SAVE := "user://dilli-progression-v1.txt"
# East along the outside path on 720546574, not through Central Park.
const EAST := [
	[287.46, -273.94], [306.88, -273.16], [331.93, -267.39], [347.75, -260.8],
	[362.85, -251.33], [367.28, -247.83], [371.24, -244.25], [375.18, -240.73], [378.66, -236.42]
]
# The actual unpainted crossing vertex (164675823); turn towards the
# entrance only on the far apron, then return to the paving (720735032).
const ROAD := [[383.40, -241.33], [390.20, -245.83]]
const APRON := [[390.63, -249.59], [392.74, -251.72]]
const PAVING := [[395.33, -249.23], [403.30, -254.39], [410.44, -260.41], [412.92, -261.39]]
# Pass through a real gap in the rendered colonnade, then come back
# outside via a second gap to the original sidewalk (1236278172).
const UNDER := [[414.68, -262.07], [416.01, -263.0], [421.13, -256.23], [423.16, -253.31]]
const SIDEWALK := [[421.73, -252.57], [421.05, -251.91], [418.81, -254.29], [412.92, -261.39]]

const Porch := preload("res://d_block.gd")

func _review() -> void:
	var data: Dictionary = street.mapped_data
	_require(Porch.fits(data) and not Porch.fits({}), "Wrong export accepted")
	var test := data.duplicate(true)
	for gate in test.landmarks:
		if gate.id == "node/928597607":
			gate.at[0] += 0.4
	_require(not Porch.fits(test), "Moved entrance accepted")
	test.landmarks = data.landmarks
	for site in test.crossings:
		if site.source_id == "way/164675823":
			site.painted = true
	_require(not Porch.fits(test), "Changed crossing accepted")
	test.crossings = data.crossings
	test.obstacles = []
	_require(not Porch.fits(test), "Missing bollard accepted")
	var gate := street.get_node_or_null("Gate3Exterior") as StaticBody3D
	if not _require(gate != null, "Missing D Block model"): return
	var plate := gate.get_node("Porch") as MeshInstance3D
	_require(plate.mesh.get_surface_count() == 4, "Unexpected batch count")
	var count := 0
	for i in plate.mesh.get_surface_count():
		var mesh := plate.mesh.surface_get_arrays(i)
		var v: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = mesh[Mesh.ARRAY_NORMAL]
		var f: PackedInt32Array = mesh[Mesh.ARRAY_INDEX]
		count += int(f.size() / 3.0)
		for j in range(0, f.size(), 3):
			var a := v[f[j]]
			var normal := (v[f[j+2]] - a).cross(v[f[j+1]] - a).normalized()
			if not _require(normal.dot(n[f[j]]) > 0.99 and a.y >= -0.001, "Invalid exterior face"): return
			# The parking aisle centreline passes through local X=9.495.
			var xs := [a.x, v[f[j+1]].x, v[f[j+2]].x]
			if not _require(xs.min() > -4.61 and (xs.max() < 6.1 or xs.min() > 13.1), "Paving reached a lane"): return
	_require(count > 0 and count < 5000, "Exceeded geometry budget")
	var boxes := 0
	var gap := INF
	var lights := 0
	for item in gate.get_children():
		if item is Label3D and item.text == "3":
			lights += 1
			_require(not item.double_sided and not item.no_depth_test and item.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "Mirrored or floating numeral")
		if not item is CollisionShape3D: continue
		boxes += 1
		if not _require(item.shape is BoxShape3D and not item.disabled, "Unsupported guide obstacle"): return
		var half: Vector3 = item.shape.size * 0.5
		gap = minf(gap, item.position.z - half.z)
		_require(absf(item.position.x) + half.x <= 3.21, "Frame extends into a bay")
	_require(boxes == 7 and gap > 1.55 and lights == 4, "Wrong sign or obstructed footway")
	var space := gate.get_world_3d().direct_space_state
	var first := gate.to_global(Vector3(Porch.MID, 0.12, 0))
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(first, gate.to_global(Vector3(Porch.MID, 0.12, 3))))
	if not _require(hit.get("collider") == gate, "First step is not solid"): return
	_require(absf(gate.to_local(hit.position).z - Porch.START) < 0.01, "Invisible barrier on approach")
	print("D_BLOCK_EXTERIOR faces=", count, " boxes=", boxes, " clearance=", gap)

func _visit() -> bool:
	var before: Dictionary = street.missions.state.duplicate(true)
	var start := _position()
	var approach: Array = routes.arrival + routes.park.slice(1, 5) + EAST
	if not await _walk(approach): return false
	await _face("east", Vector2(412.92, -261.39), 1.4)
	if not await _walk(ROAD): return false
	await _face("corner", Vector2(395.85, -247.1), 0.13)
	if not await _walk(APRON): return false
	await _face("landing", Vector2(396.18, -245.78), 0.0)
	_interact()
	_require(street.missions.state == before, "Exterior triggered an interaction")
	if not await _walk(PAVING): return false
	await _face("return", Vector2(395.71, -246.41), 0.14)
	if not await _walk(UNDER): return false
	if not await _walk(SIDEWALK): return false
	if not await _walk(_reverse(PAVING) + _reverse(ROAD) + _reverse(approach)): return false
	_require(_position().distance_to(start) < 0.14, "Lost B Block return")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Bypassed a lock")
	_require(street.missions.state == before and not FileAccess.file_exists(SAVE), "Changed the profile")
	return failure == 0

func _run() -> void:
	if not _require(not FileAccess.file_exists(SAVE), "Use a new disposable profile"):
		quit(1)
		return
	routes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	await _load_street()
	if not _require(street.missions != null and street.missions.availability == "all" and not street.missions.state.is_empty(), "Prepare a full map with local helper"):
		quit(1)
		return
	_review()
	if failure != 0 or not await _visit():
		quit(1)
		return
	print("DILLI_TEST_D_BLOCK_ROUTE_OK")
	quit(failure)
