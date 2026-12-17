extends Node2D

const HIT_RADIUS := 24.0
const Artwork = preload("res://scripts/alien_artwork.gd")
const EngineBurn = preload("res://scripts/engine_burn.gd")
const HullDamage = preload("res://scripts/hull_damage.gd")
const HullShader = preload("res://shaders/alien_hull.gdshader")
const Model = preload("res://scripts/alien_model.gd")
const Radiance = preload("res://scripts/radiance.gd")
const SCOUT_VARIANT := 1
const ESCORT_VARIANT := 3
const FORMATION_LEAD_VARIANT := 4
const ESCORT_WINDUP_SECONDS := 0.48
const ESCAPE_WARNING_SECONDS := 2.4
const FLIGHT_RESPONSE := 8.0
const MANEUVER_RESPONSE := 16.0
const TURN_REARM_SECONDS := 0.22
const MANEUVER_RECOVERY := 0.42
const MANEUVER_STOP_DWELL := 0.09
var hull_surface: ShaderMaterial
var model_atlas: Node
var model_slot := -1
var model_texture: Texture2D
## Set before entering the tree. The silhouette identifies the ship's flight role.
var visual_variant := 0
var visual_bank := 0.0
var visual_pitch := 0.0
var last_heading := 0.0
var damage_visual: Node2D
var damage_clock := 0.0
var palette := Color("b34cff")
var engine_burn: Node2D
var formation_offset := Vector2.ZERO
var phase := 0.0
var tint := Color("ffb86a")
const RELEASE_FADE_SECONDS := 0.24
var velocity := Vector2(0, 125)
var previous_position := Vector2.ZERO
var age := 0.0
var can_shoot := false
var shot_timer := 2.0
var summoned := false
var health := 3
var drop_group: Dictionary = {}
var shield_guard := false
var guard_angle := 0.0
var zigzag := false
var sway_enabled := true
var authored_shot_interval := 0.0
var locked_shot_target := Vector2.INF
var formation_feint := 0.0
var motion_phase := "flight"
var fold_origin := Vector2.ZERO
var fold_life := 0.0
var pull_start := Vector2.ZERO
var pull_offset := Vector2.ZERO
var phase_time := 0.0
var launch_speed := 220.0
var next_gun_side := -1
var flight_velocity := Vector2.ZERO
var flight_motion_started := false
var formation_depth := 0.0
var formation_visual_scale := 1.0
var escape_warning_age := -1.0
var escape_plan_clock := 0.0
var escape_warning_at := -1.0
var escape_planned_speed := 0.0
var escape_radiance: Sprite2D
var maneuver_shot_pending := false
var maneuver_turn_sign := 0.0
var maneuver_turn_angle := 0.0
var maneuver_turn_fired := false
var maneuver_turn_rate := 0.0
var maneuver_quiet_time := 0.0
var maneuver_recovery := 0.0
var maneuver_stop_armed := false
var maneuver_stop_time := 0.0

## Alien noses point down in normal flight. The twin violet engines therefore
## exhaust upward; rotating the entire ship keeps their force direction honest.
func _ready() -> void:
	hull_surface = ShaderMaterial.new()
	hull_surface.shader = HullShader
	visual_variant = clampi(visual_variant,0,Artwork.VARIANT_COUNT-1)
	var model: Dictionary = Model.acquire(self,visual_variant)
	model_atlas = model.renderer
	model_slot = model.slot
	model_texture = model_atlas.texture_for(model_slot)
	# The fallback is only for callers that exceed the gameplay cap of 14.
	if model_texture == null:
		material = hull_surface
		visual_variant = 0
	last_heading = rotation
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	escape_radiance = Radiance.sprite()
	escape_radiance.scale = Vector2.ONE*1.85
	escape_radiance.visible = false
	add_child(escape_radiance)
	engine_burn = EngineBurn.new()
	add_child(engine_burn)
	engine_burn.rotation = PI
	engine_burn.configure(Artwork.nozzles(visual_variant), palette, 3.8)
	damage_visual = HullDamage.new()
	add_child(damage_visual)
	damage_visual.configure(Artwork.size_for(), true)
	set_palette(palette)
	update_damage_visual(0.0)

## A whole swarm shares one emission color; only the violet plasma fittings
## are recolored, preserving the reference ship's graphite armor and reflections.
func set_palette(color: Color) -> void:
	palette = color
	tint = color
	if hull_surface:
		hull_surface.set_shader_parameter("emission_color", color)
	if is_instance_valid(engine_burn):
		engine_burn.tint = color
		for jet in engine_burn.jets:
			jet.material.set_shader_parameter("engine_color", color)

## Called from the shared attitude pass even for stationary boss guards or
## ships held in gravity. Wobble changes shader vertices, never actual position.
func update_damage_visual(delta: float) -> void:
	if has_meta("electron_stunned"): return
	damage_clock += delta
	if not has_meta("formation") or shield_guard: set_formation_depth(0.0,delta)
	var stage := clampi(3-health,0,2)
	if hull_surface:
		hull_surface.set_shader_parameter("hull_damage", float(stage))
		hull_surface.set_shader_parameter("damage_time", damage_clock)
		hull_surface.set_shader_parameter("visual_time", damage_clock)
	if is_instance_valid(damage_visual):
		damage_visual.advance(delta,stage)
	if is_instance_valid(model_atlas) and model_slot >= 0:
		if delta > 0.0:
			var turn_rate := wrapf(rotation-last_heading,-PI,PI)/delta
			var bank_target := clampf(-turn_rate*0.18,-0.55,0.55)
			visual_bank = lerpf(visual_bank,bank_target,1.0-exp(-delta*7.0))
			visual_pitch = lerpf(visual_pitch,0.10+sin(damage_clock*1.8+phase)*0.035,1.0-exp(-delta*4.0))
			last_heading = rotation
		model_atlas.pose(model_slot,visual_bank,visual_pitch,damage_clock,stage,palette)
		if is_instance_valid(engine_burn):
			var nozzles := PackedVector2Array()
			for nozzle in Artwork.nozzles(visual_variant):
				# EngineBurn is rotated PI, so its local landmarks are negated.
				nozzles.append(-projected_attachment(-nozzle))
			engine_burn.set_nozzles(nozzles,3.8)
	queue_redraw()

func projected_attachment(point: Vector2) -> Vector2:
	return Model.project_local(point,visual_bank,visual_pitch,visual_variant) if model_texture != null else point

## Alternate the two modeled cannons without adding bullets or changing timing.
func muzzle_position() -> Vector2:
	var at := to_global(projected_attachment(Artwork.muzzle_local(next_gun_side,visual_variant)))
	next_gun_side = -next_gun_side
	return at

## Timed escort fire warns and commits to one aim point. A formation maneuver
## still produces its existing immediate shot and consumes the timed wind-up.
func update_attack_cue(timed_allowed: bool, target: Vector2) -> void:
	if not timed_allowed or visual_variant != ESCORT_VARIANT or summoned or shield_guard or has_meta("electron_stunned"):
		clear_attack_cue()
		return
	if shot_timer <= ESCORT_WINDUP_SECONDS and not locked_shot_target.is_finite():
		locked_shot_target = target
		shot_timer = ESCORT_WINDUP_SECONDS
		queue_redraw()

func clear_attack_cue() -> void:
	if locked_shot_target.is_finite():
		locked_shot_target = Vector2.INF
		queue_redraw()

func shot_direction(target: Vector2, maneuver: bool = false) -> Vector2:
	var aim_at := target if maneuver or not locked_shot_target.is_finite() else locked_shot_target
	return position.direction_to(aim_at)

## Capture the offscreen starting point and boss anchor, then enter the pull/windup/throw state machine.
func begin_pull(origin: Vector2) -> void:
	fold_origin = origin
	pull_start = position
	pull_offset = (position - origin).normalized() * 105.0
	launch_speed = velocity.length()
	velocity = Vector2.ZERO
	flight_velocity = Vector2.ZERO
	flight_motion_started = true
	motion_phase = "pull"
	fold_life = RELEASE_FADE_SECONDS

## Advance this actor by delta seconds and retain its previous position for swept collision checks.
func advance(delta: float, target: Vector2 = Vector2.ZERO) -> void:
	previous_position = position
	var old_age := age
	age += delta
	var remaining := delta
	if motion_phase == "pull":
		var step := minf(remaining, 0.7 - phase_time)
		phase_time += step
		remaining -= step
		position = pull_start.lerp(fold_origin + pull_offset, smoothstep(0.0, 0.7, phase_time))
		if phase_time >= 0.7:
			motion_phase = "windup"
			phase_time = 0.0
	if motion_phase == "windup":
		var step := minf(remaining, 0.22 - phase_time)
		phase_time += step
		remaining -= step
		var direction := 1.0 if pull_offset.x < 0.0 else -1.0
		position = fold_origin + pull_offset.rotated(direction * smoothstep(0.0, 0.22, phase_time) * 0.65)
		if phase_time >= 0.22:
			motion_phase = "flight"
			velocity = (target - position).normalized() * launch_speed
	if motion_phase == "flight":
		if not flight_motion_started:
			flight_velocity = velocity
			flight_motion_started = true
		# Integrating the exponential exactly keeps ordinary flight unchanged,
		# while throws and velocity changes ease in at any simulation rate.
		var blend := 1.0-exp(-FLIGHT_RESPONSE*remaining)
		position += velocity*remaining+(flight_velocity-velocity)*blend/FLIGHT_RESPONSE
		flight_velocity = flight_velocity.lerp(velocity,blend)
		if not summoned and sway_enabled:
			position.x += sway_at(age)-sway_at(old_age)
		fold_life = maxf(0.0, fold_life - remaining)
	queue_redraw()

## Rounded zigzag reversals retain the wider weaving route without the old
## triangle-wave cusp, which reversed horizontal speed in a single frame.
func sway_at(time: float) -> float:
	if visual_variant == SCOUT_VARIANT:
		return sin(time * 3.5 + phase) * 29.0
	if zigzag:
		return atan(sin(time*2.8+phase)*1.25)/atan(1.25)*PI*30.0
	return sin(time*1.8+phase)*22.0

## The sparks give players time to intercept a departing scout. Solo warnings
## use time to the bottom edge and formation warnings follow the planned dive.
func reset_escape_plan() -> void:
	escape_plan_clock = 0.0
	escape_warning_at = -1.0
	escape_planned_speed = 0.0
	escape_warning_age = -1.0
	if is_instance_valid(escape_radiance): escape_radiance.visible = false

func update_escape_warning(delta: float, bottom: float, committed: bool) -> void:
	if shield_guard or motion_phase != "flight":
		reset_escape_plan()
	elif has_meta("formation"):
		if committed:
			if escape_warning_age < 0.0: escape_warning_age = 0.0
		else:
			reset_escape_plan()
	elif velocity.y <= 1.0:
		# Stationary mission sentries and reversed scouts have no escape plan.
		reset_escape_plan()
	else:
		if escape_planned_speed > 0.0 and absf(velocity.y-escape_planned_speed)>maxf(5.0,escape_planned_speed*0.2):
			reset_escape_plan()
		if escape_warning_at < 0.0:
			# Freeze the plan at the start of flight, including the swept step
			# already taken this frame. Pauses/stuns do not advance this clock.
			escape_planned_speed = velocity.y
			var travel := (bottom+HIT_RADIUS-previous_position.y)/escape_planned_speed
			escape_warning_at = maxf(0.0,travel-ESCAPE_WARNING_SECONDS)
		escape_plan_clock += delta
		if escape_plan_clock >= escape_warning_at and escape_warning_age < 0.0:
			escape_warning_age = 0.0
	if escape_warning_age >= 0.0:
		escape_warning_age += delta
	if is_instance_valid(escape_radiance):
		escape_radiance.visible = escape_warning_age >= 0.0
		var intensity := clampf(escape_warning_age,0.0,1.0)
		var pulse := 0.88+0.12*sin(escape_warning_age*18.0)
		escape_radiance.modulate = Color(palette,lerpf(0.36,0.72,intensity)*pulse)
	queue_redraw()

## Fog altitude changes the rendered hull, exhaust and debris only. Node scale,
## physical radius, weapon hardpoints and the swept collision path stay intact.
func set_formation_depth(target: float, delta: float) -> void:
	formation_depth = lerpf(formation_depth,clampf(target,-1.0,1.0),1.0-exp(-delta*3.5))
	formation_visual_scale = 1.0+formation_depth*0.10
	var haze := clampf(-formation_depth,0.0,1.0)
	self_modulate = Color.WHITE.lerp(Color(0.69,0.78,0.90,0.80),haze)
	# Keep a small neutral band at the ship plane so crossing zero cannot
	# oscillate between both fog surfaces on consecutive frames.
	z_index = -6 if formation_depth < -0.12 else (6 if formation_depth > 0.12 else 0)
	if is_instance_valid(engine_burn): engine_burn.scale = Vector2.ONE*formation_visual_scale
	if is_instance_valid(damage_visual): damage_visual.scale = Vector2.ONE*formation_visual_scale
	if is_instance_valid(escape_radiance): escape_radiance.scale = Vector2.ONE*1.85*formation_visual_scale
	queue_redraw()

## Detect a maneuver once, using elapsed time and swept heading. Gentle arcs
## do not fire, and a single sharp bend cannot produce one shot every frame.
func track_formation_maneuver(delta: float, before: Vector2, after: Vector2) -> void:
	if delta <= 0.0:
		return
	maneuver_recovery = maxf(0.0,maneuver_recovery-delta)
	var speed := after.length()
	var previous_speed := before.length()
	if maxf(previous_speed, speed) > 75.0:
		maneuver_stop_armed = true
	if speed >= 30.0:
		maneuver_stop_time = 0.0
	elif maneuver_stop_armed:
		# A momentary dip during a hairpin is a turn, not a second pause.
		# Count only the part of this interval spent below the stop speed.
		var stopped_fraction := 1.0
		if previous_speed > 30.0:
			stopped_fraction = (30.0-speed)/(previous_speed-speed)
		maneuver_stop_time += delta*stopped_fraction
		if maneuver_stop_time >= MANEUVER_STOP_DWELL:
			maneuver_stop_armed = false
			queue_maneuver_shot()
	var heading_rate := before.angle_to(after)/delta if speed >= 30.0 and previous_speed >= 30.0 else 0.0
	var last_turn_rate := maneuver_turn_rate
	var blend := 1.0-exp(-MANEUVER_RESPONSE*delta)
	maneuver_turn_rate = lerpf(last_turn_rate,heading_rate,blend)
	var rate := absf(maneuver_turn_rate)
	if rate < 1.4:
		maneuver_quiet_time += delta
		if maneuver_quiet_time >= TURN_REARM_SECONDS:
			maneuver_turn_angle = 0.0
			maneuver_turn_fired = false
		return
	maneuver_quiet_time = 0.0
	var direction := signf(maneuver_turn_rate)
	if direction != maneuver_turn_sign:
		maneuver_turn_sign = direction
		maneuver_turn_angle = 0.0
		maneuver_turn_fired = false
	# Integrate the smoothed heading rate instead of sampling its endpoint.
	var swept_heading := heading_rate*delta+(last_turn_rate-heading_rate)*blend/MANEUVER_RESPONSE
	maneuver_turn_angle += maxf(0.0,swept_heading*direction)
	if not maneuver_turn_fired and maneuver_turn_angle >= 0.60:
		maneuver_turn_fired = true
		queue_maneuver_shot()

func queue_maneuver_shot() -> void:
	if maneuver_recovery > 0.0:
		return
	maneuver_shot_pending = true
	maneuver_recovery = MANEUVER_RECOVERY

func consume_maneuver_shot() -> bool:
	var pending := maneuver_shot_pending
	maneuver_shot_pending = false
	return pending

func draw_escape_sparks() -> void:
	if escape_warning_age < 0.0: return
	var intensity := clampf(escape_warning_age,0.0,1.0)
	var tick := floorf(escape_warning_age*22.0)
	for index in range(4):
		var side := -1.0 if index%2==0 else 1.0
		var origin := Vector2(side*(9.0+float(index/2)*10.0),-15.0+float(index/2)*24.0)
		if visual_variant > 0:
			origin = -Artwork.nozzles(visual_variant)[index%2] if index < 2 else Artwork.muzzle_local(int(side),visual_variant)
		var start := projected_attachment(origin)
		var bend := start+Vector2(side*(5.0+sin(tick*1.73+index)*4.0),-5.0)
		var end := start+Vector2(side*(9.0+cos(tick*2.31+index)*4.0),-12.0-4.0*intensity)
		var points := PackedVector2Array([start,bend,end])
		draw_polyline(points,Color(palette,0.46+intensity*0.18),4.5,true)
		draw_polyline(points,palette.lightened(0.72),1.15,true)

func draw_role_cues() -> void:
	if shield_guard or has_meta("electron_stunned"):
		return
	if locked_shot_target.is_finite():
		var charge := 1.0 - clampf(shot_timer / ESCORT_WINDUP_SECONDS, 0.0, 1.0)
		var alpha := 0.72 + charge * 0.28
		for side in [-1, 1]:
			var at := projected_attachment(Artwork.muzzle_local(side, visual_variant))
			var reach := 9.0 - charge * 3.0
			var bracket := PackedVector2Array([
				at + Vector2(side * -2.0, -reach),
				at + Vector2(side * reach, -reach),
				at + Vector2(side * reach, reach),
				at + Vector2(side * -2.0, reach)
			])
			draw_polyline(bracket, Color("30150c", alpha), 4.2, true)
			draw_polyline(bracket, Color("ffc69e", alpha), 1.9, true)
	elif formation_feint > 0.0 and has_meta("formation") and escape_warning_age < 0.0:
		for offset in [0.0, 7.0]:
			var y: float = 34.0 + offset
			var chevron := PackedVector2Array([Vector2(-11.0,y), Vector2(0.0,y+6.0), Vector2(11.0,y)])
			draw_polyline(chevron, Color("26334e", formation_feint * 0.9), 4.1, true)
			draw_polyline(chevron, Color("d3efff", formation_feint * 0.9), 1.8, true)

func _exit_tree() -> void:
	if is_instance_valid(model_atlas): model_atlas.release(model_slot,self)

## The 2D actor still owns every collision and heading; its atlas slot contains
## a lit, closed 3D hull. The existing exhaust and smoke retain their draw order.
func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE*formation_visual_scale)
	if model_texture != null:
		draw_texture_rect(model_texture,Rect2(Vector2.ONE*-Model.FRAME*0.5,Vector2.ONE*Model.FRAME),false)
	else:
		draw_texture_rect(Artwork.ALIEN_TEXTURE, Artwork.rect_for(), false)
	draw_escape_sparks()
	draw_role_cues()
	if has_meta("opening_carrier"):
		for side in [-1.0, 1.0]:
			var mark := PackedVector2Array([Vector2(side*43.0,-6.0), Vector2(side*37.0,0.0), Vector2(side*43.0,6.0)])
			draw_polyline(mark, Color("4c301a"), 5.0, true)
			draw_polyline(mark, Color("ffd38f"), 2.3, true)
