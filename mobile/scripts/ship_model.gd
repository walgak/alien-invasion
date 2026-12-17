extends Node
## A shallow, closed 3D airframe textured with the original fighter artwork.
## Only presentation is 3D; the parent remains the authoritative 2D actor.
const Artwork = preload("res://scripts/ship_artwork.gd")
const Finish = preload("res://shaders/ship_model.gdshader")
const FRAME := 144.0
const GRID := 64
static var cached_airframe: ArrayMesh
static var hull_outline := PackedVector2Array()
var viewport: SubViewport
var airframe: Node3D
var finish: ShaderMaterial
var frozen := false

func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(384,384)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAME
	camera.position.z = 180.0
	camera.near = 1.0
	camera.far = 300.0
	viewport.add_child(camera)
	airframe = Node3D.new()
	viewport.add_child(airframe)
	var hull := MeshInstance3D.new()
	if cached_airframe == null: cached_airframe = build_airframe()
	hull.mesh = cached_airframe
	finish = ShaderMaterial.new()
	finish.shader = Finish
	finish.set_shader_parameter("albedo",Artwork.FIGHTER_TEXTURE)
	hull.material_override = finish
	airframe.add_child(hull)

func height_at(uv: Vector2) -> float:
	var center := exp(-pow((uv.x-0.5)*9.0,2.0))
	var cockpit := exp(-pow((uv.y-0.36)*6.0,2.0))*center
	var engines := exp(-pow((absf(uv.x-0.5)-0.14)*34.0,2.0))*smoothstep(0.4,0.7,uv.y)
	return 1.15+3.3*center+3.0*cockpit+2.2*engines

func vertex_at(uv: Vector2, top: bool) -> Vector3:
	return Vector3((uv.x-0.5)*88.0,(0.5-uv.y)*88.0,height_at(uv) if top else -height_at(uv)*0.50)

func build_airframe() -> ArrayMesh:
	var image := Artwork.FIGHTER_TEXTURE.get_image()
	if image.is_compressed(): image.decompress()
	var occupied: Dictionary = {}
	for y in range(GRID):
		for x in range(GRID):
			var uv := (Vector2(x,y)+Vector2.ONE*0.5)/GRID
			if image.get_pixel(int(uv.x*(image.get_width()-1)),int(uv.y*(image.get_height()-1))).a > 0.12:
				occupied[Vector2i(x,y)] = true
	var outline_points := PackedVector2Array()
	for cell: Vector2i in occupied:
		for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			outline_points.append((Vector2(cell)+corner)/GRID*88.0-Vector2.ONE*44.0)
	hull_outline = Geometry2D.convex_hull(outline_points)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell: Vector2i in occupied:
		var a := Vector2(cell)/GRID
		var b := a+Vector2(1,0)/GRID
		var c := a+Vector2.ONE/GRID
		var d := a+Vector2(0,1)/GRID
		for top in [true,false]:
			for uv: Vector2 in ([a,c,b,a,d,c] if top else [a,b,c,a,c,d]):
				surface.set_uv(uv)
				surface.set_color(Color(1,1,1,1) if top else Color(0,0,0,1))
				surface.add_vertex(vertex_at(uv,top))
		var edges := [[a,b,Vector2i.UP],[b,c,Vector2i.RIGHT],[c,d,Vector2i.DOWN],[d,a,Vector2i.LEFT]]
		for edge in edges:
			if occupied.has(cell+edge[2]): continue
			for corner in [[edge[0],true],[edge[1],true],[edge[1],false],[edge[0],true],[edge[1],false],[edge[0],false]]:
				surface.set_uv(corner[0])
				surface.set_color(Color(0.5,0.5,0.5,1))
				surface.add_vertex(vertex_at(corner[0],corner[1]))
	surface.generate_normals()
	return surface.commit()

func pose(level: int, roll: float, bank: float, clock: float, damage: int, immune: bool) -> void:
	if frozen or not is_instance_valid(airframe): return
	var dimensions := Artwork.size_for(level)/88.0
	airframe.scale = Vector3(dimensions.x,dimensions.y,1.0)
	airframe.rotation = Vector3(0,roll,-bank)
	var parameters := {"side_ports":level in [1,2,4],"laser_port":level==3,"visual_time":clock,"hull_damage":float(damage),"damage_time":clock,"recovering":immune}
	for entry in parameters: finish.set_shader_parameter(entry,parameters[entry])
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func project_anchor(point: Vector2, depth: float = 0.0) -> Vector2:
	var p: Vector3 = airframe.basis*Vector3(point.x,-point.y,depth)
	return Vector2(p.x,-p.y)

func texture() -> Texture2D:
	return viewport.get_texture()

func freeze() -> void:
	# Keep the final GPU texture alive for the fracture renderer. No synchronous
	# GPU readback or image upload occurs on the frame the player dies.
	frozen = true
