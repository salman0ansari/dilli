extends Node3D
## Optional, purely visual walk on one fixed, clearance-tested terrace loop.
## Never attaches to the player, physics, navigation, input, jobs or saves.
const ASSET := "res://assets/generated/terrace-walker.glb"
const BYTES := 4390176
const SHA := "894a8ad831f51d4a13090c573c34d541758b49c21abee2b6b68ca51f57422a78"
const TRACK := "res://terrace.json"
const TRACK_SHA := "a6da40b26aae107a90ab33c8bec607370b2b0cf0e8fc30ca00e5ae5227362e13"
const MAP_SHA := "1b5384f0093fa62383558e79392d14946d119019e48ee2e1cb79a48d5a3eb9ef"
const MESH_SHA := "e521d317cdde8deb4e87b68711172bc93e4009e9f6bf5f465a1e41afccdcd45d"
const PERIOD := 1.08
const STRIDE := 1.28

var _rail := PackedVector2Array()
var _marks := PackedFloat64Array([0.0])
var _feet_y := 0.0
var _metres := 0.0
var _seconds := 0.0
var _motion: AnimationPlayer
var _model: MeshInstance3D

func _skip(reason: String) -> bool:
	print("Dilli: optional pedestrian skipped (", reason, ").")
	return false

func prepare() -> bool:
	# Reject changed bytes before parsing. Only the reviewed self-contained GLB
	# is supported, not arbitrary local files, URLs or external glTF resources.
	var file := FileAccess.open(ASSET, FileAccess.READ)
	if file == null:
		return _skip("local asset missing")
	if file.get_length() != BYTES:
		return _skip("different local asset")
	var bytes := file.get_buffer(BYTES)
	file.close()
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	if hash.finish().hex_encode() != SHA:
		return _skip("different local asset")
	if FileAccess.get_sha256(TRACK) != TRACK_SHA \
			or FileAccess.get_sha256("res://assets/connaught-place.json") != MAP_SHA \
			or FileAccess.get_sha256("res://assets/connaught-place.glb") != MESH_SHA:
		return _skip("unverified terrace layout")

	var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRACK))
	_feet_y = route.visual_feet_y_m
	for pair in route.loops[0].xz:
		_rail.append(Vector2(pair[0], pair[1]))
	for i in _rail.size():
		_marks.append(_marks[-1] + _rail[i].distance_to(_rail[(i + 1) % _rail.size()]))
	_metres = _marks[296]

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, "", state) != OK:
		return _skip("model unavailable")
	var visual := doc.generate_scene(state, 60, false, false) as Node3D
	if visual == null:
		return _skip("model unavailable")
	name = "IllustrativeWalker"
	add_child(visual)
	var players := visual.find_children("*", "AnimationPlayer", true, false)
	var models := visual.find_children("*", "MeshInstance3D", true, false)
	var rigs := visual.find_children("*", "Skeleton3D", true, false)
	if players.size() != 1 or models.size() != 1 or rigs.size() != 1 \
			or rigs[0].get_bone_count() != 53 or not visual.find_children("*", "CollisionObject3D", true, false).is_empty():
		return _skip("unsupported model")
	_model = models[0]
	_motion = players[0]
	if not _motion.has_animation("Walk") or absf(_motion.get_animation("Walk").length - PERIOD) > 0.001:
		return _skip("unsupported animation")
	_motion.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return true

func _ready() -> void:
	_motion.play("Walk")
	_motion.advance(0.0)
	_place()
	print("DILLI_ILLUSTRATIVE_WALKER terrace")

func _sample(metres: float) -> Vector2:
	var d := fposmod(metres, _marks[-1])
	var i := clampi(_marks.bsearch(d, false) - 1, 0, _rail.size() - 1)
	var f := inverse_lerp(_marks[i], _marks[i + 1], d)
	return _rail[i].lerp(_rail[(i + 1) % _rail.size()], f)

func _process(delta: float) -> void:
	if delta <= 0.0 or not is_finite(delta):
		return
	# The closed course is not an integral number of strides. Keep separate
	# phases so neither the body nor the feet pop when the track wraps.
	_metres = fposmod(_metres + delta * STRIDE / PERIOD, _marks[-1])
	_seconds = fposmod(_seconds + delta, PERIOD)
	_place()

func _place() -> void:
	var p := _sample(_metres)
	position = Vector3(p.x, _feet_y, p.y)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		# A player can pass straight through. Fade first to avoid a camera
		# inside the mesh, and avoid evaluating skinning at long distances.
		var eye := camera.global_position
		var distance := p.distance_to(Vector2(eye.x, eye.z))
		visible = distance > 0.7 and distance < 60.0
		if not visible:
			return
		_model.transparency = maxf(1.0 - smoothstep(0.7, 1.4, distance), smoothstep(50.0, 60.0, distance))
	var h := _sample(_metres + 0.18) - _sample(_metres - 0.18)
	rotation.y = atan2(h.x, h.y)
	_motion.seek(_seconds, true)
