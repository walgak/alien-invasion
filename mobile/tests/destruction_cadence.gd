extends SceneTree
## Cadence must affect how often the visual is sampled, never its event timing.
## Run with ALIEN_SAVE_PATH ending in destruction-cadence-record.cfg.
var game: Node2D
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func run() -> void:
	if not OS.get_environment("ALIEN_SAVE_PATH").ends_with("destruction-cadence-record.cfg"):
		quit(1)
		return
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.progress.vibration_enabled = false
	for kind in ["black", "white", "asteroid"]:
		for hz in [30, 60, 120, 144, 0]:
			exercise_cadence(kind, hz)
			await process_frame
	game.free()
	await process_frame
	print("DESTRUCTION CADENCE: %d passed; %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)

func exercise_cadence(kind: String, hz: int) -> void:
	game.start_run()
	game.begin_boss(kind)
	game.boss.phase = "firefight"
	game.gravity_fields.add_boss_collapse(game.boss)
	var effect: Node2D = game.gravity_fields.collapses.back()
	var label := kind + (" at %d Hz" % hz if hz > 0 else " at irregular fractional deltas")
	var elapsed := 0.0
	var ticks := 0
	var opened_at := -1.0
	var opening_tick := -1.0
	var end_tick := -1.0
	var all_render_updates := true
	var stable_geometry := true
	var mesh_id: int = effect.sheet.mesh.get_instance_id()
	var pause_frozen := true
	var source_hidden := true
	var tail_updates := 0
	var previous_time := 0.0

	# The variable cadence also crosses both event boundaries between renders.
	var fractional := [1.0 / 47.0, 1.0 / 143.0, 1.0 / 91.0, 1.0 / 59.0, 0.0047]
	while not effect.is_queued_for_deletion() and ticks < 500:
		var delta: float = 1.0 / float(hz) if hz > 0 else fractional[ticks % fractional.size()]
		elapsed += delta
		ticks += 1
		if opening_tick < 0.0 and elapsed + 0.00000001 >= effect.OPEN_TIME:
			opening_tick = elapsed
		if end_tick < 0.0 and elapsed + 0.00000001 >= effect.DURATION:
			end_tick = elapsed
		effect.step(delta)
		var rendered_time: float = effect.finish.get_shader_parameter("effect_time")
		all_render_updates = all_render_updates and rendered_time > previous_time
		stable_geometry = stable_geometry and effect.sheet.mesh.get_instance_id() == mesh_id
		if effect.age > 1.19 and not effect.is_queued_for_deletion():
			tail_updates += 1
		if effect.opened and opened_at < 0.0:
			opened_at = elapsed
		if elapsed >= effect.SOURCE_FADE_TIME:
			source_hidden = source_hidden and not effect.hull.visible
		previous_time = rendered_time
		var opacity: float = effect.finish.get_shader_parameter("opacity")
		effect.step(0.0)
		pause_frozen = pause_frozen and effect.finish.get_shader_parameter("effect_time") == rendered_time and effect.finish.get_shader_parameter("opacity") == opacity
	check(all_render_updates and stable_geometry, label + " advances every render using the same fractured geometry")
	check(tail_updates > 0, label + " continues continuous fragment motion through the final fade")
	check(pause_frozen, label + " freezes visual state for paused time")
	check(source_hidden, label + " removes the source hull after its 0.15-second fade")
	check(absf(opened_at - opening_tick) < 0.0000001, label + " opens on the first render crossing 0.65 seconds")
	check(effect.is_queued_for_deletion() and absf(elapsed - end_tick) < 0.0000001 and game.gravity_fields.collapses.is_empty(), label + " finishes on the first render crossing 1.45 seconds")
	var wells: Array = game.lingering_wells
	check(wells.is_empty() if kind == "asteroid" else (wells.size() == 1 and wells[0].well_duration == 8.0), label + " preserves the one-shot eight-second death-field rule")
