extends "res://tests/mission_route.gd"
## Run on the prepared ring map both with and without --estimated-landscaping.
## This checks the real scene's meshes and material, not a substitute map.
const Borders := preload("res://park_borders.gd")

func _check_fit(data: Dictionary) -> void:
	var rough := data.duplicate(true)
	var result := Borders.fit(rough)
	_require(result.size() == 3 and rough == data, "No reviewed fit, or map was modified")
	_require(Borders.fit({}).is_empty(), "Accepted a fallback street")
	rough.anchors["central-park.path"].at[1] += 0.5
	_require(Borders.fit(rough).is_empty(), "Accepted shifted path")
	rough.anchors = data.anchors
	for park in rough.parks:
		if park.id == Borders.PARK_ID:
			var original: float = park.outer[0][0]
			park.outer[0][0] += 0.1
			_require(Borders.fit(rough).is_empty(), "Accepted a revised park boundary")
			park.outer[0][0] = original
			for opening in park.gates:
				if opening.path_id == Borders.PATH_ID:
					opening.at[0] = null
	_require(Borders.fit(rough).is_empty(), "Accepted missing gate coordinates")
	rough.parks = data.parks
	for record in rough.features:
		if record.id == Borders.PATH_ID:
			record.width_m = 4.0
	_require(Borders.fit(rough).is_empty(), "Accepted changed path width")

func _check_geometry(layer: Node3D) -> void:
	if not _require(layer.get_child_count() == 4, "Expected only four draw batches"):
		return
	_require(layer.find_children("*", "CollisionObject3D", true, false).is_empty(), "Unexpected physical plant")
	# The headless dummy rendering server returns identity for every
	# MultiMesh readback. Check the construction transforms there, and
	# require actual renderer instance readback on a native run.
	var groups := Borders.layout(Borders.fit(street.mapped_data))
	var count := 0
	var triangles := 0
	var min_x := INF
	var max_x := 0.0
	var min_z := INF
	var max_z := 0.0
	var tallest := 0.0
	for child in layer.get_children():
		var group := child as MultiMeshInstance3D
		if not _require(group != null and group.visibility_range_end <= 80.0 and group.visibility_range_end > 30.0, "Unbounded batch"):
			return
		var mm := group.multimesh
		if not _require(mm.instance_count == groups[group.get_index()].size(), "Wrong batch size"):
			return
		var verts: PackedVector3Array = mm.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = mm.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		_require(verts.size() == normals.size() and verts.size() % 3 == 0, "Broken mesh")
		for n in normals:
			if not _require(n.is_normalized(), "Invalid shading normal"):
				return
		count += mm.instance_count
		triangles += mm.instance_count * int(verts.size() / 3.0)
		for j in mm.instance_count:
			var local: Transform3D = groups[group.get_index()][j]
			if DisplayServer.get_name() != "headless":
				_require(mm.get_instance_transform(j).is_equal_approx(local), "Instance displaced")
			var low := INF
			for v in verts:
				var point := local * v
				if not _require(point.is_finite(), "Non-finite vertex"):
					return
				min_x = minf(min_x, absf(point.x))
				max_x = maxf(max_x, absf(point.x))
				min_z = minf(min_z, point.z)
				max_z = maxf(max_z, point.z)
				tallest = maxf(tallest, point.y)
				low = minf(low, point.y)
			_require(low < 0.0, "Floating root")
	_require(count == 210 and triangles > 0 and triangles <= 80000, "Plant budget exceeded")
	_require(min_x >= 1.13 and max_x <= 2.65, "Leaves intersect the 2.05 m paving or exceed the bed")
	_require(min_z >= 1.8 and max_z <= 13.0, "Encroached on the gate or the path junction")
	_require(tallest < 1.0, "No high foliage in the approach")
	print("PARK_BORDERS instances=", count, " triangles=", triangles, " |x|=", min_x, "..", max_x,
		" along=", min_z, "..", max_z, " max_height=", tallest)

func _run() -> void:
	if not _require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Use an empty disposable profile"):
		quit(1)
		return
	await _load_street()
	var area: Node3D = street.get_node_or_null("ParkBorders")
	var enabled := OS.get_cmdline_user_args().has("--estimated-landscaping")
	var district: Dictionary = street.mapped_data
	if not _require(street.missions != null and not Borders.fit(district).is_empty(), "Prepare the reviewed ring map"):
		quit(1)
		return
	_check_fit(district)
	if enabled and _require(area != null, "Expected inferred garden"):
		_require(street.estimated_landscaping, "No illustrated planting credit")
		var ground: Material = street.mapped_surfaces["grass"]
		_require(ground is ShaderMaterial and ground.shader == Borders.LAWN, "Lawn not assigned")
		_require(area.global_position.distance_to(Vector3(237.796, 0.012, -251.583)) < 0.01, "Wrong path")
		var stop: Vector2 = street.missions.stops["central-park.path"]
		var end := area.to_local(Vector3(stop.x, 0.012, stop.y))
		_require(absf(end.x) < 0.01 and end.z > 16.6 and end.z < 16.8, "Bed not alongside path")
		_check_geometry(area)
	elif not enabled:
		_require(area == null and street.mapped_surfaces["grass"] is ORMMaterial3D, "Garden on by default")
	if failure == 0:
		print("DILLI_TEST_PARK_BORDERS_OK estimated=", enabled)
	quit(failure)
