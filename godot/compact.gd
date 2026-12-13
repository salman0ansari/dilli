extends RefCounted
## Two illustrative Indian street compacts. The exterior shape is drawn from
## measured-in-metres curves here, not copied from an existing vehicle model.

const Coachwork := preload("coachwork.gd")
const F := Coachwork.Finish
const PAINT := Color.WHITE
const GASKET := Color("181b1d")
const VINYL := Color("282c30")
const LIP := Color("b8bfc2")
const TIRE := Color("212225")
const SIDE_Z := 1.719
const COWL := 0.91
const AXLE := 1.204
const ARCH := 0.366
const WHEEL := 0.311
const SILL := 0.164

var out := Coachwork.new()
var lod: int
var tall: bool
var across: int
var arch_steps: int

func build(style: int, detail: int, material: Material) -> ArrayMesh:
    tall = style == 1
    lod = detail
    across = [14, 8, 4][lod]
    arch_steps = [14, 8, 5][lod]
    shell()
    greenhouse()
    fascias()
    for side: float in [-1.0, 1.0]:
        flanks(side)
        for axle in [-AXLE, AXLE]:
            wheel(side, axle)
    return out.finish(material)

func belt(z: float) -> float:
    var slope := 0.929 - 0.044 * z + 0.012 * cos(z * 1.5)
    return slope + (0.045 if tall else 0.0) - 0.079 * smoothstep(0.89, 1.93, z)

func width(z: float, y: float) -> float:
    var ratio := clampf((y - SILL) / (belt(z) - SILL), 0.0, 1.0)
    var crown := sin(PI * ratio)
    var side_taper := 0.036 * pow(absf(z) / SIDE_Z, 4.0)
    var dip := 0.006 * exp(-pow((ratio - 0.46) * 8.0, 2.0))
    var fender := 0.015 * exp(-pow((absf(z) - AXLE) * 3.3, 2.0))
    return 0.827 + 0.033 * crown - 0.031 * pow(ratio, 5.0) - side_taper - dip + fender

func side_at(side: float, z: float, y: float) -> Vector3:
    return Vector3(side * width(z, y), y, z)

func endpoint(direction: float, u: float, v: float) -> Vector3:
    var t := 2.0 * u - 1.0
    var z := direction * SIDE_Z
    var y := lerpf(SILL, belt(z), v)
    var bulge := 0.132 + 0.072 * sin(v * PI) - 0.052 * pow(v, 4.0)
    if direction < 0.0:
        bulge = 0.153 + 0.060 * sin(v * PI)
    var pt := side_at(t, z, y)
    pt.x += 0.121 * t * (1.0 - pow(t, 4.0)) * sin(PI * v)
    pt.y += 0.064 * (1.0 - t * t) * v * v
    pt.z += direction * bulge * (1.0 - pow(t, 4.0))
    return pt

func posts() -> Array:
    var path := [Vector2(-SIDE_Z, SILL)]
    for axle in [-AXLE, AXLE]:
        path.append(Vector2(axle - ARCH - 0.014, SILL))
        for i in arch_steps + 1:
            var angle := PI * float(i) / arch_steps
            path.append(Vector2(axle - ARCH * cos(angle), WHEEL + ARCH * sin(angle)))
        path.append(Vector2(axle + ARCH + 0.014, SILL))
        if axle < 0:
            path.append(Vector2(-0.38, SILL))
            path.append(Vector2(0.34, SILL))
    path.append(Vector2(SIDE_Z, SILL))
    return path

func shell() -> void:
    var stations := posts()
    var heights: Array = [0.0, 0.11, 0.28, 0.59, 0.85, 1.0]
    if lod == 1:
        heights = [0.0, 0.54, 0.84, 1.0]
    if lod == 2:
        heights = [0.0, 0.59, 1.0]
    for side: float in [-1.0, 1.0]:
        var rows := []
        var edge := PackedVector3Array()
        var inside := PackedVector3Array()
        for mark: Vector2 in stations:
            var row := PackedVector3Array()
            for t in heights:
                var y := lerpf(mark.y, belt(mark.x), t)
                row.append(side_at(side, mark.x, y))
            # A slight return flange at the waist closes silhouette joins
            # with glass and sheetmetal that use different subdivision.
            row.append(row[-1] + Vector3(-side * 0.027, 0.006, 0.0))
            rows.append(row)
            edge.append(row[0])
            inside.append(Vector3(side * 0.589, mark.y + 0.01, mark.x))
        out.surface(rows, Vector3.RIGHT * side, F.PAINT, PAINT)
        out.surface([edge, inside], Vector3.DOWN, F.RUBBER, VINYL)
        out.face(
            Vector3(0.59 * side, SILL, -SIDE_Z), Vector3(0.59 * side, SILL, SIDE_Z),
            Vector3(0.59 * side, 0.748, SIDE_Z), Vector3(0.59 * side, 0.748, -SIDE_Z),
            Vector3.RIGHT * side, F.MATTE, GASKET
        )
        if lod == 0:
            for axle in [-AXLE, AXLE]:
                var lip := []
                for mark: Vector2 in stations:
                    if absf(mark.x - axle) < ARCH + 0.002:
                        lip.append(side_at(side, mark.x, mark.y))
                if tall:
                    out.tube(lip, 0.025, 5, F.RUBBER, VINYL)
                else:
                    out.tube(lip, 0.012, 4, F.PAINT, Color("e7e4df"))
    for direction: float in [-1.0, 1.0]:
        var fn := func(u: float, v: float) -> Vector3: return endpoint(direction, u, v)
        out.patch(across, [6, 4, 3][lod], fn, Vector3.BACK * direction, F.PAINT, PAINT)
    out.face(
        Vector3(-0.59, 0.165, -SIDE_Z), Vector3(-0.59, 0.165, SIDE_Z),
        Vector3(0.59, 0.165, SIDE_Z), Vector3(0.59, 0.165, -SIDE_Z),
        Vector3.DOWN, F.MATTE, GASKET
    )
    out.patch(across, [7, 4, 2][lod], hood, Vector3.UP, F.PAINT, PAINT)
    if lod == 0:
        for side: float in [-1.0, 1.0]:
            var seam := []
            for i in 8:
                var u := 0.5 + side * (0.441 + 0.043 * float(i) / 7)
                seam.append(hood(u, float(i) / 7) + Vector3.UP * 0.002)
            out.tube(seam, 0.0041, 4, F.SEAM, Color("564f4a"))

func cabin_side(side: float, u: float, v: float) -> Vector3:
    var rear := lerpf(-SIDE_Z, -1.465 if tall else -1.326, v)
    var front := lerpf(COWL, 0.31 if tall else 0.205, v)
    var z := lerpf(rear, front, u)
    var roof_y := 1.470 + (0.132 if tall else 0.0) - 0.069 * pow(z + 0.61, 2.0)
    var roof_x := 0.646 + (0.033 if tall else 0.0) - 0.022 * pow(z + 0.52, 2.0)
    var x := lerpf(width(z, belt(z)), roof_x, v) + 0.019 * sin(PI * v)
    return Vector3(side * x, lerpf(belt(z), roof_y, v), z)

func screen(direction: float, u: float, v: float) -> Vector3:
    var t := 2.0 * u - 1.0
    var edge := cabin_side(t, 0.0 if direction < 0.0 else 1.0, v)
    var span := lerpf(0.153 if direction < 0.0 else 0.084, 0.047, v)
    edge.z += direction * span * (1.0 - pow(t, 4.0))
    edge.y += 0.064 * (1.0 - t * t)
    return edge

func roof(u: float, v: float) -> Vector3:
    var a := screen(-1.0, u, 1.0)
    var b := screen(1.0, u, 1.0)
    var p := cabin_side(2.0 * u - 1.0, v, 1.0)
    p.z = lerpf(a.z, b.z, v)
    p.y += 0.064 * (1.0 - pow(2.0 * u - 1.0, 2.0))
    return p

func hood(u: float, v: float) -> Vector3:
    var a := screen(1.0, u, 0.0)
    var b := endpoint(1.0, u, 1.0)
    var z := lerpf(COWL, SIDE_Z, v)
    var t := absf(2.0 * u - 1.0)
    var p := side_at(2.0 * u - 1.0, z, belt(z))
    p.z = lerpf(a.z, b.z, v)
    p.y += (0.064 + 0.031 * sin(PI * v)) * (1.0 - t * t)
    # Pressed hood shoulders, fading to a rounded nose.
    p.y += 0.021 * exp(-pow((t - 0.71) * 7.0, 2.0)) * sin(PI * v)
    return p

func panel(
    fn: Callable, outside: Vector3, rect: Rect2, x: int, y: int, kind: int, shade: Color
) -> void:
    var sub := func(u: float, v: float) -> Vector3:
        var uv := rect.position + rect.size * Vector2(u, v)
        return fn.call(uv.x, uv.y)
    out.patch(x, y, sub, outside, kind, shade)

func greenhouse() -> void:
    out.patch(across, [8, 5, 2][lod], roof, Vector3.UP, F.PAINT, PAINT)
    for direction: float in [-1.0, 1.0]:
        var fn := func(u: float, v: float) -> Vector3: return screen(direction, u, v)
        var outside := (Vector3.BACK * direction + Vector3.UP * 0.53).normalized()
        var x := 0.045 if direction > 0.0 else 0.074
        var h := 0.063 if direction > 0.0 else 0.113
        var strips: int = [5, 3, 1][lod]
        panel(fn, outside, Rect2(0, 0, x, 1), 1, strips, F.PAINT, PAINT)
        panel(fn, outside, Rect2(1 - x, 0, x, 1), 1, strips, F.PAINT, PAINT)
        panel(fn, outside, Rect2(x, 0, 1 - 2*x, h), across, 1, F.MATTE, VINYL)
        panel(fn, outside, Rect2(x, 1 - h, 1 - 2*x, h), across, 1, F.PAINT, PAINT)
        panel(fn, outside, Rect2(x, h, 1 - 2*x, 1 - 2*h), across, strips, F.GLASS, Color.WHITE)
    for side: float in [-1.0, 1.0]:
        var exterior := Vector3.RIGHT * side
        var fn := func(u: float, v: float) -> Vector3: return cabin_side(side, u, v)
        var strips: int = [5, 3, 1][lod]
        panel(fn, exterior, Rect2(0, 0, 1, 0.063), across, 1, F.PAINT, PAINT)
        panel(fn, exterior, Rect2(0, 0.919, 1, 0.081), across, 1, F.PAINT, PAINT)
        # Keep the B pillar upright rather than shearing it with the glass.
        for i in 5:
            var cell := func(u: float, v: float) -> Vector3:
                var h := lerpf(0.063, 0.919, v)
                var back := cabin_side(side, 0.0, h)
                var nose := cabin_side(side, 1.0, h)
                var b := inverse_lerp(back.z, nose.z, -0.187 - 0.061 * h)
                var left := 0.115 + 0.053 * pow(1.0 - v, 3.0)
                var right := 0.944 - 0.027 * pow(v, 3.0)
                var cuts := [0.0, left, b - 0.024, b + 0.024, right, 1.0]
                return cabin_side(side, lerpf(cuts[i], cuts[i + 1], u), h)
            var kind := F.PAINT
            var tone := PAINT
            if i == 1 or i == 3:
                kind = F.GLASS
            elif i == 2:
                kind = F.MATTE
                tone = GASKET
            out.patch(maxi(1, across / 2) if kind == F.GLASS else 2, strips, cell, exterior, kind, tone)

func wheel(side: float, axle: float) -> void:
    var center := Vector3(0.739 * side, WHEEL, axle)
    var count: int = [28, 12, 10][lod]
    var e := Vector3.RIGHT * side
    var tire := [
        Vector2(-0.096, 0.201), Vector2(-0.103, 0.267), Vector2(-0.095, 0.293),
        Vector2(-0.075, WHEEL), Vector2(0.075, WHEEL), Vector2(0.095, 0.293),
        Vector2(0.102, 0.260), Vector2(0.100, 0.229), Vector2(0.094, 0.204),
    ]
    if lod > 0:
        tire = [
            Vector2(-0.084, WHEEL * 0.94), Vector2(0.07, WHEEL),
            Vector2(0.099, 0.282), Vector2(0.096, 0.203)
        ]
    out.spin_x(center, side, tire, count, F.TYRE, TIRE)
    out.disc(center + e * 0.065, e, 0.209, count, F.MATTE, Color("161819"))
    if lod == 2:
        out.disc(center + e * 0.089, e, 0.173, count, F.ALLOY, Color("919597"))
        return
    var lip := [
        Vector2(0.088, 0.219), Vector2(0.102, 0.211),
        Vector2(0.101, 0.197), Vector2(0.082, 0.183)
    ]
    out.spin_x(center, side, lip, count, F.ALLOY, LIP)
    if lod == 0:
        out.disc(center + e * 0.07, e, 0.154, 20, F.ALLOY, Color("494442"))
        out.disc(center + e * 0.073, e, 0.111, 18, F.MATTE, Color("212425"))
    var spokes := 6 if tall else 5
    for i in spokes:
        var angle := TAU * float(i) / spokes + 0.29
        var a := Vector3(0, cos(angle), sin(angle))
        var b := Vector3(0, -sin(angle), cos(angle))
        var root := center + e * 0.096 + a * 0.042
        var rim := center + e * 0.10 + a * 0.197
        if lod == 0:
            # Paired vanes with a folded ridge rather than painted spokes.
            var fork := 0.036 if tall else 0.052
            for leg: float in [-1.0, 1.0]:
                var top := rim + b * (leg * fork - 0.011)
                var bottom := root + b * leg * 0.012
                out.surface([
                    [bottom - b * 0.013, bottom + e * 0.006, bottom + b * 0.013],
                    [top - b * 0.013, top + e * 0.009, top + b * 0.013],
                ], e, F.ALLOY, Color("c2c5c6"))
        else:
            out.face(root - b * 0.021, root + b * 0.021, rim + b * 0.016, rim - b * 0.036, e, F.ALLOY, LIP)
    out.disc(center + e * 0.103, e, 0.064, count / 2, F.ALLOY, Color("919598"))
    if lod == 0:
        out.disc(center + e * 0.106, e, 0.032, 14, F.CHROME, LIP)
        out.disc(center + e * 0.107, e, 0.024, 12, F.MATTE, VINYL)
        for j in 5:
            var angle := TAU * float(j) / 5.0 + 0.16
            var pin := center + e * 0.106 + Vector3(0, cos(angle), sin(angle)) * 0.049
            out.disc(pin, e, 0.0098, 8, F.MATTE, GASKET)
            out.disc(pin + e * 0.002, e, 0.0052, 6, F.CHROME, LIP)

# Additional skin follows the bumper and rolls around each corner into the
# wing. 'across' is signed: +/-1 denotes the junction with the flank.
func fascia(direction: float, x: float, v: float, lift: float) -> Vector3:
    var side := signf(x)
    var a := absf(x)
    var point := endpoint(direction, x * 0.5 + 0.5, v)
    if a > 1.0:
        var z := direction * (SIDE_Z - (a - 1.0) * 0.77)
        point = side_at(side, z, lerpf(SILL, belt(z), v))
    var sweep := smoothstep(0.71, 1.046, a)
    point.x += side * lift * sweep
    point.z += direction * lift * (1.0 - sweep)
    return point

func applique(
    direction: float, low: Vector2, high: Vector2, v0: float, v1: float,
    lift: float, kind: int, color: Color, divisions := 6
) -> void:
    var fn := func(u: float, v: float) -> Vector3:
        var edges := low.lerp(high, v)
        return fascia(direction, lerpf(edges.x, edges.y, u), lerpf(v0, v1, v), lift)
    out.patch(maxi(2, divisions >> lod), 1, fn, Vector3.BACK * direction, kind, color)

func band(
    direction: float, span: float, bottom: float, top: float,
    lift: float, kind: int, color: Color
) -> void:
    var edges := Vector2(-span, span)
    applique(direction, edges, edges, bottom, top, lift, kind, color, 12)

func lamp(direction: float, side: float) -> void:
    var rear := direction < 0.0
    var begin := 0.48 if rear else 0.397
    var end := 1.165 if rear else 1.118
    var point := func(u: float, v: float, layer: float) -> Vector3:
        var width := lerpf(begin, end, u) + 0.044 * (v - 0.5) - 0.016 * sin(PI * u)
        var mid := lerpf(0.702, 0.848, u)
        var span := 0.126 * pow(maxf(0.0, sin(PI * u)), 0.57) + 0.031
        if rear:
            mid = lerpf(0.697, 0.826 if tall else 0.781, u)
            span = 0.117 * pow(maxf(0.0, sin(PI * u)), 0.56) + 0.055
        if tall and not rear:
            mid -= 0.044
            span *= 0.87
        return fascia(direction, side * width, mid + (2.0 * v - 1.0) * span, layer)
    var outside := Vector3(side * 0.44, 0.0, direction).normalized()
    var lens := func(u: float, v: float) -> Vector3:
        var lift := 0.017 + 0.013 * sin(PI * u) * sin(PI * v)
        return point.call(u, v, lift)
    var n: int = [16, 9, 5][lod]
    var strips: int = [4, 2, 1][lod]
    out.patch(n, strips, lens, outside, F.TAILLAMP if rear else F.HEADLAMP, PAINT)

func fascias() -> void:
    for direction: float in [-1.0, 1.0]:
        for side: float in [-1.0, 1.0]:
            lamp(direction, side)
        var depth := 0.16 if tall else 0.107
        band(direction, 0.934, 0.010, depth, 0.012, F.RUBBER, VINYL)
        # Plain plate blanks without text or real vehicle identifiers.
        var y := 0.375 if direction > 0.0 else 0.438
        band(direction, 0.312, y, y + 0.162, 0.051, F.MATTE, GASKET)
        band(direction, 0.292, y + 0.013, y + 0.148, 0.058, F.PLATE, Color("dbdcd5"))

    var lower := Vector2(-0.655, 0.655)
    var upper := Vector2(-0.474, 0.474)
    applique(1.0, lower, upper, 0.087, 0.465, 0.037, F.VENT, Color("17181a"), 12)
    band(1.0, 0.412, 0.570, 0.766, 0.033, F.VENT, GASKET)
    band(1.0, 0.42, 0.736, 0.770, 0.043, F.CHROME, LIP)
    band(-1.0, 0.281, 0.631, 0.659, 0.023, F.CHROME, LIP)
    if lod == 2:
        return
    var bars: int = 4 if lod == 0 else 2
    for i in bars:
        var h := float(i) / bars
        band(1.0, 0.608 - 0.143 * h, 0.142 + 0.237 * h, 0.166 + 0.237 * h, 0.045, F.MATTE, Color("373c3e"))
    band(1.0, 0.392, 0.641, 0.671, 0.045, F.CHROME, Color("8c9292"))
    band(-1.0, 0.864, 0.313, 0.325, 0.010, F.SEAM, Color("494844"))
    for side: float in [-1.0, 1.0]:
        var trim := Vector2(0.722, 0.888) * side
        var lip := Vector2(0.735, 0.864) * side
        applique(1.0, trim, lip, 0.177, 0.422, 0.022, F.MATTE, VINYL)
        applique(1.0, lip, lip, 0.258, 0.321, 0.027, F.LENS, Color("9dadaf"))
        applique(-1.0, lip, lip, 0.166, 0.216, 0.016, F.LENS, Color("b42924"))
    if lod > 0:
        return
    # Liftback hinges, high brake lens and the return around the recess.
    for side: float in [-1.0, 1.0]:
        var nodes := []
        for i in 10:
            var t := float(i) / 9.0
            var x := lerpf(0.669, 0.879, smoothstep(0.31, 0.83, t))
            nodes.append(fascia(-1.0, x * side, lerpf(0.312, 1.0, t), 0.006))
        out.tube(nodes, 0.0057, 4, F.SEAM, Color("514f4d"))
    var brake := []
    for i in 8:
        brake.append(screen(-1.0, lerpf(0.325, 0.675, float(i) / 7.0), 0.922))
    out.tube(brake, 0.014, 5, F.LENS, Color("991315"))
    for direction: float in [-1.0, 1.0]:
        var h := 0.123 if direction > 0.0 else 0.161
        for side: float in [-1.0, 1.0]:
            if direction < 0.0 and side < 0.0:
                continue
            var begin := 0.682 + 0.194 * side if direction > 0.0 else 0.24
            var end := begin - 0.397 if direction > 0.0 else 0.663
            var blade := []
            for j in 8:
                var t := float(j) / 7
                var p := screen(direction, lerpf(begin, end, t), h + t * 0.061)
                blade.append(p + Vector3(0.0, 0.008, direction * 0.012))
            out.tube(blade, 0.008, 4, F.MATTE, GASKET)
            var pivot := screen(direction, begin, 0.055)
            out.tube([pivot, blade[3]], 0.009, 4, F.MATTE, VINYL)

func flanks(side: float) -> void:
    var e := Vector3.RIGHT * side
    if lod == 2:
        return
    var strip := []
    var trim := []
    var steps := 14 if lod == 0 else 6
    for j in steps + 1:
        var u := float(j) / steps
        trim.append(cabin_side(side, u, 0.061) + e * 0.003)
        strip.append(side_at(side, lerpf(-0.8, 0.8, u), 0.183))
    out.tube(trim, 0.010, 4, F.CHROME, Color("b8b7b3"))
    out.tube(strip, 0.026 if tall else 0.014, 5, F.RUBBER, VINYL)
    var y := belt(0.65) + 0.083
    var base := Vector3(side * 0.747, y - 0.044, 0.656)
    var center := Vector3(side * 0.891, y, 0.645)
    out.tube([base, center], 0.031, 6, F.MATTE, GASKET)
    # Door mirror: rounded housing, dark neck and cool rear-facing glass.
    var mirror := func(u: float, v: float) -> Vector3:
        var a := lerpf(-1.0, 1.0, u)
        var b := lerpf(-1.0, 1.0, v)
        var p := center + Vector3(side * a * 0.101, b * 0.061, 0.0)
        p.y -= b * 0.020 * pow(a, 4.0) + 0.009 * a
        p.z += 0.087 * (1.0 - a * a) * (1.0 - b * b)
        return p
    var glass := func(u: float, v: float) -> Vector3:
        return mirror.call(u, v) * Vector3(1.0, 1.0, 0.0) + Vector3.BACK * center.z
    out.patch(6, 4 if lod == 0 else 2, mirror, Vector3.BACK, F.PAINT, PAINT)
    out.patch(6, 1, glass, Vector3.FORWARD, F.CHROME, Color("7c8388"))
    if lod > 0:
        return
    var center_seam := []
    var front_seam := []
    for i in 8:
        var f := float(i) / 7
        var a := -0.174 - 0.013 * f
        var b := 0.704 + 0.079 * f
        center_seam.append(side_at(side, a, lerpf(0.215, belt(a), f)))
        front_seam.append(side_at(side, b, lerpf(0.216, belt(b), f)))
    var rear_seam := [
        side_at(side, -0.788, 0.215), side_at(side, -0.815, 0.34),
        side_at(side, -0.906, 0.585), side_at(side, -1.086, 0.722),
        side_at(side, -1.224, 0.775), side_at(side, -1.26, belt(-1.26))
    ]
    for seam in [center_seam, front_seam, rear_seam]:
        out.tube(seam, 0.0052, 4, F.SEAM, Color("474646"))
    for z: float in [-1.019, -0.034]:
        var height := belt(z) - 0.106
        var p := side_at(side, z, height)
        var direction := Vector3.BACK
        var recess := [p - direction * 0.084, p + direction * 0.084]
        out.tube(recess, 0.024, 6, F.SEAM, Color("817974"))
        var grip := [
            p - direction * 0.081, p + e * 0.027 - direction * 0.056,
            p + e * 0.029 + direction * 0.049, p + direction * 0.081
        ]
        out.tube(grip, 0.014, 6, F.PAINT, PAINT)
    # A short upper recess follows the lower door edge.
    var recess := []
    for j in 8:
        var z := lerpf(-0.784, 0.702, float(j) / 7.0)
        recess.append(side_at(side, z, 0.215))
    out.tube(recess, 0.0047, 4, F.SEAM, Color("5e5f61"))
    if tall:
        var rail := []
        for i in 10:
            var t := float(i) / 9.0
            var p := roof(0.5 + 0.377 * side, lerpf(0.09, 0.91, t))
            p.y += 0.063 * smoothstep(0.0, 0.2, minf(t, 1.0 - t))
            rail.append(p)
        out.tube(rail, 0.027, 6, F.ALLOY, Color("494c4e"))
