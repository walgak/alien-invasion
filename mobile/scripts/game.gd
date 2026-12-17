extends Node2D
## Owns the run state; the UI and actors handle their own presentation.

const Ship = preload("res://scripts/ship.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Progress = preload("res://scripts/progress.gd")
const Sound = preload("res://scripts/sound.gd")
const Interface = preload("res://scripts/interface.gd")
const Boss = preload("res://scripts/boss.gd")
const Asteroid = preload("res://scripts/asteroid.gd")
const Comet = preload("res://scripts/comet.gd")
const CometBoss = preload("res://scripts/comet_boss.gd")
const ColossusBoss = preload("res://scripts/colossus_boss.gd")
const SpaceBackground = preload("res://scripts/space_background.gd")
const SpaceFolds = preload("res://scripts/space_folds.gd")
const WeaponSystem = preload("res://scripts/weapon_system.gd")
const Pickup = preload("res://scripts/pickup.gd")
const PlayerWell = preload("res://scripts/player_well.gd")
const EnergyOptics = preload("res://scripts/energy_optics.gd")
const ShieldDeflection = preload("res://scripts/shield_deflection.gd")
const POINTS_PER_ENEMY := 100
const MAX_LIVES := 3
const MAX_ENEMIES := 14
const NORMAL_BOSS_KINDS := ["black", "white", "asteroid", "comet"]
const BOSS_KINDS := ["black", "white", "asteroid", "comet", "colossus"]
const COLOSSUS_INTERVAL := 5
const OPENING_WAVE_COUNTS := [1, 3, 4]
const OPENING_WAVE_GAPS := [3.4, 4.2, 2.6]
const FIRST_PRESSURE_WAVE := 6
const RESUME_READY_SECONDS := 0.55
const ALIEN_HOLE_COLORS := [Color("a45cff"),Color("ff3f9a"),Color("ff4d35"),Color("ff9b32"),Color("50d895")]
enum State { MENU, PLAYING, PAUSED, WON, LOST, TRANSITION }

var state := State.MENU
var selected_mode := "endless"
var encounter := "endless"
var loss_reason := "The next run starts with a clean slate."
var boss: Node2D
var asteroids: Array[Node2D] = []
var pickups: Array[Node2D] = []
var weapons = WeaponSystem.new()
var bosses_defeated := 0
var colossi_defeated := 0
var last_boss_reached := ""
var practice_kind := ""
var practice_defeated := false
var last_colossus_milestone := 0
var boss_timer := 40.0
var boss_warning := 0.0
var lingering_wells: Array[Node2D] = []
## Includes detached gravity wells and finite asteroid/alien barrages after boss death.
var returning_to_cruise := false
var laser: Node2D
var laser_exposure: Dictionary = {}
## Keys are instance IDs, values are uninterrupted contact seconds; absent targets reset.
var pending_boss := ""
var boss_deck: Array[String] = []
var recovery_time := 0.0
var boss_reinforcement_timer := 6.0
var waves_spawned := 0
var wave_timer := 0.5
var asteroid_timer := 5.0
var comet_timer := 14.0
var next_pressure_wave := FIRST_PRESSURE_WAVE
var paired_hazard: Dictionary = {}
var crossing_pressure_next := true
var save_timer := 10.0
var kills_since_drop := 0
var opening_weapon_delivered := false
var advanced_drop_sector := -1
var pickup_notice := ""
var pickup_notice_time := 0.0
var score := 0
var lives := 3
var elapsed := 0.0
var visual_time := 0.0
var shot_timer := 0.0
var enemy_shot_timer := 2.0
var damage_flash := 0.0
var best_at_start := 0
var arena := Vector2(540, 960)
var view_size := Vector2(540, 960)
var camera_left := 0.0
var wing_fraction := 0.25
var boss_sector_left := -1.0
var top_inset := 36.0
var bottom_inset := 28.0
var pointer_id := -1
var previous_pointer := Vector2.ZERO
var enemies: Array[Node2D] = []
var alien_design_cursor := 0
var projectiles: Array[Node2D] = []
var particles: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var progress = Progress.new()
var ship = Ship.new()
var sound = Sound.new()
var interface = Interface.new()
var space_background = SpaceBackground.new()
var space_folds = SpaceFolds.new()
var flight_fog = preload("res://scripts/flight_fog.gd").new()
var combat = preload("res://scripts/combat_controls.gd").new()
var gravity_fields = preload("res://scripts/gravity_interactions.gd").new()
var sector_light := Vector3(-0.4, -0.3, 0.8)
var death_time := 0.0
var death_origin := Vector2.ZERO
var death_contact := Vector2.INF
var death_target := Vector2.ZERO
var death_is_gravity := false
var death_radius := 31.0
var death_synthetic := false
var death_hole_color := Color("a45cff")
var death_visual = preload("res://scripts/death_visual.gd").new()
var impact_visual = preload("res://scripts/impact_visual.gd").new()
var combat_presentation = preload("res://scripts/combat_presentation.gd").new()
var target_light := sector_light
var guard_break_time := 0.0
var shake_time := 0.0
var shake_strength := 0.0
var recoil_velocity := Vector2.ZERO
var recoil_time := 0.0
var pending_recoil := Vector2.ZERO
var electron_beam = preload("res://scripts/electron_beam.gd").new()
var comets = preload("res://scripts/comet_system.gd").new()
var formations = preload("res://scripts/alien_formations.gd").new()
var gravity_sparks = preload("res://scripts/gravity_sparks.gd").new()
var black_hole_traffic = preload("res://scripts/black_hole_traffic.gd").new()
var tutorial = preload("res://scripts/tutorial.gd").new()
var missions = preload("res://scripts/mission_director.gd").new()
var flight_hints = preload("res://scripts/flight_hints.gd").new()
var run_events: Dictionary = {}
var laser_segment_reflections: Array[bool] = []
const Difficulty = preload("res://scripts/difficulty_rules.gd")
var run_difficulty := "normal"
var loss_quip := ""
var suggest_difficulty := false
var loss_sequence := 0
var failure_recorded := false
var difficulty_ack_mode := ""
func challenge_scale(axis: String) -> float:
	return float(Difficulty.profile("normal" if tutorial.active else run_difficulty)[axis])
var launch_age := 0.0
var launch_from := Vector2.ZERO
var launch_scale := Vector2.ONE
var launch_mission := -1
var launch_tutorial := false
var launch_essentials := false
var launch_angle := 0.0
var resume_ready_time := 0.0
var shield_visual = preload("res://scripts/shield_visual.gd").new()

## Godot calls this once after the node joins the scene; initialize child nodes and cached resources here.
func _ready() -> void:
	rng.randomize()
	var wing_override := OS.get_environment("ALIEN_FLIGHT_WINGS")
	if wing_override in ["0", "0.25", "0.5"]:
		wing_fraction = wing_override.to_float()
	space_background.z_index = -30
	add_child(space_background)
	add_child(space_folds)
	add_child(ship)
	add_child(flight_fog)
	flight_fog.configure(self)
	combat.game = self
	add_child(combat)
	gravity_fields.game = self
	add_child(gravity_fields)
	death_visual.game = self
	add_child(death_visual)
	add_child(impact_visual)
	combat_presentation.reduced_effects = progress.reduced_effects
	add_child(combat_presentation)
	electron_beam.game = self
	add_child(electron_beam)
	comets.game = self
	add_child(comets)
	shield_visual.game = self
	add_child(shield_visual)
	sound.effects_enabled = progress.sound_enabled
	sound.music_enabled = progress.music_enabled
	add_child(sound)
	flight_hints.game = self
	interface.game = self
	interface.z_index = 50
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	hud.add_child(interface)
	formations.game = self
	gravity_sparks.game = self
	black_hole_traffic.game = self
	add_child(gravity_sparks)
	tutorial.game = self
	add_child(tutorial)
	missions.game = self
	get_viewport().size_changed.connect(update_layout)
	update_layout()
	show_title()

## Recompute safe-area insets and scale existing positions on resize, including mobile display cutouts.
func update_layout() -> void:
	var old_arena := arena
	view_size = get_viewport_rect().size
	arena = Vector2(view_size.x * (1.0 + 2.0 * wing_fraction), view_size.y)
	camera_left *= arena.x / old_arena.x
	if boss_sector_left >= 0.0:
		boss_sector_left *= arena.x / old_arena.x
	top_inset = 36.0
	bottom_inset = 28.0
	if OS.has_feature("android") or OS.has_feature("ios"):
		var screen := DisplayServer.screen_get_size()
		var safe := DisplayServer.get_display_safe_area()
		if screen.y > 0 and safe.size.y > 0:
			top_inset = maxf(top_inset, float(safe.position.y) / screen.y * arena.y + 12.0)
			bottom_inset = maxf(bottom_inset, float(screen.y - safe.end.y) / screen.y * arena.y + 12.0)
	if state == State.MENU:
		ship.position = Vector2(arena.x * 0.5, arena.y * 0.475)
	else:
		var resize_scale := arena / old_arena
		ship.position *= resize_scale
		ship.target_position = ship.position
		if is_instance_valid(boss):
			boss.well_position *= resize_scale
	interface.size = view_size
	update_flight_camera(0.0, true)
	interface.refresh()
	refresh_space()
	queue_redraw()

func visible_playfield() -> Rect2:
	return Rect2(Vector2(camera_left, 0.0), view_size)

func training_playfield() -> Rect2:
	return Rect2(Vector2((arena.x - view_size.x) * 0.5, 0.0), view_size)

func physical_playfield() -> Rect2:
	return training_playfield() if tutorial.active else Rect2(Vector2.ZERO, arena)

func boss_playfield() -> Rect2:
	if boss_sector_left < 0.0:
		return visible_playfield()
	return Rect2(Vector2(boss_sector_left, 0.0), view_size)

func screen_to_world(at: Vector2) -> Vector2:
	return at + Vector2(camera_left, 0.0)

func world_to_screen(at: Vector2) -> Vector2:
	return at - Vector2(camera_left, 0.0)

func flight_bounds() -> Rect2:
	var sector := boss_playfield() if boss_sector_left >= 0.0 and not tutorial.active else physical_playfield()
	var bottom := cruise_position().y
	var top := minf(view_size.y * 0.55, bottom)
	return Rect2(sector.position.x + 35.0, top, sector.size.x - 70.0, bottom - top)

func update_flight_camera(delta: float, snap: bool = false) -> void:
	var limit := arena.x - view_size.x
	var next_left := limit * 0.5
	if state != State.MENU and not tutorial.active and not (state == State.TRANSITION and launch_tutorial):
		if boss_sector_left >= 0.0:
			next_left = boss_sector_left
		else:
			var lead := view_size.x * 0.13
			next_left = clampf(camera_left, ship.position.x - view_size.x * 0.5 - lead,
				ship.position.x - view_size.x * 0.5 + lead)
	next_left = lerpf(camera_left, clampf(next_left, 0.0, limit), 1.0 if snap else 1.0 - exp(-delta * 9.0))
	# Keep the ship's core in frame even when a gravity field flings it.
	if state != State.MENU and not tutorial.active:
		var hull_margin := minf(35.0, view_size.x * 0.25)
		next_left = clampf(next_left, ship.position.x - view_size.x + hull_margin, ship.position.x - hull_margin)
	camera_left = clampf(next_left, 0.0, limit)
	var transform := Transform2D(0.0, Vector2(-camera_left, 0.0))
	if not get_viewport().canvas_transform.is_equal_approx(transform):
		get_viewport().canvas_transform = transform

## Leave gameplay, clear owned actors, and restore the title-screen ship pose.
func show_title() -> void:
	tutorial.active = false
	tutorial.hide()
	missions.active = false
	if is_instance_valid(interface.frontend): interface.frontend.page = "home"
	clear_actors()
	state = State.MENU
	sound.silence()
	pointer_id = -1
	ship.reset_ship(Vector2(arena.x * 0.5, arena.y * 0.475))
	ship.modulate.a = 1.0
	shield_visual.modulate.a = 1.0
	ship.scale = Vector2.ONE * 1.65
	update_flight_camera(0.0, true)
	interface.refresh()

## Reset run-local score, lives, weapons, timers and actors. An optional boss kind is a developer/test shortcut.
func start_run(mode: String = "") -> void:
	run_difficulty = progress.difficulty_for("endless")
	suggest_difficulty = false
	failure_recorded = false
	loss_quip = ""
	comet_timer = 14.0
	run_events.clear()
	choose_sector_light()
	clear_actors()
	encounter = "endless"
	selected_mode = "endless"
	loss_reason = "The next run starts with a clean slate."
	score = 0
	lives = 3
	elapsed = 0.0
	bosses_defeated = 0
	colossi_defeated = 0
	last_boss_reached = ""
	practice_kind = ""
	practice_defeated = false
	last_colossus_milestone = 0
	weapons.level = 0
	boss_timer = rng.randf_range(38.0, 48.0)
	waves_spawned = 0
	next_pressure_wave = FIRST_PRESSURE_WAVE
	crossing_pressure_next = true
	wave_timer = 0.4
	asteroid_timer = rng.randf_range(6.0, 8.0)/challenge_scale("rocks")
	save_timer = 10.0
	kills_since_drop = 0
	opening_weapon_delivered = false
	advanced_drop_sector = -1
	pickup_notice = ""
	pickup_notice_time = 0.0
	boss_deck.clear()
	shot_timer = 0.22
	enemy_shot_timer = 2.4
	damage_flash = 0.0
	pointer_id = -1
	best_at_start = progress.best_for(flight_record_key())
	state = State.PLAYING
	ship.reset_ship(cruise_position())
	camera_left = training_playfield().position.x
	update_flight_camera(0.0, true)
	ship.set_hull_health(lives)
	sound.set_boss_music(false)
	sound.set_paused(false)
	# Explicit modes are developer entry points for encounter tests only.
	if mode in BOSS_KINDS:
		begin_boss(mode)
	interface.refresh()
	refresh_space()

## The same game and ship transition into flight; only run-owned actors reset.
func begin_launch(_mission_id: int = -1, training: bool = false, _confirmed: bool = false, essentials: bool = false) -> void:
	prepare_launch(training, essentials, "")

func begin_boss_practice(kind: String) -> void:
	if kind not in BOSS_KINDS or not progress.boss_unlocked(kind):
		return
	if state in [State.PLAYING, State.TRANSITION] or (state == State.LOST and interface.frontend.presentation_busy()):
		return
	prepare_launch(false, false, kind)

func prepare_launch(training: bool, essentials: bool, practice: String) -> void:
	if state == State.TRANSITION: return
	if not training and practice.is_empty():
		difficulty_ack_mode = ""
		progress.last_difficulties["endless"] = progress.difficulty_for("endless")
		progress.save()
	launch_from = ship.position
	launch_scale = ship.scale
	launch_angle = ship.rotation
	var pose_time: float = ship.animation_time
	tutorial.active = false
	tutorial.hide()
	missions.active = false
	start_run()
	if not training and practice.is_empty():
		space_background.begin_flight(visual_time)
	if not practice.is_empty():
		encounter = "practice"
		practice_kind = practice
		best_at_start = 0
		weapons.level = 2
		ship.weapon_level = weapons.level
		pending_boss = practice
		boss_warning = 1.5
		boss_sector_left = camera_left
	ship.position = launch_from
	ship.scale = launch_scale
	ship.rotation = launch_angle
	ship.animation_time = pose_time
	launch_age = 0.0
	launch_mission = -1
	launch_tutorial = training
	launch_essentials = essentials
	state = State.TRANSITION
	interface.frontend.page = "home"
	interface.refresh()

func on_splash_finished() -> void:
	if state == State.MENU and not progress.difficulty_chosen and OS.get_environment("ALIEN_SAVE_PATH").is_empty():
		interface.frontend.open_page("difficulty_first")
		return
	if state == State.MENU and not progress.onboarding_seen and OS.get_environment("ALIEN_SAVE_PATH").is_empty():
		begin_launch(-1, true, false, true)

func record_action(action: String, amount: int = 1) -> void:
	run_events[action] = int(run_events.get(action,0))+amount
	if encounter == "endless" and not tutorial.active and not missions.active and action in Progress.PILOT_FEAT_KEYS:
		progress.record_pilot_feat(action, amount)

func flight_record_key(difficulty: String = "") -> String:
	var width_key := "endless_quarter_wings"
	match wing_fraction:
		0.0: width_key = "endless_two_axis"
		0.5: width_key = "endless_half_wings"
	return progress.flight_record_key(width_key, run_difficulty if difficulty.is_empty() else difficulty)

## Return the normal lower-center ship position in logical viewport pixels.
func cruise_position() -> Vector2:
	return Vector2(arena.x * 0.5, arena.y - bottom_inset - 152.0)

## Immediately reset the ship only for emergency recovery; victory return uses bounded movement in the physics loop.
func restore_cruise_position() -> void:
	ship.position = cruise_position()
	ship.target_position = ship.position
	ship.rotation = 0.0
	ship.lean = 0.0
	pointer_id = -1

## A gravity exit keeps the current position and settles into the flight band.
func request_cruise_return(departing_force: Vector2 = Vector2.ZERO) -> void:
	# Keep the release kick without restoring an aim point from before the field.
	if departing_force.length_squared() > 0.01:
		pending_recoil = -departing_force.normalized() * 170.0
	if not combat.firing():
		ship.target_position = ship.position
	returning_to_cruise = true
	combat.returns.erase(ship.get_instance_id())

## Free every run-owned actor, including persistent laser and detached attacks, when restarting or returning to title.
func clear_actors() -> void:
	alien_design_cursor = 0
	black_hole_traffic.clear()
	flight_hints.reset()
	flight_fog.clear()
	formations.clear()
	gravity_sparks.clear()
	electron_beam.clear()
	comets.clear()
	shield_visual.clear()
	gravity_fields.clear_collapses()
	recoil_velocity = Vector2.ZERO
	pending_recoil = Vector2.ZERO
	recoil_time = 0.0
	impact_visual.clear()
	combat_presentation.clear()
	combat.reset()
	gravity_fields.shockwaves.clear()
	gravity_fields.exits.clear()
	death_time = 0.0
	death_contact = Vector2.INF
	resume_ready_time = 0.0
	guard_break_time = 0.0
	shake_time = 0.0
	shake_strength = 0.0
	death_visual.clear()
	if is_instance_valid(laser):
		laser.queue_free()
	laser = null
	sound.set_laser(false)
	for well in lingering_wells:
		well.queue_free()
	lingering_wells.clear()
	returning_to_cruise = false
	laser_exposure.clear()
	for actor in enemies + projectiles + asteroids + pickups:
		actor.queue_free()
	if is_instance_valid(boss):
		boss.queue_free()
		boss = null
	enemies.clear()
	projectiles.clear()
	asteroids.clear()
	pickups.clear()
	particles.clear()
	boss_warning = 0.0
	boss_sector_left = -1.0
	pending_boss = ""
	paired_hazard.clear()
	recovery_time = 0.0

## Run fixed-step gameplay in dependency order: director, ship, bosses, hazards, projectiles, laser, then pickups.
func _physics_process(delta: float) -> void:
	if resume_ready_time > 0.0:
		return
	if tutorial.active and tutorial.resolving and state == State.PLAYING:
		tutorial.resolve_step(delta)
		return
	if state != State.PLAYING or (tutorial.active and tutorial.waiting):
		return
	if guard_break_time > 0.0:
		guard_break_time = maxf(0.0, guard_break_time - delta)
		delta *= 0.32
	elapsed += delta
	combat.step(delta)
	gravity_fields.step(delta)
	gravity_fields.apply_player_force(delta)
	if state != State.PLAYING:
		return
	electron_beam.step(delta)
	pickup_notice_time = maxf(0.0, pickup_notice_time - delta)
	save_timer -= delta
	if save_timer <= 0.0:
		progress.save()
		save_timer = 10.0
	update_boss_reinforcements(delta)
	update_director(delta)
	if state != State.PLAYING: return
	damage_flash = maxf(0.0, damage_flash - delta * 2.5)
	var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_physical_key_pressed(KEY_A):
		direction.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		direction.x += 1.0
	if Input.is_physical_key_pressed(KEY_W):
		direction.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S):
		direction.y += 1.0
	var bounds := flight_bounds()
	ship.weapon_level = weapons.level
	if gravity_is_active():
		recoil_time = 0.0
	if combat.gravity_blocks_control() or combat.controls_actor(ship):
		ship.animate(delta)
		ship.invulnerable = maxf(0, ship.invulnerable - delta)
	elif returning_to_cruise and not gravity_is_active():
		if pending_recoil != Vector2.ZERO:
			recoil_velocity = pending_recoil
			pending_recoil = Vector2.ZERO
			recoil_time = 0.24
		if recoil_time > 0.0:
			var recoil_step := minf(recoil_time, delta)
			recoil_time -= recoil_step
			var before: Vector2 = ship.position
			var recoil_bounds := bounds.expand(before)
			var destination := (before + recoil_velocity * recoil_step).clamp(recoil_bounds.position, recoil_bounds.end)
			ship.advance_flight(delta, destination, Ship.SPEED)
			ship.target_position = (ship.target_position + ship.position - before).clamp(bounds.position, bounds.end)
			recoil_velocity *= exp(-recoil_step * 7.0)
		else:
			var destination: Vector2 = ship.position.clamp(bounds.position, bounds.end)
			if ship.position == destination:
				returning_to_cruise = false
				ship.move_flight(delta, direction, bounds)
			else:
				ship.advance_flight(delta, destination, 260.0)
				returning_to_cruise = ship.position != destination
		if returning_to_cruise:
			ship.invulnerable = maxf(ship.invulnerable, 0.2)
	elif returning_to_cruise and not combat.firing() and direction.is_zero_approx():
		# Wait out other fields when shielded and idle. Live steering still works.
		ship.advance_flight(delta, ship.position, Ship.SPEED)
	else:
		ship.move_flight(delta, direction, bounds)
	shot_timer -= delta
	if weapons.level != 3 and shot_timer <= 0.0 and combat.firing():
		shot_timer = fire_player_shot()
	if is_instance_valid(boss):
		if not electron_beam.stunned(boss): boss.step(delta)
		if state != State.PLAYING:
			return
	for well in lingering_wells.duplicate():
		well.step(delta)
		if state != State.PLAYING:
			return
	formations.step(delta)
	gravity_sparks.step(delta)
	update_enemies(delta)
	if state != State.PLAYING:
		return
	update_asteroids(delta)
	if state != State.PLAYING:
		return
	update_projectiles(delta)
	if state != State.PLAYING or (tutorial.active and tutorial.resolving): return
	update_laser(delta)
	comets.resolve()
	combat.update_attitudes(delta)
	sound.update_gravity(gravity_fields.active_wells(), ship.position, delta)
	if state == State.PLAYING:
		update_pickups(delta)
	if tutorial.active: tutorial.step(delta)
	flight_hints.step(delta)
	interface.queue_redraw()

## Start at 1 and add one percentage point for every defeated boss.
func difficulty_percent() -> int:
	return 1 + bosses_defeated

## Convert the displayed percentage to the 50-percent reference used by firing and extra-drop probabilities.
func difficulty_scale() -> float:
	return float(difficulty_percent()) / 50.0

## A gentle but real ramp from the first percentage points; no silent 50s wait.
func alien_shooter_chance() -> float:
	return clampf(0.10 + float(difficulty_percent()-1) * 0.055, 0.10, 1.0)

func alien_shot_interval_scale() -> float:
	return 1.0 / ((1.0 + float(difficulty_percent()-1) * 0.035)*challenge_scale("shots"))

## Legacy pacing helper retained for compatibility; current movement and spawn timing do not use it.
func difficulty_pace() -> float:
	return maxf(0.65, difficulty_scale())

## Schedule regular waves, boss warnings and recoveries; do not start a new encounter while residual attacks remain.
func update_director(delta: float) -> void:
	if tutorial.active: return
	black_hole_traffic.step(delta)
	if missions.active:
		missions.step(delta)
		return
	if not lingering_wells.is_empty() or not gravity_fields.collapses.is_empty() or returning_to_cruise:
		return
	if is_instance_valid(boss):
		return
	if boss_warning <= 0.0:
		boss_sector_left = -1.0
	if recovery_time > 0.0:
		recovery_time = maxf(0.0, recovery_time - delta)
		return
	if boss_warning > 0.0:
		boss_warning = maxf(0.0, boss_warning - delta)
		if boss_warning == 0.0:
			begin_boss(pending_boss, encounter == "endless")
		return
	if encounter == "practice":
		if practice_defeated and not presentation_effects_busy():
			finish_boss_practice()
		return
	boss_timer -= delta
	if boss_timer <= 0.0:
		paired_hazard.clear()
		pending_boss = next_boss_kind()
		boss_sector_left = camera_left
		boss_warning = 3.0
		sound.set_boss_music(true)
		sound.play_effect("boss_warning")
		interface.refresh()
		return
	wave_timer -= delta
	if wave_timer <= 0.0:
		var opening := opening_wave_index()
		var plan := plan_pressure_wave() if opening < 0 else {}
		spawn_enemy_group(plan)
		var gap: float = OPENING_WAVE_GAPS[opening] if opening >= 0 else rng.randf_range(1.5, 2.7)
		wave_timer = gap/challenge_scale("aliens")
	asteroid_timer -= delta
	if asteroid_timer <= 0.0:
		var radius: float = [20.0, 31.0, 43.0][rng.randi_range(0, 2)]
		var sector := visible_playfield()
		var start := Vector2(rng.randf_range(sector.position.x + 45.0, sector.end.x - 45.0), -radius - 10.0)
		var velocity := Vector2(rng.randf_range(-25.0, 25.0), rng.randf_range(145.0, 205.0))
		var paired := take_paired_trajectory("ore")
		if not paired.is_empty():
			radius = minf(radius, 31.0)
			start = Vector2(paired.x, -radius - 10.0)
			velocity = paired.velocity
		spawn_asteroid(start, velocity, radius)
		asteroid_timer = rng.randf_range(4.0, 7.0)/challenge_scale("rocks")
	# The opening sector teaches ore before volatile ice joins endless flight.
	if bosses_defeated > 0:
		comet_timer -= delta
		if comet_timer <= 0.0:
			comet_timer = rng.randf_range(12.0,18.0)/challenge_scale("rocks")
			var sector := visible_playfield()
			var start := Vector2(rng.randf_range(sector.position.x + 65.0, sector.end.x - 65.0), -75.0)
			var velocity := Vector2(rng.randf_range(-15.0, 15.0), rng.randf_range(120.0, 165.0))
			var radius := 31.0 if rng.randf() < 0.7 else 43.0
			var paired := take_paired_trajectory("comet")
			if not paired.is_empty():
				start.x = paired.x
				velocity = paired.velocity
				radius = 31.0
			spawn_comet(start, velocity, radius)

## Occasionally compose two already-scheduled arrivals on the higher profiles.
## The asteroid and comet clocks still control admission and total traffic.
func plan_pressure_wave() -> Dictionary:
	if run_difficulty not in ["hard", "extreme"] or waves_spawned < next_pressure_wave or not paired_hazard.is_empty():
		return {}
	if boss_timer < 8.0 or enemies.size() > MAX_ENEMIES - 4:
		return {}
	var ore_soon := asteroid_timer >= 0.45 and asteroid_timer <= 2.1
	var comet_soon := bosses_defeated > 0 and comet_timer >= 0.45 and comet_timer <= 2.1
	var hazard := ""
	if comet_soon and asteroid_timer > 2.8:
		hazard = "comet"
	elif ore_soon and (bosses_defeated == 0 or comet_timer > 2.8):
		hazard = "ore"
	if hazard.is_empty():
		return {}
	var crossing := hazard == "ore" and crossing_pressure_next
	if hazard == "ore":
		crossing_pressure_next = not crossing_pressure_next
	next_pressure_wave = waves_spawned + (4 if run_difficulty == "extreme" else 6)
	paired_hazard = {
		"kind": hazard, "crossing": crossing, "side": -1.0 if rng.randf() < 0.5 else 1.0,
		"view": visible_playfield(),
	}
	return paired_hazard

func take_paired_trajectory(kind: String) -> Dictionary:
	if paired_hazard.get("kind", "") != kind:
		return {}
	var plan := paired_hazard
	paired_hazard = {}
	var view: Rect2 = plan.view
	if absf(camera_left - view.position.x) > view.size.x * 0.18:
		return {}
	var side: float = plan.side
	var offset := 0.27
	var velocity := Vector2(side * 8.0, 172.0)
	if plan.crossing:
		velocity = Vector2(-side * 49.0, 191.0)
	elif kind == "comet":
		offset = 0.21
		velocity = Vector2(-side * 9.0, 143.0)
	return {"x": view.get_center().x + side * view.size.x * offset, "velocity": velocity}

## The original trio introduces bosses before the Comet Forge joins later decks.
func next_boss_kind() -> String:
	if colossus_due(): return "colossus"
	if boss_deck.is_empty():
		boss_deck.assign(NORMAL_BOSS_KINDS)
		if bosses_defeated < 3: boss_deck.erase("comet")
		for i in range(boss_deck.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var swap := boss_deck[i]
			boss_deck[i] = boss_deck[j]
			boss_deck[j] = swap
	return boss_deck.pop_back()

func colossus_due() -> bool:
	return bosses_defeated >= last_colossus_milestone+COLOSSUS_INTERVAL

func opening_wave_index() -> int:
	return waves_spawned if bosses_defeated == 0 and waves_spawned < OPENING_WAVE_COUNTS.size() else -1

## Open with an interception, a shooting trio and a larger flock. Later
## formations keep their normal randomized timing and movement.
func spawn_enemy_group(plan: Dictionary = {}) -> void:
	var opening := opening_wave_index()
	var roster: int = OPENING_WAVE_COUNTS[opening] if opening >= 0 else rng.randi_range(1, 5)
	if not plan.is_empty():
		roster = 4 if plan.crossing else 3
	var count := mini(roster, MAX_ENEMIES - enemies.size())
	if count <= 0:
		return
	waves_spawned += 1
	var sector := visible_playfield()
	var group_center := sector.get_center().x if opening >= 0 else rng.randf_range(sector.position.x + 90.0, sector.end.x - 90.0)
	if not plan.is_empty() and not plan.crossing:
		var side: float = plan.side if plan.kind == "comet" else -plan.side
		group_center = sector.get_center().x + side * sector.size.x * 0.23
	var reward := {"remaining": count, "all_intercepted": true, "eligible": count >= 3,
		"color": ALIEN_HOLE_COLORS[rng.randi_range(0, ALIEN_HOLE_COLORS.size()-1)]}
	var flies_in_line := false
	if count >= 3:
		flies_in_line = opening == 2 or (opening < 0 and (rng.randf() < 0.55 if plan.is_empty() else bool(plan.crossing)))
	var members: Array = []
	for i in range(count):
		var jitter := 0.0 if opening >= 0 else rng.randf_range(-16.0, 16.0)
		var x := clampf(group_center + (i - (count - 1) * 0.5) * 66.0 + jitter,
			sector.position.x + 38.0, sector.end.x - 38.0)
		var at := Vector2(x, -45.0 - i * 42.0)
		var velocity := Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(95.0, 145.0))
		if opening == 0:
			at.y = -30.0
			velocity = Vector2(0.0, 114.0)
		var hull := Enemy.FORMATION_LEAD_VARIANT if flies_in_line and i == 0 else -1
		var alien := spawn_enemy(at, velocity, false, Vector2.INF, hull)
		alien.can_shoot = waves_spawned > 1 and (i == 0 or rng.randf() < alien_shooter_chance())
		alien.shot_timer = rng.randf_range(1.1, 2.0) * alien_shot_interval_scale()
		alien.drop_group = reward
		alien.set_palette(reward.color)
		if opening == 0:
			alien.zigzag = false
			alien.sway_enabled = false
			alien.set_meta("opening_carrier", true)
		members.append(alien)
	if flies_in_line:
		var entry_side := 0.0 if plan.is_empty() else -float(plan.side)
		formations.create(members, sector, entry_side)

## Create and register an alien, applying durability progression, firing cadence and optional summoned motion.
func spawn_enemy(at: Vector2, velocity: Vector2, summoned: bool = false, fold_origin: Vector2 = Vector2.INF, hull: int = -1) -> Node2D:
	var enemy = Enemy.new()
	if hull >= 0:
		enemy.visual_variant = hull
	else:
		enemy.visual_variant = alien_design_cursor % Enemy.Artwork.VARIANT_COUNT
		alien_design_cursor += 1
	enemy.position = at
	enemy.previous_position = at
	enemy.velocity = velocity
	enemy.health = 3
	enemy.phase = rng.randf_range(0.0, TAU)
	enemy.can_shoot = summoned or waves_spawned > 1
	enemy.shot_timer = rng.randf_range(1.1, 2.0) * alien_shot_interval_scale()
	enemy.zigzag = not summoned and rng.randf() < 0.45
	enemy.summoned = summoned
	enemy.tint = Color("73eac4") if summoned else [Color("ffb86a"), Color("f1958d"), Color("baacf5")][rng.randi_range(0, 2)]
	if fold_origin != Vector2.INF:
		enemy.begin_pull(fold_origin)
	add_child(enemy)
	enemies.append(enemy)
	enemy.set_palette(enemy.tint)
	return enemy

## Create the boss and recruit surviving aliens as orbiting guards without clearing the playfield.
func begin_boss(kind: String, track_encounter: bool = false) -> void:
	paired_hazard.clear()
	if boss_sector_left < 0.0:
		boss_sector_left = camera_left
	boss_reinforcement_timer = 6.0
	boss_warning = 0.0
	pending_boss = ""
	boss = ColossusBoss.new() if kind=="colossus" else (CometBoss.new() if kind == "comet" else Boss.new())
	boss.game = self
	boss.kind = kind if kind in BOSS_KINDS else "black"
	last_boss_reached = boss.kind
	if track_encounter:
		boss.set_meta("endless_encounter", true)
		progress.record_boss_encounter(boss.kind)
	boss.hole_color = ALIEN_HOLE_COLORS[rng.randi_range(0,ALIEN_HOLE_COLORS.size()-1)]
	# Fivefold durability at every difficulty, including the 495 HP cap.
	var boss_index := 5 if encounter == "practice" and kind == "colossus" else bosses_defeated
	boss.max_health = 5.0 * minf(99.0, floorf(100.0 - 780.0 / (12.0 + boss_index)))*challenge_scale("boss")
	if kind == "comet":
		var normal_blasts := mini(16, 10 + maxi(0, bosses_defeated - 3) / 4)
		boss.max_health = ceili(normal_blasts * challenge_scale("boss")) * comets.BOSS_DAMAGE
	if kind == "colossus": boss.max_health *= 2.3
	boss.health = boss.max_health
	add_child(boss)
	boss.step(0.0)
	var guard_region := boss_playfield()
	guard_region.position.y = -arena.y
	guard_region.size.y = arena.y * 1.5
	var guards: Array = enemies.filter(func(enemy: Node2D) -> bool: return guard_region.has_point(enemy.position)) if kind not in ["comet","colossus"] else []
	for i in range(guards.size()):
		guards[i].remove_meta("formation")
		guards[i].remove_meta("formation_committed")
		guards[i].remove_meta("formation_departing")
		guards[i].reset_escape_plan()
		guards[i].shield_guard = true
		guards[i].guard_angle = TAU * float(i) / maxf(1.0, guards.size())
	boss.guard_total = guards.size()
	sound.set_boss_music(true)
	interface.refresh()

## Award victory once, detach unfinished attacks, create the gravity death well, and schedule a smooth cruise return.
func defeat_boss(defeated: Node2D) -> void:
	if state != State.PLAYING or defeated != boss:
		return
	record_action("boss_destroyed")
	if encounter == "practice":
		practice_defeated = true
	elif defeated.get_meta("endless_encounter", false):
		progress.record_boss_victory(defeated.kind)
	var was_gravity: bool = defeated.kind in ["black", "white"]
	combat.vibrate("gravity" if was_gravity else "enemy")
	add_score((4500 if defeated.kind=="colossus" else 1500) + bosses_defeated * 250)
	if defeated.kind=="colossus":
		colossi_defeated += 1
		last_colossus_milestone = bosses_defeated-bosses_defeated%COLOSSUS_INTERVAL
	else:
		bosses_defeated += 1
	choose_sector_light()
	if defeated.kind!="colossus" and defeated.phase in ["warning", "active", "clearing"]:
		create_lingering_well(defeated, false)
	# Each final design has its own authored destruction; only gravity bosses
	# open a death well. A detached in-progress attack remains independent.
	gravity_fields.add_boss_collapse(defeated)
	defeated.queue_free()
	boss = null
	request_cruise_return()
	ship.invulnerable = maxf(ship.invulnerable, 2.5)
	boss_drops(Vector2(ship.position.x, ship.position.y - 130.0))
	recovery_time = 3.0
	boss_timer = 0.0 if colossus_due() else rng.randf_range(40.0, 55.0)
	wave_timer = 0.5
	asteroid_timer = 4.0
	sound.set_boss_music(false)
	sound.play_effect("boss_death")
	progress.save()
	interface.refresh()
	refresh_space()

## The practice result waits for the real aftermath, just like the run recovery.
func finish_boss_practice() -> void:
	if state != State.PLAYING or encounter != "practice" or not practice_defeated:
		return
	state = State.WON
	combat.cancel()
	combat.stop_haptics()
	pointer_id = -1
	update_laser(0.0)
	sound.silence()
	clear_hazards()
	progress.record_practice_victory(practice_kind)
	progress.save()
	interface.refresh()

## Return true while any surviving alien is assigned to the current boss's shield.
func boss_is_shielded() -> bool:
	return (is_instance_valid(boss) and boss.kind == "comet") or enemies.any(func(enemy: Node2D) -> bool: return enemy.shield_guard)

## Check both the live boss and detached wells, so tap controls continue after a gravity boss dies.
func gravity_is_active() -> bool:
	if is_instance_valid(boss) and boss.holds_steering():
		return true
	return lingering_wells.any(func(well: Node2D) -> bool: return well.holds_steering())

## Copy attack state into an independent node; death wells are larger and last eight seconds.
func create_lingering_well(source: Node2D, death_well: bool) -> void:
	var well = Boss.new()
	well.game = self
	well.kind = source.kind
	well.hole_color = source.hole_color
	well.body_position = source.body_position
	well.lingering = true
	well.health = 1.0
	well.phase = "active" if death_well else source.phase
	well.phase_time = 0.0 if death_well else source.phase_time
	well.well_position = source.body_position if death_well else source.well_position
	well.well_duration = Boss.ACTIVE_SECONDS * 2.0 if death_well else source.well_duration
	well.well_scale = source.well_scale * (1.8 if death_well else 1.0)
	well.cannon_active = not death_well and source.cannon_active
	well.cannon_position = source.cannon_position
	well.cannon_previous_position = source.cannon_previous_position
	well.cannon_velocity = source.cannon_velocity
	well.neutralise_time = source.neutralise_time
	well.asteroid_timer = source.asteroid_timer
	add_child(well)
	lingering_wells.append(well)

## Maintain one beam node and uninterrupted per-target exposure. Aliens die immediately; bosses take four hits/second.
func update_laser(delta: float) -> void:
	var active: bool = state == State.PLAYING and weapons.level == 3 and combat.firing()
	sound.set_laser(active)
	if not active:
		if is_instance_valid(laser):
			laser.queue_free()
		laser = null
		laser_exposure.clear()
		return
	if not is_instance_valid(laser):
		laser = Projectile.new()
		laser.continuous = true
		add_child(laser)
	laser.visual_brightness = minf(progress.laser_brightness, 0.55) if progress.reduced_effects else progress.laser_brightness
	var muzzle: Vector2 = ship.muzzle_position(weapons.level, 0, true)
	laser.setup_laser(muzzle, Vector2(muzzle.x, playfield_top()))
	laser.age += delta
	laser.absorbed = false
	laser.beam_segments = reflected_laser(muzzle, delta)
	laser.queue_redraw()
	var contacts: Dictionary = {}
	var targets: Array[Node2D] = []
	targets.append_array(enemies)
	if is_instance_valid(boss) and not boss_is_shielded():
		targets.append(boss)
	for actor in targets:
		var kind := "boss" if actor == boss else ("enemy" if enemies.has(actor) else "rock")
		if not target_is_exposed(actor, kind):
			continue
		var at: Vector2 = target_position(actor,kind)
		var radius: float = actor.hit_radius() if kind == "boss" else (Enemy.HIT_RADIUS if kind == "enemy" else actor.radius)
		# The optical ray stops exactly at a boss surface. Preserve that
		# contact despite float rounding at the segment/circle boundary.
		var surface_contact: bool = kind == "boss" and laser.absorbed and laser.contact_point.distance_to(at) <= radius+0.05
		if not surface_contact and not visible_shot_intersects(laser, at, radius):
			continue
		var id := actor.get_instance_id()
		var exposure: float = laser_exposure.get(id, 0.0) + delta
		if kind != "boss" or exposure >= 0.25:
			if kind == "boss":
				damage_target(actor, kind, int(exposure / 0.25))
				exposure = fmod(exposure, 0.25)
			else:
				damage_target(actor, kind, int(ceil(actor.health)), laser_hit_source(at, radius))
				continue
		contacts[id] = exposure
	laser_exposure = contacts

## A single continuous ray bends through gravity. Black horizons absorb it;
## white cores curve it around their exterior. Bounded short segments prevent
## either light or its collision path from tunnelling through an opaque center.
func reflected_laser(start: Vector2, pressure_delta: float = 0.0) -> Array[Vector2]:
	laser_segment_reflections.clear()
	var segments: Array[Vector2] = []
	var fields := gravity_fields.active_wells()
	var origin := start
	var direction := Vector2.UP
	var visited: Array[Node2D] = []
	# Index conservative visible bounds once per beam, rather than rechecking
	# every rock's exposure and polygon for every eight-pixel ray segment.
	# Padding covers the complete next segment even across a cell boundary.
	const CELL := 96.0
	var rock_bins := {}
	var visible_rocks: Array[Node2D] = []
	for rock: Node2D in asteroids:
		if not target_is_exposed(rock,"rock"): continue
		visible_rocks.append(rock)
		var padding: float = rock.collision_radius()+12.0
		var low := Vector2i(((rock.position-Vector2.ONE*padding)/CELL).floor())
		var high := Vector2i(((rock.position+Vector2.ONE*padding)/CELL).floor())
		for x in range(low.x,high.x+1):
			for y in range(low.y,high.y+1):
				var cell := Vector2i(x,y)
				if not rock_bins.has(cell): rock_bins[cell] = []
				rock_bins[cell].append(rock)
	var boss_exposed: bool = is_instance_valid(boss) and target_is_exposed(boss,"boss")
	for step in range(384):
		direction=curved_velocity(origin,direction*1800.0,8.0/1800.0,fields).normalized()
		var guarded := EnergyOptics.white_safe_step(origin,origin+direction*8.0,direction*1800.0,fields,14.0)
		var next: Vector2=guarded.point
		var distance := origin.distance_to(next)
		if distance < 0.0001: break
		direction=(next-origin)/distance
		var reflector: Node2D
		var reflection_normal := Vector2.ZERO
		var absorbed := false
		var candidates: Array = visible_rocks if distance>12.0 else rock_bins.get(Vector2i((origin/CELL).floor()),[])
		for rock: Node2D in candidates:
			if visited.has(rock): continue
			var hit: Dictionary = rock.ray_contact(origin,direction,distance)
			if not hit.is_empty() and hit.distance < distance:
				distance=hit.distance
				reflector=rock
				reflection_normal=hit.normal
		if boss_exposed:
			var hit := ray_circle(origin,direction,boss.body_position if boss_is_shielded() else target_position(boss,"boss"),boss.shield_radius() if boss_is_shielded() else boss.hit_radius())
			if hit >= 0.0 and hit <= distance:
				distance=hit
				reflector=null
				absorbed=true
		var end := origin+direction*distance
		var core_hit := EnergyOptics.first_core(origin,end,fields)
		if not core_hit.is_empty():
			segments.append_array([origin,core_hit.at])
			laser_segment_reflections.append(not visited.is_empty())
			break
		segments.append_array([origin,end])
		laser_segment_reflections.append(not visited.is_empty())
		if absorbed:
			if is_instance_valid(laser):
				laser.absorbed=true
				laser.contact_point=end
			break
		if reflector != null:
			if visited.size() >= 3: break
			visited.append(reflector)
			var normal: Vector2=reflection_normal
			if pressure_delta>0.0:
				if not reflector.has_meta("training_reflected"):
					record_action("laser_reflected")
					reflector.set_meta("training_reflected",true)
				if reflector.velocity.y < -35.0 and not reflector.has_meta("training_pushed"):
					record_action("laser_push")
					reflector.set_meta("training_pushed",true)
				var push := (direction-normal*0.7).normalized()
				reflector.velocity += push*180.0*pow(20.0/reflector.radius,2.0)*pressure_delta
				reflector.velocity=reflector.velocity.limit_length(550.0)
				reflector.player_deflected=true
				reflector.set_meta("redirect_source","laser_rock")
			direction=direction-2.0*direction.dot(normal)*normal
			if direction.y>0.0:
				direction=Vector2(normal.y,-normal.x)
				if direction.y>0.0: direction=-direction
			direction=direction.normalized()
		else:
			direction=Vector2(guarded.velocity).normalized()
		origin=end
		# The old safe-area HUD band is not a physical wall. Light continues
		# beyond the viewport and is clipped only by the actual screen edge.
		if origin.y < -24.0 or origin.y > arena.y+24.0 or origin.x < -30.0 or origin.x > arena.x+30.0: break
	return segments

## Credit the first actual laser contact, not an unrelated reflection elsewhere.
func laser_hit_source(at: Vector2, radius: float) -> String:
	for i in range(0,laser.beam_segments.size()-1,2):
		var clipped := clipped_shot_segment(laser.beam_segments[i],laser.beam_segments[i+1])
		if clipped.size()==2 and Geometry2D.get_closest_point_to_segment(at,clipped[0],clipped[1]).distance_to(at)<=radius+5.0:
			return "reflected_laser" if i/2<laser_segment_reflections.size() and laser_segment_reflections[i/2] else "laser"
	return "laser"

## Positive distance to the entry surface, or -1 if the ray misses the circle.
func ray_circle(origin: Vector2, direction: Vector2, center: Vector2, radius: float) -> float:
	var offset := origin-center
	var projection := offset.dot(direction)
	var discriminant := projection*projection-offset.length_squared()+radius*radius
	if discriminant < 0.0:
		return -1.0
	return maxf(0.0, -projection-sqrt(discriminant)) if offset.length() <= radius or -projection-sqrt(discriminant) >= 0 else -1.0

## Locate the first entry into the cockpit on the same bent path as the hit.
func shot_hull_contact(shot: Node2D) -> Vector2:
	var path: Array[Vector2] = shot.motion_segments
	if path.is_empty():
		path = [shot.previous_position, shot.position]
	for index in range(0, path.size() - 1, 2):
		var motion := path[index + 1] - path[index]
		var direction := motion.normalized()
		var entry := ray_circle(path[index], direction, ship.position, Ship.HIT_RADIUS + 3.0)
		if entry >= 0.0 and entry <= motion.length():
			return path[index] + direction * entry
	return ship.position

## Explicitly remove hostile actors/projectiles for emergency recovery; ordinary boss victory does not call this.
func clear_hazards() -> void:
	for enemy in enemies.duplicate():
		remove_enemy(enemy)
	for rock in asteroids.duplicate():
		remove_asteroid(rock)
	for shot in projectiles.duplicate():
		remove_projectile(shot)

## Animate background and transient particles outside physics; freeze all visual time while paused.
func presentation_effects_busy() -> bool:
	if comets.busy() or combat_presentation.busy(): return true
	if death_time > 0.0 or not electron_beam.detonations.is_empty() or not gravity_fields.collapses.is_empty() or not gravity_fields.exits.is_empty() or not gravity_fields.shockwaves.is_empty() or not particles.is_empty(): return true
	for age in impact_visual.ages:
		if age < impact_visual.DURATION: return true
	return false

func _process(delta: float) -> void:
	if resume_ready_time > 0.0:
		resume_ready_time = maxf(0.0, resume_ready_time - delta)
		interface.queue_redraw()
		if resume_ready_time == 0.0:
			sound.set_paused(false)
		return
	if tutorial.active and state == State.PLAYING:
		tutorial.animate_instructions(delta)
		tutorial.advance_transition(delta)
	if tutorial.active and tutorial.waiting and not tutorial.transitioning and not tutorial.resolving:
		return
	if state == State.TRANSITION:
		launch_age += delta
		var t := smoothstep(0.0,0.8,launch_age)
		ship.position = launch_from.lerp(cruise_position(),t)
		ship.scale = launch_scale.lerp(Vector2.ONE,t)
		ship.rotation = lerp_angle(launch_angle,0.0,t)
		ship.engine_burn.set_load(0.15+sin(t*PI)*0.3)
		ship.engine_burn.advance(delta)
		if launch_age>=0.8:
			state = State.PLAYING
			ship.target_position = ship.position
			if launch_tutorial: tutorial.begin(launch_essentials)
			elif launch_mission>=0: missions.begin(launch_mission)
			elif encounter == "practice":
				sound.set_boss_music(true)
				sound.play_effect("boss_warning")
			interface.refresh()
	elif state == State.MENU:
		ship.position = Vector2(arena.x*0.5+sin(visual_time*0.45)*7.0,arena.y*0.475+sin(visual_time*1.3)*9.0)
		ship.rotation = sin(visual_time*0.75)*0.035
		ship.engine_burn.set_load(0.12+sin(visual_time*2.0)*0.025)
		ship.engine_burn.advance(delta)
	if death_time > 0.0 and state != State.PAUSED:
		update_death_animation(delta)
	if state != State.PAUSED:
		update_flight_camera(delta)
		shake_time = maxf(0.0, shake_time - delta)
		shake_strength = move_toward(shake_strength, 0.0, delta * 24.0)
		visual_time += delta
		comets.advance_visuals(delta)
		combat.advance_tap_ripples(delta)
		flight_fog.step(delta)
		impact_visual.step(delta)
		combat_presentation.step(delta)
		shield_visual.step(delta)
		gravity_fields.visual_step(delta)
		# Sample cosmetic rolls between physics ticks on high-refresh screens.
		if ship.visible:
			ship.apply_dodge_attachments(Engine.get_physics_interpolation_fraction()/float(Engine.physics_ticks_per_second))
			ship.queue_redraw()
		sector_light = sector_light.slerp(target_light, 1.0-exp(-delta*0.035)).normalized()
		if state != State.PLAYING:
			ship.animate(delta)
		for i in range(particles.size() - 1, -1, -1):
			particles[i].life -= delta
			particles[i].position += particles[i].velocity * delta
			particles[i].velocity *= exp(-delta * 3.0)
			if particles[i].life <= 0:
				particles.remove_at(i)
	queue_redraw()
	interface.queue_redraw()
	refresh_space()

func _draw() -> void:
	if wing_fraction == 0.0 or boss_sector_left < 0.0 or state not in [State.PLAYING, State.PAUSED]:
		return
	var sector := boss_playfield()
	var bounds := flight_bounds()
	var glow := 0.32 + 0.12 * sin(visual_time * 5.0)
	for side in [-1.0, 1.0]:
		var edge := sector.position.x if side < 0.0 else sector.end.x
		var at: float = edge - side * 12.0
		for tick in range(7):
			var y := lerpf(bounds.position.y, bounds.end.y, float(tick) / 6.0)
			var length := 18.0 if tick in [0, 6] else 8.0
			draw_line(Vector2(at, y), Vector2(at - side * length, y), Color(1.0, 0.58, 0.25, glow), 2.0, true)
		draw_line(Vector2(at, bounds.position.y), Vector2(at, bounds.end.y), Color(1.0, 0.58, 0.25, glow * 0.5), 1.0, true)

## Synchronize background and refraction shader data with the current actors and visual clock.
func refresh_space() -> void:
	space_background.update_background(view_size, visual_time, self)
	space_background.sky_material.set_shader_parameter("sector_light", sector_light)
	space_background.sky_material.set_shader_parameter("light_period", float(bosses_defeated))
	var jitter := Vector2.ZERO
	if progress.screen_shake_enabled and not progress.reduced_effects and shake_time > 0.0:
		jitter = Vector2(sin(visual_time * 91.0), cos(visual_time * 73.0)) * shake_strength
	space_background.sky_material.set_shader_parameter("camera_jitter", jitter)
	space_folds.update_effects(self)
	flight_fog.refresh()
	gravity_fields.update_visuals()

## Move ordinary aliens or orbit guards, resolve swept ship contact, and fire aimed shots at per-enemy intervals.
func update_enemies(delta: float) -> void:
	var firing_view := visible_playfield()
	firing_view.position.x += Enemy.HIT_RADIUS
	firing_view.size.x -= Enemy.HIT_RADIUS * 2.0
	for enemy in enemies.duplicate():
		if not enemies.has(enemy):
			continue
		if shield_zap_if_close(enemy,enemy.position,enemy.position):
			continue
		if electron_beam.stunned(enemy) or combat.controls_actor(enemy):
			enemy.clear_attack_cue()
			continue
		if is_instance_valid(boss) and enemy.summoned:
			enemy.fold_origin = boss.body_position + Vector2(0, 42)
		if enemy.shield_guard:
			enemy.previous_position = enemy.position
			if is_instance_valid(boss):
				enemy.guard_angle += delta * 0.35
				var orbit: Vector2 = boss.body_position + Vector2(cos(enemy.guard_angle), sin(enemy.guard_angle)) * boss.guard_orbit_radii()
				enemy.position = enemy.position.move_toward(orbit, 240.0 * delta)
			enemy.queue_redraw()
		elif not formations.advance(enemy,delta):
			enemy.advance(delta, ship.position)
		if black_hole_traffic.affect(enemy,enemy.previous_position,delta):
			continue
		if enemy.motion_phase == "flight" and not enemy.has_meta("formation") and not enemy.has_meta("gravity_arrival"):
			enemy.position.x = clampf(enemy.position.x, 32.0, arena.x - 32.0)
		if shield_zap_if_close(enemy,enemy.previous_position,enemy.position):
			continue
		var closest := Geometry2D.get_closest_point_to_segment(ship.position, enemy.previous_position, enemy.position)
		if closest.distance_to(ship.position) < protected_contact_radius() + Enemy.HIT_RADIUS:
			handle_alien_collision(enemy, closest)
			if state != State.PLAYING:
				return
			continue
		enemy.update_escape_warning(delta,arena.y,enemy.get_meta("formation_committed",false))
		if enemy.position.y > arena.y + Enemy.HIT_RADIUS:
			record_action("alien_escaped")
			remove_enemy(enemy)
			continue
		# Consume events even offscreen, so side passages cannot queue a surprise
		# volley for the next entrance. Every formation member fires on a maneuver;
		# the difficulty lottery still controls ordinary timed shots.
		var maneuver: bool = enemy.consume_maneuver_shot() and not tutorial.active
		var visible_source := firing_view.has_point(enemy.position)
		var has_reaction_room: bool = enemy.position.distance_to(ship.position) >= 90.0
		var visible_maneuver: bool = maneuver and visible_source and has_reaction_room
		var timed_zone: bool = enemy.can_shoot and visible_source and has_reaction_room \
			and enemy.position.y > top_inset + 110.0 and enemy.position.y < cruise_position().y - 90.0
		var firing_allowed: bool = not gravity_is_active() and enemy.motion_phase == "flight"
		var timed_allowed := timed_zone and firing_allowed
		if timed_allowed:
			enemy.shot_timer -= delta
		enemy.update_attack_cue(timed_allowed, ship.position)
		if (visible_maneuver and firing_allowed) or (timed_allowed and enemy.shot_timer <= 0.0):
			fire_alien_shot(enemy, visible_maneuver)

## A turn/pause volley replaces a timed volley instead of stacking with it.
func fire_alien_shot(enemy: Node2D, maneuver: bool = false) -> void:
	var aim: Vector2 = enemy.shot_direction(ship.position, maneuver)
	spawn_hostile_shot(enemy.muzzle_position(),aim*(215.0 if enemy.summoned else 180.0))
	enemy.clear_attack_cue()
	enemy.shot_timer = enemy.authored_shot_interval/challenge_scale("shots") if enemy.authored_shot_interval>0.0 else rng.randf_range(2.0,3.4)*alien_shot_interval_scale()

## Delegate the current weapon pattern and return its cooldown to the held-control fire timer.
func fire_player_shot() -> float:
	if combat.gravity_blocks_control():
		return 0.17
	record_action("primary_shot")
	return weapons.fire(self)

## Legacy single-enemy volley helper; normal enemies now fire using their individual timers.
func fire_enemy_shot() -> void:
	var shooter = enemies[rng.randi_range(0, enemies.size() - 1)]
	# Modest horizontal aim: the player can read and dodge the trajectory.
	spawn_hostile_shot(shooter.muzzle_position(), Vector2(clampf((ship.position.x - shooter.position.x) * 0.24, -72, 72), 245))

## Register a fixed-speed hostile projectile; difficulty changes firing intervals rather than bullet speed.
func spawn_hostile_shot(at: Vector2, velocity: Vector2) -> void:
	var shot = Projectile.new()
	shot.hostile = true
	shot.position = at
	shot.previous_position = shot.position
	shot.velocity = velocity
	add_child(shot)
	projectiles.append(shot)

## Sweep projectiles through exposed targets in travel order, process splash damage, and free expired/offscreen shots.
func update_projectiles(delta: float) -> void:
	for shot in projectiles.duplicate():
		if not projectiles.has(shot):
			continue
		if not combat.hazards_protected() and shot.has_meta(ShieldDeflection.STATE):
			shot.remove_meta(ShieldDeflection.STATE)
		if is_instance_valid(shot.homing_target) and not shot.homing_target.is_queued_for_deletion():
			var aim: Vector2 = target_position(shot.homing_target,"boss" if shot.homing_target == boss else "enemy")
			shot.velocity = shot.velocity.normalized().lerp((aim-shot.position).normalized(), 1.0-exp(-delta*4.0)).normalized()*660.0
		bend_projectile(shot, delta)
		if shot.hostile and combat.hazards_protected():
			deflect_shield_projectile(shot, delta)
		shot.advance(delta)
		# Stop the physical sweep at the first core. Targets before it can still
		# take the hit; nothing on the far side can be damaged through a horizon.
		var core_hit := EnergyOptics.first_path_core(shot.motion_segments,gravity_fields.active_wells())
		if not core_hit.is_empty():
			shot.position=core_hit.at
			shot.motion_segments.resize(int(core_hit.segment)+2)
			shot.motion_segments[-1]=shot.position
		if shot.hostile:
			if shot.intersects(ship.position, combat.shield_radius() if combat.hazards_protected() else Ship.HIT_RADIUS + 3.0):
				if combat.hazards_protected():
					# The lens has already steered this shot before its swept move.
					# A late overlap (including a moving shield) stays protected while
					# the same continuous trajectory carries it away; never teleport.
					if not shot.has_meta("shield_contact"):
						shield_visual.hit_ripple(shot.position)
						shot.set_meta("shield_contact",true)
					shot.homing_target = null
					continue
				var contact := shot_hull_contact(shot) if lives == 1 else Vector2.INF
				remove_projectile(shot)
				damage_ship("Enemy fire destroyed your ship.", contact)
				if state != State.PLAYING:
					return
			elif not combat.hazards_protected():
				var path: Array = shot.motion_segments if not shot.motion_segments.is_empty() else [shot.previous_position,shot.position]
				ship.consider_near_miss(shot,path,0.0,Ship.HIT_RADIUS+3.0)
		else:
			var targets: Array[Dictionary] = []
			for rock in asteroids:
				if target_is_exposed(rock, "rock") and visible_shot_intersects_rock(shot, rock):
					targets.append({"actor": rock, "type": "rock", "at": rock.position})
			if is_instance_valid(boss) and target_is_exposed(boss, "boss") and visible_shot_intersects(shot, target_position(boss,"boss"), boss.hit_radius()):
				targets.append({"actor": boss, "type": "boss", "at": target_position(boss,"boss")})
			for enemy in enemies:
				if target_is_exposed(enemy, "enemy") and visible_shot_intersects(shot, enemy.position, Enemy.HIT_RADIUS):
					targets.append({"actor": enemy, "type": "enemy", "at": enemy.position})
			targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return shot_entry_distance(shot,a.at,target_radius(a.actor,a.type)) < shot_entry_distance(shot,b.at,target_radius(b.actor,b.type)))
			for target in targets:
				if not projectiles.has(shot):
					break
				var id: int = target.actor.get_instance_id()
				if shot.hit_ids.has(id):
					continue
				shot.hit_ids[id] = true
				damage_target(target.actor, target.type, shot.damage, "primary" if shot.kind in ["bullet", "plasma"] else "special")
				if shot.blast_radius > 0.0:
					detonate_rocket(target.at, shot.blast_radius, target.actor)
				if not shot.piercing:
					if projectiles.has(shot):
						remove_projectile(shot)
					break
		if state != State.PLAYING:
			return
		if projectiles.has(shot) and not core_hit.is_empty():
			resolve_core_projectile(shot,core_hit)
		if projectiles.has(shot) and (shot.expired or shot.position.y < -50 or shot.position.y > arena.y + 100 or shot.position.x < -80 or shot.position.x > arena.x + 80):
			remove_projectile(shot)

## A shield steers hostile projectiles onto a tangent while preserving speed.
func deflect_shield_projectile(shot: Node2D, delta: float) -> void:
	if ShieldDeflection.steer(shot,ship.position,combat.shield_radius(),delta,false):
		if combat.shield_time>0.0 and not shot.has_meta("shield_contact"):
			shield_visual.hit_ripple(ship.position+ship.position.direction_to(shot.position)*combat.shield_radius())
			shot.set_meta("shield_contact",true)
		shot.homing_target = null
		shot.queue_redraw()

## Partly visible targets are vulnerable. Only the actually visible swept shot
## segment can register a hit, so this does not restore offscreen spawn kills.
func target_is_exposed(actor: Node2D, kind: String) -> bool:
	if kind == "rock" and comets.protected_by_forge(actor): return false
	var at: Vector2 = target_position(actor,kind)
	var radius: float = target_radius(actor,kind)
	if kind == "boss" and actor.phase == "arrival":
		return false
	if kind == "boss" and actor.has_method("can_take_damage") and not actor.can_take_damage():
		return false
	var view := visible_playfield()
	var nearest := at.clamp(Vector2(view.position.x, playfield_top()), view.end)
	return nearest.distance_squared_to(at) <= radius*radius

## Liang–Barsky clipping gives collision a real on-screen segment even if a
## high-speed bullet crosses the boundary between physics frames.
func clipped_shot_segment(from: Vector2, to: Vector2) -> PackedVector2Array:
	var step := to-from
	var low := 0.0
	var high := 1.0
	var p := [-step.x,step.x,-step.y,step.y]
	var view := visible_playfield()
	var q := [from.x-view.position.x,view.end.x-from.x,from.y-playfield_top(),view.end.y-from.y]
	for i in range(4):
		if absf(p[i]) < 0.00001:
			if q[i] < 0.0: return PackedVector2Array()
		else:
			var t: float = q[i]/p[i]
			if p[i] < 0.0: low=maxf(low,t)
			else: high=minf(high,t)
			if low > high: return PackedVector2Array()
	return PackedVector2Array([from+step*low,from+step*high])

func visible_shot_intersects(shot: Node2D, at: Vector2, radius: float) -> bool:
	var segments: Array[Vector2] = []
	if shot.kind == "laser" and not shot.beam_segments.is_empty():
		segments.assign(shot.beam_segments)
	elif not shot.motion_segments.is_empty():
		segments.assign(shot.motion_segments)
	else:
		segments.assign([shot.previous_position,shot.position])
	for i in range(0,segments.size()-1,2):
		var clipped := clipped_shot_segment(segments[i],segments[i+1])
		if clipped.size() == 2 and Geometry2D.get_closest_point_to_segment(at,clipped[0],clipped[1]).distance_squared_to(at) <= pow(radius+(5.0 if shot.kind=="laser" else 0.0),2.0):
			return true
	return false

## Ore collision follows the visible cut outline, including inherited fragment
## scale. An invisible nominal-radius corner must never absorb a player's shot.
func visible_shot_intersects_rock(shot: Node2D, rock: Node2D) -> bool:
	var segments: Array[Vector2] = []
	if shot.kind == "laser" and not shot.beam_segments.is_empty():
		segments.assign(shot.beam_segments)
	elif not shot.motion_segments.is_empty():
		segments.assign(shot.motion_segments)
	else:
		segments.assign([shot.previous_position,shot.position])
	for i in range(0,segments.size()-1,2):
		var clipped := clipped_shot_segment(segments[i],segments[i+1])
		if clipped.size()==2 and rock.intersects_sweep(clipped[0],clipped[1],5.0 if shot.kind=="laser" else 0.0):
			return true
	return false

## Route damage by actor type while enforcing exposure and the boss's alien shield gate.
func damage_target(actor: Node2D, kind: String, amount: int, source: String = "other") -> void:
	if electron_beam.stunned(actor): return
	if not target_is_exposed(actor, kind):
		return
	if kind == "rock" and asteroids.has(actor):
		hit_asteroid(actor, amount, true, source)
	elif kind == "boss" and actor == boss:
		if not boss_is_shielded():
			boss.take_hit(amount)
	elif kind == "enemy" and enemies.has(actor):
		actor.health -= amount
		if actor.health <= 0:
			destroy_enemy(actor, true, source)
		else:
			combat_presentation.impact(actor.position,Color("93dfff"),0.65)

## Apply the rocket's area damage once per nearby target, excluding the target already hit directly.
func detonate_rocket(at: Vector2, radius: float, direct_target: Node2D) -> void:
	burst(at, Color("ffb86a"), 24)
	for enemy in enemies.duplicate():
		if enemy != direct_target and enemy.position.distance_to(at) <= radius + Enemy.HIT_RADIUS:
			damage_target(enemy, "enemy", 3)
	for rock in asteroids.duplicate():
		if rock != direct_target and rock.position.distance_to(at) <= radius + rock.collision_radius():
			damage_target(rock, "rock", 3)
	if is_instance_valid(boss) and boss != direct_target and target_position(boss,"boss").distance_to(at) <= radius + boss.hit_radius():
		damage_target(boss, "boss", 3)
	sound.play_effect("burst")

## Remove a shot from the active list before queueing deletion to keep same-frame iterations safe.
func remove_projectile(shot: Node2D) -> void:
	projectiles.erase(shot)
	shot.queue_free()

## Each tenth defeated small alien grants one drop, independent of swarm size.
func destroy_enemy(enemy: Node2D, award_gravity_charge: bool = true, source: String = "other") -> void:
	if not enemies.has(enemy):
		return
	missions.enemy_defeated(enemy,source)
	record_action("enemy_destroyed")
	if source == "reflected_laser":
		record_action("reflected_laser_kill")
	burst(enemy.position, enemy.tint, 18)
	if award_gravity_charge:
		combat.add_gravity_charge()
	combat.vibrate("enemy")
	maybe_drop_pickup(enemy.position, enemy.get_meta("opening_carrier", false))
	var broke_last_guard: bool = enemy.shield_guard and enemies.filter(func(candidate: Node2D) -> bool: return candidate.shield_guard).size() == 1
	remove_enemy(enemy, source != "ram")
	if broke_last_guard and is_instance_valid(boss):
		guard_break_time = 0.28
		burst(boss.body_position, Color("7bdfff"), 36)
		pickup_notice = "BOSS SHIELD BROKEN"
		pickup_notice_time = 1.2
	add_score(POINTS_PER_ENEMY)
	sound.play_effect("burst")

## Remove an alien without kill rewards; used for escape, contact, and explicit cleanup.
func remove_enemy(enemy: Node2D, intercepted: bool = false) -> void:
	if not enemies.has(enemy):
		return
	var group: Dictionary = enemy.drop_group
	if group.get("eligible", false):
		group.remaining -= 1
		group.all_intercepted = group.all_intercepted and intercepted
		if group.remaining == 0 and group.all_intercepted:
			record_action("clean_interceptions")
			add_score(150)
			if pickup_notice_time <= 0.0:
				pickup_notice = "FORMATION CLEARED  +150"
				pickup_notice_time = 1.3
	enemies.erase(enemy)
	enemy.queue_free()

## Contact discharges hull energy into the alien. Hazard protection deflects it
## instead; invulnerability prevents repeated life loss, not the impact visual.
func handle_alien_collision(enemy: Node2D, contact: Vector2 = Vector2.INF) -> void:
	if not enemies.has(enemy): return
	if combat.hazards_protected():
		zap_alien(enemy)
		return
	# The transient effect is also used during a lethal collision before the menu.
	impact_visual.play_collision(ship.position,enemy.position)
	destroy_enemy(enemy, true, "ram")
	damage_ship("An alien collided with your ship.", contact)

## Boss loot is exactly three pickups. Special weapons never enter swarm rolls.
func boss_drops(at: Vector2) -> void:
	while pickups.size() > 9:
		var oldest: Node2D = pickups.pop_front()
		oldest.queue_free()
	spawn_pickup(at+Vector2(-46,0), "electron" if rng.randf() < 0.30 else "laser", true)
	spawn_pickup(at, "weapon", true)
	spawn_pickup(at+Vector2(46,0), "shield" if rng.randf() < minf(1.0,challenge_scale("shield")) else "life", true)

## Each tenth alien supplies one support drop. Higher primary tiers remain
## possible; laser/electron rewards require a boss or a clean large-rock family.
func guaranteed_drop(at: Vector2, first_weapon: bool = false) -> void:
	if pickups.size() >= 12:
		var oldest: Node2D = pickups.pop_front()
		oldest.queue_free()
	var pickup := spawn_pickup(at, "weapon" if first_weapon or rng.randf() < 0.50 else "life")
	if first_weapon and is_instance_valid(pickup):
		opening_weapon_delivered = true
		pickup.velocity.y = 144.0

## Count across swarms so small groups cannot repeatedly trigger bonus drops.
## Boss and complete asteroid-family rewards have their own unchanged rules.
func maybe_drop_pickup(at: Vector2, opening_carrier: bool = false) -> void:
	if missions.active: return # Authored levels supply their own equipment.
	var needs_first_weapon: bool = encounter == "endless" and not opening_weapon_delivered and weapons.level == 0
	if opening_carrier and needs_first_weapon:
		guaranteed_drop(at, true)
	kills_since_drop += 1
	if kills_since_drop >= maxi(1,roundi(10.0/challenge_scale("drops"))):
		kills_since_drop = 0
		guaranteed_drop(at, needs_first_weapon and not opening_weapon_delivered)

## Create a bounded collectible inside the horizontal playfield; collection is handled separately.
func spawn_pickup(at: Vector2, kind: String, exact: bool = false) -> Node2D:
	if pickups.size() >= 12:
		return null
	var pickup = Pickup.new()
	if not exact and kind == "life" and rng.randf() < 0.25:
		kind = "missiles"
	# Remaining support drops are 3:1 hull to shield. Special weapons are
	# awarded explicitly by boss_drops() or finish_asteroid_family().
	if not exact and kind == "life" and rng.randf() < 0.25*challenge_scale("shield"):
		kind = "shield"
	pickup.kind = kind
	pickup.position = Vector2(clampf(at.x, 30.0, arena.x - 30.0), maxf(at.y, playfield_top()+20.0))
	pickup.previous_position = pickup.position
	pickup.phase = rng.randf_range(0.0, TAU)
	add_child(pickup)
	pickups.append(pickup)
	return pickup

## Drift and magnetize drops, then collect using swept collision; suspend collection during tap-only gravity.
func update_pickups(delta: float) -> void:
	# Drops wait while gravity replaces steering with tapping.
	if combat.gravity_blocks_control():
		return
	for pickup in pickups.duplicate():
		if combat.controls_actor(pickup):
			continue
		pickup.advance(delta)
		if pickup.position.distance_to(ship.position) < 135.0:
			pickup.position = pickup.position.move_toward(ship.position, 210.0 * delta)
		var closest := Geometry2D.get_closest_point_to_segment(ship.position, pickup.previous_position, pickup.position)
		if closest.distance_to(ship.position) <= Ship.HIT_RADIUS + Pickup.HIT_RADIUS:
			collect_pickup(pickup)
		elif pickup.position.y > arena.y + 45.0:
			pickups.erase(pickup)
			pickup.queue_free()

## Apply a hull repair or weapon tier, award surplus points, and update feedback without altering bullet cadence.
func collect_pickup(pickup: Node2D) -> void:
	if not pickups.has(pickup):
		return
	record_action("pickup_"+pickup.kind)
	if pickup.kind == "missiles":
		combat.missiles = mini(99,combat.missiles+5)
		pickup_notice = "TARGETED CANNONS +5"
	elif pickup.kind == "shield":
		combat.shield_time = 10.0
		pickup_notice = "SHIELD · 10 SECONDS"
	elif pickup.kind == "electron":
		combat.collect_electron()
		pickup_notice = "ELECTRON BEAM STORED"
	elif pickup.kind == "laser":
		combat.collect_laser()
		pickup_notice = "LASER STORED · 10 SECONDS"
	elif pickup.kind == "life":
		if lives < MAX_LIVES:
			lives += 1
			ship.set_hull_health(lives)
			pickup_notice = "HULL RESTORED +1"
		else:
			add_score(100)
			pickup_notice = "FULL HULL  +100"
	else:
		if combat.laser_active:
			weapons.level = combat.previous_weapon
		if weapons.level < WeaponSystem.MAX_LEVEL:
			weapons.upgrade()
			shot_timer = 0.0
			pickup_notice = weapons.weapon_name() + " ONLINE"
		else:
			add_score(150)
			pickup_notice = "MAX WEAPON  +150"
		if combat.laser_active:
			combat.previous_weapon = weapons.level
			weapons.level = 3
	pickup_notice_time = 2.0
	burst(pickup.position, Color("7cf3b7") if pickup.kind == "life" else Color("ffc56e"), 14)
	pickups.erase(pickup)
	pickup.queue_free()
	sound.play_effect("pickup")
	interface.refresh()

## Add points to the run and update the in-memory endless high score.
func add_score(points: int) -> void:
	score += points
	if encounter == "endless":
		progress.record_score(flight_record_key(), score)

## Legacy developer selector; the public title screen always launches endless flight.
func select_mode(mode: String) -> void:
	selected_mode = mode
	interface.refresh()

## Create a rock with size-based durability plus progression, optionally starting an offscreen tethered pull.
func spawn_asteroid(at: Vector2, velocity: Vector2, radius: float, health: int = 0, fold_origin: Vector2 = Vector2.INF, aim_offset: Vector2 = Vector2.ZERO, material_kind: String = "") -> Node2D:
	var rock = Asteroid.new()
	rock.position = at
	rock.previous_position = at
	rock.velocity = velocity
	rock.radius = radius
	rock.visual_kind = material_kind
	rock.visual_seed = rng.randi()
	if health <= 0:
		health = (5 if radius < 26.0 else (8 if radius < 37.0 else 12)) + floori(bosses_defeated / 2.0)
	rock.health = health
	if radius >= 37.0:
		rock.reward_family = {"remaining": 1, "eligible": true, "rewarded": false}
	rock.spin = rng.randf_range(-2, 2)
	if fold_origin != Vector2.INF:
		rock.begin_pull(fold_origin, aim_offset)
	add_child(rock)
	asteroids.append(rock)
	return rock

## Comets use the existing ore physics and targeting, with their own finite
## breakup family. Ordinary rocks and their primary-only rewards stay separate.
func spawn_comet(at: Vector2, velocity: Vector2, radius: float, health: int = 0) -> Node2D:
	# Pending blasts reserve a slot too, so an accepted nucleus never loses its
	# explosion when a crowded shower fills the physics budget.
	if asteroids.filter(func(rock: Node2D) -> bool: return rock is Comet).size()+comets.pending.size() >= comets.MAX_COMETS: return null
	var rock := Comet.new()
	rock.position = at
	rock.previous_position = at
	rock.velocity = velocity
	rock.radius = radius
	rock.health = health if health > 0 else (3 if radius < 26.0 else (5 if radius < 37.0 else 8))
	rock.visual_seed = rng.randi()
	rock.spin = rng.randf_range(-1.5,1.5)
	rock.blast_family = comets.family()
	add_child(rock)
	asteroids.append(rock)
	return rock

## Advance rocks, keep live-boss anchors aligned, and resolve swept ship contact or offscreen removal.
func update_asteroids(delta: float) -> void:
	for rock in asteroids.duplicate():
		if not asteroids.has(rock):
			continue
		if not combat.hazards_protected() and rock.has_meta(ShieldDeflection.STATE):
			rock.remove_meta(ShieldDeflection.STATE)
		if electron_beam.stunned(rock) or combat.controls_actor(rock):
			continue
		# Asteroids keep inertia: gravity bends their flight permanently and never
		# enters them into the surviving ships' return-position dictionary.
		for well in lingering_wells:
			if well is PlayerWell and well.holds_steering():
				rock.motion_phase = "flight"
				rock.velocity += (well.well_position - rock.position).normalized() * 90.0 * delta
				if delta > 0.0:
					rock.player_deflected = true
					rock.set_meta("redirect_source","gravity_rock")
		if is_instance_valid(boss) and boss.kind == "asteroid":
			rock.fold_origin = boss.body_position + Vector2(0, 42)
		var shield_steering := false
		if combat.hazards_protected() and rock.motion_phase=="flight":
			shield_steering = ShieldDeflection.steer(rock,ship.position,combat.shield_radius(),delta,true)
			if shield_steering:
				rock.player_deflected = true
				if rock is Comet: rock.emerging = false
				if combat.shield_time>0.0 and not rock.has_meta("shield_contact"):
					shield_visual.hit_ripple(ship.position+ship.position.direction_to(rock.position)*combat.shield_radius())
					rock.set_meta("shield_contact",true)
		rock.advance(delta, ship.position)
		if black_hole_traffic.affect(rock,rock.previous_position,delta):
			continue
		if shield_steering and combat.shield_time>0.0 and rock.velocity.y < -20.0:
			rock.set_meta("redirect_source","shield_rock")
			if not rock.has_meta("shield_returned"):
				record_action("shield_return")
				sound.play_effect("shield_return")
				rock.set_meta("shield_returned",true)
		var swallowed := false
		for well in lingering_wells:
			if well is PlayerWell and well.holds_steering() and rock.position.distance_to(well.well_position) < gravity_fields.core_radius(well)*(29.0/31.0):
				hit_asteroid(rock, rock.health, false, "absorbed")
				swallowed = true
				break
		if swallowed:
			continue
		if rock.player_deflected and resolve_deflected_rock(rock):
			continue
		# Test relative motion against the currently rendered outline. Rock
		# translation becomes an equal and opposite sweep of the ship core.
		var relative_start: Vector2 = ship.position+rock.position-rock.previous_position
		if rock.intersects_sweep(relative_start,ship.position,protected_contact_radius()):
			if combat.hazards_protected():
				if not rock.has_meta("shield_contact"):
					shield_visual.hit_ripple(rock.position)
					rock.set_meta("shield_contact",true)
				rock.player_deflected=true
				continue
			if rock is Comet:
				hit_asteroid(rock,rock.health)
				comets.resolve()
			else:
				remove_asteroid(rock)
				var contact: Vector2 = ship.position + ship.position.direction_to(rock.position) * Ship.HIT_RADIUS
				instant_loss("An asteroid struck your ship.", contact)
			if state != State.PLAYING:
				return
		elif rock.motion_phase == "flight" and (rock.position.y > arena.y + 80 or rock.position.y < -140 or rock.position.x < -140 or rock.position.x > arena.x + 140):
			remove_asteroid(rock)
		elif not combat.hazards_protected():
			ship.consider_near_miss(rock,[rock.previous_position,rock.position],rock.collision_radius(),Ship.HIT_RADIUS)

## Redirected ore is a player weapon until destroyed. Resolve one impact and
## fracture immediately, preventing a single overlap from draining boss HP.
func resolve_deflected_rock(rock: Node2D) -> bool:
	for enemy in enemies.duplicate():
		if not target_is_exposed(enemy,"enemy"): continue
		if rock.intersects_sweep(enemy.position+rock.position-rock.previous_position,enemy.position,Enemy.HIT_RADIUS):
			if not rock is Comet:
				destroy_enemy(enemy,true,str(rock.get_meta("redirect_source","other")))
			hit_asteroid(rock,rock.health)
			if rock is Comet: comets.resolve()
			return true
	if is_instance_valid(boss) and target_is_exposed(boss,"boss"):
		var contact_center: Vector2 = boss.body_position if boss_is_shielded() else target_position(boss,"boss")
		if rock.intersects_sweep(contact_center+rock.position-rock.previous_position,contact_center,boss.shield_radius() if boss_is_shielded() else boss.hit_radius()):
			var target := boss
			var health_before: float = target.health
			var shield_return: bool = not rock is Comet and rock.get_meta("redirect_source", "") == "shield_rock"
			if boss.kind == "asteroid" and not boss_is_shielded() and rock.get_meta("redirect_source", "") == "shield_rock":
				boss.expose_core()
			damage_target(boss,"boss",3)
			if shield_return and target.health < health_before:
				record_action("boss_rock_return")
			hit_asteroid(rock,rock.health)
			return true
	return false

## Only weapon/shockwave destruction fractures ore. Absorbed rocks vanish whole.
## Removing the parent first prevents same-frame hits from duplicating its reward.
func hit_asteroid(rock: Node2D, amount: int = 1, allow_split: bool = true, source: String = "other") -> void:
	if electron_beam.stunned(rock): return
	if not is_instance_valid(rock) or not asteroids.has(rock):
		return
	if amount <= 0:
		return
	if not rock.reward_family.is_empty() and source != "primary":
		rock.reward_family.eligible = false
	rock.health -= amount
	rock.flash = 0.08
	if rock.health > 0:
		combat_presentation.impact(rock.position,Color("a9dcf2") if rock.visual_kind=="ice" else Color("ffc88d"),0.55)
	if rock.health <= 0:
		if rock is Comet:
			comets.destroy(rock,allow_split,source)
			return
		combat.vibrate("enemy")
		burst(rock.position, Color("76dfff") if rock.visual_kind == "ice" else Color("ffb16b"), 15)
		remove_asteroid(rock, true)
		if allow_split and rock.radius >= 26.0:
			fracture_asteroid(rock)
		finish_asteroid_family(rock.reward_family, rock.position)
		add_score(25)
		sound.play_effect("burst")

## A two-generation breakup stays finite: large -> two medium -> four small.
## Opposite lateral impulses preserve average momentum. New pieces begin inside
## the old footprint and fly freely, even when their parent was held by a boss.
func fracture_asteroid(rock: Node2D) -> void:
	var child_radius := 31.0 if rock.radius >= 37.0 else 20.0
	var travel: Vector2 = rock.velocity
	var side := travel.normalized().orthogonal() if travel.length_squared() > 1.0 else Vector2.RIGHT
	var offset: float = maxf(0.0, rock.radius - child_radius) * 0.65
	var parts: Array[Dictionary] = rock.fracture_parts(side)
	for direction in [-1.0, 1.0]:
		var child := spawn_asteroid(rock.position + side * offset * direction,
			travel + side * 62.0 * direction, child_radius, 0, Vector2.INF, Vector2.ZERO, rock.visual_kind)
		child.rotation = rock.rotation + direction * 0.3
		child.spin = rock.spin + direction * 0.65
		child.inherit_fragment(parts[0 if direction < 0.0 else 1])
		child.player_deflected = rock.player_deflected
		child.reward_family = rock.reward_family
		if not child.reward_family.is_empty():
			child.reward_family.remaining += 1

## Remove a rock from the update list before scheduling its node for deletion.
func remove_asteroid(rock: Node2D, weapon_destroyed: bool = false) -> void:
	if weapon_destroyed: record_action("rock_destroyed")
	if not asteroids.has(rock): return
	if not rock.reward_family.is_empty():
		rock.reward_family.remaining -= 1
		if not weapon_destroyed: rock.reward_family.eligible = false
	asteroids.erase(rock)
	rock.queue_free()

## A family earns exactly one boss-only special after its last small piece.
## Losing, swallowing or specially damaging any ancestor disqualifies all heirs.
func finish_asteroid_family(family: Dictionary, at: Vector2) -> void:
	if family.is_empty() or family.remaining != 0 or not family.eligible or family.rewarded:
		return
	family.rewarded = true
	if pickups.size() >= 12:
		var oldest: Node2D = pickups.pop_front()
		oldest.queue_free()
	spawn_pickup(at,"electron" if rng.randf()<0.30 else "laser",true)
	burst(at,Color("a8eaff"),28)
	sound.play_effect("pickup")

## Gravity cores and unshielded edges end the run regardless of remaining hull lives.
func lose_ship(reason: String) -> void:
	if state != State.PLAYING or combat.shield_time > 0.0 or recoil_time > 0.0:
		return
	lives = 0
	ship.visible = false
	loss_reason = reason
	burst(ship.position, Color("ff816f"), 42)
	sound.play_effect("hull_hit")
	finish_run(false)

## Ordinary shots and alien collisions cost one of the three refillable hull lives.
func damage_ship(reason: String = "Enemy fire destroyed your ship.", contact: Vector2 = Vector2.INF) -> void:
	if state != State.PLAYING or (tutorial.active and tutorial.resolving) or ship.invulnerable > 0.0 or combat.hazards_protected():
		return
	combat.vibrate("hit")
	record_action("hull_hit")
	lives -= 1
	if combat.laser_active:
		combat.previous_weapon = WeaponSystem.downgraded_level(combat.previous_weapon)
	else:
		weapons.level = WeaponSystem.downgraded_level(weapons.level)
	ship.weapon_level = weapons.level
	ship.set_hull_health(lives)
	damage_flash = 0.6
	burst(ship.position, Color("ff816f"), 28)
	sound.play_effect("hull_hit")
	if lives == 0:
		loss_reason = reason
		death_contact = contact
		ship.visible = false
		finish_run(false)
		return
	ship.invulnerable = 1.6
	for shot in projectiles.duplicate():
		if shot.hostile:
			remove_projectile(shot)

## Compatibility query: weapon upgrades never grant additional lives.
func use_emergency_life() -> bool:
	# Kept as a compatibility query for older tooling; upgrades are never lives.
	return false

## End a lost run and save records; the legacy win path delegates to endless boss victory handling.
func finish_run(won: bool) -> void:
	if tutorial.active:
		tutorial.practice_loss()
		return
	if state != State.PLAYING:
		return
	if won:
		if is_instance_valid(boss):
			defeat_boss(boss)
		return
	record_failure()
	state = State.LOST
	update_laser(0.0)
	sound.silence()
	combat.stop_haptics()
	start_death_animation()
	pointer_id = -1
	for shot in projectiles.duplicate():
		remove_projectile(shot)
	progress.save()
	interface.refresh()

## Surviving a failed objective is still a failed run. Share the same feedback
## with lethal losses and count it exactly once, even if both happen together.
func record_failure() -> void:
	if failure_recorded or tutorial.active or encounter == "practice": return
	failure_recorded = true
	loss_sequence += 1
	loss_quip = Difficulty.LOSS_LINES[(loss_sequence-1)%Difficulty.LOSS_LINES.size()]
	var mode := "mission" if encounter == "mission" else "endless"
	var first_boss_loss := mode == "endless" and bosses_defeated == 0 and not last_boss_reached.is_empty()
	progress.early_losses[mode] = int(progress.early_losses[mode])+1 if elapsed < 35.0 or first_boss_loss else 0
	suggest_difficulty = progress.early_losses[mode]>=3 and Difficulty.rank(run_difficulty)>0 and not progress.difficulty_hint_shown[mode]
	if suggest_difficulty: progress.difficulty_hint_shown[mode] = true
	progress.save()

## One distant light source moves gradually between sectors, never snapping
## the illumination of an already visible planet after a boss dies.
func choose_sector_light() -> void:
	var angle := rng.randf_range(0.0, TAU)
	target_light = Vector3(cos(angle), sin(angle), rng.randf_range(0.3, 1.8)).normalized()

## Freeze gameplay but delay the menu for a distinct, cause-specific destruction.
func start_death_animation() -> void:
	death_time = death_visual.DURATION
	death_origin = ship.position
	death_target = ship.position
	death_radius = 31.0
	death_synthetic = false
	death_hole_color = Color("a45cff")
	var reason := loss_reason.to_lower()
	death_is_gravity = "black" in reason
	var cause := "black" if death_is_gravity else ("white" if "white" in reason else ("asteroid" if "asteroid" in reason else ("ram" if "collided" in reason or "ram" in reason else "shot")))
	if death_is_gravity:
		var nearest := INF
		for well in gravity_fields.active_wells():
			var distance: float = ship.position.distance_to(well.well_position)
			if well.kind == "black" and distance < nearest:
				nearest = distance
				death_target = well.well_position
				death_radius = gravity_fields.core_radius(well)
				death_hole_color = well.hole_color
		# Finish the collapse even if the matching field has already closed.
		if nearest == INF:
			death_radius = 3.0
			death_synthetic = true
		else:
			death_contact = death_target + death_target.direction_to(death_origin) * death_radius
	elif cause == "white":
		var bounds := physical_playfield()
		var edge := death_origin.clamp(bounds.position, bounds.end)
		var edges := [edge.x - bounds.position.x, bounds.end.x - edge.x, edge.y - bounds.position.y, bounds.end.y - edge.y]
		match edges.find(edges.min()):
			0: edge.x = bounds.position.x + 5.0
			1: edge.x = bounds.end.x - 5.0
			2: edge.y = bounds.position.y + 5.0
			3: edge.y = bounds.end.y - 5.0
		death_contact = edge
	ship.invulnerable = 0.0
	combat.cancel()
	particles.clear()
	combat_presentation.clear()
	death_visual.begin(cause)

## Advance only debris and presentation after death; all collisions are frozen.
func update_death_animation(delta: float) -> void:
	death_time = maxf(0.0, death_time-delta)
	if death_synthetic:
		death_radius = lerpf(3.0,31.0,clampf((death_visual.DURATION-death_time)/0.8,0,1))
	for well in gravity_fields.active_wells():
		well.animation_time += delta
		well.queue_redraw()
	death_visual.step(delta)
	ship.visible = false
	if death_time == 0.0:
		interface.refresh()

## Freeze gameplay and sound while releasing the active drag to avoid stale input.
func pause_run() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	resume_ready_time = 0.0
	if tutorial.active: tutorial.hide()
	combat.cancel()
	pointer_id = -1
	ship.target_position = ship.position
	sound.set_paused(true)
	combat.stop_haptics()
	progress.save()
	interface.refresh()

## Return from pause without restarting the encounter and re-enable the appropriate audio loop.
func resume_run(ready: bool = false) -> void:
	if state != State.PAUSED:
		return
	if tutorial.active: tutorial.show()
	state = State.PLAYING
	resume_ready_time = RESUME_READY_SECONDS if ready and not (tutorial.active and tutorial.waiting) else 0.0
	sound.set_paused(resume_ready_time > 0.0)
	pointer_id = -1
	interface.refresh()

## Music and effects share the same pause state but save independently.
func toggle_sound() -> void:
	progress.sound_enabled = not progress.sound_enabled
	sound.effects_enabled = progress.sound_enabled
	sound.sync_enabled()
	progress.save()
	interface.refresh()

func toggle_music() -> void:
	progress.music_enabled = not progress.music_enabled
	sound.music_enabled = progress.music_enabled
	sound.sync_enabled()
	progress.save()
	interface.refresh()

func toggle_reduced_effects() -> void:
	progress.reduced_effects = not progress.reduced_effects
	combat_presentation.reduced_effects = progress.reduced_effects
	if progress.reduced_effects:
		shake_time = 0.0
		shake_strength = 0.0
	progress.save()
	refresh_space()
	interface.refresh()

## Persist haptics independently of sound; disable any queued second hit pulse.
func toggle_vibration() -> void:
	progress.vibration_enabled = not progress.vibration_enabled
	combat.haptic_followup = 0.0
	if not progress.vibration_enabled:
		combat.stop_haptics()
	progress.save()
	interface.refresh()

## Accessibility toggles persist independently, so reducing one intense effect
## does not flatten every other part of the presentation.
func toggle_screen_shake() -> void:
	progress.screen_shake_enabled = not progress.screen_shake_enabled
	if not progress.screen_shake_enabled:
		shake_time = 0.0
		shake_strength = 0.0
	progress.save()
	interface.refresh()

func toggle_laser_brightness() -> void:
	progress.laser_brightness = 0.45 if progress.laser_brightness > 0.7 else 1.0
	progress.save()
	interface.refresh()

func toggle_distortion() -> void:
	progress.distortion_strength = 0.4 if progress.distortion_strength > 0.7 else 1.0
	progress.save()
	interface.refresh()

## Unprotected asteroid impact ends the run regardless of remaining hull lives.
func instant_loss(reason: String, contact: Vector2 = Vector2.INF) -> void:
	if state != State.PLAYING or combat.shield_time > 0.0 or recoil_time > 0.0:
		return
	lives = 0
	ship.visible = false
	loss_reason = reason
	death_contact = contact
	combat.vibrate("hit")
	burst(ship.position, Color("ff816f"), 42)
	sound.play_effect("hull_hit")
	finish_run(false)

## Prepare natural gravity curvature before collision, with triple-strength
## matter attraction/repulsion and no forced orbital capture or homing reset.
func bend_projectile(shot: Node2D, delta: float) -> void:
	shot.gravity_wells=gravity_fields.active_wells()
	var motion := EnergyOptics.projectile_motion(shot.position,shot.velocity,delta,shot.gravity_wells)
	shot.motion_segments=motion.path
	shot.velocity=motion.velocity
	shot.planned_velocity=shot.velocity
	shot.queue_redraw()

## Light keeps its constant travel speed while its direction bends strongly.
## Only near passes curve; an actual horizon crossing is absorbed by the trace.
func curved_velocity(at: Vector2, velocity: Vector2, delta: float, wells: Array) -> Vector2:
	var speed := velocity.length()
	if speed < 0.01: return velocity
	var acceleration := Vector2.ZERO
	for well in wells:
		if well.kind != "black": continue
		var offset: Vector2=well.well_position-at
		var distance := offset.length()
		var reach := maxf(460.0,gravity_fields.core_radius(well)+180.0)
		if distance < 1.0 or distance > reach: continue
		acceleration += offset.normalized()*9200.0*pow(1.0-distance/reach,2.0)
	var bent := (velocity+acceleration.limit_length(14000.0)*delta).normalized()*speed
	return EnergyOptics.white_velocity(at,bent,delta,wells)

## Append bounded short-lived particles; the cap prevents explosion-heavy weapons from growing work without limit.
func burst(at: Vector2, tint: Color, count: int) -> void:
	combat_presentation.burst(at,tint,count)
	if count >= 28 and progress.screen_shake_enabled and not progress.reduced_effects:
		shake_time = maxf(shake_time, 0.18)
		shake_strength = maxf(shake_strength, minf(7.0, count * 0.12))
	var debris_kind := "rock" if tint.r > 0.65 and tint.g > 0.55 and tint.b < 0.7 else ("energy" if tint.b > tint.r * 1.15 else "armor")
	for i in range(mini(count, maxi(0, 256 - particles.size()))):
		var duration := rng.randf_range(0.25, 0.75)
		particles.append({"position": at, "velocity": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40, 220),
			"life": duration, "duration": duration, "tint": tint, "radius": rng.randf_range(1.5, 4.0), "kind": debris_kind, "spin": rng.randf_range(-5.0, 5.0)})

## Release is captured before GUI handling so lifting over a button cannot leave
## firing latched. Presses still pass through the GUI before gameplay sees them.
func _input(event: InputEvent) -> void:
	if tutorial.active and tutorial.transitioning: return
	if tutorial.active and state == State.PLAYING and tutorial.waiting: return
	if state != State.PLAYING:
		return
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.pressed and combat.owns_pointer(-3):
		combat.release(-3, ship.position)
		get_viewport().set_input_as_handled()
		return
	if resume_ready_time == 0.0 and interface.route_special_touch(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and not event.pressed and combat.owns_pointer(event.index):
		combat.release(event.index, screen_to_world(event.position), event.canceled)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and combat.owns_pointer(-2):
		combat.release(-2, screen_to_world(event.position))
		get_viewport().set_input_as_handled()

## Menus own their clicks; remaining input enters the exclusive gesture controller.
func _unhandled_input(event: InputEvent) -> void:
	if state == State.LOST and interface.frontend.presentation_busy(): return
	if state == State.PAUSED and interface.frontend.effective_page() == "paused":
		if (event is InputEventScreenTouch and not event.pressed) or (event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION):
			var over_icon := false
			for index in [1,2]:
				over_icon = over_icon or interface.frontend.buttons[index].get_global_rect().has_point(event.position)
			if not over_icon: resume_run(true)
			return
	if tutorial.active and (tutorial.transitioning or tutorial.waiting): return
	if state == State.MENU and interface.frontend.page == "home" and not has_node("MattitStudio"):
		if (event is InputEventScreenTouch and not event.pressed) or (event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION):
			begin_launch()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_P]:
			if state == State.PLAYING:
				pause_run()
			elif state == State.PAUSED:
				interface.frontend.page = "home"
				resume_run(true)
		elif event.keycode in [KEY_ENTER, KEY_SPACE] and state in [State.MENU, State.LOST, State.WON]:
			if interface.frontend.effective_page() in ["home", "lost", "practice_report"]:
				interface.frontend.activate(0)
		elif event.keycode == KEY_SPACE and state == State.PLAYING and gravity_is_active():
			combat.press(-3, ship.position)
	if state != State.PLAYING:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			combat.press(event.index, screen_to_world(event.position))
		else:
			combat.release(event.index, screen_to_world(event.position), event.canceled)
	elif event is InputEventScreenDrag:
		combat.move(event.index, screen_to_world(event.position))
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			combat.press(-2, screen_to_world(event.position))
		else:
			combat.release(-2, screen_to_world(event.position))
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		combat.move(-2, screen_to_world(event.position))

## Apply finger displacement to the steering target instead of teleporting the ship beneath the finger.
func drag_to(screen_at: Vector2) -> void:
	var displacement := screen_at - previous_pointer
	var bounds := flight_bounds()
	ship.record_swipe(displacement)
	ship.target_position = (ship.target_position + displacement).clamp(bounds.position, bounds.end)
	previous_pointer = screen_at

## Pause when the application loses focus or moves to the background.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		if is_instance_valid(combat): combat.stop_haptics()
		if is_instance_valid(interface) and interface.is_inside_tree():
			pause_run()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		progress.save()

## No invisible HUD band: targets under the safe-area score are still playable.
func playfield_top() -> float:
	# Safe-area padding belongs to controls, never to light, hits or world bounds.
	return 0.0

## The inventory controller spends a charge only when there is a valid chain.
func fire_electron() -> bool:
	return electron_beam.fire()

## Electron chains share the same core exclusion geometry as continuous light.
func route_energy_link(from: Vector2,to: Vector2) -> Array[Vector2]:
	return EnergyOptics.route(from,to,gravity_fields.active_wells())

## White paths are already smoothly excluded before collision; this is only
## the safety case for a core appearing exactly over a live projectile.
func resolve_core_projectile(shot: Node2D, hit: Dictionary) -> void:
	var well: Node2D = hit.well
	if well.kind == "black":
		remove_projectile(shot)
		return
	var safe := EnergyOptics.white_safe_step(shot.previous_position,shot.position,shot.velocity,[well])
	shot.position=safe.point
	shot.previous_position=shot.position
	shot.motion_segments.clear()
	shot.velocity=safe.velocity
	shot.homing_target=null
	shot.queue_redraw()

## Sort sweeps by the first visible surface, not target centers: the near face
## of a large edge asteroid must win over a smaller alien farther down the ray.
func target_radius(actor: Node2D,kind: String) -> float:
	return actor.hit_radius() if kind == "boss" else (actor.collision_radius() if kind == "rock" else Enemy.HIT_RADIUS)

## A capital ship's exposed reactor is distinct from its large armor anchor.
## All weapon collision and targeting share this position.
func target_position(actor: Node2D,kind: String) -> Vector2:
	if kind=="boss":
		return actor.damage_position() if actor.has_method("damage_position") else actor.body_position
	return actor.position

func shot_entry_distance(shot: Node2D,at: Vector2,radius: float) -> float:
	var segments: Array[Vector2]=shot.motion_segments
	if segments.is_empty(): segments=[shot.previous_position,shot.position]
	var traveled := 0.0
	for index in range(0,segments.size()-1,2):
		var clipped := clipped_shot_segment(segments[index],segments[index+1])
		if clipped.size() == 2:
			var length := clipped[0].distance_to(clipped[1])
			var direction := (clipped[1]-clipped[0]).normalized()
			var hit := ray_circle(clipped[0],direction,at,radius)
			if hit >= 0.0 and hit <= length: return traveled+segments[index].distance_to(clipped[0])+hit
		traveled+=segments[index].distance_to(segments[index+1])
	return INF

## Physical deflection follows the visible dome, including enlarged upgrades.
func protected_contact_radius() -> float:
	return combat.shield_radius() if combat.hazards_protected() else Ship.HIT_RADIUS

## The silhouette reaches one pixel outside the shield before the discharge.
## Sweep the path to catch a fast alien crossing the ring between frames.
func shield_zap_if_close(enemy: Node2D, from: Vector2, to: Vector2) -> bool:
	if not combat.hazards_protected() or not enemies.has(enemy): return false
	var contact := Geometry2D.get_closest_point_to_segment(ship.position,from,to)
	var hull_extent: float = Enemy.Artwork.size_for().x*0.5
	if contact.distance_to(ship.position) > combat.shield_radius()+hull_extent+1.0:
		return false
	zap_alien(enemy,contact)
	return true

## Shield kills are immediate and happen before an alien can escape and fire.
## The bolt starts at the dome rather than incorrectly emerging from the gun.
func zap_alien(enemy: Node2D, contact: Vector2 = Vector2.INF) -> void:
	if not enemies.has(enemy): return
	var at: Vector2 = enemy.position if contact == Vector2.INF else contact
	var radial: Vector2 = (at-ship.position).normalized()
	if radial == Vector2.ZERO: radial=Vector2.UP
	var rim: Vector2 = ship.position+radial*combat.shield_radius()
	impact_visual.play_zap(rim,enemy.position)
	shield_visual.hit_ripple(rim)
	destroy_enemy(enemy)

## Hard-profile bosses receive bounded ordinary reinforcements in their firing
## windows. Newcomers are not shield guards and stop arriving after boss death.
func update_boss_reinforcements(delta: float) -> void:
	if tutorial.active or run_difficulty not in ["hard","extreme"] or not is_instance_valid(boss): return
	if missions.active and (missions.completing or missions.escaped): return
	if boss.phase != "firefight" or gravity_is_active() or electron_beam.stunned(boss): return
	boss_reinforcement_timer = maxf(0.0,boss_reinforcement_timer-delta)
	if boss_reinforcement_timer>0.0: return
	var cap := 6 if run_difficulty=="extreme" else 4
	var live: int = enemies.filter(func(enemy): return not enemy.shield_guard).size()
	var count := mini(mini(3 if run_difficulty=="extreme" else 2,cap-live),MAX_ENEMIES-enemies.size())
	if count<=0: return
	boss_reinforcement_timer = 5.0 if run_difficulty=="extreme" else 7.5
	var members: Array = []
	var sector := boss_playfield()
	var flies_in_line := count >= 2 and rng.randf() < 0.5
	for index in range(count):
		var at := Vector2(sector.position.x + sector.size.x*float(index+1)/float(count+1),-65.0-index*68.0)
		var hull := Enemy.FORMATION_LEAD_VARIANT if flies_in_line and index == 0 else -1
		var alien := spawn_enemy(at,Vector2(rng.randf_range(-16.0,16.0),rng.randf_range(110.0,145.0)),false,Vector2.INF,hull)
		alien.can_shoot = index==0 or rng.randf()<alien_shooter_chance()
		alien.set_meta("boss_reinforcement",true)
		members.append(alien)
	if flies_in_line: formations.create(members, sector)
