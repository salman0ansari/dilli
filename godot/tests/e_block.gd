extends "res://tests/d_block.gd"
## Free walk through the surface turn. © OpenStreetMap contributors (ODbL),
## game fit and disposition of the corner: docs/e-block.md.
const D_TAIL := [
	[418.81, -254.29], [422.13, -248.7], [423.81, -245.09],
	[425.82, -240.77], [432.03, -243.46]
]
# Node on Radial Road 6, then a point 8.6 m beyond it on the far pavement.
const RADIAL := [[436.78, -234.89], [440.95, -227.37], [445.51, -219.15]]
# This is an original exterior turn; do not follow way/1487225954 (layer -1).
const CORNER := [[441.72, -214.84], [442.93, -212.35]]
const E_WALK := [[446.58, -202.73], [449.11, -192.15], [451.26, -177.61], [451.50, -164.15]]
const Walk := preload("res://e_block.gd")

var walked := 0.0

func _review() -> void:
	super._review()
	var data: Dictionary = street.mapped_data
	var walk := street.get_node_or_null("EBlockWalk") as MeshInstance3D
	if not _require(walk != null and Walk.fits(data) and not Walk.fits({}), "Missing E Block fit"): return
	var stale := data.duplicate(true)
	var rim := PackedVector2Array()
	for feature in stale.features:
		if feature.id == "relation/16792966":
			for point in feature.roof_outline:
				rim.append(_at(point))
			feature.roof_outline[16][1] += 0.2
			_require(not Walk.fits(stale), "Accepted a moved roof")
			feature.roof_outline[16][1] -= 0.2
		if feature.id == "way/1487225954":
			feature.status = "mapped"
			_require(not Walk.fits(stale), "Accepted the lower link as surface")
			feature.status = "omitted"
	stale.tree_sites = []
	_require(not Walk.fits(stale), "Accepted missing mapped trees")
	_require(walk.find_children("*", "CollisionObject3D", true, false).is_empty(), "Added an obstacle")
	var face := walk.get_child(0) as Label3D
	_require(face != null and not face.double_sided and not face.no_depth_test and face.position.y > 4.4, "Misplaced frieze")
	if not _require(walk.mesh.get_surface_count() == 4, "Unexpected batch count"): return
	var paving: Array[PackedVector2Array] = []
	var count := 0
	for i in walk.mesh.get_surface_count():
		var batch := walk.mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = batch[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = batch[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = batch[Mesh.ARRAY_INDEX]
		for j in range(0, index.size(), 3):
			count += 1
			var a := vertices[index[j]]
			var b := vertices[index[j+1]]
			var c := vertices[index[j+2]]
			var n := (c-a).cross(b-a).normalized()
			if not _require(n.dot(normals[index[j]]) > 0.99, "Inverted or degenerate mesh face"): return
			for v in [a, b, c]:
				if not _require(v.y <= 0.09 or v.y >= 4.40, "Mesh protrudes into the walk"): return
				if not _require(v.z > -228.1, "Added paving towards the carriageway"): return
			if i == 1:
				paving.append(PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)]))
	_require(count < 4000, "Exceeded geometry budget")
	print("E_BLOCK_ART triangles=", count, " paving=", paving.size())
	_check_turn(rim, paving)

# Check the estimated elbow separately from either mapped pavement. Probe
# a wider cylinder than the player's 0.32 m radius at intervals under 5 cm.
func _check_turn(rim: PackedVector2Array, paving: Array[PackedVector2Array]) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.55
	shape.height = 1.90
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	var space := street.get_world_3d().direct_space_state
	var from := _at(RADIAL[-1])
	var length := 0.0
	var probes := 0
	var clearance := INF
	for pair in CORNER:
		var to := _at(pair)
		length += from.distance_to(to)
		var intervals := ceili(from.distance_to(to) / 0.05)
		for i in intervals + 1:
			var p := from.lerp(to, float(i) / intervals)
			query.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 1.0, p.y))
			if not _require(space.intersect_shape(query, 1).is_empty(), "Blocked surface turn"): return
			if not _require(not Geometry2D.is_point_in_polygon(p, rim), "Entered the footprint"): return
			for k in rim.size():
				clearance = minf(clearance, p.distance_to(Geometry2D.get_closest_point_to_segment(p, rim[k-1], rim[k])))
			var covered := false
			for tri in paving:
				if Geometry2D.is_point_in_polygon(p, tri):
					covered = true
					break
			if not _require(covered, "Unpaved gap at %s" % p): return
			probes += 1
		from = to
	_require(absf(length - 8.508) < 0.002 and clearance > 1.26, "Unexpected exterior turn geometry")
	print("E_BLOCK_TURN metres=", length, " probes=", probes, " rim_clearance=", clearance)

func _forward(down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.keycode = KEY_W
	key.pressed = down
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	_require(Input.is_physical_key_pressed(KEY_W) == down, "Could not send W")

# Only steer the view. Walk using the game's W input, ordinary controller,
# player capsule, real collision response and mission boundary checks.
func _follow(points: Array, _allow_gate_stop: bool = false) -> bool:
	var walker: CharacterBody3D = street.walker
	_forward(true)
	for goal: Array in points:
		var target := _at(goal)
		if _position().distance_to(target) <= 0.08: continue
		walker.look_at(Vector3(target.x, walker.position.y, target.y), Vector3.UP)
		while _position().distance_to(target) > 0.08:
			await physics_frame
			var prior := _position()
			street._physics_process(1.0 / Engine.physics_ticks_per_second)
			var at := _position()
			walked += prior.distance_to(at)
			if walker.is_on_wall() or at.distance_to(target) >= prior.distance_to(target) or not street.missions.gate_notice.is_empty():
				_forward(false)
				return _require(false, "Obstructed at %s towards %s" % [at, target])
			if walked > 0.6 and not walker.is_on_floor():
				_forward(false)
				return _require(false, "Lost surface at %s" % at)
	_forward(false)
	return failure == 0

func _visit() -> bool:
	var state: Dictionary = street.missions.state.duplicate(true)
	var start := _position()

	# Jog around a mapped tree on the park-side pavement (node/11637194104).
	var approach: Array = routes.arrival + routes.park.slice(1, 5) + [[275.20, -273.13]] + EAST + ROAD + PAVING
	if not await _walk(approach + D_TAIL): return false
	await _face("radial", Vector2(444.5, -215.25), 2.2)
	if not await _walk(RADIAL.slice(0, 2)): return false
	await _face("apron", Vector2(444.4, -215.25), 0.75)
	if not await _walk([RADIAL[-1]]): return false
	await _face("starting", Vector2(442.75, -212.35), -0.8)
	if not await _walk(CORNER): return false
	await _face("arcade", Vector2(447.9, -203.1), 0.25)
	if not await _walk(E_WALK): return false
	await _face("setback", Vector2(459.7, -153.47), 1.6)
	var farthest := _position()
	if not await _walk(_reverse(E_WALK)): return false
	await _face("reverse", Vector2(442.05, -214.12), 0.85)
	if not await _walk(_reverse(CORNER) + _reverse(RADIAL) + _reverse(D_TAIL) + _reverse(approach)): return false
	_require(_position().distance_to(start) < 0.09, "Lost B Block return")
	_require(not _is_open("central-park") and not _is_open("rajiv-chowk"), "Bypassed a lock")
	_require(street.missions.walking.build_count == 0, "Started the errand planner")
	_require(street.missions.state == state and not FileAccess.file_exists(SAVE), "Changed the profile")
	print("DILLI_TEST_E_BLOCK_WALK end=", farthest, " start=", start, " return=", _position(), " actual_m=", walked)
	return failure == 0
