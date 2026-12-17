extends SceneTree
var game: Node2D
var failures := 0
var checks := 0
var haptics: Array = []
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ")+label)
	if not ok: failures+=1
func tick(seconds: float) -> void:
	for frame in range(ceili(seconds*60)):
		game._physics_process(1.0/60.0)
		game._process(1.0/60.0)
func fresh() -> void:
	game.tutorial.active=false
	game.start_run()
	game.wave_timer=10000
	game.asteroid_timer=10000
	game.boss_timer=10000
func field(at: Vector2) -> Node2D:
	var well = game.Boss.new()
	well.game=game
	well.kind="black"
	well.lingering=true
	well.phase="active"
	well.well_position=at
	game.add_child(well)
	game.lingering_wells.append(well)
	return well
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/oct08-update-record.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	for at in [Vector2(270,600),Vector2(80,150)]:
		fresh()
		var well=field(at)
		well.ensure_capture_duration()
		var budget: float=well.well_duration
		check(budget<60 and budget>=4,"Field receives a finite distance-based lifetime")
		tick(budget)
		check(game.state==game.State.LOST,"Unresisted ship is swallowed before field expiry from "+str(at))
	fresh()
	var well=field(Vector2(150,400))
	well.ensure_capture_duration()
	var budget: float=well.well_duration
	for frame in range(ceili((budget+0.2)*60)):
		if is_instance_valid(well) and game.lingering_wells.has(well): well.resist()
		game._physics_process(1.0/60.0)
	check(game.state==game.State.PLAYING and game.lingering_wells.is_empty(),"Repeated resistance survives a finite field without extending its timer")
	fresh()
	game.tutorial.begin()
	var origin: Vector2=game.ship.position
	tick(2)
	check(game.ship.position==origin and game.tutorial.waiting and game.tutorial.panel.visible,"Reading gate pauses the encounter")
	game.combat.gravity_charge=20.0
	game.interface.activate_special("gravity")
	check(not game.combat.gravity_armed,"Read-first gate also blocks weapon GUI callbacks")
	game.tutorial.start_practice()
	check(not game.tutorial.panel.visible,"Instruction text clears the playfield")
	game.tutorial.begin_resolution(1)
	game.gravity_fields.add_exit(game.ship.position,"black",1.0)
	tick(1.0)
	check(game.tutorial.cushion_age==0.0 and not game.tutorial.transitioning,"Cushion cannot run while the distortion exit plays")
	check(not game.tutorial.debrief.visible,"Debrief leaves the finishing effects unobstructed")
	tick(2.9)
	check(game.tutorial.stage==0 and not game.tutorial.transitioning,"Three-second cushion starts after effects, not objective completion")
	check(game.tutorial.debrief.visible and "intercepted the scout" in game.tutorial.debrief_copy.text,"Cushion explains the completed action before the next lesson")
	var cushion: float = game.tutorial.cushion_age
	game.pause_run()
	tick(0.5)
	check(game.tutorial.cushion_age==cushion,"Pause preserves the debrief reading time")
	game.resume_run()
	tick(0.5)
	check(game.tutorial.transitioning,"Next lesson starts only after effects plus cushion")
	fresh()
	game.tutorial.begin()
	game.tutorial.start_practice()
	game.loss_reason="Practice black hole"
	game.tutorial.practice_loss()
	game._process(0.2)
	var death: float=game.death_time
	game.pause_run()
	tick(1.0)
	check(game.death_time==death and not game.tutorial.visible,"Pause freezes the full ship destruction animation")
	fresh()
	game.progress.vibration_enabled=true
	game.combat.haptic_requested.connect(func(ms,amp): haptics.append([ms,amp]))
	well=field(Vector2(270,350))
	game.combat.update_haptics(0.1)
	check(haptics.back()[0]==80,"Gravity uses short bounded haptic segments")
	game.combat.shield_time=3
	game.combat.update_haptics(0.01)
	check(haptics.back()[0]==0 and not game.combat.gravity_haptic,"Shield cancels the active rumble")
	game.combat.vibrate("hit")
	game.pause_run()
	check(game.combat.haptic_followup==0 and game.combat.device_haptic_remaining==0,"Pause cancels hardware and delayed impact pulses")
	game.progress.vibration_enabled=false
	fresh()
	var core=game.Boss.new()
	core.game=game
	core.kind="asteroid"
	core.lingering=true
	core.phase="clearing"
	core.body_position=Vector2(270,260)
	game.add_child(core)
	game.lingering_wells.append(core)
	core.return_to_firefight()
	check(game.gravity_fields.collapses.size()==1,"Expired forge remnant starts a visible explosion")
	game.gravity_fields.visual_step(0.75)
	check(game.gravity_fields.collapses.size()==1,"Core explosion remains visible through its middle")
	game.gravity_fields.visual_step(0.8)
	check(game.gravity_fields.collapses.is_empty(),"Core explosion finishes and releases its node")
	fresh()
	check(game.ship.model.airframe is Node3D and game.ship.model.airframe.get_child(0).mesh.get_surface_count()==1,"Player hull is a bounded real 3D mesh")
	game.ship.model.pose(0,PI*0.5,0,0,0,false)
	var anchor: Vector2=game.ship.model.project_anchor(Vector2(20,30),5)
	check(absf(anchor.x-5)<0.01,"Quarter roll projects actual depth instead of flattening the sprite")
	game.ship.model.freeze()
	var pose: Vector3=game.ship.model.airframe.rotation
	game.ship.model.pose(0,0,0,0,0,false)
	check(game.ship.model.airframe.rotation==pose,"Death retains the last 3D pose for fragmentation")
	print("OCT08 UPDATE: %d checks; %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
