extends "res://tests/illustrative_walk.gd"
## Capture scripted camera positions without posing the pedestrian.
## Pass a fresh output directory as the first user argument and enable the preview.
var output: String

func _capture(label: String) -> void:
	var actor: Node3D = street.get_node("IllustrativeWalker")
	var old: Vector3 = actor.global_position
	for i in 4:
		await RenderingServer.frame_post_draw
	var p := actor.global_position
	var camera: Camera3D = street.camera
	var in_view := camera.is_position_in_frustum(p + Vector3.UP)
	_require(actor.visible and in_view and old.distance_to(p) > 0.10, "Actor outside frame or stationary")
	var shot := root.get_texture().get_image()
	_require(shot.save_png(output.path_join(label + ".png")) == OK, "Cannot save frame")
	print("DILLI_WALKER_FRAME ", label, " eye=", camera.global_position, " actor=", p, " moved=", old.distance_to(p), " status=", street.missions.status_label.text)

func _stand(at: Vector2, aim: Vector3) -> void:
	var body: CharacterBody3D = street.walker
	body.global_position = Vector3(at.x, 0.068, at.y)
	body.look_at(Vector3(aim.x, 0.068, aim.z), Vector3.UP)
	street.camera.rotation.x = atan2(aim.y - 1.65, at.distance_to(Vector2(aim.x, aim.z)))
	street.missions.present()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not _require(args.has("--illustrative-walker") and DirAccess.dir_exists_absolute(args[0]) and not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Provide output, flag and a fresh profile"):
		quit(1)
		return
	output = args[0]
	await _load_street()
	if failure != 0:
		quit(1)
		return
	await _capture("arrival")
	_stand(Vector2(253.9888, -309.0549), Vector3(252.1497, 0.93, -314.2202))
	await _capture("terrace")
	_stand(street.missions.stops["b-block.arcade"], Vector3(253.2, 1.2, -314.25))
	await _capture("offer")
	_require(street.missions.state.active == null and street.missions.walking.plan_count == 0, "Unexpected interaction")
	quit(failure)
