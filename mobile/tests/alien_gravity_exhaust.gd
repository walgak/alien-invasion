extends SceneTree
## Exercise the actual shared attitude pass, including the ambient boss pull.
var game: Node2D
var checks := 0
var failures := 0
var destination := ""

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+label)

func well(kind: String) -> Node2D:
	var field: Node2D = game.Boss.new()
	field.game = game
	field.kind = kind
	field.lingering = true
	field.phase = "active"
	field.well_position = Vector2(270,290)
	field.well_duration = 60.0
	game.add_child(field)
	game.lingering_wells.append(field)
	return field

func render() -> Image:
	game.interface.refresh()
	game.refresh_space()
	game.queue_redraw()
	for i in range(4):
		await process_frame
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/alien-gravity-exhaust-record.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.start_run()
	game.visual_time = 42.0
	game.wave_timer = 999
	game.boss_timer = 999
	game.asteroid_timer = 999
	var field := well("black")
	var actors: Array[Node2D] = []
	for index in range(5):
		actors.append(game.spawn_enemy(Vector2(70+index*100,490+sin(float(index))*55),Vector2.ZERO))
	game.combat.update_attitudes(1.0)
	for actor in actors:
		var name: String = actor.Artwork.Variants.NAMES[actor.visual_variant]
		var force: Vector2 = game.combat.attitude_force(actor)
		check(force.length()>0.1 and game.gravity_fields.net_force_for(actor)==Vector2.ZERO,name+" sees its actual ambient boss force without changing PlayerWell physics")
		check(Vector2.DOWN.rotated(actor.rotation).dot(-force.normalized())>0.99,name+" points its nose against the boss pull")
		check(actor.engine_burn.load_amount>0.1 and actor.engine_burn.has_gravity_center,name+" runs luminous curved exhaust while fighting boss gravity")
		check(actor.engine_burn.jet_paths.all(func(path): return not path.is_empty() and path.length>5.0),name+" keeps both finite plumes attached outside the horizon")
	destination = OS.get_environment("ALIEN_CAPTURE_DIR")
	if not destination.is_empty() and DisplayServer.get_name()!="headless":
		DirAccess.make_dir_recursive_absolute(destination)
		var image := await render()
		image.save_png(destination.path_join("01-five-hulls-fighting-gravity.png"))
		for actor in actors:
			var brightness := 0.0
			for index in range(actor.engine_burn.nozzle_positions.size()):
				var burn: Node2D = actor.engine_burn
				var point: Vector4 = burn.jet_paths[index].points[1]
				var world: Vector2 = burn.to_global(burn.nozzle_positions[index]+Vector2(point.x,point.y))
				for y in range(-5,6):
					for x in range(-5,6):
						var pixel := Vector2i(world.round())+Vector2i(x,y)
						if Rect2i(Vector2i.ZERO,image.get_size()).has_point(pixel):
							var color := image.get_pixelv(pixel)
							brightness=maxf(brightness,maxf(color.r,maxf(color.g,color.b)))
			check(brightness>0.3,"visible GPU exhaust at the projected nozzles of "+actor.Artwork.Variants.NAMES[actor.visual_variant])
		game.pause_run()
		game.interface.hide()
		var paused := await render()
		game._physics_process(1.0)
		var repeated := await render()
		check(paused.get_data()==repeated.get_data(),"pause freezes the rendered gravity plumes exactly")
		repeated.save_png(destination.path_join("02-paused-gravity.png"))
		game.interface.show()
		game.state = game.State.PLAYING
	var stopped: Node2D = actors[0]
	var clock: float = stopped.engine_burn.clock
	var angle: float = stopped.rotation
	stopped.set_meta("electron_stunned",true)
	game.combat.update_attitudes(0.3)
	check(stopped.engine_burn.clock==clock and stopped.rotation==angle,"electron stun freezes alien engine time and fighting attitude")
	stopped.remove_meta("electron_stunned")
	var count := get_node_count()
	for i in range(120): game.combat.update_attitudes(1.0/60.0)
	check(get_node_count()==count,"continuous five-hull thrust reuses all rendering nodes")
	field.phase = "firefight"
	game.combat.returns[stopped.get_instance_id()] = stopped.position+Vector2(-160,120)
	game.combat.update_attitudes(1.0)
	var recovery: Vector2 = game.combat.returns[stopped.get_instance_id()]-stopped.position
	check(stopped.engine_burn.load_target>0.4 and Vector2.DOWN.rotated(stopped.rotation).dot(recovery.normalized())>0.99,"surviving scouts keep thrust while flying back to their original position")
	game.combat.returns.clear()
	game.combat.update_attitudes(1.0)
	check(stopped.engine_burn.load_target==0.0 and stopped.engine_burn.load_amount<0.001,"finished recovery eases back to the ordinary small engine glow")
	field.phase = "active"
	field.kind = "white"
	check(game.combat.gravity_engine_load(Vector2(270,450),field)<game.combat.gravity_engine_load(Vector2(270,750),field),"white-hole engine distance response remains opposite to black-hole response")
	check(game.combat.attitude_force(stopped)==Vector2.ZERO,"unaffected white-hole bystanders do not pretend to fight a nonexistent force")
	game.lingering_wells.erase(field)
	field.queue_free()
	var player: Node2D = game.PlayerWell.new()
	player.game = game
	player.phase = "active"
	player.well_position = Vector2(270,290)
	player.remaining = 30.0
	game.add_child(player)
	game.lingering_wells.append(player)
	game.combat.update_attitudes(1.0)
	check(stopped.engine_burn.load_target>0.1 and stopped.engine_burn.has_gravity_center,"player-fired black holes retain their existing alien fighting exhaust")
	game.free()
	await process_frame
	print("ALIEN GRAVITY EXHAUST: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
