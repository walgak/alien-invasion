extends SceneTree
## Validate authored metadata headlessly or render every world with
## ALIEN_CAPTURE_DIR set. The gallery contains actual Godot sky frames.
const Catalog = preload("res://scripts/planet_catalog.gd")
const VIEW := Vector2(540,960)
const MIDPOINT := 480.0
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition: failures += 1
	print(("PASS: " if condition else "FAIL: ")+label)

func frame_time(index: int) -> float:
	return (float(index)*(VIEW.y+Catalog.OFFSCREEN_SPACE)+MIDPOINT-VIEW.y*0.40)/Catalog.TRAVEL_SPEED

func render_frame() -> Image:
	for frame in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func run() -> void:
	var worlds := Catalog.worlds()
	check(worlds.size()==30 and worlds.size()==Catalog.COUNT,"thirty worlds are authored")
	var names := {}
	var fingerprints := {}
	var modes := {}
	var moon_counts := {}
	var ring_patterns := {}
	var dense_ring := false
	var translucent_ring := false
	var airless := false
	for index in range(worlds.size()):
		var world: Dictionary = worlds[index]
		names[world.title] = true
		modes[world.mode] = true
		moon_counts[world.moons.size()] = true
		airless = airless or world.atmosphere.a==0.0
		var fingerprint := hash([world.mode,world.palette,world.shape,world.feature,world.atmosphere,world.rings,world.moons])
		fingerprints[fingerprint] = true
		if not world.rings.is_empty():
			ring_patterns[world.rings.pattern] = true
			dense_ring = dense_ring or world.rings.tint.a>0.9
			translucent_ring = translucent_ring or world.rings.tint.a<0.6
		check(Catalog.pass_index(VIEW.y,frame_time(index))==index and world.moons.size()<=3
			and world.radius>0 and world.center>0 and world.center<1,"%02d %s has a valid travel slot and layout" % [index+1,world.title])
	check(names.size()==30 and fingerprints.size()==30,"unique names and material/layout signatures")
	check(modes.size()==15,"fifteen distinct material algorithms")
	check(moon_counts.size()==4 and airless,"worlds include airless systems and zero to three companions")
	check(ring_patterns.size()==5 and dense_ring and translucent_ring,"five annulus profiles cover satin, dense and translucent belts")
	check(posmod(Catalog.pass_index(VIEW.y,frame_time(30)),worlds.size())==0,"catalog repeats only after the complete thirty-world tour")

	var destination := OS.get_environment("ALIEN_CAPTURE_DIR")
	if not destination.is_empty() and DisplayServer.get_name()!="headless":
		await render_worlds(worlds,destination)
	print("PLANET CATALOG: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)

func render_worlds(worlds: Array[Dictionary], destination: String) -> void:
	root.size = Vector2i(VIEW)
	DirAccess.make_dir_recursive_absolute(destination)
	var background: Node2D = load("res://scripts/space_background.gd").new()
	root.add_child(background)
	var view := TextureRect.new()
	view.texture = background.celestial_texture()
	view.size = VIEW
	root.add_child(view)
	background.cosmic_scenery.hide()
	var images: Array[Image] = []
	var signatures := {}
	for index in range(worlds.size()):
		background.update_background(VIEW,frame_time(index))
		var shot := await render_frame()
		var center := Vector2i(roundi(VIEW.x*worlds[index].center),int(MIDPOINT))
		var body := shot.get_region(Rect2i(center-Vector2i(48,48),Vector2i(96,96)))
		signatures[hash(body.get_data())] = true
		check(background.planet_index==index and body.get_pixel(48,48).get_luminance()>0.025,
			"%02d %s visible in the live shader" % [index+1,worlds[index].title])
		shot.save_png(destination.path_join("%02d-%s.png" % [index+1,worlds[index].title.to_snake_case()]))
		images.append(shot.get_region(Rect2i(0,220,540,520)))
	check(signatures.size()==30,"all thirty rendered sphere samples differ")
	await verify_ring(background,worlds[1],1,destination)
	await verify_ring(background,worlds[5],5,destination)
	await save_gallery(worlds,images,destination)
	background.free()
	view.free()

func verify_ring(background: Node2D, world: Dictionary, index: int, destination: String) -> void:
	background.update_background(VIEW,frame_time(index))
	var complete := await render_frame()
	var rings: Dictionary = world.rings
	var tint: Color = rings.tint
	background.sky_material.set_shader_parameter("ring_tint",Vector4.ZERO)
	var bare := await render_frame()
	background.sky_material.set_shader_parameter("ring_tint",Vector4(tint.r,tint.g,tint.b,tint.a))
	var changes := 0
	for y in range(220,740,2):
		for x in range(0,540,2):
			var delta := complete.get_pixel(x,y)-bare.get_pixel(x,y)
			if Vector3(delta.r,delta.g,delta.b).length()>0.025: changes += 1
	check(changes>900,"%s annulus is visible across a substantial area" % world.title)
	# Measure coverage before compositing onto stars/gas. A faint dusty belt has
	# fewer luminance steps than an opaque belt, even with the same smooth edge.
	# Its major-axis tip can also be hidden by a moon (Nacre does exactly this).
	var transparent: bool = background.celestial_viewport.transparent_bg
	var stars_visible: bool = background.star_surface.visible
	var clouds_visible: bool = background.cloud_surface.visible
	background.celestial_viewport.transparent_bg = true
	background.star_surface.hide()
	background.cloud_surface.hide()
	await render_frame()
	var coverage: Image = background.celestial_viewport.get_texture().get_image()
	var center := Vector2(VIEW.x*world.center,MIDPOINT)
	var extent: Vector4 = rings.extent
	# An oblique, unobscured arc; march along the ellipse's screen-space normal,
	# rather than along its compressed radius, so offsets are actual pixels.
	var direction := Vector2(-cos(PI/4.0),-sin(PI/4.0)*extent.w).rotated(-extent.z)
	var normal := Vector2(-cos(PI/4.0),-sin(PI/4.0)/extent.w).rotated(-extent.z).normalized()
	if (center+direction*(extent.y*world.radius)+normal*6.0).x<0.0:
		direction = -direction
		normal = -normal
	var profile: Array[int] = []
	for offset in range(-4,7):
		var point := Vector2i((center+direction*(extent.y*world.radius)+normal*float(offset)).round())
		profile.append(roundi(coverage.get_pixelv(point).a*255.0))
	var partial_levels := {}
	var outward_fade := true
	for i in range(1,profile.size()):
		if profile[i]>0 and profile[i]<profile[0]: partial_levels[profile[i]] = true
		outward_fade = outward_fade and profile[i]<=profile[i-1]+1
	print("%s outer-edge alpha profile: %s" % [world.title,profile])
	check(profile[0]>2 and profile[-1]==0 and partial_levels.size()>=2 and outward_fade,
		"%s outer edge has graded coverage at pixel scale" % world.title)
	background.celestial_viewport.transparent_bg = transparent
	background.star_surface.visible = stars_visible
	background.cloud_surface.visible = clouds_visible
	complete.save_png(destination.path_join("ring-%s.png" % world.title.to_snake_case()))

func save_gallery(worlds: Array[Dictionary], images: Array[Image], destination: String) -> void:
	const CELL := Vector2i(240,254)
	var sheet := SubViewport.new()
	sheet.size = Vector2i(CELL.x*5,CELL.y*6)
	sheet.disable_3d = true
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sheet)
	var back := ColorRect.new()
	back.color = Color("03090e")
	back.size = Vector2(sheet.size)
	sheet.add_child(back)
	for i in range(images.size()):
		var origin := Vector2((i%5)*CELL.x,(i/5)*CELL.y)
		var tile := TextureRect.new()
		tile.texture = ImageTexture.create_from_image(images[i])
		tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tile.position = origin+Vector2(4,4)
		tile.size = Vector2(CELL.x-8,CELL.y-31)
		sheet.add_child(tile)
		var label := Label.new()
		label.text = "%02d  %s" % [i+1,worlds[i].title]
		label.position = origin+Vector2(10,CELL.y-27)
		label.add_theme_font_size_override("font_size",15)
		label.add_theme_color_override("font_color",Color("b3d3df"))
		sheet.add_child(label)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	sheet.get_texture().get_image().save_png(destination.path_join("planet-catalog.png"))
	sheet.free()
