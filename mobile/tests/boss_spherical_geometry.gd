extends SceneTree
## Validate closed, rounded reference-shaped armor and its 2D combat integration.
const Artwork = preload("res://scripts/boss_artwork.gd")
const Boss = preload("res://scripts/boss.gd")
const Model = preload("res://scripts/boss_model.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func vertex_key(point: Vector3) -> String:
	return "%d,%d,%d" % [roundi(point.x*1000),roundi(point.y*1000),roundi(point.z*1000)]

func inspect_geometry(kind: String, model: Node) -> void:
	var arrays: Array = model.mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var finite := vertices.size() == normals.size() and vertices.size() == uvs.size()
	var depth_min := INF
	var depth_max := -INF
	var front_count := 0
	var back_count := 0
	var side_count := 0
	var curved_count := 0
	var mapped := true
	for i in vertices.size():
		finite = finite and vertices[i].is_finite() and normals[i].is_finite() and uvs[i].is_finite()
		depth_min = minf(depth_min,vertices[i].z)
		depth_max = maxf(depth_max,vertices[i].z)
		if colors[i].r>0.9:
			front_count += 1
			if Vector2(normals[i].x,normals[i].y).length()>0.4: curved_count += 1
			var reference_xy := (uvs[i]-Vector2.ONE*0.5)*Model.SIZE
			mapped = mapped and Vector2(vertices[i].x,-vertices[i].y).is_equal_approx(reference_xy)
		elif colors[i].r<0.1: back_count += 1
		else: side_count += 1
	check(finite,kind+" mesh positions, normals and UVs are finite and complete")
	check(depth_max>110.0 and depth_min< -85.0 and depth_max-depth_min>195.0,kind+" preserves substantial rounded front and rear depth")
	check(front_count>1000 and back_count>1000 and side_count>100 and curved_count>front_count*0.5,kind+" has curved front and rear armor joined by physical side walls")
	check(mapped,kind+" front geometry preserves the original artwork layout exactly")
	check(vertices.size()<12000 and indices.size()<60000,kind+" keeps geometry within the mobile vertex and triangle budget")
	# Weld only by position to allow UV seams and split material normals. Every
	# non-degenerate shell edge must belong to two faces, including the rear.
	var edges: Dictionary = {}
	var edge_points: Dictionary = {}
	var triangles := 0
	for offset in range(0,indices.size(),3):
		var triangle: Array[int] = [indices[offset],indices[offset+1],indices[offset+2]]
		var a := vertices[triangle[0]]
		var b := vertices[triangle[1]]
		var c := vertices[triangle[2]]
		if (b-a).cross(c-a).length()<0.001: continue
		triangles += 1
		var keys: Array[String] = [vertex_key(a),vertex_key(b),vertex_key(c)]
		for edge in range(3):
			var pair: Array[String] = [keys[edge],keys[(edge+1)%3]]
			pair.sort()
			var key := pair[0]+"|"+pair[1]
			edges[key] = int(edges.get(key,0))+1
			edge_points[key] = [vertices[triangle[edge]],vertices[triangle[(edge+1)%3]]]
	var watertight := triangles>3000
	# Two independent closed columns can touch at a diagonal grid corner.
	# Position welding then combines their vertical seam into four faces;
	# it must never hide an open, unpaired or nonvertical boundary.
	var touching_columns := 0
	for edge in edges:
		var count: int = edges[edge]
		if count == 4:
			var delta: Vector3 = edge_points[edge][0]-edge_points[edge][1]
			watertight = watertight and absf(delta.x)<0.001 and absf(delta.y)<0.001 and absf(delta.z)>20.0
			touching_columns += 1
		else: watertight = watertight and count==2
	watertight = watertight and touching_columns<20
	check(watertight,kind+" contoured shell is closed with no open boundaries in its front, sides or rear")
	print("GEOMETRY %s: %d vertices, %d triangles, depth %.2f" % [kind,vertices.size(),indices.size()/3,depth_max-depth_min])

func run() -> void:
	root.size = Vector2i(540,960)
	Model.cached_meshes.clear()
	var distinct_meshes: Array[Mesh] = []
	for kind: String in ["black","white","asteroid"]:
		var artwork := Artwork.new()
		artwork.kind = kind
		root.add_child(artwork)
		var model: Node = artwork.model
		check(model.body is Node3D and model.mesh is MeshInstance3D and model.mesh.mesh is ArrayMesh,kind+" artwork uses an actual 3D mesh")
		check(model.viewport.size==Vector2i(448,448) and model.viewport.own_world_3d and model.viewport.transparent_bg,kind+" uses an isolated, bounded transparent render viewport")
		check(artwork.surface.texture==model.texture() and artwork.surface.mesh.size==Vector2.ONE*Model.FRAME,kind+" composites the live 3D viewport at the intended 2D footprint")
		check(artwork.breaches.model==model,kind+" anchors structural damage to the posed 3D body")
		inspect_geometry(kind,model)
		var duplicate := Artwork.new()
		duplicate.kind = kind
		root.add_child(duplicate)
		check(duplicate.model.mesh.mesh==model.mesh.mesh and duplicate.model.finish!=model.finish,kind+" reuses cached geometry while retaining independent shader state")
		distinct_meshes.append(model.mesh.mesh)
		var boss := Boss.new()
		boss.kind = kind
		check(boss.hit_radius()==110.0 and boss.shield_radius()==150.0 and boss.visual_hull_radius()==140.0,kind+" retains existing gameplay hit, shield and gravity-clearance radii")
		boss.free()
		var openings := PackedFloat32Array([0.5,0.3,0.0,0.0,0.0,0.0])
		artwork.refresh(3.0,0.65,true,0.0)
		var first_anchor: Vector2 = model.project_anchor(Vector2(0.77,0.66))
		model.pose(11.0,0.3,false,openings)
		var second_anchor: Vector2 = model.project_anchor(Vector2(0.77,0.66))
		var expected: Vector3 = model.body.basis*Model.armor_point(Vector2(0.77,0.66))
		check(first_anchor.distance_to(second_anchor)>1.0 and second_anchor.is_equal_approx(Vector2(expected.x,-expected.y)),kind+" projected damage anchors follow the changing 3D pose")
		check(is_equal_approx(model.finish.get_shader_parameter("visual_time"),11.0) and is_equal_approx(model.finish.get_shader_parameter("remaining_health"),0.3),kind+" shader animation and damage use explicit game time and health")
		var paused_basis: Basis = model.body.basis
		await process_frame
		await process_frame
		check(model.body.basis.is_equal_approx(paused_basis) and is_equal_approx(model.finish.get_shader_parameter("visual_time"),11.0),kind+" pose and reactor animation stay still when game time stops")
		var snapshot: Texture2D = model.texture()
		var original_viewport: SubViewport = model.viewport
		model.freeze()
		model.pose(50.0,0.0,true,PackedFloat32Array([1,1,1,1,1,1]))
		check(model.body.basis.is_equal_approx(paused_basis) and is_equal_approx(model.finish.get_shader_parameter("visual_time"),11.0),kind+" frozen collapse pose ignores subsequent animation updates")
		check(is_instance_valid(original_viewport) and model.viewport==original_viewport and model.texture()==snapshot,kind+" freeze retains its original GPU viewport and texture for destruction")
		duplicate.free()
		artwork.free()
	check(Model.cached_meshes.size()==3 and distinct_meshes[0]!=distinct_meshes[1] and distinct_meshes[1]!=distinct_meshes[2] and distinct_meshes[0]!=distinct_meshes[2],"all three boss kinds retain their own cached armor geometry")
	await process_frame
	print("ROUNDED BOSS GEOMETRY: %d passed; %d failed" % [checks-failures,failures])
	quit(1 if failures else 0)
