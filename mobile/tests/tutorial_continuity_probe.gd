extends SceneTree
var game: Node2D
const FOLDER := "/Users/deborah/Documents/Alien Invasion/build/oct06-polish/tutorial-captures"
func _initialize() -> void: run.call_deferred()
func tick(seconds: float) -> void:
	for i in range(ceili(seconds*60.0)):
		game._physics_process(1.0/60.0)
		game._process(1.0/60.0)
func capture(label: String) -> void:
	for i in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(FOLDER.path_join(label+".png"))
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/tutorial-continuity-visual.cfg")
	DirAccess.make_dir_recursive_absolute(FOLDER)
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
	await capture("01-instruction")
	var input := InputEventScreenTouch.new()
	input.index=0
	input.position=game.enemies[0].position
	input.pressed=true
	game.tutorial.accept_input(input)
	game.combat.press(0,input.position)
	game.combat.release(0,input.position)
	for i in range(180):
		tick(1.0/60.0)
		if game.tutorial.transitioning: break
	tick(0.3)
	await capture("02-confirmation")
	tick(0.55)
	await capture("03-outgoing")
	tick(0.55)
	await capture("04-incoming")
	tick(0.5)
	await capture("05-next-instruction")
	game.tutorial.finish(true)
	tick(2.0)
	game.interface.frontend._process(1.0)
	await capture("06-completion-choices")
	game.queue_free()
	await process_frame
	quit()
