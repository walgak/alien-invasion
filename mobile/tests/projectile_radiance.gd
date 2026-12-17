extends SceneTree
## Render the emission outside each bullet body and verify that beam batching
## preserves reflection corners, disconnected paths, and every curved sample.
const Projectile = preload("res://scripts/projectile.gd")
var checks := 0
var failures := 0
var viewport: SubViewport

func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+label)

func image() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func run() -> void:
	var beam := Projectile.new()
	beam.setup_laser(Vector2(100,900),Vector2(100,20))
	for y in range(900,20,-8):
		beam.beam_segments.append_array([Vector2(100,y),Vector2(100,y-8)])
	var lines := beam.laser_lines()
	check(lines.size()==1 and lines[0].size()==2,"A full-height straight laser renders as one two-point strip")
	check(lines[0][0]+beam.position==Vector2(100,900) and lines[0][-1]+beam.position==Vector2(100,20),"Batched laser retains exact muzzle and final endpoint")
	beam.beam_segments=[Vector2(100,900),Vector2(100,400),Vector2(100,400),Vector2(300,200)]
	lines=beam.laser_lines()
	check(lines.size()==1 and lines[0].size()==3 and lines[0][1]+beam.position==Vector2(100,400),"Asteroid reflection keeps its exact sharp corner")
	beam.beam_segments=[Vector2(100,900),Vector2(100,400),Vector2(100,300),Vector2(100,100)]
	lines=beam.laser_lines()
	check(lines.size()==2,"A disconnected optical path never draws a false bridge")
	beam.beam_segments.clear()
	for i in range(64):
		beam.beam_segments.append_array([Vector2(200,200)+Vector2.from_angle(i*0.02)*100,Vector2(200,200)+Vector2.from_angle((i+1)*0.02)*100])
	lines=beam.laser_lines()
	check(lines.size()==1 and lines[0].size()==65,"Gravity curvature keeps every optical sample")
	beam.free()
	if DisplayServer.get_name()=="headless":
		print("PROJECTILE RADIANCE: ",checks," checks, ",failures," failures (geometry only)")
		quit(1 if failures else 0)
		return
	viewport=SubViewport.new()
	viewport.size=Vector2i(300,240)
	viewport.disable_3d=true
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var shots: Array[Node2D]=[]
	for i in range(3):
		var shot:=Projectile.new()
		shot.position=Vector2(60+i*90,70)
		shot.hostile=i==2
		viewport.add_child(shot)
		if i==1: shot.kind="plasma" # Upgrades are assigned after spawn in gameplay.
		shots.append(shot)
	check(shots[0].glow.texture==shots[1].glow.texture and shots[1].glow.texture==shots[2].glow.texture,"All bullet colors share one small cached glow texture")
	var render:=await image()
	var blue:=render.get_pixel(72,70)
	var plasma:=render.get_pixel(165,70)
	var red:=render.get_pixel(252,70)
	# Additive light changes RGB without writing alpha outside the bullet.
	check(blue.b>0.025 and blue.b>blue.r*2.0,"Normal bullets radiate blue outside their solid body")
	check(plasma.b>0.025 and plasma.b>plasma.r*2.0,"Plasma bullets have a wider royal-blue radiance after upgrade")
	check(red.r>0.025 and red.r>red.b*1.5,"Hostile bullets radiate their own warm color")
	var steady:=await image()
	check(render.get_data()==steady.get_data(),"Paused bullet radiance does not animate on wall-clock time")
	var directory:=OS.get_environment("ALIEN_CAPTURE_DIR")
	if not directory.is_empty(): render.save_png(directory.path_join("bullet-radiance.png"))
	for shot in shots: shot.free()
	beam=Projectile.new()
	viewport.add_child(beam)
	beam.setup_laser(Vector2(150,230),Vector2(150,10))
	for y in range(230,10,-2):
		beam.beam_segments.append_array([Vector2(150,y),Vector2(150,y-2)])
	beam.queue_redraw()
	render=await image()
	check(not beam.glow.visible,"Laser uses only its line glow, with no orphan bullet halo")
	var calls:=viewport.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("Full-height laser draw calls: ",calls)
	# Compatibility draws each antialiased strip's center and two fringes.
	check(calls<=12,"Full-height laser stays within twelve GPU draws for four antialiased strips")
	beam.beam_segments=[Vector2(150,230),Vector2(150,10)]
	beam.queue_redraw()
	await image()
	check(viewport.get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)==calls,"Hundreds of optical samples cost the same GPU draws as one segment")
	check(render.get_pixel(150,100).b>0.5 and render.get_pixel(175,100).a==0.0,"Line laser is bright, straight, and tightly bounded")
	if not directory.is_empty(): render.save_png(directory.path_join("line-laser.png"))
	viewport.free()
	print("PROJECTILE RADIANCE: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
