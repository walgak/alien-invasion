extends SceneTree
## Inventory reservations and real gravity motion, with disposable progress.
var game: Node2D
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, description: String) -> void:
	checks += 1
	if value:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func fresh() -> void:
	game.start_run()
	game.wave_timer = 10000.0
	game.asteroid_timer = 10000.0
	game.boss_timer = 10000.0
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.ship.invulnerable = 0.0

func launch(at: Vector2) -> Node2D:
	game.combat.arm_gravity()
	game.combat.queue_gravity(at)
	game.combat.step(game.combat.GRAVITY_PREPARATION)
	return game.lingering_wells.back()

func run() -> void:
	if not OS.get_environment("ALIEN_SAVE_PATH").ends_with("gravity-ammunition-record.cfg"):
		push_error("Use a disposable gravity-ammunition-record.cfg save.")
		quit(1)
		return
	root.size = Vector2i(540, 960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	fresh()
	game.combat.add_gravity_charge(47.0)
	game.interface.refresh_special_buttons()
	check(game.combat.gravity_shots() == 4 and game.interface.gravity_button.count == "4", "HUD shows four ready shots, never duration seconds")
	check(is_equal_approx(game.interface.gravity_button.progress, 0.7), "circular indicator shows seven of ten kills toward the next shot")
	game.combat.arm_gravity()
	game.combat.queue_gravity(Vector2(270, 400))
	check(game.combat.pending_gravity_units == 10.0 and game.combat.gravity_charge == 47.0, "preparation reserves only one shot without spending it")
	game.combat.add_gravity_charge(2.0)
	game.combat.step(game.combat.GRAVITY_PREPARATION)
	check(game.lingering_wells.size() == 1 and game.combat.gravity_charge == 39.0 and game.combat.gravity_shots() == 3, "launch retains three shots and partial progress earned during preparation")
	var first: Node2D = game.lingering_wells[0]
	first.step(1.0)
	check(first.phase == "active" and first.charge == 1.0 and is_equal_approx(first.remaining, 3.0), "one near shot opens a compact three-second well")
	check(not game.combat.arm_gravity() and game.combat.gravity_charge == 39.0, "stored ammunition does not bypass unshielded gravity resistance")
	game.combat.shield_time = 10.0
	var second: Node2D = launch(Vector2(430, 350))
	check(second != first and game.combat.gravity_charge == 29.0, "a shielded second launch spends a separate shot")
	game.combat.arm_gravity()
	game.combat.queue_gravity(Vector2(150, 300))
	game.pause_run()
	check(game.combat.pending_gravity_time < 0.0 and game.combat.gravity_charge == 29.0, "pausing returns the third shot reservation and preserves partial charge")
	var remaining: float = first.remaining
	game._physics_process(2.0)
	check(first.remaining == remaining, "pausing freezes already opened well lifetime")
	fresh()
	game.combat.add_gravity_charge(100.0)
	check(game.combat.gravity_shots() == 5 and game.combat.gravity_charge == 50.0, "the ammo bank caps at five independent shots")
	check(game.combat.gravity_reload_progress() == 1.0, "a full bank keeps the circular indicator full")
	for index in range(5):
		launch(Vector2(100 + index * 60, 350))
	check(game.combat.gravity_charge == 0.0 and game.lingering_wells.size() == 5 and not game.combat.arm_gravity(), "five stored shots can be launched independently and a sixth is unavailable")
	game.combat.add_gravity_charge(9.0)
	check(game.combat.gravity_shots() == 0 and not game.combat.arm_gravity(), "partial charge alone cannot fire")
	game.combat.add_gravity_charge()
	check(game.combat.gravity_shots() == 1 and game.combat.arm_gravity(), "the tenth charge completes exactly one new shot")
	check(game.combat.gravity_reload_progress() == 0.0, "completing a shot starts a fresh refill ring while retaining its ready count")

	for hz in [30, 60, 120]:
		fresh()
		game.combat.add_gravity_charge(10.0)
		var far: Node2D = launch(Vector2(270, 100))
		far.step(1.0)
		var budget: float = far.remaining
		check(budget > far.MIN_LIFETIME + 3.0 and far.lifetime_initialized, "far well initializes a capture travel budget plus grace at %d Hz" % hz)
		var delta := 1.0 / float(hz)
		for frame in range(int(ceil(budget * hz))):
			game.gravity_fields.apply_player_force(delta)
			if game.state != game.State.PLAYING or far.is_queued_for_deletion(): break
			far.step(delta)
		check(game.lives == 0 and game.state == game.State.LOST and far.remaining > 3.0, "unresisted bottom-to-top pull reaches the horizon before expiry at %d Hz" % hz)

	fresh()
	game.combat.add_gravity_charge(10.0)
	var resisted: Node2D = launch(Vector2(270, 100))
	resisted.step(1.0)
	var duration: float = resisted.remaining
	var origin: Vector2 = game.ship.position
	for frame in range(int(ceil(duration * 60.0)) + 2):
		resisted.resist()
		game.gravity_fields.apply_player_force(1.0 / 60.0)
		if resisted.is_queued_for_deletion(): break
		resisted.step(1.0 / 60.0)
	check(resisted.phase == "finished" and game.lives == 3 and game.ship.position.is_equal_approx(origin), "resistance still wins: far well expires without continual lifetime top-ups")
	fresh()
	game.combat.add_gravity_charge(10.0)
	var near: Node2D = launch(game.ship.position - Vector2(0, 250))
	near.step(1.0)
	var near_duration: float = near.remaining
	game.ship.position = Vector2(270, 950)
	near.ensure_capture_duration()
	check(near_duration == 3.0 and near.remaining == 3.0, "a nearby well keeps its original lifetime even if the ship later moves away")
	print("GRAVITY AMMUNITION: %d checks, %d failures" % [checks, failures])
	game.free()
	await process_frame
	quit(1 if failures > 0 else 0)
