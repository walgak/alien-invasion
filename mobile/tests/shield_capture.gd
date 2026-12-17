extends SceneTree
## Actual renderer proof: one shield, centered and glancing approaches.
## Set ALIEN_CAPTURE_FRAMES=1 to save every 60 Hz frame for a video.
const STEP := 1.0/60.0
var game: Node2D
var folder := ""
var trails: Node2D
var paths: Array[PackedVector2Array] = []
var actors: Array[Node2D] = []
var samples: Array[Dictionary] = []
var label: Label

func _initialize() -> void: run.call_deferred()

func draw_trails() -> void:
	for index in range(paths.size()):
		if paths[index].size()>1:
			trails.draw_polyline(paths[index],Color(0.32,0.75,1.0,0.36) if index==0 else Color(0.85,0.75,1.0,0.32),1.3,true)

func stage(kind: String) -> void:
	game.start_run()
	game.wave_timer = 999.0
	game.asteroid_timer = 999.0
	game.boss_timer = 999.0
	game.comet_timer = 999.0
	game.combat.shield_time = 30.0
	game.ship.position = Vector2(270,700)
	game.ship.target_x = 270.0
	game.visual_time = 42.0
	actors.clear()
	paths.clear()
	for index in range(3):
		var offset := Vector2(0,-270) if index==0 else Vector2(-112 if index==1 else 112,-260)
		var at: Vector2 = game.ship.position+offset
		var velocity := Vector2(0,200)
		if kind=="bullets":
			game.spawn_hostile_shot(at,velocity*1.2)
			actors.append(game.projectiles.back())
		else:
			var actor: Node2D = game.spawn_comet(at,velocity,20) if kind=="comets" else game.spawn_asteroid(at,velocity,20)
			actors.append(actor)
		paths.append(PackedVector2Array([at]))
	label.text = ("BULLETS" if kind=="bullets" else ("STONE" if kind=="stone" else "COMETS"))+" · CENTER AND GLANCING APPROACHES"

func rendered_frame() -> void:
	game.interface.refresh()
	game.refresh_space()
	game.queue_redraw()
	trails.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw

func run() -> void:
	folder = OS.get_environment("ALIEN_CAPTURE_DIR")
	if folder.is_empty() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/shield-capture-record.cfg")
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(540,960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	trails = Node2D.new()
	trails.z_index = 18
	trails.draw.connect(draw_trails)
	root.add_child(trails)
	label = Label.new()
	label.position = Vector2(20,138)
	label.add_theme_font_size_override("font_size",17)
	root.add_child(label)
	var full_frames := OS.get_environment("ALIEN_CAPTURE_FRAMES")=="1"
	for kind in ["bullets","stone","comets"]:
		stage(kind)
		await rendered_frame()
		root.get_texture().get_image().save_png(folder.path_join(kind+"-000.png"))
		for frame in range(1,241):
			game._physics_process(STEP)
			game._process(STEP)
			var state := {"case":kind,"time":frame*STEP,"actors":[]}
			for index in range(actors.size()):
				var actor := actors[index]
				if not is_instance_valid(actor) or actor.is_queued_for_deletion(): continue
				paths[index].append(actor.position)
				state.actors.append({"index":index,"position":[actor.position.x,actor.position.y],"velocity":[actor.velocity.x,actor.velocity.y]})
			samples.append(state)
			await rendered_frame()
			if full_frames or frame%30==0:
				root.get_texture().get_image().save_png(folder.path_join("%s-%03d.png"%[kind,frame]))
	var file := FileAccess.open(folder.path_join("trajectory-samples.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(samples,"  "))
	game.free()
	await process_frame
	print("SHIELD CAPTURE: completed")
	quit()
