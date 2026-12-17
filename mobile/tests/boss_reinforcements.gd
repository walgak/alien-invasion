extends SceneTree
var game:Node2D
var failed:=false
var checks:=0
func _initialize(): run.call_deferred()
func check(ok:bool,note:String):
	checks+=1
	failed=failed or not ok
	print("PASS: " if ok else "FAIL: ",note)
func fresh(mode:String):
	game.missions.active=false
	game.progress.difficulty=mode
	game.start_run()
	game.begin_boss("asteroid")
	game.boss.phase="firefight"
func run():
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/boss-reinforcement-record.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	for mode in ["extreme_easy","easy","normal","hard","extreme"]:
		fresh(mode)
		game.update_boss_reinforcements(6.1)
		check(game.enemies.size()==(3 if mode=="extreme" else (2 if mode=="hard" else 0)),mode+" has the intended reinforcement size")
		check(not game.boss_is_shielded(),"New arrivals never re-shield the boss")
		for i in range(20): game.update_boss_reinforcements(10.0)
		check(game.enemies.size()==(6 if mode=="extreme" else (4 if mode=="hard" else 0)),mode+" keeps a bounded reinforcement count")
	fresh("hard")
	game.missions.begin(9)
	game.begin_boss("black")
	game.boss.phase="firefight"
	var before:int=game.enemies.size()
	game.update_boss_reinforcements(6.1)
	check(game.enemies.size()>before,"Hard mission boss also receives reinforcements")
	game.boss.phase="warning"
	game.boss_reinforcement_timer=2.0
	game.update_boss_reinforcements(10.0)
	check(game.boss_reinforcement_timer==2.0,"Special attacks suspend the reinforcement timer")
	game.boss.phase="firefight"
	game.missions.completing=true
	game.update_boss_reinforcements(10.0)
	check(game.boss_reinforcement_timer==2.0,"Mission result cannot spawn new aliens")
	game.clear_actors()
	game.update_boss_reinforcements(10.0)
	check(game.enemies.is_empty(),"No reinforcements after boss removal")
	print("BOSS REINFORCEMENTS: ",checks," checks; failed=",failed)
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)
