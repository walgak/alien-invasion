extends SceneTree

var game: Node2D
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func check_layout(front: Control, height: int) -> void:
	var card_end: float = front.result_card.position.y + front.result_card.size.y
	var retry_top: float = front.buttons[0].position.y
	var home_bottom: float = front.buttons[1].position.y + front.buttons[1].size.y
	check(front.result_score.visible and card_end <= front.subtitle.position.y
		and retry_top >= front.subtitle.position.y + front.subtitle.size.y
		and home_bottom <= game.view_size.y - game.bottom_inset, "Flight report fits the %d-pixel portrait viewport" % height)

func capture(name: String) -> void:
	var folder := OS.get_environment("ALIEN_CAPTURE_DIR")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	for frame in range(4):
		await process_frame
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	check(image.save_png(folder.path_join(name+".png")) == OK, "Saved actual rendered " + name)

func run() -> void:
	var save := "/tmp/space-warp-flight-results-%d.cfg" % OS.get_process_id()
	OS.set_environment("ALIEN_SAVE_PATH",save)
	OS.set_environment("ALIEN_FLIGHT_WINGS","0.25")
	var previous := ConfigFile.new()
	previous.set_value("records","endless",16350)
	previous.set_value("records","endless_quarter_wings",17400)
	previous.set_value("missions","medals",{"first-rift@normal":7})
	check(previous.save(save) == OK, "Seeded a previous unclassified save")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	if game.get_script() == null:
		game.free()
		DirAccess.remove_absolute(save)
		quit(1)
		return
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	var front: Control = game.interface.frontend
	var normal: String = game.flight_record_key("normal")
	var easy: String = game.flight_record_key("easy")
	var other_width: String = game.progress.flight_record_key("endless_half_wings","normal")
	check(game.progress.best_for(normal) == 0 and game.progress.best_for(easy) == 0
		and game.progress.best_for("endless_quarter_wings") == 17400,
		"Legacy records stay available without guessing a difficulty")
	game.progress.record_score(normal,12000)
	game.progress.record_score(easy,6400)
	game.progress.record_score(other_width,9200)
	front.refresh()
	check(front.footer.text == "NORMAL BEST    012000", "Home shows the selected difficulty record")

	game.start_run("colossus")
	game.add_score(12345)
	game.elapsed = 126.0
	game.bosses_defeated = 5
	game.record_action("enemy_destroyed",31)
	game.record_action("alien_escaped",3)
	var boss: Node2D = game.boss
	game.pause_run()
	front.activate(2)
	check(front.page == "abandon" and game.state == game.State.PAUSED and game.boss == boss and game.score == 12345,
		"Home requests confirmation without clearing the paused flight")
	front.activate(0)
	check(front.effective_page() == "paused" and game.boss == boss, "Cancel returns to pause and keeps the encounter")

	front.activate(1)
	front.activate(6)
	check(front.page == "abandon" and game.state == game.State.PAUSED, "Training requires confirmation from a paused flight")
	front.activate(0)
	check(front.page == "settings" and game.score == 12345, "Canceling training restores paused settings")
	front.activate(8)
	front.activate(game.Difficulty.ORDER.find("easy"))
	check(game.run_difficulty == "normal" and game.flight_record_key() == normal and game.progress.difficulty_for("endless") == "easy",
		"Difficulty changes apply only to the next flight")
	game.add_score(100)
	check(game.progress.best_for(normal) == 12445 and game.progress.best_for(easy) == 6400,
		"An active run can only update its own record")
	front.open_page("home")
	front.activate(0)
	game._physics_process(1.0 / 60.0)
	check(game.resume_ready_time > 0.0 and is_equal_approx(game.elapsed,126.0),
		"Player resume shows Ready and holds the simulation")
	game._process(0.60)
	game._physics_process(1.0 / 60.0)
	check(game.resume_ready_time == 0.0 and game.elapsed > 126.0, "Flight continues after the ready interval")

	game.loss_reason = "Enemy fire destroyed your ship."
	game.finish_run(false)
	check(front.presentation_busy() and not front.content.visible, "The full death effect finishes before the flight report")
	game.death_time = 0.0
	front.refresh()
	front._process(0.4)
	check(front.result_score.text == "012445" and front.result_record.text.ends_with("+445"),
		"Results show the final score and improvement over the record")
	check(front.result_values[0].text == "2:06" and front.result_values[1].text == "5"
		and front.result_values[2].text == "Leviathan" and front.result_values[3].text == "31"
		and front.result_values[4].text == "3", "Report shows flight time, boss milestone and both scout counts")
	check(front.subtitle.text.begins_with(game.loss_reason) and front.subtitle.text.contains(game.loss_quip),
		"The cause and quip remain together under the flight stats")
	await process_frame
	check_layout(front,960)
	await capture("flight-report-960")
	root.size = Vector2i(540,1170)
	await process_frame
	game.update_layout()
	front._process(0.4)
	await process_frame
	check_layout(front,1170)
	await capture("flight-report-1170")
	front.activate(0)
	check(game.state == game.State.TRANSITION and game.run_difficulty == "easy" and game.best_at_start == 6400,
		"One-tap retry launches with the selected difficulty's own best")

	var reopened := preload("res://scripts/progress.gd").new()
	check(reopened.best_for(normal) == 12445 and reopened.best_for(easy) == 6400 and reopened.best_for(other_width) == 9200,
		"Per-difficulty and per-width records survive reload")
	check(reopened.best_for("endless") == 16350 and reopened.best_for("endless_quarter_wings") == 17400
		and reopened.mission_medals.get("first-rift@normal") == 7, "Historical records and archived medals survive the new write")
	game.start_run()
	game.pause_run()
	front.activate(2)
	front.activate(1)
	check(game.state == game.State.MENU, "Confirming Home ends the paused flight")
	game.start_run()
	game.pause_run()
	front.activate(1)
	front.activate(6)
	front.activate(1)
	check(game.state == game.State.TRANSITION and game.launch_tutorial, "Confirming Training starts the tutorial")
	game.show_title()
	game.progress.onboarding_seen = false
	front.open_page("difficulty_first")
	front.activate(game.Difficulty.ORDER.find("extreme_easy"))
	game._process(0.85)
	check(game.tutorial.active and game.tutorial.route == game.tutorial.ESSENTIALS,
		"First difficulty selection starts the five essentials lessons")
	game.tutorial.show_completion()
	check(front.buttons[1].text == "Full tutorial", "Essentials finish with an optional full tutorial")
	front.activate(1)
	game._process(0.85)
	check(game.tutorial.active and game.tutorial.route == game.tutorial.FULL_TRAINING,
		"Optional training opens all practical lessons")
	print("FLIGHT RESULTS: %d checks, %d failures" % [checks,failures])
	game.free()
	DirAccess.remove_absolute(save)
	quit(1 if failures else 0)
