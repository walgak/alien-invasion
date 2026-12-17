extends Node2D

const PULL_SECONDS := 0.7
const WINDUP_SECONDS := 0.22
const RELEASE_FADE_SECONDS := 0.24
const ORE_ATLAS = preload("res://assets/asteroids/ore-atlas.png")
const ORE_SHADER = preload("res://shaders/asteroid_ore.gdshader")
const RockGeometry = preload("res://scripts/rock_geometry.gd")
const ORE_KINDS := ["ice", "ash", "magma", "fractured", "cinder"]
const FRAGMENT_SETTLE := 0.20
var artwork: MeshInstance2D
var ore_material: ShaderMaterial
var atlas_index := 0
var visual_time := 0.0
var ore_profile: Dictionary
var fragment_age := FRAGMENT_SETTLE
var birth_offset := Vector2.ZERO
var birth_angle := 0.0
var birth_scale := 1.0
var visible_outline := PackedVector2Array()
var visible_bound := 0.0

var radius := 24.0
var health := 2
var velocity := Vector2(0, 240)
var previous_position := Vector2.ZERO
var spin := 1.0
var flash := 0.0
var max_health := 2
var fold_origin := Vector2.ZERO
var fold_life := 0.0
var motion_phase := "flight"
var phase_time := 0.0
var pull_start := Vector2.ZERO
var pull_offset := Vector2.ZERO
var aim_offset := Vector2.ZERO
var launch_speed := 260.0
var swing_direction := 1.0
## Fragments inherit this material; empty chooses a seeded ore independently of size.
var visual_kind := ""
var visual_seed := 1
## Set only when the player actually changes this rock's momentum. Ambient and
## boss-thrown asteroids cannot damage their own fleet without that intervention.
var player_deflected := false
## Shared by every descendant of one large rock. It counts living fragments and
## remembers any non-primary damage or escaped piece until the family ends.
var reward_family: Dictionary = {}

## The mesh fixes silhouette, faceting and exposed cuts at creation. Physics
## still owns the collision envelope and the fracture branches.
func _ready() -> void:
	if visual_kind.is_empty():
		visual_kind = ORE_KINDS[posmod(visual_seed, ORE_KINDS.size())]
	atlas_index = {"ice":0, "ash":1, "magma":2, "fractured":3, "cinder":4}.get(visual_kind, 2)
	if visual_kind == "ash" and visual_seed % 2 == 0:
		atlas_index = 5
	max_health = max(health, 1)
	ore_material = ShaderMaterial.new()
	ore_material.shader = ORE_SHADER
	artwork = MeshInstance2D.new()
	artwork.material = ore_material
	ore_material.set_shader_parameter("ore_atlas", ORE_ATLAS)
	ore_material.set_shader_parameter("volatile_ice", is_volatile_ice())
	add_child(artwork)
	install_profile(RockGeometry.outline(radius, visual_seed, is_volatile_ice()))
	update_artwork()

func is_volatile_ice() -> bool:
	return false

func install_profile(profile: Dictionary) -> void:
	ore_profile = profile
	artwork.mesh = RockGeometry.make_mesh(ore_profile)
	var tile := Vector2(atlas_index % 3, floori(float(atlas_index) / 3.0))
	ore_material.set_shader_parameter("ore_tile", tile)
	ore_material.set_shader_parameter("seed", float(posmod(int(profile.seed), 613)) / 17.0)

## The sibling silhouettes tile the parent's actual visible footprint at birth.
## Their surface coordinates remain in the original ore body through both cuts.
func fracture_parts(world_axis: Vector2) -> Array[Dictionary]:
	var axis := world_axis.normalized().rotated(-artwork.global_rotation)
	if axis == Vector2.ZERO: axis = Vector2.RIGHT
	var pieces := RockGeometry.split(ore_profile, axis)
	var parent_center := RockGeometry.centroid(ore_profile.polygon)
	for piece in pieces:
		piece["world_center"] = artwork.to_global(RockGeometry.centroid(piece.polygon) - parent_center)
		piece["world_angle"] = artwork.global_rotation
		piece["scale"] = artwork.global_scale.x
		piece["atlas_index"] = atlas_index
	return pieces

func inherit_fragment(piece: Dictionary) -> void:
	atlas_index = int(piece.atlas_index)
	install_profile(piece)
	birth_offset = to_local(piece.world_center)
	birth_angle = float(piece.world_angle) - global_rotation
	birth_scale = float(piece.scale) / global_scale.x
	fragment_age = 0.0
	update_artwork()

## Material movement follows the same clock as the body, including pause.
func update_artwork() -> void:
	if ore_material == null: return
	var blend := smoothstep(0.0, FRAGMENT_SETTLE, fragment_age)
	artwork.position = birth_offset * (1.0 - blend)
	artwork.rotation = birth_angle * (1.0 - blend)
	# Each cut keeps the parent's material scale for its entire lifetime. Only
	# separation and orientation ease toward the child actor's physical pose.
	artwork.scale = Vector2.ONE * birth_scale
	refresh_visible_hull()
	ore_material.set_shader_parameter("visual_time", visual_time)
	ore_material.set_shader_parameter("tumble", artwork.global_rotation)
	ore_material.set_shader_parameter("hit_flash", clampf(flash * 5.0,0.0,1.0))
	ore_material.set_shader_parameter("damage", 1.0 - clampf(float(health)/float(max_health),0.0,1.0))
	ore_material.set_shader_parameter("fresh_break", 1.0 - smoothstep(0.0, 0.38, fragment_age))
	ore_material.set_shader_parameter("travel_direction", velocity.normalized().rotated(-artwork.global_rotation))
	ore_material.set_shader_parameter("returned", player_deflected)

## Cache the displayed outline in actor-local coordinates whenever its birth
## transform changes. Collision callers never include vapor or light halos.
func refresh_visible_hull() -> void:
	var center := RockGeometry.centroid(ore_profile.polygon)
	visible_outline.clear()
	visible_bound = 0.0
	for point: Vector2 in ore_profile.polygon:
		var visible_point: Vector2 = artwork.transform * (point - center)
		visible_outline.append(visible_point)
		visible_bound = maxf(visible_bound, visible_point.length())

## A cheap conservative broad phase around the actor's position. The nominal
## radius remains its breakup/health class, independent of the inherited cut.
func collision_radius() -> float:
	if visible_outline.is_empty(): return radius
	return visible_bound * maxf(absf(scale.x), absf(scale.y))

## Test an arena-space segment against the displayed polygon expanded by a
## circular margin, for a projectile or the player's swept collision core.
func intersects_sweep(from: Vector2, to: Vector2, margin: float = 0.0) -> bool:
	var nearest := Geometry2D.get_closest_point_to_segment(position, from, to)
	if nearest.distance_squared_to(position) > pow(collision_radius() + margin, 2.0): return false
	if visible_outline.size() < 3: return true
	var inverse := transform.affine_inverse()
	if Geometry2D.is_point_in_polygon(inverse * from, visible_outline) or Geometry2D.is_point_in_polygon(inverse * to, visible_outline):
		return true
	for index in range(visible_outline.size()):
		var a: Vector2 = transform * visible_outline[index]
		var b: Vector2 = transform * visible_outline[(index + 1) % visible_outline.size()]
		var closest := Geometry2D.get_closest_points_between_segments(from, to, a, b)
		if closest[0].distance_squared_to(closest[1]) <= margin * margin + 0.000001: return true
	return false

## Clip a unit-speed arena ray to this convex hull. Returning the actual face
## normal lets laser reflections follow the visible cut instead of a circle.
func ray_contact(origin: Vector2, direction: Vector2, max_distance: float) -> Dictionary:
	if direction.length_squared() < 0.000001 or max_distance <= 0.0: return {}
	direction = direction.normalized()
	var end := origin + direction * max_distance
	var near := Geometry2D.get_closest_point_to_segment(position, origin, end)
	if near.distance_squared_to(position) > pow(collision_radius(), 2.0): return {}
	if visible_outline.size() < 3: return {}
	var enter := 0.0
	var exit := max_distance
	var hit_normal := -direction
	var center: Vector2 = transform * artwork.position
	for index in range(visible_outline.size()):
		var a: Vector2 = transform * visible_outline[index]
		var b: Vector2 = transform * visible_outline[(index + 1) % visible_outline.size()]
		var edge := b - a
		var normal := Vector2(edge.y, -edge.x).normalized()
		if normal.dot((a + b) * 0.5 - center) < 0.0: normal = -normal
		var distance := (origin - a).dot(normal)
		var approach := direction.dot(normal)
		if absf(approach) < 0.000001:
			if distance > 0.0: return {}
			continue
		var crossing := -distance / approach
		if approach < 0.0:
			if crossing > enter:
				enter = crossing
				hit_normal = normal
		else:
			exit = minf(exit, crossing)
		if enter > exit + 0.000001: return {}
	return {"distance":enter, "normal":hit_normal}

## Capture the offscreen starting point and boss anchor, then enter the pull/windup/throw state machine.
func begin_pull(origin: Vector2, target_offset: Vector2) -> void:
	fold_origin = origin
	pull_start = position
	pull_offset = (position - origin).normalized() * (85.0 + radius)
	swing_direction = 1.0 if pull_offset.x < 0.0 else -1.0
	aim_offset = target_offset
	launch_speed = velocity.length()
	velocity = Vector2.ZERO
	motion_phase = "pull"
	phase_time = 0.0
	fold_life = RELEASE_FADE_SECONDS

## Advance this actor by delta seconds and retain its previous position for swept collision checks.
func advance(delta: float, target: Vector2 = Vector2.ZERO) -> void:
	previous_position = position
	var remaining := delta
	if motion_phase == "pull":
		var step := minf(remaining, PULL_SECONDS - phase_time)
		phase_time += step
		remaining -= step
		position = pull_start.lerp(fold_origin + pull_offset, smoothstep(0.0, PULL_SECONDS, phase_time))
		if phase_time >= PULL_SECONDS:
			motion_phase = "windup"
			phase_time = 0.0
	if motion_phase == "windup":
		var step := minf(remaining, WINDUP_SECONDS - phase_time)
		phase_time += step
		remaining -= step
		var swing := swing_direction * smoothstep(0.0, WINDUP_SECONDS, phase_time) * 0.65
		position = fold_origin + pull_offset.rotated(swing)
		if phase_time >= WINDUP_SECONDS:
			motion_phase = "flight"
			velocity = (target + aim_offset - position).normalized() * launch_speed
	if motion_phase == "flight":
		position += velocity * remaining
		fold_life = maxf(0.0, fold_life - remaining)
	rotation += spin * delta
	flash = maxf(0, flash - delta)
	visual_time += delta
	fragment_age = minf(fragment_age + delta, 0.38)
	update_artwork()
