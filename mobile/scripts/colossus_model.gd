extends Node
## A capital carrier built from closed volumes, not a scaled ordinary boss.
## One cached mesh and one bounded viewport serve all three reactor phases.
const FRAME := 800.0
const Finish = preload("res://shaders/colossus_model.gdshader")
const ArmorDetail = preload("res://assets/bosses/white-hole.png")
const REACTORS := [Vector3(-155,-58,113),Vector3(0,-58,133),Vector3(155,-58,113)]
static var cached_mesh: ArrayMesh
var viewport: SubViewport
var body: Node3D
var mesh: MeshInstance3D
var finish: ShaderMaterial
var frozen := false
var active_reactor := 0
var strengths := Vector3.ONE

func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(640,640)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAME
	camera.position.z = 570.0
	camera.near = 1.0
	camera.far = 1000.0
	viewport.add_child(camera)
	body = Node3D.new()
	viewport.add_child(body)
	mesh = MeshInstance3D.new()
	if cached_mesh == null: cached_mesh = build_mesh()
	mesh.mesh = cached_mesh
	finish = ShaderMaterial.new()
	finish.shader = Finish
	finish.set_shader_parameter("armor_detail",ArmorDetail)
	mesh.material_override = finish
	body.add_child(mesh)
	pose(0.0,1.0,false)

static func put(st: SurfaceTool, at: Vector3, normal: Vector3, kind: float, reactor: int = -1, piece: float = 0.0, pivot: Vector2 = Vector2.ZERO) -> void:
	st.set_normal(normal)
	st.set_uv(Vector2(at.x,-at.y)/FRAME+Vector2.ONE*0.5)
	st.set_uv2(pivot/FRAME+Vector2.ONE*0.5)
	st.set_color(Color(kind,float(reactor+1)/4.0,0.0,piece))
	st.add_vertex(at)

static func ellipsoid(st: SurfaceTool, center: Vector3, radii: Vector3, kind: float, reactor: int = -1, rings: int = 14, sides: int = 28) -> void:
	for ring in range(rings):
		for side in range(sides):
			var points: Array[Vector3] = []
			for offset: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				var theta := (ring+offset.y)/float(rings)*PI
				var phi := (side+offset.x)/float(sides)*TAU
				points.append(Vector3(sin(theta)*cos(phi),sin(theta)*sin(phi),cos(theta)))
			for i in [0,2,1,0,3,2]:
				var unit := points[i]
				var normal := (unit/radii).normalized()
				put(st,center+unit*radii,normal,kind,reactor)

static func torus(st: SurfaceTool, center: Vector3, radius: float, tube: float, kind: float, reactor: int) -> void:
	for ring in range(40):
		for side in range(8):
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for offset: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				var a := (ring+offset.x)/40.0*TAU
				var b := (side+offset.y)/8.0*TAU
				var normal := Vector3(cos(a)*cos(b),sin(a)*cos(b),sin(b))
				points.append(center+Vector3(cos(a)*radius,sin(a)*radius,0)+normal*tube)
				normals.append(normal)
			for i in [0,2,1,0,3,2]: put(st,points[i],normals[i],kind,reactor)

static func panel(st: SurfaceTool, center: Vector3, size: Vector2, bearing: float, seed: float, tilt: Vector2 = Vector2.ZERO) -> void:
	# Beveled octagonal armor leaves have a solid back and raised central face.
	var outline := PackedVector2Array([Vector2(-.5,-.31),Vector2(-.31,-.5),Vector2(.31,-.5),Vector2(.5,-.31),Vector2(.5,.31),Vector2(.31,.5),Vector2(-.31,.5),Vector2(-.5,.31)])
	var outer: Array[Vector3] = []
	var inner: Array[Vector3] = []
	var back: Array[Vector3] = []
	var pivot := Vector2(center.x,-center.y)
	var basis := Basis.from_euler(Vector3(tilt.x,tilt.y,0.0))
	for point in outline:
		var xy := (point*size).rotated(bearing)
		outer.append(center+basis*Vector3(xy.x,-xy.y,0))
		inner.append(center+basis*Vector3(xy.x*.82,-xy.y*.82,12.0))
		back.append(center+basis*Vector3(xy.x,-xy.y,-10.0))
	for i in range(8):
		var j := (i+1)%8
		var bevel := (inner[j]-outer[i]).cross(outer[j]-outer[i]).normalized()
		var edge := (back[j]-outer[i]).cross(outer[j]-outer[i]).normalized()
		for vertex: Vector3 in [center+basis*Vector3(0,0,12),inner[j],inner[i]]: put(st,vertex,basis*Vector3(0,0,1),0.30,-1,seed,pivot)
		for vertex: Vector3 in [outer[i],outer[j],inner[j],outer[i],inner[j],inner[i]]: put(st,vertex,bevel,0.22,-1,seed,pivot)
		for vertex: Vector3 in [outer[i],back[j],outer[j],outer[i],back[i],back[j]]: put(st,vertex,edge,0.12,-1,seed,pivot)
		for vertex: Vector3 in [center+basis*Vector3(0,0,-10),back[i],back[j]]: put(st,vertex,basis*Vector3(0,0,-1),0.10,-1,seed,pivot)

static func build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The broad carrier, thick prow and two rounded engine nacelles form a new
	# 700-pixel silhouette. Separate closed shells leave readable machinery gaps.
	ellipsoid(st,Vector3(0,18,0),Vector3(158,166,85),0.10)
	for side in [-1.0,1.0]:
		ellipsoid(st,Vector3(side*196,5,-9),Vector3(159,102,66),0.08)
		ellipsoid(st,Vector3(side*294,-26,-5),Vector3(57,126,52),0.16)
		ellipsoid(st,Vector3(side*170,100,-2),Vector3(79,56,47),0.12)
		for row in range(3):
			for column in range(3):
				var x: float = side*(113+column*73)
				var y: float = -49+row*57+sin(column)*15
				var z: float = 69.0-absf(x)*0.05-absf(y)*.10
				panel(st,Vector3(x,-y,z),Vector2(89+row*5,48),side*(-0.21+column*.075+row*.025),0.06+float(row*3+column)/20.0,Vector2((row-1)*.14,side*(column-1)*.19))
		# Embedded long rails make the capital ship's broad span read as one
		# engineered hull rather than unrelated rounded pods.
		ellipsoid(st,Vector3(side*194,28,68),Vector3(126,2.2,3.3),0.70,-1,6,16)
	for row in range(4):
		panel(st,Vector3(0,109-row*46,88),Vector2(134-row*9,49),0.0,0.18+row*.15)
	for index in range(3):
		var center: Vector3 = REACTORS[index]
		ellipsoid(st,center-Vector3(0,0,18),Vector3(47,47,32),0.08,index,12,24)
		torus(st,center,37,7,0.34,index)
		torus(st,center+Vector3(0,0,6),30,3,0.72,index)
		ellipsoid(st,center+Vector3(0,0,8),Vector3(25,25,23),1.0,index,14,28)
	# Luminous aft drive ducts and their metal collars are real cylinders/rings.
	for side in [-1.0,1.0]:
		for column in range(2):
			var center := Vector3(side*(243+column*57),78,47)
			torus(st,center,15,4,0.25,-1)
			ellipsoid(st,center,Vector3(11,24,11),0.75,-1,8,16)
	st.index()
	return st.commit()

func set_reactors(active: int, health: Vector3) -> void:
	active_reactor = active
	strengths = health

func pose(clock: float, remaining: float, charging: bool, _openings: PackedFloat32Array = PackedFloat32Array()) -> void:
	if frozen: return
	body.rotation = Vector3(.12+sin(clock*.31)*.038,.11+sin(clock*.23)*.045,sin(clock*.17)*.008)
	finish.set_shader_parameter("visual_time",clock)
	finish.set_shader_parameter("remaining_health",remaining)
	finish.set_shader_parameter("charging",1.0 if charging else 0.0)
	finish.set_shader_parameter("active_reactor",active_reactor)
	finish.set_shader_parameter("reactor_health",strengths)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func project_reactor(index: int) -> Vector2:
	var p: Vector3 = body.basis*REACTORS[clampi(index,0,2)]
	return Vector2(p.x,-p.y)

func project_anchor(uv: Vector2) -> Vector2:
	var p: Vector3 = body.basis*Vector3((uv.x-.5)*700.0,-(uv.y-.5)*350.0,70.0)
	return Vector2(p.x,-p.y)

func texture() -> Texture2D: return viewport.get_texture()
func freeze() -> void: frozen = true
