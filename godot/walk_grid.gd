extends RefCounted
## Collision-aware guidance in game metres. It never moves the player, grants
## access, changes physical collisions or treats the reconstruction as a map.
const Boundary := preload("res://mission_boundary.gd")
const STEP := 0.625
const RADIUS := 0.32
# Every point of a grid cell lies within sqrt(2) * STEP / 2 of its centre.
# The extra 8 cm covers the line-of-sight sampler's half-step and rounding.
const PAD := RADIUS + 0.707107 * STEP + 0.08
const PARKING_COST := 1.45
const ROAD_COST := 9.0
const PARK := "central-park"
const METRO := "rajiv-chowk"
const GATES := [PARK, METRO, "palika-terrace"]
const INVALID := Vector2i(-1, -1)
var grid := AStarGrid2D.new()
var origin := Vector2.ZERO
var size := Vector2i.ZERO
var access := -1
var areas: Dictionary = {}
var portals := [[], [], []]
var hard: Array[Box] = []
var centre := Vector2.ZERO
var road_min := INF
var road_max := -INF
var crossings := PackedVector2Array()
var heading := PackedVector2Array()

# Flat oriented rectangle, independently of the renderer's mesh layout.
class Box:
	var mid: Vector2
	var axis: Vector2
	var ext: Vector2

	func _init(at: Vector2, direction: Vector2, half: Vector2) -> void:
		mid = at
		axis = direction
		ext = half

	func local(p: Vector2) -> Vector2:
		var d := p - mid
		return Vector2(d.dot(axis), d.cross(axis))

	func blocks(a: Vector2, b: Vector2) -> bool:
		# Separating axes: both box axes and a normal to the segment.
		var p := local(a)
		var q := local(b)
		var m := (p + q) * 0.5
		var d := (p - q) * 0.5
		var limit := ext + Vector2.ONE * (RADIUS + 0.005)
		if absf(m.x) > limit.x + absf(d.x) or absf(m.y) > limit.y + absf(d.y):
			return false
		return absf(m.cross(d)) <= limit.x * absf(d.y) + limit.y * absf(d.x)

func _id(p: Vector2) -> Vector2i:
	return Vector2i(((p - origin) / STEP).round())

func _at(idx: Vector2i) -> Vector2:
	return origin + Vector2(idx) * STEP

func _mark(box: Box, portal: int = -1) -> void:
	var half := box.ext + Vector2.ONE * PAD
	var reach := box.axis.abs() * half.x + box.axis.orthogonal().abs() * half.y
	var lo := _id(box.mid - reach).max(Vector2i.ZERO)
	var hi := _id(box.mid + reach).min(size - Vector2i.ONE)
	if lo.x > hi.x or lo.y > hi.y:
		return
	if portal == -1:
		hard.append(box)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var key := Vector2i(x, y)
			var match_box := box.local(_at(key)).abs()
			if match_box.x > half.x or match_box.y > half.y:
				continue
			if portal == -1:
				grid.set_point_solid(key)
			elif not grid.is_point_solid(key):
				portals[portal].append(key)

# Called on one worker with plain geometry, never scene nodes or the player.
func build(boxes: PackedVector2Array, data: Dictionary, zones: Dictionary) -> bool:
	var bounds: Variant = data.get("bounds", [])
	if not bounds is Array or bounds.size() != 4:
		return false
	var minimum := Vector2(bounds[0], bounds[1])
	var extent := Vector2(bounds[2], bounds[3]) - minimum
	if not minimum.is_finite() or not extent.is_finite() or extent.x < 1.0 or extent.y < 1.0:
		return false
	if extent.x * extent.y > 235000.0 or extent.x > 1000.0 or extent.y > 1000.0:
		return false
	origin = minimum + Vector2.ONE * (STEP * 0.5)
	size = Vector2i((extent / STEP).floor())
	access = -1
	areas = zones
	hard.clear()
	portals = [[], [], []]
	crossings.clear()
	heading.clear()
	road_min = INF
	road_max = -INF
	grid.clear()
	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.cell_size = Vector2.ONE * STEP
	grid.offset = origin
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for i in range(0, boxes.size(), 3):
		_mark(Box.new(boxes[i], boxes[i + 1], boxes[i + 2]))
	for i in GATES.size():
		var key: String = GATES[i]
		var points: PackedVector2Array = areas.get(key, PackedVector2Array())
		for j in points.size():
			var a := points[j]
			var b := points[j - 1]
			if a.distance_squared_to(b) < 0.00001:
				continue
			_mark(Box.new((a + b) * 0.5, a.direction_to(b), Vector2(a.distance_to(b) * 0.5, 0.)), i)
	_roads(data)
	set_access(false, false)
	return not hard.is_empty()

func _roads(data: Dictionary) -> void:
	if not data.has("circle_center"):
		return
	centre = Vector2(data.circle_center[0], data.circle_center[1])
	for c in data.get("crossings", []):
		if c.get("road_id") != "way/23133486":
			continue
		var at := Vector2(c.at[0], c.at[1])
		crossings.append(at)
		heading.append(centre.direction_to(at))
		var radius := centre.distance_to(at)
		road_min = minf(road_min, radius - 5.25)
		road_max = maxf(road_max, radius + 5.25)
	# A parking apron is traversable but less attractive than the arcade.
	# Fit its radial extent from exported illustrative bays, not the QA walk.
	var inner := INF
	var outer := -INF
	for site in data.get("parking_sites", []):
		var point := Vector2(site.at[0], site.at[1])
		var radius := centre.distance_to(point)
		inner = minf(inner, radius - 3.4)
		outer = maxf(outer, radius + 3.4)
	if inner < outer:
		var anchors: Dictionary = data.get("anchors", {})
		var edge := INF
		for key in ["b-block.arcade", "b-block.west-walk"]:
			if anchors.has(key):
				var at: Array = anchors[key].at
				edge = minf(edge, centre.distance_to(Vector2(at[0], at[1])))
		# Prefer the arc between the two fitted apron stops over walking
		# on the forecourt; nothing here is a new physical boundary.
		if edge < INF:
			outer = maxf(outer, edge - STEP)
		_band(inner, outer, PARKING_COST)
	if not crossings.is_empty():
		_band(road_min, road_max, ROAD_COST)

func _band(low: float, high: float, cost: float) -> void:
	# Disfavor the carriageway except at public source crossings. Sampling
	# the annulus row by row avoids scanning unrelated portions of the grid.
	for y in size.y:
		var z := origin.y + STEP * y - centre.y
		if absf(z) > high:
			continue
		var hi := sqrt(maxf(0., high * high - z * z))
		var lo := sqrt(maxf(0., low * low - z * z))
		for sign in [-1., 1.]:
			var left := centre.x + minf(sign * lo, sign * hi)
			var right := centre.x + maxf(sign * lo, sign * hi)
			var start := maxi(0, ceili((left - origin.x) / STEP))
			var end := mini(size.x - 1, floori((right - origin.x) / STEP))
			for x in range(start, end + 1):
				var cell := Vector2i(x, y)
				if cost < ROAD_COST or not _on_crossing(_at(cell)):
					grid.set_point_weight_scale(cell, cost)

func _on_crossing(p: Vector2) -> bool:
	for i in crossings.size():
		var offset := p - crossings[i]
		if offset.length_squared() < 115.0 and absf(offset.cross(heading[i])) <= 1.0:
			return true
	return false

func set_access(park_open: bool, metro_open: bool, terrace_open: bool = false) -> void:
	var mask := int(park_open) | (int(metro_open) << 1) | (int(terrace_open) << 2)
	if access == mask:
		return
	access = mask
	for i in GATES.size():
		for cell: Vector2i in portals[i]:
			grid.set_point_solid(cell, (mask & (1 << i)) == 0)

func _locked(p: Vector2) -> bool:
	for i in GATES.size():
		var key: String = GATES[i]
		if (access & (1 << i)) == 0 and areas.has(key) and Boundary.contains(p, areas[key]):
			return true
	return false

func _connector(a: Vector2, b: Vector2, near: Array[Box]) -> bool:
	for box in near:
		if box.blocks(a, b):
			return false
	for i in GATES.size():
		if (access & (1 << i)) != 0:
			continue
		var key: String = GATES[i]
		var pts: PackedVector2Array = areas.get(key, PackedVector2Array())
		if not pts.is_empty() and Boundary.blocks(a, b, pts):
			return false
	return true

func _nearest(p: Vector2) -> Vector2i:
	var mid := _id(p)
	if not grid.is_in_boundsv(mid):
		return INVALID
	if not grid.is_point_solid(mid):
		return mid
	var near: Array[Box] = []
	for box in hard:
		# At most three grid steps per axis can be searched below.
		if box.mid.distance_to(p) <= box.ext.length() + 4.:
			near.append(box)
	for n in range(1, 4):
		var closest := INF
		var chosen := INVALID
		for y in range(-n, n + 1):
			for x in range(-n, n + 1):
				var test := mid + Vector2i(x, y)
				if maxi(absi(x), absi(y)) != n or not grid.is_in_boundsv(test) or grid.is_point_solid(test):
					continue
				var d := p.distance_squared_to(_at(test))
				if d < closest and _connector(p, _at(test), near):
					closest = d
					chosen = test
		if chosen != INVALID:
			return chosen
	return INVALID

func line(a: Vector2, b: Vector2, prefer_crossings: bool = true) -> bool:
	var threshold := 1.0
	if prefer_crossings and grid.is_in_boundsv(_id(a)) and grid.is_in_boundsv(_id(b)):
		# Crossing the apron on a job to the park is legitimate; do not
		# string-pull across it to skip an otherwise clear arcade walk.
		if grid.get_point_weight_scale(_id(a)) > 1.0 or grid.get_point_weight_scale(_id(b)) > 1.0:
			threshold = PARKING_COST + 0.001
	var n := maxi(1, ceili(a.distance_to(b) / 0.14))
	for i in n + 1:
		var cell := _id(a.lerp(b, float(i) / n))
		if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
			return false
		if prefer_crossings and grid.get_point_weight_scale(cell) > threshold:
			return false
	return true

func route(start: Vector2, goal: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if access < 0 or not start.is_finite() or not goal.is_finite():
		return out
	if start.length_squared() > 1e10 or goal.length_squared() > 1e10 or _locked(start) or _locked(goal):
		return out
	var first := _nearest(start)
	var last := _nearest(goal)
	if first == INVALID or last == INVALID:
		return out
	var path := grid.get_point_path(first, last)
	if path.is_empty():
		return out
	out.append(start)
	if _id(start) != first:
		out.append(path[0])
	if _id(goal) == last:
		path[path.size() - 1] = goal
	var i := 0
	while i < path.size():
		var best := i
		# Probe in growing strides; checking every increasingly long prefix
		# was quadratic on long open stretches. Keep only verified shortcuts.
		var stride := 1
		while best < path.size() - 1:
			var far := mini(best + stride, path.size() - 1)
			if line(out[-1], path[far]):
				best = far
				stride *= 2
				continue
			while far - best > 1:
				var probe := best + ((far - best) >> 1)
				if line(out[-1], path[probe]):
					best = probe
				else:
					far = probe
			break
		if out[-1].distance_to(path[best]) > 0.01:
			out.append(path[best])
		i = best + 1
	if out[-1].distance_to(goal) > 0.01:
		out.append(goal)
	return out
