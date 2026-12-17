extends RefCounted
## Birdlike single-file lines follow one continuous trail from their first arrival.
## Three circuits precede a telegraphed fishing dive through the bottom edge.
const MAX_MEMBERS := 8
const PERIOD := 9.0
const ENTRY_TIME := 1.8
const SPACING := 90.0
const TRAIL_LIMIT := 220
const TRAIL_STEP := 4.0
const FOLLOW_SPEED := 400.0
const DIVE_SPEED := 620.0
const DIVE_TIME := 2.7
const DIVE_WARNING_SECONDS := 2.8
const FOLLOW_RESPONSE := 12.0
const FOLLOW_ACCELERATION := 1800.0
const PATHS := ["gentle_wave", "tight_wave", "wide_wave", "double_wave", "s_curve", "figure_eight", "spiral", "corkscrew", "snap_back"]
var path_deck: Array[int] = []
var game: Node2D
var groups: Array[Dictionary] = []
var serial := 0
var recruit_clock := 0.0

func clear() -> void:
	groups.clear()
	recruit_clock = 0.0

func create(members: Array, sector: Rect2 = Rect2(), entry_side: float = 0.0) -> void:
	serial += 1
	if not sector.has_area():
		sector = game.visible_playfield()
	var side := (-1.0 if game.rng.randf()<0.5 else 1.0) if entry_side == 0.0 else signf(entry_side)
	var group := {"id":serial,"age":0.0,"side":side,"seed":game.rng.randi_range(0,3),"path":next_design(path_deck,PATHS.size()),
		"members":[],"center":Vector2.ZERO,"sector":sector,
		"trail":[],"trail_cursor":Vector2.ZERO,"trail_carry":0.0,"lap":0,"aim":game.ship.position,"departure":ENTRY_TIME+PERIOD*3.0}
	group.center = center_for(group)
	group.trail_cursor = group.center
	for index in range(TRAIL_LIMIT): group.trail.append(group.center+Vector2(side*index*TRAIL_STEP,0))
	for actor in members:
		group.members.append(actor.get_instance_id())
		actor.set_meta("formation",serial)
		actor.sway_enabled = false
		actor.reset_escape_plan()
	groups.append(group)
	for index in range(members.size()):
		members[index].position = point_on_trail(group,index*SPACING)
		members[index].previous_position = members[index].position
		members[index].velocity = Vector2.ZERO
		members[index].set_meta("trail_distance",index*SPACING)
		members[index].set_meta("trail_target",members[index].position)

## Each wavy route appears once in a shuffled deck before any repeats.
func next_design(deck: Array[int], count: int) -> int:
	if deck.is_empty():
		for index in range(count): deck.append(index)
		for index in range(count-1,0,-1):
			var swap: int = game.rng.randi_range(0,index)
			var previous := deck[index]
			deck[index] = deck[swap]
			deck[swap] = previous
	return deck.pop_back()

## Smooth looping curves with a bounded dive toward a position captured at the
## start of the circuit. The feint turns early; it never tracks the ship at impact.
func orbit_at(group: Dictionary, time: float) -> Vector2:
	var sector: Rect2 = group.sector
	var center_x := sector.get_center().x
	var span := sector.size.x*0.5+165.0
	var angle := maxf(0.0,time)/PERIOD*TAU+acos(sector.size.x*0.25/span)
	var x: float = center_x+cos(angle)*span*group.side
	var wave := 0.0
	match PATHS[int(group.get("path",5))]:
		"gentle_wave": wave = sin(angle*2.0)*54.0
		"tight_wave": wave = sin(angle*6.0)*52.0
		"wide_wave": wave = sin(angle*2.0)*132.0
		"double_wave": wave = sin(angle*2.0)*70.0+sin(angle*4.0)*42.0
		"s_curve": wave = sin(angle*3.0)*100.0
		"figure_eight": wave = sin(angle*2.0)*106.0
		"spiral":
			# Breathing coils remain periodic, with full side exits every circuit.
			var radius := 0.78+0.22*cos(angle*2.0)
			x = center_x+cos(angle)*span*group.side*radius
			wave = sin(angle)*140.0*radius+sin(angle*3.0)*34.0
		"corkscrew":
			x += sin(angle*4.0)*36.0
			wave = sin(angle*2.0)*76.0+cos(angle*6.0)*48.0
		"snap_back":
			# A smooth folded return, rather than an instantaneous reversal.
			x += sin(angle*2.0)*84.0
			wave = sin(angle)*102.0+sin(angle*3.0)*42.0
	var y: float = game.playfield_top()+220.0+wave+sin(angle*3.0+group.seed)*16.0
	var lap := floori(maxf(time,0.0)/PERIOD)
	var phase := fposmod(maxf(time,0.0)/PERIOD,1.0)
	if posmod(int(group.seed)+lap,2)==0:
		var dip := pow(sin(clampf(phase/0.32,0.0,1.0)*PI),2.0)
		# The apparent attack pulls out a full hull-length before the player.
		x = lerpf(x,clampf(group.aim.x,sector.position.x+85.0,sector.end.x-85.0),dip*0.84)
		y = lerpf(y,maxf(y,group.aim.y-135.0),dip)
	return Vector2(x,y)

func arrival_center(sector: Rect2) -> Vector2:
	return Vector2(sector.get_center().x,game.playfield_top()+220.0)

func center_for(group: Dictionary) -> Vector2:
	var sector: Rect2 = group.sector
	if group.age < ENTRY_TIME:
		var entry := arrival_center(sector)
		var start := Vector2(entry.x+group.side*(sector.size.x*0.5+140.0),entry.y)
		return start.lerp(entry,smoothstep(0.0,ENTRY_TIME,group.age))
	if group.age < group.departure:
		var time: float = group.age-ENTRY_TIME
		return arrival_center(sector).lerp(orbit_at(group,time),smoothstep(0.0,1.1,time))
	var route_time: float = group.departure-ENTRY_TIME
	var start := orbit_at(group,route_time)
	var tangent := (orbit_at(group,route_time+0.01)-start).normalized()
	var end := Vector2(clampf(group.aim.x+group.side*90.0,sector.position.x+85.0,sector.end.x-85.0),game.arena.y+120.0)
	var age: float = group.age-group.departure
	if age>DIVE_TIME: return end+Vector2.DOWN*(age-DIVE_TIME)*320.0
	return start.bezier_interpolate(start+tangent*150.0,end+Vector2.UP*260.0,end,age/DIVE_TIME)

func record_trail(group: Dictionary) -> void:
	var previous: Vector2 = group.trail_cursor
	var segment: Vector2 = group.center-previous
	var length := segment.length()
	if length <= 0.0001: return
	var offset: float = TRAIL_STEP-group.trail_carry
	var direction := segment/length
	# Carry the last fractional sample forward so a trail of the same physical
	# length takes the same memory at 30, 60 and 120 Hz.
	while offset <= length:
		group.trail.push_front(previous+direction*offset)
		offset += TRAIL_STEP
	group.trail_carry = TRAIL_STEP-(offset-length)
	group.trail_cursor = group.center
	if group.trail.size()>TRAIL_LIMIT: group.trail.resize(TRAIL_LIMIT)

func point_on_trail(group: Dictionary, distance: float) -> Vector2:
	var before: Vector2 = group.center
	for point: Vector2 in group.trail:
		var segment := before.distance_to(point)
		if segment >= distance and segment > 0.0001: return before.lerp(point,distance/segment)
		distance -= segment
		before = point
	return before

func step(delta: float) -> void:
	if game.tutorial.active or game.gravity_is_active(): return
	for group in groups.duplicate():
		group.members = group.members.filter(func(id):
			var actor = instance_from_id(id)
			return is_instance_valid(actor) and not actor.is_queued_for_deletion() and game.enemies.has(actor) and not actor.shield_guard and actor.get_meta("formation",-1)==group.id)
		if group.members.is_empty():
			groups.erase(group)
			continue
		group["stunned"] = group.members.any(func(id):return game.electron_beam.stunned(instance_from_id(id)))
		if group.stunned: continue
		group.age += delta
		var lap := floori(maxf(0.0,group.age-ENTRY_TIME)/PERIOD)
		if lap != group.lap and group.age<group.departure:
			group.lap = lap
			group.aim = game.ship.position
		group.center = center_for(group)
		record_trail(group)
	recruit_clock -= delta
	if recruit_clock > 0.000001: return
	recruit_clock += 1.0
	for group in groups.duplicate():
		if not groups.has(group) or group.get("stunned",false) or group.age > ENTRY_TIME+PERIOD*2.0: continue
		for other in groups.duplicate():
			if other==group or not groups.has(other) or other.get("stunned",false) or group.members.size()+other.members.size()>MAX_MEMBERS: continue
			if group.center.distance_to(other.center)>95.0 or group.center.x<60.0 or group.center.x>game.arena.x-60.0: continue
			for id in other.members:
				var actor = instance_from_id(id)
				actor.set_meta("formation",group.id)
				actor.set_meta("trail_distance",group.members.size()*SPACING)
				actor.set_meta("trail_target",point_on_trail(group,group.members.size()*SPACING))
				group.members.append(id)
			# Keep the leader's route continuous; merging cannot buy extra laps.
			group.departure = minf(group.departure,group.age+maxf(0.0,other.departure-other.age))
			groups.erase(other)
		for actor in game.enemies:
			if group.members.size()>=MAX_MEMBERS: break
			if actor.has_meta("formation") or actor.summoned or actor.shield_guard or game.electron_beam.stunned(actor): continue
			if actor.position.y<game.playfield_top()+40.0 or actor.position.y>game.ship.position.y-220.0: continue
			if actor.position.distance_to(group.center)>120.0 or game.rng.randf()>0.30: continue
			actor.set_meta("formation",group.id)
			actor.reset_escape_plan()
			actor.set_meta("trail_distance",group.members.size()*SPACING)
			actor.set_meta("trail_target",point_on_trail(group,group.members.size()*SPACING))
			actor.sway_enabled = false
			group.members.append(actor.get_instance_id())

func advance(actor: Node2D, delta: float) -> bool:
	if not actor.has_meta("formation"): return false
	for group in groups:
		if group.id != actor.get_meta("formation"): continue
		actor.previous_position = actor.position
		if game.gravity_is_active() or group.get("stunned",false): return true
		var index: int = group.members.find(actor.get_instance_id())
		if index<0: break
		var distance := move_toward(float(actor.get_meta("trail_distance",index*SPACING)),index*SPACING,90.0*delta)
		actor.set_meta("trail_distance",distance)
		var target := point_on_trail(group,distance)
		# A damped velocity follower eases acceleration, braking and hairpins.
		# Integrating the response avoids a frame-dependent move_toward stop.
		var before: Vector2 = actor.velocity
		var speed := DIVE_SPEED if group.age>=group.departure else FOLLOW_SPEED
		var previous_target: Vector2 = actor.get_meta("trail_target",target)
		actor.set_meta("trail_target",target)
		# Both positions represent the middle of this interval, so changing
		# tick rates cannot lead the follower farther ahead into a bend.
		var separation: Vector2 = previous_target.lerp(target,0.5)-(actor.position+before*delta*0.5)
		var desired := (separation*10.0).limit_length(speed)
		var blend := 1.0-exp(-FOLLOW_RESPONSE*delta)
		var response: Vector2 = (desired-before).limit_length(FOLLOW_ACCELERATION*delta/maxf(blend,0.00001))
		var eased_target: Vector2 = before+response
		actor.position += eased_target*delta-response*blend/FOLLOW_RESPONSE
		actor.velocity = before+response*blend
		actor.track_formation_maneuver(delta,before,actor.velocity)
		actor.set_meta("formation_committed",group.age>=group.departure-DIVE_WARNING_SECONDS)
		actor.set_meta("formation_departing",group.age>=group.departure)
		actor.formation_feint = feint_signal(group) if index == 0 and actor.visual_variant == actor.FORMATION_LEAD_VARIANT else 0.0
		actor.set_formation_depth(depth_for(group,distance),delta)
		actor.age += delta
		actor.queue_redraw()
		return true
	actor.remove_meta("formation")
	actor.remove_meta("formation_departing")
	actor.remove_meta("formation_committed")
	actor.remove_meta("trail_target")
	actor.formation_feint = 0.0
	actor.reset_escape_plan()
	actor.set_formation_depth(0.0,delta)
	return false

## Preview the existing shallow feint. Keep the lead marker quiet through the
## final committed dive, where the escape sparks own the warning.
func feint_signal(group: Dictionary) -> float:
	if group.age >= group.departure - DIVE_WARNING_SECONDS:
		return 0.0
	var route_time: float = group.age - ENTRY_TIME
	var lap := floori(maxf(0.0, route_time) / PERIOD)
	var lap_age := route_time - lap * PERIOD
	if posmod(int(group.seed) + lap, 2) == 0:
		return smoothstep(-0.55, -0.15, lap_age) * (1.0 - smoothstep(0.18, 0.68, lap_age))
	return smoothstep(PERIOD - 0.55, PERIOD - 0.15, lap_age)

## Altitude is presentation only. Members meet the same rise/dip in sequence,
## while every collision continues to use their unscaled 2D hull position.
func depth_for(group: Dictionary, distance: float) -> float:
	if int(group.seed)%3==2: return 0.0
	var route_age: float = group.age-ENTRY_TIME-distance/310.0
	var entry := smoothstep(0.0,2.0,route_age)
	var descent := 1.0-smoothstep(group.departure,group.departure+DIVE_TIME,group.age)
	return sin(route_age/PERIOD*TAU*0.70+float(group.seed)*PI)*0.94*entry*descent
