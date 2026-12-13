extends "res://tests/mission_route.gd"
## Native mixer regression. Headless simulations intentionally skip play().
const PROFILE := "user://dilli-progression-v1.txt"


func _empty() -> bool:
	return not FileAccess.file_exists(PROFILE) and not FileAccess.file_exists(PROFILE + ".palika-v1")


func _run() -> void:
	var mode := OS.get_environment("DILLI_TEST_CLOSE")
	if not _require(mode in ["escape", "window"] and DisplayServer.get_name() != "headless" and _empty(),
			"Use a fresh native profile and DILLI_TEST_CLOSE=escape or window"):
		quit(1)
		return
	await _load_street()
	var audio: AudioStreamPlayer = street.footsteps
	if not _require(audio != null, "Prepare the mapped walk and launch with -- --footsteps"):
		quit(1)
		return
	root.focus_entered.emit()
	for i in 14:
		audio.travel(Vector3.RIGHT * 0.06, true, 1.0 / 60.0)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	street.captured = true
	street._unhandled_input(escape)
	if not _require(not street.captured and audio.playing, "First Esc must only release the mouse"):
		quit(1)
		return

	# Request shutdown in the same frame that queued a real mixer playback.
	if mode == "escape":
		street._unhandled_input(escape)
	else:
		root.close_requested.emit()
	for i in 14:
		audio.travel(Vector3.RIGHT * 0.06, true, 1.0 / 60.0)
	_require(not audio.playing and audio.stream == null and audio._steps == 1, "Step restarted during shutdown")
	_require(_empty(), "Quitting wrote a save")
	if failure != 0:
		quit(1)
		return
	print("DILLI_FOOTSTEP_CLOSE_OK ", mode)
	# The application must actually exit; also check its shutdown log for leaks.
	await create_timer(1.0).timeout
	push_error("The close request was swallowed")
	quit(1)
