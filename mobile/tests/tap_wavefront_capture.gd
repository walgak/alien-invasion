extends SceneTree
## Isolate the actual GPU shader to verify one moving annulus, including overlaps.
const FoldShader = preload("res://shaders/space_folds.gdshader")
const ORIGIN := Vector2(270,480)
var surface: ColorRect
var directory := ""
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print(("PASS: " if ok else "FAIL: ")+label)
	if not ok: failures += 1

func capture(label: String, radii: Array[float]) -> Image:
	var fronts := PackedVector4Array()
	for radius in radii: fronts.append(Vector4(ORIGIN.x,ORIGIN.y,radius,1.0))
	fronts.resize(16)
	surface.material.set_shader_parameter("tap_ripples",fronts)
	surface.material.set_shader_parameter("tap_ripple_count",radii.size())
	for i in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.save_png(directory.path_join(label+".png"))
	return frame

func changed_pixels(before: Image, after: Image, inner: float, outer: float) -> int:
	var changed := 0
	for y in range(170,790):
		for x in range(540):
			var radius := Vector2(x+0.5,y+0.5).distance_to(ORIGIN)
			if radius<inner or radius>outer: continue
			var a := before.get_pixel(x,y)
			var b := after.get_pixel(x,y)
			if maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))>0.02:
				changed += 1
	return changed

func run() -> void:
	directory = OS.get_environment("ALIEN_CAPTURE_DIR")
	if directory.is_empty():
		quit(1)
		return
	root.size = Vector2i(540,960)
	surface = ColorRect.new()
	surface.size = Vector2(540,960)
	surface.material = ShaderMaterial.new()
	surface.material.shader = FoldShader
	# A high-contrast regular field exposes real displacement; no star motion,
	# UI, fog, or timed material can produce unrelated pixel differences.
	var texture := Image.create(540,960,false,Image.FORMAT_RGB8)
	texture.fill(Color(0.035,0.065,0.10))
	for y in range(960):
		for x in range(540):
			if x%18<2 or y%18<2: texture.set_pixel(x,y,Color(0.25,0.48,0.72))
	surface.material.set_shader_parameter("celestial_texture",ImageTexture.create_from_image(texture))
	surface.material.set_shader_parameter("solar_activity",0.0)
	root.add_child(surface)
	var flat := await capture("tap-grid-flat",[])
	var first := await capture("tap-grid-first",[80.0])
	check(changed_pixels(flat,first,50,110)>700, "single tap visibly refracts its narrow radial front")
	check(changed_pixels(flat,first,0,35)==0 and changed_pixels(flat,first,125,290)==0, "single tap leaves both center and outer field unchanged")
	var outward := await capture("tap-grid-outward",[170.0])
	check(changed_pixels(flat,outward,140,200)>1500 and changed_pixels(flat,outward,0,125)==0, "advancing the same wave moves the distortion outward without trailing oscillations")
	var paired := await capture("tap-grid-paired",[80.0,170.0])
	check(changed_pixels(flat,paired,50,110)>700 and changed_pixels(flat,paired,140,200)>1500, "two taps render two independent fronts in the same sky pass")
	var frozen := await capture("tap-grid-frozen",[80.0,170.0])
	check(frozen.get_data()==paired.get_data(), "unchanged wave clocks render identically across GPU frames")
	surface.free()
	print("TAP WAVEFRONT GPU: %d failures" % failures)
	quit(0 if failures==0 else 1)
