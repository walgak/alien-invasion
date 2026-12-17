extends SceneTree

const Game = preload("res://scripts/game.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + description)
	if not condition:
		failures += 1

func run() -> void:
	var save_path := "user://opening-flight-%d.cfg" % OS.get_process_id()
	OS.set_environment("ALIEN_SAVE_PATH", save_path)
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.rng.seed = 3712
	game.start_run()
	game.update_director(0.41)
	var carrier: Node2D = game.enemies[0] if not game.enemies.is_empty() else null
	check(game.enemies.size() == 1 and is_instance_valid(carrier) and carrier.get_meta("opening_carrier", false)
		and not carrier.can_shoot, "Opening wave begins with one marked and unarmed carrier")
	game.combat.press(0, game.ship.position)
	for i in range(360):
		game._physics_process(1.0 / 60.0)
		if game.weapons.level == 1:
			break
	game.combat.release(0, game.ship.position)
	check(game.opening_weapon_delivered and game.weapons.level == 1, "Holding fire on the centered opening intercept earns an actual double-gun pickup")
	check(game.combat.electron_stock == 10, "Opening fire preserves the full emergency electron stock")

	game.start_run()
	game.update_director(0.41)
	carrier = game.enemies[0]
	carrier.position.y = game.arena.y + game.Enemy.HIT_RADIUS + 2.0
	game.update_enemies(0.0)
	check(not game.opening_weapon_delivered and game.lives == 3 and game.run_events.get("alien_escaped",0) == 1,
		"Missing the carrier preserves the hull and leaves the first upgrade pending")
	for i in range(10):
		var scout := game.spawn_enemy(Vector2(game.ship.position.x, 270.0), Vector2.ZERO)
		game.destroy_enemy(scout)
	check(game.pickups.size() == 1 and game.pickups[0].kind == "weapon"
		and game.opening_weapon_delivered, "The first earned support drop supplies the missed upgrade")

	game.start_run()
	game.spawn_enemy_group()
	game.remove_enemy(game.enemies[0])
	game.spawn_enemy_group()
	check(game.enemies.size() == 3 and game.enemies[0].can_shoot and game.formations.groups.is_empty(),
		"The second wave introduces a guaranteed shooter before the first flock")
	for enemy in game.enemies.duplicate():
		game.destroy_enemy(enemy)
	check(game.score == 450 and game.run_events.get("clean_interceptions",0) == 1,
		"Clearing a complete three-ship wave awards one visible 150-point bonus")
	game.spawn_enemy_group()
	check(game.enemies.size() == 4 and game.formations.groups.size() == 1, "Third wave introduces a four-ship flowing formation")
	game.remove_enemy(game.enemies[0])
	for enemy in game.enemies.duplicate():
		game.destroy_enemy(enemy)
	check(game.score == 750 and game.run_events.get("clean_interceptions",0) == 1, "A missed formation member forfeits its clean bonus")

	game.start_run("asteroid")
	var boss: Node2D = game.boss
	check(boss.health == 175.0 and not boss.core_is_exposed(), "Ordinary Normal boss keeps its baseline durability")
	boss.phase = "clearing"
	boss.return_to_firefight()
	boss.take_hit(3)
	check(boss.core_is_exposed() and boss.health == 169.0, "Surviving a special opens a brief double-damage opportunity")
	boss.step(boss.CORE_EXPOSURE_SECONDS + 0.01)
	boss.take_hit(3)
	check(not boss.core_is_exposed() and boss.health == 166.0, "The core closes and baseline damage returns")
	game.start_run("comet")
	check(game.boss.max_health == game.comets.BOSS_DAMAGE * 10, "The first Normal Comet Forge takes ten valid comet blasts")
	game.progress.difficulty = "extreme"
	game.start_run("comet")
	check(game.boss.max_health > game.comets.BOSS_DAMAGE * 10, "The hardest Comet Forge profile requires more successful blasts")
	game.progress.difficulty = "normal"
	for i in range(3):
		game.start_run("asteroid")
		game.elapsed = 57.0
		game.record_failure()
	check(game.suggest_difficulty, "Repeated first-boss losses offer a difficulty adjustment")
	game.free()
	DirAccess.remove_absolute(save_path)
	quit(0 if failures == 0 else 1)
