extends Node2D
## Bounded, iterative explosions. A chain never recurses through the scene tree
## or destroys its own newborn fragments before the player can see them.
const Comet = preload("res://scripts/comet.gd")
const Radiance = preload("res://scripts/radiance.gd")
const MAX_COMETS := 40
const MAX_BLASTS := 24
const BLASTS_PER_STEP := 4
const BLAST_LIFE := 0.65
const BOSS_DAMAGE := 18
var game: Node2D
var pending: Array[Dictionary] = []
var blasts: Array[Dictionary] = []
var serial := 0

func _init() -> void:
	z_index = 22

static func blast_radius(radius: float) -> float:
	return 70.0+radius*1.5

func clear() -> void:
	pending.clear()
	blasts.clear()
	queue_redraw()

func family() -> Dictionary:
	serial += 1
	return {"id":serial,"boss_hits":{}}

func protected_by_forge(rock: Node2D) -> bool:
	return is_instance_valid(game.boss) and game.boss.kind == "comet" and rock.position.distance_to(game.boss.body_position)+rock.radius < game.boss.shield_radius()

func destroy(rock: Node2D, split: bool, source: String) -> void:
	var at: Vector2 = rock.position
	game.remove_asteroid(rock,true)
	game.record_action("comet_destroyed")
	game.add_score(25)
	if not split and source != "electron":
		# Whole absorption is not a fracture and cannot explode through a horizon.
		return
	pending.append({"at":at,"radius":blast_radius(rock.radius),"nucleus":rock.radius,"family":rock.blast_family,"source":source})
	# Electron annihilates the entire original nucleus after its stun, just as
	# it does ore, but the volatile gas still detonates at that delayed instant.
	if not split or rock.radius < 26.0: return
	var child_radius := 31.0 if rock.radius >= 37.0 else 20.0
	var side: Vector2 = rock.velocity.normalized().orthogonal() if rock.velocity.length_squared()>1 else Vector2.RIGHT
	var parts: Array[Dictionary] = rock.fracture_parts(side)
	for direction in [-1.0,1.0]:
		var child: Node2D = game.spawn_comet(at+side*(rock.radius-child_radius)*0.65*direction,rock.velocity+side*62.0*direction,child_radius)
		if child == null: continue
		child.blast_family = rock.blast_family
		child.blast_immunity = 0.24
		child.player_deflected = rock.player_deflected
		child.spin = rock.spin+direction*0.65
		child.rotation = rock.rotation+direction*0.3
		child.inherit_fragment(parts[0 if direction < 0.0 else 1])
		child.set_meta("redirect_source",rock.get_meta("redirect_source","other"))

func resolve() -> void:
	if game.state != game.State.PLAYING:
		pending.clear()
		return
	# Snapshot the budget: a blast triggered here waits for the next physics
	# step. Broad showers still have a fixed upper bound on collision work.
	var count := mini(BLASTS_PER_STEP,pending.size())
	for _index in range(count):
		if pending.is_empty() or game.state != game.State.PLAYING: break
		var blast: Dictionary = pending.pop_front()
		blast.age = 0.0
		blasts.append(blast)
		if blasts.size()>MAX_BLASTS: blasts.pop_front()
		game.sound.play_effect("comet_blast")
		game.combat.vibrate("enemy")
		for enemy in game.enemies.duplicate():
			if game.target_is_exposed(enemy,"enemy") and enemy.position.distance_to(blast.at)<=blast.radius+game.Enemy.HIT_RADIUS:
				game.destroy_enemy(enemy,true,"comet")
		var boss: Node2D = game.boss
		if is_instance_valid(boss) and boss.phase != "arrival":
			if boss.kind == "comet":
				boss.take_comet_blast(blast.at,blast.nucleus,blast.family)
			elif game.target_position(boss,"boss").distance_to(blast.at)<=blast.radius+boss.hit_radius():
				boss.take_hit(BOSS_DAMAGE)
		for rock in game.asteroids.duplicate():
			if rock.position.distance_to(blast.at)>blast.radius+rock.radius: continue
			if rock is Comet and (rock.blast_immunity>0.0 or rock.blast_family == blast.family): continue
			if protected_by_forge(rock): continue
			game.hit_asteroid(rock,rock.health if rock is Comet else 4,true,"comet")
		if game.ship.position.distance_to(blast.at)<=blast.radius+game.Ship.HIT_RADIUS:
			game.damage_ship("A comet exploded beside your ship.", blast.at)
	if game.state != game.State.PLAYING: pending.clear()
	queue_redraw()

func advance_visuals(delta: float) -> void:
	for blast in blasts.duplicate():
		blast.age += delta
		if blast.age >= BLAST_LIFE: blasts.erase(blast)
	queue_redraw()

func busy() -> bool:
	return not pending.is_empty() or not blasts.is_empty()

func _draw() -> void:
	if blasts.is_empty(): return
	var light_strength := 0.5 if game.progress.reduced_effects else 1.0
	for blast in blasts:
		var t: float = clampf(blast.age/BLAST_LIFE,0,1)
		var at: Vector2 = blast.at
		var expansion: float = blast.radius*(1.0-pow(1.0-t,3.0))
		var fade := pow(1.0-t,1.5)
		draw_texture_rect(Radiance.texture(),Rect2(at-Vector2.ONE*blast.radius*1.3,Vector2.ONE*blast.radius*2.6),false,Color(0.18,0.72,1.0,fade*light_strength))
		draw_arc(at,expansion,0,TAU,48,Color(0.42,0.85,1.0,fade*0.66),2.0,true)
		draw_circle(at,blast.nucleus*(1.0-t)*0.7,Color(0.83,0.96,1.0,fade*light_strength))
		for index in range(12):
			var direction := Vector2.from_angle(index*TAU/12.0+float(blast.family.get("id",0))*1.7)
			var ray := direction*expansion*(0.66+0.25*sin(index*5.3))
			draw_line(at+ray*0.78,at+ray,Color(0.45,0.83,1.0,fade),1.6,true)
