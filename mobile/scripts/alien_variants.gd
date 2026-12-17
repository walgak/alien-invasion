extends RefCounted
## Four additional scout airframes. Each armor plate is a closed bevelled
## volume. Dark sockets, metal faces and inlaid emitters share one mesh/draw.
const SIZE := 72.0
const COUNT := 5
const NAMES := ["Specter", "Rapier", "Manta", "Scarab", "Tern"]
const STEEL := Color("536474")
const PLATE := Color("7f909d")
const GRAPHITE := Color("293641")
const SEAM := Color("18232e")
const GLASS := Color("284856")
const EMITTER := Color(0.78, 0.88, 0.96, 0.25)
const GUN_PORTS := [Vector3.ZERO, Vector3(13, 14, 5), Vector3(18, 13, 5), Vector3(18, 20, 6), Vector3(19, 24, 6)]
const AFT_PORTS := [Vector3.ZERO, Vector3(0, -32, 5), Vector3(0, -23, 6), Vector3(0, -29, 5), Vector3(0, -28, 5)]
const JET_PORTS := [Vector3.ZERO, Vector3(9, -17, 4), Vector3(12, -20, 4), Vector3(15, -24, 5), Vector3(19, -29, 5)]

static func anchor_height(design: int, point: Vector2) -> float:
	for anchor: Vector3 in [GUN_PORTS[design], AFT_PORTS[design], JET_PORTS[design]]:
		if point.is_equal_approx(Vector2(anchor.x, anchor.y)) or point.is_equal_approx(Vector2(-anchor.x, anchor.y)):
			return anchor.z
	return 5.0

static func build(design: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match design:
		1: rapier(surface)
		2: manta(surface)
		3: scarab(surface)
		4: tern(surface)
	service_details(surface, design)
	# Give every hull the same luminous tells at its own fitted ports. The
	# signal palette remains independent of the model or the ability to fire.
	var jet: Vector3 = JET_PORTS[design]
	var gun: Vector3 = GUN_PORTS[design]
	var aft: Vector3 = AFT_PORTS[design]
	for side in [-1, 1]:
		fitting(surface, Vector2(jet.x * side, jet.y + 2.5), Vector2(4.2, 6.8), jet.z)
		fitting(surface, Vector2(gun.x * side, gun.y - 2.5), Vector2(3.4, 7.0), gun.z)
	fitting(surface, Vector2(aft.x, aft.y + 2.8), Vector2(3.8, 6.2), aft.z)
	surface.generate_normals()
	return surface.commit()

static func rapier(surface: SurfaceTool) -> void:
	# Narrow interceptor with swept mid-wings and a continuous spear nose.
	armor(surface, [0, -35, 8, -23, 12, 4, 8, 22, 0, 35, -8, 22, -12, 4, -8, -23], 8.0, -5.0, STEEL)
	for side in [-1, 1]:
		armor(surface, [7, -11, 17, -9, 32, -22, 28, -3, 15, 16, 7, 12], 3.0, -3.0, GRAPHITE, side)
		armor(surface, [9, -7, 18, -5, 28, -16, 24, -2, 14, 10, 9, 7], 4.5, 2.2, PLATE, side)
		armor(surface, [6, -18, 12, -18, 15, -10, 15, 11, 12, 16, 9, 10], 5.3, -3.0, STEEL, side)
		armor(surface, [10, -8, 13, -9, 13, 2, 11, 7], 5.7, 5.0, EMITTER, side)
	armor(surface, [0, -25, 4, -12, 5, 16, 0, 31, -5, 16, -4, -12], 10.0, 6.0, PLATE)
	armor(surface, [0, -12, 3.5, -5, 3.8, 7, 0, 15, -3.8, 7, -3.5, -5], 11.0, 9.5, GLASS)
	armor(surface, [0, 16, 1.3, 20, 0, 28, -1.3, 20], 10.6, 9.8, EMITTER)

static func manta(surface: SurfaceTool) -> void:
	# Low, crescent delta with broad wing tips leading the recessed center.
	armor(surface, [0, -26, 15, -24, 25, -16, 35, 12, 31, 24, 17, 15, 0, 24, -17, 15, -31, 24, -35, 12, -25, -16, -15, -24], 5.5, -6.0, GRAPHITE)
	for side in [-1, 1]:
		armor(surface, [9, -20, 16, -19, 24, -12, 33, 14, 29, 19, 18, 11, 11, 2], 6.7, 3.7, PLATE, side)
		armor(surface, [12, -16, 17, -14, 27, 12, 25, 13, 14, -6], 7.1, 6.3, EMITTER, side)
		armor(surface, [9, -23, 15, -23, 17, -13, 14, -7, 10, -10], 5.1, -3.0, SEAM, side)
	armor(surface, [0, -25, 10, -18, 12, 2, 5, 18, 0, 24, -5, 18, -12, 2, -10, -18], 9.2, 2.0, STEEL)
	armor(surface, [0, -11, 6, -6, 7, 3, 0, 12, -7, 3, -6, -6], 10.1, 8.4, GLASS)
	armor(surface, [0, 14, 3, 16, 0, 22, -3, 16], 9.7, 8.4, EMITTER)

static func scarab(surface: SurfaceTool) -> void:
	# Armored abdomen with a scalloped carapace and two heavy pincer pods.
	armor(surface, [0, -32, 17, -28, 27, -17, 30, -3, 25, 12, 14, 22, 0, 27, -14, 22, -25, 12, -30, -3, -27, -17, -17, -28], 7.0, -8.0, GRAPHITE)
	for side in [-1, 1]:
		armor(surface, [5, -29, 17, -25, 26, -15, 27, -7, 17, -7, 6, -13], 10.0, 3.0, STEEL, side)
		armor(surface, [6, -11, 18, -5, 27, -6, 25, 4, 18, 8, 7, 3], 11.0, 4.0, PLATE, side)
		armor(surface, [7, 5, 17, 9, 24, 6, 21, 14, 14, 19, 6, 13], 10.0, 4.0, STEEL, side)
		armor(surface, [18, 5, 27, 7, 25, 19, 19, 25, 16, 21, 17, 13], 7.0, -4.0, GRAPHITE, side)
		armor(surface, [14, -1, 24, 0, 23, 2, 15, 2], 11.5, 10.5, EMITTER, side)
	armor(surface, [0, -29, 4, -20, 5, 12, 0, 26, -5, 12, -4, -20], 9.5, 5.0, SEAM)
	armor(surface, [0, -8, 4.5, -3, 5.0, 9, 0, 17, -5, 9, -4.5, -3], 11.7, 8.6, GLASS)
	armor(surface, [0, 17, 2, 20, 0, 24, -2, 20], 10.0, 8.3, EMITTER)

static func tern(surface: SurfaceTool) -> void:
	# Two long parallel nacelles. The forward gap remains open below the
	# armored bridge, an unmistakable catamaran silhouette in formation.
	armor(surface, [0, -30, 10, -26, 13, -14, 10, 1, 0, 9, -10, 1, -13, -14, -10, -26], 8.0, -5.0, STEEL)
	armor(surface, [-24, -16, -14, -23, 14, -23, 24, -16, 24, -8, -24, -8], 3.0, -4.0, GRAPHITE)
	for side in [-1, 1]:
		armor(surface, [13, -30, 24, -29, 29, -20, 28, 12, 22, 33, 16, 27, 12, 10, 12, -20], 6.8, -6.0, STEEL, side)
		armor(surface, [15, -22, 22, -25, 25, -16, 24, 11, 21, 26, 17, 19, 15, 7], 8.5, 4.8, PLATE, side)
		armor(surface, [18, -20, 20.5, -19, 20, 12, 19, 18, 17.6, 10], 9.1, 8.2, SEAM, side)
		armor(surface, [19, -17, 20, -16, 19.5, 8, 18.8, 11, 18.3, 6], 9.4, 8.8, EMITTER, side)
	armor(surface, [0, -18, 6, -14, 6, -5, 0, 3, -6, -5, -6, -14], 10.0, 7.6, GLASS)
	armor(surface, [-8, -22, -5, -22, -4, -18, -7, -18], 8.8, 7.7, EMITTER)
	armor(surface, [8, -22, 5, -22, 4, -18, 7, -18], 8.8, 7.7, EMITTER)

static func fitting(surface: SurfaceTool, center: Vector2, size: Vector2, height: float) -> void:
	var r := Rect2(center - size * 0.5, size)
	armor(surface, [r.position.x, r.position.y, r.end.x, r.position.y, r.end.x, r.end.y, r.position.x, r.end.y], height + 0.8, height - 1.3, SEAM)
	var inset := r.grow(-0.75)
	armor(surface, [inset.position.x, inset.position.y, inset.end.x, inset.position.y, inset.end.x, inset.end.y, inset.position.x, inset.end.y], height + 1.0, height + 0.45, EMITTER)

## Recessed service ribs, overlapping armor leaves and silver fasteners give
## each hull fine relief without new materials, nodes or draw calls.
static func service_details(surface: SurfaceTool, design: int) -> void:
	for side in [-1, 1]:
		match design:
			1:
				armor(surface,[2.2,-22,5.1,-16,5.5,-6,3.5,-2,2.2,-7],10.4,9.9,GRAPHITE,side)
				armor(surface,[2.5,1,4.4,6,3.0,16,1.3,20,1.6,9],10.5,9.9,STEEL,side)
				for row in range(3):
					var y := -13.0+float(row)*5.0
					armor(surface,[9.5,y,12.9,y+0.3,13.6,y+2.6,10.4,y+2.2],5.65,5.1,GRAPHITE,side)
				armor(surface,[16,-3,25,-12,24,-7,18,0],4.9,4.5,STEEL,side)
			2:
				for row in range(3):
					var y := -12.0+float(row)*6.0
					var x := 17.0+float(row)*2.2
					armor(surface,[x,y,x+3.0,y+1,x+4.8,y+6,x+2,y+4],7.3,6.7,GRAPHITE,side)
				armor(surface,[3,-22,8,-17,9,-10,6,-7,3,-12],9.7,9.0,PLATE,side)
				armor(surface,[4,10,7,9,6,13,2,19],9.7,9.1,GRAPHITE,side)
			3:
				armor(surface,[6,-26,14,-23,20,-17,18,-15,10,-20,6,-20],10.5,10.0,PLATE,side)
				armor(surface,[10,-5,17,-2,24,-3,23,0,17,1,11,-1],11.4,11.0,STEEL,side)
				for row in range(3):
					var y := 9.0+float(row)*3.0
					armor(surface,[18,y,22,y-1,21,y+0.6,18,y+1.4],7.7,7.1,STEEL,side)
				armor(surface,[1.4,-21,3,-17,3.2,-12,1.3,-9],10.0,9.5,PLATE,side)
			4:
				for row in range(4):
					var y := -17.0+float(row)*9.0
					armor(surface,[15.8,y,18,y+0.8,18.1,y+2,16.1,y+1.4],8.95,8.5,GRAPHITE,side)
					armor(surface,[21.3,y+0.2,24.1,y-0.6,23.8,y+1.4,21.1,y+2.4],8.95,8.5,GRAPHITE,side)
				armor(surface,[3,-27,7,-24,8,-21,4,-22],8.4,8.0,PLATE,side)
				armor(surface,[2,0,6,-2,4,2,1,5],8.4,8.0,GRAPHITE,side)
		var gun: Vector3 = GUN_PORTS[design]
		var fastener := Vector2(gun.x*side,gun.y-7.0)
		armor(surface,[fastener.x-0.65,fastener.y-0.65,fastener.x+0.65,fastener.y-0.65,fastener.x+0.65,fastener.y+0.65,fastener.x-0.65,fastener.y+0.65],gun.z+1.3,gun.z+0.7,PLATE)

static func armor(surface: SurfaceTool, outline: Array, top: float, bottom: float, paint: Color, side: int = 1) -> void:
	var contour := PackedVector2Array()
	var center := Vector2.ZERO
	for index in range(0, outline.size(), 2):
		var point := Vector2(float(outline[index]) * side, outline[index + 1])
		center += point
		contour.append(point)
	center /= contour.size()
	var signed_area := 0.0
	for index in range(contour.size()):
		signed_area += contour[index].cross(contour[(index + 1) % contour.size()])
	if signed_area < 0.0:
		contour.reverse()
	var indices := Geometry2D.triangulate_polygon(contour)
	var crown := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var keel := PackedVector3Array()
	var bevel := minf((top - bottom) * 0.42, 3.1)
	for p in contour:
		crown.append(vertex(p.lerp(center, 0.16), top))
		shoulder.append(vertex(p, top - bevel))
		keel.append(vertex(p.lerp(center, 0.08), bottom))
	for index in range(0, indices.size(), 3):
		var a := indices[index]
		var b := indices[index + 1]
		var c := indices[index + 2]
		triangle(surface, crown[a], crown[b], crown[c], paint)
		triangle(surface, keel[a], keel[c], keel[b], paint.darkened(0.43))
	for index in range(contour.size()):
		var next := (index + 1) % contour.size()
		triangle(surface, crown[index], shoulder[index], shoulder[next], paint.lightened(0.12))
		triangle(surface, crown[index], shoulder[next], crown[next], paint.lightened(0.12))
		triangle(surface, shoulder[index], keel[index], keel[next], paint.darkened(0.24))
		triangle(surface, shoulder[index], keel[next], shoulder[next], paint.darkened(0.24))

static func vertex(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, -point.y, height)

static func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, paint: Color) -> void:
	for p in [a, b, c]:
		surface.set_color(paint)
		surface.set_uv(Vector2(p.x, -p.y) / SIZE + Vector2.ONE * 0.5)
		surface.add_vertex(p)
