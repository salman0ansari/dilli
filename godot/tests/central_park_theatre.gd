extends "res://tests/arcade_exits.gd"
## Game QA alignment © OpenStreetMap contributors, ODbL 1.0; see docs/central-park-theatre.md.
## Use a new empty profile. Reach the park by earning the first unlock;
## walk both aisles, the stage and the outside path in both directions.
const SAVE := "user://dilli-progression-v1.txt"
const APPROACH := [
	[239.01, -230.04], [237.72, -221.91], [250.18, -206.17], [246.36, -202.15],
	[243.87, -198.48], [242.16, -195.12]
]
const NORTH := [[246.79, -191.05], [251.39, -186.93], [254.31, -184.32]]
const STAGE := [[257.9, -181.2], [261.88, -177.52]]
const SOUTH := [[253.01, -175.66], [249.38, -176.17], [243.83, -177.27], [238.10, -178.23]]
const BACK := [[238.40, -184.42], [239.61, -189.45], [241.61, -194.17], APPROACH[-1]]

const Theatre := preload("res://central_park_theatre.gd")

func _review_binding() -> void:
	var data: Dictionary = street.mapped_data
	var other := data.duplicate(true)
	_require(Theatre.fits(data) and not Theatre.fits({}), "Wrong export accepted")
	for feature in other.features:
		if feature.id == "way/164675808":
			feature.source = "new survey"
			_require(not Theatre.fits(other), "Ignored different source")
			feature.source = data.source
			feature.width_m += 0.6
	_require(not Theatre.fits(other), "Ignored new loop width")
	other.features = data.features
	for park in other.parks:
		if park.id == "way/164675825":
			park.outer[9][0] += 0.05
	_require(not Theatre.fits(other), "Ignored changed park")
	_require(Theatre.SITE.get_meta("seats").size() == 29 and Theatre.SITE.get_meta("stage").size() == 21, "Lost a mapped vertex")

func _check_shape() -> void:
	var venue := street.get_node_or_null("CentralParkTheatre") as StaticBody3D
	if not _require(venue != null, "Unbound theatre"): return
	var view := venue.get_node("Terraces") as MeshInstance3D
	_require(view.mesh.get_surface_count() == 4, "Unexpected material count")
	var faces := 0
	var deck := 0.0
	for s in view.mesh.get_surface_count():
		var geometry := view.mesh.surface_get_arrays(s)
		var points: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = geometry[Mesh.ARRAY_NORMAL]
		var triangles: PackedInt32Array = geometry[Mesh.ARRAY_INDEX]
		faces += int(triangles.size() / 3.0)
		for i in range(0, triangles.size(), 3):
			var p := points[triangles[i]]
			var cross := (points[triangles[i + 2]] - p).cross(points[triangles[i + 1]] - p)
			var n := cross.normalized()
			if n.y > 0.999 and is_equal_approx(p.y, 0.043):
				deck += cross.y * 0.5
			if not _require(n.dot(normals[triangles[i]]) > 0.99, "Invalid stone face"): return
	# Mapped area 161.41 m². Only the narrow recessed stone joints are missing.
	_require(deck > 156.0 and deck < 161.41, "Missing or overlapping stage stones")
	_require(faces > 0 and faces < 8000, "Exceeded detail budget")
	# The original mapped loop crosses the rear of the source polygon.
	# Check actual collision corners against the existing playable route.
	var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/palika-route.json"))
	var loop: Array = route.approach.slice(2, 16)
	var space := venue.get_world_3d().direct_space_state
	var boxes := 0
	var distance := INF
	for shape in venue.get_children():
		if not shape is CollisionShape3D: continue
		var box := shape.shape as BoxShape3D
		if not _require(box != null and not shape.disabled, "Unsupported guide shape"): return
		boxes += 1
		var at: Vector3 = shape.global_position
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at))
		_require(hit.get("collider") == venue, "Seat has no physical support")
		_require(Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), Theatre.SITE.get_meta("seats")), "Off the seating footprint")
		for corner: Vector2 in [Vector2(-1,-1), Vector2(-1,1), Vector2(1,-1), Vector2(1,1)]:
			var p: Vector3 = shape.global_transform * (Vector3(corner.x, 0, corner.y) * box.size * 0.5)
			var xz := Vector2(p.x, p.z)
			for j in loop.size() - 1:
				var near := Geometry2D.get_closest_point_to_segment(xz, _at(loop[j]), _at(loop[j+1]))
				distance = minf(distance, near.distance_to(xz))
	_require(boxes == 90 and distance > 2.0, "Original park walk obstructed")
	print("CENTRAL_PARK_THEATRE triangles=", faces, " deck_m2=", deck, " seat_boxes=", boxes, " rear_corner_clearance=", distance)

func _visit() -> bool:
	if not await _walk(routes.arrival): return false
	_require(not await _follow(routes.park, true), "Entered the park before the first errand")
	if not await _walk(_reverse(routes.park).slice(1)): return false
	_interact()
	if not await _walk(routes.west): return false
	_interact()
	if not await _walk(_reverse(routes.west)): return false
	_interact()
	var state: Dictionary = street.missions.state.duplicate(true)
	if not _require(_is_open("central-park") and not _is_open("rajiv-chowk") and state.active == null, "Wrong access after the first errand"):
		return false
	var digest := FileAccess.get_sha256(SAVE)
	if not await _walk(routes.park + APPROACH): return false
	await _face("entrance", Vector2(256.0, -183.0), -0.78)
	if not await _walk(NORTH): return false
	await _face("flag", Vector2(251.5, -169.0), 3.15)
	if not await _walk(STAGE): return false
	await _face("stage", Vector2(246.0, -182.4), -1.1)
	if not await _walk([[259.1, -170.9]]): return false
	await _face("curve", Vector2(247.6, -182.5), -1.21)
	if not await _walk(SOUTH.slice(0, 1)): return false
	await _face("aisle", Vector2(243.83, -177.27), -0.66)
	if not await _walk(SOUTH.slice(1) + BACK): return false
	if not await _walk(_reverse(NORTH + STAGE + [[259.1, -170.9]] + SOUTH + BACK)): return false
	if not await _walk(_reverse(APPROACH) + _reverse(routes.park)): return false
	_require(street.missions.state == state and FileAccess.get_sha256(SAVE) == digest, "Free visit changed progression")
	_require(_position().distance_to(_at(routes.arrival[-1])) < 0.14, "Did not return to B Block")
	return failure == 0

func _run() -> void:
	if not _require(not FileAccess.file_exists(SAVE), "Use a new disposable profile"):
		quit(1)
		return
	routes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	await _load_street()
	if not _require(street.missions != null and street.missions.availability == "all", "Prepare the complete mapped game"):
		quit(1)
		return
	_review_binding()
	_check_shape()
	if failure != 0 or not await _visit():
		quit(1)
		return
	print("DILLI_TEST_CENTRAL_PARK_STAGE_OK")
	quit(failure)
