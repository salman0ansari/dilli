extends RefCounted
## Shared metre-scale UVs and hard edges for both Palika exteriors.

func _quad(batch: SurfaceTool, tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var u := a.direction_to(b)
	var n := u.cross(d - a).normalized()
	var v := u.cross(n)
	batch.set_normal(n)
	batch.set_tangent(Plane(u, -1.0))
	batch.set_color(tint.srgb_to_linear())
	for p: Vector3 in [a, c, b, a, d, c]:
		batch.set_uv(Vector2(p.dot(u), p.dot(v)) / 2.4)
		batch.add_vertex(p)

func _box(batch: SurfaceTool, tint: Color, at: Vector3, size: Vector3, basis := Basis.IDENTITY) -> void:
	for i in 3:
		var n := basis[i] * size[i] * 0.5
		var u := basis[(i+1)%3] * size[(i+1)%3] * 0.5
		var v := basis[(i+2)%3] * size[(i+2)%3] * 0.5
		for s: float in [-1.0, 1.0]:
			var p := at + n * s
			_quad(batch, tint, p-u*s-v, p+u*s-v, p+u*s+v, p-u*s+v)
