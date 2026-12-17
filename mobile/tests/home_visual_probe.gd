extends Node
var game: Node2D
var folder := "/Users/deborah/Documents/Alien Invasion/build/home-overhaul/captures"
func _ready() -> void: run.call_deferred()
func capture(label: String) -> void:
	for i in range(15):
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(label+".png"))
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","user://home-visual-record.cfg")
	if OS.has_feature("ios"): folder="user://home_visual"
	if not OS.get_environment("ALIEN_CAPTURE_DIR").is_empty(): folder=OS.get_environment("ALIEN_CAPTURE_DIR")
	DirAccess.make_dir_recursive_absolute(folder)
	game=load("res://main.tscn").instantiate()
	add_child(game)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	await capture("00-studio")
	await get_tree().create_timer(3.6).timeout
	await capture("01-home")
	for page in ["settings","help"]:
		game.interface.frontend.open_page(page)
		await capture("02-"+page)
	game.begin_launch()
	await get_tree().create_timer(0.4).timeout
	await capture("03-transition")
	await get_tree().create_timer(0.6).timeout
	await capture("04-flight")
	game.pause_run()
	await capture("05-pause")
	game.interface.frontend.show_reward("laser")
	await capture("06-resupply")
	game.tutorial.begin()
	await capture("07-tutorial")
	game.tutorial.finish(false)
	var report=FileAccess.open(folder.path_join("complete.txt"),FileAccess.WRITE)
	report.store_string("Completed all home screen captures")
	if not OS.has_feature("ios"): get_tree().quit()
