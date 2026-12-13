extends RefCounted
## Opt-in, illustrative parked compacts on a subset of validated estimated
## parking bays. A source ID locates the parent aisle, never a specific car.

const Compact := preload("compact.gd")
const FINISH := preload("vehicle_finish.gdshader")
const LEVELS := 3
const STYLES := 2
const RANGES := [0.0, 26.0, 62.0, 132.0]
const HALF_WIDTH := 1.00
const HALF_LENGTH := 2.025
const PAVEMENT_Y := -0.003
const PALETTE := [
    "dddcd7", "e5e5de", "c7c9c8", "a0a5aa", "888780", "40464c",
    "803839", "38566e", "bbb3a2", "526f71", "c26741", "233947",
]

static func _number(value: Variant) -> bool:
    return (value is int or value is float) and is_finite(value)

static func _pair(value: Variant) -> bool:
    return value is Array and value.size() == 2 and _number(value[0]) and _number(value[1])

static func _valid(site: Variant) -> bool:
    if not site is Dictionary or site.get("placement") != "estimated_parking":
        return false
    var id: Variant = site.get("source_id")
    if not id is String or not id.begins_with("way/") or not id.substr(4).is_valid_int():
        return false
    if not _pair(site.get("at")) or not _pair(site.get("forward")):
        return false
    if not _number(site.get("width")) or not _number(site.get("length")):
        return false
    return site.width >= 2.0 * HALF_WIDTH + 0.15 and site.length >= 2.0 * HALF_LENGTH + 0.15

static func _overlaps(p: Vector2, f: Vector2, other: Dictionary) -> bool:
    var g: Vector2 = other.forward
    var d: Vector2 = p - other.at
    for axis: Vector2 in [f, f.orthogonal(), g, g.orthogonal()]:
        var span := HALF_LENGTH * (absf(axis.dot(f)) + absf(axis.dot(g)))
        span += HALF_WIDTH * (absf(axis.dot(f.orthogonal())) + absf(axis.dot(g.orthogonal())))
        if absf(d.dot(axis)) > span:
            return false
    return true

static func _models() -> Array[ArrayMesh]:
    var shader := ShaderMaterial.new()
    shader.shader = FINISH
    var models: Array[ArrayMesh] = []
    for style in STYLES:
        var bounds := AABB()
        for level in LEVELS:
            var mesh := Compact.new().build(style, level, shader)
            bounds = bounds.merge(mesh.get_aabb())
            models.append(mesh)
        for level in LEVELS:
            models[style * LEVELS + level].custom_aabb = bounds.grow(0.02)
    return models

## Use the complete district sidecar. Disabling this layer produces no car
## meshes or colliders. The caller owns movement and collision response.
static func add_to(parent: Node3D, context: Dictionary, enabled := false) -> Node3D:
    var layer := Node3D.new()
    layer.name = "IllustrativeParking"
    parent.add_child(layer)
    var boxes: Array[Dictionary] = []
    layer.set_meta("estimated_count", 0)
    layer.set_meta("parking_boxes", boxes)
    var sites: Variant = context.get("parking_sites")
    if not enabled or not sites is Array or sites.is_empty():
        return layer
    var models: Array[ArrayMesh] = []
    for site in sites:
        if not _valid(site):
            continue
        var at := Vector2(site.at[0], site.at[1])
        var forward := Vector2(site.forward[0], site.forward[1])
        if not at.is_finite() or not forward.is_finite() or absf(forward.length() - 1.0) > 0.01:
            continue
        forward = forward.normalized()
        var chooser := RandomNumberGenerator.new()
        chooser.seed = roundi(at.x * 100.0) * 11027 + roundi(at.y * 100.0) * 7207 + 61
        # Bay ordering can change as more map data arrives. Seed by position.
        if chooser.randf() >= 0.39:
            continue
        var clear := true
        for other in boxes:
            if _overlaps(at, forward, other):
                clear = false
                break
        if not clear:
            continue
        if models.is_empty():
            models = _models()
        var style := chooser.randi_range(0, STYLES - 1)
        var shade := chooser.randi_range(0, PALETTE.size() - 1)
        # Shift the second body style along the palette independently.
        var color := Color(PALETTE[(shade + style * 7) % PALETTE.size()]).srgb_to_linear()
        for level in LEVELS:
            var instance := MeshInstance3D.new()
            var model := models[style * LEVELS + level]
            instance.mesh = model
            instance.custom_aabb = model.custom_aabb
            instance.position = Vector3(at.x, PAVEMENT_Y, at.y)
            instance.rotation.y = atan2(forward.x, forward.y)
            instance.set_instance_shader_parameter("paint", Vector3(color.r, color.g, color.b))
            instance.visibility_range_begin = RANGES[level]
            instance.visibility_range_end = RANGES[level + 1]
            if level == LEVELS - 1:
                instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            layer.add_child(instance)
        boxes.append({"at": at, "forward": forward, "half_width": HALF_WIDTH, "half_length": HALF_LENGTH})
    layer.set_meta("estimated_count", boxes.size())
    layer.set_meta("parking_boxes", boxes)
    return layer
