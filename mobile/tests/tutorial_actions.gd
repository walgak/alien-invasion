extends SceneTree
var game: Node2D
var failures := 0
var checks := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, description: String) -> void:
	checks += 1
	print("PASS: " if ok else "FAIL: ",description)
	if not ok: failures += 1
func tick(seconds: float) -> void:
	for i in range(ceili(seconds*60)):
		game._physics_process(1.0/60.0)
		game._process(1.0/60.0)
func press(at: Vector2) -> void:
	var input := InputEventScreenTouch.new()
	input.index=0
	input.position=at
	input.pressed=true
	game.tutorial.accept_input(input)
	game.combat.press(0,at)
func tap(at: Vector2) -> void:
	press(at)
	game.combat.release(0,at)
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/tutorial-actions-record.cfg")
	DirAccess.remove_absolute("/tmp/tutorial-actions-record.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	game.start_run()
	game.tutorial.begin()
	var ship_id: int = game.ship.get_instance_id()
	var previous_elapsed := 0.0
	var previous_visual: float = game.visual_time
	for lesson in range(game.tutorial.FULL_TRAINING.size()):
		var stage: int = game.tutorial.FULL_TRAINING[lesson]
		check(game.tutorial.stage==stage and game.tutorial.waiting and not game.tutorial.transitioning,"Lesson %d arrives paused and ready"%(lesson+1))
		game.tutorial.start_practice()
		check(not game.tutorial.panel.visible,"Practice hides instruction card")
		match stage:
			0:
				press(game.ship.position)
				game.combat.move(0,game.ship.position+Vector2(97,-36))
				tick(5)
			1:
				tick(4.0)
				check(game.tutorial.actions("alien_escaped")==1 and game.lives==3 and game.ship.visible and game.projectiles.is_empty(),"Escaped scout demonstrates a missed interception without attacking the ship")
				check(game.tutorial.debrief.visible and "100 points" in game.tutorial.debrief_copy.text and game.tutorial.cushion_age<game.tutorial.CUSHION_SECONDS,"Escape debrief explains the missed rewards during the reading window")
			2,8:
				for i in range(6):
					tap(game.ship.position)
					tick(0.1)
			3:
				press(game.screen_to_world(game.interface.gravity_button.position+Vector2(25,25)))
				game.combat.release(0,game.ship.position)
				game.interface.activate_special("gravity")
				tap(game.screen_to_world(Vector2(270,400)))
				tick(0.8)
			4:
				press(game.ship.position)
				game.combat.move(0,game.ship.position+Vector2(80,0))
				tick(0.15)
				game.combat.release(0,game.ship.position)
				tick(7)
			5,6:
				game.interface.activate_special("laser")
				press(game.ship.position)
				tick(4)
			7:
				press(game.ship.position)
				game.combat.move(0,game.ship.position+Vector2(88,0))
				tick(0.5)
			9:
				game.interface.activate_special("cannon")
				tick(1.8)
				check(game.tutorial.actions("cannon_volley") == 1 and game.tutorial.actions("enemy_destroyed") == 3,
					"Cannon lesson waits for the live volley to intercept all three scouts")
			10:
				game.interface.activate_special("electron")
				tick(0.22)
				check(game.tutorial.actions("electron_fired") == 1 and game.tutorial.actions("enemy_destroyed") == 0,
					"Electron lesson shows the stun before the delayed explosions")
				tick(1.45)
				check(game.tutorial.actions("enemy_destroyed") == 4, "Electron lesson waits for every scout to detonate")
		check(game.tutorial.resolving or game.tutorial.transitioning or game.tutorial.stage!=stage,"Lesson %d validates the actual action"%(lesson+1))
		for frame in range(1100):
			if not game.tutorial.active or (game.tutorial.stage!=stage and not game.tutorial.transitioning): break
			tick(1.0/60.0)
		check(game.ship.get_instance_id()==ship_id and game.elapsed>=previous_elapsed and game.visual_time>previous_visual,"Lesson %d preserves the live flight and clocks"%(lesson+1))
		previous_elapsed=game.elapsed
		previous_visual=game.visual_time
		await process_frame
	check(game.tutorial.attempts==0,"All eleven lessons are achievable consecutively without recovery")
	check(not game.tutorial.active and game.state==game.State.PAUSED and game.interface.frontend.page=="tutorial_complete","Completion offers a choice instead of starting a run")
	check(game.progress.tutorial_completed and game.progress.onboarding_seen,"Completion persists onboarding")
	check(game.projectiles.is_empty() and game.enemies.is_empty() and game.lingering_wells.is_empty(),"Completion retires all practice threats")
	# A retry fades the current world instead of jumping to a new run.
	game.start_run()
	game.tutorial.begin()
	game.tutorial.waiting=false
	game.run_events["alien_escaped"]=1
	var before: Vector2=game.ship.position
	game.tutorial.step(0.02)
	check(game.tutorial.resolving and game.tutorial.attempts==1 and game.ship.position==before,"Retry begins in place")
	tick(0.5)
	check(game.tutorial.resolving and game.tutorial.stage==0,"Retry retains a readable transition interval")
	tick(6.0)
	check(game.tutorial.waiting and game.tutorial.stage==0 and not game.tutorial.transitioning and game.enemies.size()==1,"Retry restores one clean practical encounter")
	game.tutorial.finish(false)
	check(game.state==game.State.MENU and not game.tutorial.active,"Skip returns home")
	game.progress.tutorial_completed = false
	game.start_run()
	game.tutorial.begin(true)
	check(game.tutorial.route == [0,1,9,10,2] and "1 / 5" in game.tutorial.copy.text,
		"First flight teaches movement, escape, both emergency weapons and gravity in five lessons")
	game.tutorial.retire_practice()
	game.tutorial.stage = 2
	game.tutorial.prepare()
	game.tutorial.start_practice()
	for i in range(6):
		tap(game.ship.position)
		tick(0.1)
	tick(12.0)
	check(not game.tutorial.active and game.interface.frontend.page == "tutorial_complete"
		and game.progress.onboarding_seen and not game.progress.tutorial_completed,
		"Finishing essentials offers an immediate flight and keeps full practice available")
	print("TUTORIAL ACTIONS: %d checks, %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
