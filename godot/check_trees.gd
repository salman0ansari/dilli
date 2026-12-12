extends SceneTree
## Run with: godot --headless --path PROJECT --script res://check_trees.gd
## Optional: -- /absolute/path/to/generated/trees
const Trees := preload("trees.gd")
var failed := false

func expect(condition: bool, label: String) -> void:
    if not condition and not failed:
        failed = true
        printerr("Tree check failed: ", label)

func verify_mesh(mesh: ArrayMesh, level: int) -> void:
    expect(mesh.get_surface_count() == 2, "bark and leaves")
    expect(mesh.get_aabb().position.y <= 0.0, "grounded trunk")
    expect(mesh.get_aabb().end.y > 6.5 and mesh.get_aabb().end.y < 10.5, "height")
    var triangles := 0
    for index in 2:
        var arrays := mesh.surface_get_arrays(index)
        var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
        var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
        var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
        expect(not points.is_empty() and ids.size() % 3 == 0, "indexed triangles")
        expect(normals.size() == points.size() and uvs.size() == points.size(), "attributes")
        for j in points.size():
            expect(points[j].is_finite() and mesh.custom_aabb.has_point(points[j]), "cull volume")
            expect(normals[j].is_finite() and normals[j].length_squared() > 0.95, "basis")
            expect(uvs[j].is_finite(), "UV")
        for id in ids:
            expect(id >= 0 and id < points.size(), "index range")
        if failed:
            return
        for j in range(0, ids.size(), 3):
            var a := points[ids[j]]
            var b := points[ids[j + 1]]
            var c := points[ids[j + 2]]
            expect((b - a).cross(c - a).length_squared() > 1.0e-12, "degenerate triangle")
        triangles += ids.size() / 3
    expect(triangles > 0 and triangles <= [1500, 425, 115][level], "triangle budget")

func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    var folder := args[0] if not args.is_empty() else "res://assets/trees"
    var stage := Node3D.new()
    root.add_child(stage)
    var context := {
        "camera": [0, 1.65, 0], "bounds": [-100, -100, 100, 100],
        "tree_sites": [
            {"at": [0, 4], "placement": "mapped_point"},
            {"at": [119, 0], "placement": "mapped_point"},
            {"at": [121, 0], "placement": "mapped_point"},
            {"at": [0, 5], "placement": "estimated_landscaping"},
            {"at": [0, 95], "placement": "estimated_landscaping"},
            {"at": [0, 121], "placement": "estimated_landscaping"},
            {"at": [21, 10], "placement": "unknown"},
            {"at": [NAN, 0], "placement": "mapped_point"},
            {"at": [null, 1], "placement": "mapped_point"},
            {"at": ["not a position", 0], "placement": "mapped_point"},
            {"at": [0], "placement": "mapped_point"},
            null,
        ],
    }
    for i in 30:
        context.tree_sites.append({"at": [-57 + 4 * i, 28 + i], "placement": "mapped_point"})
    var original := var_to_bytes(context)
    var transforms: Array[Transform3D] = []
    for extended in [false, true]:
        var grove := Trees.add_to(stage, context, extended, folder)
        if grove == null:
            quit(1)
            return
        expect(var_to_bytes(context) == original, "unmodified provenance")
        expect(grove.get_meta("mapped_count") == 32, "mapped trunk retention")
        expect(grove.get_meta("estimated_count") == int(extended), "opt-in inferred sites")
        expect(grove.get_meta("outside_count") == 1 + int(extended), "bounds margin")
        expect(grove.get_meta("buffered_count") == int(extended), "initial view buffer")
        var disks: PackedVector3Array = grove.get_meta("trunk_disks")
        expect(disks.size() == 32 + int(extended), "one disk per trunk")
        expect(grove.get_child_count() == 3 * disks.size(), "one instance per LOD")
        var seen := {}
        for i in grove.get_child_count():
            var instance := grove.get_child(i) as MeshInstance3D
            var level := i % Trees.LEVELS
            var near := grove.get_child(i - level) as MeshInstance3D
            expect(instance.transform == near.transform, "registered LOD transforms")
            expect(instance.custom_aabb == near.custom_aabb, "registered LOD centres")
            expect(instance.visibility_range_begin == Trees.RANGES[level], "near range")
            expect(instance.visibility_range_end == Trees.RANGES[level + 1], "far range")
            var disk := disks[i / Trees.LEVELS]
            expect(disk.x == instance.position.x and disk.y == instance.position.z, "disk location")
            expect(disk.z > 0.2 and disk.z < 0.3, "reasonable trunk radius")
            if extended:
                expect(instance.transform in transforms or disk.y == 95.0, "stable placement")
            else:
                transforms.append(instance.transform)
            var id := instance.mesh.get_instance_id()
            if seen.has(id):
                continue
            seen[id] = true
            verify_mesh(instance.mesh, level)
        expect(seen.size() == Trees.LEVELS * Trees.VARIANTS, "mesh sharing")
        grove.free()
    if not failed:
        print("Street tree checks passed: 9 shared meshes, LOD budgets, source filtering, grounded stems.")
    quit(int(failed))
