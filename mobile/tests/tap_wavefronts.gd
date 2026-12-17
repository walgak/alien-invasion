extends SceneTree
## Exercise real input, display-time waves, and render-pool priorities together.
var game: Node2D
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ")+label)
	if not ok: failures += 1

func add_well(at: Vector2) -> Node2D:
	var well: Node2D = game.PlayerWell.new()
	well.game = game
	well.phase = "active"
	well.remaining = 20.0
	well.well_position = at
	game.add_child(well)
	game.lingering_wells.append(well)
	return well

func run() -> void:
	if not OS.get_environment("ALIEN_SAVE_PATH").ends_with("tap-wavefronts-record.cfg"):
		quit(1)
		return
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.start_run()
	var well := add_well(Vector2(270,350))
	var origin: Vector2 = game.ship.position
	game.combat.press(1,Vector2(110,450))
	check(game.combat.warp_pulses.size()==1 and game.combat.warp_pulses[0].at==origin, "one accepted tap starts at the ship, not at the finger")
	check(is_equal_approx(well.neutralise_time,0.25) and game.combat.shield_time==0.0, "tap retains short resistance without adding shield time")
	well.neutralise_time = 0.1
	game.combat.press(1,Vector2(110,450))
	game.combat.step(0.05)
	check(game.combat.warp_pulses.size()==1 and is_equal_approx(well.neutralise_time,0.1), "a held pointer neither repeats waves nor refreshes resistance")
	check(game.combat.warp_pulses[0].age==0.0, "physics equipment tick does not double-advance display waves")
	game.combat.release(1,Vector2(110,450))
	game.combat.advance_tap_ripples(0.2)
	game.ship.position += Vector2(40,0)
	var front: Vector4 = game.combat.tap_ripple_parameters()[0]
	check(Vector2(front.x,front.y)==origin and is_equal_approx(front.z,96.0) and front.w>0.99, "released wave expands from its original ship position")
	game.combat.press(2,Vector2(110,450))
	game.combat.release(2,Vector2(110,450))
	game.combat.advance_tap_ripples(0.1)
	game.combat.press(3,Vector2(110,450))
	game.combat.release(3,Vector2(110,450))
	game.combat.advance_tap_ripples(0.08)
	var fronts: PackedVector4Array = game.combat.tap_ripple_parameters()
	check(fronts.size()==3 and is_equal_approx(fronts[0].z-fronts[1].z,96.0) and is_equal_approx(fronts[1].z-fronts[2].z,48.0), "twice-faster taps produce twice-denser independent wavefronts")
	var age: float = game.combat.warp_pulses[0].age
	game.pause_run()
	game._process(0.4)
	check(game.combat.warp_pulses.size()==3 and game.combat.warp_pulses[0].age==age, "pause releases input but freezes all existing waves")
	game.resume_run()
	game._process(0.1)
	check(is_equal_approx(game.combat.warp_pulses[0].age,age+0.1), "resume advances waves once at render cadence")
	game.tutorial.active = true
	game.tutorial.waiting = true
	game.tutorial.transitioning = false
	game.tutorial.resolving = false
	age = game.combat.warp_pulses[0].age
	game._process(0.2)
	check(game.combat.warp_pulses[0].age==age, "tutorial reading pauses also freeze waves")
	game.tutorial.active = false
	game.tutorial.waiting = false
	for i in range(20):
		game.combat.press(100+i,Vector2(110,450))
		game.combat.release(100+i,Vector2(110,450))
	check(game.combat.warp_pulses.size()==game.combat.MAX_TAP_RIPPLES, "rapid input retains a bounded pool of the newest waves")
	for i in range(8): add_well(Vector2(80+i*40,300))
	game.refresh_space()
	check(game.space_folds.lens_count==8 and game.space_folds.tap_ripple_count==16, "full well pool cannot starve the independent tap pool")
	game.state = game.State.LOST
	game._process(game.combat.TAP_RIPPLE_SECONDS)
	check(game.combat.warp_pulses.is_empty(), "released waves expire even if flight ends")
	game.start_run()
	add_well(Vector2(270,350))
	game.combat.press(7,Vector2(110,450))
	game.start_run()
	game.refresh_space()
	check(game.combat.warp_pulses.is_empty() and game.space_folds.tap_ripple_count==0, "new run clears waves and renderer state")
	game.free()
	await process_frame
	print("TAP WAVEFRONTS: %d failures" % failures)
	quit(0 if failures==0 else 1)
