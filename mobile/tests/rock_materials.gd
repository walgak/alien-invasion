extends SceneTree
## Checks paired outlines and their material ancestry, with optional GPU frames.
const Geometry = preload("res://scripts/rock_geometry.gd")
const Asteroid = preload("res://scripts/asteroid.gd")
const Comet = preload("res://scripts/comet.gd")
const Projectile = preload("res://scripts/projectile.gd")
var stage: Node2D
var destination := ""
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + note)
	if not ok: failures += 1

func area(polygon: PackedVector2Array) -> float:
	var total := 0.0
	for index in range(polygon.size()):
		total += polygon[index].cross(polygon[(index + 1) % polygon.size()])
	return absf(total) * 0.5

func birth_alignment(parent: Node2D, child: Node2D) -> bool:
	var source_center: Vector2 = Geometry.centroid(child.ore_profile.polygon)
	var parent_center: Vector2 = Geometry.centroid(parent.ore_profile.polygon)
	for point: Vector2 in child.ore_profile.polygon:
		var visible_point: Vector2 = child.artwork.to_global(point - source_center)
		var old_point: Vector2 = parent.artwork.to_global(point - parent_center)
		if not visible_point.is_equal_approx(old_point): return false
	return true

func keeps_material_scale(actors: Array[Node2D], scale: float) -> bool:
	for actor in actors:
		if not is_equal_approx(actor.artwork.global_scale.x, scale): return false
	return true

func fit_original(piece: Node2D, parent: Node2D) -> void:
	var center: Vector2 = Geometry.centroid(piece.ore_profile.polygon)
	var parent_center: Vector2 = Geometry.centroid(parent.ore_profile.polygon)
	piece.global_position = parent.artwork.to_global(center - parent_center)
	piece.global_rotation = parent.artwork.global_rotation
	piece.birth_offset = Vector2.ZERO
	piece.birth_angle = 0.0
	piece.fragment_age = piece.FRAGMENT_SETTLE
	piece.update_artwork()

func rock(at: Vector2, radius: float, seed: int, kind: String, ice: bool = false) -> Node2D:
	var actor: Node2D = Comet.new() if ice else Asteroid.new()
	actor.radius = radius
	actor.visual_kind = kind
	actor.visual_seed = seed
	actor.position = at
	actor.velocity = Vector2(22, 140)
	stage.add_child(actor)
	return actor

func break_open(parent: Node2D, radius: float) -> Array[Node2D]:
	var result: Array[Node2D] = []
	var side: Vector2 = parent.velocity.normalized().orthogonal()
	var parts: Array[Dictionary] = parent.fracture_parts(side)
	for index in range(parts.size()):
		var direction := -1.0 if index == 0 else 1.0
		var child := rock(parent.position + side * 8.0 * direction, radius, 900 + index, parent.visual_kind, parent is Comet)
		child.velocity = parent.velocity + side * 62.0 * direction
		child.rotation = parent.rotation + direction * 0.3
		child.inherit_fragment(parts[index])
		result.append(child)
	return result

func capture(name: String) -> void:
	if destination.is_empty() or DisplayServer.get_name() == "headless": return
	for frame in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(destination.path_join(name + ".png"))

## Exercise the actual game dispatch as well as the actor's geometry helpers.
## The test owns a disposable save and never advances the encounter director.
func integration_checks() -> void:
	OS.set_environment("ALIEN_SAVE_PATH", "/tmp/space-warp-rock-materials-record.cfg")
	var game: Node2D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.start_run()
	var target: Node2D = game.spawn_asteroid(Vector2(270,420), Vector2.ZERO, 43.0)
	var corner := Vector2.INF
	for angle in range(64):
		var point: Vector2 = target.position + Vector2.from_angle(float(angle)*TAU/64.0)*target.radius*0.95
		if not target.intersects_sweep(point,point,0.5):
			corner = point
			break
	var miss := Projectile.new()
	miss.position = corner
	miss.velocity = Vector2.UP
	game.add_child(miss)
	game.projectiles.append(miss)
	var old_health: int = target.health
	game.update_projectiles(0.001)
	check(corner != Vector2.INF and target.health == old_health and game.projectiles.has(miss), "game bullets pass through empty nominal-circle corners")
	game.remove_projectile(miss)
	var bullet := Projectile.new()
	bullet.position = target.position + Vector2(0,80)
	bullet.velocity = Vector2.UP*850.0
	game.add_child(bullet)
	game.projectiles.append(bullet)
	game.update_projectiles(0.2)
	check(target.health == old_health-1 and not game.projectiles.has(bullet), "game bullets damage a crossed visible face and are consumed once")
	var origin: Vector2 = target.position + Vector2(10,150)
	var contact: Dictionary = target.ray_contact(origin,Vector2.UP,300.0)
	var segments: Array[Vector2] = game.reflected_laser(origin)
	var matches_face := false
	if not contact.is_empty():
		var expected_point: Vector2 = origin + Vector2.UP*float(contact.distance)
		var normal: Vector2 = contact.normal
		var expected_direction := Vector2.UP - 2.0*Vector2.UP.dot(normal)*normal
		if expected_direction.y > 0.0:
			expected_direction = Vector2(normal.y,-normal.x)
			if expected_direction.y > 0.0: expected_direction = -expected_direction
		for index in range(segments.size()/2):
			if game.laser_segment_reflections[index]:
				matches_face = segments[index*2].distance_to(expected_point) < 0.001 and (segments[index*2+1]-segments[index*2]).normalized().is_equal_approx(expected_direction.normalized())
				break
	check(matches_face, "game line laser reflects at the visible face using its true normal")
	game.free()

func run() -> void:
	root.size = Vector2i(540, 960)
	destination = OS.get_environment("ALIEN_CAPTURE_DIR")
	if not destination.is_empty(): DirAccess.make_dir_recursive_absolute(destination)
	stage = Node2D.new()
	root.add_child(stage)
	var backdrop := ColorRect.new()
	backdrop.color = Color("09121e")
	backdrop.size = Vector2(540, 960)
	stage.add_child(backdrop)
	var outlines := {}
	var conserves_area := true
	for seed in range(96):
		var whole := Geometry.outline(43.0, seed, seed % 2 == 0)
		outlines[str(whole.polygon)] = true
		var children := Geometry.split(whole, Vector2.from_angle(float(seed) * 0.93))
		var reconstructed := 0.0
		for child in children:
			var second := Geometry.split(child, Vector2.from_angle(float(seed) * 1.37))
			for small in second:
				conserves_area = conserves_area and small.polygon.size() >= 3 and small.seed == seed and small.cuts.size() == 2
				reconstructed += area(small.polygon)
		conserves_area = conserves_area and absf(reconstructed - area(whole.polygon)) < 0.01
	check(outlines.size() == 96, "seeded rock silhouettes differ across all sample bodies")
	check(conserves_area, "four descendants reconstruct the original footprint and keep its material seed")
	var shrinking := rock(Vector2(-200,400),43.0,189,"magma")
	shrinking.scale = Vector2.ONE*0.63
	shrinking.rotation = -0.91
	var shrunken_children := break_open(shrinking,31.0)
	var scaled_birth := true
	for child in shrunken_children:
		scaled_birth = scaled_birth and birth_alignment(shrinking,child)
		child.advance(0.23)
	check(scaled_birth and keeps_material_scale(shrunken_children,0.63), "gravity-scaled parents retain their world scale and exact cut placement through settling")
	for child in shrunken_children: child.free()
	shrinking.free()

	var kinds := ["ash", "magma", "fractured", "cinder", "ice", "ash"]
	for index in range(kinds.size()):
		rock(Vector2(98 + (index % 3) * 170, 120 + int(index / 3.0) * 120), 43.0, 46 + index * 31, kinds[index])
	for index in range(3):
		var comet := rock(Vector2(98 + index * 170, 446), 31.0 + index * 6.0, 127 + index * 17, "ice", true)
		comet.velocity = Vector2(30 - index * 30, 180)
		comet.advance(0.17 + float(index) * 0.20)
		check(comet.ore_material.get_shader_parameter("volatile_ice"), "comet %d uses frost and translucent ice material" % index)
	var intact_ore := rock(Vector2(138, 640), 43.0, 159, "fractured")
	var intact_ice := rock(Vector2(398, 640), 43.0, 126, "ice", true)
	intact_ore.rotation = 0.52
	intact_ice.rotation = -0.37
	var empty_corner := Vector2.INF
	for angle in range(32):
		var candidate: Vector2 = Vector2.from_angle(float(angle) * TAU / 32.0) * intact_ore.collision_radius() * 0.94
		if not Geometry2D.is_point_in_polygon(candidate.rotated(-intact_ore.rotation), intact_ore.visible_outline):
			empty_corner = intact_ore.position + candidate
			break
	check(empty_corner != Vector2.INF and not intact_ore.intersects_sweep(empty_corner, empty_corner), "empty circular corners do not collide with the irregular visible hull")
	check(intact_ore.intersects_sweep(intact_ore.position + Vector2(-80,0), intact_ore.position + Vector2(80,0)), "a swept projectile crossing the actual body registers contact")
	var ray_start: Vector2 = intact_ore.position + Vector2(0,-150)
	var hit: Dictionary = intact_ore.ray_contact(ray_start, Vector2.DOWN, 300)
	var reflected := false
	if not hit.is_empty():
		var point: Vector2 = ray_start + Vector2.DOWN * hit.distance
		reflected = hit.normal.dot(Vector2.DOWN) < 0.0 and not intact_ore.intersects_sweep(point + hit.normal * 0.1, point + hit.normal * 0.1) and intact_ore.intersects_sweep(point - hit.normal * 0.1, point - hit.normal * 0.1)
	check(reflected, "laser entry and outward normal match a visible polygon face")
	await capture("01-intact-variety")
	var ore_children := break_open(intact_ore, 31.0)
	var ice_children := break_open(intact_ice, 31.0)
	for child in ore_children:
		check(birth_alignment(intact_ore, child) and child.atlas_index == intact_ore.atlas_index, "ore fragment starts at its exact original coordinates and inherits ore")
	for child in ice_children:
		check(birth_alignment(intact_ice, child) and child is Comet and child.ore_profile.cuts.size() == 1, "ice fragment starts at its original coordinates and keeps its vapor")
	intact_ore.hide()
	intact_ice.hide()
	await capture("02-exact-breakup")
	for child in ore_children + ice_children: child.advance(0.23)
	check(keeps_material_scale(ore_children, 1.0) and keeps_material_scale(ice_children, 1.0), "settled siblings keep the original scale rather than resizing independently")
	var grandparent: Node2D = ore_children[1]
	var small_ore := break_open(grandparent, 20.0)
	for child in small_ore:
		check(birth_alignment(grandparent, child), "second cut partitions the transformed medium piece")
	grandparent.hide()
	var small_ice := break_open(ice_children[1], 20.0)
	ice_children[1].hide()
	for child in small_ore + small_ice: child.advance(0.23)
	check(keeps_material_scale(small_ore, 1.0) and keeps_material_scale(small_ice, 1.0), "settled second-generation fragments retain the original material scale")
	await capture("03-separated-fragments")
	var other_ore := break_open(ore_children[0], 20.0)
	var other_ice := break_open(ice_children[0], 20.0)
	ore_children[0].hide()
	ice_children[0].hide()
	for piece in other_ore + other_ice:
		piece.advance(0.23)
	var ore_whole: Array[Node2D] = small_ore + other_ore
	var ice_whole: Array[Node2D] = small_ice + other_ice
	for piece in ore_whole: fit_original(piece, intact_ore)
	for piece in ice_whole: fit_original(piece, intact_ice)
	var reassembled := true
	for piece in ore_whole:
		reassembled = reassembled and birth_alignment(intact_ore, piece)
	for piece in ice_whole:
		reassembled = reassembled and birth_alignment(intact_ice, piece)
	check(reassembled, "four settled stone and ice descendants can be reassembled using only rigid placement")
	await capture("04-reassembled-four")
	# Repeated redraws must not advance either the nucleus or its vapor clock.
	if not destination.is_empty() and DisplayServer.get_name() != "headless":
		var paused := root.get_texture().get_image().get_data()
		await capture("05-paused-repeat")
		check(paused == root.get_texture().get_image().get_data(), "paused piece and water-vapor pixels stay exactly fixed")
	stage.free()
	integration_checks()
	await process_frame
	print("ROCK MATERIALS: %d failures" % failures)
	quit(0 if failures == 0 else 1)
