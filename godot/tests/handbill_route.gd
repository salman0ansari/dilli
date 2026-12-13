extends "res://tests/palika_route.gd"
## Use only AFTER mission_route.gd in its disposable pre-update profile.
## No position, access or mission snapshot is injected. E goes through street.gd.
const Handbill = preload("res://handbill.gd")
const PRIMARY := "user://dilli-progression-v1.txt"
const EXTRA := PRIMARY + ".palika-v1"
var primary_digest := ""
var garden: Dictionary

func _unchanged() -> void:
	_require(FileAccess.get_sha256(PRIMARY) == primary_digest, "Original save changed")
	for area in ["b-block", "central-park", "rajiv-chowk"]:
		_require(_is_open(area), "Lost prior access to " + area)

func _step(a: Vector2, b: Vector2) -> bool:
	return street.missions.allow_walk(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y))

func _seam(open: bool) -> void:
	for x in [231.69, 216.59]:
		var edge := Vector2(x, Handbill.CUT)
		var north := edge + Vector2.UP * 0.00045
		var south := edge + Vector2.DOWN * 0.00045
		_require(_step(north, south) == open, "Wrong southward access at %s" % x)
		_require(_step(south, north), "Blocked exit at %s" % x)
		_require(_step(edge, north) and _step(edge, south) == open, "Wrong edge behavior")
		_require(_step(edge, edge + Vector2.RIGHT) and _step(edge + Vector2.RIGHT, edge), "Blocked seam contact")
		_require(_step(north, north + Vector2.RIGHT) and _step(north + Vector2.RIGHT, north), "Blocked tangent")
		_require(street.missions.gate_notice.is_empty(), "Stale garden denial")
	_require(_step(Vector2(238.01, 3.56), Vector2(237.12, 6.57)), "Closed the old public crossing")
	_require(_step(Vector2(237.12, 6.57), Vector2(242.08, 15.24)), "Closed part of the old garden")
	print("HANDBILL_SEAM open=", open, " entries=2 exits=2 tangents=2 contacts=2")

func _deny_leg(leg: Array, x: float) -> bool:
	var i := 0
	while i < leg.size() and _at(leg[i]).y < Handbill.CUT:
		i += 1
	if not _require(i > 0 and i < leg.size(), "No seam intersection in route"):
		return false
	var stopped := not await _follow(leg.slice(0, i + 1), true)
	var p := _position()
	if not _require(stopped and absf(p.x - x) < 0.3 and p.y <= Handbill.CUT and p.y > Handbill.CUT - 0.12, "Blocked too early or too late: %s" % p):
		return false
	_require(street.missions.gate_notice.contains("Palika"), "Wrong restriction")
	print("HANDBILL_DENIED ", p)
	return await _follow(_reverse(leg.slice(0, i)))

func _walk_to_park() -> bool:
	return await _follow(routes.arrival + routes.park + garden.approach)

func _journey() -> bool:
	await _load_street()
	var host: Node3D = street.missions
	if not _require(host._handbill_profile and host.state.get("next") is Dictionary and host.state.next.command == "palika.accept", "Prepare the terrace, opt in and complete both old jobs first"):
		return false
	_unchanged()
	_require(host.state.active == null and not _is_open(Handbill.AREA), "Premature acceptance or grant")
	_require(host.zones[Handbill.AREA].size() == 9, "Incorrect terrace outline")
	_seam(false)
	if not await _walk_to_park():
		return false
	if not await _deny_leg(garden.outward, 231.69) or not await _deny_leg(_reverse(garden.return), 216.59):
		return false
	_require(host.state.active == null and not FileAccess.file_exists(EXTRA), "Walking wrote a preview save")
	_require(host.walking.build_count == 0 and host.walking.plan_count == 0, "Planned an unaccepted job")
	_interact() # At the old south gate, outside the pickup radius.
	_require(not FileAccess.file_exists(EXTRA), "Remotely accepted the handbill")
	if not await _follow([garden.approach[-2]]) or not _require(host._current_stop() == Handbill.PICKUP, "Wrong pickup"):
		return false
	_require(not host.marker.visible and host.status_label.text.begins_with("E · "), "Missing or duplicated pickup prompt")
	_interact()
	if not _require(FileAccess.file_exists(EXTRA) and host.state.active == "The garden handbill" and not _is_open(Handbill.AREA), "Acceptance failed"):
		return false
	var started := FileAccess.get_sha256(EXTRA)
	_unchanged()
	_seam(false)
	var limit := Time.get_ticks_msec() + 15000
	while host.walking.pending() and Time.get_ticks_msec() < limit:
		await physics_frame
		host.present()
	_require(host.status_label.text.contains("m to go"), "No accepted-job guidance")
	_require(host.walking._path.size() >= 2, "No path to the old steps")
	for p in host.walking._path:
		_require(p.y < Handbill.CUT, "Suggested walking inside the locked garden")
	_interact()
	_require(FileAccess.get_sha256(EXTRA) == started, "Remote delivery changed save")
	if not await _follow(garden.outward.slice(0, 17)):
		return false
	_require(host._current_stop() == Handbill.DROP and host.state.next.command == "palika.deliver", "Wrong hand-in")
	_require(not _is_open(Handbill.AREA) and FileAccess.get_sha256(EXTRA) == started, "Arrival gave the reward")
	_require(not host.marker.visible and host.status_label.text.begins_with("E · "), "Missing or duplicated drop-off prompt")
	_interact()
	if not _require(_is_open(Handbill.AREA) and host.state.active == null and host.state.next == null, "Delivery did not finish the job"):
		return false
	var completed := FileAccess.get_sha256(EXTRA)
	_require(completed != started, "Hand-in was not persisted")
	_unchanged()
	_seam(true)
	print("HANDBILL_HAND_IN ", _position(), " active=", host.state.active)
	if not await _follow(garden.outward.slice(16) + garden.loop + garden.return):
		return false
	_interact()
	street.queue_free()
	await process_frame
	await _load_street()
	_unchanged()
	_seam(true)
	if not _require(_is_open(Handbill.AREA) and street.missions.state.active == null, "Lost access after reload"):
		return false
	if not await _walk_to_park():
		return false
	# Reverse the garden loop on the second visit: both mouths work both ways.
	if not await _follow(_reverse(garden.return) + _reverse(garden.loop) + _reverse(garden.outward)):
		return false
	_require(FileAccess.get_sha256(EXTRA) == completed and street.missions.state.active == null, "Free revisit changed progress")
	_unchanged()
	return true

func _run() -> void:
	if not _require(OS.get_cmdline_user_args().has("--palika-errand") and FileAccess.file_exists(PRIMARY) and not FileAccess.file_exists(EXTRA), "Run after the old two-job journey in a disposable profile, before a garden acceptance"):
		quit(1)
		return
	primary_digest = FileAccess.get_sha256(PRIMARY)
	routes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	garden = JSON.parse_string(FileAccess.get_file_as_string("res://tests/palika-route.json"))
	if not await _journey():
		quit(1)
		return
	if failure == 0:
		print("DILLI_TEST_HANDBILL_ROUTE_OK original=", primary_digest)
	quit(failure)
