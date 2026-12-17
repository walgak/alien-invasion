extends SceneTree
## Exercise the real game's render clock across pause, tutorial and launch.
var game: Node2D
var failed := 0
var checks := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: failed += 1
	print("PASS: " if ok else "FAIL: ",note)

func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/flight-plane-integration-record.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game._process(0.1)
	check(game.flight_fog.clock>0.0,"Home ship drifts in the same advancing fog world")
	var travel: float = game.flight_fog.travel
	game.start_run()
	check(is_equal_approx(game.flight_fog.travel,travel),"Starting flight preserves cloud positions")
	game.combat.warp_pulses.append({"at":game.ship.position,"age":0.0})
	game._process(0.1)
	check(is_equal_approx(game.combat.warp_pulses[0].age,0.1),"Game render cadence advances one tap front")
	check(game.space_folds.tap_ripple_count==1,"Tap front reaches actual sky shader")
	check(game.flight_fog.travel>travel,"Flight advances local cloud travel")
	check(game.flight_fog.base_surface.z_index<game.ship.z_index and game.flight_fog.veil_surface.z_index>game.ship.z_index,"Cloud surfaces straddle the player's plane")
	game.pause_run()
	var clock: float = game.flight_fog.clock
	travel = game.flight_fog.travel
	var age: float = game.combat.warp_pulses[0].age
	for frame in range(30): game._process(1.0/30.0)
	check(is_equal_approx(clock,game.flight_fog.clock) and is_equal_approx(travel,game.flight_fog.travel),"Pause freezes the fog clock and displacement")
	check(is_equal_approx(age,game.combat.warp_pulses[0].age),"Pause cancels touches without cancelling or aging a launched ripple")
	game.resume_run()
	game._process(0.1)
	check(game.flight_fog.clock>clock and game.combat.warp_pulses[0].age>age,"Resume continues both effects from their frozen positions")
	game.tutorial.active = true
	game.tutorial.waiting = true
	game.tutorial.transitioning = false
	game.tutorial.resolving = false
	clock = game.flight_fog.clock
	age = game.combat.warp_pulses[0].age
	game._process(0.1)
	check(is_equal_approx(clock,game.flight_fog.clock) and is_equal_approx(age,game.combat.warp_pulses[0].age),"A tutorial instruction card freezes both flight effects")
	game.tutorial.active = false
	game.tutorial.waiting = false
	game.state = game.State.LOST
	game._process(1.2)
	check(game.combat.warp_pulses.is_empty(),"Completed-run ripples expire instead of remaining stuck")
	travel = game.flight_fog.travel
	game.show_title()
	check(game.flight_fog.wakes.is_empty() and game.combat.warp_pulses.is_empty(),"Return Home clears local wakes and tap fronts")
	check(is_equal_approx(travel,game.flight_fog.travel),"Return Home preserves the seamless cloud world")
	game.queue_free()
	await process_frame
	print("FLIGHT PLANE INTEGRATION: ",checks," checks; failed=",failed)
	quit(1 if failed else 0)
