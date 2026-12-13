extends "res://tests/e_block.gd"
## Same W controller and D–E turn; also verify shallow visible surfaces,
## existing wall collision and separation from the two original errands.
const Flank := preload("res://e_block_return.gd")

func _depth(point: Vector3, a: Vector3, b: Vector3) -> float:
	return point.distance_to(Geometry3D.get_closest_point_to_segment(point, a, b))

func _review() -> void:
	super._review()
	var data: Dictionary = street.mapped_data
	var edge := Flank.edges(data)
	var side := street.get_node_or_null("EBlockReturn") as MeshInstance3D
	if not _require(edge.size() == 5 and side != null and Flank.edges({}).is_empty(), "Missing RR6 return"): return
	var moved := data.duplicate(true)
	for building in moved.buildings:
		if building.id == Flank.ID:
			building.outer[17][0] += 0.10
			_require(Flank.edges(moved).is_empty(), "Changed ground footprint accepted")
	moved.buildings = data.buildings
	for f in moved.features:
		if f.id == Flank.ID:
			f.roof_outline[18][1] += 0.10
			_require(Flank.edges(moved).is_empty(), "Moved roof accepted")
	_require(side.get_child_count() == 0 and side.mesh.get_surface_count() == 4, "Unexpected objects or batches")
	var count := 0
	var relief := 0.0
	var apron := 0.0
	for i in side.mesh.get_surface_count():
		var batch := side.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = batch[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = batch[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = batch[Mesh.ARRAY_INDEX]
		for j in range(0, index.size(), 3):
			count += 1
			var a := vertices[index[j]]
			var b := vertices[index[j+1]]
			var c := vertices[index[j+2]]
			var n := (c-a).cross(b-a).normalized()
			if not _require(n.dot(normals[index[j]]) > 0.985, "Invalid return normal"): return
		for point in vertices:
			var at := Vector3(point.x, 0, point.z)
			var radius := minf(_depth(at, edge[2], edge[3]), _depth(at, edge[3], edge[4]))
			if not _require(point.is_finite() and point.y >= 0.0 and point.y < 17.0, "Outside wall height"): return
			if point.y <= 0.08:
				apron = maxf(apron, radius)
			elif point.y < 3.6:
				relief = maxf(relief, radius)
			elif point.y < 4.38 or point.y > 10.3:
				if not _require(radius < 0.17, "Beyond the upper return"): return
			elif not _require(_depth(at, edge[0], edge[1]) < 0.5, "Beyond cornice"): return
	_require(count > 0 and count < 6400, "Exceeded detail budget")
	_require(relief < 0.086 and apron < 1.49, "Reduced walking clearance")
	var space := street.get_world_3d().direct_space_state
	for i in [2, 3]:
		var a := edge[i + 1]
		var b := edge[i]
		var out := a.direction_to(b).cross(Vector3.UP)
		for j in 8:
			var at := a.lerp(b, (j + 0.5) / 8.0) + Vector3.UP * 1.65
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + out, at))
			if not _require(not hit.is_empty() and absf(at.distance_to(hit.position) - 0.09) < 0.002, "Existing wall moved"): return
	print("E_RETURN_FIT triangles=", count, " relief=", relief, " apron=", apron, " wall_rays=16")

func _visit() -> bool:
	var spawn := _position()
	var before: Dictionary = street.missions.state.duplicate(true)
	var approach: Array = routes.arrival + routes.park.slice(1, 5) + [[275.20, -273.13]] + EAST + ROAD + PAVING + D_TAIL
	if not await _walk(approach): return false
	await _face("radial", Vector2(453.8, -220.2), 3.10)
	if not await _walk(RADIAL.slice(0, 2)): return false
	await _face("return", Vector2(453.2, -219.8), 2.15)
	_compare()
	if not await _walk([RADIAL[-1]]): return false
	await _face("sill", Vector2(449.15, -217.80), 0.55)
	if not await _walk(CORNER + E_WALK): return false
	if not await _walk(_reverse(E_WALK) + _reverse(CORNER) + _reverse(RADIAL) + _reverse(approach)): return false
	_require(_position().distance_to(spawn) < 0.09, "Missed return to B Block")
	_require(street.missions.state == before and street.missions.walking.build_count == 0, "Started an errand")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Opened a gate")
	_require(not FileAccess.file_exists(SAVE) and not FileAccess.file_exists(SAVE + ".palika-v1"), "Changed a save")
	if failure == 0:
		print("E_RETURN_WALK_OK metres=", walked)
	return failure == 0

# Optional paired GPU cost check at the reached player pose. Both sides use
# the same warmed scene and queue. The timing includes GPU synchronization
# and viewport readback; it is not gameplay FPS, startup cost or load time.
func _compare() -> void:
	var out := OS.get_environment("DILLI_SIGNS_OUTPUT")
	if out.is_empty() or OS.get_environment("DILLI_RETURN_COMPARE") != "1": return
	if not _require(DisplayServer.get_name() != "headless" and root.size == Vector2i(1280, 800), "Compare at 1280 × 800"): return
	var side: MeshInstance3D = street.get_node("EBlockReturn")
	var recorded := {}
	var order := "ABBABAAB" + "ABBABAAB"
	for group in order.length():
		var arm := order[group]
		side.visible = arm == "B"
		for k in 3:
			var start := Time.get_ticks_usec()
			RenderingServer.force_draw(false)
			RenderingServer.force_sync()
			var image := root.get_texture().get_image()
			var elapsed := Time.get_ticks_usec() - start
			if k == 0: continue
			var calls := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			var triangles := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			print("E_RETURN_FRAME group=", group, " arm=", arm, " usec=", elapsed, " draws=", calls, " primitives=", triangles)
			if recorded.has(arm): continue
			var name := "fitted" if side.visible else "stock"
			var path := out.path_join(name + ".webp")
			var whole := out.path_join(name + "-frame.webp")
			_require(not FileAccess.file_exists(whole) and image.save_webp(whole, true, 0.88) == OK, "Use new proof directory")
			var crop := image.get_region(Rect2i(0, 0, 1120, 672))
			_require(not FileAccess.file_exists(path) and crop.save_webp(path, true, 0.88) == OK, "Choose a fresh folder")
			recorded[arm] = true
	side.visible = true
