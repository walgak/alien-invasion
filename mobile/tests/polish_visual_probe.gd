extends Node
var game: Node2D
var folder := "/Users/deborah/Documents/Alien Invasion/build/oct08-update/captures"
var timings: Array[Dictionary] = []
func _ready() -> void: run.call_deferred()
func tick(seconds: float) -> void:
	for i in range(ceili(seconds*60.0)):
		game._physics_process(1.0/60.0)
		game._process(1.0/60.0)
		game.interface.frontend._process(1.0/60.0)
func capture(label: String) -> void:
	for i in range(4):
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(label+".png"))
func measure(label: String, seconds: float) -> void:
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while Time.get_ticks_usec()-start < seconds*1000000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var delta := float(now-last)/1000000.0
		last = now
		samples.append(delta*1000.0)
		game._physics_process(delta)
		game._process(delta)
	var elapsed := float(last-start)/1000000.0
	samples.sort()
	timings.append({"case":label,"frames":samples.size(),"average_fps":samples.size()/elapsed,"median_ms":samples[samples.size()/2],"p95_ms":samples[mini(samples.size()-1,int(samples.size()*0.95))],"max_ms":samples.back()})
func stage() -> void:
	game.start_run()
	game.wave_timer=1000.0
	game.asteroid_timer=1000.0
	game.boss_timer=1000.0
	game.combat.shield_time=100.0
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","user://polish-visual-record.cfg")
	if OS.has_feature("ios"): folder="user://polish_visual"
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	add_child(game)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	game.progress.appearance="dark"
	await capture("00-studio")
	await get_tree().create_timer(3.6).timeout
	game.set_process(false)
	game.set_physics_process(false)
	tick(0.2)
	await capture("01-home-dark")
	for button in game.interface.frontend.buttons: button._process(0.5)
	await capture("02-home-wave")
	game.progress.appearance="light"
	game.interface.frontend.refresh()
	await capture("03-home-light")
	game.interface.frontend.open_page("settings")
	tick(0.4)
	await capture("04-settings-light")
	game.begin_launch()
	tick(0.85)
	game.combat.gravity_charge=35
	game.interface.refresh()
	await capture("05-flight-light")
	game.pause_run()
	tick(0.4)
	await capture("06-pause-icons")
	game.resume_run()
	game.finish_run(false)
	tick(1.5)
	await capture("07-death-pulse-clear")
	tick(1.15)
	await capture("08-loss-ease")
	tick(0.3)
	await capture("09-loss-menu")
	game.tutorial.begin()
	await capture("10-tutorial-start")
	game.tutorial.start_practice()
	await capture("10b-tutorial-practice-clear")
	game.tutorial.finish(true)
	tick(1.5)
	await capture("11-tutorial-handoff")
	tick(5.0)
	await capture("12-tutorial-choice")
	game.tutorial.active=false
	game.tutorial.hide()
	for kind in ["black","white","asteroid"]:
		stage()
		game.begin_boss(kind)
		game.boss.phase="firefight"
		game.boss.body_position=Vector2(game.arena.x*0.5,game.arena.y*0.34)
		game.boss.health=game.boss.max_health*0.2
		game.boss.refresh_artwork(1.6)
		await capture("13-"+kind+"-damage")
		game.defeat_boss(game.boss)
		await measure(kind+"-destruction",1.55)
	stage()
	var core=game.Boss.new()
	core.game=game
	core.kind="asteroid"
	core.lingering=true
	core.phase="clearing"
	core.body_position=Vector2(game.arena.x*0.5,game.arena.y*0.35)
	game.add_child(core)
	game.lingering_wells.append(core)
	core.animation_time=2.35
	core.refresh_artwork()
	await capture("14-forge-core")
	core.return_to_firefight()
	tick(0.55)
	await capture("14b-core-explodes")
	tick(1.0)
	stage()
	game.combat.shield_time=0.0
	game.ship.record_swipe(Vector2(220,0),0.1)
	game.spawn_hostile_shot(game.ship.position+Vector2(30,-100),Vector2(0,12000))
	game.update_projectiles(1.0/60.0)
	game.ship.update_damage_visual(0.36)
	await capture("15-dodge-roll")
	game.ship.update_damage_visual(0.12)
	await capture("16-dodge-edge")
	await measure("3d-flight",3.0)
	var metrics=FileAccess.open(folder.path_join("performance.json"),FileAccess.WRITE)
	metrics.store_string(JSON.stringify({"screen_refresh":DisplayServer.screen_get_refresh_rate(),"fps_cap":Engine.max_fps,"renderer":RenderingServer.get_current_rendering_method(),"cases":timings},"  "))
	var report=FileAccess.open(folder.path_join("complete.txt"),FileAccess.WRITE)
	report.store_string("Completed polish visual captures")
	game.interface.frontend.home()
	if not OS.has_feature("ios"): get_tree().quit()
