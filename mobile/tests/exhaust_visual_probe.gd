extends SceneTree
const Burn = preload("res://scripts/engine_burn.gd")
var burn: Node2D
var folder := ""
var failures := 0
var checks := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error(label)
func brightness(color: Color) -> float:
	return maxf(color.r,maxf(color.g,color.b))
func capture(label: String) -> Image:
	for i in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join(label + ".png"))
	return image
func run() -> void:
	folder = OS.get_environment("ALIEN_CAPTURE_DIR")
	if folder.is_empty():
		quit(1)
		return
	root.size = Vector2i(540,960)
	RenderingServer.set_default_clear_color(Color.BLACK)
	burn = Burn.new()
	root.add_child(burn)
	burn.position = Vector2(230,300)
	burn.configure(PackedVector2Array([Vector2(-12,0),Vector2(12,0)]),Color("258dff"),5.6)
	burn.load_amount = 1.0
	burn.load_target = 1.0
	burn.gravity_tail_strength = 0.9
	burn.has_gravity_center = true
	for fixture in [Vector3(0,92,31),Vector3(85,145,42),Vector3(-110,80,42),Vector3(15,0,31)]:
		burn.gravity_center = Vector2(fixture.x,fixture.y)
		burn.black_horizons = PackedVector3Array([fixture])
		burn.update_layout()
		for jet in burn.jets:
			jet.material.set_shader_parameter("engine_load",1.0)
			jet.material.set_shader_parameter("visual_time",1.5)
			jet.material.set_shader_parameter("gravity_tail_strength",0.9)
		var image: Image = await capture("exhaust-%d-%d" % [int(fixture.x),int(fixture.y)])
		# No opaque horizon overlay is present: the shader must stop itself.
		var axis := Vector2(fixture.x,fixture.y).normalized()
		var far_brightness := 0.0
		for y in range(960):
			for x in range(540):
				var point := Vector2(x,y)-burn.position
				if point.dot(axis) > Vector2(fixture.x,fixture.y).length()+fixture.z+2.0:
					var color := image.get_pixel(x,y)
					far_brightness = maxf(far_brightness,maxf(color.r,maxf(color.g,color.b)))
		print("EXHAUST VISUAL: ",fixture," far-side brightness=",far_brightness," captured=",burn.jet_paths[0].absorbed,"/",burn.jet_paths[1].absorbed)
		check(far_brightness <= 0.01, "captured streams have no far-side light at %s" % fixture)
		if fixture.y > 0.0:
			var mouth_brightness := 0.0
			for y in range(3,20):
				for x in range(-20,21):
					mouth_brightness = maxf(mouth_brightness,brightness(image.get_pixel(230+x,300+y)))
			check(mouth_brightness > 0.5, "the captured stream stays luminous at its engine mouth at %s" % fixture)
	burn.free()
	# The centerline misses by one pixel, but the wider flame crosses the core.
	# Without its shadow mask the blocked region was still 0.929 brightness.
	burn = Burn.new()
	root.add_child(burn)
	burn.position = Vector2(230,300)
	burn.configure(PackedVector2Array([Vector2.ZERO]),Color("258dff"),5.6)
	burn.load_amount = 1.0
	burn.load_target = 1.0
	for side in [-1.0,1.0]:
		var center := Vector2(32.0*side,95.0)
		burn.black_horizons = PackedVector3Array([Vector3(center.x,center.y,31.0)])
		burn.update_layout()
		burn.jets[0].material.set_shader_parameter("engine_load",1.0)
		burn.jets[0].material.set_shader_parameter("visual_time",1.5)
		var image: Image = await capture("exhaust-glancing-%d" % int(side))
		var blocked_brightness := 0.0
		var blocked_samples := 0
		for y in range(100,221):
			for x in range(-19,20):
				var point := Vector2(x+0.5,y+0.5)
				var closest := Geometry2D.get_closest_point_to_segment(center,Vector2.ZERO,point)
				# Sample past the disk, with a margin clear of the rasterized edge.
				if point.distance_to(center) > 33.0 and closest.distance_to(center) < 30.0:
					blocked_samples += 1
					blocked_brightness = maxf(blocked_brightness,brightness(image.get_pixel(230+x,300+y)))
		var mouth_brightness := 0.0
		for y in range(5,22):
			for x in range(-3,4):
				mouth_brightness = maxf(mouth_brightness,brightness(image.get_pixel(230+x,300+y)))
		print("EXHAUST GLANCING: side=",side," blocked samples=",blocked_samples," brightness=",blocked_brightness," mouth brightness=",mouth_brightness)
		check(not burn.jet_paths[0].absorbed and blocked_samples > 100, "the glancing fixture exercises plasma beyond a missed centerline on side %d" % int(side))
		check(blocked_brightness <= 0.01, "the grazing outer flame never reappears behind the hole on side %d" % int(side))
		check(mouth_brightness > 0.5, "shadow clipping preserves the bright engine mouth on side %d" % int(side))
	burn.free()
	await process_frame
	print("EXHAUST VISUAL: %d passed; %d failed" % [checks-failures,failures])
	quit(1 if failures else 0)
