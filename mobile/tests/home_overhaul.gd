extends SceneTree
var game: Node2D
var failures := 0
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
	else: print("PASS: "+description)
func tick(seconds: float) -> void:
	for i in range(ceili(seconds*60)):
		game._physics_process(1.0/60.0)
		game._process(1.0/60.0)
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/home-overhaul-record.cfg")
	DirAccess.remove_absolute("/tmp/home-overhaul-record.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	var front = game.interface.frontend
	check(not game.progress.onboarding_seen,"New install has pending onboarding")
	check(front.buttons[0].visible and front.buttons[1].text=="Settings" and front.buttons[1].visible and front.buttons[2].text=="Pilot Log" and front.buttons[2].visible and not game.interface.primary.visible,"Home contains infinite flight, Settings and the Pilot Log")
	var ship_id: int = game.ship.get_instance_id()
	var from: Vector2 = game.ship.position
	game.begin_launch()
	tick(0.4)
	check(game.state==game.State.TRANSITION and game.ship.position.y>from.y and game.ship.position.y<game.cruise_position().y,"Launch smoothly interpolates ship")
	tick(0.42)
	check(game.state==game.State.PLAYING and game.ship.get_instance_id()==ship_id,"Launch preserves ship and starts play")
	for level in [4,2,1]:
		game.weapons.level = level
		game.lives = 3
		game.ship.invulnerable = 0
		game.damage_ship()
		check(game.weapons.level==(2 if level==4 else level-1),"Lost life downgrades guns from %d"%level)
	game.ship.invulnerable=0
	game.weapons.level=4
	game.combat.laser_stock=1
	game.combat.activate_laser()
	game.damage_ship()
	check(game.combat.previous_weapon==2 and game.weapons.level==3,"Laser keeps downgraded permanent weapon underneath")
	game.start_run()
	game.spawn_enemy_group()
	var first_quiet := true
	for enemy in game.enemies: first_quiet = first_quiet and not enemy.can_shoot
	check(first_quiet,"First wave does not shoot")
	game.clear_hazards()
	game.spawn_enemy_group()
	check(game.enemies[0].can_shoot,"Second wave guarantees a shooter below 10 percent")
	var initial_chance: float = game.alien_shooter_chance()
	game.bosses_defeated=4
	check(game.alien_shooter_chance()>initial_chance,"Shooter chance ramps early")
	game.start_run("black")
	check(game.boss.max_health==175,"First boss has five times original HP")
	game.start_run()
	game.bosses_defeated=100000
	game.begin_boss("white")
	check(game.boss.max_health==495,"Boss health cap is five times original")
	game.start_run()
	game.combat.missiles=0
	game.interface.activate_special("cannon")
	check(game.state==game.State.PAUSED and front.page=="reward","Empty supply pauses and opens resupply")
	front.activate(0)
	check(game.combat.missiles==0 and front.preview_message.contains("not connected"),"Ad preview does not invent rewards")
	game.show_title()
	game.progress.unlocked_mission=12
	game.progress.mission_medals["legacy@normal"]=7
	front.activate(1)
	front._process(0.2)
	check(front.page=="settings" and front.blur_amount>0,"Settings remains accessible with background blur")
	front.open_page("difficulty")
	check(not front.buttons[5].visible and not front.buttons[6].visible,"Difficulty has no retired campaign split controls")
	for retired in ["levels","mission_brief","mission_complete","difficulty_conflict"]:
		front.open_page(retired)
		check(front.page=="home" and front.buttons[2].text=="Pilot Log","Retired route returns to the clean home: "+retired)
	check(game.progress.unlocked_mission==12 and game.progress.mission_medals.get("legacy@normal",0)==7,"Removing campaign UI preserves previous save data")
	game.begin_launch(0)
	tick(0.85)
	check(not game.missions.active and game.encounter=="endless","Old campaign launch requests enter infinite flight")
	game.pause_run()
	front.open_page("tutorial_complete")
	var choices: Array[String] = []
	for button in front.buttons:
		if button.visible: choices.append(button.text)
	check(choices==["Infinite run","Try tutorial again","Back to Home"],"Tutorial completion offers flight, practice and home without levels")
	front.activate(1)
	check(game.state==game.State.TRANSITION and game.launch_tutorial,"Practice-again choice starts the existing smooth tutorial transition")
	tick(0.85)
	check(game.tutorial.active and game.tutorial.waiting,"Practice-again choice opens the first practical lesson")
	var elapsed: float = game.elapsed
	tick(1.0)
	check(game.elapsed==elapsed and game.tutorial.stage==0,"Tutorial pauses until a practical attempt")
	game.tutorial.finish(false)
	var saved = load("res://scripts/progress.gd").new()
	check(saved.onboarding_seen and not saved.tutorial_completed,"Skip persists without claiming completion")
	print("HOME OVERHAUL: %d checks, %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
