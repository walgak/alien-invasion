extends SceneTree
var game: Node2D
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS: " if ok else "FAIL: ",note)
func fresh() -> void:
	game.tutorial.active = false
	game.missions.active = false
	game.start_run()
	game.wave_timer = 999
	game.asteroid_timer = 999
	game.boss_timer = 999
	game.combat.shield_time = 999
func open_hole() -> Node2D:
	game.begin_boss("black")
	game.boss.phase = "active"
	game.boss.well_position = Vector2(270,320)
	game.boss.well_duration = 45
	game.boss.cannon_active = false
	return game.boss
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/black-hole-traffic-record.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	fresh()
	var designs: Array[int] = []
	for index in range(10): designs.append(game.spawn_enemy(Vector2(100,200),Vector2.ZERO).visual_variant)
	check(designs==[0,1,2,3,4,0,1,2,3,4],"normal spawn uses all five hulls in a repeatable sequence")
	fresh()
	check(game.spawn_enemy(Vector2(100,200),Vector2.ZERO).visual_variant==0,"new flight restarts the hull sequence")
	fresh()
	var well := open_hole()
	game.update_director(0.7)
	check(game.enemies.size()==2 and game.asteroids.size()==1,"live boss black hole receives aliens and ore")
	check(game.enemies.all(func(actor): return actor.has_meta("gravity_arrival")),"traffic can arrive through side edges smoothly")
	var before: int = game.enemies.size()
	game.update_director(0.01)
	check(game.enemies.size()==before,"small frames do not repeat the spawn")
	var alien: Node2D = game.spawn_enemy(well.well_position+Vector2(100,0),Vector2.ZERO)
	var at: Vector2 = alien.position
	game.black_hole_traffic.affect(alien,at,0.10)
	check(alien.position.distance_to(well.well_position)<at.distance_to(well.well_position),"boss gravity bends ordinary aliens toward its horizon")
	check(alien.scale.x<1,"nearby hull visibly contracts into the horizon")
	well.phase = "firefight"
	game.black_hole_traffic.affect(alien,alien.position,0.1)
	check(alien.scale.is_equal_approx(Vector2.ONE),"surviving hull regains its scale after gravity ends")
	well.phase = "active"
	alien.position = well.well_position+Vector2(-80,0)
	check(game.black_hole_traffic.affect(alien,well.well_position+Vector2(80,0),0),"fast alien sweep cannot cross through the horizon")
	check(not game.enemies.has(alien) and game.run_events.get("enemy_swallowed",0)==1 and game.run_events.get("alien_escaped",0)==0,"swallowed alien is removed without counting as an escape")
	var rock: Node2D = game.spawn_asteroid(well.well_position,Vector2.ZERO,43)
	game.black_hole_traffic.affect(rock,rock.position,0)
	check(not game.asteroids.has(rock) and not rock.reward_family.eligible,"swallowed ore gives no fragment-family reward")
	var comet: Node2D = game.spawn_comet(well.well_position,Vector2.ZERO,31)
	game.black_hole_traffic.affect(comet,comet.position,0)
	check(not game.asteroids.has(comet) and game.comets.pending.is_empty(),"whole comet absorption creates no explosion beyond the horizon")
	for index in range(120): game.black_hole_traffic.step(10)
	check(game.enemies.size()<=game.MAX_ENEMIES and game.asteroids.size()<=game.black_hole_traffic.MAX_ROCKS,"long gravity events keep traffic bounded")
	fresh()
	open_hole()
	game.tutorial.active = true
	game.update_director(10)
	check(game.enemies.is_empty() and game.asteroids.is_empty(),"practical tutorial retains its staged targets")
	game.tutorial.active = false
	game.missions.begin(7)
	game.black_hole_traffic.step(10)
	check(game.enemies.is_empty() and game.asteroids.is_empty(),"finite gravity puzzles retain their authored encounter")
	game.missions.begin(9)
	game.black_hole_traffic.step(0.8)
	check(game.enemies.size()==2,"boss mission receives gravity traffic")
	fresh()
	open_hole()
	game.pause_run()
	game._physics_process(10)
	check(game.enemies.is_empty() and game.asteroids.is_empty(),"paused gravity event cannot spawn traffic")
	game.free()
	await process_frame
	print("BLACK HOLE TRAFFIC: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
