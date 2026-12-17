extends SceneTree
var game: Node2D
var failures := 0
var checks := 0
func _initialize(): run.call_deferred()
func check(ok: bool, text: String):
	checks += 1
	if not ok: failures+=1
	print(("PASS: " if ok else "FAIL: ")+text)
func fresh():
	game.tutorial.active=false
	game.missions.active=false
	game.start_run()
	game.wave_timer=100000
	game.asteroid_timer=100000
	game.boss_timer=100000
func well(at: Vector2) -> Node2D:
	var result=game.Boss.new()
	result.game=game
	result.kind="black"
	result.lingering=true
	result.phase="active"
	result.well_position=at
	game.add_child(result)
	game.lingering_wells.append(result)
	return result
func base_duration(field: Node2D) -> float:
	var distance: float=field.well_position.distance_to(game.ship.position)
	var horizon: float=game.gravity_fields.core_radius(field)-2.0
	var travel:=0.0
	while distance>horizon:
		var portion:=minf(8.0,distance-horizon)
		var speed:=66.0*maxf(field.proximity_multiplier,0.1)*clampf(220.0/maxf(distance,80.0),0.35,1.8)
		travel+=portion/minf(speed,180.0)
		distance-=portion
	return maxf(field.well_duration,travel*1.12+1.0)
func run():
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/oct09-combat-record.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	fresh()
	game.ship.animate(0.02)
	var core=well(game.ship.position+Vector2(0,-70))
	check(game.ship.touches_horizon(core.well_position,31,game.ship.position),"Nose touches horizon while cockpit remains outside")
	check(not game.ship.touches_horizon(core.well_position+Vector2(0,-10),31,game.ship.position),"Clear gap ahead of nose is not a hit")
	game.gravity_fields.apply_player_force(0.0)
	check(game.state==game.State.LOST and game.lives==0 and game.death_time>0,"Hull contact records loss immediately while swallowing continues")
	game.update_death_animation(1.7)
	check(game.death_visual.fire.visible and game.death_visual.hull_mesh.mesh==null,"Flames remain after all hull panels are consumed")
	game.update_death_animation(0.5)
	check(game.death_visual.fire.visible and game.death_visual.fire.scale.x<0.5,"Last flames shrink inward after the pressure wave")
	fresh()
	core=well(game.ship.position+Vector2(0,-550))
	var expected:=base_duration(core)
	core.ensure_capture_duration()
	check(is_equal_approx(core.well_duration,expected+3.0),"Distant black hole receives exactly three extra seconds")
	core.ensure_capture_duration()
	check(is_equal_approx(core.well_duration,expected+3.0),"Lifetime extension is not repeated each frame")
	fresh()
	core=well(game.ship.position+Vector2(0,-230))
	expected=base_duration(core)
	core.ensure_capture_duration()
	check(is_equal_approx(core.well_duration,expected),"Nearby black holes keep the existing lifetime")
	var rock=game.spawn_asteroid(game.ship.position+Vector2(65,-100),Vector2(-90,170),22,8)
	var ammunition:int=game.combat.missiles
	game.gravity_sparks.step(0.02)
	check(rock.player_deflected and rock.velocity.dot(rock.position-game.ship.position)>0,"Gravity defence spark turns an incoming asteroid away")
	check(not game.gravity_sparks.traces.is_empty() and game.combat.missiles==ammunition and rock.health==8,"Defence spark is visible and neither damages nor spends ammunition")
	fresh()
	game.progress.difficulty="extreme_easy"
	game.run_difficulty="extreme_easy"
	game.spawn_enemy(Vector2(270,250),Vector2.ZERO)
	for frame in range(220): game.flight_hints.step(1.0/60.0)
	check(game.flight_hints.highlighted_weapon()=="cannon","Extreme Easy cannon advice selects the cannon highlight")
	game.run_difficulty="easy"
	check(game.flight_hints.highlighted_weapon().is_empty(),"Other modes never highlight an in-flight hint")
	fresh()
	var members:Array=[]
	for i in range(4): members.append(game.spawn_enemy(Vector2(60+i*80,-40),Vector2(0,120)))
	game.formations.create(members)
	check(absf(members[0].position.x-270)>270,"Formation enters from a side")
	var previous:Vector2=members[0].position
	var smooth:=true
	var offscreen:=false
	var onscreen:=false
	for frame in range(60*29):
		game.formations.step(1.0/60.0)
		game.update_enemies(1.0/60.0)
		if game.enemies.has(members[0]):
			smooth=smooth and previous.distance_to(members[0].position)<7.0
			previous=members[0].position
			offscreen=offscreen or previous.x<0 or previous.x>game.arena.x
			onscreen=onscreen or (previous.x>60 and previous.x<game.arena.x-60)
	check(smooth and offscreen and onscreen,"Formation continuously crosses on and off screen without teleporting")
	check(game.run_events.get("alien_escaped",0)==0,"Three side circuits do not count as escapes")
	check(game.formations.groups.size()==1 and game.formations.groups[0].age>=game.formations.groups[0].departure,"Survivors begin their final curved departure after three circuits")
	for frame in range(600):
		game.formations.step(1.0/60.0)
		game.update_enemies(1.0/60.0)
	check(game.run_events.get("alien_escaped",0)>0 and game.projectiles.all(func(shot): return shot.kind=="bullet"),"Survivors' final bottom exits count as escapes and launch no special attack")
	fresh()
	members=[]
	var others:Array=[]
	for i in range(2):
		members.append(game.spawn_enemy(Vector2.ZERO,Vector2.ZERO))
		others.append(game.spawn_enemy(Vector2.ZERO,Vector2.ZERO))
	game.formations.create(members)
	game.formations.create(others)
	game.formations.groups[0].age=1.8
	game.formations.groups[0].side=1.0
	game.formations.groups[1].age=1.8
	game.formations.groups[1].side=1.0
	game.formations.groups[1].seed=game.formations.groups[0].seed
	game.formations.groups[1].path=game.formations.groups[0].path
	game.formations.step(0.0)
	check(game.formations.groups.size()==1 and game.formations.groups[0].members.size()==4,"Nearby compatible formations merge")
	game.clear_actors()
	check(game.formations.groups.is_empty() and game.gravity_sparks.traces.is_empty(),"Run reset clears formations and defence effects")
	print("OCT09 COMBAT: %d checks, %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
