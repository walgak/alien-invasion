extends SceneTree
var game: Node2D
var failures := 0
var checks := 0
func _initialize(): run.call_deferred()
func check(ok: bool, note: String):
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+note)
func fresh():
	game.missions.active=false
	game.tutorial.active=false
	game.progress.difficulty="extreme_easy"
	game.start_run()
	game.wave_timer=10000
	game.asteroid_timer=10000
	game.boss_timer=10000
func tick(seconds: float):
	for i in range(ceili(seconds*60)): game.flight_hints.step(1.0/60.0)
func aliens(count: int, y: float=240.0):
	for i in range(count): game.spawn_enemy(game.screen_to_world(Vector2(70+i*55,y)),Vector2.ZERO)
func run():
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/flight-hints-record.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	fresh()
	aliens(1)
	tick(2.5)
	check(game.flight_hints.message.is_empty(),"Launch stays clear before the first reminder")
	tick(1.0)
	check(game.flight_hints.current=="start","Opening reminder teaches targeted cannons")
	var age: float=game.flight_hints.age
	game.pause_run()
	tick(4.0)
	game.interface._process(0.1)
	check(game.flight_hints.age==age and not game.interface.hint_label.visible,"Pause hides advice and freezes its reading time")
	game.resume_run()
	tick(0.5)
	game.interface._process(0.1)
	check(game.interface.hint_label.visible and game.interface.hint_label.mouse_filter==Control.MOUSE_FILTER_IGNORE,"Hint never captures the steering finger")
	check(game.interface.hint_label.position.y > game.top_inset and game.interface.hint_label.get_rect().end.y < game.flight_bounds().position.y,
		"Hint stays below the score and above the flight corridor")
	tick(6.0)
	check(game.flight_hints.message.is_empty(),"Advice fades and clears after its reading window")
	fresh()
	aliens(1)
	tick(5)
	check(game.flight_hints.message.is_empty(),"Opening cannon reminder does not repeat on every retry")
	fresh()
	aliens(6)
	tick(3.5)
	check(game.flight_hints.current=="crowd","Crowded screen suggests the cannon volley")
	game.combat.missiles=0
	tick(0.3)
	check(game.flight_hints.message.is_empty(),"Spending ammunition removes advice that can no longer be followed")
	game.combat.missiles=30
	tick(30)
	check(game.flight_hints.message.is_empty(),"Same hint does not repeat throughout one flight")
	fresh()
	aliens(5)
	game.combat.missiles=2
	tick(3.5)
	check(game.flight_hints.current=="last_cannons" and "one" in game.flight_hints.message,"Low stock suggests individual shots, never an unavailable volley")
	fresh()
	var low_scout: Node2D = game.spawn_enemy(game.screen_to_world(Vector2(70,game.arena.y-165.0)),Vector2.ZERO)
	check(not game.flight_hints.candidates().has("escape"),"A nearby stationary scout does not trigger an exit hint")
	low_scout.velocity = Vector2.DOWN*150.0
	low_scout.update_escape_warning(1.0/60.0,game.arena.y,false)
	tick(3.5)
	check(game.flight_hints.current=="escape","A scout nearing escape prompts a targeted cannon")
	fresh()
	aliens(6)
	game.combat.missiles=0
	game.combat.electron_stock=1
	tick(3.5)
	check(game.flight_hints.current=="electron","Stored electron weapon is suggested for a crowded field")
	fresh()
	game.begin_boss("comet")
	var forge_hints: Dictionary = game.flight_hints.candidates()
	check(forge_hints.has("forge") and not forge_hints.has("guards"), "Comet Forge guidance describes its exposed comet rim")
	fresh()
	aliens(6)
	game.tutorial.active=true
	tick(8)
	check(game.flight_hints.message.is_empty(),"Tutorial instructions never compete with hints")
	game.tutorial.active=false
	game.death_time=1
	tick(8)
	check(game.flight_hints.message.is_empty(),"Death visuals never trigger hints")
	fresh()
	game.missions.begin(0)
	aliens(1)
	game.flight_hints.intro_shown=false
	tick(4)
	check(game.flight_hints.message.is_empty(),"Opening advice respects a mission's optional cannon-saving goal")
	game.missions.completing=true
	check(not game.flight_hints.allowed(),"Mission completion cushion stays free of hints")
	fresh()
	check(game.flight_hints.seen.is_empty() and game.flight_hints.message.is_empty(),"New flight clears old situational advice")
	for mode in ["easy","normal","hard","extreme"]:
		fresh()
		game.run_difficulty=mode
		aliens(6)
		tick(5)
		check(game.flight_hints.displayed_text().is_empty(),mode+" never gives hints during active combat")
		for enemy in game.enemies.duplicate(): game.remove_enemy(enemy)
		game.recovery_time=3.0
		tick(0.5)
		check(not game.flight_hints.displayed_text().is_empty(),mode+" shows a tip in the quiet three-second recovery")
		game.recovery_time=0.0
		tick(0.1)
		check(game.flight_hints.displayed_text().is_empty(),"Tip disappears before "+mode+" combat resumes")
	print("FLIGHT HINTS: %d checks, %d failures"%[checks,failures])
	game.free()
	await process_frame
	quit(1 if failures else 0)
