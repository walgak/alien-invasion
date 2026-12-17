extends SceneTree

var game: Node2D
var front: Control
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: "+label)
	else:
		failures += 1
		push_error("FAIL: "+label)

func capture(page_name: String) -> void:
	var folder := OS.get_environment("ALIEN_CAPTURE_DIR")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	front._process(0.4)
	for frame in range(4):
		await process_frame
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(folder.path_join(page_name+".png")) == OK,
		"Saved actual rendered "+page_name)

func check_log_layout(height: int) -> void:
	await process_frame
	var last_boss: Button = front.buttons[4]
	var back: Button = front.buttons[15]
	check(last_boss.get_rect().end.y <= front.feat_card.position.y
		and front.feat_card.get_rect().end.y <= back.position.y
		and back.get_rect().end.y <= game.view_size.y-game.bottom_inset,
		"Boss rows, feat counts and back action fit the %d-pixel viewport" % height)

func run() -> void:
	var save := "/tmp/space-warp-pilot-log-%d.cfg" % OS.get_process_id()
	OS.set_environment("ALIEN_SAVE_PATH",save)
	var previous := ConfigFile.new()
	previous.set_value("settings","sound",false)
	check(previous.save(save) == OK, "Seeded a previous silent save")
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
	front = game.interface.frontend
	check(not game.progress.music_enabled and not game.progress.sound_enabled,
		"Older muted saves start with both new audio channels muted")
	front.activate(1)
	front.activate(9)
	check(game.progress.music_enabled and not game.progress.sound_enabled
		and front.buttons[9].text == "Music · On" and front.buttons[0].text == "Effects · Off",
		"Music toggles independently from effects")
	front.activate(0)
	check(game.progress.music_enabled and game.progress.sound_enabled,
		"Effects toggles independently from music")
	front.activate(10)
	check(game.progress.reduced_effects and front.buttons[2].disabled and front.buttons[3].disabled
		and front.buttons[4].disabled and front.buttons[2].text == "Screen shake · Off"
		and front.buttons[3].text == "Laser · Reduced" and front.buttons[4].text == "Distortion · Reduced",
		"Reduced effects shows the active limits for screen shake, laser and distortion")
	await capture("settings-960")
	front.activate(10)
	check(game.progress.screen_shake_enabled and not front.buttons[2].disabled
		and front.buttons[3].text == "Laser · Full" and front.buttons[4].text == "Distortion · Full",
		"Turning off Reduced effects restores the stored presentation settings")
	front.activate(10)
	front.activate(15)

	front.activate(2)
	check(front.title.text == "Pilot Log" and front.buttons[0].disabled and front.buttons[4].disabled,
		"Home opens a log with practice options locked before encounters")
	front.activate(0)
	check(game.state == game.State.MENU and front.page == "pilot_log", "Locked practice cannot launch")
	game.progress.record_boss_encounter("black")
	game.progress.record_boss_encounter("comet")
	game.progress.record_boss_victory("black")
	game.progress.record_practice_victory("black")
	game.progress.record_pilot_feat("clean_interceptions",3)
	game.progress.record_pilot_feat("boss_rock_return",1)
	game.progress.record_pilot_feat("reflected_laser_kill",6)
	game.progress.record_pilot_feat("comet_boss_hit",5)
	front.refresh()
	check(front.buttons[0].text.begins_with("Practice Black Hole") and "Flight wins 1 · Practice clears 1" in front.buttons[0].text
		and front.buttons[1].disabled and not front.buttons[3].disabled,
		"Reached bosses offer practice and display separate clear counts")
	check(front.feat_values[0].text == "3" and front.feat_values[1].text == "1"
		and front.feat_values[2].text == "6" and front.feat_values[3].text == "5",
		"The log displays each recorded flight feat")
	await check_log_layout(960)
	await capture("pilot-log-960")

	root.size = Vector2i(540,1170)
	await process_frame
	game.update_layout()
	await check_log_layout(1170)
	await capture("pilot-log-1170")

	front.activate(0)
	check(game.state == game.State.TRANSITION and game.encounter == "practice" and game.practice_kind == "black",
		"Unlocked Home practice launches directly")
	game.start_run("black")
	var live_boss: Node2D = game.boss
	game.pause_run()
	front.activate(1)
	front.activate(11)
	check(front.page == "pilot_log" and game.state == game.State.PAUSED and game.boss == live_boss,
		"Browsing the log from paused settings leaves the running encounter intact")
	front.activate(3)
	check(front.page == "abandon" and front.buttons[1].text == "Practice Comet Forge"
		and game.boss == live_boss, "Starting practice from pause asks before ending the flight")
	front.activate(0)
	check(front.page == "pilot_log" and game.state == game.State.PAUSED and game.boss == live_boss,
		"Cancel returns to the log with the flight intact")
	front.activate(15)
	check(front.page == "settings", "The paused log returns to Settings")
	front.activate(11)
	front.activate(3)
	front.activate(1)
	check(game.state == game.State.TRANSITION and game.practice_kind == "comet",
		"Confirming launches the selected practice")

	game._process(0.85)
	game.update_director(1.6)
	game.boss.phase = "firefight"
	game.defeat_boss(game.boss)
	game.elapsed = 87.0
	game.finish_boss_practice()
	check(front.effective_page() == "practice_report" and front.title.text == "Practice cleared"
		and "Comet Forge" in front.subtitle.text and "1:27" in front.subtitle.text and not front.result_score.visible,
		"A practice victory gets its own timed report without a personal best display")
	await capture("practice-cleared-1170")
	front.activate(0)
	check(game.state == game.State.TRANSITION and game.practice_kind == "comet", "Practice report retries the same boss")
	game._process(0.85)
	game.instant_loss("Hull collision")
	check(front.presentation_busy() and not front.content.visible, "Practice loss waits for the death presentation")
	game.death_time = 0.0
	front.refresh()
	check(front.effective_page() == "practice_report" and front.title.text == "Practice ended"
		and "Hull collision" in front.subtitle.text, "Practice loss shows the cause and its own actions")
	front.activate(15)
	check(game.state == game.State.MENU and front.page == "pilot_log", "Practice report can return directly to the log")
	front.activate(15)

	game.start_run("black")
	game.instant_loss("Hull collision")
	game.death_time = 0.0
	front.refresh()
	check(front.effective_page() == "lost" and front.buttons[3].text == "Practice Black Hole",
		"The endless report offers practice for its last reached boss")
	await capture("flight-report-practice-1170")
	front.activate(3)
	check(game.state == game.State.TRANSITION and game.practice_kind == "black", "The flight report practice shortcut launches")
	var reopened := preload("res://scripts/progress.gd").new()
	check(reopened.boss_unlocked("comet") and reopened.boss_log.black.victories == 1
		and reopened.boss_log.black.practice_victories == 1 and reopened.pilot_feats.reflected_laser_kill == 6,
		"Encounter unlocks, different victory totals and feats survive reload")
	check(reopened.music_enabled and reopened.sound_enabled and reopened.reduced_effects,
		"New settings survive reload")

	print("PILOT LOG: %d checks, %d failures" % [checks,failures])
	game.free()
	DirAccess.remove_absolute(save)
	quit(1 if failures else 0)
