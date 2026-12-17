extends Node2D
## Reusable plasma surfaces. Curved exhaust terminates at the first black-hole
## horizon it reaches; no particles or per-frame drawing nodes are allocated.
const Flame = preload("res://shaders/engine_burn.gdshader")
const PATH_SEGMENTS := 12
const MAX_SHADOW_HORIZONS := 8
var jets: Array[ColorRect] = []
var nozzle_positions := PackedVector2Array()
var nozzle_width := 5.6
var tint := Color("258dff")
var load_target := 0.0
var load_amount := 0.0
var clock := 0.0
var gravity_tail_direction := Vector2.DOWN
var gravity_tail_strength := 0.0
var gravity_tail_target := 0.0
var gravity_tail_aim := Vector2.DOWN
var gravity_center := Vector2.ZERO
var has_gravity_center := false
# Local engine coordinates, including the actor's rotation and scale.
var black_horizons := PackedVector3Array()
var jet_paths: Array[Dictionary] = []

func _init() -> void:
	z_index = -1

## Called once per actor; tier changes later only reposition the rectangles.
func configure(nozzles: PackedVector2Array, color: Color, width: float) -> void:
	tint = color
	for i in range(nozzles.size()):
		var jet := ColorRect.new()
		jet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		jet.material = ShaderMaterial.new()
		jet.material.shader = Flame
		jet.material.set_shader_parameter("engine_color", tint)
		jet.material.set_shader_parameter("phase", float(i)*2.71)
		add_child(jet)
		jets.append(jet)
		jet_paths.append({})
	set_nozzles(nozzles, width)
	advance(0.0)

func set_nozzles(nozzles: PackedVector2Array, width: float) -> void:
	if nozzle_positions == nozzles and is_equal_approx(nozzle_width, width):
		return
	nozzle_positions = nozzles
	nozzle_width = width
	update_layout()

## Earliest segment entry, including a nozzle already inside the horizon.
## Clipping here prevents the path from ever emerging on the opposite side.
static func horizon_entry(start: Vector2, finish: Vector2, center: Vector2, radius: float) -> float:
	var relative := start - center
	if relative.length_squared() <= radius * radius:
		return 0.0
	var step := finish - start
	var a := step.length_squared()
	if a < 0.000001:
		return INF
	var b := relative.dot(step)
	var discriminant := b*b - a * (relative.length_squared() - radius*radius)
	if discriminant < 0.0:
		return INF
	var entry := (-b - sqrt(discriminant)) / a
	return entry if entry >= 0.0 and entry <= 1.0 else INF

## Integrate a short, smooth stream starting along the physical engine axis.
## All horizons intercept it, even if another hole supplies its attraction.
func trace_plume(nozzle: Vector2, length: float) -> Dictionary:
	var points := PackedVector4Array([Vector4.ZERO])
	var at := nozzle
	var direction := Vector2.DOWN
	var travelled := 0.0
	var absorbed := false
	var sink := Vector3.ZERO
	var stride := length / float(PATH_SEGMENTS)
	for segment in range(PATH_SEGMENTS):
		if gravity_tail_strength > 0.001:
			var target := gravity_center if has_gravity_center else nozzle + gravity_tail_direction * 350.0
			var offset := target - at
			if offset.length_squared() > 0.0001:
				var turn := clampf(stride * gravity_tail_strength * 4.5 / maxf(offset.length(), 24.0), 0.0, 0.78)
				direction = direction.slerp(offset.normalized(), turn).normalized()
		var next := at + direction * stride
		var first_entry := INF
		for horizon in black_horizons:
			var entry := horizon_entry(at, next, Vector2(horizon.x, horizon.y), horizon.z)
			if entry < first_entry:
				first_entry = entry
				sink = horizon
		if first_entry < INF:
			next = at.lerp(next, first_entry)
			absorbed = true
		travelled += at.distance_to(next)
		var relative := next - nozzle
		points.append(Vector4(relative.x, relative.y, travelled, 0.0))
		at = next
		if absorbed:
			break
	return {"points": points, "length": travelled, "absorbed": absorbed, "sink": sink}

## Bounds follow the curved plume instead of reserving a large square. The
## unaffected engines use the original small, cheap straight-plume shader path.
func update_layout() -> void:
	var effort := pow(clampf(load_amount, 0.0, 1.0), 0.58)
	var length := lerpf(19.2, 221.0, effort) + 58.0 * gravity_tail_strength
	var bent := gravity_tail_strength > 0.001 or not black_horizons.is_empty()
	for i in range(mini(jets.size(), nozzle_positions.size())):
		var jet := jets[i]
		var half_width := nozzle_width * 3.4
		var bounds := Rect2(Vector2(-half_width, -2.0), Vector2(half_width * 2.0, 228.0))
		jet.material.set_shader_parameter("curved_plume", bent)
		jet.material.set_shader_parameter("plume_length", length)
		if bent:
			# Shadow the plume's finite width too: a grazing outer wisp must not
			# reappear behind a core which its centerline narrowly missed.
			var horizon_uniforms := PackedVector4Array()
			for horizon in black_horizons:
				if horizon_uniforms.size() == MAX_SHADOW_HORIZONS:
					break
				horizon_uniforms.append(Vector4(horizon.x-nozzle_positions[i].x, horizon.y-nozzle_positions[i].y, horizon.z, 0.0))
			jet.material.set_shader_parameter("horizon_count", horizon_uniforms.size())
			horizon_uniforms.resize(MAX_SHADOW_HORIZONS)
			jet.material.set_shader_parameter("horizons", horizon_uniforms)
			var trace := trace_plume(nozzle_positions[i], length)
			jet_paths[i] = trace
			var points: PackedVector4Array = trace.points.duplicate()
			bounds = Rect2(Vector2.ZERO, Vector2.ZERO)
			for point in points:
				bounds = bounds.expand(Vector2(point.x, point.y))
			bounds = bounds.grow(maxf(half_width, 32.0))
			var count := points.size()
			points.resize(PATH_SEGMENTS + 1)
			jet.material.set_shader_parameter("path_points", points)
			jet.material.set_shader_parameter("path_count", count)
			jet.material.set_shader_parameter("captured", trace.absorbed)
			jet.material.set_shader_parameter("path_length", trace.length)
		else:
			jet_paths[i] = {}
		jet.size = bounds.size
		jet.position = nozzle_positions[i] + bounds.position
		jet.material.set_shader_parameter("surface_size", bounds.size)
		jet.material.set_shader_parameter("nozzle_pixel", -bounds.position)
		jet.material.set_shader_parameter("nozzle_width", nozzle_width)

## Public local-space override for previews. Gameplay samples real horizons.
func set_gravity_tail(local_direction: Vector2, strength: float) -> void:
	gravity_tail_aim = local_direction.normalized() if local_direction.length_squared() > 0.0001 else Vector2.DOWN
	gravity_tail_target = clampf(strength, 0.0, 1.0)

func sample_gravity_tail() -> void:
	black_horizons.clear()
	has_gravity_center = false
	var actor := get_parent() as Node2D
	if not is_instance_valid(actor):
		return
	var game := actor.get_parent() as Node2D
	if not is_instance_valid(game) or not game.has_method("gravity_is_active") or not is_instance_valid(game.gravity_fields) or not game.gravity_fields.is_inside_tree():
		return
	var distance := INF
	var local_scale := maxf(global_transform.x.length(), 0.001)
	var arena_scale := game.global_transform.x.length()
	for well in game.gravity_fields.active_wells():
		if well.kind != "black":
			continue
		var center := to_local(game.to_global(well.well_position))
		var radius: float = game.gravity_fields.core_radius(well) * arena_scale / local_scale
		# Distant circles cannot touch the bounded plume or its soft edges.
		if center.length() - radius < 400.0:
			black_horizons.append(Vector3(center.x, center.y, radius))
		if not game.combat.engine_well_affects(actor,well):
			continue
		var rim: float = actor.position.distance_to(well.well_position) - game.gravity_fields.core_radius(well)
		if rim < distance:
			distance = rim
			gravity_center = center
			has_gravity_center = true
	if has_gravity_center:
		set_gravity_tail(gravity_center, (1.0 - clampf(distance / 600.0, 0.0, 1.0)) * load_target)
	else:
		set_gravity_tail(gravity_tail_direction, 0.0)
	if black_horizons.size() > MAX_SHADOW_HORIZONS:
		var ordered: Array[Vector3] = []
		ordered.assign(black_horizons)
		ordered.sort_custom(func(a: Vector3, b: Vector3) -> bool: return Vector2(a.x,a.y).length()-a.z < Vector2(b.x,b.y).length()-b.z)
		black_horizons = PackedVector3Array(ordered)

func set_load(amount: float) -> void:
	load_target = clampf(amount, 0.0, 1.0)

func reset_load() -> void:
	load_target = 0.0
	load_amount = 0.0
	gravity_tail_strength = 0.0
	gravity_tail_target = 0.0
	advance(0.0)

## Supplied gameplay time makes pausing freeze the plume too.
func advance(delta: float) -> void:
	clock += delta
	load_amount = lerpf(load_amount, load_target, 1.0-exp(-delta*8.0))
	sample_gravity_tail()
	gravity_tail_direction = gravity_tail_direction.slerp(gravity_tail_aim, 1.0 - exp(-delta * 9.0)).normalized()
	gravity_tail_strength = lerpf(gravity_tail_strength, gravity_tail_target, 1.0 - exp(-delta * 7.0))
	update_layout()
	for jet in jets:
		jet.material.set_shader_parameter("engine_load", load_amount)
		jet.material.set_shader_parameter("visual_time", clock)
		jet.material.set_shader_parameter("gravity_tail_strength", gravity_tail_strength)
