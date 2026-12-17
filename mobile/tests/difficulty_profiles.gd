extends SceneTree
var game: Node2D
var failures := 0
var checks := 0
func _initialize(): run.call_deferred()
func check(ok: bool, label: String):
	checks+=1
	if not ok: failures+=1
	print(("PASS: " if ok else "FAIL: ")+label)
func run():
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/difficulty-profiles.cfg")
	DirAccess.remove_absolute("/tmp/difficulty-profiles.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	check(game.progress.difficulty=="normal" and not game.progress.difficulty_chosen,"Fresh install awaits difficulty choice with Normal as default")
	game.interface.frontend.open_page("difficulty_first")
	game.interface.frontend.activate(game.Difficulty.ORDER.find("normal"))
	check(game.progress.difficulty_chosen and game.launch_tutorial,"First choice leads into practical onboarding")
	game.show_title()
	game.tutorial.active=false
	game.progress.onboarding_seen=true
	var previous_boss := 0.0
	var previous_wave := INF
	var previous_rock := INF
	var previous_shot := INF
	for key in ["easy","normal","hard","extreme"]:
		game.progress.difficulty=key
		game.missions.active=false
		game.start_run()
		game.rng.seed=123
		game.wave_timer=0
		game.asteroid_timer=0
		game.boss_timer=1000
		game.update_director(0.1)
		check(game.wave_timer<previous_wave and game.asteroid_timer<previous_rock,"Spawn frequency increases at "+key)
		previous_wave=game.wave_timer
		previous_rock=game.asteroid_timer
		var cadence: float=game.alien_shot_interval_scale()
		check(cadence<previous_shot,"Alien shots become more frequent at "+key)
		previous_shot=cadence
		game.begin_boss("black")
		check(game.boss.max_health>previous_boss,"Boss endurance increases at "+key)
		previous_boss=game.boss.max_health
		if key=="normal": check(game.boss.max_health==175 and is_equal_approx(cadence,1.0),"Normal retains original combat tuning")
		game.start_run()
		check(game.run_difficulty==key,"Infinite flight uses the selected profile: "+key)
		await process_frame
	game.show_title()
	game.progress.difficulty="hard"
	game.progress.last_difficulties={"mission":"normal","endless":"easy"}
	game.difficulty_ack_mode=""
	game.begin_launch(0)
	check(game.state==game.State.TRANSITION and game.interface.frontend.page=="home","Retired mode requests launch without a difficulty conflict")
	game.show_title()
	game.interface.frontend.open_page("difficulty")
	check(not game.interface.frontend.buttons[5].visible and not game.interface.frontend.buttons[6].visible,"Only one flight difficulty is exposed")
	game.progress.separate_difficulties=false
	game.progress.difficulty="normal"
	game.progress.difficulty_hint_shown.endless=false
	game.progress.early_losses.endless=0
	for loss in range(3):
		game.missions.active=false
		game.start_run()
		game.elapsed=8
		game.finish_run(false)
	check(game.suggest_difficulty and not game.loss_quip.is_empty(),"Repeated early losses offer difficulty adjustment with a cheeky comment")
	var active_profile: String=game.run_difficulty
	game.interface.frontend.open_page("difficulty")
	game.interface.frontend.difficulty_mode="endless"
	game.interface.frontend.activate(game.Difficulty.ORDER.find("easy"))
	check(game.run_difficulty==active_profile and game.progress.difficulty=="easy","Difficulty changes apply to the next flight, not mid-event")
	check(game.progress.early_losses.endless==0,"Choosing difficulty resets the early-loss prompt streak")
	var saved=load("res://scripts/progress.gd").new()
	check(saved.difficulty=="easy" and saved.difficulty_chosen,"Difficulty selection persists")
	game.progress.set_difficulty("extreme_easy","endless")
	game.missions.active=false
	game.start_run()
	var guided=game.Difficulty.profile("extreme_easy")
	var easy=game.Difficulty.profile("easy")
	check(["aliens","shots","rocks","boss","drops","shield"].all(func(axis): return guided[axis]==easy[axis]),"Extreme Easy has exactly Easy combat balance")
	var reloaded=load("res://scripts/progress.gd").new()
	check(reloaded.difficulty=="extreme_easy" and game.flight_hints.allowed(),"Extreme Easy persists and enables in-flight guidance")
	# Older split-mode records keep the chosen infinite-flight challenge and
	# archived campaign progress without exposing a second difficulty control.
	var legacy := ConfigFile.new()
	legacy.load(game.progress.save_path)
	legacy.set_value("difficulty","shared","easy")
	legacy.set_value("difficulty","separate",true)
	legacy.set_value("difficulty","endless","hard")
	legacy.set_value("difficulty","mission","extreme")
	legacy.set_value("missions","unlocked",12)
	legacy.set_value("missions","medals",{"legacy@normal":7})
	legacy.save(game.progress.save_path)
	var migrated=load("res://scripts/progress.gd").new()
	check(not migrated.separate_difficulties and migrated.difficulty=="hard","Legacy split settings preserve the infinite-flight difficulty")
	check(migrated.unlocked_mission==12 and migrated.mission_medals.get("legacy@normal",0)==7,"Retired campaign records remain intact during migration")
	print("DIFFICULTY: %d checks, %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
