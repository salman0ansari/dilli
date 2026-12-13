extends SceneTree
## Godot 4.7.2 build step. Only run inside the temporary export project.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "audit":
		quit(0 if _audit(args[1], args.slice(2)) else 1)
		return
	if args.size() != 1:
		quit(1)
		return
	var path := "res://assets/connaught-place.glb"
	var scene := load(path) as PackedScene
	var bundle: Dictionary = scene.get("_bundled")
	if not bundle.has("node_ids") or bundle.node_ids.size() != 2 or bundle.node_count != 2:
		push_error("Unexpected Connaught Place scene; refresh the Linux preview recipe.")
		quit(1)
		return
	bundle.node_ids = PackedInt32Array([2100001, 2100002])
	scene.set("_bundled", bundle)
	var config := ConfigFile.new()
	if config.load(path + ".import") != OK:
		quit(1)
		return
	var imported: String = config.get_value("remap", "path")
	var result := ResourceSaver.save(scene, imported, ResourceSaver.FLAG_COMPRESS)
	if result != OK:
		push_error(error_string(result))
		quit(1)
		return
	var saved := ResourceLoader.load(imported, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var verify: Dictionary = saved.get("_bundled")
	if verify.get("node_ids") != bundle.node_ids:
		push_error("Engine did not retain stable resource IDs")
		quit(1)
		return
	quit(0 if _notices(args[0]) else 1)


func _notices(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_line("Godot Engine " + Engine.get_version_info().string)
	file.store_line("https://godotengine.org/license/")
	file.store_line(Engine.get_license_text())
	file.store_line("\nComponents\n==========")
	for component in Engine.get_copyright_info():
		file.store_line("\n" + component.name)
		for part in component.parts:
			file.store_line("Files: " + ", ".join(part.files))
			for line in part.copyright:
				file.store_line("Copyright " + line)
			file.store_line("License: " + part.license)
	file.store_line("\nThird-party license texts\n=========================")
	var licenses: Dictionary = Engine.get_license_info()
	var names: Array = licenses.keys()
	names.sort()
	for key in names:
		file.store_line("\n" + key + "\n")
		file.store_line(licenses[key])
	file.flush()
	return file.get_error() == OK


# The material test street and untextured fallbacks must never pass as a build.
func _audit(digest: String, files: PackedStringArray) -> bool:
	for file in files:
		var path := "res://" + file.trim_prefix("godot/")
		if path.ends_with(".json"):
			if FileAccess.get_sha256(path) == digest:
				continue
		elif ResourceLoader.exists(path) and load(path) != null:
			continue
		push_error("Missing or invalid resource in the exported PCK: " + path)
		return false
	print("DILLI_PACKAGED_ASSETS_OK ", files.size())
	return true
