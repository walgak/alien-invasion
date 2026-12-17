extends CanvasLayer
## One uninterrupted practice flight. Verified gameplay events finish lessons;
## a short visual handoff retires the old encounter before the next instruction.
const Bubble = preload("res://scripts/menu_glass.gd")
const HANDOFF_SECONDS := 1.8
const RETIRE_AT := 1.15
const CUSHION_SECONDS := 3.0
const ESSENTIALS := [0,1,9,10,2]
const FULL_TRAINING := [0,1,9,10,2,3,4,5,6,7,8]
const OUTCOMES := [
	"You intercepted the scout. Hold to fire; drag to aim. Release to stop firing.",
	"The scout escaped and your ship stayed safe. You missed 100 points, progress toward a support drop and a step toward your next gravity shot. Use the sparks to spot scouts you can still intercept.",
	"Your taps briefly resisted the pull. Keep tapping until the black hole fades; holding does not renew resistance.",
	"You launched your own gravity field at the chosen target. Its pull affects nearby enemies and asteroids.",
	"Your shield sent the asteroid back upward. A head-on catch returns it toward enemies.",
	"The asteroid reflected your laser. Its position changes the reflected path, so watch where the beam goes.",
	"Sustained laser contact pushed the asteroid upward. Release to stop firing and preserve your remaining laser time.",
	"The heart restored a life, but your guns stayed downgraded. Collect weapon pickups to upgrade them again.",
	"Your taps resisted the outward push. The boundary is fatal even with lives left; a collected shield blocks gravity.",
	"The volley sent one cannon toward each scout. You can also briefly tap a target to spend a single cannon. Hold or drag in the flight area to steer and fire your primary guns.",
	"The electron strike stunned the targets immediately. The explosions followed half a second later. Save these shots for crowded screens or when you need room to escape."
]
const LESSONS := [
	["Hold, drag, shoot", "Hold your ship to fire, then drag toward the scout. You can move both sideways and up or down within the lower flight area. Keep firing until you intercept it."],
	["See what happens when one escapes", "Release your finger and let this scout pass. The sparks show it is about to leave through the bottom edge."],
	["Tap to resist", "A black hole is pulling you. Tap repeatedly six times to resist. A long hold is not repeated resistance; each tap only protects you briefly."],
	["Fire your gravity cannon", "Tap the gravity button, then tap and release a target in the upper half. The circular rim shows readiness. We supplied charge for this practice."],
	["Return an asteroid", "Your practice shield is active. Drag beneath the incoming rock, then lift your finger to stop shooting. Catch it head-on with the shield to return it upward."],
	["Reflect the laser", "Tap the laser button, then hold the ship to fire at the asteroid. The rock reflects the beam away from you. Watch the reflected path."],
	["Push with the laser", "Equip the laser again and keep firing into the rock until it moves upward. Sustained contact pushes it. Lift your finger to preserve laser time."],
	["Hull repairs are not gun upgrades", "That practice hit reduced plasma to triple guns. Hold and drag to collect the heart. It restores a life, but your guns stay downgraded. Only weapon pickups upgrade guns."],
	["Resist a white hole", "White holes push you toward the boundary. Tap repeatedly six times to resist. The boundary can be fatal with lives remaining. Only a collected shield gives full gravity immunity."],
	["Clear a group with cannons", "Tap the button with three rockets. It sends a volley at the scouts. Watch the cannons track their targets."],
	["Clear a crowd with electrons", "Tap the lightning button. The strike stuns the scouts as soon as it reaches them, then detonates. Watch the delay before the explosions."]
]
var game: Node2D
var active := false
var waiting := true
var resolving := false
var resolve_age := 0.0
var cushion_age := 0.0
var resolution_stage := 0
var start_button: Button
var demo: Control
var highlight: Control
var transitioning := false
var stage := 0
var route: Array = FULL_TRAINING
var lesson_time := 0.0
var travelled := 0.0
var held_fire := 0.0
var previous_position := Vector2.ZERO
var failure_note := ""
var panel := Panel.new()
var copy := Label.new()
var debrief := Panel.new()
var debrief_copy := Label.new()
var skip: Button
var attempts := 0
var lesson_baseline: Dictionary = {}
var handoff_age := 0.0
var next_stage := 0
var prepared_next := false
var completing := false
var retiring: Array[Dictionary] = []
var arriving: Array[Dictionary] = []
var ship_from := Vector2.ZERO
var ship_destination := Vector2.ZERO
var ship_angle := 0.0
var restoring_ship := false

func _ready() -> void:
	layer = 90
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015,0.035,0.065,0.94)
	style.border_color = Color("639fc2")
	style.set_border_width_all(1)
	style.set_corner_radius_all(24)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 15
	style.content_margin_bottom = 15
	panel.add_theme_stylebox_override("panel",style)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	debrief.add_theme_stylebox_override("panel",style)
	debrief.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(debrief)
	debrief_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	debrief_copy.add_theme_font_size_override("font_size",17)
	debrief_copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debrief.add_child(debrief_copy)
	debrief.hide()
	copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_theme_font_size_override("font_size",17)
	panel.add_child(copy)
	demo = preload("res://scripts/tutorial_demo.gd").new()
	demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo.clip_contents = true
	panel.add_child(demo)
	start_button = Bubble.new()
	start_button.text = "Tap to practice"
	panel.add_child(start_button)
	start_button.pressed.connect(start_practice)
	highlight = Control.new()
	highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(highlight)
	highlight.draw.connect(draw_highlight)
	skip = Bubble.new()
	skip.text = "Skip tutorial"
	add_child(skip)
	skip.pressed.connect(func(): finish(false))
	hide()

func begin(essentials_only: bool = false) -> void:
	# A new practice flight may reset its inventory once. Subsequent lessons
	# retain the live ship, score, sector, scroll clock and animation phase.
	var pose: Vector2 = game.ship.position
	var pose_time: float = game.ship.animation_time
	game.start_run()
	# Practice grants equipment for each lesson; real flights start fully stocked.
	game.combat.electron_stock = 0
	game.ship.position = pose
	game.ship.target_position = pose
	game.ship.animation_time = pose_time
	game.ship.modulate.a = 1.0
	game.shield_visual.modulate.a = 1.0
	active = true
	resolving = false
	transitioning = false
	completing = false
	route = ESSENTIALS if essentials_only else FULL_TRAINING
	stage = route[0]
	attempts = 0
	failure_note = ""
	panel.modulate.a = 1.0
	show()
	prepare()

func prepare() -> void:
	debrief.hide()
	game.encounter = "training"
	game.missions.active = false
	game.wave_timer = 100000.0
	game.asteroid_timer = 100000.0
	game.boss_timer = 100000.0
	game.progress.best_by_mode.erase("training")
	waiting = true
	lesson_time = 0.0
	travelled = 0.0
	held_fire = 0.0
	previous_position = game.ship.position
	lesson_baseline = game.run_events.duplicate()
	var field: Rect2 = game.training_playfield()
	match stage:
		0:
			game.combat.missiles = maxi(game.combat.missiles,3)
			var scout: Node2D = game.spawn_enemy(field.position+field.size*Vector2(0.68,0.43),Vector2.ZERO)
			scout.zigzag = false
			scout.can_shoot = false
		1:
			var scout: Node2D = game.spawn_enemy(field.position+field.size*Vector2(0.22,0.67),Vector2(0,150))
			scout.zigzag = false
			scout.can_shoot = false
		2,8:
			var well: Node2D = game.Boss.new()
			well.game = game
			well.kind = "black" if stage == 2 else "white"
			well.lingering = true
			well.phase = "active"
			well.well_position = field.position+field.size*Vector2(0.5,0.42)
			well.well_duration = 100.0
			game.add_child(well)
			game.lingering_wells.append(well)
		3: game.combat.gravity_charge = maxf(game.combat.gravity_charge,20.0)
		4:
			game.combat.shield_time = 30.0
			game.spawn_asteroid(game.ship.position+Vector2(80,-240),Vector2(0,95),20,30)
		5,6:
			game.combat.laser_stock = maxi(game.combat.laser_stock,2)
			game.spawn_asteroid(game.ship.position+Vector2(6,-210),Vector2.ZERO,31,100)
		7:
			game.weapons.level = 4
			game.ship.invulnerable = 0.0
			game.damage_ship("Practice hit")
			game.spawn_pickup(game.ship.position+Vector2(88,-20),"life",true)
		9,10:
			if stage == 9:
				game.combat.missiles = maxi(game.combat.missiles, 5)
			else:
				game.combat.electron_stock = maxi(game.combat.electron_stock, 1)
			var count := 3 if stage == 9 else 4
			for i in range(count):
				var start := field.position + field.size * Vector2(
					0.24 + float(i) * 0.52 / float(count - 1), 0.28 + float(i % 2) * 0.07)
				var scout: Node2D = game.spawn_enemy(start, Vector2.DOWN * 42.0)
				scout.zigzag = false
				scout.sway_enabled = false
				scout.can_shoot = false
	game.ship.model.frozen = false
	game.ship.weapon_level = game.weapons.level
	game.interface.refresh()
	game.refresh_space()
	refresh()

func refresh() -> void:
	panel.visible = waiting and not resolving
	panel.position = Vector2(18,game.top_inset+90)
	panel.size = Vector2(game.view_size.x-36,300)
	copy.position = Vector2(20,18)
	copy.size = Vector2(game.view_size.x-76,180)
	copy.text = "%d / %d · %s\n\n%s%s" % [route.find(stage)+1,route.size(),LESSONS[stage][0],failure_note,LESSONS[stage][1]]
	demo.stage = stage
	layout_copy()
	skip.position = Vector2(game.view_size.x-158,game.top_inset+46)
	skip.size = Vector2(140,42)
	skip.add_theme_font_size_override("font_size",13)
	skip.set("light_mode",game.progress.light_controls())
	start_button.set("light_mode",game.progress.light_controls())

func layout_copy() -> void:
	var height := ThemeDB.fallback_font.get_multiline_string_size(copy.text,HORIZONTAL_ALIGNMENT_LEFT,game.view_size.x-76,17).y
	copy.size.y = height
	demo.position = Vector2(20,height+25)
	demo.size = Vector2(panel.size.x-40,125)
	start_button.position = Vector2(24,height+162)
	start_button.size = Vector2(panel.size.x-48,52)
	panel.size.y = height+234

func start_practice() -> void:
	if not active or not waiting or transitioning or resolving: return
	waiting = false
	game.combat.cancel()
	refresh()

func accept_input(_event: InputEvent) -> bool:
	# Reading is a real gate. Only the visible start button enters practice;
	# its click never doubles as a shot, resistance tap or inventory action.
	return false

func animate_instructions(delta: float) -> void:
	if game.state != game.State.PLAYING: return
	if waiting and not resolving and not transitioning: demo.advance(delta)
	highlight.queue_redraw()

func draw_highlight() -> void:
	if not active or waiting or resolving or transitioning: return
	var at: Vector2
	var radius := 34.0
	if stage == 3:
		at = game.interface.gravity_button.position+game.interface.gravity_button.size*0.5
	elif stage in [5,6]:
		at = game.interface.laser_use_button.position+game.interface.laser_use_button.size*0.5
	elif stage == 9:
		at = game.interface.cannon_button.position+game.interface.cannon_button.size*0.5
	elif stage == 10:
		at = game.interface.electron_button.position+game.interface.electron_button.size*0.5
	elif stage == 4:
		at = game.world_to_screen(game.ship.position)
		radius = game.combat.shield_radius()+9.0
	else: return
	var pulse := 0.55+0.35*sin(game.visual_time*4.0)
	highlight.draw_arc(at,radius,0,TAU,64,Color(0.6,0.92,1.0,pulse),2.0,true)
	highlight.draw_line(at+Vector2(0,-radius-29),at+Vector2(0,-radius-8),Color("a4edff"),3,true)
	highlight.draw_colored_polygon(PackedVector2Array([at+Vector2(-6,-radius-15),at+Vector2(6,-radius-15),at+Vector2(0,-radius-6)]),Color("a4edff"))

func actions(name: String) -> int:
	return int(game.run_events.get(name,0))-int(lesson_baseline.get(name,0))

func step(delta: float) -> void:
	if not active or waiting or transitioning or resolving: return
	lesson_time += delta
	travelled += previous_position.distance_to(game.ship.position)
	previous_position = game.ship.position
	if game.combat.firing(): held_fire += delta
	var complete := false
	match stage:
		0: complete = travelled >= 55.0 and held_fire >= 0.8 and actions("enemy_destroyed")>0
		1:
			complete = actions("alien_escaped")>0
			if actions("enemy_destroyed")>0:
				fail("Release to stop shooting; this time let the scout escape.\n\n")
				return
		2,8: complete = actions("resistance_tap")>=6 and lesson_time>=0.45
		3: complete = actions("gravity_launched")>0 and actions("gravity_targeted")>0
		4: complete = travelled>=20.0 and actions("shield_return")>0
		5: complete = actions("laser_reflected")>0
		6: complete = actions("laser_push")>0
		7: complete = actions("pickup_life")>0 and game.weapons.level==2
		9: complete = actions("cannon_volley") > 0 and actions("enemy_destroyed") >= 3
		10: complete = actions("electron_fired") > 0 and actions("enemy_destroyed") >= 4
	if complete:
		failure_note = ""
		var next := route.find(stage) + 1
		completing = next == route.size()
		begin_resolution(stage if completing else int(route[next]))
	elif (stage != 1 and actions("alien_escaped")>0) or lesson_time>35.0:
		fail("Let's try that again. ")

## Success/failure resolves in the same scene. We retire active fields through
## their normal exit animation and never count the cushion while effects run.
func begin_resolution(destination: int) -> void:
	if resolving or transitioning: return
	resolving = true
	waiting = true
	resolution_stage = destination
	resolve_age = 0.0
	cushion_age = 0.0
	game.combat.cancel()
	game.combat.stop_haptics()
	game.sound.set_laser(false)
	panel.hide()
	debrief.hide()
	for well in game.lingering_wells.duplicate():
		if well.get_script() == game.Boss and well.kind in ["black","white"]:
			well.return_to_firefight()

func resolve_step(delta: float) -> void:
	if not resolving: return
	resolve_age += delta
	game.electron_beam.step(delta)
	game.gravity_fields.step(delta)
	for well in game.lingering_wells.duplicate(): well.step(delta)
	for rock in game.asteroids:
		rock.position += rock.velocity*delta
	for shot in game.projectiles: shot.position += shot.velocity*delta
	if resolve_age >= 1.0 and is_instance_valid(game.laser):
		game.laser.queue_free()
		game.laser = null
	game.ship.engine_burn.advance(delta)
	if game.presentation_effects_busy() or game.gravity_is_active() or resolve_age<1.0:
		cushion_age = 0.0
		debrief.hide()
	else:
		if cushion_age == 0.0: show_debrief()
		cushion_age += delta
		debrief.modulate.a = smoothstep(0.0,0.16,cushion_age)
	if cushion_age >= CUSHION_SECONDS:
		resolving = false
		begin_handoff(resolution_stage)

func show_debrief() -> void:
	var retry := resolution_stage == stage and not completing
	var explanation: String = failure_note.strip_edges() if retry else OUTCOMES[stage]
	if retry and explanation.is_empty(): explanation = "The action did not complete. Read the next prompt, then tap to try again."
	debrief_copy.text = ("Try again\n" if retry else "What happened\n")+explanation
	debrief.position = Vector2(18,game.top_inset+90)
	debrief_copy.position = Vector2(20,15)
	var width: float = game.view_size.x-76
	var height := ThemeDB.fallback_font.get_multiline_string_size(debrief_copy.text,HORIZONTAL_ALIGNMENT_LEFT,width,17).y
	debrief_copy.size = Vector2(width,height)
	debrief.size = Vector2(game.view_size.x-36,height+30)
	debrief.modulate.a = 0.0
	debrief.show()

func practice_loss() -> void:
	if resolving or transitioning: return
	game.combat.stop_haptics()
	game.start_death_animation()
	failure_note = "Practice is safe. Read the action, then try again.\n\n"
	attempts += 1
	begin_resolution(stage)

func practice_actors() -> Array:
	var result: Array = []
	result.append_array(game.enemies)
	result.append_array(game.projectiles)
	result.append_array(game.asteroids)
	result.append_array(game.pickups)
	result.append_array(game.lingering_wells)
	if is_instance_valid(game.laser): result.append(game.laser)
	if is_instance_valid(game.boss): result.append(game.boss)
	return result

func actor_snapshot(actor: Node2D) -> Dictionary:
	var well: bool = game.lingering_wells.has(actor)
	return {"actor":actor,"position":actor.position,"alpha":actor.modulate.a,"well":well,"size":actor.well_scale if well else 1.0}

func begin_handoff(destination: int) -> void:
	if transitioning: return
	waiting = true
	transitioning = true
	next_stage = destination
	handoff_age = 0.0
	prepared_next = false
	retiring.clear()
	arriving.clear()
	for actor in practice_actors():
		if is_instance_valid(actor): retiring.append(actor_snapshot(actor))
	game.combat.cancel()
	game.combat.stop_haptics()
	game.sound.set_laser(false)
	game.pointer_id = -1
	ship_from = game.ship.position
	# Retain the player's horizontal progress unless the next exercise needs
	# room to demonstrate a sideways move. Never teleport to a fresh ship.
	var field: Rect2 = game.training_playfield()
	ship_destination = Vector2(clampf(ship_from.x,field.position.x+100.0,field.end.x-145.0),game.cruise_position().y)
	ship_angle = game.ship.rotation
	restoring_ship = not game.ship.visible
	if restoring_ship:
		game.ship.model.frozen = false
		game.ship.visible = true
		game.ship.modulate.a = 0.0
	var next_title: String = "Choose your next flight" if completing else LESSONS[destination][0]
	copy.text = ("Training complete\n" if completing else ("Let's try once more\n" if destination == stage else "Nicely done\n"))+next_title
	layout_copy()

## Called by Game's visual clock even while instruction-controlled physics is
## paused. The ordinary starfield clock keeps moving throughout the handoff.
func advance_transition(delta: float) -> void:
	if not active or not transitioning or game.state != game.State.PLAYING: return
	handoff_age = minf(HANDOFF_SECONDS,handoff_age+delta)
	debrief.modulate.a = 1.0-smoothstep(0.0,0.35,handoff_age)
	if handoff_age >= 0.35: debrief.hide()
	var travel := smoothstep(0.25,HANDOFF_SECONDS,handoff_age)
	game.ship.position = ship_from.lerp(ship_destination,travel)
	game.ship.target_position = game.ship.position
	game.ship.rotation = lerp_angle(ship_angle,0.0,travel)
	if restoring_ship: game.ship.modulate.a = travel
	game.ship.animate(delta)
	game.ship.engine_burn.set_load(0.16+sin(travel*PI)*0.10)
	game.ship.engine_burn.advance(delta)
	if not prepared_next:
		var fade := 1.0-smoothstep(0.42,RETIRE_AT,handoff_age)
		panel.modulate.a = 1.0-smoothstep(0.75,RETIRE_AT,handoff_age)
		for item in retiring:
			if not is_instance_valid(item.actor): continue
			item.actor.modulate.a = item.alpha*fade
			if item.well:
				item.actor.well_scale = maxf(0.005,item.size*fade)
			else:
				item.actor.position = item.position+Vector2(0,-18.0*(1.0-fade))
		game.shield_visual.modulate.a = fade
		if handoff_age>=RETIRE_AT:
			retire_practice()
			prepared_next = true
			if not completing:
				stage = next_stage
				prepare()
				for actor in practice_actors():
					if not is_instance_valid(actor): continue
					arriving.append(actor_snapshot(actor))
					actor.modulate.a = 0.0
					if game.lingering_wells.has(actor): actor.well_scale = 0.005
	if prepared_next and not completing:
		var reveal := smoothstep(RETIRE_AT,HANDOFF_SECONDS,handoff_age)
		panel.modulate.a = reveal
		game.shield_visual.modulate.a = reveal
		for item in arriving:
			if not is_instance_valid(item.actor): continue
			item.actor.modulate.a = item.alpha*reveal
			if item.well:
				item.actor.well_scale = maxf(0.005,item.size*reveal)
			else:
				item.actor.position = item.position+Vector2(0,-24.0*(1.0-reveal))
	if handoff_age >= HANDOFF_SECONDS:
		transitioning = false
		game.ship.modulate.a = 1.0
		game.shield_visual.modulate.a = 1.0
		panel.modulate.a = 1.0
		previous_position = game.ship.position
		retiring.clear()
		arriving.clear()
		if completing: show_completion()

func retire_practice() -> void:
	for actor in practice_actors():
		if is_instance_valid(actor): actor.queue_free()
	game.enemies.clear()
	game.projectiles.clear()
	game.asteroids.clear()
	game.pickups.clear()
	game.lingering_wells.clear()
	game.gravity_fields.update_coalescence_shapes()
	game.boss = null
	game.laser = null
	game.electron_beam.clear()
	game.shield_visual.clear()
	game.combat.returns.clear()
	game.returning_to_cruise = false
	game.pending_recoil = Vector2.ZERO
	game.recoil_velocity = Vector2.ZERO
	game.recoil_time = 0.0
	if game.combat.laser_active: game.weapons.level = game.combat.previous_weapon
	game.combat.laser_active = false
	game.combat.laser_time = 0.0
	game.combat.shield_time = 0.0
	game.ship.invulnerable = 0.0
	game.laser_exposure.clear()
	if game.lives <= 0:
		game.lives = 3
		game.ship.set_hull_health(3)

func fail(note: String) -> void:
	if not active or transitioning or resolving: return
	failure_note = note
	attempts += 1
	begin_resolution(stage)

func finish(completed: bool) -> void:
	game.progress.onboarding_seen = true
	game.progress.tutorial_completed = game.progress.tutorial_completed or (completed and route == FULL_TRAINING)
	game.progress.save()
	if completed:
		completing = true
		begin_resolution(stage)
		return
	active = false
	resolving = false
	waiting = false
	transitioning = false
	game.ship.modulate.a = 1.0
	game.shield_visual.modulate.a = 1.0
	hide()
	game.interface.frontend.home()

func show_completion() -> void:
	game.progress.onboarding_seen = true
	game.progress.tutorial_completed = game.progress.tutorial_completed or route == FULL_TRAINING
	game.progress.save()
	active = false
	resolving = false
	waiting = false
	hide()
	game.pause_run()
	game.interface.frontend.open_page("tutorial_complete")
