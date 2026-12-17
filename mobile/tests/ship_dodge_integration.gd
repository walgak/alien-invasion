extends SceneTree
## Exercise actual contact ordering, swept projectiles/rocks, pointer ownership
## and game pause; never substitute events for the gameplay collision paths.
var game: Node2D
var passed := 0
var failed := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: "+label)
	else:
		failed += 1
		push_error("FAIL: "+label)
func fresh() -> void:
	game.start_run()
	game.wave_timer=1000.0
	game.boss_timer=1000.0
	game.asteroid_timer=1000.0
	game.progress.vibration_enabled=false
	game.progress.screen_shake_enabled=false
func bullet(offset: float) -> void:
	game.spawn_hostile_shot(game.ship.position+Vector2(offset,-100),Vector2(0,12000))
	game.update_projectiles(1.0/60.0)
func run() -> void:
	if not OS.get_environment("ALIEN_SAVE_PATH").ends_with("ship-dodge-integration.cfg"):
		push_error("Use isolated ALIEN_SAVE_PATH ending in ship-dodge-integration.cfg")
		quit(1)
		return
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	fresh()
	bullet(30.0)
	check(game.ship.dodge_duration>0.0 and game.lives==3,"a high-speed wing-only bullet sweep starts a visual dodge without losing health")
	fresh()
	bullet(0.0)
	check(game.ship.dodge_duration==0.0 and game.lives==2,"core bullet collision resolves damage before any dodge request")
	fresh()
	game.combat.shield_time=10.0
	bullet(30.0)
	check(game.ship.dodge_duration==0.0 and game.lives==3,"shield interception does not also request a hull dodge")
	fresh()
	game.spawn_asteroid(game.ship.position+Vector2(51,-150),Vector2(0,18000),20.0,5)
	game.update_asteroids(1.0/60.0)
	check(game.ship.dodge_duration>0.0 and game.state==game.State.PLAYING,"fast asteroid sweep past a wing preserves the run and animates a dodge")
	fresh()
	game.spawn_asteroid(game.ship.position+Vector2(20,-150),Vector2(0,18000),20.0,5)
	game.update_asteroids(1.0/60.0)
	check(game.ship.dodge_duration==0.0 and game.state==game.State.LOST,"lethal asteroid core strike cannot be dodged cosmetically")
	fresh()
	game.combat.press(3,game.ship.position)
	game.combat.move(3,game.ship.position+Vector2(170,0))
	check(not game.ship.swipe_samples.is_empty(),"the controlling finger contributes real swipe displacement")
	bullet(30.0)
	check(game.ship.dodge_turns==2,"rapid long controlled swipe amplifies a real near-miss into two rolls")
	game.ship.update_damage_visual(0.2)
	var pose: Transform2D=game.ship.dodge_transform
	var age: float=game.ship.dodge_age
	game.pause_run()
	game._physics_process(1.0)
	game._process(1.0)
	check(game.ship.dodge_transform==pose and game.ship.dodge_age==age,"pausing the real game freezes the visual dodge")
	fresh()
	game.combat.press(4,game.ship.position)
	game.combat.move(8,game.ship.position+Vector2(170,0))
	check(game.ship.swipe_samples.is_empty(),"a second unowned finger cannot amplify the visual maneuver")
	game.free()
	await process_frame
	print("SHIP DODGE INTEGRATION: %d passed; %d failed"%[passed,failed])
	quit(0 if failed==0 else 1)
