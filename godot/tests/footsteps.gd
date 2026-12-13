extends "res://tests/mission_route.gd"
## Run once without user arguments and once with -- --footsteps.
const PROFILE := "user://dilli-progression-v1.txt"


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame
		street._physics_process(1.0 / Engine.physics_ticks_per_second)


func _clips(player: AudioStreamPlayer) -> void:
	var seen := {}
	for i in player._clips.size():
		var clip: AudioStreamWAV = player._clips[i]
		var bytes := clip.data
		_require(clip.get_length() < 0.22 and not clip.stereo, "Unexpected clip format")
		_require(bytes == player._synthesize(i).data, "Nondeterministic foley")
		_require(bytes.decode_s16(0) == 0 and bytes.decode_s16(bytes.size() - 2) == 0, "Abrupt clip edge")
		var peak := 0
		for j in range(0, bytes.size(), 2):
			peak = maxi(peak, absi(bytes.decode_s16(j)))
		_require(peak > 1000 and peak < 31000, "Empty or clipped impact")
		seen[hash(bytes)] = true
	_require(seen.size() == 4, "Missing variant")


func _cadence(player: AudioStreamPlayer, speed: float, hz: int) -> int:
	player.travel(Vector3.ZERO, true, 1.0 / hz)
	var before: int = player._steps
	for i in 10 * hz:
		player._advance(speed / hz, speed > 4.5)
	return player._steps - before


func _run() -> void:
	if not _require(not FileAccess.file_exists(PROFILE), "Use an empty disposable profile"):
		quit(1)
		return
	await _load_street()
	if not _require(street.missions != null and not street.missions.state.is_empty(), "Prepare the mapped game and helper"):
		quit(1)
		return
	if not OS.get_cmdline_user_args().has("--footsteps"):
		_require(street.footsteps == null, "Unexpected audio in the default game")
		if failure == 0:
			print("DILLI_FOOTSTEPS_OFF_OK")
		quit(failure)
		return
	var player: AudioStreamPlayer = street.footsteps
	if not _require(player != null, "Missing opt-in player"):
		quit(1)
		return
	_clips(player)
	await _ticks(30)
	_key(KEY_LEFT, true)
	await _ticks(30)
	_key(KEY_LEFT, false)
	_require(player._steps == 0, "Spawn or turning made a sound")

	# Walk straight into a temporary wall, then push against it without sliding.
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.0, 0.2)
	collider.shape = box
	wall.add_child(collider)
	wall.position = street.walker.global_position + Vector3(0, 1, -0.75)
	street.add_child(wall)
	street.walker.rotation.y = 0.0
	_key(KEY_W, true)
	await _ticks(60)
	_key(KEY_W, false)
	_require(street.walker.is_on_wall() and player._steps == 0, "Blocked movement made steps")
	_key(KEY_S, true)
	for i in 60:
		await _ticks(1)
		if player._steps >= 2:
			break
	_key(KEY_S, false)
	_require(player._steps == 2 and player.stream != null, "Expected two walking steps")
	var quiet := player.volume_db
	root.focus_exited.emit()
	_require(not player.playing and player.stream == null, "Focus loss kept a sound alive")
	for i in 60:
		player.travel(Vector3.LEFT * 0.06, true, 1.0 / 60)
	root.focus_entered.emit()
	for i in 60:
		player.travel(Vector3.UP, true, 1.0 / 60)
		player.travel(Vector3.RIGHT * 0.06, false, 1.0 / 60)
		player.travel(Vector3.RIGHT * 5.0, true, 1.0 / 60)
	_require(player._steps == 2, "Unfocused, airborne or discontinuous motion made steps")
	for hz: int in [30, 60, 120]:
		_require(_cadence(player, 3.6, hz) == 23, "Walking cadence drift")
		_require(_cadence(player, 5.8, hz) == 33, "Running cadence drift")
	player.travel(Vector3.ZERO, true, 1.0 / 60)
	for i in 10:
		player.travel(Vector3.RIGHT * 5.8 / 60, true, 1.0 / 60)
	_require(player.stream != null and player.volume_db > quiet and player.volume_db < 0.0, "Expected a stronger run")
	paused = true
	var prior: int = player._steps
	for i in 60:
		player.travel(Vector3.RIGHT * 0.06, true, 1.0 / 60)
	_require(not player.playing and player.stream == null and player._steps == prior, "Pause left audible movement")
	paused = false
	_require(not player.playing and not FileAccess.file_exists(PROFILE), "Resume replayed audio or wrote a save")
	street.queue_free()
	await process_frame
	await process_frame
	if failure == 0:
		print("DILLI_FOOTSTEPS_OK")
	quit(failure)
