extends SceneTree
## Headless mesh and placement contract tests; no renderer, assets or network.
## Optional user arguments: path/to/district.json path/to/gameplay-routes.json
const Parked := preload("parked.gd")
const BUFFER := 0.36
var failed := false

func expect(ok: bool, message: String) -> void:
    if not ok and not failed:
        printerr("Parking check failed: ", message)
        failed = true

func verify_mesh(model: ArrayMesh, level: int) -> void:
    expect(model.get_surface_count() == 1, "one surface per model")
    var arrays := model.surface_get_arrays(0)
    var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
    var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    var box := model.get_aabb()
    expect(absf(box.position.y) < 0.001 and box.end.y < 1.8, "vehicle height")
    expect(not points.is_empty() and points.size() == normals.size(), "position/normal count")
    expect(uvs.size() == points.size() and ids.size() % 3 == 0, "UVs and triangulation")
    expect(ids.size() / 3 <= [9700, 2600, 950][level], "LOD budget")
    for i in points.size():
        var p := points[i]
        expect(p.is_finite() and uvs[i].is_finite() and normals[i].is_finite(), "finite attributes")
        expect(absf(p.x) <= Parked.HALF_WIDTH and absf(p.z) <= Parked.HALF_LENGTH, "inside collider")
        expect(model.custom_aabb.has_point(p) and normals[i].length_squared() > 0.95, "valid bounds")
    for i in ids:
        expect(i >= 0 and i < points.size(), "index range")
    if failed:
        return
    for i in range(0, ids.size(), 3):
        var j := ids[i]
        var k := ids[i + 1]
        var l := ids[i + 2]
        var n := (points[k] - points[j]).cross(points[l] - points[j])
        expect(n.length_squared() > 1.0e-13, "nondegenerate triangles")
        expect(n.dot(normals[j] + normals[k] + normals[l]) < 0.0, "clockwise winding")
    print("LOD ", level, ": ", ids.size() / 3, " triangles, ", box.position, " to ", box.end)

func synthetic() -> Dictionary:
    var slots := []
    for i in 90:
        var p := [3.0 * (i % 15), 6.4 * (i / 15)]
        slots.append({
            "at": p, "forward": [0.0, 1.0], "width": 2.52, "length": 5.05,
            "placement": "estimated_parking", "source_id": "way/1",
        })
    return {"parking_sites": slots}

func verify_layer(layer: Node3D) -> void:
    var boxes: Array = layer.get_meta("parking_boxes")
    expect(not boxes.is_empty() and boxes.size() == layer.get_meta("estimated_count"), "box count")
    expect(layer.get_child_count() == boxes.size() * Parked.LEVELS, "collision per site")
    var models := {}
    for i in layer.get_child_count():
        var node := layer.get_child(i) as MeshInstance3D
        var level := i % Parked.LEVELS
        var near := layer.get_child(i - level) as MeshInstance3D
        var box: Dictionary = boxes[i / Parked.LEVELS]
        var forward: Vector2 = box.forward
        var z := node.transform.basis.z
        expect(Vector2(z.x, z.z).is_equal_approx(forward), "positive Z follows bay forward")
        expect(Vector2(node.position.x, node.position.z) == box.at, "body centre matches box")
        expect(node.transform == near.transform and node.custom_aabb == near.custom_aabb, "registered LODs")
        expect(node.visibility_range_begin == Parked.RANGES[level], "begin range")
        expect(node.visibility_range_end == Parked.RANGES[level + 1], "end range")
        var id := node.mesh.get_instance_id()
        if not models.has(id):
            models[id] = true
            verify_mesh(node.mesh, level)
    expect(models.size() == Parked.LEVELS * Parked.STYLES, "shared meshes for both body styles")
    for i in boxes.size():
        for j in i:
            expect(not Parked._overlaps(boxes[i].at, boxes[i].forward, boxes[j]), "oriented overlap")

func local(p: Array, b: Dictionary) -> Vector2:
    var delta := Vector2(p[0], p[1]) - (b.at as Vector2)
    var f: Vector2 = b.forward
    return Vector2(delta.dot(f.orthogonal()), delta.dot(f))

func gap(p: Vector2) -> float:
    return (p.abs() - Vector2(Parked.HALF_WIDTH, Parked.HALF_LENGTH)).max(Vector2.ZERO).length()

func swept(a: Array, b: Array, box: Dictionary) -> float:
    var p := local(a, box)
    var q := local(b, box)
    var nearest := minf(gap(p), gap(q))
    var w := Parked.HALF_WIDTH
    var h := Parked.HALF_LENGTH
    var corners := [Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)]
    for i in 4:
        var pair := Geometry2D.get_closest_points_between_segments(p, q, corners[i], corners[i - 1])
        nearest = minf(nearest, pair[0].distance_to(pair[1]))
    return nearest

func clearances(context: Dictionary, routes: Dictionary, boxes: Array) -> void:
    var doors := []
    for point in context.landmarks:
        if point.category == "subway_entrance":
            doors.append(point.at)
    for park in context.parks:
        for gate in park.gates:
            doors.append(gate.at)
    for name in ["anchors", "approaches"]:
        for anchor in context[name].values():
            doors.append(anchor.at)
    var minimum := INF
    for box in boxes:
        for p in doors:
            minimum = minf(minimum, gap(local(p, box)))
        for tree in context.tree_sites:
            expect(gap(local(tree.at, box)) > 0.65, "clear tree trunks")
    expect(minimum > BUFFER, "stay clear of entrances and goals")
    print("Minimum of ", doors.size(), " entrances, intersections and goals: ", minimum, " m")
    for name in routes:
        minimum = INF
        var route: Array = routes[name]
        for i in range(1, route.size()):
            for box in boxes:
                minimum = minf(minimum, swept(route[i - 1], route[i], box))
        expect(minimum > BUFFER and is_finite(minimum), "swept route " + name)
        print(name, " continuous clearance: ", minimum, " m")

func read_fixture(path: String) -> Dictionary:
    var file := FileAccess.open(path, FileAccess.READ)
    var parser := JSON.new()
    if file == null or parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
        return {}
    return parser.data

# Accept the game's top-level fixture and the diagnostic {"routes": ...}
# envelope. Validate before typed access: script errors here leave a headless
# SceneTree running instead of returning a failed check to the caller.
func read_routes(path: String) -> Dictionary:
    var data := read_fixture(path)
    var routes: Variant = data.get("routes", data)
    if not routes is Dictionary:
        return {}
    for route in routes.values():
        if not route is Array or route.size() < 2:
            return {}
        for p in route:
            if not p is Array or p.size() != 2:
                return {}
            for coord in p:
                if not (coord is int or coord is float) or not is_finite(float(coord)):
                    return {}
    return routes

func _initialize() -> void:
    var args := OS.get_cmdline_user_args()
    var routes := read_routes(args[1]) if args.size() > 1 else {}
    if args.size() > 1 and routes.is_empty():
        printerr("Parking check failed: invalid route fixture")
        quit(1)
        return
    var context := synthetic()
    if not args.is_empty():
        var data := read_fixture(args[0])
        if not data.get("parking_sites") is Array:
            printerr("Parking check failed: invalid district fixture")
            quit(1)
            return
        context = data
    var stage := Node3D.new()
    root.add_child(stage)
    var original := var_to_bytes(context.parking_sites)
    var layer := Parked.add_to(stage, context)
    expect(layer.get_child_count() == 0 and layer.get_meta("parking_boxes").is_empty(), "default off")
    layer.free()
    layer = Parked.add_to(stage, context, true)
    verify_layer(layer)
    var boxes: Array = layer.get_meta("parking_boxes")
    expect(boxes.size() < context.parking_sites.size(), "sparse fill")
    expect(original == var_to_bytes(context.parking_sites), "preserved source metadata")
    if not routes.is_empty():
        clearances(context, routes, boxes)
    var more := context.parking_sites.duplicate(true) as Array
    more.append_array(context.parking_sites)
    more.append_array([{}, null, {"at": [0.0, 1.0]}, {"placement": "estimated_parking"}])
    var repeated := Parked.add_to(stage, {"parking_sites": more}, true)
    expect(var_to_bytes(repeated.get_meta("parking_boxes")) == var_to_bytes(boxes), "stable deduplication")
    if not failed:
        print("Parking checks passed: ", boxes.size(), "/", context.parking_sites.size(), " illustrative vehicles.")
    quit(int(failed))
