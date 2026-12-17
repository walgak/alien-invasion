extends Node
## All small ships share one camera and one bounded 3D render target. Every slot
## contains real dorsal/ventral armor and closed side walls, not a sprite plane.
const Artwork = preload("res://scripts/alien_artwork.gd")
const Finish = preload("res://shaders/alien_model.gdshader")
const GRID := 40
const COLUMNS := 4
const CAPACITY := 16
const TILE_PIXELS := 192
const FRAME := 96.0
static var cached_hull: ArrayMesh
static var cached_variants: Dictionary[int, ArrayMesh] = {}
static var shared: WeakRef
var viewport: SubViewport
var slots: Array[Dictionary] = []

static func acquire(actor: Node2D, design: int = 0) -> Dictionary:
	var renderer = shared.get_ref() if shared != null else null
	if not is_instance_valid(renderer) or renderer.is_queued_for_deletion():
		renderer = load("res://scripts/alien_model.gd").new()
		renderer.name = "AlienModelAtlas"
		actor.get_tree().root.add_child(renderer)
		shared = weakref(renderer)
	return {"renderer":renderer,"slot":renderer.claim(actor,design)}

func _ready() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(TILE_PIXELS*COLUMNS,TILE_PIXELS*COLUMNS)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.msaa_3d = Viewport.MSAA_2X
	add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAME*COLUMNS
	camera.position = Vector3(FRAME*COLUMNS*0.5,-FRAME*COLUMNS*0.5,180.0)
	camera.near = 1.0
	camera.far = 300.0
	viewport.add_child(camera)
	if cached_hull == null: cached_hull = build_hull()
	for index in range(CAPACITY): slots.append({})

func claim(actor: Node2D, design: int = 0) -> int:
	for index in range(CAPACITY):
		if not slots[index].is_empty():
			var owner = slots[index].actor.get_ref()
			if is_instance_valid(owner) and not owner.is_queued_for_deletion(): continue
			release(index)
		var hull := MeshInstance3D.new()
		if design > 0 and not cached_variants.has(design):
			cached_variants[design] = Artwork.Variants.build(design)
		hull.mesh = cached_hull if design == 0 else cached_variants[design]
		var tile := Vector2i(index%COLUMNS,index/COLUMNS)
		hull.position = Vector3((tile.x+0.5)*FRAME,-(tile.y+0.5)*FRAME,0)
		var finish := ShaderMaterial.new()
		finish.shader = Finish
		finish.set_shader_parameter("albedo",Artwork.ALIEN_TEXTURE)
		finish.set_shader_parameter("procedural_hull",design > 0)
		hull.material_override = finish
		viewport.add_child(hull)
		var region := AtlasTexture.new()
		region.atlas = viewport.get_texture()
		region.region = Rect2(Vector2(tile)*TILE_PIXELS,Vector2.ONE*TILE_PIXELS)
		region.filter_clip = true
		slots[index] = {"actor":weakref(actor),"hull":hull,"finish":finish,"texture":region}
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return index
	push_warning("Alien 3D atlas capacity exceeded; using the original hull for this actor.")
	return -1

func release(index: int, actor: Node2D = null) -> void:
	if index < 0 or index >= CAPACITY or slots[index].is_empty(): return
	if actor != null and slots[index].actor.get_ref() != actor: return
	slots[index].hull.free()
	slots[index] = {}
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Keep the shared target warm while a game scene exists. Unlike per-enemy
	# targets, clearing a wave never reallocates a swarm's GPU render buffers.

func texture_for(index: int) -> Texture2D:
	return slots[index].texture if index >= 0 and index < CAPACITY and not slots[index].is_empty() else null

func pose(index: int, bank: float, pitch: float, clock: float, damage: int, color: Color) -> void:
	if index < 0 or index >= CAPACITY or slots[index].is_empty(): return
	var slot: Dictionary = slots[index]
	slot.hull.rotation = Vector3(pitch,bank,0)
	slot.finish.set_shader_parameter("emission_color",color)
	slot.finish.set_shader_parameter("visual_time",clock)
	slot.finish.set_shader_parameter("damage_time",clock)
	slot.finish.set_shader_parameter("hull_damage",float(damage))
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

## Match the orthographic camera's projection for the cannon/nozzle landmarks.
## Gameplay retains its 2D heading; only the attachment follows the armor bank.
static func project_local(point: Vector2, bank: float, pitch: float, design: int = 0) -> Vector2:
	var uv := point/Artwork.size_for()+Vector2.ONE*0.5
	var anchor := vertex_at(uv,true) if design == 0 else Vector3(point.x,-point.y,Artwork.Variants.anchor_height(design,point))
	var projected := Basis.from_euler(Vector3(pitch,bank,0))*anchor
	return Vector2(projected.x,-projected.y)

static func height_at(uv: Vector2) -> float:
	var spine := exp(-pow((uv.x-0.5)*8.0,2.0))
	var canopy := exp(-pow((uv.y-0.51)*4.2,2.0))*spine
	var engines := exp(-pow((absf(uv.x-0.5)-0.11)*30.0,2.0))*exp(-pow((uv.y-0.30)*9.0,2.0))
	var wings := exp(-pow((absf(uv.x-0.5)-0.34)*9.0,2.0))
	return 1.6+2.6*spine+5.8*canopy+2.8*engines+1.7*wings

static func vertex_at(uv: Vector2, top: bool) -> Vector3:
	var point := (uv-Vector2.ONE*0.5)*Artwork.size_for()
	return Vector3(point.x,-point.y,height_at(uv) if top else -height_at(uv)*0.58)

static func build_hull() -> ArrayMesh:
	var image := Artwork.ALIEN_TEXTURE.get_image()
	if image.is_compressed(): image.decompress()
	var occupied: Dictionary = {}
	for y in range(GRID):
		for x in range(GRID):
			var uv := (Vector2(x,y)+Vector2.ONE*0.5)/GRID
			if image.get_pixel(int(uv.x*(image.get_width()-1)),int(uv.y*(image.get_height()-1))).a>0.12:
				occupied[Vector2i(x,y)] = true
	# Join diagonal-only pixels with one armor cell so thin antennae cannot
	# touch only at a vertical edge, which would create a non-manifold seam.
	var joined := true
	while joined:
		joined = false
		for y in range(GRID-1):
			for x in range(GRID-1):
				var cell := Vector2i(x,y)
				var nw := occupied.has(cell)
				var ne := occupied.has(cell+Vector2i.RIGHT)
				var sw := occupied.has(cell+Vector2i.DOWN)
				var se := occupied.has(cell+Vector2i.ONE)
				if nw and se and not ne and not sw:
					occupied[cell+Vector2i.RIGHT] = true
					joined = true
				elif ne and sw and not nw and not se:
					occupied[cell] = true
					joined = true
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell: Vector2i in occupied:
		var a := Vector2(cell)/GRID
		var b := Vector2(cell+Vector2i.RIGHT)/GRID
		var c := Vector2(cell+Vector2i.ONE)/GRID
		var d := Vector2(cell+Vector2i.DOWN)/GRID
		for top in [true,false]:
			for uv: Vector2 in ([a,b,c,a,c,d] if top else [a,c,b,a,d,c]):
				surface.set_uv(uv)
				surface.set_color(Color.WHITE if top else Color(0,0,0,1))
				surface.add_vertex(vertex_at(uv,top))
		var edges := [[a,b,Vector2i.UP],[b,c,Vector2i.RIGHT],[c,d,Vector2i.DOWN],[d,a,Vector2i.LEFT]]
		for edge in edges:
			if occupied.has(cell+edge[2]): continue
			for corner in [[edge[0],true],[edge[1],false],[edge[1],true],[edge[0],true],[edge[0],false],[edge[1],false]]:
				surface.set_uv(corner[0])
				surface.set_color(Color(0.5,0.5,0.5,1))
				surface.add_vertex(vertex_at(corner[0],corner[1]))
	surface.generate_normals()
	return surface.commit()
