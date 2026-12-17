extends SceneTree
## Actual gameplay GPU captures for the Comet Forge and volatile debris.
var game: Node2D
var directory := ""
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS: " if ok else "FAIL: ",note)

func capture(label: String) -> Image:
	game.interface.refresh()
	game.refresh_space()
	for rock in game.asteroids: rock.queue_redraw()
	# The boss's SubViewport is sampled by the world viewport one draw later.
	for frame in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	result.save_png(directory.path_join(label+".png"))
	return result

func advance(seconds: float) -> void:
	var frames := int(round(seconds*60.0))
	for frame in range(frames):
		game._physics_process(1.0/60.0)
		game._process(1.0/60.0)

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Comet visual checks require a GPU.")
		quit(1)
		return
	directory = OS.get_environment("ALIEN_CAPTURE_DIR")
	if directory.is_empty():
		push_error("ALIEN_CAPTURE_DIR is required.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/space-warp-comet-capture.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.progress.onboarding_seen = true
	game.start_run()
	game.boss_timer = 999.0
	game.wave_timer = 999.0
	game.asteroid_timer = 999.0
	game.ship.invulnerable = 1000.0
	game.begin_boss("comet")
	advance(1.6)
	var intact := await capture("comet-forge-intact")
	check(game.boss.kind=="comet" and game.boss_is_shielded() and game.shield_visual.boss_surface.visible,"Comet Forge renders with its permanent shield")
	var core_a: Image = game.boss.artwork.model.texture().get_image()
	game.boss.animation_time += 0.35
	game.boss.refresh_artwork(0.35)
	await capture("comet-forge-core-flow")
	var core_b: Image = game.boss.artwork.model.texture().get_image()
	check(core_a.get_data()!=core_b.get_data(),"spherical forge core visibly animates")
	game.boss.launch_comet()
	var nucleus: Node2D = game.asteroids[-1]
	for i in range(72): nucleus.advance(1.0/60.0,game.ship.position)
	game._process(0.15)
	var rim := await capture("comet-forge-exposed-rim")
	var distance: float = nucleus.position.distance_to(game.boss.body_position)
	check(distance<game.boss.shield_radius() and distance+nucleus.radius>game.boss.shield_radius(),"captured nucleus straddles the shield with its center still inside")
	check(game.target_is_exposed(nucleus,"rock"),"exposed rim can be targeted")
	check(rim.get_data()!=intact.get_data(),"launched comet and gas tail are visible in the scene")
	game.boss.health = game.boss.max_health*0.5
	game.boss.refresh_artwork(1.6)
	var damaged := await capture("comet-forge-half-health")
	check(damaged.get_data()!=rim.get_data(),"half health visibly changes structural damage")
	game.hit_asteroid(nucleus,nucleus.health)
	game.comets.resolve()
	game._process(0.16)
	var blast := await capture("comet-blast-at-shield")
	check(game.comets.blasts.size()>0 and blast.get_data()!=damaged.get_data(),"shield-edge comet detonation renders an expanding explosion")
	# Hide menus only in the assertion captures; they intentionally animate in
	# paused UI, while the actual gameplay world must remain perfectly frozen.
	game.pause_run()
	game.interface.hide()
	var paused := await capture("comet-paused-world")
	game._process(0.45)
	var still := await capture("comet-paused-world-repeat")
	check(paused.get_data()==still.get_data(),"pause leaves every comet, blast and boss world pixel unchanged")
	game.resume_run()
	game.interface.show()
	game.boss.health = 18.0
	game.boss.take_comet_blast(game.boss.body_position+Vector2(0,150),31.0,game.comets.family())
	game._process(0.18)
	await capture("comet-forge-destruction-early")
	check(game.boss==null and game.gravity_fields.collapses.size()==1,"forge destruction retains its live 3D model as fragments")
	game._process(0.45)
	await capture("comet-forge-destruction-late")
	game._process(1.0)
	check(game.gravity_fields.collapses.is_empty(),"forge destruction finishes without a stuck remnant")
	game.start_run()
	game.boss_timer = 999.0
	game.wave_timer = 999.0
	game.asteroid_timer = 999.0
	game.ship.invulnerable = 1000.0
	for i in range(6):
		var at := Vector2(75+float(i%3)*185,220+float(i/3)*230)
		var rock: Node2D = game.spawn_comet(at,Vector2((-1 if i%2 else 1)*35,140),31.0 if i%2 else 20.0)
		rock.advance(0.2,game.ship.position)
		game.spawn_asteroid(at+Vector2(75,100),Vector2(0,120),20.0,0,Vector2.INF,Vector2.ZERO,"magma")
	game._process(0.2)
	var shower := await capture("mixed-comet-shower")
	for rock in game.asteroids: rock.advance(0.2,game.ship.position)
	game._process(0.2)
	var shower_next := await capture("mixed-comet-shower-motion")
	check(shower.get_data()!=shower_next.get_data(),"mixed-shower tails and nuclei move continuously")
	print("COMET GPU: %d checks, %d failures" % [checks,failures])
	game.free()
	await process_frame
	quit(1 if failures else 0)
