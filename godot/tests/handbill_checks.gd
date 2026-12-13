extends "res://tests/mission_route.gd"
## Read-only checks against an earned two-job profile, before the first new E.
const Handbill = preload("res://handbill.gd")
const Grid = preload("res://walk_grid.gd")
const Boundary = preload("res://mission_boundary.gd")
const PRIMARY := "user://dilli-progression-v1.txt"
const EXTRA := PRIMARY + ".palika-v1"

func _detour(garden: PackedVector2Array) -> void:
	# A synthetic obstruction between the two old lanes: going south into
	# the new ground would be shorter. It must not be offered while locked.
	var grid := Grid.new()
	var boxes := PackedVector2Array([Vector2(224.1, 41.0), Vector2.RIGHT, Vector2(1.2, 11.8)])
	if not _require(grid.build(boxes, {"bounds": [200, 20, 250, 90]}, {Handbill.AREA: garden}), "Test grid failed"):
		return
	var east := Vector2(231.69, 48.2)
	var west := Vector2(216.59, 48.2)
	var inside := Vector2(231.69, 55.0)
	for active: bool in [false, true, false]:
		grid.set_access(true, true, active)
		_require(grid.line(east, inside) == active, "Line shortcut ignored the gate")
		_require(grid.route(east, inside).is_empty() != active, "Endpoint access did not change")
		var path := grid.route(east, west)
		_require(path.size() > 2, "Missing detour")
		var entered := false
		for i in range(1, path.size()):
			entered = entered or Boundary.blocks(path[i - 1], path[i], garden)
		_require(entered == active, "Planner used the wrong side of the wall")
		print("HANDBILL_DETOUR access=", active, " entered=", entered, " corners=", path.size())

func _invalid_geometry() -> void:
	var parked: Node3D = street.missions
	var host: Node3D = load("res://mission_walk.gd").new()
	host.availability = parked.availability
	# Change only disposable geometry, never the game scene or progress.
	for fault in ["missing", "ring", "seam", "barrier", "stop", "path", "crossing"]:
		var data: Dictionary = street.mapped_data.duplicate(true)
		match fault:
			"missing": data.erase("walking_extension")
			"ring": data.walking_extension.outline[3][0] += 1.0
			"seam": data.walking_extension.seam.reverse()
			"barrier": data.barriers.pop_back()
			"stop": data.walking_extension.stop.at[0] += 2.0
			"crossing": data.crossings = []
			"path": data.features = data.features.filter(func(f): return f.id != "way/1306311539")
		host.zones = parked.zones.duplicate(true)
		host.zones.erase(Handbill.AREA)
		_require(not Handbill.prepare(host, data), "Accepted invalid garden: " + fault)
		_require(not host.stops.has(Handbill.PICKUP), "Offered unverified errand")
		_require(not host.allow_walk(Vector3(231.69, 0, 50.4), Vector3(231.69, 0, 50.6)), "Invalid extension left open")
		_require(host.allow_walk(Vector3(231.69, 0, 50.6), Vector3(231.69, 0, 50.4)), "Invalid extension blocked exit")
		_require(host.allow_walk(Vector3(238.01, 0, 3.56), Vector3(237.12, 0, 6.57)), "Invalid extension blocked old path")
	host.free()
	print("HANDBILL_INVALID_GEOMETRY guards=7")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not _require(FileAccess.file_exists(PRIMARY), "Complete both original jobs in a disposable profile first"):
		quit(1)
		return
	var original := FileAccess.get_sha256(PRIMARY)
	var extra := FileAccess.get_sha256(EXTRA) if FileAccess.file_exists(EXTRA) else ""
	await _load_street()
	var host: Node3D = street.missions
	var has_garden: bool = street.mapped_data.has("walking_extension")
	var gated: bool = has_garden and args.has("--palika-errand")
	var offer: bool = gated and not args.has("--expect-unavailable")
	if not _require(_is_open("central-park") and _is_open("rajiv-chowk"), "Missing old unlocks"):
		quit(1)
		return
	_require(_is_open("b-block") and not _is_open(Handbill.AREA), "Unexpected reward")
	_require(host.state.active == null, "Unexpected active job")
	_require(host.zones.has(Handbill.AREA) == gated, "Preview flag leaked or missing")
	if offer:
		_require(host.state.next is Dictionary and host.state.next.command == "palika.accept", "Missing voluntary job")
		_detour(host.zones[Handbill.AREA])
		_invalid_geometry()
	else:
		_require(host.state.next == null, "Offered unavailable job")
	if has_garden:
		_require(host.allow_walk(Vector3(231.69, 0, 50.4), Vector3(231.69, 0, 50.6)) != gated, "Wrong seam access")
	_require(host.walking.build_count == 0 and host.walking.plan_count == 0, "Planned before acceptance")
	_require(FileAccess.get_sha256(PRIMARY) == original, "Changed primary save")
	var after := FileAccess.get_sha256(EXTRA) if FileAccess.file_exists(EXTRA) else ""
	_require(after == extra, "Changed garden save")
	if failure == 0:
		print("DILLI_TEST_HANDBILL_CHECKS_OK terrace=", has_garden, " gated=", gated, " offered=", offer)
	quit(failure)
