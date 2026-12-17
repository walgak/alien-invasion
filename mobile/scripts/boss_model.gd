extends Node
## Rounded, closed armor follows the reference silhouette, including its gaps.
## The front keeps the artist's UV layout; side walls and a rear shell add depth.
const FRAME := 320.0
const GRID := 64
const RADIUS := 102.0
const SIZE := 272.0
const Finish = preload("res://shaders/boss_model.gdshader")
static var cached_meshes: Dictionary = {}
var kind := "black"
var core_only := false
var albedo: Texture2D
var viewport: SubViewport
var body: Node3D
var mesh: MeshInstance3D
var finish: ShaderMaterial
var frozen := false

func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(448,448)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAME
	camera.position.z = 360
	camera.near = 1
	camera.far = 600
	viewport.add_child(camera)
	body = Node3D.new()
	viewport.add_child(body)
	mesh = MeshInstance3D.new()
	var geometry_kind := "asteroid" if kind == "comet" else kind
	var cache_key := geometry_kind+"_core" if core_only else geometry_kind
	if not cached_meshes.has(cache_key): cached_meshes[cache_key] = build_mesh()
	mesh.mesh = cached_meshes[cache_key]
	finish = ShaderMaterial.new()
	finish.shader = Finish
	finish.set_shader_parameter("albedo",albedo)
	finish.set_shader_parameter("boss_kind",0 if kind=="black" else (1 if kind=="white" else (3 if kind=="comet" else 2)))
	mesh.material_override = finish
	body.add_child(mesh)

static func armor_point(uv: Vector2, front: bool = true) -> Vector3:
	var xy := (uv-Vector2.ONE*0.5)*SIZE
	# A smooth ellipsoid avoids the infinite slope at a sphere's rim. Cutting
	# this volume to the painted contour preserves the separated scythe arms.
	var depth := 14.0+98.0*pow(maxf(0.0,1.0-xy.length_squared()/(146.0*146.0)),1.35)
	return Vector3(xy.x,-xy.y,depth if front else -depth*0.78)

static func armor_normal(uv: Vector2, front: bool) -> Vector3:
	var epsilon := 0.0005
	var across := armor_point(uv+Vector2(epsilon,0),front)-armor_point(uv-Vector2(epsilon,0),front)
	var down := armor_point(uv+Vector2(0,epsilon),front)-armor_point(uv-Vector2(0,epsilon),front)
	var normal := down.cross(across).normalized()
	return normal if front else -normal

func put(surface: SurfaceTool, point: Vector3, uv: Vector2, normal: Vector3, material: float) -> void:
	surface.set_uv(uv)
	surface.set_color(Color(material,material,material,1))
	surface.set_normal(normal)
	surface.add_vertex(point)

func build_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if core_only:
		# The detached forge reactor is a complete globe, unlike the open
		# negative spaces between the full bosses' separate armor arms.
		for ring in range(32):
			for segment in range(64):
				var corners: Array[Vector3] = []
				for offset: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
					var theta := (ring+offset.y)/32.0*PI
					var phi := (segment+offset.x)/64.0*TAU
					corners.append(Vector3(sin(theta)*cos(phi),sin(theta)*sin(phi),cos(theta)))
				for index in [0,2,1,0,3,2]:
					var normal := corners[index]
					var p := normal*50.0
					var uv := Vector2(0.5,0.477)+Vector2(p.x,-p.y)/124.0*0.395
					put(surface,p,uv,normal,0.5)
		surface.index()
		return surface.commit()
	var image := albedo.get_image()
	if image.is_compressed(): image.decompress()
	var occupied: Dictionary = {}
	for y in range(GRID):
		for x in range(GRID):
			# The fragment shader clips the exact alpha silhouette. Sampling
			# corners as well as the center retains thin illuminated fins.
			for sample: Vector2 in [Vector2(0.5,0.5),Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				var uv := (Vector2(x,y)+sample)/GRID
				if image.get_pixel(int(uv.x*(image.get_width()-1)),int(uv.y*(image.get_height()-1))).a>0.025:
					occupied[Vector2i(x,y)] = true
					break
	for cell: Vector2i in occupied:
		var a := Vector2(cell)/GRID
		var b := a+Vector2.RIGHT/GRID
		var c := a+Vector2.ONE/GRID
		var d := a+Vector2.DOWN/GRID
		for front in [true,false]:
			for uv: Vector2 in ([a,c,b,a,d,c] if front else [a,b,c,a,c,d]):
				var p := armor_point(uv,front)
				put(surface,p,uv,armor_normal(uv,front),1.0 if front else 0.0)
		for edge in [[a,b,Vector2i.UP],[b,c,Vector2i.RIGHT],[c,d,Vector2i.DOWN],[d,a,Vector2i.LEFT]]:
			if occupied.has(cell+edge[2]): continue
			var n := Vector3(edge[2].x,-edge[2].y,0).normalized()
			for corner in [[edge[0],true],[edge[1],true],[edge[1],false],[edge[0],true],[edge[1],false],[edge[0],false]]:
				put(surface,armor_point(corner[0],corner[1]),corner[0],n,0.25)
	surface.index()
	return surface.commit()

func pose(clock: float, remaining: float, charging: bool, openings: PackedFloat32Array) -> void:
	if frozen: return
	# Small banks reveal the real thickness without folding the reference's
	# silver plates over its luminous center or changing its recognizable shape.
	body.rotation = Vector3(sin(clock*0.37)*0.045,sin(clock*0.29)*0.055,sin(clock*0.21)*0.012)
	var parameters := {"visual_time":clock,"damage_time":clock,"remaining_health":remaining,"hull_damage":clampf((1.0-remaining)*2.8,0,2),"charging":1.0 if charging else 0.0,"breach_open":openings}
	for key in parameters: finish.set_shader_parameter(key,parameters[key])
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func project_anchor(uv: Vector2) -> Vector2:
	var p := body.basis*armor_point(uv)
	return Vector2(p.x,-p.y)

func texture() -> Texture2D:
	return viewport.get_texture()

func freeze() -> void:
	frozen = true
