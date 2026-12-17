extends RefCounted
## Finite authored encounters. A skill goal rewards technique without rejecting
## another valid solution; completion always waits for attacks and their visuals.
const Catalog = preload("res://scripts/mission_catalog.gd")
var MISSIONS: Array = Catalog.entries()
var game: Node2D
var active := false
var index := -1
var clock := 0.0
var cursor := 0
var boss_started := false
var completing := false
var cushion_age := 0.0
var kills := 0
var escaped := false
var skill_counts: Dictionary = {}
var starting_missiles := 0
var result := ""
var won := false
var schedule: Array = []
var supply_clock := 24.0
var shield_supply_clock := 32.0

func begin(id: int) -> void:
	index = clampi(id,0,MISSIONS.size()-1)
	active = true
	clock = 0.0
	cursor = 0
	completing = false
	cushion_age = 0.0
	boss_started = false
	kills = 0
	escaped = false
	skill_counts.clear()
	result = ""
	won = false
	var entry: Dictionary = MISSIONS[index]
	game.encounter = "mission"
	game.run_difficulty = game.progress.difficulty_for("mission")
	schedule = entry.events.duplicate(true)
	for event in schedule:
		if event.kind in ["enemy","rock","comet"] and event.y<0.0:
			event.at /= game.challenge_scale("aliens" if event.kind=="enemy" else "rocks")
	schedule.sort_custom(func(a,b): return a.at<b.at)
	supply_clock = 24.0/game.challenge_scale("drops")
	shield_supply_clock = 32.0/game.challenge_scale("shield")
	game.weapons.level = entry.guns
	game.ship.weapon_level = entry.guns
	game.combat.missiles = entry.missiles
	starting_missiles = entry.missiles
	game.combat.laser_stock = entry.get("laser",0)
	game.combat.electron_stock = game.combat.STARTING_ELECTRON_SHOTS
	game.combat.gravity_charge = entry.get("gravity",0.0)
	game.interface.refresh()

func count_enemies() -> int:
	return MISSIONS[index].events.filter(func(event): return event.kind=="enemy").size()

func objective() -> String:
	if index < 0: return ""
	if escaped: return "A scout escaped · survive its shot to retry"
	var entry: Dictionary = MISSIONS[index]
	if count_enemies()>0 and kills>=count_enemies() and game.asteroids.any(func(rock): return rock.get_script()==game.Comet):
		return "%02d · %s\nTargets cleared · clear the remaining comets" % [index+1,entry.title]
	if completing: return "Encounter cleared · let the final effects settle"
	if entry.get("boss",false): return "%02d · %s\n%s" % [index+1,entry.title,entry.goal]
	if count_enemies()==0: return "%02d · %s\nReach clear space · %d hazards remaining" % [index+1,entry.title,game.asteroids.size()]
	return "%02d · %s   %d/%d\n%s" % [index+1,entry.title,kills,count_enemies(),entry.skill]

func skill_earned() -> bool:
	if index<0: return false
	var entry: Dictionary = MISSIONS[index]
	match entry.skill_key:
		"no_cannons": return game.combat.missiles>=starting_missiles
		"cannon_saved": return game.combat.missiles>0
		"no_rock_kills": return game.run_events.get("rock_destroyed",0)==0
		"no_comet_kills": return game.run_events.get("comet_destroyed",0)==0
		"no_hull_hits": return game.run_events.get("hull_hit",0)==0
		_: return skill_counts.get(entry.skill_key,0)>=entry.get("skill_target",1)

func enemy_defeated(enemy: Node2D, source: String) -> void:
	if not active: return
	if enemy.has_meta("mission_target"): kills += 1
	skill_counts[source+"_kill"] = int(skill_counts.get(source+"_kill",0))+1

func point(event: Dictionary) -> Vector2:
	var top: float = game.top_inset+145.0
	return Vector2(game.arena.x*event.x,lerpf(top,game.cruise_position().y,event.y))

## Align the longest actual face with its sentry using the current aspect and
## safe areas. Only its starting orientation is authored; all later contacts
## and laser pressure still use the ordinary polygon and momentum rules.
func orient_mirror(asteroid: Node2D, target: Vector2) -> void:
	var polygon: PackedVector2Array = asteroid.ore_profile.polygon
	var longest := Vector2.ZERO
	var midpoint := Vector2.ZERO
	for index in range(polygon.size()):
		var a: Vector2 = polygon[index]
		var b: Vector2 = polygon[(index+1)%polygon.size()]
		if (b-a).length_squared()>longest.length_squared():
			longest = b-a
			midpoint = (a+b)*0.5
	var normal := Vector2(longest.y,-longest.x).normalized()
	if normal.dot(midpoint)<0.0: normal = -normal
	var angle := 0.0
	for iteration in range(12):
		var reflected: Vector2 = (target-asteroid.position-midpoint.rotated(angle)).normalized()
		angle = (reflected-Vector2.UP).angle()-normal.angle()
	asteroid.rotation = angle

func spawn_event(event: Dictionary) -> void:
	match event.kind:
		"enemy":
			var alien: Node2D = game.spawn_enemy(point(event),Vector2(0,event.speed))
			alien.set_meta("mission_target",true)
			alien.can_shoot = event.shooter
			alien.sway_enabled = false
			alien.zigzag = false
			alien.shot_timer = 2.0/game.challenge_scale("shots")
			alien.authored_shot_interval = 3.2
			alien.set_palette(Color("ffb86a") if event.shooter else Color("baacf5"))
		"rock":
			var asteroid: Node2D = game.spawn_asteroid(point(event),Vector2(0,event.speed),event.radius)
			asteroid.set_meta("mission_rock",true)
			if event.has("profile_seed"):
				asteroid.visual_seed = int(event.profile_seed)
				asteroid.install_profile(asteroid.RockGeometry.outline(asteroid.radius,asteroid.visual_seed,false))
				asteroid.rotation = float(event.get("rotation",0.0))
				asteroid.spin = float(event.get("spin",0.0))
				if event.has("reflect_toward"): orient_mirror(asteroid,point(event.reflect_toward))
				asteroid.update_artwork()
		"comet":
			var comet: Node2D = game.spawn_comet(point(event),Vector2(0,event.speed),event.radius)
			if is_instance_valid(comet): comet.set_meta("mission_rock",true)
		"pickup": game.spawn_pickup(point(event),event.pickup,true)
		"boss":
			boss_started = true
			game.begin_boss(event.get("boss_kind","black"))

func threats_remaining() -> bool:
	return not game.enemies.is_empty() or is_instance_valid(game.boss) or game.projectiles.any(func(shot): return shot.hostile)

func step(delta: float) -> void:
	if not active or game.state != game.State.PLAYING: return
	clock += delta
	escaped = escaped or game.run_events.get("alien_escaped",0)>0
	var entry: Dictionary = MISSIONS[index]
	if not escaped:
		while cursor<schedule.size() and clock>=float(schedule[cursor].at):
			spawn_event(schedule[cursor])
			cursor += 1
	# Purpose-built puzzle equipment is guaranteed; additional support supplies
	# use the same difficulty axes as endless, with shields varying most.
	if not completing and not escaped:
		supply_clock -= delta
		shield_supply_clock -= delta
		if supply_clock<=0.0:
			game.spawn_pickup(Vector2(game.arena.x*0.36,game.top_inset+170),"life",true)
			supply_clock += 24.0/game.challenge_scale("drops")
		if shield_supply_clock<=0.0:
			game.spawn_pickup(Vector2(game.arena.x*0.64,game.top_inset+170),"shield",true)
			shield_supply_clock += 32.0/game.challenge_scale("shield")
	var fulfilled: bool = cursor==schedule.size() and not threats_remaining()
	if entry.get("boss",false): fulfilled = fulfilled and game.run_events.get("boss_destroyed",0)>0
	if count_enemies()==0: fulfilled = fulfilled and game.asteroids.is_empty()
	else: fulfilled = fulfilled and kills>=count_enemies()
	completing = fulfilled and not escaped
	# Failed interception objectives wait for remaining hazards and effects.
	if not completing and not escaped: return
	if threats_remaining() or not game.asteroids.is_empty() or game.presentation_effects_busy() or game.gravity_is_active():
		# Static puzzle rocks are scenery after all targets are cleared. Retire
		# them with the normal fragmentation effects, never delete them invisibly.
		if completing and not threats_remaining() and not game.gravity_is_active():
			for rock in game.asteroids.duplicate():
					if rock.velocity.length()<1.0 and rock.get_script()!=game.Comet:
						game.hit_asteroid(rock,rock.health,false)
		cushion_age = 0.0
		return
	cushion_age += delta
	if cushion_age < 3.0: return
	active = false
	won = not escaped
	if won:
		var clean: bool = game.run_events.get("hull_hit",0)==0
		var skill: bool = skill_earned()
		var earned := 1 | (2 if clean else 0) | (4 if skill else 0)
		var medal_key: String = entry.id+"@"+game.run_difficulty
		game.progress.mission_medals[medal_key] = int(game.progress.mission_medals.get(medal_key,0)) | earned
		game.progress.early_losses.mission = 0
		game.progress.unlocked_mission = maxi(game.progress.unlocked_mission,mini(MISSIONS.size()-1,index+1))
		result = "Encounter cleared"+(" · Hull intact" if clean else "")+("\nSkill goal achieved: "+entry.skill if skill else "\nReplay skill goal: "+entry.skill)
		game.progress.save()
	else:
		game.record_failure()
		result = "A scout got through. Retry the same formation and prioritise the lowest threat."
	game.pause_run()
	game.interface.frontend.open_page("mission_complete")
