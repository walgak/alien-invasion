extends SceneTree
## End-to-end cadence and weapon targeting. No save or real-time waits are used.
var game: Node2D
var checks := 0
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+label)

func clear_residuals() -> void:
	# Cleanup actor-owned effects without resetting ordinary victory/deck state.
	game.clear_actors()
	await process_frame

func ready_capital() -> Node2D:
	game.start_run("colossus")
	game.boss.step(2.41)
	return game.boss

func clear_shots() -> void:
	for shot in game.projectiles.duplicate(): game.remove_projectile(shot)

func shoot_through(at: Vector2, amount: int = 1) -> void:
	var shot: Node2D = game.weapons.spawn_shot(game,at+Vector2(0,140),Vector2(0,-850))
	shot.damage = amount
	game.update_projectiles(.25)

func cadence_checks() -> void:
	game.start_run()
	check(not game.colossus_due() and game.bosses_defeated==0 and game.colossi_defeated==0,"new run starts without a capital milestone")
	for victory in range(1,16):
		var ordinary: String = game.next_boss_kind()
		check(ordinary in game.NORMAL_BOSS_KINDS,"ordinary encounter %d comes from the normal deck"%victory)
		game.begin_boss(ordinary)
		game.boss.phase = "firefight"
		# Exercise the shared victory dispatcher. Each ordinary boss's damage
		# gate is covered independently (the comet forge ignores direct hits).
		game.defeat_boss(game.boss)
		check(game.bosses_defeated==victory,"ordinary victory %d advances the ordinary counter once"%victory)
		if victory%5!=0:
			check(not game.colossus_due() and game.boss_timer>=40.0,"ordinary victory %d retains normal pacing before the next milestone"%victory)
		else:
			check(game.colossus_due() and game.boss_timer==0.0,"ordinary victory %d schedules a capital ship immediately after recovery"%victory)
			var normal_deck: Array[String] = game.boss_deck.duplicate()
			check(game.next_boss_kind()=="colossus" and game.boss_deck==normal_deck,"capital selection at %d does not consume the normal deck"%victory)
			await clear_residuals()
			game.update_director(.01)
			check(game.pending_boss=="colossus" and game.boss_warning>0.0,"milestone %d enters the capital warning through the normal director"%victory)
			game.update_director(3.1)
			check(is_instance_valid(game.boss) and game.boss.kind=="colossus","milestone %d instantiates the capital class"%victory)
			if not is_instance_valid(game.boss): return
			var capital: Node2D = game.boss
			capital.step(2.41)
			var percent: int = game.difficulty_percent()
			for reactor in range(3):
				capital.take_hit(999999)
				if reactor<2: capital.step(.81)
			check(not is_instance_valid(game.boss) and game.colossi_defeated==victory/5,"milestone %d records exactly one capital victory"%victory)
			check(game.bosses_defeated==victory and game.difficulty_percent()==percent,"capital victory at %d preserves ordinary difficulty"%victory)
			check(game.last_colossus_milestone==victory and not game.colossus_due() and game.boss_timer>=40.0,"capital victory at %d returns to normal pacing without repeating"%victory)
			check(game.boss_deck==normal_deck,"capital battle at %d preserves the pending normal deck"%victory)
		await clear_residuals()
	game.start_run()
	check(game.bosses_defeated==0 and game.colossi_defeated==0 and game.last_colossus_milestone==0 and not game.colossus_due(),"new run resets all capital and ordinary milestones")
	check(game.next_boss_kind() in game.NORMAL_BOSS_KINDS,"first encounter after a restart is ordinary")

func targeting_checks() -> void:
	var capital := ready_capital()
	var core: Vector2 = game.target_position(capital,"boss")
	check(core.is_equal_approx(capital.damage_position()) and core.distance_to(capital.body_position)>capital.hit_radius()*2.0,"exposed reactor has a distinct shared target position")
	var health: float = capital.health
	shoot_through(capital.body_position)
	check(capital.health==health,"a swept bullet through central armor misses the active left reactor")
	clear_shots()
	shoot_through(core)
	check(capital.health==health-1.0 and game.projectiles.is_empty(),"a swept bullet damages and stops at the actual exposed reactor")
	game.combat.press(9,core)
	game.combat.release(9,core)
	var rockets: Array = game.projectiles.filter(func(shot): return shot.kind=="rocket" and shot.homing_target==capital)
	check(rockets.size()==1 and game.combat.missiles==29,"tapping the off-center reactor launches one targeted cannon")
	health = capital.health
	for frame in range(180):
		if game.projectiles.is_empty(): break
		game.update_projectiles(1.0/60.0)
	check(capital.health==health-3.0 and game.projectiles.is_empty(),"homing cannon reaches the exposed reactor instead of the body anchor")
	check(game.fire_electron() and game.electron_beam.pending.size()==1 and Vector2(game.electron_beam.pending[0].at).is_equal_approx(core),"electron target annotation uses the exposed reactor")
	health = capital.health
	game.electron_beam.step(.02)
	check(game.electron_beam.stunned(capital) and capital.health==health,"electron contact stuns the real reactor before its delayed explosion")
	for frame in range(31): game.electron_beam.step(1.0/60.0)
	check(not game.electron_beam.stunned(capital) and capital.health==health-3.0,"electron detonation damages the same exposed reactor after half a second")
	game.combat.laser_stock = 1
	game.combat.activate_laser()
	game.ship.weapon_level = 3
	game.ship.position.x += core.x-game.ship.muzzle_position(3,0,true).x
	game.ship.target_x = game.ship.position.x
	game.combat.press(0,game.ship.position)
	health = capital.health
	game.update_laser(.26)
	game.combat.release(0,game.ship.position)
	check(capital.health==health-1.0,"continuous line laser stops and deals exposure damage at the off-center reactor")
	health = capital.health
	game.gravity_fields.shockwaves.append({"at":core,"age":0.0,"radius":20.0,"fired":false})
	game.gravity_fields.step(.36)
	check(capital.health==health-5.0,"a local gravity shockwave damages the exposed reactor without reaching the body anchor")
	capital.take_hit(999999)
	health = capital.health
	check(capital.phase=="overload" and not game.target_is_exposed(capital,"boss"),"reactor transition closes exposure through the shared stage gate")
	shoot_through(game.target_position(capital,"boss"),99)
	game.damage_target(capital,"boss",99)
	check(capital.health==health,"swept shots and direct shared damage cannot skip an overload")
	var ammunition: int = game.combat.missiles
	check(not game.combat.launch_cannon(capital) and game.combat.missiles==ammunition,"closed reactor cannot spend targeted cannon ammunition")
	check(not game.fire_electron(),"closed reactor cannot start an empty electron chain")
	clear_shots()
	capital.step(.81)
	check(capital.active_reactor()==2 and game.target_is_exposed(capital,"boss"),"overload opens the right-hand reactor through the same target gate")
	health = capital.health
	shoot_through(core)
	check(capital.health==health,"old left reactor cannot damage the newly opened right reactor")
	clear_shots()
	shoot_through(game.target_position(capital,"boss"))
	check(capital.health==health-1.0,"new right reactor accepts actual swept damage")

func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/capital-cadence-record.cfg")
	DirAccess.remove_absolute("/tmp/capital-cadence-record.cfg")
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	await cadence_checks()
	targeting_checks()
	game.free()
	await process_frame
	print("CAPITAL CADENCE: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
