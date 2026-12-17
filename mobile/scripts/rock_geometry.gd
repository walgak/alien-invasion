extends RefCounted
## A seed makes one faceted silhouette. Successive splits clip the actual
## outline, carrying its material coordinates and earlier cut faces forward.

static func outline(radius: float, seed: int, volatile_ice: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var count := rng.randi_range(8, 13)
	var orientation := rng.randf_range(0.0, TAU)
	var slenderness := rng.randf_range(0.68, 0.87) if volatile_ice else rng.randf_range(0.72, 0.98)
	var amplitude := 0.16 if volatile_ice else 0.17
	var skew := rng.randf_range(-0.26, 0.26)
	var points := PackedVector2Array()
	for index in range(count):
		var angle := (float(index) + rng.randf_range(-0.22, 0.22)) * TAU / count
		var distance := rng.randf_range(1.0 - amplitude, 1.0 + amplitude)
		# Irregular chunks include broad faces, narrow tips and offset mass.
		var point := Vector2.from_angle(angle) * distance
		point.y *= slenderness
		point.x += point.y * skew + point.y * point.y * rng.randf_range(-0.25, 0.25)
		points.append(point.rotated(orientation))
	var polygon := Geometry2D.convex_hull(points)
	polygon.resize(polygon.size() - 1) # convex_hull repeats its first point.
	var center := centroid(polygon)
	var scale := radius / extent(polygon, center)
	for index in range(polygon.size()):
		polygon[index] = (polygon[index] - center) * scale
	return {"polygon": polygon, "cuts": [], "source_radius": radius, "seed": seed}

static func centroid(polygon: PackedVector2Array) -> Vector2:
	var weight := 0.0
	var center := Vector2.ZERO
	for index in range(polygon.size()):
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		var cross := a.cross(b)
		center += (a + b) * cross
		weight += cross
	return center / (3.0 * weight) if absf(weight) > 0.0001 else Vector2.ZERO

static func extent(polygon: PackedVector2Array, center: Vector2) -> float:
	var largest := 0.0
	for point in polygon:
		largest = maxf(largest, point.distance_squared_to(center))
	return maxf(0.001, sqrt(largest))

static func clip(polygon: PackedVector2Array, axis: Vector2, cut: float, sign_value: float) -> PackedVector2Array:
	var piece := PackedVector2Array()
	for index in range(polygon.size()):
		var a := polygon[index]
		var b := polygon[(index + 1) % polygon.size()]
		var da := axis.dot(a) - cut
		var db := axis.dot(b) - cut
		if da * sign_value >= 0.0:
			piece.append(a)
		if da * db < 0.0:
			piece.append(a.lerp(b, da / (da - db)))
	return piece

static func split(profile: Dictionary, axis: Vector2) -> Array[Dictionary]:
	var polygon: PackedVector2Array = profile.polygon
	var cut := axis.dot(centroid(polygon))
	var cuts: Array = profile.cuts.duplicate()
	cuts.append(Vector3(axis.x, axis.y, cut))
	var pieces: Array[Dictionary] = []
	for side in [-1.0, 1.0]:
		pieces.append({
			"polygon": clip(polygon, axis, cut, side),
			"cuts": cuts,
			"source_radius": profile.source_radius,
			"seed": profile.seed
		})
	return pieces

static func is_cut_face(a: Vector2, b: Vector2, cuts: Array) -> bool:
	for plane: Vector3 in cuts:
		var axis := Vector2(plane.x, plane.y)
		if absf(axis.dot(a) - plane.z) < 0.01 and absf(axis.dot(b) - plane.z) < 0.01:
			return true
	return false

static func make_mesh(profile: Dictionary) -> ArrayMesh:
	var polygon: PackedVector2Array = profile.polygon
	var center := centroid(polygon)
	var local_extent := extent(polygon, center)
	var source_radius: float = profile.source_radius
	var source_seed: int = profile.seed
	var rng := RandomNumberGenerator.new()
	rng.seed = source_seed
	var rim := PackedVector3Array()
	var interior := PackedVector3Array()
	for point in polygon:
		rim.append(Vector3(point.x, point.y, 0.0))
		var inset := point.lerp(center, rng.randf_range(0.22, 0.35))
		interior.append(Vector3(inset.x, inset.y, rng.randf_range(0.20, 0.35) * local_extent))
	var peak := Vector3(center.x, center.y, local_extent * 0.51)
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	for index in range(polygon.size()):
		var next := (index + 1) % polygon.size()
		var cut_face := is_cut_face(polygon[index], polygon[next], profile.cuts)
		var outer := rim[index]
		var outer_next := rim[next]
		var inner := interior[index]
		var inner_next := interior[next]
		for triangle: Array in [[outer, outer_next, inner_next], [outer, inner_next, inner], [inner, inner_next, peak]]:
			var normal: Vector3 = (triangle[1] - triangle[0]).cross(triangle[2] - triangle[0]).normalized()
			if normal.z < 0.0: normal = -normal
			var exposed: bool = cut_face and triangle[0] == outer
			var encoded := Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, float(exposed), 1.0)
			for point: Vector3 in triangle:
				var sample := Vector2(point.x, point.y)
				vertices.append(sample - center)
				uvs.append(sample / source_radius)
				colors.append(encoded)
		# Fade over a subpixel border instead of depending on viewport MSAA.
		var fringe := local_extent * 0.018
		var a := polygon[index]
		var b := polygon[next]
		var a_outer := a + (a - center).normalized() * fringe
		var b_outer := b + (b - center).normalized() * fringe
		for sample: Vector2 in [a, a_outer, b_outer, a, b_outer, b]:
			vertices.append(sample - center)
			uvs.append(sample / source_radius)
			colors.append(Color(0.5, 0.5, float(cut_face), 1.0 if sample == a or sample == b else 0.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh
