extends Control
## Hold-to-read local diagram. Only the existing game scene supplies data.
## Geometry is prepared once, and the marker layer sleeps when closed.
const Handbill = preload("res://handbill.gd")
const Overlook := preload("res://charkha_overlook.gd")
const MiddleCircle := preload("res://middle_circle_loop.gd")
const MIDDLE_INK := Color("226776")
const Mohan := preload("res://mohan_singh_overlook.gd")
const MOHAN_INK := Color("7b522a")
const Walks := preload("res://pocket_walks.gd")
const EAST_INK := Color("006a59")
const WEST_INK := Color("854274")
const OUTSIDE := Color("becbc9")
const PAPER := Color("fff9e7")
const INK := Color("182e36")
const MUTED := Color("425762")
const VERMILION := Color("a33320")
const BLUE := Color("005caf")
const GROUND := Color("f1ead7")
const TREES := Color("a6cbb2")
const BLOCK := Color("b1aa99")
const PARK := "central-park"
const GATE := "rajiv-chowk"
const NO_POINT := Vector2(INF, INF)

var _body: CharacterBody3D
var _jobs: Node3D
var _hud: Label
var _bounds: Rect2
var _walks := false
var _walk_tags := PackedVector2Array()
var _blocks: Array[PackedVector2Array] = []
# Optional southern extension, reviewed in game coordinates on first M.
# The bare geometry preview has no mission zone and earns no unlock.
var _has_terrace := false
var _notch := PackedVector2Array()
var _spur := PackedVector2Array()
var _middle: MiddleCircle
var _mohan: Mohan
var _outline_game := PackedVector2Array()
var _terrace_state := ""
var _bill_at := NO_POINT
var _bill_badge := NO_POINT
var _bill_label := ""
var _parks: Array[PackedVector2Array] = []
var _yards: Array[PackedVector2Array] = []
var _places := PackedVector2Array()
var _paper := Control.new()
var _pins := Control.new()
var _card: Rect2
var _key: Rect2
var _tight := false
var _rows: Array[Dictionary] = []
var _pos: Vector2
var _heading: Vector2
var _park_state := ""
var _gate_state := ""
var _labels: Array[Rect2] = []
var _badges := PackedVector2Array()

func _point(pair: Variant) -> Vector2:
	if pair is Array and pair.size() == 2 and (pair[0] is float or pair[0] is int) and (pair[1] is float or pair[1] is int):
		return Vector2(pair[0], pair[1])
	return NO_POINT

func _outline(raw: Variant) -> PackedVector2Array:
	var points := PackedVector2Array()
	if raw is Array and raw.size() >= 3:
		for pair: Variant in raw:
			var p := _point(pair)
			if not p.is_finite():
				return PackedVector2Array()
			points.append(p)
	if points.size() < 3:
		return PackedVector2Array()
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	if not box.intersects(_bounds) or Geometry2D.triangulate_polygon(points).is_empty():
		return PackedVector2Array()
	return points

func attach(data: Dictionary, body: CharacterBody3D, jobs: Node3D) -> void:
	name = "PocketMap"
	_body = body
	_walks = Walks.fits(data, body.get_parent())
	_jobs = jobs
	var b: Array = data.bounds
	_bounds = Rect2(b[0], b[1], b[2] - b[0], b[3] - b[1])
	for group in ["buildings", "parks"]:
		for shape in data.get(group, []):
			var ring := _outline(shape.get("outer"))
			if ring.is_empty():
				continue
			if group == "buildings":
				_blocks.append(ring)
			else:
				_parks.append(ring)
			for raw in shape.get("holes", []):
				var hole := _outline(raw)
				if not hole.is_empty():
					_yards.append(hole)
	var flag := NO_POINT
	for landmark in data.get("landmarks", []):
		if landmark.get("category") == "flagpole" and landmark.get("geometry") == "fitted":
			var p := _point(landmark.get("at"))
			if p.is_finite() and _jobs._zone_at(p) == PARK:
				flag = p
				break
	_places.append(_jobs.stops.get("b-block.arcade", NO_POINT))
	_places.append(_jobs.stops.get("central-park.path", NO_POINT))
	_places.append(_point(data.get("approaches", {}).get(GATE, {}).get("at")))
	_read_terrace(data)
	_middle = body.get_parent().get_node_or_null("MiddleCircleLoop") as MiddleCircle
	_mohan = body.get_parent().get_node_or_null("CharkhaOverlook/MohanSinghOverlook") as Mohan
	_places.append(flag)

	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(320.0, 240.0)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for child in [_paper, _pins]:
		child.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(child)
	_paper.clip_contents = true
	_paper.draw.connect(_draw_plan)
	_pins.draw.connect(_draw_pins)
	resized.connect(_layout)
	_hud = jobs.status_label
	if _hud != null:
		_hud.item_rect_changed.connect(_layout)
	get_window().focus_exited.connect(close_map)
	close_map()

func _read_terrace(data: Dictionary) -> void:
	var ext: Variant = data.get("walking_extension")
	_has_terrace = _jobs.zones.has(Handbill.AREA) or (ext is Dictionary and ext.get("id") == Handbill.AREA)
	if not _has_terrace:
		return
	# This is the mission validation read only. Never call prepare(), which
	# would register gameplay zones/stops, when merely opening the map.
	var mark := NO_POINT
	if Handbill._reviewed(_jobs, data, data.bounds):
		_notch = _outline(ext.outline)
		var candidate := _point(ext.stop.at)
		if not _notch.is_empty() and Geometry2D.is_point_in_polygon(candidate, _notch):
			mark = candidate
		else:
			_notch.clear()
	_places.append(mark)
	var nw := _bounds.position
	var ne := Vector2(_bounds.end.x, nw.y)
	_outline_game = PackedVector2Array([nw])
	if _walks and not _notch.is_empty() and _body.get_parent().has_node("CharkhaOverlook"):
		_spur = Overlook.Regal.outline(Overlook.outline())
		_outline_game.append_array(_spur)
	_outline_game.append(Vector2(nw.x, Handbill.CUT))
	_outline_game.append_array(_notch)
	_outline_game.append_array(PackedVector2Array([Vector2(ne.x, Handbill.CUT), ne, nw]))

func _terrace_access() -> String:
	if not _has_terrace:
		return ""
	if _notch.is_empty():
		return "Unavailable"
	if not _jobs.zones.has(Handbill.AREA):
		return "Free roam preview"
	return _access(Handbill.AREA, 3)

func open_map() -> void:
	show()
	set_process(true)
	_layout()
	_refresh(true)

func close_map() -> void:
	hide()
	set_process(false)

func _process(_delta: float) -> void:
	_refresh(false)

func _access(id: String, place: int) -> String:
	if not _places[place].is_finite() or not _jobs.zones.has(id):
		return "Unavailable"
	match _jobs.state.get("access", {}).get(id):
		"unlocked": return "Open"
		"locked": return "Locked"
	return "Unavailable"

func _refresh(force: bool) -> void:
	var park := _access(PARK, 1)
	var gate := _access(GATE, 2)
	var terrace := _terrace_access()
	if force or park != _park_state or gate != _gate_state or terrace != _terrace_state:
		_terrace_state = terrace
		_park_state = park
		_gate_state = gate
		_rows = [
			{"place": "B Block arcade", "status": "Open"},
			{"place": "Central Park", "status": park},
			{"place": "Gate 1 exterior", "status": gate},
		]
		if _has_terrace:
			_rows.append({"place": "Palika terrace", "status": terrace})
		if park == "Open" and _places[-1].is_finite():
			_rows.append({"place": "National flag", "status": "Central Park"})
		queue_redraw()
		_paper.queue_redraw()
		_pins.queue_redraw()
	var p := Vector2(_body.global_position.x, _body.global_position.z)
	var forward := -_body.global_basis.z
	var direction := Vector2(forward.x, forward.z).normalized()
	if force or p != _pos or direction != _heading:
		_pos = p
		_heading = direction
		_pins.queue_redraw()
	if _has_terrace:
		_refresh_handbill()

# A locked destination is not where you collect the handbill. Follow only
# the actual, available E action. Accepting it changes the target but leaves
# terrace access locked, so this cannot depend on the four access rows changing.
func _refresh_handbill() -> void:
	var at := NO_POINT
	var caption := ""
	var next: Variant = _jobs.state.get("next")
	if _terrace_state == "Locked" and _park_state == "Open" and _gate_state == "Open" \
			and _jobs.bridge_issue.is_empty() and next is Dictionary:
		var stop: Variant = next.get("stop")
		if stop == Handbill.PICKUP and _jobs.stops.get(stop) == Handbill.START:
			at = Handbill.START
			caption = "E · Take handbill" if _jobs._current_stop() == stop else "Handbill pickup"
		elif stop == Handbill.DROP and _jobs.stops.get(stop) == Handbill.END:
			at = Handbill.END
			caption = "E · Drop off handbill" if _jobs._current_stop() == stop else "Handbill drop-off"
	if _bill_at != at:
		_bill_at = at
		_pins.queue_redraw()
	if _bill_label != caption:
		_bill_label = caption
		queue_redraw()

func _layout() -> void:
	if not visible:
		return
	# Leave the actual wrapped job prompt intact. When the two views cannot
	# fit together, use an opaque sheet with its own attribution while held.
	var top := 180.0
	if is_instance_valid(_hud):
		top = maxf(top, _hud.get_rect().end.y + 10.0)
	var margin := 18.0 if size.x >= 560.0 else 8.0
	var full := size.y < 430.0 or size.y - top - margin < 228.0
	if full:
		margin = 0.0
	var w := size.x if full else minf(size.x - 2.0 * margin, 536.0)
	var h := size.y if full else minf(354.0 if _walks else 326.0, size.y - top - margin)
	_card = Rect2(size.x - margin - w, size.y - margin - h, w, h)
	_tight = w < 460.0 or h < (307.0 if _has_terrace else 286.0) + (28.0 if _walks else 0.0)
	var gap := 10.0 if _tight else 16.0
	var title := 34.0 if _tight else 44.0
	var foot := 26.0 if _tight else 33.0
	if _walks:
		title = 50.0 if _tight else 72.0
		foot = 23.0 if _tight else 33.0
	var area := Rect2(_card.position + Vector2(gap, title), Vector2(w - gap * 2.0, h - title - foot))
	var key_width := 132.0 if _tight else 190.0
	if _tight and _has_terrace:
		var width := get_theme_default_font().get_string_size("Free roam preview", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		key_width = maxf(key_width, ceilf(width) + 28.0)
	var edge := floorf(minf(area.size.y, area.size.x - key_width - gap))
	_paper.position = (area.position + Vector2(0.0, (area.size.y - edge) * 0.5)).round()
	_paper.size = Vector2.ONE * edge
	_pins.position = _paper.position
	_pins.size = _paper.size
	_key = Rect2(area.position + Vector2(edge + gap, 0.0), area.size - Vector2(edge + gap, 0.0))
	queue_redraw()
	_paper.queue_redraw()
	_pins.queue_redraw()

func _scale() -> float:
	# Keep the measured diagram centre and the player's whole arrow in
	# frame. The farthest west bend extends beyond the old square's pad.
	var side := maxf(_bounds.size.x, _bounds.size.y)
	if not _spur.is_empty():
		side = maxf(side, 2.0 * (_bounds.get_center().x - 23.0))
	if is_instance_valid(_mohan):
		side = maxf(side, 2.0 * (_bounds.get_center().x - Mohan.CAP.x + 2.0))
	return (_paper.size.x - 24.0) / side

func _project(p: Vector2) -> Vector2:
	return _paper.size * 0.5 + (p - _bounds.get_center()) * _scale()

func _draw_plan() -> void:
	var area := Rect2(Vector2.ZERO, _paper.size)
	_paper.draw_rect(area, GROUND)
	var scale := _scale()
	_paper.draw_set_transform(_project(Vector2.ZERO), 0.0, Vector2.ONE * scale)
	# Only the gate polygon in the mission host changes access, not other lawns.
	var park: PackedVector2Array = _jobs.zones.get(PARK, PackedVector2Array())
	for poly in _parks:
		var opened := _park_state == "Open" and poly == park
		_paper.draw_colored_polygon(poly, TREES if opened else Color("c5ccbe"))
	if not _notch.is_empty():
		var open := _terrace_state in ["Open", "Free roam preview"]
		_paper.draw_colored_polygon(_notch, TREES if open else Color("d6c4aa"))
	for poly in _blocks:
		_paper.draw_colored_polygon(poly, BLOCK)
	for poly in _yards:
		_paper.draw_colored_polygon(poly, GROUND)
	_paper.draw_set_transform(Vector2.ZERO)
	if _has_terrace:
		_draw_limits(area)
	if _walks:
		# A single stem and two separate arms. Draw below every live pin.
		_trace(Walks.COMMON, INK)
		_trace([Walks.COMMON[-1]] + Walks.EAST, EAST_INK)
		_trace([Walks.COMMON[-1]] + Walks.WEST, WEST_INK)
		if not _spur.is_empty():
			# Spur points to the player's stop, never to the fenced grounds.
			_trace(Overlook.PATH + Overlook.Regal.FULL, WEST_INK)
			_paper.draw_circle(_project(Overlook.Regal.LIC), 3.1, WEST_INK, true, -1.0, true)
			for stop: Vector2 in [Overlook.VIEW, Overlook.Regal.VISTA]:
				_paper.draw_circle(_project(stop), 3.9, PAPER)
				_paper.draw_circle(_project(stop), 2.7, WEST_INK, false, 1.6, true)
	if is_instance_valid(_middle):
		_trace(MiddleCircle.LINE, MIDDLE_INK)
		var view := _project(MiddleCircle.G_VIEW)
		_paper.draw_circle(view, 2.5, MIDDLE_INK, true, -1.0, true)
		var font := get_theme_default_font()
		_paper.draw_string(font, view + Vector2(6.0, 4.0), "G Block", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
	if is_instance_valid(_mohan):
		_trace(Mohan.LINE.slice(0, -1) + [Mohan.VIEW], MOHAN_INK)
		var point := _project(Mohan.VIEW)
		_paper.draw_circle(point, 3.1, MOHAN_INK, true, -1.0, true)
		var view_font := get_theme_default_font()
		_paper.draw_string(view_font, point + Vector2(6.0, -5.0), "Mohan Singh Place view",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, INK)
	_paper.draw_rect(area.grow(-0.5), Color("8d978d"), false, 1.0)

func _trace(points: Array, ink: Color) -> void:
	var line := PackedVector2Array()
	for p: Vector2 in points:
		line.append(_project(p))
	_paper.draw_polyline(line, PAPER, 3.7 if _tight else 5.3, true)
	_paper.draw_polyline(line, ink, 1.9 if _tight else 2.8, true)

func _draw_limits(area: Rect2) -> void:
	# Cover underlying lawns and buildings outside the actual game outline.
	# In particular, the two corners beside the southern notch are not land
	# that the player can reach. Use the notch, not the entire mapped lawn.
	var line := PackedVector2Array()
	for p in _outline_game:
		line.append(_project(p))
	var left := line[0].x
	var right := line[-2].x
	var top := line[0].y
	var seam := _project(Vector2(0, Handbill.CUT)).y
	_paper.draw_rect(Rect2(0, 0, area.end.x, top), OUTSIDE)
	_paper.draw_rect(Rect2(0, top, left, seam - top), OUTSIDE)
	_paper.draw_rect(Rect2(right, top, area.end.x - right, seam - top), OUTSIDE)
	var cap := PackedVector2Array([Vector2(0, seam)])
	for p in _notch:
		cap.append(_project(p))
	cap.append_array(PackedVector2Array([Vector2(area.end.x, seam), area.end, Vector2(0, area.end.y)]))
	_paper.draw_colored_polygon(cap, OUTSIDE)
	if not _spur.is_empty():
		var path := PackedVector2Array()
		for p in _spur:
			path.append(_project(p))
		_paper.draw_colored_polygon(path, GROUND)
	if is_instance_valid(_mohan):
		var branch := PackedVector2Array()
		for p in _mohan.outline:
			branch.append(_project(p))
		_paper.draw_colored_polygon(branch, GROUND)
	if is_instance_valid(_middle):
		var tile := PackedVector2Array()
		for p in _middle.outline:
			tile.append(_project(p))
		_paper.draw_colored_polygon(tile, GROUND)
		# The loop encloses a blocked road area. Draw the two rims and
		# the retained wall spans, never fill the loop's centre.
		for rim in _middle.sides:
			var local := PackedVector2Array()
			for p in rim:
				local.append(_project(p))
			_paper.draw_polyline(local, MUTED, 1.4, true)
		var cut := MiddleCircle.CUT
		for span: Vector2 in [Vector2(_bounds.position.y, _middle.north.x),
				Vector2(_middle.north.y, _middle.south.x),
				Vector2(_middle.south.y, _outline_game[1].y)]:
			_paper.draw_line(_project(Vector2(cut, span.x)), _project(Vector2(cut, span.y)), MUTED, 1.4, true)
		_paper.draw_polyline(line.slice(1), MUTED, 1.4, true)
	else:
		_paper.draw_polyline(line, MUTED, 1.4, true)
	if not _notch.is_empty() and _terrace_state in ["Locked", "Unavailable"]:
		_paper.draw_dashed_line(_project(_notch[0]), _project(_notch[-1]), VERMILION, 2.0, 4.0)

func _text(at: Vector2, value: String, px: int, color: Color, right := false) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline := (at - Vector2(width if right else 0.0, 0.0)).round()
	draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	_labels.append(Rect2(baseline - Vector2(0.0, font.get_ascent(px)), Vector2(width, font.get_height(px))))

func _badge(on: Control, point: Vector2, index: int, radius: float) -> void:
	var locked: bool = _rows[index].status in ["Locked", "Unavailable"]
	var ink := MUTED if locked else VERMILION
	on.draw_circle(point, radius + 1.5, PAPER, true, -1.0, true)
	on.draw_circle(point, radius, ink, true, -1.0, true)
	var px := 12 if _tight else 14
	var font := get_theme_default_font()
	var text := str(index + 1)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline := (point + Vector2(-0.5 * width, 0.5 * (font.get_ascent(px) - font.get_descent(px)))).round()
	on.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, PAPER)

func _arrow(on: Control, at: Vector2, heading: Vector2) -> void:
	var cross := heading.orthogonal()
	var tip := at + heading * 10.0
	var back := at - heading * 7.0
	var outline := PackedVector2Array([tip, back + cross * 6.5, at - heading * 3.5, back - cross * 6.5, tip])
	on.draw_polyline(outline, Color.WHITE, 3.0, true)
	outline.resize(4)
	on.draw_colored_polygon(outline, BLUE)

func _envelope(on: Control, centre: Vector2) -> void:
	var rect := Rect2(centre.round() - Vector2(8, 6), Vector2(16, 12))
	on.draw_rect(rect.grow(2), PAPER)
	on.draw_rect(rect, Color("ffcf62"))
	on.draw_rect(rect, INK, false, 1.5)
	var flap := PackedVector2Array([rect.position, rect.get_center() + Vector2.DOWN, rect.position + Vector2(16, 0)])
	on.draw_polyline(flap, INK, 1.5, true)

func _you_center() -> Vector2:
	if _has_terrace or _walks:
		return Vector2(_card.end.x - (107.0 if _tight else 132.0), _card.position.y + (18.0 if _tight else 25.0))
	return _key.position + Vector2(10.0, 10.0)

func _draw() -> void:
	_labels.clear()
	var x := _card.position.x + (10.0 if _tight else 16.0)
	var end := _card.end.x - (10.0 if _tight else 16.0)
	var y := _card.position.y
	draw_rect(_card.grow(2.0), Color(0.0, 0.0, 0.0, 0.32))
	draw_rect(_card, PAPER)
	draw_rect(Rect2(_card.position, Vector2(_card.size.x, 3.0)), VERMILION)
	var top := y + (24.0 if _tight else 31.0)
	if _bill_label.is_empty():
		_text(Vector2(x, top), "DILLI · GAME MAP" if _has_terrace else "CONNAUGHT PLACE", 16 if _tight else 20, INK)
	else:
		_envelope(self, Vector2(x + 9.0, top - 6.0))
		_text(Vector2(x + 25.0, top), _bill_label, 14 if _tight else 20, INK)
	_text(Vector2(end, top), "N", 14, INK, true)
	var north := Vector2(end - 23.0, top - 6.0)
	draw_line(north + Vector2.DOWN * 7.0, north + Vector2.UP * 5.0, INK, 2.0)
	draw_polyline(PackedVector2Array([north + Vector2(-4.0, -1.0), north + Vector2.UP * 6.0, north + Vector2(4.0, -1.0)]), INK, 2.0, true)
	var key_x := _key.position.x
	var dy := minf(52.0, (_key.size.y - 22.0) / float(_rows.size()))
	var row_y := _key.position.y + 13.0
	var you := Vector2(key_x + 26, row_y + 1)
	if _has_terrace or _walks:
		you = _you_center() + Vector2(15.0, 5.0)
		# Keep a full two lines per status. In the smallest layout only
		# the last landmark's redundant park subtitle is omitted.
		var spare := 18.0 if _short_flag() else 0.0
		dy = minf(52.0, (_key.size.y - spare) / (4.0 if _short_flag() else _rows.size()))
		row_y = _key.position.y + dy * 0.5
	else:
		row_y += 10.0 + dy * 0.5
	_text(you, "You", 13 if _tight else 15, BLUE)
	for i in _rows.size():
		var here := Vector2(key_x + 10.0, row_y)
		if _short_flag() and i == 4:
			here.y = _key.end.y - 9.0
			_badge(self, here, i, 8.0)
			_text(here + Vector2(16.0, 5.0), _rows[i].place, 13, INK)
			break
		_badge(self, here, i, 8.0 if _tight else 10.0)
		_text(here + Vector2(16.0, -3.0 if _tight else -4.0), _rows[i].place, 13 if _tight else 16, INK)
		_text(here + Vector2(16.0, 14.0 if _tight else 17.0), _rows[i].status, 12 if _tight else 14, MUTED)
		row_y += dy
	var bottom := _card.end.y - (8.0 if _tight else 11.0)
	_text(Vector2(x, bottom), "© OpenStreetMap contributors", 12 if _tight else 13, MUTED)
	_text(Vector2(end, bottom), "Release M", 12 if _tight else 13, INK, true)
	if _walks:
		_walk_key(x, end, y + (43.0 if _tight else 59.0))

func _walk_key(x: float, end: float, y: float) -> void:
	var px := 12 if _tight else 15
	var east := "D · E north" if _tight else "D Block · E north"
	var west := "F plaza via west"
	if not _spur.is_empty():
		west = "F · Charkha · Regal · LIC" if _tight else "F plaza · Charkha · Regal · LIC"
	var start := "B · Free" if _tight and not _spur.is_empty() else "Free from B"
	var chip := 12.0 if _tight else 19.0
	var font := get_theme_default_font()
	var widths := PackedFloat32Array()
	for text in [start, east, west]:
		widths.append(ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x))
	var gap := (end - x - widths[0] - widths[1] - widths[2] - 2.0 * (chip + 5.0)) * 0.5
	_text(Vector2(x, y), start, px, INK)
	x += widths[0] + gap
	for i in 2:
		var ink := EAST_INK if i == 0 else WEST_INK
		var left := Vector2(x, y - (4.0 if _tight else 5.0))
		draw_line(left, left + Vector2.RIGHT * chip, ink, 3.0, true)
		_text(Vector2(x + chip + 5.0, y), east if i == 0 else west, px, ink)
		x += widths[i+1] + chip + 5.0 + gap

func _short_flag() -> bool:
	return _tight and _rows.size() == 5 and _key.size.y < 190.0

func _draw_pins() -> void:
	_badges.clear()
	var player := _project(_pos)
	var radius := 8.0 if _tight else 10.0
	var safe := Rect2(Vector2.ZERO, _pins.size).grow(-radius - 2.0)
	_bill_badge = NO_POINT
	if _bill_at.is_finite():
		# The pickup is only a few pixels from the flag. Reserve the envelope
		# first and lead it back to the exact stop, clear of the player arrow.
		var at := _project(_bill_at)
		for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
			var seat := at + side * 23.0
			if safe.has_point(seat) and seat.distance_to(player) >= 22.99:
				_bill_badge = seat
				_pins.draw_line(at, seat, INK, 1.5, true)
				_pins.draw_circle(at, 2.3, INK, true, -1.0, true)
				_envelope(_pins, seat)
				break
	var angles := [-0.35, 0.65, 2.95, 0.15, 0.15]
	for i in _rows.size():
		var point := _places[i]
		if not point.is_finite() or not _bounds.has_point(point) or _rows[i].status == "Unavailable":
			_badges.append(NO_POINT)
			continue
		var target := _project(point)
		# Short leader stubs only. Keep each number clear of the live heading.
		var garden := _has_terrace and i == 3
		var badge := target
		# The flag may have both its first-ring choices and its source
		# covered on a 320 px map. Try the second ring before falling back.
		var by_letter := _bill_badge.is_finite() and i == 4
		var trials := 25 if garden or by_letter else 13
		for k in trials:
			# The terrace marker itself is the reviewed interior stop, never
			# the old steps or a guessed access point. Seat its number deeper
			# inside where possible; move the number if the player overlaps it.
			var test: Vector2
			if k == 0:
				if not garden:
					continue
				test = _project(Vector2(point.x, (Handbill.CUT + _bounds.end.y) * 0.5))
			else:
				var angle: float = -PI * 0.5 if garden else angles[i]
				var span := radius + (14.0 if k <= 12 else 24.0)
				test = target + Vector2.from_angle(angle + ((k - 1) % 12) * PI / 6.0) * span
				# If the arrow occupies this tiny notch, shift only the
				# annotation back over the main map, never into the mask.
				if garden and test.y > _project(_notch[0]).y - radius - 1.5:
					continue
			if not safe.has_point(test) or test.distance_to(player) < radius + 12.0:
				continue
			if _bill_badge.is_finite() and test.distance_to(_bill_badge) < radius + 13.0:
				continue
			var clear := true
			for other in _badges:
				if test.distance_to(other) < 2.0 * radius + 4.0:
					clear = false
			if clear:
				badge = test
				break
		_badges.append(badge)
		_pins.draw_line(target, badge, INK, 1.5, true)
		_pins.draw_circle(target, 2.3, INK, true, -1.0, true)
		_badge(_pins, badge, i, radius)
	if _walks:
		_walk_tags.clear()
		_block_tag("D", Walks.D, EAST_INK, player)
		_block_tag("E", Walks.EAST[-1], EAST_INK, player)
		_block_tag("F", Walks.WEST[-1], WEST_INK, player)
	_arrow(_pins, player, _heading)
	_arrow(_pins, _you_center() - _pins.position, _heading)

func _block_tag(letter: String, place: Vector2, ink: Color, player: Vector2) -> void:
	# The eastern margin holds letters, not extra destinations. A short
	# leader points back to the pavement; numbered pins and player win.
	var target := _project(place)
	var half := 7.0 if _tight else 9.0
	var frame := Rect2(Vector2.ZERO, _pins.size).grow(-half - 2.0)
	for offset: Vector2 in [Vector2(1, 0), Vector2(1.7, 0), Vector2(1, -1.7), Vector2(1, 1.7), Vector2(-1.7, 0)]:
		var at := (target + offset * (half + 6.0)).round()
		var mark := Rect2(at - Vector2.ONE * half, Vector2.ONE * 2.0 * half)
		if not frame.has_point(at) or mark.grow(13.0).has_point(player):
			continue
		if mark.grow(13.0).has_point(_bill_badge):
			continue
		var clear := true
		for other in _badges + _walk_tags:
			if mark.grow(half + 4.0).has_point(other):
				clear = false
				break
		if not clear:
			continue
		_walk_tags.append(at)
		_pins.draw_line(target, at, ink, 1.4, true)
		_pins.draw_circle(target, 2.4 if _tight else 3.2, ink, true, -1.0, true)
		_pins.draw_rect(mark.grow(1.0), PAPER)
		_pins.draw_rect(mark, ink)
		var font := get_theme_default_font()
		var px := 12 if _tight else 14
		var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var base := at + Vector2(-0.5 * width, 0.5 * (font.get_ascent(px) - font.get_descent(px)))
		_pins.draw_string(font, base.round(), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px, PAPER)
		break
