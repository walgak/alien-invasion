extends SceneTree
## Routes input through Godot's GUI and input pipeline, rather than calling handlers.

var failures := 0
var game: Node2D

## SceneTree test entry point; defer setup until the root viewport is ready.
func _initialize() -> void:
	call_deferred("run_checks")

## Record a readable assertion without aborting the remaining checks, so one run reports all failures.
func check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		push_error("FAIL: " + description)
		failures += 1

## Send real mouse press/release events through Godot's input routing, yielding frames for GUI handling.
func click(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	Input.parse_input_event(move)
	await process_frame
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame

func touch(id: int, at: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = at
	event.pressed = pressed
	event.canceled = canceled
	Input.parse_input_event(event)
	await process_frame

func drag(id: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = at
	Input.parse_input_event(event)
	await process_frame

func check_two_axis_flight() -> void:
	game.wing_fraction = 0.25
	game.update_layout()
	game.start_run()
	var bounds: Rect2 = game.flight_bounds()
	var start: Vector2 = game.view_size * Vector2(0.36, 0.82)
	var from: Vector2 = game.ship.position
	await touch(1, start, true)
	check(game.combat.finger == 1 and game.ship.target_position == from, "a lower-band touch acquires steering without snapping the hull")
	game.camera_left += game.view_size.x * 0.08
	game.update_flight_camera(0.0)
	await drag(1, start)
	check(game.ship.target_position.is_equal_approx(from), "camera pan alone cannot steer the ship")
	var offset: Vector2 = game.view_size * Vector2(0.23, -0.18)
	await drag(1, start + offset)
	check(game.ship.target_position.is_equal_approx(from + offset), "drag translates both axes by the screen displacement")
	game._physics_process(0.1)
	check(is_equal_approx(game.ship.position.distance_to(from), game.Ship.SPEED * 0.1), "diagonal flight shares the 640 px/s cap")
	game.combat.add_gravity_charge(10.0)
	game.combat.arm_gravity()
	var aim: Vector2 = game.view_size * Vector2(0.32, 0.27)
	var aim_world: Vector2 = game.screen_to_world(aim)
	await touch(2, aim, true)
	game.camera_left += game.view_size.x * 0.08
	game.update_flight_camera(0.0)
	await touch(2, aim, false)
	check(game.combat.finger == 1 and game.combat.pending_gravity_target.is_equal_approx(aim_world), "a second finger keeps its original world aim through a pan while steering continues")
	var before_release: Vector2 = game.ship.position
	await touch(1, start + offset, false)
	check(game.combat.finger == -1 and game.ship.target_position == before_release and game.combat.pending_gravity_time >= 0.0, "release cancels movement on both axes without canceling the queued well")
	game.combat.cancel()
	game.ship.target_position = Vector2(bounds.end.x + 100.0, bounds.position.y - 100.0)
	game.ship.move_flight(2.0, Vector2.ZERO, bounds)
	check(game.ship.position.is_equal_approx(Vector2(bounds.end.x, bounds.position.y)), "manual motion stops at the wing and upper flight bounds")
	game.ship.target_position = bounds.end + Vector2(0.0, 100.0)
	game.ship.move_flight(2.0, Vector2.ZERO, bounds)
	check(game.ship.position.is_equal_approx(bounds.end), "manual motion stops at the existing cruise floor")
	var hover := Vector2(game.cruise_position().x, bounds.get_center().y)
	game.ship.reset_ship(hover)
	game.request_cruise_return()
	game._physics_process(0.05)
	check(game.ship.position.is_equal_approx(hover) and not game.returning_to_cruise, "gravity release retains a legal hover altitude")
	var outside := Vector2(hover.x, bounds.position.y - 62.0)
	game.ship.reset_ship(outside)
	game.request_cruise_return()
	game._physics_process(0.1)
	check(is_equal_approx(game.ship.position.distance_to(outside), 26.0), "gravity recovery enters the flight band at bounded speed without snapping")
	for frame in range(2):
		game._physics_process(0.1)
	check(game.ship.position.is_equal_approx(Vector2(hover.x, bounds.position.y)) and not game.returning_to_cruise, "recovery settles on the nearest legal boundary")

func check_touch_intent() -> void:
	game.start_run()
	var at := Vector2(game.view_size.x * 0.34, game.flight_bounds().position.y + 60.0)
	var enemy: Node2D = game.spawn_enemy(game.screen_to_world(at), Vector2.ZERO)
	var near := at + Vector2(29.0, 0.0)
	await touch(1, near, true)
	check(game.combat.finger == 1 and game.combat.firing(), "empty steering space near an alien immediately fires the primary")
	await touch(1, near, false)

	var origin: Vector2 = game.ship.position
	var swipe := Vector2(17.0, -5.0)
	await touch(1, at, true)
	var other := at + Vector2(90.0, 0.0)
	await touch(2, other, true)
	await drag(2, other + Vector2(30.0, 0.0))
	check(game.combat.finger == -1 and game.combat.owns_pointer(1), "an overlapping aim preserves the first finger's claim to steering")
	await touch(2, other + Vector2(30.0, 0.0), false)
	await drag(1, at + swipe)
	check(game.combat.firing() and game.combat.finger == 1 and game.ship.target_position.is_equal_approx(origin + swipe),
		"a small drag on an alien starts steering with the full displacement")
	await touch(1, at + swipe, false)
	check(game.combat.missiles == 30 and game.projectiles.is_empty(), "releasing an overlapping drag spends no cannon")

	await touch(1, at, true)
	game.combat.step(game.combat.CANNON_TAP_SECONDS + 0.01)
	check(game.combat.finger == 1 and game.combat.firing(), "holding directly on an alien commits to primary fire")
	await touch(1, at, false)
	check(game.combat.missiles == 30, "releasing a held steering touch on an alien spends no cannon")

	await touch(1, at, true)
	game.combat.step(0.08)
	await touch(1, at + Vector2(3.0, 2.0), false)
	check(game.combat.missiles == 29 and game.projectiles.size() == 1 and game.projectiles[0].homing_target == enemy,
		"a deliberate tap on a lower alien spends one cannon and tolerates small finger drift")

	game.combat.rocket_cooldown = 0.0
	await touch(1, other, true)
	await touch(2, at, true)
	await touch(2, at, false)
	check(game.combat.finger == 1 and game.combat.missiles == 28, "a second finger can target a lower alien without interrupting steering")
	await touch(1, other, false)
	game.combat.rocket_cooldown = 0.0
	await touch(1, at, true)
	await touch(1, at, false, true)
	check(not game.combat.owns_pointer(1) and game.combat.missiles == 28, "a canceled ambiguous touch releases its claim without spending a cannon")
	var upper := Vector2(at.x, game.view_size.y * 0.3)
	game.spawn_enemy(game.screen_to_world(upper), Vector2.ZERO)
	await touch(1, upper, true)
	await drag(1, upper + Vector2(0.0, 35.0))
	await drag(1, at)
	check(game.combat.finger == 1 and game.combat.missiles == 28, "sliding into the flight area re-grips without selecting a new cannon target")
	await touch(1, at, false)

func check_regrip() -> void:
	game.start_run()
	var at := Vector2(game.view_size.x * 0.34, game.flight_bounds().position.y + 60.0)
	game.spawn_enemy(game.screen_to_world(at), Vector2.ZERO)
	game.pause_run()
	game.resume_run(true)
	check(game.resume_ready_time > 0.0, "resume prepares a brief re-grip window")
	await touch(1, at, true)
	check(game.combat.finger == 1 and not game.combat.firing(), "the first lower touch can re-grip over a target while weapons wait")
	await touch(2, at, true)
	await touch(2, at, false)
	check(game.combat.missiles == 30 and game.projectiles.is_empty(), "touches during Ready cannot spend a cannon")
	var elapsed: float = game.elapsed
	game._physics_process(1.0)
	check(game.elapsed == elapsed, "Ready holds all live encounter timers while a touch re-grips")
	game._process(1.0)
	check(game.resume_ready_time <= 0.0 and game.combat.firing(), "the held finger can fire as soon as Ready expires")
	await touch(1, at, false)

## Run deterministic regression checks with a disposable save file; failures produce a nonzero exit status.
func run_checks() -> void:
	root.size = Vector2i(540, 960)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.sound.enabled = false
	game.set_physics_process(false)
	game.set_process(false)
	await process_frame
	await click(game.interface.frontend.buttons[0].get_global_rect().get_center())
	check(game.state == game.State.TRANSITION,"Home input starts the transition")
	game._process(0.81)
	check(game.state == game.State.PLAYING and game.encounter == "endless", "the launch button starts endless flight")
	await click(game.interface.pause_button.get_global_rect().get_center())
	check(game.state == game.State.PAUSED, "the pause button intercepts a gameplay click")
	await click(Vector2(80,720))
	check(game.state == game.State.PLAYING, "tapping outside the pause icons resumes flight")
	game._process(game.RESUME_READY_SECONDS + 0.01)
	game.begin_boss("white")
	game.boss.begin_special()
	game.boss.step(1.3)
	await click(Vector2(220, 820))
	check(is_equal_approx(game.boss.neutralise_time, game.boss.TAP_NEUTRALISE_SECONDS), "one routed mouse click opens one full neutralise window")
	game.boss.neutralise_time = 0
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = Vector2(220, 820)
		touch.pressed = down
		Input.parse_input_event(touch)
		await process_frame
	check(is_equal_approx(game.boss.neutralise_time, game.boss.TAP_NEUTRALISE_SECONDS), "one routed touch opens one full neutralise window")
	# A burst of taps must leave no captured finger behind. This guards against
	# the intermittent dead-touch state previously caused by duplicate releases.
	for index in range(20):
		var press := InputEventScreenTouch.new()
		press.index = index % 2
		press.position = Vector2(180 + index % 3 * 40, 820)
		press.pressed = true
		game._unhandled_input(press)
		var release := InputEventScreenTouch.new()
		release.index = press.index
		release.position = press.position
		release.pressed = false
		game._input(release)
	check(game.combat.finger == -1 and game.pointer_id == -1, "rapid touch bursts always release the captured pointer")
	await check_two_axis_flight()
	await check_touch_intent()
	await check_regrip()
	game.free()
	await process_frame
	print("INPUT FLOW: %d failures" % failures)
	quit(0 if failures == 0 else 1)
