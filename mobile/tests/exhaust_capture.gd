extends SceneTree
## Exhaust stays attached to transformed nozzles and ends on the near horizon.
const EngineBurn = preload("res://scripts/engine_burn.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error(label)

func endpoint(trace: Dictionary) -> Vector2:
	var point: Vector4 = trace.points[-1]
	return Vector2(point.x, point.y)

func remains_outside(trace: Dictionary, nozzle: Vector2, center: Vector2, radius: float) -> bool:
	var previous := nozzle
	for index in range(1, trace.points.size()):
		var point: Vector4 = trace.points[index]
		var current := nozzle + Vector2(point.x, point.y)
		var closest := Geometry2D.get_closest_point_to_segment(center, previous, current)
		if closest.distance_to(center) < radius - 0.001:
			return false
		previous = current
	return true

func field(game: Node2D, at: Vector2) -> Node2D:
	var well: Node2D = game.Boss.new()
	well.game = game
	well.kind = "black"
	well.lingering = true
	well.phase = "active"
	well.well_position = at
	well.well_duration = 8.0
	game.add_child(well)
	game.lingering_wells.append(well)
	return well

func run() -> void:
	if not OS.get_environment("ALIEN_SAVE_PATH").ends_with("exhaust-record.cfg"):
		push_error("Use a disposable ALIEN_SAVE_PATH ending in exhaust-record.cfg")
		quit(1)
		return
	check(is_equal_approx(EngineBurn.horizon_entry(Vector2.ZERO, Vector2(0, 200), Vector2(0, 100), 30.0), 0.35), "a crossing segment stops at the near surface, not the far exit")
	check(EngineBurn.horizon_entry(Vector2(0, 90), Vector2(0, 200), Vector2(0, 100), 30.0) == 0.0, "a nozzle inside a horizon has no outward exhaust")
	check(is_inf(EngineBurn.horizon_entry(Vector2.ZERO, Vector2(0, 60), Vector2(0, 100), 30.0)), "a short segment does not snap forward to a distant hole")
	check(is_inf(EngineBurn.horizon_entry(Vector2(0, 150), Vector2(0, 250), Vector2(0, 100), 30.0)), "a hole behind the segment does not capture its far side")
	check(is_inf(EngineBurn.horizon_entry(Vector2.ZERO, Vector2(0, 200), Vector2(40, 100), 30.0)), "a segment missing the horizon is unchanged")
	check(is_equal_approx(EngineBurn.horizon_entry(Vector2.ZERO, Vector2(0, 200), Vector2(30, 100), 30.0), 0.5), "a tangent reaches the surface without crossing it")
	check(is_inf(EngineBurn.horizon_entry(Vector2.ZERO, Vector2.ZERO, Vector2(0, 100), 30.0)), "stationary points outside a hole do not produce a false intercept")

	var burn := EngineBurn.new()
	root.add_child(burn)
	var straight: Dictionary = burn.trace_plume(Vector2.ZERO, 279.0)
	check(not straight.absorbed and endpoint(straight).is_equal_approx(Vector2(0, 279)), "without gravity the plume follows the physical engine axis")
	burn.black_horizons = PackedVector3Array([Vector3(0, 190, 30), Vector3(0, 90, 20)])
	var intercepted: Dictionary = burn.trace_plume(Vector2.ZERO, 279.0)
	check(intercepted.absorbed and endpoint(intercepted).is_equal_approx(Vector2(0, 70)), "the first horizon wins even when listed after the farther hole")
	burn.black_horizons.reverse()
	check(endpoint(burn.trace_plume(Vector2.ZERO, 279.0)).is_equal_approx(endpoint(intercepted)), "capture is independent of black-hole enumeration order")
	burn.black_horizons = PackedVector3Array([Vector3(0, 5, 20)])
	var inside: Dictionary = burn.trace_plume(Vector2.ZERO, 279.0)
	check(inside.absorbed and is_zero_approx(inside.length) and endpoint(inside) == Vector2.ZERO, "an engulfed nozzle produces a zero-length captured plume")

	burn.has_gravity_center = true
	burn.gravity_tail_strength = 1.0
	for center in [Vector2(45, 100), Vector2(-75, 105), Vector2(0, 110)]:
		burn.gravity_center = center
		burn.black_horizons = PackedVector3Array([Vector3(center.x, center.y, 25.0)])
		var trace: Dictionary = burn.trace_plume(Vector2.ZERO, 279.0)
		check(trace.absorbed and absf(endpoint(trace).distance_to(center) - 25.0) < 0.001, "exhaust converges to the horizon at local bearing %s" % center)
		check(remains_outside(trace, Vector2.ZERO, center, 25.0), "the whole curved stream remains outside the horizon at %s" % center)
		check(trace.points.size() <= EngineBurn.PATH_SEGMENTS + 1 and trace.length < 279.0, "capture at %s stops the bounded stream before its natural endpoint" % center)

	var nozzle := Vector2(17, -8)
	burn.gravity_center = Vector2(45, 100)
	burn.black_horizons = PackedVector3Array([Vector3(45, 100, 25)])
	var reference: Dictionary = burn.trace_plume(Vector2.ZERO, 279.0)
	burn.gravity_center += nozzle
	burn.black_horizons = PackedVector3Array([Vector3(45 + nozzle.x, 100 + nozzle.y, 25)])
	var translated: Dictionary = burn.trace_plume(nozzle, 279.0)
	check(endpoint(translated).is_equal_approx(endpoint(reference)) and is_equal_approx(translated.length, reference.length), "moving a nozzle and hole together preserves their relative curved plume")
	burn.free()

	root.size = Vector2i(540, 960)
	var game: Node2D = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	game.start_run()
	game.position = Vector2(16, 25)
	game.scale = Vector2.ONE * 0.82
	game.rotation = 0.2
	game.ship.position = Vector2(270, 600)
	game.ship.rotation = -0.73
	game.ship.scale = Vector2.ONE * 1.6
	var engine: Node2D = game.ship.engine_burn
	var target := Vector2(55, 125)
	var well := field(game, game.to_local(engine.to_global(target)))
	# Merging holes have a physical radius different from 31 * their mass scale.
	game.gravity_fields.coalescence_radii[well.get_instance_id()] = 45.5
	engine.set_load(1.0)
	engine.advance(1.0)
	check(engine.has_gravity_center and engine.gravity_center.is_equal_approx(target), "a rotated and scaled ship resolves the live hole in engine coordinates")
	check(engine.black_horizons.size() == 1 and is_equal_approx(engine.black_horizons[0].z, 45.5 / 1.6), "exhaust uses the live physical core radius, including coalescence and actor scale")
	var all_attached := true
	var all_captured := true
	for index in range(engine.jets.size()):
		var jet: ColorRect = engine.jets[index]
		var nozzle_pixel: Vector2 = jet.material.get_shader_parameter("nozzle_pixel")
		all_attached = all_attached and (jet.position + nozzle_pixel).is_equal_approx(engine.nozzle_positions[index])
		var trace: Dictionary = engine.jet_paths[index]
		var world_end: Vector2 = engine.to_global(engine.nozzle_positions[index] + endpoint(trace))
		var world_horizon: Vector2 = game.to_global(well.well_position)
		all_captured = all_captured and trace.absorbed and absf(world_end.distance_to(world_horizon) - 45.5 * 0.82) < 0.01
	check(all_attached, "curved jet bounds keep every rendered nozzle attached to the ship")
	check(all_captured, "every transformed jet ends on the real world-space near horizon")
	var count_before := get_node_count()
	for tick in range(120):
		engine.advance(1.0 / 60.0)
	check(get_node_count() == count_before, "continuous bending reuses the same drawing nodes")
	well.well_position += Vector2(2000, 2000)
	engine.advance(2.0)
	check(engine.black_horizons.is_empty() and engine.gravity_tail_strength < 0.001 and engine.jet_paths[0].is_empty(), "escaping restores the normal straight plume and releases horizon clipping")
	game.lingering_wells.erase(well)
	well.queue_free()
	engine.advance(0.0)
	check(not engine.has_gravity_center and not engine.jets[0].material.get_shader_parameter("curved_plume"), "a vanished field leaves no lingering bend or invisible exhaust")
	game.free()
	await process_frame
	print("EXHAUST CAPTURE: %d passed; %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)
