extends "res://scripts/boss.gd"
## The Comet Forge never loses its shield. Each fresh nucleus exposes a narrow
## rim while crossing the bubble; exploding it there overloads the reactor.
const IceComet = preload("res://scripts/comet.gd")
const VULNERABLE_RIM := Color("ffe2a2")
const OVERLOAD_CUE_SECONDS := 0.52
var launch_count := 0
var damage_families: Dictionary = {}
var next_comet := 0.7
var shield_cues := Node2D.new()
var overload_age := OVERLOAD_CUE_SECONDS
var overload_bearing := 0.0

func _ready() -> void:
	kind = "comet"
	hole_color = Color("65e5ff")
	super._ready()
	shot_timer = 3.5
	shield_cues.z_index = 8
	add_child(shield_cues)
	shield_cues.draw.connect(draw_shield_cues)

func step(delta: float) -> void:
	if health <= 0 or game.state != game.State.PLAYING: return
	animation_time += delta
	phase_time += delta
	overload_age = minf(overload_age+delta, OVERLOAD_CUE_SECONDS)
	var sector: Rect2 = game.boss_playfield()
	var patrol := Vector2(sector.get_center().x+sin(animation_time*0.28)*minf(50.0,sector.size.x*0.08),game.top_inset+245.0)
	update_player_well_dodge(delta,patrol)
	body_position = patrol+dodge_offset
	if phase == "arrival":
		body_position.y = lerpf(-visual_hull_radius()-20.0,patrol.y,smoothstep(0.0,1.5,phase_time))
		if phase_time >= 1.5:
			phase = "firefight"
			phase_time = 0.0
	else:
		next_comet -= delta
		shot_timer -= delta
		if next_comet <= 0.0:
			launch_comet()
			next_comet = 2.4/maxf(0.8,game.challenge_scale("rocks"))
		if shot_timer <= 0.0:
			fire_volley()
			shot_timer = 4.5/maxf(0.7,game.challenge_scale("shots"))
	refresh_artwork(delta)
	queue_redraw()
	shield_cues.queue_redraw()

func launch_comet() -> void:
	const SPREAD := [0.0, -0.12, 0.12, -0.06, 0.06]
	var damage := 1.0-health/maxf(max_health,1.0)
	var spread := lerpf(1.0, 1.5, smoothstep(0.25, 0.85, damage))
	var angle := PI*(0.5+float(SPREAD[launch_count%SPREAD.size()])*spread)
	var direction := Vector2.from_angle(angle)
	launch_count += 1
	var rock: Node2D = game.spawn_comet(body_position+direction*92.0,direction*48.0,31.0)
	if rock == null: return
	rock.forge_id = get_instance_id()
	rock.emerging = true
	rock.launch_direction = direction

func shield_radius() -> float:
	return 165.0

func take_hit(_amount: int = 1) -> void:
	pass # Ordinary bullets, reflected ore, laser and electron cannot break this gate.

## The aiming cue and damage share one gate, including consumed fragment families.
func can_overload(at: Vector2, nucleus_radius: float, family: Dictionary) -> bool:
	if health <= 0.0 or phase == "arrival":
		return false
	var distance := at.distance_to(body_position)
	var rim := shield_radius()
	var family_id := int(family.get("id",-1))
	return distance < rim and distance+nucleus_radius >= rim and family_id >= 0 and not damage_families.has(family_id)

func take_comet_blast(at: Vector2, nucleus_radius: float, family: Dictionary) -> bool:
	if game.state != game.State.PLAYING or not can_overload(at, nucleus_radius, family):
		return false
	damage_families[int(family.id)] = true
	health = maxf(0.0,health-game.comets.BOSS_DAMAGE)
	game.record_action("comet_boss_hit")
	overload_age = 0.0
	overload_bearing = (at-body_position).angle()
	shield_cues.queue_redraw()
	game.burst(body_position, Color("a8edff"), 15)
	if health <= 0:
		visible = false
		game.defeat_boss(self)
	return true

func has_player_gravity_threat() -> bool:
	return true # Permanent, full-strength shield presentation.

func _draw() -> void:
	refresh_artwork()

func draw_shield_cues() -> void:
	var rim := shield_radius()
	for rock in game.asteroids:
		if not rock is IceComet or not can_overload(rock.position, rock.radius, rock.blast_family):
			continue
		if not game.target_is_exposed(rock, "rock"):
			continue
		var bearing: float = (rock.position-body_position).angle()
		var half_arc := clampf(rock.radius/rim+0.045, 0.14, 0.3)
		var cue := Color(VULNERABLE_RIM, 0.83+0.11*sin(animation_time*11.0))
		shield_cues.draw_arc(body_position, rim, bearing-half_arc, bearing+half_arc, 16, Color(cue,0.23), 9.0, true)
		shield_cues.draw_arc(body_position, rim, bearing-half_arc, bearing+half_arc, 16, cue, 2.4, true)
		for side in [-1.0, 1.0]:
			var outward := Vector2.from_angle(bearing+side*half_arc)
			shield_cues.draw_line(body_position+outward*(rim-5.0), body_position+outward*(rim+8.0), cue, 2.0, true)
	if overload_age < OVERLOAD_CUE_SECONDS:
		var t := overload_age/OVERLOAD_CUE_SECONDS
		var fade := pow(1.0-t, 1.7)
		shield_cues.draw_arc(body_position, rim+11.0*t, overload_bearing-0.46, overload_bearing+0.46, 20,
			Color(0.53,0.88,1.0,fade), 4.5, true)
		shield_cues.draw_arc(body_position, 27.0+58.0*t, 0.0, TAU, 32, Color(0.69,0.94,1.0,fade), 2.5, true)
