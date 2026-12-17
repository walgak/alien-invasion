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
	game.missions.active = false
	game.tutorial.active = false
	game.progress.difficulty = "normal"
	game.start_run()
	game.boss_timer = 999
	game.wave_timer = 999
	game.asteroid_timer = 999
	game.ship.invulnerable = 0
func comet(at: Vector2, radius: float = 20.0) -> Node2D:
	return game.spawn_comet(at,Vector2(0,100),radius)
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/space-warp-comet-rules.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	fresh()
	var large := comet(Vector2(270,300),43)
	var family: Dictionary = large.blast_family
	game.hit_asteroid(large,large.health)
	check(game.asteroids.size()==2 and game.asteroids.all(func(rock):return rock.radius==31 and rock.blast_family==family),"large comet breaks into two medium nuclei from one family")
	game.comets.resolve()
	check(game.asteroids.size()==2,"parent blast leaves its visible fragments intact")
	for rock in game.asteroids.duplicate(): game.hit_asteroid(rock,rock.health)
	check(game.asteroids.size()==4 and game.asteroids.all(func(rock):return rock.radius==20),"medium nuclei break into four small fragments")
	game.comets.resolve()
	for rock in game.asteroids.duplicate(): game.hit_asteroid(rock,rock.health)
	game.comets.resolve()
	check(game.asteroids.is_empty() and game.comets.blasts.size()==7,"all seven pieces explode, including the four final fragments")
	check(game.run_events.get("comet_destroyed",0)==7,"every destroyed piece reports its gameplay action")
	check(game.presentation_effects_busy(),"completion waits for comet blast visuals")
	game.comets.advance_visuals(0.7)
	check(not game.comets.busy(),"blast presentation ends cleanly")
	fresh()
	var victim = game.spawn_enemy(Vector2(270,330),Vector2.ZERO)
	var rock := comet(Vector2(270,300))
	game.hit_asteroid(rock,rock.health)
	game.comets.resolve()
	check(not game.enemies.has(victim),"a nearby alien is killed by the blast")
	fresh()
	rock = comet(game.ship.position+Vector2(0,-65))
	game.hit_asteroid(rock,rock.health)
	game.comets.resolve()
	check(game.lives==2 and game.state==game.State.PLAYING,"nearby comet costs one life instead of an instant run loss")
	rock = comet(game.ship.position+Vector2(0,-65))
	game.hit_asteroid(rock,rock.health)
	game.comets.resolve()
	check(game.lives==2,"chain explosions respect the hull invulnerability interval")
	fresh()
	game.combat.shield_time = 5.0
	rock = comet(game.ship.position+Vector2(0,-65))
	game.hit_asteroid(rock,rock.health)
	game.comets.resolve()
	check(game.lives==3,"active shield protects from blast damage")
	fresh()
	rock = comet(game.ship.position+Vector2(0,-12))
	game.update_asteroids(0.016)
	check(game.lives==2 and not game.asteroids.has(rock),"direct unshielded comet contact explodes for one life")
	fresh()
	rock = comet(Vector2(270,300),43)
	game.hit_asteroid(rock,rock.health,false)
	check(game.asteroids.is_empty() and not game.comets.busy(),"gravity absorption removes the complete nucleus without a blast through the horizon")
	fresh()
	rock = comet(Vector2(270,300),43)
	game.fire_electron()
	game.electron_beam.step(0.05)
	check(game.electron_beam.stunned(rock) and game.comets.pending.is_empty(),"electron stuns a comet without prematurely detonating it")
	game.electron_beam.advance_detonations(0.49)
	check(game.asteroids.has(rock),"electron stun keeps the nucleus visible until its half-second delay")
	game.electron_beam.advance_detonations(0.02)
	game.comets.resolve()
	check(game.asteroids.is_empty() and game.comets.blasts.size()==1,"electron annihilates the nucleus in a delayed volatile blast without leaving fragments")
	fresh()
	var admitted := 0
	for i in range(50):
		if comet(Vector2(270,300),43) != null: admitted += 1
	for nucleus in game.asteroids.duplicate(): game.hit_asteroid(nucleus,nucleus.health)
	check(admitted==game.comets.MAX_COMETS and game.comets.pending.size()==admitted,"saturated shower reserves every accepted nucleus's explosion instead of dropping damage")
	check(game.asteroids.size()+game.comets.pending.size()<=game.comets.MAX_COMETS,"pending blasts and live fragments share a bounded admission budget")
	fresh()
	for i in range(6): comet(Vector2(230+i*12,300))
	game.hit_asteroid(game.asteroids[0],3)
	game.comets.resolve()
	check(game.comets.blasts.size()==1 and game.comets.pending.size()==5,"chain damage queues the next generation instead of recursive scene mutation")
	game.comets.resolve()
	check(game.comets.pending.size()==1 and game.comets.blasts.size()==5,"chain collision work is capped at four blasts per physics step")
	game.comets.resolve()
	check(game.comets.pending.is_empty() and game.asteroids.is_empty(),"bounded chain still resolves every nucleus")
	game.pause_run()
	var age: float = game.comets.blasts[0].age
	game._process(0.3)
	check(game.comets.blasts[0].age==age,"pause freezes comet explosion animation")
	game.resume_run()
	game._process(0.1)
	check(game.comets.blasts[0].age>age,"resume continues comet explosion from its paused frame")
	fresh()
	game.begin_boss("asteroid")
	game.boss.phase = "firefight"
	var health: float = game.boss.health
	rock = comet(game.boss.body_position+Vector2(0,120))
	game.hit_asteroid(rock,rock.health)
	game.comets.resolve()
	check(game.boss.health==health-18,"ordinary boss receives heavy comet damage")
	fresh()
	game.begin_boss("comet")
	game.boss.phase = "firefight"
	var forge: Node2D = game.boss
	forge.body_position = Vector2(270,280)
	health = forge.health
	check(game.boss_is_shielded() and health == game.comets.BOSS_DAMAGE * 10,
		"The first Normal Comet Forge has a permanent shield and requires ten valid blasts")
	for source in ["primary","special","electron","laser","shield_rock"]:
		game.damage_target(forge,"boss",999,source)
	check(forge.health==health,"all ordinary weapon and reflected-ore damage is blocked")
	family = game.comets.family()
	check(not forge.can_overload(forge.body_position+Vector2(0,165),31,family)
		and forge.can_overload(forge.body_position+Vector2(0,134),31,family),
		"shield cue uses the exact open outer boundary and inclusive exposed inner rim")
	check(not forge.take_comet_blast(forge.body_position+Vector2(0,190),31,family),"blast outside shield cannot damage the forge")
	check(not forge.take_comet_blast(forge.body_position+Vector2(0,90),31,family),"a completely covered nucleus cannot bypass the exposed-rim challenge")
	check(forge.take_comet_blast(forge.body_position+Vector2(0,150),31,family) and forge.health==health-18,"comet straddling shield overloads the forge")
	check(not forge.take_comet_blast(forge.body_position+Vector2(0,150),20,family) and forge.health==health-18,"fragment descendants cannot repeatedly damage the boss from one family")
	check(not forge.can_overload(forge.body_position+Vector2(0,150),20,family),
		"a spent comet family cannot display another vulnerability cue")
	forge.launch_comet()
	rock = game.asteroids[-1]
	check(not game.target_is_exposed(rock,"rock"),"fully covered launching comet is protected by the shield")
	var exposed_inside_time := 0.0
	for i in range(240):
		rock.advance(1.0/60.0,game.ship.position)
		var distance: float = rock.position.distance_to(forge.body_position)
		if distance<forge.shield_radius() and game.target_is_exposed(rock,"rock"): exposed_inside_time+=1.0/60.0
	check(exposed_inside_time>0.5 and exposed_inside_time<1.0,"launched comet has a readable exposed-rim timing window")
	check(not rock.emerging and rock.velocity.length()>220,"emerging comet smoothly accelerates into an incoming hazard")
	family = game.comets.family()
	forge.health = 18
	forge.take_comet_blast(forge.body_position+Vector2(0,150),31,family)
	check(game.boss==null and game.gravity_fields.collapses.size()==1,"final timed blast starts the forge's continuous 3D destruction")
	game.gravity_fields.step_visuals(2.0) if game.gravity_fields.has_method("step_visuals") else game._process(2.0)
	game.show_title()
	check(not game.comets.busy() and game.asteroids.is_empty(),"leaving flight clears queued blasts and all comet pieces")
	print("COMET RULES: %d checks, %d failures" % [checks,failures])
	game.free()
	await process_frame
	quit(1 if failures else 0)
