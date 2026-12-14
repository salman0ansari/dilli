extends SceneTree
## Locks cache invalidation, empty/large fallbacks and independent returned arrays.
const Guide = preload("res://walk_guide.gd")
const Overlook = preload("res://charkha_overlook.gd")

class StubGrid:
	extends "res://walk_grid.gd"
	var calls := 0
	var points := 2

	func route(start: Vector2, goal: Vector2) -> PackedVector2Array:
		if start != Overlook.REJOIN:
			push_error("Unexpected cache origin")
		calls += 1
		var out := PackedVector2Array()
		for i in range(points):
			out.append(Vector2(goal.x + i, goal.y))
		return out

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _twice(guide: Guide, goal: Vector2) -> void:
	guide._rejoin_route(goal)
	guide._rejoin_route(goal)

func _run() -> void:
	var guide := Guide.new()
	var model := StubGrid.new()
	guide._model = model
	model.access = 0
	var a := Vector2(50, 30)
	var b := Vector2(55, 55)

	var original := guide._rejoin_route(a)
	var second := guide._rejoin_route(a)
	_check(model.calls == 1 and original == second, "Same key reached the grid twice")
	original[0] = Vector2(-1, -1)
	second[1] = Vector2(-2, -2)
	_check(guide._rejoin_route(a) == PackedVector2Array([a, a + Vector2.RIGHT]), "Caller mutated a cached path")
	_twice(guide, b)
	_check(model.calls == 2, "Goal change reused stale route or did not cache")
	model.access = 1
	_twice(guide, b)
	model.access = 0
	_twice(guide, b)
	_check(model.calls == 4, "Gate changed the path without invalidating")
	guide._requested += 1
	_twice(guide, b)
	_check(model.calls == 5, "Generation change reused stale route")
	guide.invalidate()
	_check(guide._rejoin_model == null and guide._rejoin_tail.is_empty(), "Invalidation retained a grid or route")
	guide._model = model
	_twice(guide, b)
	_check(model.calls == 6, "Invalidation retained a hit")

	var replacement := StubGrid.new()
	replacement.access = model.access
	guide._model = replacement
	_twice(guide, b)
	_check(replacement.calls == 1, "Replacement grid did not get its own route")
	for points in [0, 1, 513]:
		replacement.points = points
		var goal := b + Vector2(points + 1, 0)
		var before := replacement.calls
		_twice(guide, goal)
		_check(replacement.calls == before + 2, "Unsafe path length was cached")
		_check(guide._rejoin_tail.is_empty(), "Refused path retained data")
	guide.shutdown()
	_check(guide._rejoin_model == null and guide._rejoin_tail.is_empty(), "Shutdown retained cache")
	if failures == 0:
		print("GUIDE_CACHE_CONTRACT_OK")
	quit(int(failures != 0))
