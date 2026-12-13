extends SceneTree
## A repeatable four-view PBR comparison for the two GLB layouts.
## This never starts a mission, opens a save or edits editor import settings.
## Run from the Godot project with --script res://tests/spatial_probe.gd
## -- /absolute/path/scene.glb /absolute/output/directory [--compressed] [--trees]

class Study extends "res://street.gd":
	func _ready() -> void:
		set_physics_process(false)
		set_process_unhandled_input(false)

var study: Study
var lens: Camera3D
var output: String
var report := {
	"meshes": 0, "surfaces": 0, "compressed_surfaces": 0,
	"vertices": 0, "triangles": 0, "frames": {}
}

func _initialize() -> void:
	call_deferred("_run")

func _inspect(node: Node) -> void:
	if node is MeshInstance3D and node.mesh is ArrayMesh:
		var mesh: ArrayMesh = node.mesh
		report.meshes += 1
		for i in mesh.get_surface_count():
			report.surfaces += 1
			if (mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES) != 0:
				report.compressed_surfaces += 1
			report.vertices += mesh.surface_get_array_len(i)
			report.triangles += int(mesh.surface_get_array_index_len(i) / 3.0)
	for child in node.get_children():
		_inspect(child)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Expected: INPUT.glb OUTPUT_DIRECTORY [--compressed] [--trees]")
		quit(2)
		return
	var path := args[0]
	output = args[1]
	var flags := 0 if args.has("--compressed") else GLTFDocument.IMPORT_FLAG_FORCE_DISABLE_MESH_COMPRESSION
	if DirAccess.make_dir_recursive_absolute(output) != OK or not FileAccess.file_exists(path):
		push_error("Missing GLB input or cannot create output directory")
		quit(2)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path.get_basename()+".json"))
	if not parsed is Dictionary or not parsed.has("camera") or not parsed.has("target"):
		push_error("Missing matching public-street sidecar")
		quit(2)
		return
	var data: Dictionary = parsed
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state, flags) != OK:
		push_error("Cannot load GLB")
		quit(2)
		return
	var model := document.generate_scene(state)
	if model == null:
		push_error("GLB yielded no scene")
		quit(2)
		return
	_inspect(model)
	report["source_bytes"] = FileAccess.open(path,FileAccess.READ).get_length()
	report["compression_requested"] = flags == 0
	report["engine"] = Engine.get_version_info().string
	report["adapter"] = RenderingServer.get_video_adapter_name()
	report["resolution"] = [root.size.x, root.size.y]
	print("PROBE_IMPORT ", JSON.stringify(report))
	if report.meshes == 0 or report.triangles == 0 or (flags != 0 and report.compressed_surfaces != 0):
		model.free()
		push_error("Missing mesh or ignored compression setting")
		quit(2)
		return
	study = Study.new()
	root.add_child(study)
	study.light_street()
	study.make_materials()
	study.add_child(model)
	study.remap_surfaces(model)
	if study.mapped_surfaces.size() != 9:
		push_error("Generate and import all nine PBR sets before comparing")
		quit(2)
		return
	study.scene_name = "CONNAUGHT PLACE / EXTERIOR STUDY"
	report["trees"] = args.has("--trees")
	if report.trees:
		study.estimated_landscaping = true
		var grove := Study.StreetTrees.add_to(study, data, true)
		if grove == null:
			push_error("Requested tree layer is unavailable")
			quit(2)
			return
	study.show_credit()
	lens = Camera3D.new()
	lens.near = 0.085
	lens.far = 230.0
	lens.fov = 69.0
	study.add_child(lens)
	lens.current = true
	if DisplayServer.get_name() != "headless":
		var poses := {
			"arcade": [Vector3(data.camera[0],1.65,data.camera[2]),Vector3(data.target[0],data.target[1],data.target[2])],
			"crossing": [Vector3(264.87,1.65,-287.84),Vector3(267.58,0.05,-271.45)],
			"gate": [Vector3(194.75,1.65,-254.90),Vector3(199.014,2.44,-258.701)],
			"east": [Vector3(436.1,1.65,-109.25),Vector3(453.42,4.80,-129.02)]
		}
		for key: String in poses:
			var pose: Array = poses[key]
			if not await _pose(key, pose[0], pose[1]):
				quit(2)
				return
	var out := FileAccess.open(output.path_join("telemetry.json"), FileAccess.WRITE)
	if out == null:
		quit(2)
		return
	out.store_string(JSON.stringify(report,"  "))
	out.close()
	quit()

func _pose(key: String, eye: Vector3, target: Vector3) -> bool:
	lens.global_position = eye
	lens.look_at(target, Vector3.UP)
	for i in 4:
		await RenderingServer.frame_post_draw
	var samples: Array = []
	var time := Time.get_ticks_usec()
	for i in 8:
		await RenderingServer.frame_post_draw
		var next := Time.get_ticks_usec()
		samples.append({
			"frame_ms": (next-time)/1000.0,
			"submitted_primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		})
		time = next
	report.frames[key] = samples
	print("PROBE_VIEW ", key, " ", JSON.stringify(samples[-1]))
	return root.get_texture().get_image().save_png(output.path_join(key+".png")) == OK

