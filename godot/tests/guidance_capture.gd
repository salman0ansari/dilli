extends "res://tests/mission_route.gd"
## Native proof of one real acceptance. Pass an empty output directory
## after -- and use a temporary profile; no quest state is injected.
var output: String

func _frame(tag: String) -> void:
	street.missions.present()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_require(image.save_png(output.path_join(tag + ".png")) == OK, "Could not save HUD capture")
	print("GUIDANCE_FRAME ", tag, " ", _position(), " ", street.missions.status_label.text)

func _face(offset: Vector2) -> void:
	var actor: CharacterBody3D = street.walker
	actor.look_at(actor.global_position + Vector3(offset.x, 0.0, offset.y), Vector3.UP)
	street.camera.rotation.x = 0.03

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not DirAccess.dir_exists_absolute(args[0]) or FileAccess.file_exists("user://dilli-progression-v1.txt"):
		push_error("Use a disposable profile and specify a new output directory")
		quit(1)
		return
	output = args[0]
	routes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	await _load_street()
	if not _require(street.missions != null and street.missions.availability == "all", "Missing mapped game"):
		quit(1)
		return
	await _frame("free")
	if not await _follow(routes.arrival):
		quit(1)
		return
	_face(Vector2(-1, 0.18))
	await _frame("offer")
	_interact()
	var guide = street.missions.walking
	var deadline := Time.get_ticks_msec() + 15000
	while guide.pending() and Time.get_ticks_msec() < deadline:
		await process_frame
		street.missions.present()
	if not _require(street.missions.state.get("active") is String and not guide.pending(), "No mission guidance"):
		quit(1)
		return
	await _frame("accepted")
	if not await _follow([[278.3, -318.75]]):
		quit(1)
		return
	_face(Vector2(-1, 0.62))
	await _frame("detour")
	quit(failure)
