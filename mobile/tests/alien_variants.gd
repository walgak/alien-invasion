extends SceneTree
## Inspect five real hull silhouettes with the same color and a full atlas.
const Enemy = preload("res://scripts/enemy.gd")
const Art = preload("res://scripts/alien_artwork.gd")
const Models = preload("res://scripts/alien_model.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	checks += 1
	failures += int(not ok)
	print("PASS: " if ok else "FAIL: ", note)

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(660,380)
	RenderingServer.set_default_clear_color(Color("0c1621"))
	var fleet := Node2D.new()
	root.add_child(fleet)
	var actors: Array[Node2D] = []
	for i in range(14):
		var enemy := Enemy.new()
		enemy.visual_variant = i % Art.VARIANT_COUNT
		enemy.position = Vector2(66 + float(i % Art.VARIANT_COUNT) * 132.0, 104 if i < 5 else 271)
		enemy.visible = i < 10
		fleet.add_child(enemy)
		enemy.set_palette(Color("c293ff"))
		if i >= 5:
			enemy.scale = Vector2.ONE * 1.42
			enemy.visual_bank = -0.46
			enemy.visual_pitch = 0.24
		enemy.update_damage_visual(0.0)
		enemy.engine_burn.set_load(0.16)
		enemy.engine_burn.advance(0.25)
		actors.append(enemy)
	var atlas: Node = actors[0].model_atlas
	check(actors.all(func(actor): return actor.model_atlas == atlas and actor.model_slot >= 0),"All fourteen mixed hulls share the same atlas")
	check(atlas.viewport.get_child_count() == 15,"One camera and one hull mesh per alien")
	var meshes := {}
	for design in range(Art.VARIANT_COUNT):
		var enemy := actors[design]
		var mesh: ArrayMesh = atlas.slots[enemy.model_slot].hull.mesh
		meshes[mesh] = true
		check(mesh.get_aabb().size.z > 12.0,"%s has dorsal and ventral armor volume" % Art.Variants.NAMES[design])
		check(mesh.get_aabb().size.x < Models.FRAME and mesh.get_aabb().size.y < Models.FRAME,"%s fits the existing atlas tile" % Art.Variants.NAMES[design])
		check(enemy.HIT_RADIUS == 24.0 and enemy.health == 3,"%s retains the same collision envelope and health" % Art.Variants.NAMES[design])
		var banked := actors[design + 5]
		var nozzles := Art.nozzles(design)
		for index in range(nozzles.size()):
			var fitted := -Models.project_local(-nozzles[index],banked.visual_bank,banked.visual_pitch,design)
			check(banked.engine_burn.nozzle_positions[index].is_equal_approx(fitted),"%s nozzle %d follows its own banked engine socket" % [Art.Variants.NAMES[design],index+1])
		var left: Vector2 = banked.muzzle_position()
		var right: Vector2 = banked.muzzle_position()
		check(not left.is_equal_approx(right) and banked.muzzle_position().is_equal_approx(left),"%s preserves alternating gun ports" % Art.Variants.NAMES[design])
	check(meshes.size() == Art.VARIANT_COUNT,"All five designs use distinct mesh geometry")
	if DisplayServer.get_name() != "headless":
		await inspect_gpu(atlas, fleet)
	fleet.free()
	await process_frame
	check(atlas.slots.all(func(slot): return slot.is_empty()),"All mixed hull slots release on scene exit")
	print("ALIEN VARIANTS: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)

func caption(parent: Node, copy: String, at: Vector2, width: float, color: Color) -> void:
	var label := Label.new()
	label.text = copy
	label.position = at
	label.size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf"))
	label.add_theme_color_override("font_color",color)
	label.add_theme_font_size_override("font_size",17)
	parent.add_child(label)

func inspect_gpu(atlas: Node, fleet: Node) -> void:
	caption(fleet,"ALIEN SCOUT FLEET  /  FLIGHT SCALE",Vector2(0,18),660,Color("9bc7d6"))
	caption(fleet,"BANKED ARMOR  /  DETAIL VIEW",Vector2(0,181),660,Color("9bc7d6"))
	for design in range(Art.VARIANT_COUNT):
		caption(fleet,Art.Variants.NAMES[design].to_upper(),Vector2(132*design,147),132,Color("c1d5df"))
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = atlas.viewport.get_texture().get_image()
	var extent := Models.TILE_PIXELS
	var masks: Array[PackedByteArray] = []
	for design in range(Art.VARIANT_COUNT):
		var tile := Vector2i(design % Models.COLUMNS,design / Models.COLUMNS) * extent
		var mask := PackedByteArray()
		mask.resize(extent*extent)
		var pixels := 0
		for y in range(extent):
			for x in range(extent):
				var opaque := int(image.get_pixel(tile.x+x,tile.y+y).a > 0.5)
				mask[y*extent+x] = opaque
				pixels += opaque
		check(pixels > 3000,"%s renders a substantial hull at flight scale" % Art.Variants.NAMES[design])
		masks.append(mask)
	for a in range(masks.size()):
		for b in range(a+1,masks.size()):
			var shared := 0
			var covered := 0
			for index in range(extent*extent):
				shared += masks[a][index] & masks[b][index]
				covered += masks[a][index] | masks[b][index]
			var overlap := float(shared) / maxf(float(covered),1.0)
			check(overlap < 0.78,"%s / %s silhouette overlap %.2f with identical colors" % [Art.Variants.NAMES[a],Art.Variants.NAMES[b],overlap])
	var output := ProjectSettings.globalize_path("res://../build/nov07-aliens/")
	DirAccess.make_dir_recursive_absolute(output)
	root.get_texture().get_image().save_png(output+"scout-fleet.png")
