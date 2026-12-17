extends SceneTree
## Validate the authored second chapter, saved progression, result feedback and
## real mechanics used by its puzzles. No player save or live account is used.
var game: Node2D
var checks := 0
var failures := 0
var aim_window := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS: " if ok else "FAIL: ",note)
func fresh(id: int) -> void:
	game.missions.active = false
	game.tutorial.active = false
	game.progress.difficulty = "normal"
	game.start_run()
	game.missions.begin(id)
func frame() -> void:
	game._physics_process(1.0/60.0)
	game._process(1.0/60.0)
func tick(seconds: float) -> void:
	for i in range(ceili(seconds*60)): frame()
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
func move_to(x: float) -> void:
	game.ship.target_x = x
	for step in range(180):
		if absf(game.ship.position.x-x)<0.01: break
		frame()
	tick(0.35)
func clear_leftovers() -> void:
	# Exercise finite breakup and presentation rather than hiding live comets.
	for generation in range(3):
		for rock in game.asteroids.duplicate(): game.hit_asteroid(rock,rock.health)
		game.comets.resolve()
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/mission-batch-two.cfg")
	DirAccess.remove_absolute("/tmp/mission-batch-two.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	check(game.missions.MISSIONS.size()==20,"exactly two review batches are available")
	for id in range(10,20):
		fresh(id)
		var entry: Dictionary = game.missions.MISSIONS[id]
		var last := 0.0
		var ordered := true
		for event in game.missions.schedule:
			ordered = ordered and float(event.at)>=last
			last = event.at
		check(ordered and not entry.events.is_empty(),"Level%d has a finite ordered timeline"%(id+1))
		game.missions.step(last+0.1)
		check(game.enemies.size()==game.missions.count_enemies(),"Level%d has the authored target count"%(id+1))
		check(is_instance_valid(game.boss)==(id==19),"Level%d reserves boss pressure for the milestone"%(id+1))
		var snapshot: Array = []
		for actor in game.enemies+game.asteroids: snapshot.append([actor.position,actor.velocity,actor.get_script().resource_path])
		fresh(id)
		game.rng.seed = 321987
		game.missions.step(last+0.1)
		var repeat: Array = []
		for actor in game.enemies+game.asteroids: repeat.append([actor.position,actor.velocity,actor.get_script().resource_path])
		check(snapshot==repeat,"Level%d retries preserve its encounter layout"%(id+1))
		# Completion bookkeeping is separate from the real puzzle solutions below.
		game.ship.position = Vector2(35,920)
		for enemy in game.enemies.duplicate(): game.destroy_enemy(enemy,true,"primary")
		if is_instance_valid(game.boss): game.defeat_boss(game.boss)
		clear_leftovers()
		for step in range(600):
			if not game.missions.active: break
			frame()
		check(game.missions.won and game.state==game.State.PAUSED,"Level%d reaches a result after its effects and cushion"%(id+1))
		await process_frame
	# The shower lanes must require movement, yet have a normal-speed safe route.
	for id in [10,12]:
		fresh(id)
		tick(26.0)
		check(game.state==game.State.LOST,"Level%d cannot be cleared by leaving the ship parked"%(id+1))
		fresh(id)
		game.ship.target_x = game.arena.x*0.80
		for step in range(1800):
			if not game.missions.active or game.state!=game.State.PLAYING: break
			var next_y := -INF
			for hazard in game.asteroids:
				if hazard.velocity.y>0.0 and hazard.position.y<game.ship.position.y+hazard.radius+game.Ship.HIT_RADIUS:
					next_y=maxf(next_y,hazard.position.y)
			if next_y>-INF:
				var right_edge := 0.0
				for hazard in game.asteroids:
					if absf(hazard.position.y-next_y)<8.0: right_edge=maxf(right_edge,hazard.position.x)
				game.ship.target_x = game.arena.x*(0.20 if right_edge>game.arena.x*0.60 else 0.80)
			frame()
		check(game.missions.won and game.lives==3,"Level%d has a safe moving-lane route at real ship speed"%(id+1))
	# The introductory comet reaches both nearby sentries through actual bullets.
	fresh(11)
	game.combat.press(0,game.ship.position)
	tick(6.0)
	check(game.missions.skill_counts.get("comet_kill",0)==2,"Level12 primary fire triggers the two-sentry blast solution")
	game.combat.release(0,game.ship.position)
	check(game.asteroids.size()>0 and game.missions.active,"stationary comet fragments keep the puzzle open until cleared")
	clear_leftovers()
	tick(4.0)
	check(game.missions.won,"Level12 completes after the remaining fragments explode")
	# The ship never fires: the supplied shield must do the work itself.
	fresh(13)
	tick(14.0)
	check(game.missions.skill_counts.get("comet_kill",0)==1,"Level14 shield returns the real comet into the sentry")
	# The eased shield catch and its descendants finish before the existing
	# three-second completion cushion. Allow their real exit/effect time.
	if not game.missions.won: tick(4.0)
	check(game.missions.won,"Level14 reaches a finish after its side meteors pass")
	fresh(15)
	game.combat.press(0,game.ship.position)
	tick(4.0)
	game.combat.release(0,game.ship.position)
	check(game.missions.skill_counts.get("comet_kill",0)==3,"Level16 starting fire times a real blast across all three sentries")
	# Two independent fields swallow two authored lanes without extra ammo.
	fresh(16)
	tick(1.1)
	game.combat.gravity_armed = true
	game.combat.queue_gravity(game.missions.point({"x":0.28,"y":0.2})+Vector2(0,40))
	tick(7.8)
	check(game.combat.gravity_charge>=10.0 and game.combat.gravity_charge<20.0,"Level17 retains the supplied second gravity shot")
	tick(0.3)
	game.combat.gravity_armed = true
	game.combat.queue_gravity(game.missions.point({"x":0.72,"y":0.2})+Vector2(0,40))
	for i in range(480):
		if i%6==0 and game.gravity_is_active():
			game.combat.press(7,game.ship.position)
			game.combat.release(7,game.ship.position)
		frame()
	check(game.missions.skill_counts.get("gravity_kill",0)>=4,"Level17 earns its skill through two actual gravity fields")
	# Find a physical reflection solution for each sentry in level18.
	fresh(17)
	tick(0.6)
	var mirror_faces: Array = []
	for mirror in game.asteroids: mirror_faces.append(mirror.rotation)
	tick(0.8)
	var stable := true
	for index in range(game.asteroids.size()):
		stable = stable and is_equal_approx(game.asteroids[index].rotation,mirror_faces[index]) and game.asteroids[index].spin==0.0
	check(stable,"Level18 mirror faces stay still while the player reads and aims")
	game.combat.activate_laser()
	var solved := true
	for target in game.enemies.duplicate():
		var aim_x := reflected_aim(target)
		check(aim_window>=12,"Level18 sentry has at least a twelve-pixel horizontal aiming window")
		if aim_x<0:
			solved = false
			continue
		move_to(aim_x)
		# Re-aim after movement settles: the visible ship bank shifts the muzzle.
		aim_x = reflected_aim(target)
		if aim_x<0:
			solved = false
			continue
		move_to(aim_x)
		game.combat.press(0,game.ship.position)
		frame()
		game.combat.release(0,game.ship.position)
	check(solved and game.missions.skill_counts.get("reflected_laser_kill",0)==2,"Level18 has reachable reflected laser solutions for both sentries")
	check(game.combat.laser_time>0.0,"the supplied laser budget leaves time for the mixed shower")
	# Chapter paging maps each visible slot to the right briefing.
	game.show_title()
	game.progress.unlocked_mission = 19
	var frontend: Control = game.interface.frontend
	for page in range(2):
		frontend.open_page("levels")
		frontend.levels_page = page
		for slot in range(10):
			frontend.open_page("levels")
			frontend.activate(slot)
			check(frontend.brief_index==page*10+slot and frontend.page=="mission_brief","paged level%d opens its matching briefing"%(page*10+slot+1))
	# Surviving an escaped scout still gives consistent, persisted failure help.
	game.progress.early_losses.mission = 0
	game.progress.difficulty_hint_shown.mission = false
	for attempt in range(3):
		fresh(10)
		game.missions.cursor = game.missions.schedule.size()
		game.run_events["alien_escaped"] = 1
		game.missions.step(3.1)
		check(game.state==game.State.PAUSED and not game.missions.won and not game.loss_quip.is_empty(),"surviving failure%d gets a quip and retry screen"%(attempt+1))
		game.record_failure()
		check(game.progress.early_losses.mission==attempt+1,"failure%d counts only once"%(attempt+1))
	check(game.suggest_difficulty and "Three quick exits" in frontend.subtitle.text,"third early surviving failure offers a difficulty adjustment")
	var saved = load("res://scripts/progress.gd").new()
	check(saved.early_losses.mission==3 and saved.difficulty_hint_shown.mission,"failure streak and suggestion state persist")
	var config := ConfigFile.new()
	config.set_value("missions","unlocked",9)
	config.set_value("missions","medals",{"first-rift@normal":1})
	config.save("/tmp/mission-batch-two.cfg")
	saved = load("res://scripts/progress.gd").new()
	check(saved.unlocked_mission==10,"old completed level10 save unlocks new level11")
	config.set_value("missions","unlocked",9)
	config.set_value("missions","medals",{})
	config.save("/tmp/mission-batch-two.cfg")
	saved = load("res://scripts/progress.gd").new()
	check(saved.unlocked_mission==9,"old uncompleted level10 save does not skip the boss")
	game.arena = Vector2(540,1170)
	game.top_inset = 60.0
	game.bottom_inset = 40.0
	fresh(17)
	tick(0.6)
	game.combat.activate_laser()
	for target in game.enemies.duplicate():
		var aim_x := reflected_aim(target)
		check(aim_x>0 and aim_window>=12,"Tall iPhone sentry retains a twelve-pixel aiming window")
		if aim_x<0: continue
		move_to(aim_x)
		aim_x = reflected_aim(target)
		if aim_x<0: continue
		move_to(aim_x)
		game.combat.press(0,game.ship.position)
		frame()
		game.combat.release(0,game.ship.position)
	check(game.missions.skill_counts.get("reflected_laser_kill",0)==2 and game.combat.laser_time>9.0,"Tall iPhone level18 reflects both actual kills within one second of laser use")
	print("MISSION BATCH TWO: %d checks, %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
