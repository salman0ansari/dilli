extends "res://tests/arcade_exits.gd"
## Requires an empty test profile, full ring export and the real mission helper.
const Frontage := preload("res://a_block.gd")

# Walking test positions on the game map; see docs/a-block.md.
const FORECOURT := [[139.2, -173.50], [138.0, -168.60], [136.8, -163.0]]
const CLOSE := [[130.7, -162.5], [127.3, -163.5]]
const RETURN := [[135.0, -154.0], [139.8, -147.0]]

func _check_frontage() -> void:
	var facade := street.get_node_or_null("ABlockFrontage") as MeshInstance3D
	if not _require(facade != null and facade.mesh != null, "Missing A Block upper frontage"):
		return
	_require(facade.get_child_count() == 0, "The fitting should only be a mesh")
	var bounds := facade.get_aabb()
	_require(bounds.position.y >= 5.0 and bounds.end.y < 8.95, "Encroached on the soffit or cornice")
	_require(bounds.size.z > 30.0 and bounds.size.z < 34.0, "Wrong A Block rim span")
	_require(facade.mesh.get_surface_count() == 3, "Expected batched plaster, joinery and glazing")
	var triangles := 0
	for surface in facade.mesh.get_surface_count():
		var arrays := facade.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		_require(not index.is_empty() and index.size() % 3 == 0, "Invalid triangle batch")
		triangles += int(index.size() / 3.0)
		for k in range(0, index.size(), 3):
			var p := points[index[k]]
			var normal := (points[index[k + 2]] - p).cross(points[index[k + 1]] - p).normalized()
			if not _require(normal.dot(normals[index[k]]) > 0.99, "Degenerate or back-facing triangle"):
				return
			if surface == 2 and not _require(normal.x > 0.99, "Fanlight looks into building"):
				return
	_require(triangles < 10000, "Exceeded detail budget")
	print("A_BLOCK_MESH triangles=", triangles, " bounds=", bounds)

func _check_source() -> void:
	var data: Dictionary = street.mapped_data
	_require(Frontage._rim({}).is_empty(), "A material test has no A Block")
	_require(Frontage._rim(data).size() == 6, "Expected five fitted bays")
	for building: Dictionary in data.features:
		if building.get("id") != "relation/8478230":
			continue
		for fault in ["name", "cornice", "offset", "rim", "incomplete"]:
			var b := building.duplicate(true)
			match fault:
				"name": b.public_label = "B Block"
				"cornice": b.fitting.cornice_m += 0.4
				"offset": b.fitting.upper_mass_set_back = true
				"rim": b.roof_outline[40][0] += 0.03
				"incomplete": b.roof_outline[39] = []
			_require(Frontage._rim({"features": [b]}).is_empty(), "Used stale geometry: " + fault)

func _run() -> void:
	if not _require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Use a new disposable profile"):
		quit(1)
		return
	routes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	await _load_street()
	if not _require(street.missions != null and street.missions.availability == "all", "Prepare the full ring and mission helper"):
		quit(1)
		return
	_check_frontage()
	_check_source()
	_check("A", A, A_TURN)
	if failure != 0:
		quit(1)
		return
	var before: Dictionary = street.missions.state.duplicate(true)
	if not await _walk(routes.arrival + routes.west + A_LINK + [[A.x, A.y], [121.4, -176.5]]): return
	await _face("arcade", A)
	if not await _walk([[A.x, A.y], A_TURN[0]] + FORECOURT): return
	await _face("plaza", Vector2(121.8, -161.9), 3.22)
	if not await _walk(CLOSE): return
	await _face("arch", Vector2(121.8, -161.9), 4.76)
	if not await _walk(_reverse(CLOSE) + [FORECOURT[-1]] + RETURN): return
	await _face("approach", Vector2(121.8, -161.9), 3.06)
	if not await _walk(_reverse(RETURN) + _reverse(FORECOURT)): return
	await _face("crossing", Vector2(121.8, -161.9), 3.42)
	if not await _walk(_reverse(A_LINK).slice(2) + _reverse(routes.west) + _reverse(routes.arrival)): return
	_require(before == street.missions.state and street.missions.state.active == null, "Unexpected progress")
	_require(street.missions.walking.build_count == 0, "Started a planner")
	_require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Unexpected save")
	if failure == 0:
		print("DILLI_TEST_A_BLOCK_OK")
	quit(failure)
