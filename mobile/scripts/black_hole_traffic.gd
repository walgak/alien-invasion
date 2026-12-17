extends RefCounted
## Flight continues around a live black hole. Authored practice puzzles keep
## their scheduled targets, while boss milestones and endless flight get traffic.
const PlayerWell = preload("res://scripts/player_well.gd")
const MAX_ROCKS := 36
var game: Node2D
var alien_timer := 0.35
var rock_timer := 0.65
var was_active := false
var arrivals := 0

func clear() -> void:
	alien_timer = 0.35
	rock_timer = 0.65
	was_active = false
	arrivals = 0

func step(delta: float) -> void:
	var wells: Array = game.gravity_fields.active_wells().filter(func(well): return well.kind=="black")
	var allowed: bool = not game.tutorial.active and (not game.missions.active or game.missions.MISSIONS[game.missions.index].get("boss",false))
	if wells.is_empty() or not allowed:
		if was_active: clear()
		return
	was_active = true
	alien_timer -= delta
	rock_timer -= delta
	if alien_timer <= 0.0:
		alien_timer = game.rng.randf_range(1.5,2.7)/game.challenge_scale("aliens")
		for index in range(mini(2,game.MAX_ENEMIES-game.enemies.size())):
			var well: Node2D = wells[arrivals%wells.size()]
			var start := entrance(well.well_position)
			var alien: Node2D = game.spawn_enemy(start,(well.well_position-start).normalized()*game.rng.randf_range(95.0,145.0))
			alien.zigzag = false
			alien.sway_enabled = false
			alien.set_meta("gravity_arrival",true)
			alien.can_shoot = game.waves_spawned>1
			arrivals += 1
	if rock_timer <= 0.0:
		rock_timer = game.rng.randf_range(4.0,7.0)/game.challenge_scale("rocks")
		if game.asteroids.size() < MAX_ROCKS:
			var well: Node2D = wells[arrivals%wells.size()]
			var start := entrance(well.well_position)
			var radius: float = [20.0,31.0,43.0][arrivals%3]
			game.spawn_asteroid(start,(well.well_position-start).normalized()*game.rng.randf_range(145.0,205.0),radius)

func entrance(target: Vector2) -> Vector2:
	var side := arrivals%3
	var sector: Rect2 = game.boss_playfield()
	if side==0: return Vector2(game.rng.randf_range(sector.position.x+45.0,sector.end.x-45.0),-65)
	var y: float = clampf(target.y-120.0+game.rng.randf_range(-70,70),game.top_inset+100,game.arena.y*0.65)
	return Vector2(sector.position.x-65.0 if side==1 else sector.end.x+65.0,y)

## Boss fields also swallow their surroundings. Player wells already own
## alien motion and rock acceleration through the existing gravity controller.
func affect(actor: Node2D, previous: Vector2, delta: float) -> bool:
	if actor.has_meta("ambient_gravity_scale"):
		actor.scale = actor.get_meta("ambient_gravity_scale")
		actor.remove_meta("ambient_gravity_scale")
	if game.tutorial.active: return false
	var wells: Array = game.gravity_fields.active_wells().filter(func(well): return well.kind=="black" and not well is PlayerWell)
	if wells.is_empty(): return false
	var displacement := Vector2.ZERO
	for well: Node2D in wells:
		displacement += game.gravity_fields.force_from_well(well,actor.position)*3.0
	actor.position += displacement.limit_length(360.0)*delta
	for well: Node2D in wells:
		var horizon: float = game.gravity_fields.core_radius(well)
		var nearest := Geometry2D.get_closest_point_to_segment(well.well_position,previous,actor.position)
		if nearest.distance_to(well.well_position) <= horizon:
			if game.enemies.has(actor):
				game.missions.enemy_defeated(actor,"ambient_gravity")
				game.record_action("enemy_swallowed")
				game.remove_enemy(actor)
			else:
				game.record_action("rock_swallowed")
				game.remove_asteroid(actor)
			return true
		var remaining: float = actor.position.distance_to(well.well_position)-horizon
		if remaining < 65.0:
			if not actor.has_meta("ambient_gravity_scale"): actor.set_meta("ambient_gravity_scale",actor.scale)
			actor.scale *= clampf(remaining/65.0,0.06,1.0)
	return false
