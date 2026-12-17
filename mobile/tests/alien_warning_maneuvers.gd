extends SceneTree
## Exercise escape telegraphs and maneuver volleys through the live game path.
var game: Node2D
var failures := 0
var checks := 0
func _initialize(): run.call_deferred()
func check(ok: bool, note: String):
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+note)
func fresh():
	game.tutorial.active = false
	game.start_run()
	game.ship.position.x = game.screen_to_world(Vector2(480.0,0.0)).x
	game.ship.invulnerable = 1000.0
	game.wave_timer = 10000.0
	game.asteroid_timer = 10000.0
	game.boss_timer = 10000.0
func advance(delta: float):
	game.formations.step(delta)
	game.update_enemies(delta)
func run():
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/alien-warning-maneuvers-record.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	for hz in [30,60,120]:
		var delta: float = 1.0/hz
		for speed in [80.0,220.0,400.0,800.0]:
			fresh()
			var alien = game.spawn_enemy(game.screen_to_world(Vector2(110,-70)),Vector2(0,speed))
			alien.can_shoot = false
			alien.sway_enabled = false
			var warned_at := -1.0
			var visible_lead := 0.0
			var clock := 0.0
			while game.enemies.has(alien) and clock < 16.0:
				advance(delta)
				clock += delta
				if warned_at < 0.0 and alien.escape_warning_age >= 0.0: warned_at = clock
				if alien.escape_warning_age >= 0.0 and alien.position.y > 0.0 and alien.position.y < game.arena.y-24.0:
					visible_lead += delta
			var available: float = (game.arena.y+24.0+70.0)/speed
			check(game.run_events.get("alien_escaped",0)==1 and warned_at>=0.0 and clock-warned_at>=minf(2.4,available-delta*2.0)-delta,
				"%d Hz ordinary %.0f px/s: warning precedes the bottom exit (%.2fs)"%[hz,speed,clock-warned_at])
			check(visible_lead>minf(1.0,(game.arena.y-24.0)/speed)-delta*2.0,
				"%d Hz ordinary %.0f px/s: sparks remain readable on screen"%[hz,speed])
		# Real curves must shoot at their maneuvers, preserve the timed-shot lottery,
		# and warn before the planned final dive, never because they approach the player.
		for route in [0,1,5,7,8]:
			fresh()
			var members: Array = []
			for index in range(3):
				var alien = game.spawn_enemy(Vector2.ZERO,Vector2.ZERO)
				alien.can_shoot = index==0
				members.append(alien)
			game.rng.seed = 1+route%2
			game.formations.create(members)
			var group: Dictionary = game.formations.groups[0]
			group.path = route
			group.seed = 1
			var first_warning := [-1.0,-1.0,-1.0]
			var escape_times := [-1.0,-1.0,-1.0]
			var no_side_warning := true
			var shots := 0
			var bounded := true
			var clock := 0.0
			while not game.enemies.is_empty() and clock < 42.0:
				var before: Array[Vector2] = []
				for alien in members:
					before.append(alien.velocity)
					alien.shot_timer = 10000.0
				var projectiles: int = game.projectiles.size()
				advance(delta)
				clock += delta
				for index in range(members.size()):
					var alien = members[index]
					bounded = bounded and before[index].distance_to(alien.velocity) <= game.formations.FOLLOW_ACCELERATION*delta+0.01
					if not alien.get_meta("formation_committed",false):
						no_side_warning = no_side_warning and alien.escape_warning_age < 0.0
					if alien.escape_warning_age>=0.0 and first_warning[index]<0.0: first_warning[index]=clock
					if not game.enemies.has(alien) and escape_times[index]<0.0: escape_times[index]=clock
				if clock<group.departure: shots += game.projectiles.size()-projectiles
			var lead := INF
			for index in range(3): lead=minf(lead,escape_times[index]-first_warning[index])
			check(no_side_warning and lead>=1.5 and first_warning[0]<=group.departure-2.7,"%d Hz %s: scheduled sparks precede the fishing dive (min %.2fs)"%[hz,game.formations.PATHS[route],lead])
			check(shots>0,"%d Hz %s: maneuvers produce real aimed shots (%d volleys)"%[hz,game.formations.PATHS[route],shots])
			check(bounded,"%d Hz %s: acceleration and braking remain bounded"%[hz,game.formations.PATHS[route]])
		# An intentional deceleration produces exactly one actual volley, with
		# a simultaneous timer expiry folded into that same shot.
		fresh()
		var firing_position: Vector2 = game.screen_to_world(Vector2(200,300))
		var shooter = game.spawn_enemy(firing_position,Vector2.ZERO)
		shooter.sway_enabled = false
		shooter.can_shoot = true
		shooter.shot_timer = 10000.0
		var previous := Vector2(180,0)
		for frame in range(hz):
			var next := Vector2(180.0*(1.0-float(frame+1)/hz),0)
			shooter.track_formation_maneuver(delta,previous,next)
			if shooter.maneuver_shot_pending: shooter.shot_timer=0.0
			game.update_enemies(0.0)
			previous=next
		check(game.projectiles.size()==1,"%d Hz: a pause fires once and does not stack with a timed volley"%hz)
		var shots_at_rest: int = game.projectiles.size()
		for frame in range(hz):
			shooter.track_formation_maneuver(delta,Vector2.ZERO,Vector2.ZERO)
			game.update_enemies(0.0)
		check(game.projectiles.size()==shots_at_rest,"%d Hz: holding the pause never creates a shot per frame"%hz)
		# Another sharp bend is a separate event after the pause.
		previous=Vector2(180,0)
		for frame in range(hz):
			var next := Vector2(180,0).rotated(float(frame+1)/hz*PI)
			shooter.track_formation_maneuver(delta,previous,next)
			game.update_enemies(0.0)
			previous=next
		check(game.projectiles.size()==shots_at_rest+1,"%d Hz: a sharp return fires exactly one volley"%hz)
		# Offscreen turns are consumed, not saved to surprise the next entrance.
		game.formations.create([shooter])
		# Keep the fixture inside the firing band after its offscreen arrival.
		shooter.position=game.screen_to_world(Vector2(-90.0,300.0))
		shooter.maneuver_shot_pending=true
		shooter.shot_timer=10000.0
		game.update_enemies(0.0)
		shooter.position=firing_position
		game.update_enemies(0.0)
		check(game.projectiles.size()==shots_at_rest+1,"%d Hz: an offscreen turn never queues an entrance volley"%hz)
		shooter.can_shoot=false
		shooter.shot_timer=-1.0
		game.update_enemies(0.0)
		check(game.projectiles.size()==shots_at_rest+1,"%d Hz: the difficulty lottery still gates timed shots"%hz)
		shooter.maneuver_shot_pending=true
		game.update_enemies(0.0)
		check(game.projectiles.size()==shots_at_rest+2,"%d Hz: formation maneuvers fire even without ordinary timed-fire eligibility"%hz)
	# Identical scouts warn on the same flight clock when the player changes
	# lanes or moves close. A late teleport cannot reset their committed plan.
	for hz in [30,60,120]:
		var warnings: Array[float] = []
		for player_y in [170.0,480.0,850.0]:
			fresh()
			game.ship.position.y = player_y
			var scout = game.spawn_enemy(game.screen_to_world(Vector2(110,-70)),Vector2(0,180))
			scout.sway_enabled=false
			var clock:=0.0
			while scout.escape_warning_age<0.0 and clock<8.0:
				advance(1.0/hz)
				clock+=1.0/hz
			warnings.append(clock)
		check(warnings.max()-warnings.min()<0.001,"%d Hz: escape warning is independent of player proximity"%hz)
	for velocity in [Vector2.ZERO,Vector2(0,-120),Vector2(0,0.5)]:
		fresh()
		var sentry = game.spawn_enemy(game.screen_to_world(Vector2(110,650)),velocity)
		sentry.sway_enabled = false
		for frame in range(600): game.update_enemies(1.0/60.0)
		check(sentry.escape_warning_age<0.0 and not sentry.escape_radiance.visible,"Stationary or upward flight never signals an escape: "+str(velocity))
	fresh()
	var reversed = game.spawn_enemy(game.screen_to_world(Vector2(110,650)),Vector2(0,180))
	game.update_enemies(0.1)
	reversed.velocity = Vector2(0,-120)
	game.update_enemies(0.1)
	check(reversed.escape_warning_age<0.0,"Reversing the flight cancels its escape intent")
	fresh()
	var flock: Array = []
	for index in range(3): flock.append(game.spawn_enemy(Vector2.ZERO,Vector2.ZERO))
	game.formations.create(flock)
	for frame in range(120): advance(1.0/60.0)
	var group_age: float = game.formations.groups[0].age
	var lead_position: Vector2 = flock[0].position
	var lead_depth: float = flock[0].formation_depth
	for alien in flock: alien.set_meta("electron_stunned",true)
	for frame in range(60): advance(1.0/60.0)
	check(game.formations.groups[0].age==group_age and flock[0].position==lead_position and flock[0].formation_depth==lead_depth,
		"Electron stun freezes the formation route, altitude and dive schedule together")
	# The live pause/stun guards freeze warning motion and the explicit spark clock.
	fresh()
	var charged = game.spawn_enemy(game.screen_to_world(Vector2(110,650)),Vector2(0,180))
	charged.can_shoot=false
	game.update_enemies(0.1)
	check(charged.escape_radiance.visible and charged.escape_radiance.show_behind_parent,
		"Escape sparks have a visible additive glow behind the hull")
	var pose: Vector2 = charged.position
	var warning: float = charged.escape_warning_age
	game.pause_run()
	for frame in range(60): game._physics_process(1.0/60.0)
	check(charged.position==pose and charged.escape_warning_age==warning,"Pause freezes both the hull and escape sparks")
	game.resume_run()
	charged.set_meta("electron_stunned",true)
	for frame in range(60): game.update_enemies(1.0/60.0)
	check(charged.position==pose and charged.escape_warning_age==warning,"Electron stun freezes the escape warning without firing")
	charged.remove_meta("electron_stunned")
	game.update_enemies(0.1)
	check(charged.escape_warning_age>warning and charged.position.y>pose.y,"Resuming advances the same warning without restarting it")
	charged.shield_guard=true
	charged.update_escape_warning(0.1,game.arena.y,true)
	check(charged.escape_warning_age<0.0 and not charged.escape_radiance.visible,"Shield guards never signal an escape")
	# Ordinary flight speed changes are integrated without a one-frame jump.
	for hz in [30,60,120]:
		fresh()
		var alien=game.spawn_enemy(Vector2(100,200),Vector2(0,100))
		alien.sway_enabled=false
		alien.advance(0.1)
		alien.velocity=Vector2(0,300)
		alien.advance(1.0/hz)
		check(alien.flight_velocity.y>100.0 and alien.flight_velocity.y<160.0,"%d Hz: ordinary acceleration is eased"%hz)
		for frame in range(hz-1): alien.advance(1.0/hz)
		check(absf(alien.position.y-(210.0+300.0-200.0*(1.0-exp(-8.0))/8.0))<0.02,
			"%d Hz: ordinary eased displacement agrees across frame rates"%hz)
	print("ALIEN WARNING / MANEUVERS: %d checks, %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
