extends SceneTree
const Enemy = preload("res://scripts/enemy.gd")
const Model = preload("res://scripts/alien_model.gd")
var failed := false
var checks := 0

func _initialize() -> void: run.call_deferred()
func check(ok: bool, note: String) -> void:
	checks += 1
	failed = failed or not ok
	print("PASS: " if ok else "FAIL: ",note)

func edge_key(a: Vector3,b: Vector3) -> String:
	var x := str(Vector3i((a*1000.0).round()))
	var y := str(Vector3i((b*1000.0).round()))
	return x+"|"+y if x<y else y+"|"+x

func run() -> void:
	var container := Node2D.new()
	root.add_child(container)
	var actors: Array[Node2D] = []
	for index in range(14):
		var enemy := Enemy.new()
		container.add_child(enemy)
		actors.append(enemy)
	var atlas: Node = actors[0].model_atlas
	check(actors.all(func(actor):return actor.model_atlas == atlas and actor.model_slot >= 0),"Fourteen aliens share one 3D atlas")
	check(atlas.viewport.size == Vector2i(768,768),"Render target stays bounded at 768 square for a full swarm")
	check(atlas.viewport.get_child_count() == 15,"Only one camera and fourteen hull draws for a full swarm")
	var regions: Dictionary = {}
	for actor in actors: regions[actor.model_texture.region] = true
	check(regions.size() == 14,"Each ship receives a distinct non-overlapping atlas tile")
	var aligned := true
	for actor in actors:
		var index: int = actor.model_slot
		var expected := Vector2i(index%4,index/4)*192
		aligned = aligned and actor.model_texture.region.position == Vector2(expected)
		aligned = aligned and Rect2(Vector2.ZERO,Vector2(768,768)).encloses(actor.model_texture.region)
	check(aligned,"Every atlas row maps to its matching camera tile without overflowing the target")
	if DisplayServer.get_name() != "headless": await inspect_gpu(atlas,actors)
	var arrays: Array = Model.cached_hull.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var dorsal := 0
	var outward := 0
	for i in range(vertices.size()):
		if colors[i].r>0.75:
			dorsal+=1
			outward+=int(normals[i].z>0.0)
	check(outward>int(dorsal*0.98),"Dorsal hull faces the camera with outward normals instead of exposing the underside")
	var edges: Dictionary = {}
	var front := 0
	var back := 0
	for triangle in range(0,vertices.size(),3):
		for side in range(3):
			var key := edge_key(vertices[triangle+side],vertices[triangle+(side+1)%3])
			edges[key] = edges.get(key,0)+1
		front += int(vertices[triangle].z > 0)
		back += int(vertices[triangle].z < 0)
	check(front > 0 and back > 0 and Model.cached_hull.get_aabb().size.z > 14.0,"Hull has raised dorsal armor and a substantial enclosed underside")
	var histogram: Dictionary = {}
	for uses in edges.values(): histogram[uses] = histogram.get(uses,0)+1
	print("Mesh edge use: ",histogram)
	check(edges.values().all(func(uses):return uses == 2),"Every mesh edge is shared by two triangles: no open flat billboard")
	check(vertices.size() < 20000,"Shared hull geometry remains within the mobile vertex budget")
	var actor: Node2D = actors[0]
	actor.position = Vector2(200,300)
	actor.velocity = Vector2(50,100)
	actor.rotation = 0.4
	var before_position: Vector2 = actor.position
	var before_velocity: Vector2 = actor.velocity
	var before_health: int = actor.health
	actor.update_damage_visual(1.0/60.0)
	check(actor.visual_bank < 0 and absf(actor.visual_bank) <= 0.55,"Heading changes bank the 3D armor through depth")
	check(actor.position == before_position and actor.velocity == before_velocity and actor.health == before_health,"Cosmetic bank leaves movement, health and collisions unchanged")
	check(actor.HIT_RADIUS == 24.0,"Existing small-alien core collision radius remains unchanged")
	var left: Vector2 = actor.Artwork.muzzle_local(-1)
	var right: Vector2 = actor.Artwork.muzzle_local(1)
	check(actor.muzzle_position().is_equal_approx(actor.to_global(Model.project_local(left,actor.visual_bank,actor.visual_pitch))),"Left cannon follows the banked armor")
	check(actor.muzzle_position().is_equal_approx(actor.to_global(Model.project_local(right,actor.visual_bank,actor.visual_pitch))),"Right cannon follows the banked armor without changing alternation")
	var nozzles: PackedVector2Array = actor.Artwork.nozzles()
	var engines_aligned := true
	for i in range(nozzles.size()):
		engines_aligned = engines_aligned and actor.engine_burn.nozzle_positions[i].is_equal_approx(-Model.project_local(-nozzles[i],actor.visual_bank,actor.visual_pitch))
	check(engines_aligned,"Both exhaust plumes stay on their projected 3D nozzles")
	check(Model.project_local(left,0,0).is_equal_approx(left),"Level flight preserves the original cannon landmark")
	var frozen_bank: float = actor.visual_bank
	var frozen_clock: float = actor.damage_clock
	actor.update_damage_visual(0.0)
	check(actor.visual_bank == frozen_bank and actor.damage_clock == frozen_clock,"A zero simulation step freezes the model pose and shader time")
	actor.set_meta("electron_stunned",true)
	actor.rotation += 1.0
	actor.update_damage_visual(0.5)
	check(actor.visual_bank == frozen_bank and actor.damage_clock == frozen_clock,"Electron stun freezes pose and damage animation")
	actor.remove_meta("electron_stunned")
	actor.health = 1
	actor.set_palette(Color.CYAN)
	actor.update_damage_visual(0.1)
	var finish: ShaderMaterial = atlas.slots[actor.model_slot].finish
	check(finish.get_shader_parameter("hull_damage") == 2.0 and actor.damage_visual.stage == 2,"Existing second-hit scars and smoke still advance")
	check(finish.get_shader_parameter("emission_color") == Color.CYAN,"Swarm palette reaches the live 3D material")
	var reused_slot: int = actor.model_slot
	actor.queue_free()
	var replacement := Enemy.new()
	container.add_child(replacement)
	check(replacement.model_slot == reused_slot,"An enemy queued for death yields its slot immediately")
	await process_frame
	check(not atlas.slots[reused_slot].is_empty() and atlas.slots[reused_slot].actor.get_ref() == replacement,"Late death cleanup cannot release a replacement ship's slot")
	container.queue_free()
	await process_frame
	check(atlas.slots.all(func(slot):return slot.is_empty()),"Clearing enemies releases every 3D hull without dangling actors")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var cleared: Image = atlas.viewport.get_texture().get_image()
		check(opaque_pixels(cleared,Rect2i(0,0,768,768)) == 0,"A cleared swarm leaves no ghost hulls in the GPU atlas")
	print("ALIEN MODELS: ",checks," checks; failed=",failed,"; shared vertices=",vertices.size())
	quit(1 if failed else 0)

func opaque_pixels(image: Image, bounds: Rect2i) -> int:
	var count := 0
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if image.get_pixel(x,y).a > 0.15: count += 1
	return count

func inspect_gpu(atlas: Node, actors: Array[Node2D]) -> void:
	root.size = Vector2i(720,720)
	RenderingServer.set_default_clear_color(Color("080c17"))
	for index in range(actors.size()):
		var actor := actors[index]
		actor.position = Vector2(110+(index%4)*164,120+(index/4)*150)
		actor.scale = Vector2.ONE*1.3
		actor.visual_bank = [-0.55,0.0,0.55,1.1][index%4]
		actor.visual_pitch = 0.15
		actor.health = 3-index/4
		actor.set_palette([Color("b34cff"),Color("58c9ff"),Color("ff8b42"),Color("b34cff")][index/4])
		actor.engine_burn.set_load(0.1)
		actor.engine_burn.advance(1.0)
		actor.update_damage_visual(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var captured: Image = atlas.viewport.get_texture().get_image()
	var counts: Array[int] = []
	for index in range(16):
		counts.append(opaque_pixels(captured,Rect2i(Vector2i(index%4,index/4)*192,Vector2i(192,192))))
	print("GPU tile occupied pixels: ",counts)
	check(counts.slice(0,14).all(func(count):return count > 600),"GPU renders all fourteen hulls across every claimed atlas row")
	check(counts[14] == 0 and counts[15] == 0,"Unused GPU tiles stay transparent without neighboring hull bleed")
	var output := ProjectSettings.globalize_path("res://../build/oct15-alien-3d/")
	DirAccess.make_dir_recursive_absolute(output)
	captured.save_png(output+"atlas.png")
	root.get_texture().get_image().save_png(output+"models.png")
	for actor in actors: actor.update_damage_visual(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var paused: Image = atlas.viewport.get_texture().get_image()
	check(paused.get_data() == captured.get_data(),"Paused GPU hulls keep exactly the same pose and material animation")
	for actor in actors:
		actor.set_meta("electron_stunned",true)
		actor.update_damage_visual(0.5)
	await process_frame
	await RenderingServer.frame_post_draw
	var stunned: Image = atlas.viewport.get_texture().get_image()
	check(stunned.get_data() == captured.get_data(),"Electron stun does not secretly animate the 3D atlas")
	for actor in actors:
		actor.remove_meta("electron_stunned")
		actor.position = Vector2.ZERO
		actor.scale = Vector2.ONE
		actor.health = 3
		actor.visual_bank = 0.0
		actor.visual_pitch = 0.0
		actor.set_palette(Color("b34cff"))
		actor.update_damage_visual(0.0)
