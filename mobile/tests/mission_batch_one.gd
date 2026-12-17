extends SceneTree
var game: Node2D
var checks := 0
var failures := 0
var aim_window := 0
func _initialize(): run.call_deferred()
func check(ok: bool, note: String):
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+note)
func fresh(id: int):
	game.missions.active=false
	game.tutorial.active=false
	game.start_run()
	game.missions.begin(id)
func frame():
	game._physics_process(1.0/60.0)
	game._process(1.0/60.0)
func tick(seconds: float):
	for i in range(ceili(seconds*60)):
		frame()
func reflected_aim(target: Node2D) -> float:
	var original: Vector2 = game.ship.position
	var aim := -1.0
	var closest: float = game.Enemy.HIT_RADIUS+4.0
	var consecutive := 0
	aim_window = 0
	for x in range(35,505):
		game.ship.position.x = x
		var ray: Array[Vector2] = game.reflected_laser(game.ship.muzzle_position(3,0,true))
		var misses := INF
		for segment in range(0,ray.size()-1,2):
			if not game.laser_segment_reflections[segment/2]: continue
			var distance := Geometry2D.get_closest_point_to_segment(target.position,ray[segment],ray[segment+1]).distance_to(target.position)
			misses = minf(misses,distance)
			if distance<closest:
				closest = distance
				aim = x
		consecutive = consecutive+1 if misses<game.Enemy.HIT_RADIUS+4.0 else 0
		aim_window = maxi(aim_window,consecutive)
	game.ship.position = original
	return aim
func move_to(x: float):
	game.ship.target_x = x
	for step in range(180):
		if absf(game.ship.position.x-x)<0.01: break
		frame()
func run():
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/mission-batch-one.cfg")
	OS.set_environment("ALIEN_FLIGHT_WINGS","0")
	DirAccess.remove_absolute("/tmp/mission-batch-one.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	check(game.missions.MISSIONS.size()==20,"Two review batches contain twenty levels; first-batch regression covers levels1–10")
	for id in range(10):
		fresh(id)
		var entry: Dictionary=game.missions.MISSIONS[id]
		var last := -1.0
		var ordered := true
		for event in entry.events:
			ordered = ordered and event.at>=last
			last=event.at
		check(ordered,"Level %d has an ordered finite timeline"%(id+1))
		game.missions.step(last+0.1)
		var count: int=game.enemies.size()
		check(count==game.missions.count_enemies(),"Level %d spawns its exact formation"%(id+1))
		check(is_instance_valid(game.boss)==(id==9),"Boss only appears in level ten")
		var snapshot: Array=[]
		for enemy in game.enemies: snapshot.append([enemy.position,enemy.velocity,enemy.shot_timer,enemy.can_shoot])
		game.missions.step(0.1)
		check(game.enemies.size()==count,"Completed schedule never spawns extra filler")
		fresh(id)
		game.rng.seed=987654 # Gameplay schedule is independent of cosmetic RNG.
		game.missions.step(last+0.1)
		var again: Array=[]
		for enemy in game.enemies: again.append([enemy.position,enemy.velocity,enemy.shot_timer,enemy.can_shoot])
		check(snapshot==again,"Level %d repeats its layout and firing schedule"%(id+1))
		# Exercise victory bookkeeping with all required actors, not counters.
		for enemy in game.enemies.duplicate(): game.destroy_enemy(enemy,true,"primary")
		if is_instance_valid(game.boss): game.defeat_boss(game.boss)
		for rock in game.asteroids.duplicate(): game.remove_asteroid(rock)
		for i in range(3000):
			if not game.missions.active: break
			# Final death field is a real encounter: simulate repeated resistance.
			if i%6==0 and game.gravity_is_active():
				game.combat.press(7,game.ship.position)
				game.combat.release(7,game.ship.position)
			frame()
			if i%120==0: await process_frame
		check(game.missions.won and game.state==game.State.PAUSED,"Level %d completes after necessary effects"%(id+1))
		await process_frame
	# Real shield-return trajectory must cause the credited kill.
	fresh(4)
	tick(12.0)
	check(game.missions.skill_counts.get("shield_rock_kill",0)==1,"Authored shield layout permits a real returned-rock kill")
	check(game.missions.won,"Shield puzzle reaches its finish without extra spawns")
	# The actual ray geometry must have a reachable reflected hit.
	fresh(5)
	tick(0.6)
	var target: Node2D=game.enemies[0]
	var mirror: Node2D = game.asteroids[0]
	var initial_face: float = mirror.rotation
	tick(0.8)
	check(is_equal_approx(mirror.rotation,initial_face) and mirror.spin==0.0,"Authored bank-shot face stays readable while the player aims")
	var aim_x := reflected_aim(target)
	check(aim_x>0,"Bank-shot layout has a reachable reflected solution")
	check(aim_window>=12,"Bank shot has at least a twelve-pixel horizontal aiming window")
	if aim_x>0:
		move_to(aim_x)
		game.combat.activate_laser()
		game.combat.press(0,game.ship.position)
		frame()
		game.combat.release(0,game.ship.position)
		check(game.missions.skill_counts.get("reflected_laser_kill",0)>0,"Only an actual reflected laser kill earns the bank-shot goal")
	fresh(6)
	tick(0.6)
	game.ship.position.x=game.arena.x*0.34
	game.ship.target_x=game.ship.position.x
	game.combat.activate_laser()
	game.ship.position.x -= game.ship.muzzle_position(3,0,true).x-game.ship.position.x
	game.ship.target_x=game.ship.position.x
	game.combat.press(0,game.ship.position)
	tick(0.7)
	game.combat.release(0,game.ship.position)
	tick(4.0)
	check(game.missions.skill_counts.get("laser_rock_kill",0)>0,"Laser pushes an authored rock into its actual target")
	check(game.combat.laser_time>0.0,"One supplied laser charge leaves time for the second position")
	fresh(7)
	tick(1.1)
	game.combat.gravity_armed=true
	game.combat.queue_gravity(Vector2(game.arena.x*0.5,game.missions.point({"x":0.5,"y":0.2}).y+40))
	tick(5)
	check(game.missions.skill_counts.get("gravity_kill",0)>=3,"Well placement swallows the actual authored line")
	# Merely launching into empty space or primary kills cannot earn technique.
	fresh(7)
	game.missions.step(1.1)
	game.record_action("gravity_launched")
	for enemy in game.enemies.duplicate(): game.destroy_enemy(enemy,true,"primary")
	check(not game.missions.skill_earned(),"Empty gravity use cannot claim a tactical kill")
	fresh(5)
	game.missions.step(0.6)
	game.ship.position.x=game.enemies[1].position.x
	game.ship.target_x=game.ship.position.x
	game.combat.activate_laser()
	game.combat.press(0,game.ship.position)
	tick(0.1)
	check(game.missions.skill_counts.get("reflected_laser_kill",0)==0,"A straight laser kill cannot claim reflection credit")
	# A missed interception still fails the objective after the regular cushion.
	fresh(0)
	game.missions.step(7.1)
	for enemy in game.enemies.duplicate(): game.destroy_enemy(enemy)
	game.spawn_enemy(Vector2(270,game.arena.y+game.Enemy.HIT_RADIUS+1.0),Vector2.ZERO)
	game.update_enemies(0.0)
	game.missions.step(0.1)
	check(game.state==game.State.PLAYING and game.lives==3 and not game.missions.won,"A missed interception leaves the hull intact while the mission resolves")
	game.clear_hazards()
	game.particles.clear()
	game.combat_presentation.clear()
	game.missions.step(3.1)
	check(not game.missions.won and game.state==game.State.PAUSED,"Surviving an escape offers retry rather than false victory")
	check(game.progress.unlocked_mission==10,"Completing the first batch unlocks only the first level of the next batch")
	var saved=load("res://scripts/progress.gd").new()
	check(saved.mission_medals.size()==10,"Per-level review medals persist")
	# Real iPhone14Pro logical aspect and safe areas, independent of host display.
	game.arena = Vector2(540,1170)
	game.view_size = game.arena
	game.top_inset = 60.0
	game.bottom_inset = 40.0
	fresh(5)
	tick(0.6)
	aim_x = reflected_aim(game.enemies[0])
	check(aim_x>0 and aim_window>=12,"Tall iPhone bank-shot face retains a twelve-pixel aiming window")
	if aim_x>0:
		move_to(aim_x)
		game.combat.activate_laser()
		game.combat.press(0,game.ship.position)
		frame()
		game.combat.release(0,game.ship.position)
	check(game.missions.skill_counts.get("reflected_laser_kill",0)==1,"Tall iPhone bank shot produces an actual reflected kill")
	print("MISSION BATCH ONE: %d checks, %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
