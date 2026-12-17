extends Node
## Temporary on-device renderer probe. Export only from an isolated test project.
## Capture I/O happens outside the measured frame intervals; player saves stay separate.
var game: Node2D
var results: Array[Dictionary] = []
var folder := "user://visual_probe"

func _ready() -> void:
	call_deferred("run")

func save_report(status: String) -> void:
	var file := FileAccess.open(folder.path_join("report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"status": status, "renderer": RenderingServer.get_current_rendering_method(), "adapter": RenderingServer.get_video_adapter_name(), "fps_cap": Engine.max_fps, "screen_refresh": DisplayServer.screen_get_refresh_rate(), "cases": results}, "  "))

func stage(time: float) -> void:
	game.start_run()
	game.state = game.State.PLAYING
	game.wave_timer = 10000.0
	game.asteroid_timer = 10000.0
	game.boss_timer = 10000.0
	game.combat.shield_time = 100.0
	game.visual_time = time
	game.refresh_space()

func capture(label: String) -> void:
	for i in range(3):
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(label + ".png"))

func measure(label: String, seconds: float, hold_ship: bool = false) -> void:
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while (Time.get_ticks_usec() - start) < seconds * 1000000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var delta := float(now - last) / 1000000.0
		last = now
		samples.append(delta * 1000.0)
		if hold_ship:
			game.ship.engine_burn.advance(delta)
		else:
			game._physics_process(delta)
		game._process(delta)
	var elapsed := float(last - start) / 1000000.0
	samples.sort()
	results.append({"case": label, "frames": samples.size(), "seconds": elapsed, "average_fps": samples.size() / elapsed, "median_ms": samples[samples.size()/2], "p95_ms": samples[mini(samples.size()-1, int(samples.size()*0.95))], "max_ms": samples.back()})
	save_report("RUNNING")

func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH", "user://visual-probe-record.cfg")
	if not OS.get_environment("ALIEN_CAPTURE_DIR").is_empty():
		folder = OS.get_environment("ALIEN_CAPTURE_DIR")
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	# Fixed seed makes phone/desktop composition comparisons reproducible.
	game.space_background.cosmic_scenery.sequence_seed = 731927
	game.space_background.cosmic_scenery.slot_event_ids.fill(-1)
	var scenery_time: float = game.space_background.cosmic_scenery.event_center_time(game.arena, 7)
	stage(scenery_time)
	await capture("01-scenery")
	await measure("flight-with-scenery", 3.0)
	stage(scenery_time + game.space_background.cosmic_scenery.feature_interval(game.arena) * 0.5)
	await capture("03-scenery-gap")
	stage(scenery_time)
	var well = game.Boss.new()
	well.game = game
	well.kind = "black"
	well.lingering = true
	well.phase = "active"
	well.well_position = Vector2(game.arena.x * 0.5 + 85.0, game.arena.y * 0.52 + 145.0)
	well.well_duration = 100.0
	well.well_scale = 1.35
	game.add_child(well)
	game.lingering_wells.append(well)
	game.ship.position = Vector2(game.arena.x * 0.5, game.arena.y * 0.52)
	game.ship.rotation = 0.0
	game.ship.engine_burn.set_load(1.0)
	game.ship.engine_burn.advance(1.0)
	game.refresh_space()
	await capture("04-curved-exhaust")
	await measure("captured-curved-exhaust", 3.0, true)
	game.ship.position = Vector2(70.0, game.arena.y * 0.15)
	game.ship.engine_burn.set_load(0.0)
	game.ship.engine_burn.advance(1.0)
	game.refresh_space()
	await capture("05-escaped-exhaust")
	stage(scenery_time)
	game.weapons.level = 3
	game.combat.laser_active = true
	game.combat.laser_time = 100.0
	game.combat.press(0,game.ship.position)
	for index in range(36):
		var rock: Node2D = game.spawn_asteroid(Vector2(50+(index%6)*88,180+(index/6)*75),Vector2.ZERO,20)
		rock.spin = 0.0
	for index in range(14):
		var alien: Node2D = game.spawn_enemy(Vector2(45+(index%7)*75,160+(index/7)*190),Vector2.ZERO)
		alien.sway_enabled = false
		alien.can_shoot = false
	await capture("06-laser-and-fleet")
	await measure("line-laser-with-36-irregular-rocks-and-fleet",3.0)
	for kind in ["black", "white", "asteroid"]:
		for pass_index in range(2):
			stage(150.0)
			game.begin_boss(kind)
			game.boss.phase = "firefight"
			game.boss.body_position = Vector2(game.arena.x * 0.5, 330.0)
			game.boss.refresh_artwork()
			game.defeat_boss(game.boss)
			await measure(kind + "-destruction-" + str(pass_index+1), 1.6)
		# A staged image verifies the actual phone shader, outside measurement.
		stage(150.0)
		game.begin_boss(kind)
		game.boss.body_position = Vector2(game.arena.x * 0.5, 330.0)
		game.defeat_boss(game.boss)
		game.gravity_fields.collapses.back().step(0.45)
		game.refresh_space()
		await capture(kind + "-destruction")
	# Place the first ringed procedural planet in view for this aspect ratio.
	stage((game.arena.y + 2200.0 + game.arena.y * 0.04) / 22.0)
	await capture("02-rings")
	save_report("COMPLETE")
	game.show_title()
	print("VISUAL PROBE COMPLETE: ", OS.get_user_data_dir())
	if not OS.has_feature("ios") and not OS.has_feature("android"):
		get_tree().quit()
