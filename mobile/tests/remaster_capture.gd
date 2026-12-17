extends SceneTree
## Deterministic actual-GPU review frames; never touches a player's save.
var game: Node2D
var folder := ""
func _initialize() -> void: run.call_deferred()
func capture(label: String) -> void:
	game.interface.refresh()
	game.refresh_space()
	game.queue_redraw()
	for frame in range(4):
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label+".png"))
func run() -> void:
	folder = OS.get_environment("ALIEN_CAPTURE_DIR")
	if folder.is_empty() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/remaster-review-record.cfg")
	DirAccess.remove_absolute("/tmp/remaster-review-record.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.progress.onboarding_seen = true
	game.progress.unlocked_mission = 19
	game.visual_time = 42.0
	game.show_title()
	game.ship.animate(0.1)
	game.ship.engine_burn.advance(0.15)
	await capture("01-home")
	for page in ["levels","settings"]:
		game.interface.frontend.open_page(page)
		game.interface.frontend._process(0.5)
		await capture("02-"+page)
	game.start_run()
	game.visual_time = 42.0
	game.elapsed = 24.0
	game.score = 12480
	game.weapons.level = 4
	game.ship.weapon_level = 4
	game.ship.animate(0.1)
	game.combat.laser_stock = 2
	game.combat.gravity_charge = 27
	game.combat.press(0,game.ship.position)
	for y in range(4):
		for x in range(3):
			game.weapons.fire(game)
			for shot in game.projectiles:
				if shot.position.y>game.ship.position.y-30:
					shot.position.y -= float(y)*120.0+35.0
	for i in range(6):
		var alien: Node2D = game.spawn_enemy(Vector2(90+i*68,200+sin(float(i)*0.85)*80),Vector2(0,80))
		alien.update_damage_visual(0.15)
		alien.queue_redraw()
		if i%2==0: game.spawn_hostile_shot(alien.position+Vector2(0,60),Vector2(0,250))
	game.spawn_asteroid(Vector2(90,530),Vector2(0,160),31)
	game.spawn_pickup(Vector2(175,520),"shield",true)
	game.spawn_pickup(Vector2(355,415),"weapon",true)
	game.ship.engine_burn.advance(0.2)
	await capture("03-flight")
	game.destroy_enemy(game.enemies[2])
	game._process(0.08)
	await capture("03-impact")
	game.pause_run()
	game.interface.frontend._process(0.5)
	await capture("04-pause")
	for kind in ["black","white","asteroid","comet"]:
		game.start_run(kind)
		game.visual_time = 42.0
		for step in range(96): game.boss.step(1.0/60.0)
		game.boss.refresh_artwork(0.2)
		game.boss.health = game.boss.max_health*0.45
		game.boss.refresh_artwork(1.0)
		game.ship.animate(0.1)
		game.ship.engine_burn.advance(0.15)
		await capture("05-boss-"+kind)
	game.free()
	await process_frame
	print("REMASTER CAPTURE: completed")
	quit()
