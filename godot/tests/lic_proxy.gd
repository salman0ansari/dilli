extends "res://tests/jeevan_bharati.gd"

func _review() -> void:
	super._review()
	var block := street.get_node_or_null("JeevanBharati") as MeshInstance3D
	if not _require(block != null and block.mesh.get_surface_count() == 3, "Missing tower"): return
	if not _require(block.position.distance_to(Vector3(177.10,0,194.98)) < 0.001 and block.get_child_count() == 0, "Moved tower or added interaction"): return
	var count := 0
	for i in 3:
		var batch := block.mesh.surface_get_arrays(i)
		var idx: PackedInt32Array = batch[Mesh.ARRAY_INDEX]
		var v: PackedVector3Array = batch[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = batch[Mesh.ARRAY_NORMAL]
		for j in range(0,idx.size(),3):
			var a := v[idx[j]]
			var n := (v[idx[j+2]]-a).cross(v[idx[j+1]]-a).normalized()
			if not _require(n.dot(normals[idx[j]]) > 0.99, "Reversed face"): return
			if not _require(absf(a.x) < 57.7 and a.z < 1.2 and a.z >= -42 and a.y < 47.15 and a.y >= -0.001, "Outside massing"): return
			count += 1
	_require(count == 5472, "Unexpected mesh geometry")
	print("JEEVAN_PROXY triangles=",count," midpoint=",block.position)
