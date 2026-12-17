extends Node2D

var velocity := Vector2(0, -850)
var hostile := false:
	set(value):
		hostile = value
		# Incoming fire must stay visible when it crosses the foreground fog.
		z_index = 4 if hostile else 0
		refresh_radiance()
var previous_position := Vector2.ZERO
var kind := "bullet":
	set(value):
		kind = value
		refresh_radiance()
var continuous := false
var damage := 1
var piercing := false
var hit_ids: Dictionary = {}
var blast_radius := 0.0
var expired := false
var age := 0.0
var lifetime := 8.0
var beam_start := Vector2.ZERO
var homing_target: Node2D
var beam_segments: Array[Vector2] = []
var absorbed := false
var contact_point := Vector2.ZERO
var visual_brightness := 1.0
## Curved travel is retained for collision, so the visible path and hits agree.
var motion_segments: Array[Vector2] = []
var planned_velocity := Vector2.ZERO
var gravity_wells: Array = []
const EnergyOptics = preload("res://scripts/energy_optics.gd")
const Radiance = preload("res://scripts/radiance.gd")
var glow: Sprite2D

func _ready() -> void:
	glow = Radiance.sprite()
	add_child(glow)
	refresh_radiance()

func glow_color() -> Color:
	if hostile: return Color("ff8e58")
	return Color("1461ff") if kind == "plasma" else Color("42bfff")

func refresh_radiance() -> void:
	if not is_instance_valid(glow): return
	glow.visible = kind != "laser"
	glow.modulate = glow_color()
	var pulse := 0.94+0.06*sin(age*20.0)
	var size := Vector2(56,96) if kind == "plasma" else Vector2(38,84)
	if kind == "rocket": size = Vector2(48,64)
	glow.scale = size/64.0*pulse
	glow.rotation = velocity.angle()+PI*0.5
	glow.position = -velocity.normalized()*7.0

## Set the beam endpoints for rendering and segment collision; game.gd owns continuous exposure timing.
func setup_laser(from: Vector2, to: Vector2) -> void:
	kind = "laser"
	piercing = true
	damage = 2
	lifetime = 0.13
	beam_start = from
	previous_position = from
	position = to
	velocity = Vector2.ZERO

## Advance this actor by delta seconds and retain its previous position for swept collision checks.
func advance(delta: float) -> void:
	age += delta
	expired = age >= lifetime
	if kind == "laser":
		# Keep the entire beam available to swept collision for its short pulse.
		previous_position = beam_start
	else:
		previous_position = position
		# A shield can redirect a hostile shot after its path was prepared.
		# Rebuild from that direction instead of using a now-stale trajectory.
		if not motion_segments.is_empty() and not velocity.is_equal_approx(planned_velocity):
			var motion := EnergyOptics.projectile_motion(position,velocity,delta,gravity_wells)
			motion_segments=motion.path
			velocity=motion.velocity
		if motion_segments.is_empty():
			position += velocity * delta
		else:
			position=motion_segments.back()
	# Ordinary plasma also breathes and must point along a gravity-bent velocity.
	refresh_radiance()
	queue_redraw()

## Test the entire traveled segment against a target circle to prevent fast shots tunneling between frames.
func intersects(center: Vector2, radius: float) -> bool:
	if kind == "laser" and not beam_segments.is_empty():
		for i in range(0, beam_segments.size(), 2):
			if Geometry2D.get_closest_point_to_segment(center, beam_segments[i], beam_segments[i + 1]).distance_to(center) <= radius + 5.0:
				return true
		return false
	if not motion_segments.is_empty():
		for index in range(0,motion_segments.size()-1,2):
			if Geometry2D.get_closest_point_to_segment(center,motion_segments[index],motion_segments[index+1]).distance_squared_to(center) <= radius*radius:
				return true
		return false
	# Swept collision catches targets even when a shot crosses them in one frame.
	var closest := Geometry2D.get_closest_point_to_segment(center, previous_position, position)
	var collision_radius := radius + (5.0 if kind == "laser" else 0.0)
	return closest.distance_squared_to(center) <= collision_radius * collision_radius

## Submit this object's visual geometry in local coordinates. Physics and collision rules are handled separately.
func _draw() -> void:
	if kind == "laser":
		draw_laser()
		return
	if kind == "rocket":
		draw_rocket()
		return
	var forward := velocity.normalized()
	if forward == Vector2.ZERO: forward = Vector2.UP
	var side := forward.orthogonal()
	if hostile:
		draw_hostile_bolt(forward, side)
		return
	var enhanced := kind == "plasma"
	var tint := Color("1461ff") if enhanced else Color("42bfff")
	var hot_core := Color("62b0ff") if enhanced else Color("b4eaff")
	var length := 29.0 if enhanced else 24.0
	var width := 3.3 if enhanced else 2.0
	# A compact leading capsule and a long translucent wake imply velocity.
	# The glow is a separate cached sprite, so the body stays sharply defined.
	var wake := PackedVector2Array([forward*3.0+side*width, -forward*length+side*0.35, -forward*length-side*0.35, forward*3.0-side*width])
	draw_polygon(wake,PackedColorArray([Color(tint,0.62),Color(tint,0),Color(tint,0),Color(tint,0.62)]))
	var body := PackedVector2Array([forward*6.0,forward*3.4+side*width, -forward*6.0+side*width*0.65,-forward*10.0,-forward*6.0-side*width*0.65,forward*3.4-side*width])
	draw_colored_polygon(body,tint)
	draw_line(-forward*5.5,forward*3.2,hot_core,1.4 if enhanced else 1.0,true)
	draw_circle(forward*3.1,width*0.60,hot_core)

## The warm, pointed bolt stays distinct from the player's long blue capsules
## against both empty space and bright planetary edges.
func draw_hostile_bolt(forward: Vector2, side: Vector2) -> void:
	var wake := PackedVector2Array([-forward*20.0, -forward*2.0+side*3.4, forward*3.0, -forward*2.0-side*3.4])
	draw_polygon(wake, PackedColorArray([Color(1.0,0.36,0.12,0.0), Color(1.0,0.44,0.18,0.55),
		Color(1.0,0.65,0.34,0.85), Color(1.0,0.44,0.18,0.55)]))
	var outline := PackedVector2Array([forward*8.8, -forward*1.8+side*4.8, -forward*9.0, -forward*1.8-side*4.8])
	draw_colored_polygon(outline, Color("391919"))
	var body := PackedVector2Array([forward*7.0, -forward*1.6+side*3.4, -forward*7.4, -forward*1.6-side*3.4])
	draw_colored_polygon(body, Color("ff9b5e"))
	draw_line(-forward*3.0, forward*4.6, Color("fff3db"), 2.0, true)

## Join the short physics segments into continuous line strips. Collinear
## samples collapse to their endpoints; curved segments and reflections remain
## exact. A gap starts a new strip so no visual bridge can cross an absorber.
func laser_lines() -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var points := PackedVector2Array()
	var segments := beam_segments
	if segments.is_empty(): segments = [beam_start,position]
	for index in range(0,segments.size()-1,2):
		var a: Vector2 = segments[index]-position
		var b: Vector2 = segments[index+1]-position
		if a.distance_squared_to(b)<0.000001: continue
		if points.is_empty() or not points[-1].is_equal_approx(a):
			if points.size()>1: result.append(points)
			points = PackedVector2Array([a,b])
			continue
		var previous := points[-1]-points[-2]
		var next := b-a
		if previous.dot(next)>0.0 and absf(previous.cross(next))<0.00001:
			points[-1] = b
		else:
			points.append(b)
	if points.size()>1: result.append(points)
	return result

## The line laser uses four passes for a whole optical route, rather than
## hundreds of separately tessellated squiggles. Its collision path is unchanged.
func draw_laser() -> void:
	var brightness := visual_brightness
	for points in laser_lines():
		draw_polyline(points,Color(0.045,0.23,1,0.08*brightness),20,true)
		draw_polyline(points,Color(0.075,0.37,1,0.22*brightness),9,true)
		draw_polyline(points,Color(0.12,0.48,1,0.85*brightness),3.5,true)
		draw_polyline(points,Color(0.36,0.75,1,brightness),1.2,true)
	if absorbed:
		var at := contact_point - position
		var pulse := 0.85 + sin(age * 31.0) * 0.15
		for layer in range(4, 0, -1):
			draw_circle(at, float(layer) * 6.0 * pulse, Color(0.08, 0.44, 1.0, 0.075 * float(5 - layer) * brightness))
		draw_circle(at, 4.0, Color(0.27, 0.70, 1.0, brightness))
		for spark in range(8):
			var phase := fmod(age * 2.0 + float(spark) / 8.0, 1.0)
			var direction := Vector2.from_angle(float(spark) * 2.39996)
			draw_circle(at + direction * (5.0 + phase * 22.0), 2.5 * (1.0 - phase), Color(0.16, 0.56, 1.0, (1.0 - phase) * brightness))

## Draw the rocket body and animated exhaust around its current velocity direction.
func draw_rocket() -> void:
	var forward := velocity.normalized()
	var side := Vector2(-forward.y, forward.x)
	var flame_length := 29.0 + sin(age*64.0)*2.0
	var mouth := -forward*7.0
	var tail := mouth-forward*flame_length
	draw_polygon(PackedVector2Array([mouth+side*3.2,tail,mouth-side*3.2]),PackedColorArray([Color(0.06,0.34,1,0.8),Color(0.04,0.22,1,0),Color(0.06,0.34,1,0.8)]))
	draw_polygon(PackedVector2Array([mouth+side*1.3,mouth-forward*flame_length*0.72,mouth-side*1.3]),PackedColorArray([Color("78c5ff"),Color(0.16,0.5,1,0),Color("78c5ff")]))
	draw_circle(mouth,2.2,Color("a3dfff"))
	# Painted metal facets suggest a cylinder without adding 3D meshes or lights.
	# Keep the reflection on the screen's upper-left side even as a rocket turns.
	var lit_side := side if side.dot(Vector2(-0.6, -0.8)) >= 0.0 else -side
	for wing in [-1.0, 1.0]:
		var fin := PackedVector2Array([
			side * wing * 3.0 + forward * 1.0,
			side * wing * 8.0 - forward * 9.0,
			side * wing * 2.0 - forward * 6.0
		])
		draw_colored_polygon(fin, Color("2588e8") if side.dot(lit_side) * wing > 0.0 else Color("12459c"))
		draw_line(fin[0], fin[1], Color("529eff"), 0.9, true)
	var nose := forward * 13.0
	var base := -forward * 6.0
	draw_colored_polygon(PackedVector2Array([
		nose, lit_side * 4.5 + forward * 3.0, base + lit_side * 3.0, base
	]), Color("267aff"))
	draw_colored_polygon(PackedVector2Array([
		nose, -lit_side * 4.5 + forward * 3.0, base - lit_side * 3.0, base
	]), Color("103ca4"))
	draw_line(nose - forward * 3.0, base + lit_side * 0.7, Color("63a9ff"), 1.3, true)
	draw_line(forward * 3.0 + lit_side * 2.0, -forward * 3.5 + lit_side * 1.8, Color("178bff"), 1.7, true)
	draw_line(base - lit_side * 3.0, base + lit_side * 3.0, Color("081f66"), 1.5, true)
