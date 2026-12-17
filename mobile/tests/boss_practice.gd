extends SceneTree

const Game = preload("res://scripts/game.gd")
const Progress = preload("res://scripts/progress.gd")
var game: Node2D
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + label)
	if not condition:
		failures += 1

func tick(seconds: float) -> void:
	for frame in range(ceili(seconds * 60.0)):
		game._physics_process(1.0 / 60.0)
		game._process(1.0 / 60.0)

func run() -> void:
	var scratch := "user://boss-practice-%d.cfg" % OS.get_process_id()
	OS.set_environment("ALIEN_SAVE_PATH", scratch)
	game = Game.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.begin_boss_practice("asteroid")
	check(game.state == game.State.MENU, "An unreached boss cannot start a practice flight")
	game.start_run("black")
	check(not game.progress.boss_unlocked("black"), "Developer encounter shortcuts do not unlock practice")

	game.start_run()
	game.boss_deck.assign(["asteroid"])
	game.boss_timer = 0.0
	game.update_director(0.1)
	check(not game.progress.boss_unlocked("asteroid"), "A boss warning alone does not unlock the encounter")
	game.update_director(3.1)
	check(game.progress.boss_unlocked("asteroid") and Progress.new().boss_unlocked("asteroid"),
		"Reaching the actual boss unlocks it immediately and survives reopening the save")
	tick(1.6)
	var target: Vector2 = game.boss.body_position
	var rock: Node2D = game.spawn_asteroid(target, Vector2.UP * 240.0, 20.0)
	rock.player_deflected = true
	rock.set_meta("redirect_source", "shield_rock")
	check(game.resolve_deflected_rock(rock) and game.progress.pilot_feats.boss_rock_return == 1,
		"The Pilot Log credits a shield-returned rock that actually damages a boss")
	game.boss.take_hit(10000)
	check(game.progress.boss_log.asteroid.victories == 1, "An endless victory reaches the pilot record exactly once")
	var record: int = game.progress.best_for(game.flight_record_key())
	game.record_action("clean_interceptions")
	game.show_title()

	game.begin_boss_practice("asteroid")
	check(game.state == game.State.TRANSITION and game.encounter == "practice"
		and game.weapons.level == 2 and game.combat.electron_stock == 10, "Practice launches with triple guns and a fresh loadout")
	tick(2.5)
	check(is_instance_valid(game.boss) and game.boss.kind == "asteroid" and game.waves_spawned == 0,
		"Practice stages the chosen boss without an endless wave schedule")
	game.boss.phase = "firefight"
	game.boss.take_hit(10000)
	tick(0.6)
	check(game.state == game.State.PLAYING and game.practice_defeated and game.presentation_effects_busy(),
		"Destroying the practice boss leaves its real aftermath visible")
	tick(12.0)
	check(game.state == game.State.WON and game.progress.boss_log.asteroid.practice_victories == 1,
		"The practice report appears after the effects and recovery")
	check(game.progress.boss_log.asteroid.victories == 1 and game.progress.best_for(game.flight_record_key()) == record,
		"Practice preserves the separate endless score and victory totals")
	game.finish_boss_practice()
	check(game.progress.boss_log.asteroid.practice_victories == 1, "A finished practice encounter counts once")
	# Results keyboard actions should use the same retry path as the menu.
	var retry := InputEventKey.new()
	retry.keycode = KEY_ENTER
	retry.pressed = true
	game._unhandled_input(retry)
	check(game.state == game.State.TRANSITION and game.practice_kind == "asteroid"
		and game.encounter == "practice", "Retry repeats the same boss practice")
	tick(2.5)
	game.record_action("clean_interceptions")
	game.instant_loss("An asteroid struck your ship.")
	check(game.state == game.State.LOST and game.progress.early_losses.endless == 0
		and game.progress.pilot_feats.clean_interceptions == 1, "Practice does not update endless feats or difficulty advice")
	var saved := Progress.new()
	check(saved.boss_log.asteroid.practice_victories == 1 and saved.boss_log.asteroid.victories == 1,
		"Both kinds of victory are saved separately")
	game.free()
	DirAccess.remove_absolute(scratch)
	quit(0 if failures == 0 else 1)
