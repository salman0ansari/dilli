extends Node3D
## Optional mapped quests. The local Rust bridge owns transitions and saves;
## this host only binds mapped areas and checks the player's physical position.

const Handbill := preload("res://handbill.gd")
const Boundary := preload("res://mission_boundary.gd")
const WalkGuide := preload("res://walk_guide.gd")
const STORY_RADIUS := 2.35
const NO_ROUTE := "No clear route from here"
const APPROACH := "Move closer to the meeting point."
const STARTER := "b-block"
const PARK := "central-park"
const METRO := "rajiv-chowk"
const METRO_SIGN_SOURCE := "node/928610585"
const TERRACE := Handbill.AREA
const PROFILE := "user://dilli-progression-v1.txt"
const TITLES := {PARK: "Central Park", METRO: "Rajiv Chowk Gate 1 exterior", TERRACE: "Palika garden terrace"}
const PREREQUISITES := {PARK: "Noor’s lost sketchbook", METRO: "Prints for the park"}

var _handbill_profile := false
var walking := WalkGuide.new()
var _aligned := false
var zones: Dictionary = {}
var stops: Dictionary = {}
var availability := "starter"
var state: Dictionary = {}
var notice := ""
var bridge_issue := ""
var gate_notice := ""
var walker: CharacterBody3D
var status_label: Label
var marker: Label3D
var gate_beacon: Label3D
var metro_has_sign := false
var executable_path := ""

func attach(data: Dictionary, player: CharacterBody3D, hud: CanvasLayer) -> void:
	walker = player
	for entry in data.get("parks", []):
		if entry is Dictionary and entry.get("id") == "way/164675825":
			_store_zone(PARK, entry.get("outer"))
	var approaches: Variant = data.get("approaches")
	var metro_approach: Dictionary = {}
	if approaches is Dictionary and approaches.get(METRO) is Dictionary:
		metro_approach = approaches[METRO]
		_store_zone(METRO, metro_approach.get("outer"))
	var map_stops: Variant = data.get("anchors")
	if map_stops is Dictionary:
		for key in ["b-block.arcade", "b-block.west-walk", "central-park.path"]:
			var anchor: Variant = map_stops.get(key)
			var location := _point(anchor.get("at")) if anchor is Dictionary else Vector2(INF, INF)
			if location.is_finite():
				stops[key] = location
	# A geometry-only build still locks authored areas. It must not offer a
	# job whose hand-in, reward or starting point is absent.
	if zones.has(PARK) and stops.size() == 3 and _zone_at(stops["central-park.path"]) == PARK:
		availability = "park"
		var metro_hint := _point(metro_approach.get("at"))
		if metro_hint.is_finite() and _zone_at(metro_hint) == METRO:
			availability = "all"
			metro_has_sign = _has_metro_sign(data.get("fixtures"), metro_hint)
			gate_beacon = Label3D.new()
			gate_beacon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			gate_beacon.position = Vector3(metro_hint.x, 2.05, metro_hint.y)
			gate_beacon.pixel_size = 0.004
			gate_beacon.font_size = 38
			gate_beacon.outline_size = 9
			gate_beacon.modulate = Color(0.87, 0.93, 0.80)
			add_child(gate_beacon)
	if OS.get_cmdline_user_args().has("--palika-errand"):
		_handbill_profile = Handbill.prepare(self, data)
	if zones.is_empty():
		return
	var filename := "dilli-missions.exe" if OS.get_name() == "Windows" else "dilli-missions"
	executable_path = ProjectSettings.globalize_path("res://bin/" + filename)
	walking.attach(player.get_parent() as Node3D, data, zones)
	_make_labels(hud)
	var response := _read_status()
	if not response.is_empty():
		state = response
	present(false)

# Keep the legacy beacon for older exports. On the fitted exterior, the
# physical sign supplies the station name; only show a distant mission hint.
func _has_metro_sign(value: Variant, approach: Vector2) -> bool:
	if not value is Array:
		return false
	for fixture: Variant in value:
		if fixture is Dictionary and fixture.get("kind") == "wayfinding":
			if fixture.get("source_id") != METRO_SIGN_SOURCE:
				continue
			var at := _point(fixture.get("at"))
			if at.is_finite() and at.distance_to(approach) <= 20.0:
				return true
	return false


func _point(value: Variant) -> Vector2:
	if value is Array and value.size() == 2:
		if (value[0] is int or value[0] is float) and (value[1] is int or value[1] is float):
			var point := Vector2(value[0], value[1])
			if point.is_finite() and absf(point.x) < 10000.0 and absf(point.y) < 10000.0:
				return point
	return Vector2(INF, INF)

func _store_zone(id: String, raw: Variant) -> void:
	if raw is not Array or raw.size() < 3 or raw.size() > 1024:
		return
	var polygon := PackedVector2Array()
	for raw_point: Variant in raw:
		var point := _point(raw_point)
		if not point.is_finite():
			return
		polygon.append(point)
	zones[id] = polygon

func _zone_at(position: Vector2) -> String:
	for key: String in zones:
		if Boundary.contains(position, zones[key]):
			return key
	return STARTER

func _is_open(area: String) -> bool:
	return area == STARTER or state.get("access", {}).get(area, "disabled") == "unlocked"

func allow_walk(from: Vector3, to: Vector3) -> bool:
	var origin := Vector2(from.x, from.z)
	var destination := Vector2(to.x, to.z)
	# A small real step can still cross an edge. Relative world-coordinate
	# equality treats millimetres of movement at B Block as stationary.
	if origin == destination:
		gate_notice = ""
		return true
	for key: String in zones:
		if _is_open(key):
			continue
		if Boundary.blocks(origin, destination, zones[key]):
			if key == TERRACE:
				gate_notice = Handbill.restriction(state)
			else:
				gate_notice = "%s unlocks after %s." % [TITLES[key], PREREQUISITES[key]]
			return false
	gate_notice = ""
	return true

func _position() -> Vector2:
	return Vector2(walker.global_position.x, walker.global_position.z)

func _current_stop() -> String:
	var nearest := STORY_RADIUS
	var actual := ""
	for key: String in stops:
		var distance := _position().distance_to(stops[key])
		if distance <= nearest:
			nearest = distance
			actual = key
	return actual

func interact() -> void:
	if status_label == null:
		return
	var next: Variant = state.get("next")
	if next is not Dictionary:
		return
	var actual := _current_stop()
	if actual != next.get("stop"):
		notice = APPROACH
		present()
		return
	notice = ""
	var response := _call_bridge("act", [state.snapshot, next.command, actual])
	if response.is_empty():
		# Never guess whether another window or a stale action won. Only an
		# authoritative re-read can change active state or unlock access.
		var failure := bridge_issue
		response = _read_status()
		if not response.is_empty():
			state = response
		bridge_issue = failure
	else:
		state = response
		var unlocked: Variant = state.get("unlocked")
		if unlocked is String and TITLES.has(unlocked):
			notice = "%s unlocked. Come back anytime." % TITLES[unlocked]
	present()

func _read_status() -> Dictionary:
	var value := _call_bridge("status")
	if value.is_empty() and _handbill_profile:
		# An older helper may only understand the original jobs. Retry a
		# read, never an action. Without preview access the seam stays shut.
		_handbill_profile = false
		return _call_bridge("status")
	return value

func _call_bridge(mode: String, tail: Array = []) -> Dictionary:
	if not FileAccess.file_exists(executable_path):
		bridge_issue = "Mission helper is not installed. B Block is still open."
		return {}
	var content := "all+palika" if _handbill_profile else availability
	var args := PackedStringArray([mode, ProjectSettings.globalize_path(PROFILE), content])
	for parameter: Variant in tail:
		args.append(str(parameter))
	var output: Array = []
	var result := OS.execute(executable_path, args, output)
	var value: Variant = JSON.parse_string(str(output[0])) if not output.is_empty() else null
	if result != 0 or value is not Dictionary or value.get("version") != 1:
		bridge_issue = "Mission progress could not be loaded or saved."
		return {}
	var access: Variant = value.get("access")
	if value.get("snapshot") is not String or access is not Dictionary:
		bridge_issue = "Mission progress returned an invalid response."
		return {}
	var keys := [STARTER, PARK, METRO]
	if _handbill_profile:
		keys.append(TERRACE)
	for key in keys:
		if access.get(key) not in ["disabled", "locked", "unlocked"]:
			bridge_issue = "Mission progress returned an invalid response."
			return {}
	bridge_issue = ""
	return value

func _make_labels(hud: CanvasLayer) -> void:
	status_label = Label.new()
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label.add_theme_font_size_override("font_size", 17)
	status_label.add_theme_color_override("font_color", Color(0.98, 0.97, 0.94))
	status_label.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.03, 0.95))
	status_label.add_theme_constant_override("shadow_offset_x", 1)
	status_label.add_theme_constant_override("shadow_offset_y", 2)
	hud.add_child(status_label)
	status_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	status_label.offset_left = 14.0
	status_label.offset_right = -14.0
	var title := hud.get_node_or_null("PlaceCaption") as Label
	if title != null:
		title.resized.connect(_layout_hud.bind(title))
	_layout_hud(title)
	marker = Label3D.new()
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.pixel_size = 0.005
	marker.font_size = 34
	marker.outline_size = 8
	marker.modulate = Color(0.96, 0.88, 0.66)
	marker.visible = false
	add_child(marker)

func _layout_hud(title: Label) -> void:
	var top := 43.0
	if title != null:
		top = maxf(top, title.position.y + title.size.y + 6.0)
	status_label.offset_top = top
	status_label.offset_bottom = top

func _exit_tree() -> void:
	walking.shutdown()

func _turn_toward(offset: Vector2) -> String:
	var forward := Vector2(-walker.global_basis.z.x, -walker.global_basis.z.z)
	var angle := rad_to_deg(forward.angle_to(offset))
	var magnitude := absf(angle)
	# A close turn allows a wider angle. Once aligned let the player walk
	# without flickering between a turn cue and "Straight ahead".
	var remaining := maxf(offset.length(), 0.1)
	var acquire := clampf(rad_to_deg(atan(0.12 / remaining)), 2.0, 5.0)
	var release := clampf(rad_to_deg(atan(0.40 / remaining)), 4.0, 14.0)
	_aligned = magnitude < (release if _aligned else acquire)
	if _aligned:
		return "Straight ahead"
	if magnitude > 150.0:
		return "Turn around"
	var side := "right" if angle > 0.0 else "left"
	return ("Bear " if magnitude < 55.0 else "Turn ") + side

func present(allow_guidance: bool = true) -> void:
	if status_label == null:
		return
	var next: Variant = state.get("next")
	var lines := PackedStringArray()
	if gate_notice != "":
		lines.append(gate_notice)
	marker.visible = false
	if gate_beacon != null:
		var metro_at := Vector2(gate_beacon.position.x, gate_beacon.position.z)
		var metro_distance := _position().distance_to(metro_at)
		var open := _is_open(METRO)
		if metro_has_sign:
			gate_beacon.visible = metro_distance > 8.0 and metro_distance <= 45.0
			gate_beacon.text = "GATE 1 · EXTERIOR" if open else "GATE 1 · MISSION LOCKED"
			if metro_distance <= 8.0 and gate_notice.is_empty():
				lines.append("Rajiv Chowk Gate 1 exterior · Open" if open else "Rajiv Chowk Gate 1 exterior · Mission locked")
		else:
			gate_beacon.visible = metro_distance <= 45.0
			gate_beacon.text = "राजीव चौक / RAJIV CHOWK\nGATE 1 · EXTERIOR" if open else "राजीव चौक / RAJIV CHOWK\nGATE 1 · LOCKED"
	if bridge_issue != "":
		lines.append(bridge_issue)
	elif next is Dictionary and stops.has(next.get("stop")):
		var actual: Vector2 = stops[next.stop]
		var offset := actual - _position()
		var distance := offset.length()
		marker.position = Vector3(actual.x, 2.25, actual.y)
		marker.text = "E · TALK" if distance <= STORY_RADIUS else "◆"
		if not _is_open(_zone_at(actual)):
			# An unavailable stop never earns a marker, even at talk range.
			if state.get("active") is String:
				lines.append(NO_ROUTE)
		elif distance <= STORY_RADIUS:
			if notice == APPROACH:
				notice = ""
			lines.append("E · " + str(next.prompt))
			# No person to talk to here. A second, near-camera world label
			# can cover the actual E prompt; keep the HUD only at these stops.
			marker.visible = next.stop not in [Handbill.PICKUP, Handbill.DROP]
		elif state.get("active") is String and allow_guidance:
			lines.append(str(next.prompt))
			var hint := walking.hint(_position(), actual, _is_open(PARK), _is_open(METRO), _is_open(TERRACE))
			if not hint.is_empty():
				var leg: Vector2 = hint.at - _position()
				var distance_hint := "%s · %d m" % [_turn_toward(leg), ceili(leg.length())]
				if not hint.direct:
					distance_hint += "  /  %d m to go" % ceili(hint.metres)
				lines.append(distance_hint)
				marker.visible = hint.direct and distance <= 24.0
			elif not walking.pending():
				lines.append(NO_ROUTE)
		elif state.get("active") is String:
			lines.append(str(next.prompt))
		elif next.stop == Handbill.PICKUP:
			if distance < 14.0 or _current_stop() == "b-block.arcade":
				lines.append("Optional · The garden handbill · Central Park south path")
		elif distance < 14.0:
			lines.append("Optional · %s · B Block arcade" % next.mission)
	else:
		marker.visible = false
	if notice != "":
		lines.append(notice)
	status_label.text = "\n".join(lines)
