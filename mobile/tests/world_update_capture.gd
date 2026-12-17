extends SceneTree
## Actual GPU proof of parallel guns and live traffic during a black-hole event.
var game: Node2D
var destination := ""

func _initialize() -> void: run.call_deferred()

func capture(name: String) -> void:
	game.interface.refresh()
	game.refresh_space()
	game.queue_redraw()
	for frame in range(5):
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(destination.path_join(name+".png"))

func run() -> void:
	destination = OS.get_environment("ALIEN_CAPTURE_DIR")
	if destination.is_empty() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(destination)
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/world-update-capture-record.cfg")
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
	game.weapons.level = 4
	game.ship.weapon_level = 4
	game.ship.animate(0.1)
	game.combat.press(0,game.ship.position)
	for row in range(5):
		game.weapons.fire(game)
		for shot in game.projectiles:
			if shot.position.y>game.ship.position.y-30:
				shot.position.y -= float(row)*115.0+45.0
	for index in range(5):
		var alien: Node2D = game.spawn_enemy(Vector2(80+index*95,230+sin(index)*60),Vector2.ZERO)
		alien.update_damage_visual(0.2)
	for index in range(3):
		var rock: Node2D = game.spawn_asteroid(Vector2(90+index*170,440+index*35),Vector2.ZERO,31)
		rock.advance(0.3,game.ship.position)
	game.ship.engine_burn.advance(0.3)
	await capture("01-parallel-plasma-and-fleet")
	game.start_run("black")
	game.visual_time = 42.0
	game.combat.shield_time = 999
	game.boss.phase = "active"
	game.boss.well_position = Vector2(270,300)
	game.boss.well_duration = 45
	game.boss.cannon_active = false
	game.boss.refresh_artwork(0.2)
	for index in range(5):
		var alien: Node2D = game.spawn_enemy(Vector2(90+index*92,380+sin(index)*65),Vector2(0,-35))
		game.black_hole_traffic.affect(alien,alien.position,0.1)
		alien.update_damage_visual(0.2)
	for index in range(3):
		var rock: Node2D = game.spawn_asteroid(Vector2(130+index*140,490+index*35),Vector2(0,-70),31)
		rock.advance(0.3,game.ship.position)
	game.black_hole_traffic.step(0.8)
	game.ship.animate(0.1)
	game.ship.engine_burn.advance(0.3)
	await capture("02-black-hole-traffic")
	game.free()
	await process_frame
	print("WORLD UPDATE CAPTURE: completed")
	quit()
