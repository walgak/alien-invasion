extends SceneTree
## Render every sample, not merely animation uniforms: moving armor must remain
## visible and advance at both normal and high display cadence, including the
## former painted-frame boundaries. Optional captures form a 60 Hz review clip.
const Collapse = preload("res://scripts/boss_collapse.gd")
const Artwork = preload("res://scripts/boss_artwork.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func frame_at(surface: MeshInstance2D, time: float) -> Image:
	surface.material.set_shader_parameter("effect_time", time)
	surface.material.set_shader_parameter("opacity", smoothstep(0.0,0.15,time) * (1.0-smoothstep(1.05,1.45,time)))
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func run() -> void:
	root.size = Vector2i(620,620)
	RenderingServer.set_default_clear_color(Color("03050c"))
	var directory := OS.get_environment("ALIEN_CAPTURE_DIR")
	var surface := MeshInstance2D.new()
	surface.mesh = Collapse.fracture_mesh()
	surface.position = Vector2(310,310)
	root.add_child(surface)
	check(surface.mesh.get_surface_count() == 1 and surface.mesh.surface_get_array_len(0) < 2300,"all shards, energy and sparks share one bounded mesh")
	for kind in ["black","white","asteroid"]:
		var artwork := Artwork.new()
		artwork.kind = kind
		artwork.position = Vector2(-1000,-1000)
		root.add_child(artwork)
		artwork.refresh(2.5,0.3,false,1.6)
		for frame in range(2):
			await process_frame
			await RenderingServer.frame_post_draw
		artwork.model.freeze()
		surface.texture = artwork.model.texture()
		surface.material = Collapse.make_finish(kind,surface.texture,artwork.model.FRAME)
		check(surface.material.get_shader_parameter("reference_texture") == Collapse.SHEETS[kind],kind + " uses its original authored plasma/fire accents alongside actual armor")
		check(surface.material.get_shader_parameter("reference_frames").size() == 8 and surface.material.get_shader_parameter("reference_pivots").size() == 8,kind + " anchors all eight unevenly packed reference stages at the reactor")
		var distinct := true
		var lit := true
		for anchor in [0.16,0.30,0.45,0.60,0.65,0.85,1.10,1.25]:
			var previous := await frame_at(surface,anchor)
			var steady := await frame_at(surface,anchor)
			check(previous.get_data() == steady.get_data(), kind + " freezes exact rendered pixels at %.2fs" % anchor)
			for hz in [60.0,120.0]:
				var next := await frame_at(surface,anchor + 1.0/hz)
				distinct = distinct and previous.get_data() != next.get_data()
			# Use a sparse sample to prove the fragment branch actually draws.
			var peak := 0.0
			for y in range(0,620,5):
				for x in range(0,620,5):
					peak = maxf(peak, previous.get_pixel(x,y).get_luminance())
			lit = lit and peak > 0.018
		check(distinct,kind + " rendered pixels advance for each 60/120 Hz sample without pose holds")
		check(lit,kind + " remains visibly rendered through its moving fade")
		if not directory.is_empty():
			DirAccess.make_dir_recursive_absolute(directory.path_join(kind))
			for i in range(88):
				var shot := await frame_at(surface,float(i)/60.0)
				shot.save_png(directory.path_join(kind).path_join("%03d.png" % i))
		# Release this surface's viewport references before deleting its owner;
		# otherwise the next process frame can sample a just-freed GPU target.
		surface.texture = null
		surface.material = null
		artwork.free()
	surface.free()
	print("DESTRUCTION MOTION: %d passed; %d failed" % [checks-failures,failures])
	quit(1 if failures else 0)
