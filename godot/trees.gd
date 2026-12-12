extends RefCounted
## Shared, code-generated broadleaf trees for mapped or estimated street sites.
## A mapped point locates a trunk only; all dimensions and leaf forms are
## illustrative. Nothing here adds collisions or changes the navigation mesh.

const LEAVES := preload("foliage.gdshader")
const VARIANTS := 3
const LEVELS := 3
const RANGES := [0.0, 32.0, 75.0, 165.0]
const CANOPY_MARGIN := 20.0
const ARRIVAL_BUFFER := 9.0

class Surface:
    var positions := PackedVector3Array()
    var normals := PackedVector3Array()
    var tangents := PackedFloat32Array()
    var uvs := PackedVector2Array()
    var colors := PackedColorArray()
    var triangles := PackedInt32Array()

    func point(p: Vector3, n: Vector3, t: Vector3, uv: Vector2, c: Color) -> void:
        positions.append(p)
        normals.append(n)
        tangents.append(t.x)
        tangents.append(t.y)
        tangents.append(t.z)
        tangents.append(-1.0)
        uvs.append(uv)
        colors.append(c)

    func quad(a: int, b: int, c: int, d: int) -> void:
        triangles.append_array(PackedInt32Array([a, b, c, a, c, d]))

    func finish(mesh: ArrayMesh, material: Material) -> void:
        var arrays := []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = positions
        arrays[Mesh.ARRAY_NORMAL] = normals
        arrays[Mesh.ARRAY_TANGENT] = tangents
        arrays[Mesh.ARRAY_TEX_UV] = uvs
        arrays[Mesh.ARRAY_COLOR] = colors
        arrays[Mesh.ARRAY_INDEX] = triangles
        var index := mesh.get_surface_count()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        mesh.surface_set_material(index, material)

    # Sweep complete rings through every bend. Sharing each joint prevents
    # the bark discontinuities and pinholes of overlapping straight cylinders.
    func limb(knots: Array, radii: Array, sides: int, tint: Color, main := false) -> void:
        var axis: Vector3 = (knots[1] - knots[0]).normalized()
        if main:
            axis = Vector3.UP  # Keep the complete base ring buried, even on a lean.
        var guide := Vector3.RIGHT if absf(axis.y) > 0.82 else Vector3.UP
        var radial := axis.cross(guide).normalized()
        var length := 0.0
        for k in knots.size():
            var p: Vector3 = knots[k]
            var radius: float = radii[k]
            if k > 0:
                var backward: Vector3 = p - knots[k - 1]
                length += backward.length()
                axis = backward.normalized()
                if k + 1 < knots.size():
                    axis = (axis + (knots[k + 1] - p).normalized()).normalized()
                radial = radial.slide(axis).normalized()
            var tangent := axis.cross(radial)
            var shade := tint
            if main:
                # Slight weathering around the buttress and root collar.
                shade *= lerpf(0.72, 1.0, smoothstep(0.0, 0.85, p.y))
                shade.a = 1.0
            for i in sides + 1:
                var u := float(i) / float(sides)
                var angle := TAU * u
                var n := radial * cos(angle) + tangent * sin(angle)
                var t := axis.cross(n)
                var growth := 1.0
                if main:
                    var root := 1.0 - smoothstep(0.0, 1.3, p.y)
                    growth += sin(angle * 4.0 + p.y * 0.73) * (0.039 + 0.069 * root)
                    growth += cos(angle * 3.0 + p.y) * 0.046
                var j := positions.size()
                point(p + n * radius * growth, n, t, Vector2(u, -length / 1.8), shade)
                if k > 0 and i > 0:
                    quad(j - sides - 2, j - 1, j, j - sides - 1)

    func spray(
        center: Vector3, azimuth: float, tilt: float, size: Vector2,
        tile: int, tint: Color, crown: Vector3
    ) -> void:
        var right := Vector3(cos(azimuth), 0.0, sin(azimuth))
        var up := Vector3.UP.rotated(right, tilt)
        var offset := Vector2(float(tile % 2), float(tile >> 1)) * 0.5
        var base := positions.size()
        for uv in [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]:
            var p: Vector3 = center + right * ((uv.x - 0.5) * size.x) + up * ((0.5 - uv.y) * size.y)
            var radial := (p - crown).normalized()
            var n := (radial + Vector3.UP * 0.43).normalized()
            var tint_at_point := Color(tint, 1.0 - uv.y * 0.92)
            point(p, n, right, offset + uv * 0.5, tint_at_point)
        quad(base, base + 1, base + 2, base + 3)

# Raw source checkouts and exported projects may load textures differently.
# Ensure mipmaps even if an untouched, default 2D import omitted them.
static func _read(folder: String, file: String, normal := false) -> Texture2D:
    var path := folder.path_join(file)
    var source: Image
    if path.begins_with("res://") and ResourceLoader.exists(path, "Texture2D"):
        var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
        if texture == null:
            return null
        source = texture.get_image()
        if source == null or source.has_mipmaps():
            return texture
    else:
        source = Image.load_from_file(ProjectSettings.globalize_path(path))
    if source == null or source.is_empty():
        return null
    if source.is_compressed() and source.decompress() != OK:
        return null
    if source.generate_mipmaps(normal) != OK:
        return null
    return ImageTexture.create_from_image(source)

static func _stem(y: float, lean: Vector3) -> Vector3:
    var bend := Vector3(0.092 * sin(y * 1.20), 0.0, 0.086 * sin(y * 1.71))
    return Vector3.UP * y + lean * (y / 6.0) + bend

static func _model(variant: int, lod: int, bark: Material, leaves: Material) -> ArrayMesh:
    var tree := ArrayMesh.new()
    var wood := Surface.new()
    var greens := Surface.new()
    var rng := RandomNumberGenerator.new()
    rng.seed = 4520 + 71*variant
    var habit := Vector2(1.0, 1.0)
    if variant == 1:
        habit = Vector2(0.83, 1.16)
    elif variant == 2:
        habit = Vector2(1.21, 0.91)
    var trunk_color := Color(0.84, 0.81, 0.78)
    var lean := Vector3(rng.randf_range(-0.45, 0.45), 0.0, rng.randf_range(-0.43, 0.43))
    var crown := Vector3(lean.x, 5.55 * habit.y, lean.z)
    var heights := [0.0, 0.31, 0.76, 1.53, 2.28, 3.26, 4.31, 5.87]
    var widths := [0.346, 0.269, 0.228, 0.205, 0.182, 0.141, 0.102, 0.049]
    var centerline := []
    var radii := []
    for j in heights.size():
        if lod == 2 and j not in [0, 4, 7]:
            continue
        var h: float = heights[j] * habit.y
        centerline.append(_stem(h, lean))
        radii.append(widths[j])
    wood.limb(centerline, radii, [14, 8, 5][lod], trunk_color, true)
    if lod == 0:
        for k in 5:
            var a := float(k) * 2.39996 + variant * 0.72
            var direction := Vector3(cos(a), 0.0, sin(a))
            var tip := direction * (0.55 + 0.09 * cos(a * 3.0)) - Vector3.UP * 0.065
            var knot := direction * 0.29 + Vector3.UP * 0.14
            wood.limb([_stem(0.61, lean), knot, tip], [0.145, 0.109, 0.029], 6, trunk_color)

    # Use identical random streams at all three distances. The branch centres
    # stay fixed as twigs and nearby sprays give way to larger distant tufts.
    for i in 9:
        var t := float(i) / 8.0
        var azimuth := float(i) * 2.39996 + rng.randf_range(-0.35, 0.35)
        var radial := Vector3(cos(azimuth), 0.0, sin(azimuth))
        var side := radial.cross(Vector3.UP)
        var reach := habit.x * (2.34 - 1.31 * t * t + rng.randf_range(-0.42, 0.36))
        var y := (2.18 + 2.52 * t) * habit.y
        var start := _stem(y, lean)
        var up := (4.16 + 2.39 * t + rng.randf_range(-0.27, 0.30)) * habit.y
        var hub := lean + radial * reach + Vector3.UP * up
        var elbow := start.lerp(hub, 0.51) + side * rng.randf_range(-0.42, 0.42)
        elbow += Vector3.UP * (0.23 + 0.17 * sin(azimuth))
        var fork := elbow.lerp(hub, 0.57) + side * 0.14 * cos(azimuth * 1.3)
        var size := 0.91 + 0.23 * rng.randf()
        var tone := Color(0.79 + 0.20 * t, 0.84 + 0.12 * t, 0.71 + 0.15 * t)
        if variant == 1:
            tone *= Color(0.73, 0.81, 1.03)
        elif variant == 2:
            tone *= Color(1.0, 0.91, 0.73)
        var r := 0.105 - 0.06 * t
        if lod == 0:
            var knee := start.lerp(elbow, 0.45) - radial * 0.16 + Vector3.UP * 0.10
            wood.limb([start, knee, elbow, fork, hub], [r, r * 0.81, r * 0.7, 0.038, 0.024], 7, trunk_color)
        elif lod == 1:
            wood.limb([start, elbow, hub], [r, r * 0.73, 0.025], 5, trunk_color)
        else:
            wood.limb([start, hub], [r, 0.029], 3, trunk_color)
            for m in 2:
                greens.spray(hub, azimuth + 1.53 * m, 0.23 - 0.46 * m, Vector2(3.46, 3.41) * size, 3, tone, crown)

        # Lateral shoots break up the lower profile beyond the main crown.
        var droop := fork + side * sin(azimuth + 0.3) * 1.29 + radial * 0.2
        droop.y = maxf(3.14, fork.y - 0.29 - 0.42 * absf(sin(azimuth)))
        if lod == 0:
            var joint := elbow.lerp(droop, 0.63) + Vector3.UP * 0.28
            wood.limb([elbow, joint, droop], [0.042, 0.028, 0.012], 4, trunk_color)
            greens.spray(droop, azimuth + 0.8, 0.54, Vector2(1.72, 1.67), 1, tone * 0.77, crown)
            greens.spray(droop, azimuth - 0.6, -0.63, Vector2(1.69, 1.40), 2, tone * 0.90, crown)
        elif lod == 1:
            greens.spray(droop, azimuth, -0.3, Vector2(1.74, 1.91), 3, tone * 0.82, crown)

        for k in 3:
            var anchor := hub + side * (float(k - 1) * 0.72) + radial * rng.randf_range(-0.36, 0.43)
            anchor.y += rng.randf_range(-0.34, 0.39)
            if lod == 0:
                wood.limb([fork, anchor], [0.032, 0.013], 4, trunk_color)
            for j in 5:
                var angle := azimuth + rng.randf_range(-1.12, 1.15) + 1.61 * j
                var tilt := rng.randf_range(-0.96, 0.96)
                var step := rng.randf_range(-0.42, 0.42)
                var p := anchor + radial * rng.randf_range(-0.45, 0.53) + side * step
                p.y += rng.randf_range(-0.28, 0.64)
                var hue := rng.randf_range(0.74, 1.11)
                var scale := rng.randf_range(0.90, 1.13) * size
                var tile := (i + j + k + variant) % 3
                if lod == 0:
                    greens.spray(p, angle, tilt, Vector2(1.78, 1.86) * scale, tile, tone * hue, crown)
                elif lod == 1 and j < 2:
                    greens.spray(p, angle, tilt * 0.75, Vector2(2.43, 2.36) * scale, 2 + j, tone * hue, crown)
    wood.finish(tree, bark)
    greens.finish(tree, leaves)
    return tree

# Only numeric coordinates: a missing value or a label must not silently
# cast to the origin. Both ints and JSON floats are valid.
static func _coordinates(value: Variant, count: int) -> bool:
    if not value is Array or value.size() != count:
        return false
    for n in value:
        if not (n is float or n is int) or not is_finite(n):
            return false
    return true

## Pass the district sidecar itself, not the provenance-free "trees" list.
## Both cropping and the initial camera buffer affect display only. Never
## remove a mapped trunk for compositional reasons.
## Pass false for mapped points only. Estimated landscaping is illustrative.
static func add_to(
    parent: Node3D,
    context: Dictionary,
    include_estimates := true,
    directory := "res://assets/trees"
) -> Node3D:
    var sites: Variant = context.get("tree_sites", [])
    if not sites is Array:
        push_error("Expected the district tree_sites array")
        return null
    var bounds: Variant = context.get("bounds")
    var crop := _coordinates(bounds, 4)
    var eye: Variant = context.get("camera")
    var camera := Vector2.INF
    if _coordinates(eye, 3):
        camera = Vector2(eye[0], eye[2])

    var bark := StandardMaterial3D.new()
    bark.albedo_texture = _read(directory, "bark_albedo.png")
    bark.normal_texture = _read(directory, "bark_normal.png", true)
    var atlas := _read(directory, "foliage.png")
    if bark.albedo_texture == null or bark.normal_texture == null or atlas == null:
        push_error("Street-tree textures are incomplete: " + directory)
        return null
    bark.normal_enabled = true
    bark.normal_scale = 0.84
    bark.vertex_color_use_as_albedo = true
    bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    bark.roughness = 0.89
    var foliage := ShaderMaterial.new()
    foliage.shader = LEAVES
    foliage.set_shader_parameter("foliage", atlas)
    var models: Array[ArrayMesh] = []
    for variant in VARIANTS:
        var common_bounds := AABB()
        for level in LEVELS:
            var model := _model(variant, level, bark, foliage)
            common_bounds = common_bounds.merge(model.get_aabb())
            models.append(model)
        # Range visibility is measured from the AABB centre. One shared
        # box per habit avoids small double draws or gaps at LOD cutovers.
        for level in LEVELS:
            models[LEVELS * variant + level].custom_aabb = common_bounds.grow(0.08)

    var grove := Node3D.new()
    grove.name = "StreetTrees"
    var mapped := 0
    var estimated := 0
    var outside := 0
    var buffered := 0
    var disks := PackedVector3Array()
    for site in sites:
        if not site is Dictionary:
            continue
        var point: Variant = site.get("at")
        var provenance: Variant = site.get("placement")
        if not _coordinates(point, 2):
            continue
        if provenance != "mapped_point" and not (include_estimates and provenance == "estimated_landscaping"):
            continue
        var ground := Vector2(point[0], point[1])
        if not ground.is_finite():
            continue
        if crop and (ground.x < bounds[0] - CANOPY_MARGIN or ground.x > bounds[2] + CANOPY_MARGIN
                or ground.y < bounds[1] - CANOPY_MARGIN or ground.y > bounds[3] + CANOPY_MARGIN):
            outside += 1
            continue
        if provenance == "estimated_landscaping" and ground.distance_to(camera) < ARRIVAL_BUFFER:
            buffered += 1
            continue
        var location := Vector3(ground.x, -0.035, ground.y)
        var variation := RandomNumberGenerator.new()
        variation.seed = roundi(location.x * 100.0) * 12197 + roundi(location.z * 100.0) * 3307
        var variant := variation.randi_range(0, VARIANTS - 1)
        var rotation := variation.randf() * TAU
        var scale := variation.randf_range(0.87, 1.17)
        for level in LEVELS:
            var instance := MeshInstance3D.new()
            instance.mesh = models[LEVELS * variant + level]
            instance.custom_aabb = (instance.mesh as ArrayMesh).custom_aabb
            instance.position = location
            instance.rotation.y = rotation
            instance.scale = Vector3.ONE * scale
            instance.visibility_range_begin = RANGES[level]
            instance.visibility_range_end = RANGES[level + 1]
            instance.extra_cull_margin = 0.1
            if level == LEVELS - 1:
                instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            grove.add_child(instance)
        disks.append(Vector3(ground.x, ground.y, 0.245 * scale))
        if provenance == "mapped_point":
            mapped += 1
        else:
            estimated += 1
    grove.set_meta("mapped_count", mapped)
    grove.set_meta("estimated_count", estimated)
    grove.set_meta("outside_count", outside)
    grove.set_meta("buffered_count", buffered)
    # Optional collision input (X, Z, radius) for the caller, once per trunk.
    grove.set_meta("trunk_disks", disks)
    parent.add_child(grove)
    return grove
