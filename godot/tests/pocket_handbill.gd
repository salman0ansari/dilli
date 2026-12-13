extends "res://tests/handbill_route.gd"
## Same physical gates and E presses as the handbill journey, with M held.
## Start after the original two errands in the same disposable profile.
var seen := {}
var loads := 0

func _check_sheet() -> void:
	var m: Control = street.pocket_map
	if not _require(m != null and m.visible and m.is_processing(), "Sheet closed during the walk"):
		return
	var state := "Open" if _is_open(Handbill.AREA) else "Locked"
	_require(m._rows.size() == 5 and m._rows[3].status == state, "Terrace key did not follow hand-in")
	_require(m._rows[4].place == "National flag", "Missing flag")
	_require(m._pos.distance_to(_position()) < 0.0001, "Stale location")
	var pin: Vector2 = m._badges[3]
	var centre: Vector2 = (pin - m._paper.size * 0.5) / m._scale() + m._bounds.get_center()
	_require(Geometry2D.is_point_in_polygon(centre, m._outline_game), "Number inside an unplayable corner")
	_require(pin.distance_to(m._project(m._pos)) >= 19.99, "Number hides the heading")
	_require(Geometry2D.is_point_in_polygon(m._places[3], m._notch), "Marker shifted outside garden")
	var stage := "active" if street.missions.state.active != null else state
	if stage == "Open":
		_require(not m._bill_at.is_finite() and not m._bill_badge.is_finite() and m._bill_label.is_empty(), "Handbill lingered after hand-in")
	else:
		var pickup := stage == "Locked"
		var stop := Handbill.PICKUP if pickup else Handbill.DROP
		var expected := "Handbill pickup" if pickup else "Handbill drop-off"
		if street.missions._current_stop() == stop:
			expected = "E · Take handbill" if pickup else "E · Drop off handbill"
			seen[stop] = true
		_require(m._bill_label == expected, "Stale handbill key: " + expected)
		_require(m._bill_at == street.missions.stops[stop] and m._bill_badge.is_finite(), "Wrong handbill stop")
		_require(m._bill_badge.distance_to(m._project(m._pos)) >= 22.99, "Envelope covers player")
		_require(m._labels[0].end.x < m._you_center().x - 12.0, "Title covers heading")
		for mark in m._walk_tags:
			_require(m._bill_badge.distance_to(mark) >= 20, "Letter covers envelope")
		for mark in m._badges:
			_require(m._bill_badge.distance_to(mark) >= 20.99, "Envelope covers landmark")
	if not seen.has(stage):
		seen[stage] = true
		print("MAP_HANDBILL ", stage, " terrace=", state, " loads=", loads)
	if m._card.position != Vector2.ZERO:
		_require(street.missions.status_label.get_rect().end.y + 8.0 <= m._card.position.y, "Map obscures E prompt")

func _load_street() -> void:
	if DisplayServer.get_name() == "headless":
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		root.content_scale_size = Vector2i(320, 240) if loads == 0 else Vector2i(320, 430)
	await super._load_street()
	loads += 1
	_require(street.pocket_map == null, "Eager sheet")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_M
	key.pressed = true
	street._unhandled_input(key)
	for i in 3:
		await process_frame
	_check_sheet()
	if loads == 2:
		_require(seen.has("Locked") and seen.has("active") and seen.has("Open"), "Missed handbill state before reload")
		_require(seen.has(Handbill.PICKUP) and seen.has(Handbill.DROP), "Missed a handbill E prompt")
		_require(_is_open(Handbill.AREA) and street.missions.state.active == null, "Unlock did not survive reload")
		print("MAP_HANDBILL_RELOAD_OK")

func _follow(points: Array, allow_gate_stop: bool = false) -> bool:
	# Verify pickup switched to delivery *before* the next movement. The
	# terrace remains locked throughout; movement must not trigger the update.
	for i in 3:
		await process_frame
	_check_sheet()
	var ok := await super._follow(points, allow_gate_stop)
	for i in 3:
		await process_frame
	_check_sheet()
	return ok
