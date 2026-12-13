extends "res://tests/d_block.gd"
## A real out-and-back walk. Optional matched player-eye captures use the
## same targets, inputs and 60 Hz simulation with and without the GLB.
var pedestrian: Node3D
var previous := Vector3.ZERO
var was_visible := false
var handovers := 0
var last_route: RefCounted

func _process(_delta: float) -> bool:
	if is_instance_valid(pedestrian):
		if last_route and pedestrian.active != last_route:
			handovers += 1
			_require(not was_visible and not pedestrian.visible, "Visible handover")
		if was_visible and pedestrian.visible:
			_require(previous.distance_to(pedestrian.position) < 0.05, "Discontinuous motion")
		was_visible = pedestrian.visible
		previous = pedestrian.position
		last_route = pedestrian.active
	return false

func _view(label: String, target: Vector2) -> void:
	await super._face(label, target, -0.64)
	if pedestrian:
		var on_b: bool = pedestrian.active == pedestrian.terrace
		var p := pedestrian.global_position
		print("LIFE_EYE ", label, " viewer=", street.camera.global_position, " walk=", p)
		_require(pedestrian.visible and on_b == (label == "b-block"), "Missing local walk")
		_require(street.camera.is_position_in_frustum(p + Vector3.UP), "Walk outside view")

func _face(label: String, _target: Vector2, _rise := 0.0) -> void:
	if label == "return":
		await _view("d-block", Vector2(418.0, -254.6))

func _visit() -> bool:
	pedestrian = street.get_node_or_null("IllustrativeWalker")
	var enabled := OS.get_cmdline_user_args().has("--illustrative-walker")
	if not _require(enabled == (pedestrian != null), "Wrong pedestrian state"): return false
	var start := _position()
	if not await _walk([[255.6, -310.35]]): return false
	await _view("b-block", Vector2(255.65, -315.2))
	if not await _walk([[start.x, start.y]]): return false
	if not await super._visit(): return false
	_require(handovers >= 2 if enabled else handovers == 0, "Missing offscreen transition")
	print("LIFE_WALK_OK enabled=", enabled, " offscreen_changes=", handovers)
	return failure == 0
