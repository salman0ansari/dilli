extends "res://tests/mission_route.gd"
## Optional narrow-screen HUD captures: -- --hud-output=/absolute/empty/directory
var output := ""

func _no_hint(where: String) -> void:
	var status: String = street.missions.status_label.text
	for token in ["Straight ahead", "Bear ", "Turn ", "m to go"]:
		_require(not status.contains(token), where + " gave directions")
	_require(not street.missions.marker.visible, where + " showed a route marker")

func _frame(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await _measure(name)
		return
	# The headless display reports a 64 px placeholder window. Exercise
	# the real CanvasLayer in explicit game viewports, not that placeholder.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	for size in [Vector2i(320, 240), Vector2i(360, 500), Vector2i(1440, 900)]:
		root.content_scale_size = size
		await _measure(name)
		_require(street.missions.status_label.get_viewport_rect().size == Vector2(size), "Invalid test viewport")

func _measure(name: String) -> void:
	await process_frame
	await process_frame
	var text: Label = street.missions.status_label
	var title: Label = text.get_parent().get_node("PlaceCaption")
	var area := text.get_viewport_rect()
	_require(title.text.contains("© OpenStreetMap contributors"), "Missing attribution")
	if OS.get_cmdline_user_args().has("--illustrative-glazing"):
		_require(title.text.contains("glazing"), "Missing glazing credit")
	_require(title.get_rect().end.y <= text.get_rect().position.y, "Overlapping labels")
	_require(area.encloses(title.get_rect()) and area.encloses(text.get_rect()), "HUD overflow")
	if area.size.x >= 1200:
		_require(text.position.y == 43.0, "Desktop status moved")
	print("GUIDE_HUD ", name, " ", area.size, " title=", title.get_rect(), " status=", text.get_rect(), " ", text.text)
	if not output.is_empty():
		await RenderingServer.frame_post_draw
		_require(root.get_texture().get_image().save_png(output.path_join(name + ".png")) == OK, "Capture failed")

func _ready_hint() -> void:
	var deadline := Time.get_ticks_msec() + 10000
	street.missions.present()
	while street.missions.walking.pending() and Time.get_ticks_msec() < deadline:
		await physics_frame
		street.missions.present()
	_require(not street.missions.walking.pending(), "Timed out waiting for route")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hud-output="):
			output = arg.trim_prefix("--hud-output=")
			if not _require(DirAccess.dir_exists_absolute(output), "Specify an empty output directory"):
				quit(1)
				return
	if not _require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Use a fresh profile"):
		quit(1)
		return
	routes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	await _load_street()
	var host: Node3D = street.missions
	if not _require(host != null and host.availability == "all", "Missing mapped build"):
		quit(1)
		return
	_no_hint("Free roam")
	await _frame("optional")
	_interact() # Too far away. The stale approach warning must clear at talk range.
	if not await _follow(routes.arrival):
		quit(1)
		return
	var guide = host.walking
	_require(guide.build_count == 0 and guide.plan_count == 0 and not guide.pending(), "Work before acceptance")
	_require(guide._watched.is_empty(), "Scanned props before acceptance")
	_require(host.status_label.text.begins_with("E · ") and not host.status_label.text.contains("Move closer"), "Invalid interaction prompt")
	await _frame("offer")
	_interact()
	await _ready_hint()
	_require(host.state.active is String and host.status_label.text.contains("m to go"), "Missing accepted guidance")
	await _frame("active")
	# Only alter the test's target lookup; the profile, gate flags and real
	# Rust mission remain untouched. Do not draw towards a locked goal.
	var key: String = host.state.next.stop
	var target: Vector2 = host.stops[key]
	host.stops[key] = host.stops["central-park.path"]
	host.present()
	_no_hint("Locked stop")
	_require(host.status_label.text == "No clear route from here", "Missing locked-stop fallback")
	host.stops[key] = target
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.0, 1.8, 5.0)
	shape.shape = box
	body.position = Vector3(target.x, 0.9, target.y)
	body.add_child(shape)
	street.add_child(body)
	await _ready_hint()
	_no_hint("Blocked stop")
	_require(host.status_label.text.ends_with("No clear route from here"), "Missing obstacle fallback")
	await _frame("unreachable")
	body.queue_free()
	await process_frame
	await _ready_hint()
	_require(host.status_label.text.contains("m to go"), "Did not recover when the obstacle left")
	if failure == 0:
		print("DILLI_GUIDANCE_HUD_OK")
	quit(failure)
