extends RefCounted
## Mission-only advice. The host still owns input, collision and progression.
## No graph, scene scan or worker is started until an accepted errand asks.
const Overlook := preload("res://charkha_overlook.gd")
const Mohan := preload("res://mohan_singh_overlook.gd")
const Grid := preload("res://walk_grid.gd")
const MiddleCircle := preload("res://middle_circle_loop.gd")
const MAX_REJOIN_POINTS := 512
var _world: Node3D
var _data: Dictionary
var _zones: Dictionary
var _thread := Thread.new()
var _candidate: Grid
var _model: Grid
var _requested := 0
var _building := -1
var _failed := -1
var _watched: Array[Watch] = []
var _spur_rim := PackedVector2Array()
var _middle: MiddleCircle
var _mohan: Mohan
var _middle_props: Array[Grid.Box] = []
var _spur_props: Array[Grid.Box] = []
var _checked_frame := -100
var _watch_cursor := 0
var _path := PackedVector2Array()
var _remaining := PackedFloat32Array()
var _cursor := 1
var _last_pos := Vector2.INF
var _last_goal := Vector2.INF
var _last_access := -1
# Keep only the grid leg from the fixed handoff. Never reuse a player's
# actual approach to that handoff or the resulting compound hint.
var _rejoin_model: Grid
var _rejoin_generation := -1
var _rejoin_goal := Vector2.INF
var _rejoin_at := Vector2.INF
var _rejoin_access := -1
var _rejoin_tail := PackedVector2Array()
var build_count := 0
var plan_count := 0

class Watch:
	var node: CollisionShape3D
	var prior: Transform3D
	var shape: Shape3D
	var disabled: bool
	var extent: Vector3

	func _init(item: CollisionShape3D) -> void:
		node = item
		prior = node.global_transform
		shape = node.shape
		disabled = node.disabled
		extent = size_of()

	func size_of() -> Vector3:
		if shape is BoxShape3D:
			return (shape as BoxShape3D).size
		var cylinder := shape as CylinderShape3D
		return Vector3(cylinder.radius, cylinder.height, cylinder.radius)

	func changed() -> bool:
		if not is_instance_valid(node) or not node.is_inside_tree() or node.disabled != disabled:
			return true
		return node.global_transform != prior or node.shape != shape or size_of() != extent

func attach(world: Node3D, data: Dictionary, zones: Dictionary) -> void:
	_world = world
	_data = data
	_zones = zones

func _geometry_changed(node: Node) -> void:
	if node is CollisionShape3D:
		invalidate()

func _clear_rejoin() -> void:
	_rejoin_model = null
	_rejoin_tail.clear()

func invalidate() -> void:
	_requested += 1
	_clear_rejoin()
	_model = null
	_path.clear()
	_last_goal = Vector2.INF

func shutdown() -> void:
	_clear_rejoin()
	if _thread.is_started():
		_thread.wait_to_finish()
	_candidate = null
	if is_instance_valid(_world) and _world.is_inside_tree():
		var tree := _world.get_tree()
		if tree.node_added.is_connected(_geometry_changed):
			tree.node_added.disconnect(_geometry_changed)
			tree.node_removed.disconnect(_geometry_changed)

func _start() -> void:
	var tree := _world.get_tree()
	if not tree.node_added.is_connected(_geometry_changed):
		tree.node_added.connect(_geometry_changed)
		tree.node_removed.connect(_geometry_changed)
	_watched.clear()
	_spur_props.clear()
	_middle_props.clear()
	_middle = _world.get_node_or_null("MiddleCircleLoop") as MiddleCircle
	var spur := _world.get_node_or_null("CharkhaOverlook")
	_mohan = _world.get_node_or_null("CharkhaOverlook/MohanSinghOverlook") as Mohan
	_spur_rim = Overlook.Regal.outline(Overlook.outline()) if spur else PackedVector2Array()
	_watch_cursor = 0
	_checked_frame = -100
	var boxes := PackedVector2Array()
	# Snapshot only current static collision. The worker never sees Nodes,
	# scene state, an active mission, mutable resources or physics handles.
	for item in _world.find_children("*", "CollisionShape3D", true, false):
		var collider := item as CollisionShape3D
		if not collider.get_parent() is StaticBody3D:
			continue
		var t := collider.global_transform
		var half: Vector3
		if collider.shape is BoxShape3D:
			half = (collider.shape as BoxShape3D).size * 0.5
			if t.origin.y + half.y <= 0.1:
				continue
			if collider.get_parent().get_parent() != _world:
				_watched.append(Watch.new(collider))
		elif collider.shape is CylinderShape3D:
			var cylinder := collider.shape as CylinderShape3D
			half = Vector3(cylinder.radius, cylinder.height * 0.5, cylinder.radius)
			_watched.append(Watch.new(collider))
		else:
			# Do not suggest shortcuts through unrecognised colliders.
			_failed = _requested
			return
		if collider.disabled:
			continue
		# Anything wholly outside the original grid may be discarded by
		# rasterisation. Keep nearby obstacles for the return path,
		# excluding only the fitted spur's own enclosing edges.
		if spur and collider.get_parent() != spur and t.origin.x - half.length() <= Overlook.Regal.LIC.x + 2.0:
			_spur_props.append(Grid.Box.new(Vector2(t.origin.x, t.origin.z), Vector2(t.basis.x.x, t.basis.x.z).normalized(), Vector2(half.x, half.z)))
		if _middle:
			var centre := Vector2(t.origin.x, t.origin.z)
			var reach := half.length()
			if Rect2(46.0, -273.0, 48.0, 215.0).grow(reach).has_point(centre):
				_middle_props.append(Grid.Box.new(centre, Vector2(t.basis.x.x, t.basis.x.z).normalized(), Vector2(half.x, half.z)))
		boxes.append(Vector2(t.origin.x, t.origin.z))
		boxes.append(Vector2(t.basis.x.x, t.basis.x.z).normalized())
		boxes.append(Vector2(half.x, half.z))
	var subset: Dictionary = {}
	for key in ["bounds", "crossings", "circle_center", "parking_sites", "anchors"]:
		if _data.has(key):
			subset[key] = _data[key]
	_candidate = Grid.new()
	_building = _requested
	build_count += 1
	var job := _candidate.build.bind(boxes, subset.duplicate(true), _zones.duplicate(true))
	if _thread.start(job, Thread.PRIORITY_LOW) != OK:
		_candidate = null
		_failed = _requested

func _ready_to_plan() -> bool:
	if not is_instance_valid(_world) or not _world.is_inside_tree():
		return false
	if _thread.is_started():
		if _thread.is_alive():
			return false
		var ok: Variant = _thread.wait_to_finish()
		if _building == _requested:
			if ok == true:
				_model = _candidate
			else:
				_failed = _requested
		_candidate = null
	var now := Engine.get_physics_frames()
	if _model != null and now != _checked_frame and not _watched.is_empty():
		# Catch up after inactivity; on normal walks spread the whole prop
		# read over eight ticks so no one tick must poll hundreds of shapes.
		var elapsed := clampi(now - _checked_frame, 1, 8)
		var budget := ceili(float(_watched.size() * elapsed) / 8.0)
		_checked_frame = now
		for i in budget:
			var prop := _watched[_watch_cursor]
			_watch_cursor = (_watch_cursor + 1) % _watched.size()
			if prop.changed():
				invalidate()
				break
	if _model == null and _failed != _requested:
		_start()
	return _model != null

func pending() -> bool:
	return _thread.is_started()

# The south end returns east of the west cut but stays isolated from
# the main grid. Choose the spur by its actual rim, not by longitude.
func _on_spur(p: Vector2) -> bool:
	return not _spur_rim.is_empty() and Geometry2D.is_point_in_polygon(p, _spur_rim)

func _on_middle(p: Vector2) -> bool:
	return is_instance_valid(_middle) and _middle.contains(p)

func _on_mohan(p: Vector2) -> bool:
	return is_instance_valid(_mohan) and _mohan.contains(p)

func _regal_path(p: Vector2, goal: Vector2) -> PackedVector2Array:
	var back := Overlook.Regal.home(p, Overlook.outline())
	var path := _rejoin_route(goal)
	for i in range(back.size() - 1, -1, -1):
		if path.is_empty() or not _model._connector(back[i], path[0], _spur_props):
			return PackedVector2Array()
		path.insert(0, back[i])
	return path

func _mohan_path(p: Vector2, goal: Vector2) -> PackedVector2Array:
	var back := _mohan.return_to_regal(p)
	var tail := _regal_path(Mohan.FORK, goal)
	if back.is_empty() or tail.is_empty() or back[-1].distance_to(Mohan.FORK) > 0.005:
		return PackedVector2Array()
	# Neither a diagonal through the square nor a new route through a gate.
	for i in range(1, back.size()):
		if not _model._connector(back[i - 1], back[i], _spur_props):
			return PackedVector2Array()
	return back + tail.slice(1)

func _middle_path(p: Vector2, goal: Vector2) -> PackedVector2Array:
	var best := PackedVector2Array()
	var shortest := INF
	for arc in _middle.returns_from(p):
		# Test the full physical corridor, including the retained piece of
		# wall between the two slots, before choosing a path.
		var length := 0.0
		for i in range(1, arc.size()):
			if not _model._connector(arc[i - 1], arc[i], _middle_props):
				length = INF
				break
			length += arc[i - 1].distance_to(arc[i])
		if length < shortest:
			shortest = length
			best = arc
	if best.is_empty():
		return best
	var tail := _rejoin_route(goal, MiddleCircle.ANCHOR)
	if tail.is_empty() or tail[0].distance_to(MiddleCircle.ANCHOR) > 0.005:
		return PackedVector2Array()
	return best + tail.slice(1)

func _rejoin_route(goal: Vector2, handoff := Overlook.REJOIN) -> PackedVector2Array:
	# The worker publishes a fresh grid after a geometry invalidation.
	# Between publications its only mutable routing input is gate access.
	if (_rejoin_model == _model and _rejoin_generation == _requested
			and _rejoin_goal == goal and _rejoin_at == handoff and _rejoin_access == _model.access):
		return _rejoin_tail.duplicate()
	_clear_rejoin()
	var tail := _model.route(handoff, goal)
	# Missing/degenerate routes and unusually large results are not cached.
	if tail.size() >= 2 and tail.size() <= MAX_REJOIN_POINTS:
		_rejoin_model = _model
		_rejoin_generation = _requested
		_rejoin_goal = goal
		_rejoin_at = handoff
		_rejoin_access = _model.access
		_rejoin_tail = tail.duplicate()
	return tail

func _plan(p: Vector2, goal: Vector2) -> void:
	plan_count += 1
	_cursor = 1
	_last_pos = p
	_last_goal = goal
	_last_access = _model.access
	# Keep the original graph and gates. Retrace the curved spur to
	# its straight reach before asking the grid for the rest of the job.
	if _on_middle(p):
		_path = _middle_path(p, goal)
	elif _on_mohan(p):
		_path = _mohan_path(p, goal)
	elif _on_spur(p):
		_path = _regal_path(p, goal)
	else:
		_path = _model.route(p, goal)
	_remaining.resize(_path.size())
	if _path.size() > 0:
		_remaining[-1] = 0.0
	for i in range(_path.size() - 2, -1, -1):
		_remaining[i] = _remaining[i + 1] + _path[i].distance_to(_path[i + 1])

func _ordinary_leg(p: Vector2, ahead: Vector2) -> bool:
	if _on_mohan(p) or _on_mohan(ahead):
		return _model._connector(p, ahead, _spur_props)
	if _on_middle(p) or _on_middle(ahead):
		return _model._connector(p, ahead, _middle_props)
	return _model.line(p, ahead, false)

func hint(p: Vector2, goal: Vector2, park_open: bool, metro_open: bool, terrace_open: bool = false) -> Dictionary:
	if not p.is_finite() or not goal.is_finite() or not _ready_to_plan():
		return {}
	_model.set_access(park_open, metro_open, terrace_open)
	if _last_goal != goal or _last_access != _model.access:
		_clear_rejoin()
		_plan(p, goal)
	elif _path.size() < 2:
		if p.distance_to(_last_pos) > 1.0:
			_plan(p, goal)
	elif p.distance_to(_last_pos) > 0.22:
		var leg := Geometry2D.get_closest_point_to_segment(p, _path[_cursor - 1], _path[_cursor])
		if leg.distance_to(p) > 1.15 or (leg.distance_to(p) > 0.10 and not _ordinary_leg(p, _path[_cursor])):
			_plan(p, goal)
		_last_pos = p
	if _path.size() < 2:
		return {}
	while _cursor < _path.size() - 1 and p.distance_to(_path[_cursor]) < 0.72:
		if p.distance_to(_path[_cursor]) > 0.08:
			var ahead := _path[_cursor+1]
			if _on_spur(p) and (ahead == Overlook.REJOIN or _on_spur(ahead)):
				if not Overlook.Regal.clear_of_sides(p, ahead, _spur_rim) or not _model._connector(p, ahead, _spur_props):
					break
			elif not _ordinary_leg(p, ahead):
				break
		_cursor += 1
	var next := _path[_cursor]
	return {"at": next, "metres": p.distance_to(next) + _remaining[_cursor], "direct": _cursor == _path.size() - 1}
