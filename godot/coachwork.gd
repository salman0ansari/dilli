extends RefCounted
## Small indexed surface builder for parked, noninteractive vehicles.
## Coordinates are metres, +Y up, +Z toward the grille. UV.x is an integer
## material selector; linear RGB and a shared shader keep one draw per car.

enum Finish { MATTE, PAINT, GLASS, ALLOY, LENS, SEAM, RUBBER, CHROME, HEADLAMP, TAILLAMP, VENT, PLATE, TYRE }

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var kinds := PackedVector2Array()
var uvs := PackedVector2Array()
var indices := PackedInt32Array()

func vertex(p: Vector3, n: Vector3, kind: int, color: Color, uv := Vector2.ZERO) -> void:
    points.append(p)
    normals.append(n)
    colors.append(color)
    kinds.append(Vector2(kind, 0.0))
    uvs.append(uv)

func triangle(i: int, j: int, k: int) -> void:
    indices.append(i)
    indices.append(j)
    indices.append(k)

# Godot uses clockwise front faces. Keep the geometric winding consistent
# with visual normals, even for mirrored sides and reverse sweeps.
func cell(i: int, stride: int, direct: bool) -> void:
    if direct:
        triangle(i, i + stride, i + 1)
        triangle(i + 1, i + stride, i + stride + 1)
    else:
        triangle(i, i + 1, i + stride)
        triangle(i + 1, i + stride + 1, i + stride)

func surface(rows: Array, outside: Vector3, kind: int, pigment: Color) -> void:
    var color := pigment.srgb_to_linear()
    var base := points.size()
    var w: int = rows[0].size()
    var h := rows.size()
    var mid := Vector2i((w - 1) / 2, (h - 1) / 2)
    var a: Vector3 = rows[mid.y][mid.x]
    var across: Vector3 = rows[mid.y][mid.x + 1] - a
    var along: Vector3 = rows[mid.y + 1][mid.x] - a
    var direct := across.cross(along).dot(outside) > 0.0
    for y in h:
        for x in w:
            var u: Vector3 = rows[y][mini(x + 1, w - 1)] - rows[y][maxi(x - 1, 0)]
            var v: Vector3 = rows[mini(y + 1, h - 1)][x] - rows[maxi(y - 1, 0)][x]
            var n := u.cross(v).normalized()
            var uv := Vector2(float(x)/(w - 1), float(y)/(h - 1))
            vertex(rows[y][x], n if direct else -n, kind, color, uv)
            if y > 0 and x > 0:
                cell(base + (y - 1) * w + x - 1, w, direct)

func patch(columns: int, strips: int, fn: Callable, outside: Vector3, kind: int, tone: Color) -> void:
    var rows := []
    for j in strips + 1:
        var row := PackedVector3Array()
        for i in columns + 1:
            row.append(fn.call(float(i) / columns, float(j) / strips))
        rows.append(row)
    surface(rows, outside, kind, tone)

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outside: Vector3, kind: int, tone: Color) -> void:
    surface([[a, b], [d, c]], outside, kind, tone)

func disc(center: Vector3, normal: Vector3, radius: float, count: int, kind: int, pigment: Color) -> void:
    var color := pigment.srgb_to_linear()
    var id := points.size()
    var u := normal.cross(Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT).normalized()
    var v := normal.cross(u)
    vertex(center, normal, kind, color)
    for i in count:
        var a := TAU * float(i) / count
        vertex(center + radius * (u * cos(a) + v * sin(a)), normal, kind, color)
        triangle(id, id + (i + 1) % count + 1, id + i + 1)

func tube(path: Array, radius: float, count: int, kind: int, pigment: Color) -> void:
    var color := pigment.srgb_to_linear()
    var base := points.size()
    var radial := Vector3.ZERO
    for k in path.size():
        var from: Vector3 = path[maxi(k - 1, 0)]
        var to: Vector3 = path[mini(k + 1, path.size() - 1)]
        var axis := (to - from).normalized()
        if k == 0:
            radial = axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT)
        radial = radial.slide(axis).normalized()
        var turn := axis.cross(radial)
        for i in count + 1:
            var a := TAU * float(i) / count
            var n := radial * cos(a) + turn * sin(a)
            vertex(path[k] + radius * n, n, kind, color)
            if k > 0 and i > 0:
                cell(base + (k - 1) * (count + 1) + i - 1, count + 1, true)

# A rounded tyre or wheel rim. Each section pair is (lateral offset,
# radius). Move from the inside lip, over the tread and back to the hub.
func spin_x(
    center: Vector3, side: float, section: Array, count: int, kind: int, pigment: Color
) -> void:
    var color := pigment.srgb_to_linear()
    var base := points.size()
    for k in section.size():
        var section_point: Vector2 = section[k]
        var a: Vector2 = section[maxi(k - 1, 0)]
        var b: Vector2 = section[mini(k + 1, section.size() - 1)]
        var axis := (b - a).normalized()
        for i in count + 1:
            var step := TAU * float(i) / count
            var radial := Vector3(0.0, cos(step), sin(step))
            var p := center + radial * section_point.y + Vector3.RIGHT * side * section_point.x
            var n := radial * axis.x - Vector3.RIGHT * side * axis.y
            vertex(p, n, kind, color)
            if k > 0 and i > 0:
                cell(base + (k - 1) * (count + 1) + i - 1, count + 1, side > 0.0)

func finish(material: Material) -> ArrayMesh:
    var data := []
    data.resize(Mesh.ARRAY_MAX)
    data[Mesh.ARRAY_VERTEX] = points
    data[Mesh.ARRAY_NORMAL] = normals
    data[Mesh.ARRAY_COLOR] = colors
    data[Mesh.ARRAY_TEX_UV] = kinds
    data[Mesh.ARRAY_TEX_UV2] = uvs
    data[Mesh.ARRAY_INDEX] = indices
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
    mesh.surface_set_material(0, material)
    return mesh
