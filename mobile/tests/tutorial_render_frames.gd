extends SceneTree
## Render every death frame on the real GPU; logic-only fast-forward misses
## GLES driver errors in the swallowed 3D hull and instruction handoff.
var game: Node2D
var frames := 0
func _initialize() -> void: run.call_deferred()
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/tutorial-render-test.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	game.start_run()
	game.tutorial.begin()
	game.tutorial.retire_practice()
	game.tutorial.stage=1
	game.tutorial.prepare()
	game.tutorial.start_practice()
	var death_seen := false
	var flame_after_hull := false
	while frames<900:
		if game.state==game.State.PAUSED: game.resume_run()
		game._physics_process(1.0/60.0)
		game._process(1.0/60.0)
		death_seen = death_seen or game.death_time>0.0
		if game.death_time>0.0 and game.death_visual.animation_age()>1.5:
			flame_after_hull = flame_after_hull or game.death_visual.fire.visible
		await process_frame
		await RenderingServer.frame_post_draw
		frames+=1
		if frames in [150,210,260,310,450]:
			root.get_texture().get_image().save_png("/Users/deborah/Documents/Alien Invasion/build/oct09-combat/tutorial-%d.png"%frames)
		if game.tutorial.stage==2 and not game.tutorial.transitioning: break
	var ok: bool=death_seen and flame_after_hull and game.tutorial.stage==2 and game.tutorial.waiting
	print("TUTORIAL GPU: ",frames," frames, death=",death_seen," flames last=",flame_after_hull," next lesson=",game.tutorial.stage," PASS=",ok)
	game.queue_free()
	await process_frame
	quit(0 if ok else 1)
