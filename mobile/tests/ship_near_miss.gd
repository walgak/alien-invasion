extends SceneTree
## Core-miss detection and analytic cosmetic poses at several frame rates.
const Ship = preload("res://scripts/ship.gd")
var scene: Node2D
var ship: Node2D
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: "+label)
	else:
		failed += 1
		push_error("FAIL: "+label)

func fresh() -> void:
	ship.reset_ship(Vector2(270,650))

func threat_path(x: float, start_y: float = -100.0, end_y: float = 100.0) -> Array[Vector2]:
	return [ship.position+Vector2(x,start_y),ship.position+Vector2(x,end_y)]

func trigger(x: float = 30.0, radius: float = 0.0, core: float = 18.0) -> bool:
	var threat := Node2D.new()
	var result: bool = ship.consider_near_miss(threat,threat_path(x),radius,core)
	threat.free()
	return result

func advance_for(seconds: float, fps: float) -> void:
	var steps := int(round(seconds*fps))
	for step in range(steps): ship.update_damage_visual(1.0/fps)

func run() -> void:
	root.size = Vector2i(540,960)
	scene = Node2D.new()
	root.add_child(scene)
	ship = Ship.new()
	scene.add_child(ship)
	fresh()
	check(not trigger(12.0),"a swept core strike cannot become a cosmetic dodge")
	check(not trigger(90.0),"distant shots do not trigger a maneuver")
	check(trigger(),"a bullet crossing the wing but missing the core triggers a tilt")
	check(ship.dodge_turns == 0 and ship.dodge_strength == 0.0,"stationary pilot gets a restrained tilt")
	ship.update_damage_visual(0.24)
	check(absf(ship.dodge_bank) > 0.1 and absf(ship.dodge_bank) < 0.2,"stationary tilt is visible but subtle")
	fresh()
	ship.record_swipe(Vector2(180,0),1.5)
	trigger()
	check(ship.dodge_turns == 0,"long slow drag remains a tilt")
	fresh()
	ship.record_swipe(Vector2(5,0),0.001)
	trigger()
	check(ship.dodge_turns == 0,"tiny rapid finger jitter never triggers a full roll")
	fresh()
	ship.record_swipe(Vector2(90,0),0.08)
	trigger()
	check(ship.dodge_turns == 1,"a deliberate fast medium swipe earns one visual roll")
	fresh()
	ship.record_swipe(Vector2(220,0),0.10)
	trigger()
	check(ship.dodge_turns == 2,"a rapid long swipe plays two visual rolls")
	fresh()
	ship.record_swipe(Vector2(220,0),0.10)
	ship.update_damage_visual(0.3)
	trigger()
	check(ship.dodge_turns == 0,"old swipes cannot amplify a later stationary near miss")
	fresh()
	check(trigger(51.0,20.0,Ship.HIT_RADIUS),"asteroid perimeter grazing the wing triggers a visual dodge")
	fresh()
	check(not trigger(33.0,20.0,Ship.HIT_RADIUS),"asteroid core contact remains a hit")
	var source := Node2D.new()
	fresh()
	check(not ship.consider_near_miss(source,[ship.position+Vector2(35,-100),ship.position+Vector2(35,-50),ship.position+Vector2(35,50),ship.position+Vector2(35,100)]),"disconnected curved-path pairs do not invent contact across a gap")
	check(not ship.consider_near_miss(source,[ship.position+Vector2(30,-100),ship.position+Vector2(30,100),ship.position+Vector2(0,-100),ship.position+Vector2(0,100)]),"a later core-crossing segment vetoes an earlier wing graze")
	check(ship.consider_near_miss(source,threat_path(30)),"one threat can request its initial maneuver")
	ship.update_damage_visual(2.0)
	ship.update_damage_visual(1.0)
	check(not ship.consider_near_miss(source,threat_path(30)),"the same lingering hazard cannot restart its dodge")
	source.free()
	fresh()
	trigger()
	ship.update_damage_visual(0.48)
	check(not trigger(),"a second hazard respects the recovery cooldown")
	ship.update_damage_visual(0.29)
	check(trigger(),"a new hazard can animate after the bounded cooldown")
	var poses: Array[Transform2D] = []
	for fps in [30.0,60.0,120.0]:
		fresh()
		ship.rotation = 0.21
		ship.weapon_level = 4
		ship.target_x = 420.0
		ship.invulnerable = 0.25
		ship.record_swipe(Vector2(220,0),0.10)
		trigger()
		var transform: Transform2D = ship.transform
		var muzzle: Vector2 = ship.muzzle_position(4,-1)
		var nodes := get_node_count()
		var invariant := true
		var aligned := true
		for frame in range(int(fps*1.4)):
			ship.update_damage_visual(1.0/fps)
			invariant = invariant and ship.transform == transform and ship.muzzle_position(4,-1) == muzzle and ship.target_x == 420.0 and ship.invulnerable == 0.25 and ship.hull_health == 3
			var nozzles: PackedVector2Array = Ship.Artwork.nozzles(4)
			for index in range(nozzles.size()):
				var visual_nozzle: Vector2 = ship.model.project_anchor(Ship.Artwork.nozzles(0)[index],-1.0)
				var flame_nozzle: Vector2 = ship.engine_burn.transform*ship.engine_burn.nozzle_positions[index]
				aligned = aligned and visual_nozzle.distance_to(flame_nozzle)<0.001
			if frame == int(fps*0.4)-1: poses.append(ship.dodge_transform)
		check(invariant,"%d FPS: position, rotation, scale, target, firing and health remain unchanged" % int(fps))
		check(aligned,"%d FPS: both plumes stay attached throughout both rolls" % int(fps))
		check(ship.dodge_transform == Transform2D.IDENTITY and ship.dodge_projection == 1.0 and ship.dodge_shade == 1.0,"%d FPS: original visual pose returns exactly" % int(fps))
		check(get_node_count() == nodes,"%d FPS: maneuvers create no per-frame nodes" % int(fps))
	check(poses[0].is_equal_approx(poses[1]) and poses[1].is_equal_approx(poses[2]),"30/60/120 FPS yield the same pose at the same elapsed time")
	fresh()
	ship.record_swipe(Vector2(220,0),0.1)
	trigger()
	ship.update_damage_visual(0.2)
	var pose: Transform2D = ship.dodge_transform
	var clock: float = ship.dodge_clock
	for frame in range(120): ship.update_damage_visual(0.0)
	check(ship.dodge_transform == pose and ship.dodge_clock == clock,"paused simulation freezes swipe age and the complete dodge pose")
	ship.reset_ship(Vector2(270,650))
	check(ship.dodge_transform == Transform2D.IDENTITY and ship.dodge_duration == 0.0 and ship.swipe_samples.is_empty(),"new run clears maneuvers and remembered input")
	scene.free()
	await process_frame
	print("SHIP NEAR MISSES: %d passed; %d failed" % [passed,failed])
	quit(0 if failed == 0 else 1)
