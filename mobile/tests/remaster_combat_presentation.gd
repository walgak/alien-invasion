extends SceneTree
## Render the actual bounded rupture effects, including a paused frame and the
## final smoke tail that gates mission/tutorial handoffs.
const Presentation = preload("res://scripts/combat_presentation.gd")
var checks := 0
var failures := 0
var effects: Node2D
var surface: SubViewport
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS: " if ok else "FAIL: ",label)
func capture(label: String) -> Image:
	for i in range(2):
		await process_frame
		await RenderingServer.frame_post_draw
	var frame := surface.get_texture().get_image()
	var directory := OS.get_environment("ALIEN_CAPTURE_DIR")
	if not directory.is_empty(): frame.save_png(directory.path_join(label+".png"))
	return frame
func rendered_light(frame: Image) -> float:
	var luminance := 0.0
	for y in range(frame.get_height()):
		for x in range(frame.get_width()):
			var pixel := frame.get_pixel(x,y)
			luminance += pixel.get_luminance()*pixel.a
	return luminance
func run() -> void:
	surface = SubViewport.new()
	surface.size = Vector2i(340,260)
	surface.disable_3d = true
	surface.transparent_bg = true
	surface.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(surface)
	effects = Presentation.new()
	surface.add_child(effects)
	effects.burst(Vector2(90,110),Color("ffb16b"),18)
	effects.burst(Vector2(250,110),Color("7b9fff"),18)
	check(effects.busy(),"live ruptures hold presentation completion open")
	if DisplayServer.get_name() != "headless":
		effects.step(0.06)
		var flash := await capture("remaster-rupture")
		effects.step(0.0)
		var paused := await capture("remaster-paused")
		check(flash.get_data()==paused.get_data(),"paused explosions retain the exact GPU frame")
		effects.reduced_effects = true
		var softened := await capture("remaster-reduced-effects")
		var brightness_ratio := rendered_light(softened) / maxf(rendered_light(flash), 0.001)
		check(brightness_ratio > 0.15 and brightness_ratio < 0.8,
			"the reduced preset preserves the rupture at %.0f%% of its full brightness" % (brightness_ratio * 100.0))
		effects.reduced_effects = false
		effects.step(0.21)
		var debris := await capture("remaster-debris")
		check(flash.get_data()!=debris.get_data(),"flash develops into separate smoke and flying armor")
		effects.step(0.35)
		var tail := await capture("remaster-smoke-tail")
		check(tail.get_data()!=debris.get_data() and effects.busy(),"late smoke remains visible before completion")
	effects.step(1.0)
	check(not effects.busy(),"all rupture effects finish without a permanent transition blocker")
	for index in range(80):
		effects.burst(Vector2(170,130),Color("54b8ff"),18)
		effects.impact(Vector2(170,130),Color("54b8ff"))
	check(effects.bursts.size()<=Presentation.MAX_BURSTS and effects.impacts.size()<=Presentation.MAX_IMPACTS,"screen-clearing weapons cannot grow transient rendering pools without limit")
	effects.step(0.2)
	check(effects.impacts.is_empty() and not effects.bursts.is_empty(),"hit sparks expire before the smoke from a destroyed hull")
	effects.clear()
	check(not effects.busy(),"new flight clears every transient visual")
	surface.free()
	await process_frame
	print("REMASTER COMBAT PRESENTATION: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
