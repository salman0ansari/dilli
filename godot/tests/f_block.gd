extends "res://tests/e_block.gd"
## A different approach from B Block. Projection © OpenStreetMap contributors
## (ODbL); sources and the fitted furniture boundary are in docs/f-block.md.
# West and south edges of way/720546574, outside the gated Central Park.
const WEST_RIM := [
	[267.58, -271.45], [245.89, -263.77], [227.64, -253.5], [209.07, -239.58], [192.33, -215.84],
	[181.73, -194.26], [176.76, -170.01], [176.07, -140.09], [178.62, -123.95], [185.99, -103.67],
	[198.38, -83.31], [205.22, -72.47], [211.89, -64.39], [224.43, -54.62], [245.71, -43.59]
]
# Crossing, short curve north of Palika and the RR1 surface link. No
# station, steps, terrace, tunnel or restricted driveway in this chain.
const SOUTH := [
	[243.65, -38.52], [241.28, -32.52], [242.05, -23.58], [239.00, -15.18],
	[243.52, -13.25], [245.44, -12.67], [264.28, -7.22], [267.66, -9.77],
	[276.13, -7.55], [272.60, 8.04], [279.74, 8.45], [283.96, 8.66]
]
const F_WALK := [
	[288.59, 8.88], [318.38, 6.68], [351.20, -1.92], [364.36, -7.57],
	[374.09, -11.75], [378.76, -14.40], [376.49, -17.97], [389.35, -26.13],
	[400.48, -35.46], [411.50, -46.75], [415.16, -51.61], [419.59, -57.48], [423.30, -54.75]
]
const RR7 := [[429.92, -64.14], [437.92, -75.47], [457.36, -63.04]]
const Plaza := preload("res://f_block.gd")
var route := PackedVector2Array()
var court: StaticBody3D
var samples := 0
var max_error := 0.0

func _review() -> void:
	super._review()
	var data: Dictionary = street.mapped_data
	court = street.get_node_or_null("FBlockPlaza") as StaticBody3D
	if not _require(court != null and Plaza.fits(data) and not Plaza.fits({}), "Missing F Block fit"): return
	var stale := data.duplicate(true)
	for feature in stale.features:
		if feature.id == "way/1412503965":
			feature.roof_outline[6][0] += 0.30
			_require(not Plaza.fits(stale), "Accepted a moved wall")
			feature.roof_outline[6][0] -= 0.30
		if feature.id == "way/1229190547":
			feature.width_m += 0.50
			_require(not Plaza.fits(stale), "Accepted a different crossing")
			feature.width_m -= 0.50
		if Plaza.OMIT.has(feature.id):
			feature.status = "mapped"
			_require(not Plaza.fits(stale), "Accepted a private or lower link")
			feature.status = "omitted"
	_require(Plaza.fits(stale), "A failed case leaked into other fit tests")
	var art := court.get_node("Court") as MeshInstance3D
	if not _require(art.mesh.get_surface_count() == 6, "Unexpected batch count"): return
	var triangles := 0
	for i in art.mesh.get_surface_count():
		var mesh := art.mesh.surface_get_arrays(i)
		var v: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = mesh[Mesh.ARRAY_NORMAL]
		var f: PackedInt32Array = mesh[Mesh.ARRAY_INDEX]
		for j in range(0, f.size(), 3):
			triangles += 1
			var a := v[f[j]]
			var normal := (v[f[j+2]] - a).cross(v[f[j+1]] - a).normalized()
			if not _require(normal.dot(n[f[j]]) > 0.99, "Invalid mesh face in batch %d" % i): return
		for p in v:
			if p.z > 0:
				if not _require(p.y >= 2.55 and p.z > 2.25 and p.z < 2.80, "Relief off wall"): return
			elif p.y > 0.05:
				var dx := minf(absf(p.x-5.50), absf(p.x-16.65))
				if not _require(dx < 2.66 and absf(p.z + 2.82) <= 1.131, "Furniture off island"): return
			elif not _require(p.x >= 0.98 and p.x < 21.22 and p.z >= -5.93 and p.z <= -1.01, "Added road paving"): return
	_require(triangles < 40000, "Exceeded triangle budget")
	var space := street.get_world_3d().direct_space_state
	var solids := 0
	# Check the top of the four seats, four rounded ends and two cores.
	for item in court.get_children():
		if not item is CollisionShape3D: continue
		var size: Vector3
		if item.shape is BoxShape3D:
			size = item.shape.size
		elif item.shape is CylinderShape3D:
			size = Vector3(item.shape.radius * 2.0, item.shape.height, item.shape.radius * 2.0)
		else:
			_require(false, "The mission guide can't see this collider")
			return
		var probe: Vector3 = item.position
		if item.shape is CylinderShape3D:
			probe.x += 0.32 if is_equal_approx(probe.x, 7.50) or is_equal_approx(probe.x, 18.65) else -0.32
		var top := court.to_global(probe + Vector3.UP * 1.6)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 2.2))
		if not _require(hit.get("collider") == court and not item.disabled, "Missing collision"): return
		if not _require(absf(hit.position.y - size.y) < 0.01, "Wrong step height"): return
		_require(absf(probe.z + 2.82) + size.z * 0.5 < 1.14, "Overhung path")
		solids += 1
	_require(solids == 10, "Incorrect seat or planter body count")
	print("F_BLOCK_COURT triangles=", triangles, " solids=", solids)

# On every physics tick stay on the tested surface chain, allowing the
# separately bounded loop on the fitted apron. No mission pathfinder.
func _watch() -> void:
	var p := _position()
	var local := court.to_local(Vector3(p.x, 0, p.y))
	if local.x >= -0.12 and local.x <= 22.46 and local.z >= -5.38 and local.z <= 0.12: return
	var closest := INF
	for i in range(1, route.size()):
		var near := Geometry2D.get_closest_point_to_segment(p, route[i-1], route[i])
		closest = minf(closest, p.distance_to(near))
	max_error = maxf(max_error, closest)
	samples += 1

func _p(x: float, z: float) -> Array:
	var start := _at(F_WALK[-1])
	var axis := start.direction_to(Vector2(441.23, -41.58))
	var at := start + axis * x + Vector2(-axis.y, axis.x) * z
	return [at.x, at.y]

func _visit() -> bool:
	var state: Dictionary = street.missions.state.duplicate(true)
	var start := _position()
	var approach: Array = routes.arrival + routes.park.slice(1, 4) + WEST_RIM + SOUTH + F_WALK
	for point in approach + RR7: route.append(_at(point))
	physics_frame.connect(_watch)
	if not await _walk(approach): return false
	print("F_BLOCK_ARRIVAL actual_m=", walked, " at=", _position())
	await _face("entrance", _at(_p(7.3, -2.2)), -0.66)
	# Encircle each island separately and walk both directions through the gap.
	if not await _walk([_p(1.50, -2.10)]): return false
	await _face("seat", _at(_p(5.40, -2.70)), -0.74)
	if not await _walk([_p(1.50, -5.25)]): return false
	await _face("north", _at(_p(8.80, -1.30)), 0.55)
	if not await _walk([_p(11.10, -5.25)]): return false
	await _face("arc", _at(_p(16.40, -1.10)), 0.42)
	if not await _walk([_p(11.10, 0), F_WALK[-1], _p(11.10, 0), [441.23, -41.58], [442.90, -43.82]]): return false
	await _face("return", _at(_p(14.40, -2.15)), -0.15)
	if not await _walk([_p(20.70, -5.25), _p(11.10, -5.25), _p(11.10, 0), F_WALK[-1]]): return false
	# This reaches the *south* pavement only, not the E Block north route.
	if not await _walk(RR7): return false
	print("F_BLOCK_E_SOUTH at=", _position())
	if not await _walk(_reverse(RR7) + _reverse(approach)): return false
	physics_frame.disconnect(_watch)
	print("F_BLOCK_SURFACE ticks=", samples, " max_error_m=", max_error)
	_require(samples > 20000 and max_error < 0.12, "Deviated from the exterior walk")
	_require(_position().distance_to(start) < 0.09, "Lost the B Block return")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Unexpected access")
	_require(street.missions.walking.build_count == 0 and street.missions.state == state, "Triggered an errand")
	for path in [SAVE, SAVE + ".palika-v1"]:
		_require(not FileAccess.file_exists(path), "Created a save")
	if failure == 0:
		print("DILLI_TEST_F_BLOCK_WALK_OK return=", _position(), " actual_m=", walked)
	return failure == 0
