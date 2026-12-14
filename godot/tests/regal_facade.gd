extends "res://tests/regal_walk.gd"
## Probes the installed triangles, then makes the unchanged real W return walk.
const Portico := preload("res://regal_portico.gd")
const WORDS := ["REGAL", "THEATRE"]
# Independent local fitted word starts and glyph widths, in metres.
const WORD_START := [-5.34, 1.16]
const LETTER_WIDTH := [0.716, 0.46857142857]
const STONE := {
	"R": Vector2(0.12, 0.48), "E": Vector2(0.11, 0.49), "G": Vector2(0.11, 0.60),
	"A": Vector2(0.135, 0.13), "L": Vector2(0.11, 0.50), "T": Vector2(0.50, 0.49),
	"H": Vector2(0.11, 0.51),
}
const COUNTER := {"R": Vector2(0.45, 0.69), "A": Vector2(0.50, 0.56)}
var front: MeshInstance3D
var vertices: PackedVector3Array
var indices: PackedInt32Array
var face_points: Array[Vector3] = []
var spaces: Array[Vector3] = []

func _review() -> void:
	super._review()
	if failure != 0:
		return
	front = site.get_node("RegalPortico") as MeshInstance3D
	var mesh := front.mesh as ArrayMesh
	var actual := mesh.surface_get_arrays(0)
	vertices = actual[Mesh.ARRAY_VERTEX]
	indices = actual[Mesh.ARRAY_INDEX]
	if not _require(front.get_child_count() == 1 and front.get_child(0) is Label3D
			and front.find_children("*", "CollisionObject3D", true, false).is_empty()
			and front.find_children("*", "CollisionShape3D", true, false).is_empty(),
			"Lettering added a scene node, billboard, or collider"):
		return

	var duplicate := StaticBody3D.new()
	Portico.new().install(duplicate, {})
	var other := (duplicate.get_node("RegalPortico") as MeshInstance3D).mesh
	_require(var_to_bytes(actual) == var_to_bytes(other.surface_get_arrays(0))
			and var_to_bytes(mesh.surface_get_arrays(1)) == var_to_bytes(other.surface_get_arrays(1)),
			"Procedural frontage was not deterministic")
	duplicate.free()

	var counter_count := 0
	for i in WORDS.size():
		var word: String = WORDS[i]
		var width: float = LETTER_WIDTH[i]
		for j in word.length():
			var first: float = WORD_START[i] + (width + 0.15) * j
			var sample := _letter_point(first, width, STONE[word[j]])
			face_points.append(sample)
			if not _require(absf(_hit(sample + Vector3.BACK, sample - Vector3.BACK).z - 1.58) < 0.002
					and absf(_hit(sample - Vector3.BACK, sample + Vector3.BACK).z - 1.34) < 0.002,
					"Missing stone depth at %s[%d]" % [word, j]):
				return
			if COUNTER.has(word[j]):
				var hole := _letter_point(first, width, COUNTER[word[j]])
				if not _require(_axis_open(hole), "Filled or painted counter at %s[%d]" % [word, j]):
					return
				counter_count += 1
			if j == word.length() - 1:
				continue
			var gap := Vector3(first + width + 0.075, 14.19, 1.58)
			if not _require(_axis_open(gap), "Solid backing in the word opening"):
				return
			spaces.append(gap)

	for stone in [Vector3(0, 14.27, 1.58), Vector3(-7.1, 14.27, 1.58),
			Vector3(7.1, 14.27, 1.58), Vector3(-3.25, 14.625, 1.62),
			Vector3(3.25, 13.86, 1.64)]:
		_require(absf(_hit(stone + Vector3.BACK, stone - Vector3.BACK).z - stone.z) < 0.002,
			"Unframed slot or detached sill at %s" % stone)
	if failure == 0:
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(var_to_bytes(actual))
		print("REGAL_PARAPET_SOLID_AND_VOID_OK letters=", face_points.size(),
			" counters=", counter_count, " spaces=", spaces.size(), " shell_panels=5",
			" array_sha256=", digest.finish().hex_encode())

func _letter_point(first: float, width: float, uv: Vector2) -> Vector3:
	return Vector3(first + width * uv.x, lerpf(13.936, 14.574, uv.y), 1.58)

func _hit(from: Vector3, to: Vector3) -> Vector3:
	var best := INF
	var point := Vector3.INF
	for i in range(0, indices.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(from, to,
			vertices[indices[i]], vertices[indices[i + 1]], vertices[indices[i + 2]])
		if hit is Vector3:
			var distance := from.distance_squared_to(hit)
			if distance < best:
				best = distance
				point = hit
	return point

func _axis_open(p: Vector3) -> bool:
	return _hit(p + Vector3.BACK, p - Vector3.BACK) == Vector3.INF

func _face(label: String, target: Vector2, rise := 0.0) -> void:
	await super._face(label, target, rise)
	if label != "arrival" or failure != 0:
		return
	# Use the ordinary reached eye and aim from the underlying stock walk.
	# No render/readback or reposition of the player.
	var eye: Vector3 = front.to_local(street.camera.global_position)
	for p in face_points:
		if not _require(street.camera.is_position_in_frustum(front.to_global(p))
				and _hit(eye, p - (eye - p).normalized() * 0.02).distance_to(p) < 0.002,
				"Ordinary reached eye cannot see a letter through the cornice: %s" % p):
			return
	for gap in spaces:
		# Centre the ray in its slot half-way through the 24 cm depth.
		var end := eye + (Vector3(gap.x, gap.y, 1.46) - eye) * 1.10
		if not _require(_hit(eye, end) == Vector3.INF, "Cornice or backing hides a gap from the reached eye"):
			return
	print("REGAL_PARAPET_REACHED_EYE_OK camera=", street.camera.global_position,
		" letter_rays=", face_points.size(), " open_sightlines=", spaces.size())
