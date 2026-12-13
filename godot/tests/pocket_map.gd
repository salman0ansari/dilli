extends "res://tests/mission_route.gd"
## Use an empty disposable profile, or --map-unlocked with the same profile
## after the full --map-journey run. The only game writes are normal hand-ins.
const PROFILE := "user://dilli-progression-v1.txt"
const EXTRA := PROFILE + ".palika-v1"
const AREA := "palika-terrace"
var output := ""
var journey := false
var loads := 0
var stages := {}

func _key(down: bool, repeat := false) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_M
	e.keycode = KEY_M
	e.pressed = down
	e.echo = repeat
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _settle() -> void:
	for frame in 3:
		await process_frame

func _readiness() -> void:
	var m: Control = street.pocket_map
	var has_park := _is_open("central-park")
	var has_gate := _is_open("rajiv-chowk")
	_require(m._parks.has(street.missions.zones["central-park"]), "Map does not match the playable park")
	_require(m != null and m.visible and m.is_processing(), "No open sheet")
	var ext: Dictionary = street.mapped_data.get("walking_extension", {})
	var terrace: bool = ext.get("id") == AREA
	_require(m._rows.size() == 3 + int(has_park) + int(terrace), "Wrong place count")
	if terrace:
		var args := OS.get_cmdline_user_args()
		var expected := "Free roam preview"
		if args.has("--palika-errand"):
			expected = "Open" if _is_open(AREA) else "Locked"
			if args.has("--expect-unavailable"):
				expected = "Unavailable"
		_require(m._rows[3].place == "Palika terrace" and m._rows[3].status == expected, "Bad terrace key")
		_require(m._places[3] == _at(ext.stop.at) and Geometry2D.is_point_in_polygon(m._places[3], m._notch), "Displaced terrace stop")
		_require(m._notch.size() == ext.outline.size(), "Wrong notch")
		for i in ext.outline.size():
			_require(m._notch[i] == _at(ext.outline[i]), "Changed outline")
		for outside in [Vector2(110, 80), Vector2(340, 80), Vector2(266, 145)]:
			_require(not Geometry2D.is_point_in_polygon(outside, m._outline_game), "Exposed unplayable garden corner")
		for inside in [Vector2(238, 6), Vector2(231.69, 50.51), Vector2(216.59, 50.51), m._places[3]]:
			_require(Geometry2D.is_point_in_polygon(inside, m._outline_game), "Hidden playable point")
	else:
		_require(not str(m._rows).contains("Palika") and m._notch.is_empty() and m._outline_game.is_empty(), "Terrace leaked into the original ring")
	if terrace and m._terrace_state == "Locked" and has_park and has_gate:
		_require(m._bill_at == street.missions.stops.get("central-park.south-path"), "Missing pickup on M")
		_require(m._bill_label == "Handbill pickup" and m._bill_badge.is_finite(), "Missing pickup key")
	else:
		_require(not m._bill_at.is_finite() and not m._bill_badge.is_finite() and m._bill_label.is_empty(), "Unexpected handbill")
	_require(m._rows[0].status == "Open", "B Block should always be open")
	_require(m._rows[1].status == ("Open" if has_park else "Locked"), "Wrong park access")
	_require(m._rows[2].status == ("Open" if has_gate else "Locked"), "Wrong Gate 1 access")
	_require(str(m._rows).contains("National flag") == has_park, "Flag revealed prematurely or missing")
	_require(m._pos.distance_to(_position()) < 0.0001, "Marker lagged the player")
	var v: Vector3 = -street.walker.global_basis.z
	_require(m._heading.distance_to(Vector2(v.x, v.z).normalized()) < 0.0001, "Heading not live")
	var stamp := "%s/%s" % [m._rows[1].status, m._rows[2].status]
	if not stages.has(stamp):
		print("POCKET_STATE ", stamp, " count=", m._rows.size(), " terrace=", m._terrace_state)
	stages[stamp] = true
	_hud_clear()

func _hud_clear() -> void:
	var card: Rect2 = street.pocket_map._card
	if card.position != Vector2.ZERO:
		var text: Rect2 = street.missions.status_label.get_rect()
		_require(text.end.y + 8.0 <= card.position.y, "Inset overlaps the job prompt")

func _layout() -> void:
	_hud_clear()
	var m: Control = street.pocket_map
	_require(m._labels.size() == 5 + m._rows.size() * 2 - int(m._short_flag()) + (3 if m._walks else 0), "Missing labels")
	var box: Rect2 = m._card
	_require(Rect2(Vector2.ZERO, m.size).encloses(box), "Card clipped")
	for i in m._labels.size():
		var r: Rect2 = m._labels[i]
		_require(box.encloses(r), "Label %d clipped at %s: %s" % [i, m.size, r])
		_require(not m._paper.get_rect().intersects(r), "Label overlaps geometry %d at %s" % [i, m.size])
		for j in i:
			_require(not m._labels[j].intersects(r), "Label overlap %d/%d at %s: %s %s" % [i, j, m.size, r, m._labels[j]])
	if m._has_terrace or m._walks:
		_require(m._labels[0].end.x < m._you_center().x - 12.0, "Map title overlaps heading")
	if m._bill_at.is_finite():
		var icon: Vector2 = m._bill_badge
		_require(Rect2(Vector2.ZERO, m._paper.size).grow(-10.0).has_point(icon), "Handbill clipped")
		_require(icon.distance_to(m._project(m._pos)) >= 22.99, "Handbill hides the player")
		for badge in m._badges:
			_require(icon.distance_to(badge) >= 20.99, "Handbill covers a number")
	var b: Rect2 = m._bounds
	var nw: Vector2 = m._project(b.position)
	var se: Vector2 = m._project(b.end)
	_require(nw.x >= 11.99 and nw.y >= 11.99 and se.x <= m._paper.size.x - 11.99 and se.y <= m._paper.size.y - 11.99, "Map exceeds outline")
	_require(m._project(b.position + Vector2.RIGHT).x > nw.x and m._project(b.position + Vector2.DOWN).y > nw.y, "Incorrect map axes")
	_require(m._badges.size() == m._rows.size(), "Unexpected map marker count")
	for i in m._badges.size():
		var badge: Vector2 = m._badges[i]
		if m._rows[i].status == "Unavailable":
			_require(not badge.is_finite(), "Bad availability marker")
			continue
		if i == 3 and m._has_terrace:
			var point: Vector2 = (badge - m._paper.size * 0.5) / m._scale() + m._bounds.get_center()
			_require(Geometry2D.is_point_in_polygon(point, m._notch), "Terrace number not inside the notch at spawn")
		_require(Rect2(Vector2.ZERO, m._paper.size).grow(-9.0).has_point(badge), "Number clipped at %s" % m.size)
		_require(badge.distance_to(m._project(m._pos)) >= 19.99, "Number covers player")
		for j in i:
			_require(badge.distance_to(m._badges[j]) >= 19.99, "Numbers overlap")
	if m._walks:
		_require(m._walk_tags.size() == 3, "Missing a free walk name")
		for at: Vector2 in m._walk_tags:
			_require(Rect2(Vector2.ZERO, m._paper.size).grow(-8).has_point(at), "Clipped block name")
			_require(at.distance_to(m._bill_badge) >= 20, "Name hides handbill")
			_require(at.distance_to(m._project(m._pos)) >= 20, "Name hides player")
			for dot in m._badges:
				_require(at.distance_to(dot) >= 19.99, "Name hides access")
	else:
		_require(m._walk_tags.is_empty(), "Unverified map has labels")
	print("POCKET_LAYOUT ", m.size, " card=", box, " drawing=", m._paper.get_rect(), " labels=", m._labels.size())

func _load_street() -> void:
	await super._load_street()
	loads += 1
	_require(street.pocket_map == null, "Map was created at startup")
	if loads == 1:
		_require(not ResourceLoader.has_cached("res://pocket_map.gd"), "Map was preloaded")
	_key(false)
	_key(true, true)
	_require(street.pocket_map == null, "Release or key repeat created a map")
	if journey:
		_key(true)
		await _settle()
		_readiness()
		if loads == 2:
			_require(stages.has("Locked/Locked") and stages.has("Open/Locked") and stages.has("Open/Open"), "Did not observe all unlocks")
			_require(_is_open("central-park") and _is_open("rajiv-chowk"), "Lost unlock after reload")

func _follow(points: Array, allow_gate_stop: bool = false) -> bool:
	var ok := await super._follow(points, allow_gate_stop)
	if journey:
		await _settle()
		_readiness()
	return ok

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	journey = args.has("--map-journey")
	if journey:
		if DisplayServer.get_name() == "headless":
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
			root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
			root.content_scale_size = Vector2i(360, 500)
		await super._run()
		return
	for a in args:
		if a.begins_with("--map-output="):
			output = a.trim_prefix("--map-output=")
	var unlocked := args.has("--map-unlocked")
	if not _require(FileAccess.file_exists(PROFILE) == unlocked, "Use an empty profile or --map-unlocked after a successful journey"):
		quit(1)
		return
	if not output.is_empty() and not _require(DirAccess.dir_exists_absolute(output) and DisplayServer.get_name() != "headless", "Native capture needs output directory and display"):
		quit(1)
		return
	var digest := FileAccess.get_sha256(PROFILE) if unlocked else ""
	var extra := FileAccess.get_sha256(EXTRA) if FileAccess.file_exists(EXTRA) else ""
	await _load_street()
	_require(_is_open("central-park") == unlocked and _is_open("rajiv-chowk") == unlocked, "Wrong profile state")
	var untouched: Dictionary = street.missions.state.duplicate(true)
	var original: Transform3D = street.walker.global_transform
	var view: Transform3D = street.camera.transform
	var mode := Input.mouse_mode
	var before := Time.get_ticks_usec()
	_key(true)
	print("POCKET_FIRST_US ", Time.get_ticks_usec() - before)
	await _settle()
	var m: Control = street.pocket_map
	if not _require(m != null and m.visible, "M failed"):
		quit(1)
		return
	_readiness()
	if DisplayServer.get_name() == "headless":
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		for size in [Vector2i(320, 240), Vector2i(320, 430), Vector2i(360, 500), Vector2i(420, 430), Vector2i(560, 430), Vector2i(478, 474), Vector2i(480, 495), Vector2i(559, 495), Vector2i(560, 505), Vector2i(550, 510), Vector2i(640, 400), Vector2i(1440, 900)]:
			root.content_scale_size = size
			await _settle()
			_require(m.size == Vector2(size), "Test viewport failed")
			_layout()
	else:
		_layout()
		if not output.is_empty():
			await RenderingServer.frame_post_draw
			var tag := "open" if unlocked else "locked"
			var name := "%s-%dx%d.png" % [tag, m.size.x, m.size.y]
			_require(root.get_texture().get_image().save_png(output.path_join(name)) == OK, "Capture failed")
	_key(false)
	_require(not m.visible and not m.is_processing(), "M release left map active")
	_key(true)
	_require(street.pocket_map == m and m.visible, "Repeated M made a second map")
	root.focus_exited.emit()
	_require(not m.visible and not m.is_processing(), "Lost focus left a map active")
	_key(false)
	_require(street.walker.global_transform == original and street.camera.transform == view and Input.mouse_mode == mode, "Map changed camera or movement")
	if DisplayServer.get_name() == "headless":
		_key(true)
		var old: Vector2 = m._heading
		street.walker.rotate_y(PI * 0.5)
		var target: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json")).arrival
		_require(await _follow(target), "Cannot move while holding M")
		await _settle()
		_readiness()
		_require(absf(old.dot(m._heading)) < 0.001, "Turn not reflected in heading")
		_key(false)
	_require(street.missions.state == untouched and street.missions.state.active == null, "Map changed progress")
	var planner = street.missions.walking
	_require(planner.build_count == 0 and planner.plan_count == 0, "Map requested a route")
	_require(not planner.pending() and planner._watched.is_empty(), "Map started background guidance")
	_require(FileAccess.file_exists(PROFILE) == unlocked and (not unlocked or FileAccess.get_sha256(PROFILE) == digest), "Profile changed")
	var after := FileAccess.get_sha256(EXTRA) if FileAccess.file_exists(EXTRA) else ""
	_require(extra == after, "Terrace ledger changed")
	if failure == 0:
		print("DILLI_POCKET_MAP_OK")
	quit(failure)
