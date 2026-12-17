extends Node2D
## A 2D actor carrying a textured 3D airframe. Only the visual hull grows with
## upgrades; steering, touch acquisition and the collision radius stay constant.
const SPEED := 640.0
const HIT_RADIUS := 15.0
const Artwork = preload("res://scripts/ship_artwork.gd")
const EngineBurn = preload("res://scripts/engine_burn.gd")
const HullDamage = preload("res://scripts/hull_damage.gd")
var model: Node
var damage_visual: Node2D
var hull_health := 3
var damage_clock := 0.0
var target_position := Vector2(270.0, 0.0)
var target_x: float:
	get: return target_position.x
	set(value): target_position.x = value
var invulnerable := 0.0
var animation_time := 0.0
var lean := 0.0
var weapon_level := 0
var engine_burn: Node2D
var hull_surface := Artwork.surface_for(0)
## Near misses animate only the submitted artwork, never this actor's transform.
## The core, target, weapon emitters and invulnerability remain authoritative.
const DODGE_COOLDOWN := 0.28
const SWIPE_MEMORY := 0.24
var dodge_clock := 0.0
var dodge_age := 0.0
var dodge_duration := 0.0
var dodge_cooldown := 0.0
var dodge_strength := 0.0
var dodge_turns := 0
var dodge_direction := 1.0
var dodge_roll := 0.0
var dodge_bank := 0.0
var dodge_projection := 1.0
var dodge_shade := 1.0
var dodge_transform := Transform2D.IDENTITY
var swipe_samples: Array[Dictionary] = []
var swipe_stamp_usec := 0

## Engine children sit beneath the hull, beginning at its actual blue nozzles.
func _ready() -> void:
	model = preload("res://scripts/ship_model.gd").new()
	add_child(model)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	engine_burn = EngineBurn.new()
	add_child(engine_burn)
	engine_burn.configure(Artwork.nozzles(weapon_level), Color("258dff"), 5.6)
	damage_visual = HullDamage.new()
	add_child(damage_visual)
	damage_visual.configure(Artwork.size_for(weapon_level), false)
	set_hull_health(hull_health)

## Root game owns the three lives. Repairs restore plating and stop smoke;
## visual damage never changes control speed, hit radius or emitter positions.
func set_hull_health(lives: int) -> void:
	hull_health = clampi(lives,0,3)
	update_damage_visual(0.0)

func update_damage_visual(delta: float) -> void:
	advance_dodge(delta)
	damage_clock += delta
	var stage := clampi(3-hull_health,0,2)
	hull_surface.set_shader_parameter("hull_damage",float(stage))
	hull_surface.set_shader_parameter("damage_time",damage_clock)
	if is_instance_valid(damage_visual):
		damage_visual.configure(Artwork.size_for(weapon_level),false)
		damage_visual.advance(delta,stage)
	apply_dodge_attachments()
	queue_redraw()

## Only the controlling pointer records motion. Time can be supplied by tests;
## native pointer samples use their real interval, independent of render FPS.
func begin_swipe() -> void:
	swipe_samples.clear()
	swipe_stamp_usec = Time.get_ticks_usec()

func record_swipe(displacement: Vector2, elapsed: float = -1.0) -> void:
	var now := Time.get_ticks_usec()
	if elapsed < 0.0:
		elapsed = float(now-swipe_stamp_usec)/1000000.0 if swipe_stamp_usec > 0 else 1.0/60.0
	swipe_stamp_usec = now
	if displacement.length_squared() < 0.01 or elapsed <= 0.0:
		return
	# Steering distance defines intent: tiny fast finger jitter does
	# not produce a multiple roll, nor does a long but slow drag.
	swipe_samples.append({"at": dodge_clock, "distance": displacement.length(), "signed": displacement.x, "duration": maxf(elapsed,0.0001)})
	while swipe_samples.size() > 96:
		swipe_samples.pop_front()

func swipe_intensity() -> float:
	var distance := 0.0
	var duration := 0.0
	for sample in swipe_samples:
		if dodge_clock-float(sample.at) <= SWIPE_MEMORY:
			distance += float(sample.distance)
			duration += float(sample.duration)
	if duration <= 0.0:
		return 0.0
	var speed_factor := clampf((distance/duration-180.0)/1620.0,0.0,1.0)
	var travel_factor := clampf(distance/145.0,0.0,1.0)
	return speed_factor*travel_factor

## Call only after authoritative collision handling. The path is independent
## swept segment pairs, like Projectile.motion_segments; no gaps are bridged.
## An asteroid expands both the core exclusion and the artwork envelope.
func consider_near_miss(source: Node2D, path_pairs: Array, threat_radius: float = 0.0, core_contact_radius: float = HIT_RADIUS) -> bool:
	if not is_instance_valid(source) or source.has_meta("ship_visual_dodge") or path_pairs.size() < 2:
		return false
	var closest := Vector2.INF
	var nearest := INF
	var touches_hull := false
	var dimensions := Artwork.size_for(weapon_level)*Vector2(0.44,0.46)
	var arena_scale := maxf(scale.x,0.001)
	var hull_axes := dimensions+Vector2.ONE*(threat_radius/arena_scale)
	for index in range(0,path_pairs.size()-1,2):
		var start: Vector2 = path_pairs[index]-position
		var finish: Vector2 = path_pairs[index+1]-position
		var point := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,start,finish)
		# Keep the existing collision boundary exact. Presentation never converts
		# a core strike into a dodge, including a fast sweep across the viewport.
		if point.length() <= core_contact_radius+threat_radius:
			return false
		var local_start := start.rotated(-rotation)/arena_scale
		var local_finish := finish.rotated(-rotation)/arena_scale
		var hull_point := Geometry2D.get_closest_point_to_segment(Vector2.ZERO,local_start/hull_axes,local_finish/hull_axes)
		if hull_point.length_squared() <= 1.0:
			touches_hull = true
			if point.length_squared() < nearest:
				nearest = point.length_squared()
				closest = point
	if not touches_hull:
		return false
	# A threat can request one maneuver, including when the cooldown refuses it.
	# Long-lived grazing rocks cannot continuously restart the animation.
	source.set_meta("ship_visual_dodge",true)
	if dodge_duration > 0.0 or dodge_cooldown > 0.0 or not visible:
		return false
	dodge_strength = swipe_intensity()
	dodge_turns = 2 if dodge_strength >= 0.74 else (1 if dodge_strength >= 0.34 else 0)
	dodge_duration = 0.48 if dodge_turns == 0 else (0.8 if dodge_turns == 1 else 1.12)
	dodge_direction = -signf(closest.x)
	if is_zero_approx(dodge_direction): dodge_direction = 1.0
	dodge_age = 0.0
	return true

## Analytic pose sampled by elapsed gameplay time: identical at 30/60/120 FPS.
## A projected longitudinal roll shows wings turning edge-on and returning;
## the center does not translate, even during the fastest two-roll maneuver.
func advance_dodge(delta: float) -> void:
	dodge_clock += delta
	while not swipe_samples.is_empty() and dodge_clock-float(swipe_samples[0].at) > SWIPE_MEMORY:
		swipe_samples.pop_front()
	dodge_cooldown = maxf(0.0,dodge_cooldown-delta)
	if dodge_duration <= 0.0:
		return
	dodge_age += delta
	if dodge_age >= dodge_duration-0.000001:
		dodge_duration = 0.0
		dodge_cooldown = DODGE_COOLDOWN
		dodge_roll = 0.0
		dodge_bank = 0.0
		dodge_projection = 1.0
		dodge_shade = 1.0
		dodge_transform = Transform2D.IDENTITY
		apply_dodge_attachments()
		queue_redraw()
		return
	var t := clampf(dodge_age/dodge_duration,0.0,1.0)
	var envelope := pow(sin(PI*t),2.0)
	var eased := t*t*(3.0-2.0*t)
	dodge_roll = dodge_direction*TAU*float(dodge_turns)*eased
	dodge_bank = dodge_direction*(0.13+dodge_strength*0.25)*envelope
	# Keep a small finite edge to prevent singular transform/texture artifacts.
	var projection := cos(dodge_roll)
	dodge_projection = signf(projection)*maxf(0.12,absf(projection)) if dodge_turns > 0 else 1.0-envelope*0.12
	dodge_shade = 1.0-(1.0-cos(dodge_roll))*0.16
	dodge_transform = Transform2D(dodge_bank,Vector2(dodge_projection,1.0),0.0,Vector2.ZERO)
	apply_dodge_attachments()
	queue_redraw()

## Project nozzle locations with the hull, while each flame stays a proper
## non-scaled surface for black-hole absorption and curved exhaust clipping.
func apply_dodge_attachments(render_ahead: float = 0.0) -> void:
	var bank := dodge_bank
	if is_instance_valid(model):
		var roll := lean*0.12
		if dodge_duration>0.0:
			var t := clampf((dodge_age+render_ahead)/dodge_duration,0.0,1.0)
			var envelope := pow(sin(PI*t),2.0)
			roll = dodge_direction*TAU*float(dodge_turns)*t*t*(3.0-2.0*t) if dodge_turns>0 else sin(t*PI)*dodge_direction*0.35
			bank = dodge_direction*(0.13+dodge_strength*0.25)*envelope
		model.pose(weapon_level,roll,bank,animation_time,clampi(3-hull_health,0,2),invulnerable>0.0)
		# The home preview is lit like a display airframe; flight uses the same
		# restrained key as the rest of the fleet. Exposure eases with launch size.
		model.finish.set_shader_parameter("display_exposure",lerpf(1.0,1.30,clampf((scale.x-1.0)/0.65,0.0,1.0)))
	if is_instance_valid(engine_burn):
		var nozzles: PackedVector2Array = Artwork.nozzles(weapon_level)
		for i in range(nozzles.size()):
			nozzles[i] = model.project_anchor(Artwork.nozzles(0)[i],-1.0) if is_instance_valid(model) else nozzles[i]
		engine_burn.rotation = 0.0
		engine_burn.set_nozzles(nozzles,5.6*Artwork.WIDTHS[clampi(weapon_level,0,4)]*maxf(0.45,absf(dodge_projection)))
	if is_instance_valid(damage_visual):
		var offset := Artwork.size_for(weapon_level)*Vector2(-0.19,0.04)
		damage_visual.transform = Transform2D(bank,model.project_anchor(offset/ (Artwork.size_for(weapon_level)/88.0),3.0)) if is_instance_valid(model) else dodge_transform*Transform2D(0.0,offset)

## Return an arena-space origin even while leaning or resisting gravity.
func muzzle_position(level: int, lane: int = 0, special: bool = false) -> Vector2:
	return to_global(Artwork.muzzle_local(level, lane, special))

## Bound the target before moving so diagonal inputs share the same speed cap.
func move_flight(delta: float, direction: Vector2, bounds: Rect2) -> void:
	target_position = (target_position + direction.limit_length() * SPEED * delta).clamp(bounds.position, bounds.end)
	advance_flight(delta, target_position, SPEED)

func advance_flight(delta: float, destination: Vector2, speed: float) -> void:
	var old_x := position.x
	position = position.move_toward(destination, speed * delta)
	lean = lerpf(lean, (position.x - old_x) / maxf(delta, 0.001) / SPEED, 1.0 - exp(-12.0 * delta))
	invulnerable = maxf(0.0, invulnerable - delta)
	animate(delta)

## Keep the original horizontal-only entry point for direct callers.
func move_ship(delta: float, direction: float, width: float) -> void:
	move_flight(delta, Vector2(direction, 0.0), Rect2(35.0, position.y, width - 70.0, 0.0))

## Redrawing applies upgrades without creating new textures or engine nodes.
func animate(delta: float) -> void:
	animation_time += delta
	queue_redraw()

## Recovery after a boss uses movement elsewhere; this reset is for a new run.
func reset_ship(at: Vector2) -> void:
	if is_instance_valid(model): model.frozen = false
	dodge_clock = 0.0
	dodge_age = 0.0
	dodge_duration = 0.0
	dodge_cooldown = 0.0
	dodge_strength = 0.0
	dodge_turns = 0
	dodge_roll = 0.0
	dodge_bank = 0.0
	dodge_projection = 1.0
	dodge_shade = 1.0
	dodge_transform = Transform2D.IDENTITY
	swipe_samples.clear()
	swipe_stamp_usec = 0
	position = at
	target_position = at
	invulnerable = 0.0
	rotation = 0.0
	lean = 0.0
	weapon_level = 0
	hull_health = 3
	damage_clock = 0.0
	set_hull_health(3)
	if is_instance_valid(damage_visual):
		damage_visual.clear()
	scale = Vector2.ONE
	visible = true
	if is_instance_valid(engine_burn):
		engine_burn.reset_load()
	queue_redraw()

func _draw() -> void:
	Artwork.update_surface(hull_surface, weapon_level, animation_time, invulnerable > 0.0)
	if is_instance_valid(model):
		draw_texture_rect(model.texture(),Rect2(-Vector2.ONE*model.FRAME*0.5,Vector2.ONE*model.FRAME),false)

## Swept full-hull contact is specific to event horizons. Ordinary strikes still
## use HIT_RADIUS; the visual dodge cannot enlarge that gameplay hitbox.
func touches_horizon(at: Vector2, radius: float, previous: Vector2) -> bool:
	var outline := PackedVector2Array()
	for point in model.hull_outline:
		outline.append((model.project_anchor(point)*scale).rotated(rotation))
	if outline.size()<3: return false
	for origin in [previous,position]:
		var local: Vector2 = at-origin
		if Geometry2D.is_point_in_polygon(local,outline): return true
		for i in range(outline.size()-1):
			if Geometry2D.get_closest_point_to_segment(local,outline[i],outline[i+1]).distance_to(local)<=radius: return true
	for point in outline:
		if Geometry2D.get_closest_point_to_segment(at,previous+point,position+point).distance_to(at)<=radius: return true
	return false
