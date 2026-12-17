extends SceneTree
var game: Node2D
var checks := 0
var failures := 0
func _initialize(): run.call_deferred()
func check(ok: bool, note: String):
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+note)
func fresh():
	game.tutorial.active = false
	game.missions.active = false
	game.start_run()
	game.wave_timer = 100000
	game.asteroid_timer = 100000
	game.boss_timer = 100000
	game.ship.position.x = game.arena.x-80.0

func check_formation_cadence(seed: int) -> void:
	# Use the same entrance side, route and player-relative aim for each rate.
	# Compare actual visible shots and leave the normal timed-shot lottery off.
	var counts: Array[int] = []
	for hz in [30,60,120]:
		fresh()
		game.ship.position.x = game.visible_playfield().end.x - 80.0
		var members: Array[Node2D] = []
		for i in range(4):
			var actor: Node2D = game.spawn_enemy(Vector2.ZERO,Vector2.ZERO)
			actor.can_shoot = false
			members.append(actor)
		game.rng.seed = seed
		game.formations.create(members)
		var group: Dictionary = game.formations.groups[0]
		group.seed = 1
		group.path = game.formations.PATHS.find("corkscrew")
		var max_accel := 0.0
		var early_warning := false
		var max_speed := 0.0
		var delta: float = 1.0/hz
		for frame in range(hz*28):
			var previous: Array[Vector2] = []
			for actor in members:
				previous.append(actor.velocity)
			game.formations.step(delta)
			game.update_enemies(delta)
			for index in range(members.size()):
				var actor := members[index]
				max_accel = maxf(max_accel,previous[index].distance_to(actor.velocity)*hz)
				max_speed = maxf(max_speed,actor.velocity.length())
				early_warning = early_warning or (actor.escape_warning_age>=0.0 and not actor.get_meta("formation_committed",false))
		counts.append(game.projectiles.size())
		check(max_speed<=400.01 and max_accel<=game.formations.FOLLOW_ACCELERATION+0.1,
			"Formation speed and acceleration remain bounded at %d Hz (%.0f px/s²)"%[hz,max_accel])
		check(not early_warning,"Only committed dive plans signal the escape at %d Hz"%hz)
	check(counts.min()>0 and counts.max()-counts.min()<=3,
		"Seed %d produces consistent visible maneuvers at 30, 60 and 120 Hz: %s"%[seed,str(counts)])

func run():
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/alien-readability-record.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	# Every ordinary escape visibly warns before the bottom exit, even at high speed.
	for hz in [30,60,120]:
		for speed in [95.0,150.0,220.0]:
			fresh()
			var scout: Node2D = game.spawn_enemy(game.screen_to_world(Vector2(70,game.arena.y*0.40)),Vector2(0,speed))
			scout.sway_enabled = false
			scout.can_shoot = false
			var visible_warning := 0.0
			var charged := false
			for frame in range(hz*10):
				if not game.enemies.has(scout): break
				game.update_enemies(1.0/hz)
				if scout.escape_warning_age>=0.0 and scout.position.y<game.arena.y-24:
					visible_warning += 1.0/hz
					charged = charged or (scout.escape_radiance.visible and scout.escape_radiance.modulate.a>=0.36)
			check(charged and visible_warning>=1.7 and game.run_events.get("alien_escaped",0)==1,"%.0f px/s escape warns for %.2fs before bottom exit at %d Hz"%[speed,visible_warning,hz])
	# Full pause and electron stun freeze electrical timing along with the hull.
	fresh()
	var scout: Node2D = game.spawn_enemy(game.screen_to_world(Vector2(70,game.arena.y-160)),Vector2(0,150))
	scout.sway_enabled = false
	scout.can_shoot = false
	game.update_enemies(0.1)
	var warning_age: float = scout.escape_warning_age
	var warning_color: Color = scout.escape_radiance.modulate
	var at: Vector2 = scout.position
	scout.set_meta("electron_stunned",true)
	game.update_enemies(0.3)
	scout.update_damage_visual(0.3)
	check(is_equal_approx(scout.escape_warning_age,warning_age) and scout.position==at and scout.escape_radiance.modulate==warning_color,"Electron stun freezes charge sparks, backglow and movement")
	scout.remove_meta("electron_stunned")
	game.state = game.State.PAUSED
	game._physics_process(0.3)
	check(is_equal_approx(scout.escape_warning_age,warning_age) and scout.position==at,"Pause freezes the escape telegraph")
	game.state = game.State.PLAYING
	game.update_enemies(0.1)
	check(scout.escape_warning_age>warning_age,"Escape warning resumes continuously after pause")
	scout.shield_guard = true
	scout.update_escape_warning(0.1,game.arena.y,true)
	check(scout.escape_warning_age<0 and not scout.escape_radiance.visible,"Boss guards do not falsely signal an escape")
	# Rounded solo reversals have a continuous velocity instead of a triangle cusp.
	scout.zigzag = true
	scout.phase = 0.0
	var turn_time := PI/(2.0*2.8)
	for hz in [30,60,120]:
		var before: float = (scout.sway_at(turn_time)-scout.sway_at(turn_time-1.0/hz))*hz
		var after: float = (scout.sway_at(turn_time+1.0/hz)-scout.sway_at(turn_time))*hz
		check(absf(after-before)<1000.0/hz,"Solo zigzag eases through the reversal at %d Hz"%hz)
	# Seeds 1 and 2 enter from opposite sides under identical flight inputs.
	check_formation_cadence(1)
	check_formation_cadence(2)
	# One pause produces one event, even while remaining stopped.
	fresh()
	var visible_lane: Vector2 = game.screen_to_world(Vector2(170,300))
	scout = game.spawn_enemy(visible_lane,Vector2.ZERO)
	scout.track_formation_maneuver(0.1,Vector2(100,0),Vector2(85,0))
	scout.track_formation_maneuver(0.1,Vector2(85,0),Vector2(20,0))
	check(not scout.consume_maneuver_shot(),"A momentary speed dip cannot add a pause volley to a turn")
	scout.track_formation_maneuver(0.1,Vector2(20,0),Vector2.ZERO)
	check(scout.consume_maneuver_shot(),"A real formation pause triggers a shot")
	for frame in range(60): scout.track_formation_maneuver(1.0/60.0,Vector2.ZERO,Vector2.ZERO)
	check(not scout.consume_maneuver_shot(),"A stationary alien never repeats the pause event each frame")
	game.formations.create([scout])
	scout.position = visible_lane
	scout.can_shoot = true
	scout.shot_timer = 100.0
	scout.maneuver_shot_pending = true
	game.update_enemies(0.0)
	check(game.projectiles.size()==1 and scout.shot_timer<10.0,"Maneuver fires immediately and resets the ordinary firing timer")
	game.update_enemies(0.0)
	check(game.projectiles.size()==1,"Consumed maneuver does not stack another volley")
	scout.position.x = game.visible_playfield().position.x - 60.0
	scout.maneuver_shot_pending = true
	game.update_enemies(0.0)
	check(game.projectiles.size()==1 and not scout.maneuver_shot_pending,"Offscreen turn drops its event instead of queuing a surprise shot")
	scout.position = visible_lane
	scout.can_shoot = false
	scout.maneuver_shot_pending = true
	game.update_enemies(0.0)
	check(game.projectiles.size()==2,"Formation maneuvers fire independently of the ordinary timed-shot lottery")
	scout.can_shoot = true
	scout.shot_timer = 100.0
	scout.maneuver_shot_pending = true
	game.tutorial.active = true
	game.update_enemies(0.0)
	check(game.projectiles.size()==2,"Practical tutorial does not inherit surprise maneuver volleys")
	print("ALIEN READABILITY: %d checks, %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
