extends "res://tests/f_block.gd"
## Palika Bazar (the market, not the Metro) from B Block with no errands.
## Coordinates © OpenStreetMap contributors (ODbL), docs/palika-bazar.md.
const DOOR := Vector2(234.43, 15.68)
const FORK := [236.78, 7.71]

var market: StaticBody3D

func _review() -> void:
	super._review()
	market = street.get_node_or_null("PalikaBazarExterior") as StaticBody3D
	if not _require(market != null, "Prepare and import the reviewed Palika terrace map"): return
	var expected := DOOR.direction_to(_at(FORK))
	var normal := Vector2(market.basis.z.x, market.basis.z.z)
	_require(normal.dot(expected) > 0.99999, "Sign does not face the plaza")
	_require(market.position == Vector3(DOOR.x, 0, DOOR.y), "Not on the recorded market node")
	var mesh := (market.get_node("Frontage") as MeshInstance3D).mesh
	if not _require(mesh.get_surface_count() == 6, "Unexpected batch count"): return
	var count := 0
	for i in mesh.get_surface_count():
		var batch := mesh.surface_get_arrays(i)
		var idx: PackedInt32Array = batch[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = batch[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = batch[Mesh.ARRAY_NORMAL]
		for j in range(0, idx.size(), 3):
			count += 1
			var a := vertices[idx[j]]
			var b := vertices[idx[j+1]]
			var c := vertices[idx[j+2]]
			var n := (c-a).cross(b-a).normalized()
			if not _require(n.dot(normals[idx[j]]) > 0.99, "Degenerate or inverted face"): return
		for v in vertices:
			if not _require(v.y >= -0.02 and v.y < 5.2 and absf(v.x) <= 5.39 \
					and v.z >= -3.78 and v.z <= 6.95, "Art escaped the fitted area"): return
	var enamel: Array = mesh.surface_get_arrays(5)
	var coords: PackedVector2Array = enamel[Mesh.ARRAY_TEX_UV]
	var plate: PackedVector3Array = enamel[Mesh.ARRAY_VERTEX]
	_require(plate.size() == 4, "Nameplate needs a single printed face")
	for i in plate.size():
		var p := plate[i]
		_require((p.x > 0) == (coords[i].x > 0.5) and (p.y > 2.85) == (coords[i].y < 0.5), "Reversed nameplate")
	var boxes := market.find_children("*", "CollisionShape3D", true, false)
	if not _require(boxes.size() == 3, "Unexpected obstacles"): return
	for box in boxes:
		_require(not box.disabled and box.shape is BoxShape3D, "Unsupported guide obstacle")
	var space := market.get_world_3d().direct_space_state
	for i in range(-20, 21):
		for y: float in [0.24, 1.62]:
			var probe := market.to_global(Vector3(i*0.18, y, 0.97))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe, probe - market.basis.z * 1.94))
			if not _require(hit.get("collider") == market and absf(market.to_local(hit.position).z) < 0.002,
					"Missing door or an invisible barrier in front of the grille"): return
	_require(count > 0 and count < 20000, "Exceeded detail budget")
	print("PALIKA_FRONTAGE triangles=", count, " solids=", boxes.size(), " front_rays=82")

# A wider body than the 32 cm player radius on both sides of the hand-in.
func _clear(paths: Array) -> bool:
	var shape := CylinderShape3D.new()
	shape.height = 1.91
	shape.radius = 0.76
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	var space := market.get_world_3d().direct_space_state
	var probes := 0
	for leg: Array in paths:
		var start := _at(FORK)
		for point: Array in leg:
			var end := _at(point)
			var segments := ceili(start.distance_to(end) / 0.05)
			for i in segments + 1:
				var xz := start.lerp(end, float(i)/segments)
				params.transform = Transform3D(Basis.IDENTITY, Vector3(xz.x, 1, xz.y))
				if not _require(space.intersect_shape(params, 1).is_empty(), "Garden path obstructed"): return false
				probes += 1
			start = end
	print("PALIKA_GARDEN_CLEAR probes=", probes, " radius=", shape.radius)
	return true

func _closed() -> bool:
	var actor: CharacterBody3D = street.walker
	_forward(true)
	for i in 125:
		await physics_frame
		var prior := _position()
		street._physics_process(1.0 / Engine.physics_ticks_per_second)
		walked += prior.distance_to(_position())
		if actor.is_on_wall(): break
	_forward(false)
	var p := market.to_local(actor.global_position)
	print("PALIKA_CLOSED contact=", p)
	_interact()
	return _require(actor.is_on_wall() and actor.is_on_floor() and absf(p.z-0.32) < 0.025 \
		and absf(p.x) < 0.05 and street.missions.gate_notice.is_empty(), "No physical stop at the closed face")

func _visit() -> bool:
	var state: Dictionary = street.missions.state.duplicate(true)
	var start := _position()
	var garden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/palika-route.json"))
	var main: Array = routes.arrival + routes.park.slice(1, 4) + WEST_RIM + SOUTH.slice(0, 5)
	var landing: Array = garden.outward.slice(7, 17)
	# The original split at the handbill stop and the first bend of each
	# garden path. All of these are north of the optional terrace lock.
	var east: Array = garden.outward.slice(17, 19)
	var west: Array = _reverse(garden.return.slice(4, 6))
	_require(landing[-1] == FORK and west[0] == [229.83, 5.65], "Garden path changed")
	if not _clear([east, west]): return false
	if not await _walk(main + landing): return false
	print("PALIKA_SPLIT actual_m=", walked, " at=", _position())
	await _face("fork", DOOR, 0.31)
	if not await _walk(east): return false
	await _face("east", DOOR, 0.32)
	if not await _walk(_reverse(east) + [FORK] + west): return false
	await _face("west", DOOR, 0.32)
	if not await _walk(_reverse(west) + [FORK]): return false
	var at := DOOR + DOOR.direction_to(_at(FORK)) * 5.65
	if not await _walk([[at.x, at.y]]): return false
	await _face("front", DOOR, 0.34)
	if not await _closed(): return false
	if not await _walk(_reverse(landing) + _reverse(main)): return false
	_require(start.distance_to(_position()) < 0.09, "Did not return to B Block")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Gates changed")
	_require(street.missions.state == state and street.missions.walking.build_count == 0, "Progress changed")
	for file in [SAVE, SAVE + ".palika-v1"]:
		_require(not FileAccess.file_exists(file), "Wrote a save")
	if failure == 0:
		print("DILLI_TEST_PALIKA_BAZAR_OK actual_m=", walked, " return=", _position())
	return failure == 0
