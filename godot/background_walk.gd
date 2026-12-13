extends Node3D
## Optional, purely visual walk on two separate, clearance-tested arcades.
## Never attaches to the player, physics, navigation, input, jobs or saves.
const ASSET := "res://assets/generated/terrace-walker.glb"
const BYTES := 4390176
const SHA := "894a8ad831f51d4a13090c573c34d541758b49c21abee2b6b68ca51f57422a78"
const TRACK := "res://terrace.json"
const TRACK_SHA := "e5c26f6b8671c245a5b6783c6250dd58a2294354f0de9615dc105077ac12c30f"
# Exact paired exports: standard ring and ring with the Palika extension.
# Do not independently allow-list maps and meshes; a mixed pair is untested.
const LAYOUTS := {
	"1b5384f0093fa62383558e79392d14946d119019e48ee2e1cb79a48d5a3eb9ef": "e521d317cdde8deb4e87b68711172bc93e4009e9f6bf5f465a1e41afccdcd45d",
	"222ed2a2231fb2e33343313f55d2d602a4051afd2891eb04f30345db665e3fc1": "83a8275d95570e85f557639bd733374574160957222b0f707f813cbe1e211582"
}
const PERIOD := 1.08
const STRIDE := 1.28

# Both routes advance even when neither is visible. Repeatable starting
# offsets and different paces, with no access to the game's random stream.
class Circuit:
	var rail := PackedVector2Array()
	var marks := PackedFloat64Array([0.0])
	var metres := 0.0
	var seconds := 0.0
	var pace: float

	func _init(points: Array, start: int, speed: float) -> void:
		for pair in points:
			rail.append(Vector2(pair[0], pair[1]))
		for i in rail.size():
			marks.append(marks[-1] + rail[i].distance_to(rail[(i + 1) % rail.size()]))
		metres = marks[start]
		pace = speed

	func advance(delta: float) -> void:
		# Neither distance is an integral number of strides. Keep the
		# gait phase continuous across the closing segment.
		metres = fposmod(metres + pace * delta * STRIDE / PERIOD, marks[-1])
		seconds = fposmod(seconds + pace * delta, PERIOD)

	func sample(offset := 0.0) -> Vector2:
		var d := fposmod(metres + offset, marks[-1])
		var i := clampi(marks.bsearch(d, false) - 1, 0, rail.size() - 1)
		var f := inverse_lerp(marks[i], marks[i + 1], d)
		return rail[i].lerp(rail[(i + 1) % rail.size()], f)

var terrace: Circuit
var promenade: Circuit
var active: Circuit
var _feet_y := 0.0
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
	var terrain := FileAccess.get_sha256("res://assets/connaught-place.json")
	var track := FileAccess.open(TRACK, FileAccess.READ)
	if track == null or track.get_length() != 18065:
		return _skip("unverified terrace layout")
	var course := track.get_buffer(track.get_length())
	track.close()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(course)
	if hash.finish().hex_encode() != TRACK_SHA or not LAYOUTS.has(terrain) \
			or FileAccess.get_sha256("res://assets/connaught-place.glb") != LAYOUTS[terrain]:
		return _skip("unverified terrace layout")
	var route: Dictionary = JSON.parse_string(course.get_string_from_utf8())
	_feet_y = route.visual_feet_y_m
	terrace = Circuit.new(route.loops[0].xz, 296, 1.0)
	promenade = Circuit.new(route.loops[1].xz, 277, 0.94)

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

func _process(delta: float) -> void:
	if delta <= 0.0 or not is_finite(delta):
		return
	terrace.advance(delta)
	promenade.advance(delta)
	_place()

func _place() -> void:
	# The closest points on the two routes are over 145 m apart. Both
	# figures are fully faded beyond 60 m, so one rig can serve both.
	# Handover takes place only out of view, never beside the player.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		visible = false
		return
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	var b := terrace.sample()
	var d := promenade.sample()
	active = terrace if eye.distance_squared_to(b) <= eye.distance_squared_to(d) else promenade
	var p := b if active == terrace else d
	position = Vector3(p.x, _feet_y, p.y)
	var distance := p.distance_to(eye)
	visible = distance > 0.7 and distance < 60.0
	if not visible:
		return
	_model.transparency = maxf(1.0 - smoothstep(0.7, 1.4, distance), smoothstep(50.0, 60.0, distance))
	var h := active.sample(0.18) - active.sample(-0.18)
	rotation.y = atan2(h.x, h.y)
	_motion.seek(active.seconds, true)
