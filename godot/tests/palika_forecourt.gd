extends "res://tests/palika_bazar.gd"
## From B to the public cross path north of the market. Projected positions
## © OpenStreetMap contributors, ODbL 1.0. See docs/palika-forecourt.md.
const JOIN := Vector2(239.37, -1.02)
const LEFT := Vector2(225.38, -5.52)
const RIGHT := Vector2(264.80, 5.94)
const NW := [Vector2(225.63,-2.67), Vector2(228.92,-1.80), Vector2(228.15,1.13), Vector2(224.85,0.27)]
const NE := [Vector2(250.73,5.13), Vector2(253.91,6.05), Vector2(253.22,8.46), Vector2(250.03,7.53)]

const LIC := [
	Vector2(122.75,176.44), Vector2(231.45,213.52), Vector2(227.69,224.56),
	Vector2(225.94,229.84), Vector2(218.88,227.49), Vector2(210.64,224.79),
	Vector2(181.72,232.56), Vector2(173.66,229.62), Vector2(156.55,231.89),
	Vector2(156.53,231.82), Vector2(148.47,228.87), Vector2(109.46,215.94)
]
const RoofPatch := preload("res://palika_roofs.gd")

# Independent of the runtime's exact packed-index list: decide which words
# are allowed to move solely from XZ corners and original elevations.
func _check_surface(old: Dictionary, current: Dictionary, expected: int, tower_expected: int) -> bool:
	if not _require(old.keys() == current.keys(), "Different surface schema"): return false
	for key in old:
		if key != "vertex_data" or expected == 0:
			if not _require(old[key] == current[key], "Changed material, attribute or LOD: %s" % key): return false
	if expected == 0: return true
	var raw: PackedByteArray = old.vertex_data
	var changed: PackedByteArray = current.vertex_data
	var bound: AABB = old.aabb
	if not _require(raw.size() == changed.size(), "Reallocated vertices"): return false
	var found := {}
	var corners := NW + NE
	if tower_expected: corners.append_array(LIC)
	var tower_words := 0
	var labels := {}
	for j: int in old.vertex_count:
		var off := 8*j
		var x := bound.position.x + bound.size.x*raw.decode_u16(off)/65535.0
		if x < 109.4 or x > 253.97: continue
		var z := bound.position.z + bound.size.z*raw.decode_u16(off+4)/65535.0
		if z < -2.73 or (z > 8.52 and z < 176.39) or z > 232.61: continue
		var point := Vector2(x,z)
		for i in corners.size():
			if point.distance_to(corners[i]) > 0.04: continue
			var tower := i >= 8
			labels[j] = 2 if tower else int(i >= 4)
			var y := bound.position.y + bound.size.y*raw.decode_u16(off+2)/65535.0
			if absf(y-(47.15 if tower else 8.4)) < 0.002:
				if tower: tower_words += 1
				var adjusted := bound.position.y + bound.size.y*changed.decode_u16(off+2)/65535.0
				if not _require(absf(adjusted - (7.80 if tower else 2.45)) < 0.001, "Wrong height"): return false
				found[j] = true
				changed.encode_u16(off+2, raw.decode_u16(off+2))
			break
	if not _require(found.size() == expected + tower_expected and tower_words == tower_expected and raw == changed, "Changed anything but the old roof height"): return false
	# No shared triangle can pull down a neighbour, even in coarser LODs.
	var levels: Array = [old.index_data]
	for level in old.lods:
		if level is PackedByteArray: levels.append(level)
	var affected := []
	for indices: PackedByteArray in levels:
		var count := 0
		for q in range(0, indices.size(), 12):
			var a := indices.decode_u32(q)
			var b := indices.decode_u32(q+4)
			var c := indices.decode_u32(q+8)
			if not (found.has(a) or found.has(b) or found.has(c)): continue
			if not _require(labels.has(a) and labels.get(b) == labels[a] and labels.get(c) == labels[a], "Spans a neighbour"): return false
			count += 1
		affected.append(count)
	print("FORECOURT_HEIGHT words=",found.size()," triangles_by_level=",affected)
	return true

func _compare_stock(stock: ArrayMesh, adjusted: ArrayMesh, shadow: bool, tower_enabled := true) -> bool:
	if not _require(stock != adjusted and adjusted.get_surface_count() == 15, "Shared or incomplete mesh"): return false
	var original: Array = stock.get("_surfaces")
	var current: Array = adjusted.get("_surfaces")
	for i in original.size():
		var expected := 0
		if i == 1: expected = 10 if shadow else 16
		if i == 3: expected = 8
		var tower := 0
		if tower_enabled:
			if i == 1: tower = 15 if shadow else 24
			if i == 3: tower = 12
		if not _check_surface(original[i], current[i], expected, tower): return false
	return true

func _check_rejection(original: ArrayMesh) -> void:
	# Fail late: the shadow mesh and wall pass, then the final roof colour
	# slot has a different payload. No partial edits to either source.
	var parts: Array = original.get("_surfaces")
	var bytes: PackedByteArray = parts[3].vertex_data
	bytes[10] = bytes[10] ^ 1
	parts[3].vertex_data = bytes
	var stale := ArrayMesh.new()
	stale.set("_surfaces",parts)
	stale.shadow_mesh = original.shadow_mesh
	var before: Array = stale.shadow_mesh.get("_surfaces")
	_require(RoofPatch.fitted(stale) == null and RoofPatch.fitted(stale, true) == null, "Fitted changed colour buffer")
	_require(stale.get("_surfaces") == parts and stale.shadow_mesh.get("_surfaces") == before, "Partial write")
	var good := original.duplicate() as ArrayMesh
	good.shadow_mesh = stale
	_require(RoofPatch.fitted(good) == null and RoofPatch.fitted(good, true) == null, "Fitted changed shadow")
	_require(good.get("_surfaces") == original.get("_surfaces"), "Damaged good colour buffer")
	_require(RoofPatch.fitted(null, true) == null and RoofPatch.fitted(ArrayMesh.new(), true) == null, "Fitted missing district")
	# Run the same installer with a real compatible map and a stale mesh.
	# The old resource must remain bound with no second silhouette.
	var shell := Node3D.new()
	for name in ["CharkhaOverlook", "PalikaBazarExterior"]:
		var marker := Node3D.new()
		marker.name = name
		shell.add_child(marker)
	var block := MeshInstance3D.new()
	block.name = "District"
	block.mesh = stale
	shell.add_child(block)
	root.add_child(shell)
	preload("res://palika_forecourt.gd").new().install(shell, shell, street.mapped_data, {})
	_require(block.mesh == stale and not shell.has_node("JeevanBharati") and not shell.has_node("PalikaForecourt"), "Stale model changed")
	print("FORECOURT_REJECTION_OK")
	# The kiosk fit can still run when the skyline is not enabled.
	shell.get_node("CharkhaOverlook").free()
	block.mesh = original
	preload("res://palika_forecourt.gd").new().install(shell, shell, street.mapped_data, {})
	if _require(shell.has_node("PalikaForecourt") and not shell.has_node("JeevanBharati"), "Disabled tower fitted"):
		var kiosk := block.mesh as ArrayMesh
		if _compare_stock(original, kiosk, false, false) and _compare_stock(original.shadow_mesh, kiosk.shadow_mesh, true, false):
			print("FORECOURT_DISABLED_OK")
	shell.free()

func _review() -> void:
	super._review()
	var details := street.get_node_or_null("PalikaForecourt") as MeshInstance3D
	if not _require(details != null and details.get_child_count() == 0, "Fit unavailable; prepare the reviewed import"): return
	var district := street.find_child("District",true,false) as MeshInstance3D
	var reference: Node = load("res://assets/connaught-place.glb").instantiate()
	var source: ArrayMesh = reference.get_node("District").mesh
	reference.free()
	var active: ArrayMesh = district.mesh
	if not _compare_stock(source,active,false): return
	if not _compare_stock(source.shadow_mesh,active.shadow_mesh,true): return
	_check_rejection(source)
	var triangles := 0
	for i in details.mesh.get_surface_count():
		var batch := details.mesh.surface_get_arrays(i)
		var idx: PackedInt32Array = batch[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = batch[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = batch[Mesh.ARRAY_NORMAL]
		for j in range(0,idx.size(),3):
			var a := vertices[idx[j]]
			var n := (vertices[idx[j+2]]-a).cross(vertices[idx[j+1]]-a).normalized()
			if not _require(n.dot(normals[idx[j]]) > 0.99, "Inverted or degenerate panel"): return
			triangles += 1
		for v in vertices:
			var rim := NW if v.x < 238 else NE
			var point := Vector2(v.x,v.z)
			var edge := INF
			for j in 4:
				var nearest := Geometry2D.get_closest_point_to_segment(point,rim[j],rim[(j+1)%4])
				edge = minf(edge,point.distance_to(nearest))
			var limit := 0.094 if v.y < 2.2 else 0.8
			if not _require(v.y >= -0.01 and v.y < 3.6 and (edge <= limit or Geometry2D.is_point_in_polygon(point,rim)), "Piece off footprint"): return
	_require(triangles > 2000 and triangles < 24000, "Unexpected art complexity")
	print("FORECOURT_DETAILS triangles=",triangles," batches=",details.mesh.get_surface_count())

func _array(point: Vector2) -> Array:
	return [point.x, point.y]

func _tap_wall(rim: Array) -> bool:
	var actor: CharacterBody3D = street.walker
	var to: Vector2 = rim[0].lerp(rim[1], 0.5)
	actor.look_at(Vector3(to.x, actor.position.y, to.y), Vector3.UP)
	_forward(true)
	for i in 110:
		await physics_frame
		var prior := _position()
		street._physics_process(1.0 / Engine.physics_ticks_per_second)
		walked += prior.distance_to(_position())
		if actor.is_on_wall(): break
	_forward(false)
	var d := _position().distance_to(Geometry2D.get_closest_point_to_segment(_position(), rim[0], rim[1]))
	print("FORECOURT_WALL centre_distance=", d, " contact=", _position())
	return _require(actor.is_on_wall() and actor.is_on_floor() and absf(d - 0.41) < 0.025 and street.missions.gate_notice.is_empty(), "Missing or shifted north wall")

func _visit() -> bool:
	var start := _position()
	var state: Dictionary = street.missions.state.duplicate(true)
	var garden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/palika-route.json"))
	var main: Array = routes.arrival + routes.park.slice(1,4) + WEST_RIM + SOUTH.slice(0,4)
	var turn: Array = [SOUTH[4]] + garden.outward.slice(7,14)
	if not _require(_at(turn[-1]) == JOIN, "Wrong plaza fork"): return false
	if not await _walk(main): return false
	await _face("arrival", DOOR, 0.10)
	if not await _walk(turn.slice(0,5)): return false
	await _face("plaza", DOOR, 0.10)
	if not await _walk(turn.slice(5)): return false
	for side in [0,1]:
		var stop := RIGHT if side == 0 else LEFT
		var rim := NE if side == 0 else NW
		var target: Vector2 = rim[0].lerp(rim[1], 0.5)
		var bend := JOIN.lerp(stop, 0.335 if side == 0 else 0.58)
		var centre := JOIN.lerp(stop, 0.52 if side == 0 else 0.82)
		if not await _walk([_array(bend)]): return false
		await _face("east" if side == 0 else "west", target, 0.021)
		if not await _walk([_array(centre)]): return false
		if not await _tap_wall(rim): return false
		if not await _walk([_array(centre), _array(stop), _array(JOIN)]): return false
	if not await _walk(garden.outward.slice(14,17)): return false
	await _face("return", DOOR, 0.31)
	if not await _walk(_reverse(garden.outward.slice(14,17)) + _reverse(turn) + _reverse(main)): return false
	_require(start.distance_to(_position()) < 0.09, "Did not return to B Block")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Changed unlock")
	_require(street.missions.state == state and street.missions.walking.build_count == 0, "Changed progress")
	_require(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".palika-v1"), "Unexpected save")
	if failure == 0: print("FORECOURT_RETURN_OK metres=", walked, " finish=", _position())
	return failure == 0
