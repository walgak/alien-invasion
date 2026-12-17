extends Node2D
## Automatic point defence makes the existing gravity-fight protection visible.
## It redirects approaching rocks; it does not damage or consume ammunition.
var game: Node2D
var traces: Array[Dictionary] = []

func clear() -> void:
	traces.clear()
	queue_redraw()

func step(delta: float) -> void:
	for trace in traces.duplicate():
		trace.life -= delta
		if trace.life <= 0.0: traces.erase(trace)
	if not game.combat.gravity_blocks_control():
		queue_redraw()
		return
	for rock in game.asteroids:
		if game.electron_beam.stunned(rock) or rock.motion_phase != "flight": continue
		var offset: Vector2 = rock.position-game.ship.position
		var reach: float = game.combat.shield_radius()+rock.radius+110.0
		if offset.length()>reach or rock.velocity.dot(offset)>=0.0: continue
		var future: Vector2 = rock.position+rock.velocity*0.65
		if Geometry2D.get_closest_point_to_segment(game.ship.position,rock.position,future).distance_to(game.ship.position)>rock.radius+game.combat.shield_radius(): continue
		var muzzle: Vector2 = game.ship.muzzle_position(game.weapons.level,0,true)
		var route: Array[Vector2] = game.route_energy_link(muzzle,rock.position)
		if route.is_empty() or route.back().distance_to(rock.position)>1.0: continue
		var normal: Vector2 = offset.normalized()
		if normal == Vector2.ZERO: normal = Vector2.UP
		rock.velocity = rock.velocity.bounce(normal)
		rock.player_deflected = true
		rock.set_meta("redirect_source","gravity_spark")
		traces.append({"points":PackedVector2Array(route),"life":0.18})
		if traces.size()>8: traces.pop_front()
	queue_redraw()

func _draw() -> void:
	for trace in traces:
		var points: PackedVector2Array = trace.points
		var alpha: float = trace.life/0.18
		for index in range(0,points.size(),2):
			var from: Vector2 = points[index]
			var to: Vector2 = points[index+1]
			var side := (to-from).normalized().orthogonal()
			var bolt := PackedVector2Array([from,from.lerp(to,0.3)+side*4.0,from.lerp(to,0.65)-side*3.0,to])
			draw_polyline(bolt,Color(0.1,0.4,1,0.15*alpha),9.0,true)
			draw_polyline(bolt,Color(0.25,0.7,1,alpha),1.7,true)
