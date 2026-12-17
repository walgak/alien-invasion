extends SceneTree
const Capital = preload("res://scripts/colossus_boss.gd")
const Model = preload("res://scripts/colossus_model.gd")
var checks := 0
var failures := 0
var game: Node2D

func _initialize() -> void: run.call_deferred()

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+text)

func render_frame() -> void:
	game.interface.refresh()
	game.refresh_space()
	for index in range(4):
		await process_frame
		await RenderingServer.frame_post_draw

func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/colossus-model-record.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.start_run()
	game.visual_time = 65.0
	var capital := Capital.new()
	capital.game = game
	capital.max_health = 690.0
	capital.health = 690.0
	game.boss = capital
	game.add_child(capital)
	var model: Node = capital.artwork.model
	var arrays: Array = model.mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var low := Vector3.INF
	var high := -Vector3.INF
	var finite := vertices.size()==normals.size()
	for index in range(vertices.size()):
		low = low.min(vertices[index])
		high = high.max(vertices[index])
		finite = finite and vertices[index].is_finite() and normals[index].is_finite()
	check(finite and model.mesh.mesh is ArrayMesh,"capital carrier has complete finite 3D geometry")
	check(high.x-low.x>=700 and high.y-low.y>=330 and high.z-low.z>=240,"new silhouette is over2.5times ordinary width with substantial front and rear depth")
	check(vertices.size()<24000 and indices.size()<100000,"capital carrier uses one cached mesh within a bounded geometry budget")
	check(model.viewport.size==Vector2i(640,640) and model.FRAME==800.0,"capital carrier uses a bounded viewport and a full-width destruction frame")
	check(not capital.can_take_damage(),"arrival protects the hull before its reactor is readable")
	capital.step(2.41)
	check(capital.phase=="firefight" and capital.can_take_damage(),"long smooth arrival ends with the left reactor open")
	check(capital.active_reactor()==0 and capital.damage_position().x>60 and capital.damage_position().x<180,"first real weak point remains inside the portrait viewport")
	capital.take_hit(99999)
	check(capital.health==460.0 and capital.reactor_stage==1 and capital.phase=="overload","one enormous hit can break only one reactor phase")
	capital.take_hit(99999)
	check(capital.health==460.0 and not capital.can_take_damage(),"overload interval cannot be skipped by overlapping weapon hits")
	capital.step(.81)
	check(capital.can_take_damage() and capital.active_reactor()==2 and capital.damage_position().x>360 and capital.damage_position().x<480,"second phase opens the reachable right reactor after its cushion")
	capital.take_hit(99999)
	capital.step(.81)
	check(capital.health==230.0 and capital.active_reactor()==1 and absf(capital.damage_position().x-270.0)<30.0,"final phase opens the central reactor")
	capital.phase = "telegraph"
	capital.phase_time = 0.0
	capital.safe_lane = 1
	for index in range(60): capital.step(1.14/60.0)
	check(game.projectiles.is_empty(),"lane attack holds its warning for over one second before firing")
	capital.step(.02)
	capital.step(.01)
	check(game.projectiles.size()==4 and game.projectiles.all(func(shot): return shot.position.x<180 or shot.position.x>360),"barrage leaves an entire middle lane free of bullets")
	for index in range(80): capital.step(1.0/60.0)
	check(game.projectiles.size()==24,"barrage emits six bounded four-shot pulses")
	var old_clock: float = capital.animation_time
	var old_pose: Basis = model.body.basis
	var old_phase: float = capital.phase_time
	game.state = game.State.PAUSED
	capital.step(2.0)
	check(capital.animation_time==old_clock and capital.phase_time==old_phase and model.body.basis==old_pose,"pause freezes attacks, reactor animation and 3D pose")
	game.state = game.State.PLAYING
	var folder := OS.get_environment("ALIEN_CAPTURE_DIR")
	if not folder.is_empty() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(folder)
		for shot in game.projectiles.duplicate(): game.remove_projectile(shot)
		game.combat_presentation.clear()
		capital.health = capital.max_health
		capital.reactor_stage = 0
		capital.phase = "firefight"
		capital.animation_time = 2.4
		capital.body_position = Vector2(270,300)
		capital.refresh_artwork()
		await render_frame()
		root.get_texture().get_image().save_png(folder.path_join("01-leviathan-intact.png"))
		capital.health = 230.0
		capital.reactor_stage = 2
		capital.phase = "telegraph"
		capital.phase_time = .7
		capital.refresh_artwork(.2)
		capital.queue_redraw()
		await render_frame()
		root.get_texture().get_image().save_png(folder.path_join("02-leviathan-damaged-telegraph.png"))
		capital.hide()
		var ordinary: Node2D = game.Boss.new()
		ordinary.kind = "asteroid"
		ordinary.game = game
		game.add_child(ordinary)
		ordinary.body_position = Vector2(270,300)
		ordinary.phase = "firefight"
		ordinary.refresh_artwork()
		await render_frame()
		root.get_texture().get_image().save_png(folder.path_join("03-standard-boss-same-camera.png"))
		ordinary.free()
		capital.show()
		capital.phase = "firefight"
		capital.health = 230.0
		capital.refresh_artwork()
		var collapse: Node2D = game.gravity_fields.BossCollapse.new()
		collapse.game = game
		collapse.configure(capital)
		game.gravity_fields.add_child(collapse)
		game.gravity_fields.collapses.append(collapse)
		capital.hide()
		await render_frame()
		root.get_texture().get_image().save_png(folder.path_join("04-capital-collapse-start.png"))
		check(collapse.hull.mesh.size==Vector2.ONE*800.0 and collapse.sheet.scale==Vector2.ONE*2.5 and is_equal_approx(collapse.finish.get_shader_parameter("source_frame_size"),320.0),"capital collapse maps the full800pixel hull through a scaled continuous fracture mesh")
		collapse.step(.15)
		await render_frame()
		var before := root.get_texture().get_image()
		before.save_png(folder.path_join("05-capital-collapse-handoff.png"))
		collapse.step(0.0)
		await render_frame()
		var paused := root.get_texture().get_image()
		paused.save_png(folder.path_join("05b-capital-collapse-paused.png"))
		check(before.get_data()==paused.get_data(),"capital destruction remains pixel-identical while paused")
		collapse.step(.25)
		await render_frame()
		root.get_texture().get_image().save_png(folder.path_join("06-capital-collapse-moving.png"))
		check(collapse.age==.4 and collapse.frozen_model==model,"capital breakup advances continuously while retaining its original3D texture")
	var retained: SubViewport = model.viewport
	var texture: Texture2D = model.texture()
	old_clock = model.finish.get_shader_parameter("visual_time")
	old_pose = model.body.basis
	model.freeze()
	model.pose(100.0,0.0,true)
	check(model.viewport==retained and model.texture()==texture and model.body.basis==old_pose and is_equal_approx(model.finish.get_shader_parameter("visual_time"),old_clock),"destruction retains and freezes the live model viewport without a flat-art switch")
	print("CAPITAL GEOMETRY: %d vertices, %d triangles; extent %s"%[vertices.size(),indices.size()/3,str(high-low)])
	game.free()
	await process_frame
	print("COLOSSUS MODEL: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
