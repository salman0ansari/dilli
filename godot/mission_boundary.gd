extends RefCounted
## Point and segment tests for mission gates in the projected horizontal plane.
## Godot 4.7.2's point-in-polygon test sometimes classified a B Block endpoint
## 43 m north of the park as inside it. Use a horizontal ray, counting a shared
## vertex only once. Scalar operations preserve the precision of the input.
enum Position { OUTSIDE, EDGE, INSIDE }

static func _on_edge(p: Vector2, a: Vector2, b: Vector2) -> bool:
	if p.x < minf(a.x, b.x) or p.x > maxf(a.x, b.x):
		return false
	if p.y < minf(a.y, b.y) or p.y > maxf(a.y, b.y):
		return false
	return (p.x - a.x) * (b.y - a.y) == (p.y - a.y) * (b.x - a.x)

static func _locate(point: Vector2, polygon: PackedVector2Array) -> Position:
	if polygon.size() < 3 or not point.is_finite():
		return Position.OUTSIDE
	var inside := false
	var a := polygon[-1]
	for b in polygon:
		if point.y >= minf(a.y, b.y) and point.y <= maxf(a.y, b.y):
			if _on_edge(point, a, b):
				return Position.EDGE
			if (a.y > point.y) != (b.y > point.y):
				var crossing_x := a.x + (point.y - a.y) * (b.x - a.x) / (b.y - a.y)
				if point.x < crossing_x:
					inside = not inside
		a = b
	return Position.INSIDE if inside else Position.OUTSIDE

static func contains(point: Vector2, polygon: PackedVector2Array) -> bool:
	return _locate(point, polygon) != Position.OUTSIDE

static func blocks(start: Vector2, finish: Vector2, polygon: PackedVector2Array) -> bool:
	var origin := _locate(start, polygon)
	if origin == Position.INSIDE:
		# A restored player inside newly locked geometry must be able to exit.
		return false
	var end := _locate(finish, polygon)
	if end == Position.INSIDE:
		return true
	# A player already touching the edge can follow it or step away. Do not
	# allow a chord between two different edges through a locked interior.
	if end == Position.EDGE:
		if origin == Position.EDGE:
			for i in polygon.size():
				if _on_edge(start, polygon[i - 1], polygon[i]) and _on_edge(finish, polygon[i - 1], polygon[i]):
					return false
		return true
	for i in polygon.size():
		var a := polygon[i - 1]
		var b := polygon[i]
		if origin == Position.EDGE and _on_edge(start, a, b):
			continue
		# Both endpoints can be outside a thin or concave locked area.
		if Geometry2D.segment_intersects_segment(start, finish, a, b) != null:
			return true
	return false
