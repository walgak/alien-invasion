extends SceneTree
var failures := 0
## SceneTree test entry point; defer setup until the root viewport is ready.
func _initialize() -> void:
	call_deferred("run")
## Record a readable assertion without aborting the remaining checks, so one run reports all failures.
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
	else:
		print("PASS: " + label)
## Create an isolated test game, exercise the stated behavior, and exit nonzero on a failed assertion.
func run() -> void:
	if not OS.get_environment("ALIEN_SAVE_PATH").ends_with("balance-record.cfg"):
		quit(1)
		return
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.sound.enabled = false
	game.start_run()
	check(game.difficulty_percent() == 1 and is_equal_approx(game.difficulty_scale(), 0.02), "runs begin at one percent of the difficulty scale")
	game.begin_boss("black")
	check(game.boss.max_health == 175, "first boss scales down from the 50 percent reference")
	game.boss.take_hit(10000)
	check(game.difficulty_percent() == 2, "first victory advances to two percent")
	game.start_run()
	game.bosses_defeated = 0
	game.rng.seed = 32
	var target = game.spawn_enemy(Vector2(270, 250), Vector2.ZERO)
	game.damage_target(target, "enemy", 1)
	game.damage_target(target, "enemy", 1)
	check(game.enemies.has(target) and target.health == 1, "small alien survives two single bullets")
	game.damage_target(target, "enemy", 1)
	check(not game.enemies.has(target), "third single bullet destroys the small alien")
	game.begin_boss("black")
	check(game.boss.max_health == 175, "first boss has five times its previous health")
	game.bosses_defeated = 50
	check(game.difficulty_percent() == 51 and is_equal_approx(game.difficulty_scale(), 1.02), "one victory increases difficulty from 50 to 51 percent")
	game.begin_boss("white")
	check(game.boss.max_health > 100 and game.boss.max_health < 500, "next boss health follows the 51 percent scale with integer rounding")
	game.bosses_defeated = 99
	check(game.difficulty_percent() == 100 and game.difficulty_scale() == 2.0, "100 percent difficulty is twice the starting baseline")
	game.start_run()
	game.bosses_defeated = 49
	var zigzags := 0
	for i in range(100):
		var alien = game.spawn_enemy(Vector2(270, 250), Vector2.DOWN * 100)
		zigzags += int(alien.zigzag)
		check(alien.shot_timer >= 1.1 * game.alien_shot_interval_scale() and alien.shot_timer <= 2.0 * game.alien_shot_interval_scale(), "initial firing interval follows the difficulty ramp")
		game.remove_enemy(alien)
	check(zigzags > 25 and zigzags < 65, "waves mix zigzag and straight aliens")
	var alien = game.spawn_enemy(Vector2(270, 250), Vector2.DOWN * 100)
	alien.zigzag = true
	alien.phase = 0
	alien.advance(0.3)
	var right: float = alien.position.x
	alien.advance(1.0)
	check(right > 270 and alien.position.x < right, "zigzag reverses horizontal direction")
	game.start_run()
	var drops := 0
	for i in range(1000):
		game.maybe_drop_pickup(Vector2(270,300))
		for drop in game.pickups.duplicate():
			check(drop.kind in ["weapon","life","shield","missiles"], "swarm rewards remain ordinary support pickups")
			drops += 1
			game.pickups.erase(drop)
			drop.queue_free()
	check(drops == 100, "every tenth alien awards one support pickup")
	game.free()
	await process_frame
	quit(0 if failures == 0 else 1)
