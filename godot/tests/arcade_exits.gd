extends "res://tests/mission_route.gd"
## Requires a full ring or terrace export and a new, disposable profile. Walk the
## two exits in both directions without a quest, route planner or teleports.
const Exits := preload("res://arcade_exits.gd")
const A := Vector2(120.980, -172.835)
const B := Vector2(266.024, -320.965)
# The first pair is the bay opening, the last a recorded crossing point.
const A_TURN := [[122.545, -172.773], [168.30, -170.95]]
const B_TURN := [[266.041, -319.404], [266.51, -277.75]]
# Curve around the fitted bollards in both directions; a straight diagonal
# brushes the post near (144.43, -216.89) on the return walk at 60 Hz.
const A_LINK := [
	[178.0, -271.5], [169.0, -260.0], [150.0, -228.0], [146.0, -222.6], [142.9, -216.9],
	[140.2, -208.6], [140.6, -204.0], [139.5, -185.5], [139.2, -173.5], [127.8, -172.563], A_TURN[0]
]

func _check(block: String, center: Vector2, turn: Array) -> void:
	var sign := street.get_node_or_null("ArcadeExit" + block) as MeshInstance3D
	if not _require(sign != null, "Missing " + block + " sign"):
		return
	_require(sign.find_children("*", "CollisionObject3D", true, false).is_empty(), "Added a body")
	var p := Vector2(sign.position.x, sign.position.z)
	var arrow := Vector2(sign.basis.x.x, sign.basis.x.z)
	_require(center.distance_to(p) < 0.01, "Moved off the fitted soffit")
	for pair in turn:
		_require(arrow.dot(p.direction_to(_at(pair))) > 0.9999, "Arrow missed opening or crossing")
	var box := sign.get_aabb()
	_require(sign.position.y + box.position.y > 2.85, "Unsafe overhead clearance")
	_require(sign.position.y + box.end.y > 4.42, "Bracket below soffit")
	var sides := {}
	for text: Label3D in sign.get_children():
		var face := sign.basis.x.dot(text.global_basis.x)
		var direction := sign.basis.z.dot(text.global_basis.z)
		_require(absf(face) > 0.999 and signf(face) == signf(text.position.z), "Mirrored lettering")
		_require(direction * face > 0.999 and not text.double_sided and not text.no_depth_test, "Wrong face")
		_require(text.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "Floating text")
		sides[[signf(face), text.text]] = true
	for side in [1.0, -1.0]:
		_require(sides.has([side, block + " BLOCK"]) and sides.has([side, "Inner Circle"]), "Incomplete face")

func _check_binding() -> void:
	var data: Dictionary = street.mapped_data
	for site: Dictionary in Exits.EXITS:
		_require(not Exits._fits({}, site), "A material test cannot have street signs")
		_require(Exits._fits(data, site), "Valid columns and crossing rejected")
		var wrong := site.duplicate(true)
		wrong.posts[1] += Vector2(0.4, 0.0)
		_require(not Exits._fits(data, wrong), "No matching pair of columns")
		wrong = site.duplicate(true)
		wrong.at += Vector2(0.0, 0.6)
		_require(not Exits._fits(data, wrong), "Accepted stale crossing location")
		wrong = site.duplicate(true)
		wrong.crossing = "way/1234918810"
		_require(not Exits._fits(data, wrong), "Accepted another crossing")

func _walk(points: Array) -> bool:
	if await _follow(points):
		return true
	quit(1)
	return false

# Optional native proof, using only the normal eye and reached walking poses.
func _face(label: String, target: Vector2, rise := 0.0) -> void:
	var walker: CharacterBody3D = street.walker
	walker.look_at(Vector3(target.x, walker.global_position.y, target.y), Vector3.UP)
	street.pitch = atan2(rise, _position().distance_to(target))
	street.camera.rotation.x = street.pitch
	street.missions.present()
	var out := OS.get_environment("DILLI_SIGNS_OUTPUT")
	if out.is_empty() or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	for i in 2:
		RenderingServer.force_draw(false)
	var shot := root.get_texture().get_image()
	var path := out.path_join(label + ".webp")
	_require(not FileAccess.file_exists(path) and shot.save_webp(path, true, 0.88) == OK, "Use an empty output directory")
	print("ARCADE_EXIT_FRAME ", label, " eye=", street.camera.global_position, " pitch=", street.pitch)

func _run() -> void:
	if not _require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Use a disposable profile"):
		quit(1)
		return
	routes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/connaught-route.json"))
	await _load_street()
	if not _require(street.missions != null and street.missions.availability == "all", "Prepare full ring"):
		quit(1)
		return
	_check("A", A, A_TURN)
	_check("B", B, B_TURN)
	_check_binding()
	if failure != 0:
		quit(1)
		return
	var before: Dictionary = street.missions.state.duplicate(true)
	if not await _walk([B_TURN[0], [B.x, B.y], [271.25, -321.70]]): return
	await _face("b-east", B)
	if not await _walk([[269.95, -321.52]]): return
	await _face("b-near", B, 0.96)
	if not await _walk([[B.x, B.y]]): return
	await _face("b-turn", _at(B_TURN[-1]))
	if not await _walk(B_TURN + _reverse(B_TURN) + [[B.x, B.y], [260.9, -320.10]]): return
	await _face("b-west", B)
	if not await _walk([[B.x, B.y], B_TURN[0]]): return
	if not await _walk(routes.west + A_LINK + [[A.x, A.y], [121.4, -176.5]]): return
	await _face("a-north", A)
	if not await _walk([[A.x, A.y]]): return
	await _face("a-turn", _at(A_TURN[-1]))
	if not await _walk(A_TURN + _reverse(A_TURN) + [[A.x, A.y], [120.5, -167.6]]): return
	await _face("a-south", A)
	if not await _walk([[A.x, A.y], A_TURN[0]]): return
	if not await _walk(_reverse(A_LINK) + _reverse(routes.west) + _reverse(routes.arrival)): return
	_require(before == street.missions.state, "Wayfinding changed progress")
	_require(street.missions.walking.build_count == 0, "Free-roam planner activated")
	_require(not FileAccess.file_exists("user://dilli-progression-v1.txt"), "Unexpected save")
	if failure == 0:
		print("DILLI_TEST_ARCADE_EXITS_OK")
	quit(failure)
