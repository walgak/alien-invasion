extends SceneTree
## GPU smoke probe: real shader output plus bounded simulation/resize checks.
const FlightFog = preload("res://scripts/flight_fog.gd")
class FogWorld extends Node2D:
	enum State { MENU, PLAYING, PAUSED }
	var state := State.PLAYING
	var arena := Vector2(540,960)
	var view_size := arena
	var camera_left := 0.0
	var ship := Node2D.new()
var checks := 0
var failures := 0
var folder := ""
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+note)
func drawn() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/space-warp-flight-fog-test.cfg")
	folder = OS.get_environment("ALIEN_CAPTURE_DIR")
	if folder.is_empty(): folder = "/tmp/space-warp-flight-fog"
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(540,960)
	var world := FogWorld.new()
	root.add_child(world)
	world.add_child(world.ship)
	world.ship.position = Vector2(270,610)
	var fog := FlightFog.new()
	world.add_child(fog)
	fog.configure(world)
	check(fog.fog_viewport.size==Vector2i(270,480),"Cloud field renders at half resolution")
	check(fog.base_surface.texture==fog.veil_surface.texture,"Both depth surfaces share the single cloud field")
	check(fog.base_surface.z_index==-3 and fog.veil_surface.z_index==3,"Fog brackets the unchanged ship plane")
	var node_count: int = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for frame in range(600):
		world.ship.position.x = 270+sin(frame/60.0*2.0)*150
		fog.step(1.0/60.0)
	check(fog.wakes.size()<=fog.MAX_WAKES and fog.wakes.size()>7,"Moving ship leaves bounded dissipating wake samples")
	check(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)==node_count,"Ten seconds of wakes allocate no extra scene nodes")
	check(absf(fog.flow_speed-fog.FLOW_SPEED)<0.01,"Flight-plane clouds reach their calibrated 135 px/s speed")
	var frozen_clock: float = fog.clock
	var frozen_travel: float = fog.travel
	var frozen_wakes: Array = fog.wakes.duplicate(true)
	await drawn()
	var before: Image = fog.cloud_texture().get_image()
	for frame in range(10):
		fog.refresh()
		await drawn()
	var after: Image = fog.cloud_texture().get_image()
	check(fog.clock==frozen_clock and fog.travel==frozen_travel and fog.wakes==frozen_wakes,"Refresh/pause never advances clouds or wakes")
	check(before.get_data()==after.get_data(),"Paused GPU cloud image is pixel-identical")
	fog.clear()
	check(fog.wakes.is_empty() and fog.clock==frozen_clock and fog.travel==frozen_travel,"Clear removes turbulence while preserving seamless world travel")
	world.ship.visible = false
	fog.refresh()
	await drawn()
	var undisturbed: Image = fog.cloud_texture().get_image()
	undisturbed.save_png(folder.path_join("fog-field.png"))
	var maximum := 0.0
	var total := 0.0
	var dense := Vector2i.ZERO
	for y in range(90,360,2):
		for x in range(64,230,2):
			var opacity := undisturbed.get_pixel(x,y).a
			total += opacity
			if opacity > maximum:
				maximum = opacity
				dense = Vector2i(x,y)
	check(maximum>0.08 and maximum<0.55 and total>10,"Rendered cloud pockets are visible and retain bounded transparency (max %.3f)"%maximum)
	world.ship.visible = true
	world.ship.position = Vector2(dense)*2.0
	fog.refresh()
	await drawn()
	var disturbed: Image = fog.cloud_texture().get_image()
	check(disturbed.get_pixelv(dense).a<undisturbed.get_pixelv(dense).a*0.25,"Ship bow opens a visible clear cavity in real GPU clouds")
	disturbed.save_png(folder.path_join("fog-ship-cavity.png"))
	world.arena.x = 810.0
	world.camera_left = 84.0
	root.canvas_transform = Transform2D(0.0, Vector2(-world.camera_left,0.0))
	fog.refresh()
	await drawn()
	var panned: Image = fog.cloud_texture().get_image()
	check(fog.position.x == world.camera_left and fog.base_surface.size == world.view_size and panned.get_size() == disturbed.get_size(),"Camera pan keeps both fog surfaces fitted to the screen and the field at half resolution")
	check(is_equal_approx(panned.get_pixelv(dense-Vector2i(42,0)).a,disturbed.get_pixelv(dense).a),"Panning moves clouds and the ship cavity together at flight-plane depth")
	var start_travel: float = fog.travel
	fog.step(0.5)
	await drawn()
	check(fog.travel>start_travel+60.0 and disturbed.get_data()!=fog.cloud_texture().get_image().get_data(),"Clouds pass the ship at flight-plane speed")
	world.view_size = Vector2(600,1000)
	fog.refresh()
	check(fog.fog_viewport.size==Vector2i(300,500) and fog.base_surface.size==world.view_size and fog.veil_surface.size==world.view_size,"Resize updates the bounded field and both surfaces")
	world.ship.visible = false
	for frame in range(120): fog.step(1.0/60.0)
	check(fog.wakes.is_empty(),"Exhaust wake dissipates when the ship disappears")
	world.queue_free()
	root.canvas_transform = Transform2D.IDENTITY
	await process_frame
	# Capture the integrated game as well, including its real ship and scenery.
	var game: Node2D = load("res://main.tscn").instantiate()
	root.add_child(game)
	if game.has_node("MattitStudio"): game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.start_run()
	game.wave_timer = 10000.0
	game.boss_timer = 10000.0
	game.asteroid_timer = 10000.0
	var ship_x: float = game.flight_bounds().end.x - 40.0
	var live_fog: Node2D = game.get("flight_fog")
	if live_fog == null:
		live_fog = FlightFog.new()
		game.add_child(live_fog)
		live_fog.configure(game)
	for frame in range(300):
		game.ship.position = Vector2(ship_x+sin(frame/60.0*1.5)*35.0,game.cruise_position().y)
		live_fog.step(1.0/60.0)
		game.ship.engine_burn.advance(1.0/60.0)
	game.update_flight_camera(0.0,true)
	game.refresh_space()
	check(game.space_background.celestial_viewport.size == Vector2i(game.view_size.ceil()) and game.space_folds.size == game.view_size,"Integrated sky textures and refraction stay at viewport size")
	check(game.space_folds.get_global_transform_with_canvas().origin.is_zero_approx() and live_fog.veil_surface.get_global_transform_with_canvas().origin.is_zero_approx(),"Integrated fog and refraction cover the screen as the world pans")
	check(game.interface.get_global_transform_with_canvas().origin.is_zero_approx() and game.interface.size == game.view_size,"Integrated HUD stays pinned to the viewport")
	await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(folder.path_join("flight-plane-in-game.png"))
	game.queue_free()
	await process_frame
	print("FLIGHT_FOG: %d checks, %d failures; captures %s"%[checks,failures,folder])
	quit(0 if failures==0 else 1)
