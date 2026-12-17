extends SceneTree
const Deflection = preload("res://scripts/shield_deflection.gd")
const SHIELD_RADIUS := 56.4
var failures := 0
var checks := 0

class Actor extends Node2D:
	var velocity := Vector2.ZERO
	func collision_radius() -> float: return 20.0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok: failures += 1

func path(hz: float, rock: bool, initial_position: Vector2, initial_velocity: Vector2, seconds: float = 2.0) -> Dictionary:
	var actor := Actor.new()
	actor.position = initial_position
	actor.velocity = initial_velocity
	var max_turn := 0.0
	var max_change := 0.0
	var position_unchanged := true
	var constant_speed := true
	var minimum_distance := actor.position.length()
	var stop_speed := initial_velocity.length()
	var max_line_error := 0.0
	var first_return := -1.0
	for index in range(roundi(seconds * hz)):
		var previous_velocity: Vector2 = actor.velocity
		var previous_position: Vector2 = actor.position
		Deflection.steer(actor, Vector2.ZERO, SHIELD_RADIUS, 1.0 / hz, rock)
		position_unchanged = position_unchanged and actor.position == previous_position
		max_change = maxf(max_change, actor.velocity.distance_to(previous_velocity))
		if actor.velocity.length() > 0.1 and previous_velocity.length() > 0.1:
			max_turn = maxf(max_turn, absf(previous_velocity.angle_to(actor.velocity)))
		constant_speed = constant_speed and absf(actor.velocity.length() - initial_velocity.length()) < 0.01
		stop_speed = minf(stop_speed, actor.velocity.length())
		if actor.velocity.dot(initial_velocity) < 0.0 and first_return < 0.0:
			first_return = float(index) / hz
		actor.position += actor.velocity / hz
		minimum_distance = minf(minimum_distance, actor.position.length())
		max_line_error = maxf(max_line_error, absf((actor.position - initial_position).cross(initial_velocity.normalized())))
	var result := {"position": actor.position, "velocity": actor.velocity, "max_turn": max_turn, "max_change": max_change, "untouched": position_unchanged, "speed": constant_speed, "minimum": minimum_distance, "stop_speed": stop_speed, "line_error": max_line_error, "first_return": first_return}
	actor.free()
	return result

func run() -> void:
	for hz in [30.0, 60.0, 120.0]:
		var bullet := path(hz, false, Vector2(0,-270), Vector2(0,240))
		check(bullet.untouched and bullet.speed, "%.0f Hz bullets preserve speed and the helper never changes position" % hz)
		check(bullet.max_turn <= Deflection.MAX_TURN_RATE / hz + 0.0001, "%.0f Hz bullet direction changes remain bounded by the continuous turn rate" % hz)
		check(bullet.minimum > SHIELD_RADIUS and absf(bullet.position.x) > 80.0, "%.0f Hz centered bullets bend visibly around the shield" % hz)
		var centered := path(hz, true, Vector2(0,-270), Vector2(0,200))
		check(centered.untouched and centered.line_error < 0.001 and centered.velocity.y < -199.0, "%.0f Hz centered rocks return along their incoming line" % hz)
		check(centered.stop_speed < 200.0 * PI / Deflection.RETURN_SECONDS / hz and centered.max_change < 200.0 * PI / Deflection.RETURN_SECONDS / hz + 0.1, "%.0f Hz centered rocks visibly brake through zero with bounded acceleration" % hz)
		check(centered.first_return > 0.6 and centered.minimum > SHIELD_RADIUS + 20.0, "%.0f Hz rock returns after a sustained catch outside the hull" % hz)
		var glancing := path(hz, true, Vector2(112,-270), Vector2(0,200))
		check(glancing.speed and glancing.max_turn <= Deflection.MAX_TURN_RATE / hz + 0.0001 and glancing.position.x > 112.0, "%.0f Hz glancing rocks curve at constant speed without a direction flip" % hz)
	for rock in [false, true]:
		var low := path(30.0, rock, Vector2(0,-270), Vector2(0,240))
		var high := path(120.0, rock, Vector2(0,-270), Vector2(0,240))
		check(low.position.distance_to(high.position) < 12.0 and low.velocity.distance_to(high.velocity) < 15.0, "30/120 Hz trajectories agree for " + ("centered rocks" if rock else "bullets"))
	var fast_rock := path(30.0, true, Vector2(0,-360), Vector2(0,550))
	check(fast_rock.minimum > SHIELD_RADIUS and fast_rock.velocity.y < -549.0 and fast_rock.line_error < 0.001, "a 550 px/s rock at 30 Hz starts braking before contact and completes its centered return")
	var fast_glance := path(30.0, true, Vector2(112,-360), Vector2(0,550))
	check(fast_glance.speed and fast_glance.max_turn <= Deflection.MAX_TURN_RATE / 30.0 + 0.0001, "fast glancing rocks retain speed and bounded curvature")
	var inside_bullet := Actor.new()
	inside_bullet.position = Vector2(0,-5)
	inside_bullet.velocity = Vector2(0,240)
	var incoming := inside_bullet.velocity
	Deflection.steer(inside_bullet, Vector2.ZERO, SHIELD_RADIUS, 1.0/30.0, false)
	check(inside_bullet.position == Vector2(0,-5) and absf(incoming.angle_to(inside_bullet.velocity)) <= Deflection.MAX_TURN_RATE / 30.0 + 0.0001, "a bullet already inside the shield begins a gradual turn without a position repair")
	var previous := inside_bullet.velocity
	Deflection.steer(inside_bullet, Vector2(80,0), SHIELD_RADIUS, 1.0/30.0, false)
	check(inside_bullet.position == Vector2(0,-5) and absf(previous.angle_to(inside_bullet.velocity)) <= Deflection.MAX_TURN_RATE / 30.0 + 0.0001, "moving the shield into a projectile keeps momentum continuous")
	inside_bullet.free()
	var inside := Actor.new()
	inside.position = Vector2(0,-5)
	inside.velocity = Vector2(0,200)
	Deflection.steer(inside, Vector2.ZERO, SHIELD_RADIUS, 1.0/60.0, true)
	var frozen_velocity := inside.velocity
	var frozen_state: Dictionary = inside.get_meta(Deflection.STATE).duplicate(true)
	Deflection.steer(inside, Vector2(80,0), SHIELD_RADIUS, 0.0, true)
	check(inside.position == Vector2(0,-5) and inside.velocity == frozen_velocity and inside.get_meta(Deflection.STATE) == frozen_state, "inside-spawn recovery never teleports and a paused shield freezes velocity and catch state")
	inside.free()
	var released := Actor.new()
	released.position = Vector2(0,-100)
	released.velocity = Vector2(0,200)
	Deflection.steer(released, Vector2.ZERO, SHIELD_RADIUS, 0.2, true)
	var released_velocity := released.velocity
	var inactive := not Deflection.steer(released, Vector2(1000,0), SHIELD_RADIUS, 1.0/60.0, true)
	for index in range(60):
		Deflection.steer(released, Vector2(1000,0), SHIELD_RADIUS, 1.0/60.0, true)
	check(inactive and not released.has_meta(Deflection.STATE) and released.position == Vector2(0,-100) and released.velocity == released_velocity, "moving the shield out of reach releases a braking rock with its current momentum")
	released.free()
	await integration_checks()
	print("SHIELD DEFLECTION: %d passed; %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)

func integration_checks() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/nov29-shield-integration-record.cfg")
	var game: Node2D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.start_run()
	game.combat.shield_time = 10.0
	var rock: Node2D = game.spawn_asteroid(game.ship.position+Vector2(0,-110),Vector2(0,200),20)
	var start: Vector2 = rock.position
	game.update_asteroids(1.0/60.0)
	check(rock.has_meta(Deflection.STATE) and rock.position.distance_to(start)<=200.0/60.0+0.01,"actual rock update brakes before movement without a boundary teleport")
	game.pause_run()
	var paused_position: Vector2 = rock.position
	var paused_velocity: Vector2 = rock.velocity
	var paused_state: Dictionary = rock.get_meta(Deflection.STATE).duplicate(true)
	game._physics_process(1.0)
	check(rock.position==paused_position and rock.velocity==paused_velocity and rock.get_meta(Deflection.STATE)==paused_state,"paused gameplay freezes the live shield catch")
	game.state = game.State.PLAYING
	game.combat.shield_time = 0.0
	game.update_asteroids(1.0/60.0)
	check(not rock.has_meta(Deflection.STATE) and rock.velocity==paused_velocity,"shield expiry discards a rock catch and releases its current momentum")
	game.combat.shield_time = 10.0
	game.spawn_hostile_shot(game.ship.position+Vector2(0,-140),Vector2(0,240))
	var bullet: Node2D = game.projectiles.back()
	start = bullet.position
	game.update_projectiles(1.0/60.0)
	check(bullet.has_meta(Deflection.STATE) and bullet.position.distance_to(start)<=4.01,"actual bullet update follows its new curved sweep without teleporting")
	var bullet_velocity: Vector2 = bullet.velocity
	game.combat.shield_time = 0.0
	game.update_projectiles(1.0/60.0)
	check(not bullet.has_meta(Deflection.STATE) and bullet.velocity.is_equal_approx(bullet_velocity),"shield expiry clears bullet steering without restoring old velocity")
	game.free()
	await process_frame
