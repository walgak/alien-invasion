extends SceneTree
## Isolated transparent GPU renders prove that health removes armor, reactor
## animation changes pixels, and a paused simulation clock changes nothing.
const Artwork = preload("res://scripts/boss_artwork.gd")
const Boss = preload("res://scripts/boss.gd")
var checks := 0
var failures := 0
var viewport: SubViewport
var directory := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ")+label)
	if not ok: failures += 1

func capture(label: String) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var result := viewport.get_texture().get_image()
	if not directory.is_empty(): result.save_png(directory.path_join(label+".png"))
	return result

func damaged_armor_pixels(intact: Image, damaged: Image) -> int:
	# A 3D breach exposes a recessed rear surface, rather than transparent air.
	var count := 0
	for y in range(intact.get_height()):
		for x in range(intact.get_width()):
			var radius := Vector2(x-150,y-150).length()
			if radius<62 or radius>136: continue
			var original := intact.get_pixel(x,y)
			var current := damaged.get_pixel(x,y)
			if original.a>0.9 and original.get_luminance()-current.get_luminance()>0.035: count+=1
	return count

func core_difference(a: Image, b: Image) -> float:
	var difference := 0.0
	for y in range(120,181):
		for x in range(120,181):
			var left := a.get_pixel(x,y)
			var right := b.get_pixel(x,y)
			difference += absf(left.r-right.r)+absf(left.g-right.g)+absf(left.b-right.b)
	return difference/(61.0*61.0*3.0)

func check_reference(kind: String, rendered: Image) -> void:
	# At a neutral pose the painted silhouette and colors should survive the
	# actual 3D render. This catches the former filled globe and dull coating.
	var reference: Image = Artwork.TEXTURES[kind].get_image()
	if reference.is_compressed(): reference.decompress()
	reference.resize(272,272,Image.INTERPOLATE_LANCZOS)
	var union_count := 0
	var expected_mask := PackedByteArray()
	var actual_mask := PackedByteArray()
	expected_mask.resize(272*272)
	actual_mask.resize(272*272)
	var difference := 0.0
	var reference_light := 0.0
	var rendered_light := 0.0
	var color_pixels := 0
	for y in range(272):
		for x in range(272):
			var expected := reference.get_pixel(x,y)
			var actual := rendered.get_pixel(x+14,y+14)
			# The 3D material clips at 2.5% alpha; the reference's faint glow
			# belongs to its silhouette too. GPU MSAA supplies the final coverage.
			expected_mask[y*272+x] = int(expected.a>0.025)
			actual_mask[y*272+x] = int(actual.a>0.35)
			if expected_mask[y*272+x] or actual_mask[y*272+x]: union_count += 1
			if expected.a>0.95 and actual.a>0.95:
				difference += absf(actual.r-expected.r)+absf(actual.g-expected.g)+absf(actual.b-expected.b)
				reference_light += expected.get_luminance()
				rendered_light += actual.get_luminance()
				color_pixels += 1
	# One pixel of edge coverage differs between the 448px 3D target, its
	# canvas resample and the resized source. Reject any mismatch beyond that
	# antialiasing boundary, including filled arm gaps or a reversed silhouette.
	var misplaced := 0
	for y in range(272):
		for x in range(272):
			if expected_mask[y*272+x] == actual_mask[y*272+x]: continue
			var neighbor := false
			var other := actual_mask if expected_mask[y*272+x] else expected_mask
			for yy in range(maxi(0,y-1),mini(272,y+2)):
				for xx in range(maxi(0,x-1),mini(272,x+2)):
					neighbor = neighbor or bool(other[yy*272+xx])
			if not neighbor: misplaced += 1
	var overlap := 1.0-float(misplaced)/maxi(1,union_count)
	var color_error := difference/maxi(1,color_pixels*3)
	print(kind," reference overlap/color error: ",overlap," / ",color_error)
	check(overlap>0.995,kind+" neutral 3D silhouette matches the reference within one-pixel antialiasing, including open gaps")
	check(color_error<0.10 and rendered_light>reference_light*0.92,kind+" preserves reference colors and bright metal instead of a dark coating")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Boss visual damage checks require a rendering device.")
		quit(1)
		return
	directory = OS.get_environment("ALIEN_CAPTURE_DIR")
	viewport = SubViewport.new()
	viewport.size = Vector2i(300,300)
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for kind in ["black", "white", "asteroid"]:
		var artwork := Artwork.new()
		artwork.kind = kind
		artwork.position = Vector2(150,150)
		viewport.add_child(artwork)
		artwork.refresh(0.0,1.0,false)
		var neutral := await capture(kind+"-reference-neutral")
		check_reference(kind,neutral)
		artwork.refresh(2.0,1.0,false)
		var intact := await capture(kind+"-100-health")
		artwork.refresh(2.0,0.5,false,1.6)
		var half := await capture(kind+"-50-health")
		artwork.refresh(2.0,0.15,false,1.6)
		var critical := await capture(kind+"-15-health")
		var half_count := damaged_armor_pixels(intact,half)
		var critical_count := damaged_armor_pixels(intact,critical)
		print(kind," damaged pixels: ",half_count," / ",critical_count)
		check(half_count>300,kind+" half health visibly exposes dark recessed armor breaches")
		check(critical_count>half_count*1.15,kind+" critical health progressively damages more of the spherical shell")
		artwork.refresh(2.35,0.15,false)
		var flowing := await capture(kind+"-active-core")
		check(core_difference(critical,flowing)>0.004,kind+" reactor visibly animates in 350ms")
		artwork.refresh(2.35,0.15,false)
		var frozen := await capture(kind+"-paused-core")
		check(flowing.get_data()==frozen.get_data(),kind+" pause freezes all core and damage motion")
		artwork.free()
	var remnant := Boss.new()
	remnant.kind = "asteroid"
	remnant.lingering = true
	remnant.phase = "clearing"
	remnant.body_position = Vector2(150,108)
	viewport.add_child(remnant)
	remnant.animation_time = 2.0
	remnant.refresh_artwork()
	var core_a := await capture("forge-surviving-core")
	check(is_instance_valid(remnant.remnant) and not is_instance_valid(remnant.artwork),"detached forge uses one designed reactor instead of an indicator or a whole hull")
	check(remnant.remnant.model.core_only and remnant.remnant.model.albedo == Artwork.TEXTURES.asteroid and remnant.remnant.surface.texture is ViewportTexture,"surviving reactor renders the forge's basalt and metal on its own closed 3D sphere")
	remnant.animation_time = 2.35
	remnant.refresh_artwork()
	var core_b := await capture("forge-surviving-core-active")
	check(core_difference(core_a,core_b)>0.004,"surviving forge core remains animated during clearing")
	check(remnant.remnant.position == remnant.body_position+Vector2(0,42),"surviving core stays on the unchanged tractor origin")
	remnant.free()
	viewport.free()
	print("BOSS VISUAL DAMAGE: %d passed; %d failed" % [checks-failures,failures])
	quit(1 if failures else 0)
