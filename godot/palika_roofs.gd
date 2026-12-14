extends RefCounted
## Godot 4.7.2 import adapter, not a map edit. The original kiosk triangles
## span two colour batches. The other thirteen, every LOD and the original
## collision rings must stay intact. docs/palika-forecourt.md
const ENGINE := "ed1daf0bf001b61586d9930840f2f1394092c079"
const CORE := 2.45
const VISIBLE := {
	1: ["2c3ad1b84a93e9503dd7dd47e49caf7bd62e564264cb53800da5fd783ddae1ac",
		[171605,171607,171609,171611,171613,171615,171617,171619,
		171621,171623,171625,171627,171629,171631,171633,171635]],
	3: ["e229e1451bd29df7ad2edcf6ce7284b39a12e99b16d4b4f780ea509cf2f1fab4",
		[15600,15601,15602,15603,15604,15605,15606,15607]]
}
const SHADOW := {
	1: ["ac2b4ce0ff63929d2719cdacf4e989df083526af9d3ae3d483c623c92d752ac3",
		[72555,72557,72558,72561,72563,72565,72566,72568,72571,72573]],
	3: ["67f49cc318fdae0a09f3b0eb380cd6cc7ce9d42554fb1d75fba017b706df6a7d",
		[10236,10237,10238,10239,10240,10241,10242,10243]]
}

# Optional Jeevan Bharati plinth. Only when both visual layers can be
# fitted together. Same immutable import, same two surface digests.
const LIC_VISIBLE := {
	1: [13,15,17,19,21,23,25,27,605,607,609,611,613,615,617,619,621,623,625,627,629,631,3847,3849],
	3: [1242,1243,1244,1245,1246,1247,1248,1249,1250,1251,1252,1253]
}
const LIC_SHADOW := {
	1: [9,11,13,15,17,348,350,352,354,356,358,360,362,2519,2521],
	3: LIC_VISIBLE[3]
}

# Packed positions, material attributes, indices, all LOD levels, bounds and
# format. Do not hash Material object IDs; the existing handles are retained.
static func _digest(surface: Dictionary) -> String:
	var fields := []
	for key in surface:
		if key != "material":
			fields.append(surface[key])
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(var_to_bytes(fields))
	return hash.finish().hex_encode()

static func _copy(original: ArrayMesh, plan: Dictionary, tower: Dictionary) -> ArrayMesh:
	if not original or original.get_surface_count() != 15 or original.get_blend_shape_count(): return null
	# The engine's storage representation keeps shadow indices and LODs
	# that would be lost by rebuilding from public high-level triangle arrays.
	var parts = original.get("_surfaces")
	if not parts is Array or parts.size() != 15: return null
	for i: int in plan:
		if not parts[i] is Dictionary or _digest(parts[i]) != plan[i][0]: return null
		var row: Dictionary = parts[i].duplicate()
		var bounds: AABB = row.aabb
		var y := roundi((CORE - bounds.position.y) * 65535.0 / bounds.size.y)
		var vertices: PackedByteArray = row.vertex_data
		for index: int in plan[i][1]:
			# Eight-byte position stream, unsigned normalized XYZ, then
			# tangent angle/padding. Write the Y word only, on a private buffer.
			var at := index * 8 + 2
			if vertices.decode_u16(at) != 7821: return null
			vertices.encode_u16(at, y)
		if tower.has(i):
			var deck := roundi((7.80 - bounds.position.y) * 65535.0 / bounds.size.y)
			for index: int in tower[i]:
				var off := index * 8 + 2
				if vertices.decode_u16(off) != 43776: return null
				vertices.encode_u16(off, deck)
		row.vertex_data = vertices
		parts[i] = row
	var result := ArrayMesh.new()
	result.set("_surfaces", parts)
	if result.get_surface_count() != original.get_surface_count(): return null
	result.lightmap_size_hint = original.lightmap_size_hint
	result.resource_name = original.resource_name
	return result

static func fitted(mesh: ArrayMesh, include_tower := false) -> ArrayMesh:
	if Engine.get_version_info().hash != ENGINE or not mesh or not mesh.shadow_mesh: return null
	if mesh.get_surface_count() != 15: return null
	for i: int in [1, 3]:
		var material := mesh.surface_get_material(i)
		if not material or material.resource_name != ("plaster" if i == 1 else "concrete"): return null
	var shadow := _copy(mesh.shadow_mesh, SHADOW, LIC_SHADOW if include_tower else {})
	if not shadow: return null
	var visible := _copy(mesh, VISIBLE, LIC_VISIBLE if include_tower else {})
	if not visible: return null
	visible.shadow_mesh = shadow
	return visible
