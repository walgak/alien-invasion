extends "res://scripts/boss.gd"
## Every fifth ordinary victory calls a capital carrier with three real reactor
## targets. Armor mass supplies scale; stage gates supply the fight's structure.
const CapitalArtwork = preload("res://scripts/colossus_artwork.gd")
const REACTOR_ORDER := [0,2,1]
const OVERLOAD_SECONDS := 0.8
const TELEGRAPH_SECONDS := 1.15
var reactor_stage := 0
var attack_count := 0
var safe_lane := 1
var salvo_count := 0
var salvo_timer := 0.0

func _ready() -> void:
	kind = "colossus"
	hole_color = Color("ff742f")
	guard_total = 0
	var sector: Rect2 = game.boss_playfield()
	body_position = Vector2(sector.get_center().x,-215.0)
	artwork = CapitalArtwork.new()
	add_child(artwork)
	phase = "arrival"
	phase_time = 0.0
	cooldown = 4.5
	shot_timer = 1.2
	refresh_artwork()

func active_reactor() -> int:
	return REACTOR_ORDER[clampi(reactor_stage,0,2)]

func can_take_damage() -> bool:
	return health>0.0 and phase not in ["arrival","overload"]

func damage_position() -> Vector2:
	if is_instance_valid(artwork) and is_instance_valid(artwork.model):
		return body_position+artwork.model.project_reactor(active_reactor())
	return body_position+Vector2([-155.0,0.0,155.0][active_reactor()],58.0)

func step(delta: float) -> void:
	if delta<=0.0 or health<=0.0 or game.state!=game.State.PLAYING: return
	animation_time += delta
	phase_time += delta
	var sector: Rect2 = game.boss_playfield()
	var patrol := Vector2(sector.get_center().x+sin(animation_time*.22)*12.0,game.top_inset+218.0)
	body_position = patrol
	if phase=="arrival":
		body_position.y = lerpf(-215.0,patrol.y,smoothstep(0.0,2.4,phase_time))
		if phase_time>=2.4: return_to_firefight()
	elif phase=="overload":
		if phase_time>=OVERLOAD_SECONDS: return_to_firefight()
	elif phase=="telegraph":
		if phase_time>=TELEGRAPH_SECONDS:
			phase = "barrage"
			phase_time = 0.0
			salvo_count = 0
			salvo_timer = 0.0
	elif phase=="barrage":
		salvo_timer -= delta
		if salvo_timer<=0.0 and salvo_count<6:
			fire_lanes()
			salvo_count += 1
			salvo_timer += 0.24
		if salvo_count>=6 and phase_time>=1.5: return_to_firefight()
	else:
		cooldown -= delta
		shot_timer -= delta
		if cooldown<=0.0:
			safe_lane = (attack_count+reactor_stage)%3
			attack_count += 1
			phase = "telegraph"
			phase_time = 0.0
			game.sound.play_effect("lane_warning")
		elif shot_timer<=0.0:
			fire_volley()
			shot_timer = maxf(1.5,2.6/maxf(0.7,game.challenge_scale("shots")))
	refresh_artwork(delta)
	queue_redraw()

func return_to_firefight(_release_force: Vector2 = Vector2.INF) -> void:
	phase = "firefight"
	phase_time = 0.0
	cooldown = maxf(3.2,5.0-float(reactor_stage)*.6)
	shot_timer = 1.0

func fire_volley() -> void:
	for side in [-1.0,1.0]:
		var muzzle := body_position+Vector2(side*155.0,98.0)
		var aim: Vector2 = (game.ship.position-muzzle).normalized()
		for spread in [-0.14,0.14]: game.spawn_hostile_shot(muzzle,aim.rotated(spread)*215.0)

func fire_lanes() -> void:
	var sector: Rect2 = game.boss_playfield()
	var lane_width := sector.size.x/3.0
	for lane in range(3):
		if lane==safe_lane: continue
		for side in [-0.20,0.20]:
			var at := Vector2(sector.position.x+(lane+.5+side)*lane_width,body_position.y+112.0)
			game.spawn_hostile_shot(at,Vector2.DOWN*(245.0+reactor_stage*15.0))

func take_hit(amount: int = 1) -> void:
	if not can_take_damage() or game.state!=game.State.PLAYING or game.boss_is_shielded(): return
	var floor_health := maxf(0.0,max_health*(2.0-reactor_stage)/3.0)
	health = maxf(floor_health,health-maxi(amount,0))
	if health<=floor_health+0.00001:
		game.record_action("colossus_reactor_destroyed")
		game.burst(damage_position(),Color("ff9d55"),24)
		game.sound.play_effect("burst")
		if reactor_stage>=2:
			visible = false
			game.defeat_boss(self)
			return
		reactor_stage += 1
		phase = "overload"
		phase_time = 0.0
	refresh_artwork()

func hit_radius() -> float: return 42.0
func visual_hull_radius() -> float: return 355.0
func shield_radius() -> float: return 360.0
func guard_orbit_radii() -> Vector2: return Vector2(360,190)

func refresh_artwork(delta: float = 0.0) -> void:
	if not is_instance_valid(artwork): return
	artwork.position = body_position
	var portion := health/maxf(1.0,max_health)
	var strengths := Vector3(clampf((portion-2.0/3.0)*3.0,0,1),clampf(portion*3.0,0,1),clampf((portion-1.0/3.0)*3.0,0,1))
	artwork.set_reactors(active_reactor() if can_take_damage() else -1,strengths)
	artwork.refresh(animation_time,portion,phase=="telegraph",delta)

func _draw() -> void:
	if phase!="telegraph" or not is_instance_valid(game): return
	var sector: Rect2 = game.boss_playfield()
	var width := sector.size.x/3.0
	var charge := smoothstep(0.0, TELEGRAPH_SECONDS, phase_time)
	var top := body_position.y+112.0
	for lane in range(3):
		if lane==safe_lane:
			var center_x := sector.position.x+(lane+0.5)*width
			# Repeated two-stroke arrows mark the open corridor even in monochrome.
			for fraction in [0.38, 0.64, 0.87]:
				var at := Vector2(center_x,lerpf(top,sector.end.y,float(fraction)))
				for offset in [-6.0,6.0]:
					var arrow := PackedVector2Array([at+Vector2(-11.0,offset+6.0), at+Vector2(0.0,offset-1.0), at+Vector2(11.0,offset+6.0)])
					draw_polyline(arrow,Color(0.51,0.94,1.0,0.45+charge*0.37),2.0,true)
			continue
		draw_rect(Rect2(Vector2(sector.position.x+lane*width+10.0,top),
			Vector2(width-20.0,maxf(0.0,sector.end.y-top))),Color(1.0,.31,.08,0.035+charge*0.075))
		for side in [0.30,0.70]:
			var x: float = sector.position.x+(lane+side)*width
			draw_line(Vector2(x,top),Vector2(x,sector.end.y),Color(1,.48,.18,.19+charge*.27),1.5,true)
