extends Control
## Menus use native GUI controls; flight buttons are circular glass surfaces
## routed explicitly so no control can steal an established steering gesture.
var objective_label := Label.new()
var hint_label := Label.new()
var frontend: Control
const Frontend = preload("res://scripts/frontend.gd")
const GlassButton = preload("res://scripts/glass_button.gd")
const Deck = preload("res://scripts/ui_theme.gd")

const INK := Color("e4f2f7")
const MUTED := Color("8297a8")
const MINT := Color("8ad9e5")
const BOSS_NAMES := {"black": "BLACK HOLE", "white": "WHITE HOLE", "asteroid": "ASTEROID FORGE", "comet": "COMET FORGE", "colossus": "LEVIATHAN · CAPITAL SHIP"}
var game: Node2D
var primary: Button
var secondary: Button
var pause_button: Button
var sound_button: Button
var vibration_button: Button
var shake_button: Button
var laser_button: Button
var distortion_button: Button
var font: Font
var gravity_button: Button
var laser_use_button: Button
var cannon_button: Button
var electron_button: Button
const SPECIAL_ACTIONS := ["gravity", "laser", "cannon", "electron"]
var special_touches: Dictionary = {}
var special_touch_msec := -1000

## Godot calls this once after the node joins the scene; initialize child nodes and cached resources here.
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Deck.make()
	font = Deck.DISPLAY
	primary = make_button(true)
	primary.pressed.connect(func():
		if game.state == game.State.PAUSED:
			game.resume_run()
		else:
			game.start_run())
	secondary = make_button(false)
	secondary.pressed.connect(func():
		game.progress.save()
		game.show_title())
	pause_button = make_special_button("pause")
	pause_button.tooltip_text = "Pause · P / Esc"
	sound_button = make_button(false)
	sound_button.add_theme_font_size_override("font_size", 13)
	sound_button.pressed.connect(game.toggle_sound)
	vibration_button = make_button(false)
	vibration_button.add_theme_font_size_override("font_size", 13)
	vibration_button.pressed.connect(game.toggle_vibration)
	shake_button = make_button(false)
	shake_button.add_theme_font_size_override("font_size", 11)
	shake_button.pressed.connect(game.toggle_screen_shake)
	laser_button = make_button(false)
	laser_button.add_theme_font_size_override("font_size", 11)
	laser_button.pressed.connect(game.toggle_laser_brightness)
	distortion_button = make_button(false)
	distortion_button.add_theme_font_size_override("font_size", 11)
	distortion_button.pressed.connect(game.toggle_distortion)
	gravity_button = make_special_button("gravity")
	laser_use_button = make_special_button("laser")
	cannon_button = make_special_button("cannon")
	electron_button = make_special_button("electron")
	frontend = Frontend.new()
	frontend.game = game
	add_child(frontend)
	objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size",15)
	objective_label.add_theme_color_override("font_color",MINT)
	objective_label.add_theme_color_override("font_outline_color",Color(0.015,0.03,0.045,0.75))
	objective_label.add_theme_constant_override("outline_size",3)
	add_child(objective_label)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.add_theme_font_size_override("font_size",16)
	hint_label.add_theme_color_override("font_color",Color("d5eafa"))
	hint_label.add_theme_color_override("font_outline_color",Color(0.01,0.025,0.06,0.95))
	hint_label.add_theme_constant_override("outline_size",5)
	add_child(hint_label)

## Raw pointer routing is shared by desktop and phone. These Button subclasses
## have no native GUI interaction, which is what prevents movement stutter.
func make_special_button(action: String) -> Button:
	var button := GlassButton.new()
	button.action = action
	add_child(button)
	return button

func activate_special(action: String) -> void:
	if game.tutorial.active and game.tutorial.waiting and action != "pause": return
	if game.state != game.State.PLAYING or game.death_time > 0.0:
		return
	if action == "pause":
		game.pause_run()
		return
	if game.combat.gravity_blocks_control():
		# Unavailable weapon buttons still count as resistance taps.
		game.combat.press(-99, game.ship.position)
		game.combat.release(-99, game.ship.position)
		return
	if empty_supply(action) and not game.tutorial.active:
		frontend.show_reward(action)
		return
	var accepted := false
	match action:
		"gravity": accepted = game.combat.arm_gravity()
		"laser": accepted = game.combat.activate_laser()
		"cannon": accepted = game.combat.fire_cannon_volley() > 0
		"electron": accepted = game.combat.activate_electron()
	if accepted:
		game.combat.weapon_button_feedback(action)
	refresh_special_buttons()

func empty_supply(action: String) -> bool:
	var combat = game.combat
	match action:
		"gravity": return combat.gravity_charge < combat.GRAVITY_MIN_CHARGE and not combat.gravity_armed and combat.pending_gravity_time < 0.0
		"laser": return combat.laser_stock <= 0 and combat.laser_time <= 0.0
		"cannon": return combat.missiles <= 0
		"electron": return combat.electron_stock <= 0
	return false

func special_buttons() -> Array:
	return [gravity_button, laser_use_button, cannon_button, electron_button]

## Only a NEW press inside a circle can acquire a special button. A release or
## drag from the steering finger always reaches combat, even over a button.
func route_special_touch(event: InputEvent) -> bool:
	if game.state != game.State.PLAYING or game.death_time > 0.0:
		special_touches.clear()
		return false
	var pointer := -2
	var at := Vector2.ZERO
	var pressed := false
	var canceled := false
	if event is InputEventScreenDrag:
		return special_touches.has(event.index)
	if event is InputEventMouseMotion:
		return event.device != InputEvent.DEVICE_ID_EMULATION and special_touches.has(-2)
	if event is InputEventScreenTouch:
		pointer = event.index
		at = event.position
		pressed = event.pressed
		canceled = event.canceled
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return false
		at = event.position
		pressed = event.pressed
	else:
		return false
	if game.combat.owns_pointer(pointer):
		return false
	var flight_buttons := special_buttons() + [pause_button]
	var actions := SPECIAL_ACTIONS + ["pause"]
	if pressed:
		for index in range(actions.size()):
			var button = flight_buttons[index]
			if button.visible and button.contains_point(at):
				# Resistance belongs to the actual held pointer, even over an
				# unavailable weapon icon; release must remove its warp immediately.
				if actions[index] != "pause" and game.combat.gravity_blocks_control():
					return false
				special_touches[pointer] = index
				special_touch_msec = Time.get_ticks_msec()
				return true
	elif special_touches.has(pointer):
		var index: int = special_touches[pointer]
		var button = flight_buttons[index]
		special_touches.erase(pointer)
		special_touch_msec = Time.get_ticks_msec()
		if not canceled and button.visible and button.contains_point(at):
			activate_special(actions[index])
		return true
	return false

## Keep messages above the flight corridor and leave the lower safe area clear.
func _process(_delta: float) -> void:
	if is_instance_valid(gravity_button):
		refresh_special_buttons()
	hint_label.visible = not game.flight_hints.displayed_text().is_empty()
	if hint_label.visible:
		hint_label.position = Vector2(28,game.top_inset+83.0)
		hint_label.size = Vector2(game.view_size.x-56,58)
		hint_label.text = game.flight_hints.displayed_text()
		hint_label.modulate.a = game.flight_hints.displayed_opacity()
	objective_label.visible = game.state == game.State.PLAYING and game.missions.active
	if objective_label.visible:
		objective_label.position = Vector2(24,game.top_inset+76)
		objective_label.size = Vector2(game.view_size.x-48,70)
		objective_label.text = game.missions.objective()

## A screen-fixed weapon row below the ship leaves the entire steering corridor clear.
func refresh_special_buttons() -> void:
	if not is_instance_valid(gravity_button):
		return
	var playing: bool = game.state == game.State.PLAYING and game.death_time <= 0.0
	for button in special_buttons():
		button.visible = playing
	if not playing:
		special_touches.clear()
		return
	var combat = game.combat
	var middle_slot := (SPECIAL_ACTIONS.size() - 1) * 0.5
	var spacing := minf(92.0, (game.view_size.x - 108.0) / (SPECIAL_ACTIONS.size() - 1))
	var row_center: Vector2 = Vector2(game.view_size.x * 0.5, game.view_size.y - game.bottom_inset - 64.0)
	for index in range(SPECIAL_ACTIONS.size()):
		var button: Button = special_buttons()[index]
		button.light_mode = game.progress.light_controls()
		button.empty = empty_supply(SPECIAL_ACTIONS[index])
		var diameter := 52.0 if button.empty else 68.0
		button.size = Vector2.ONE * diameter
		button.position = row_center + Vector2((middle_slot - index) * spacing,0.0) - button.size * 0.5
	var blocked: bool = combat.gravity_blocks_control()
	var charge: float = combat.gravity_charge
	var gravity_progress: float = combat.gravity_reload_progress()
	if combat.gravity_armed:
		gravity_progress = combat.gravity_selection_time / combat.GRAVITY_SELECTION_WINDOW
	elif combat.pending_gravity_time >= 0.0:
		gravity_progress = 1.0 - combat.pending_gravity_time / combat.GRAVITY_PREPARATION
	gravity_button.present(str(combat.gravity_shots()), not blocked and charge >= combat.GRAVITY_MIN_CHARGE and combat.pending_gravity_time < 0.0, combat.gravity_armed or combat.pending_gravity_time >= 0.0, gravity_progress, game.visual_time)
	laser_use_button.present("%.0fs" % ceilf(combat.laser_time) if combat.laser_time > 0.0 else "%d" % combat.laser_stock, not blocked and (combat.laser_stock > 0 or combat.laser_time > 0.0), combat.laser_active, combat.laser_time / 10.0, game.visual_time)
	cannon_button.present("%d" % combat.missiles, combat.can_fire_cannon_button(), false, minf(combat.missiles / 5.0, 1.0), game.visual_time)
	electron_button.present("%d" % combat.electron_stock, not blocked and combat.electron_stock > 0, false, 1.0 if combat.electron_stock > 0 else 0.0, game.visual_time)

## Create a real GUI button with shared colors and focus styling so touch and keyboard navigation work.
func make_button(accent: bool) -> Button:
	var button := Button.new()
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color("102b2b") if accent else INK)
	button.add_theme_color_override("font_hover_color", Color("102b2b") if accent else MINT)
	button.add_theme_color_override("font_pressed_color", Color("102b2b") if accent else MINT)
	button.add_theme_stylebox_override("normal", panel(MINT if accent else Color("101c30"), Color("283b51")))
	button.add_theme_stylebox_override("hover", panel(Color("9bf9e0") if accent else Color("1b3045"), MINT))
	button.add_theme_stylebox_override("pressed", panel(Color("48c5af") if accent else Color("1d3a4b"), MINT))
	var focus := panel(Color(0, 0, 0, 0), INK)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	add_child(button)
	return button

## Build the reusable rounded panel style used by menus and buttons.
func panel(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	return style

## Update button visibility, positions and labels after state or layout changes; redraw-only HUD values need no new nodes.
func refresh() -> void:
	if not is_inside_tree():
		return
	for button in [primary,secondary,sound_button,vibration_button,shake_button,laser_button,distortion_button]:
		button.hide()
	refresh_special_buttons()
	pause_button.visible = game.state == game.State.PLAYING and game.death_time <= 0.0 and not game.tutorial.active
	pause_button.position = Vector2(game.view_size.x-66,game.top_inset+8.0)
	pause_button.size = Vector2(48,48)
	pause_button.light_mode = game.progress.light_controls()
	pause_button.present("",true,false,0.0,game.visual_time)
	if is_instance_valid(frontend): frontend.refresh()
	queue_redraw()

## Draw one string at a baseline position using the shared UI font.
func text_at(value: String, at: Vector2, font_size: int, tint: Color = INK) -> void:
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)

## Measure a string and center its baseline horizontally in the viewport.
func centered(value: String, y: float, font_size: int, tint: Color = INK) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	text_at(value, Vector2((size.x - width) * 0.5, y), font_size, tint)

## Draw centered lettering with explicit spacing between glyphs for small HUD headings.
func tracked(value: String, y: float, font_size: int, tracking: float, tint: Color) -> void:
	var width := 0.0
	for letter in value:
		width += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + tracking
	var x := (size.x - width + tracking) * 0.5
	for letter in value:
		text_at(letter, Vector2(x, y), font_size, tint)
		x += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + tracking

## Compare with the record captured at the START of the run. The persistent
## record updates with every scored point, so comparing against it would never
## detect a new best. Equality still shows both until the player beats it.
func hud_score_lines() -> PackedStringArray:
	var lines := PackedStringArray(["%06d" % game.score])
	if game.encounter == "practice":
		lines.append("PRACTICE")
	elif game.score <= game.best_at_start:
		lines.append("BEST  %06d" % game.best_at_start)
	return lines

## Floating text and three life silhouettes keep the playfield open; neither
## drawing creates a Control, input hitbox or invisible top boundary.
func draw_score_and_lives(top: float) -> void:
	var lines := hud_score_lines()
	var font_size := 35
	var available: float = game.view_size.x - 210.0
	while font_size > 18 and font.get_string_size(lines[0],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > available:
		font_size -= 1
	var record_beaten: bool = game.encounter != "practice" and game.score > game.best_at_start
	text_at("SCORE",Vector2(25,top+16),10,Color("869fac"))
	text_at(lines[0],Vector2(23,top+47),font_size,MINT if record_beaten else INK)
	if lines.size() > 1:
		text_at(lines[1],Vector2(25,top+64),11,Color("7993a3"))
	var life_x: float = game.view_size.x-164.0
	text_at("HULL",Vector2(life_x-9.0,top+16),10,Color("869fac"))
	for index in range(game.MAX_LIVES):
		draw_hull_life(Vector2(life_x+index*23.0,top+35),index<game.lives)
	draw_line(Vector2(25,top+75),Vector2(game.view_size.x-25,top+75),Color(0.41,0.62,0.69,0.18),1,true)

## Three miniature airframes echo the cockpit silhouette and retain empty slots.
func draw_hull_life(at: Vector2, alive: bool) -> void:
	var shape := PackedVector2Array([Vector2(0,-9),Vector2(3,-1),Vector2(8,5),Vector2(8,8),Vector2(2,5),Vector2(0,8),Vector2(-2,5),Vector2(-8,8),Vector2(-8,5),Vector2(-3,-1)])
	for index in range(shape.size()): shape[index] += at
	draw_colored_polygon(shape,MINT if alive else Color(0.28,0.40,0.48,0.35))
	if alive:
		draw_line(at+Vector2(0,-4),at+Vector2(0,3),Color("e1f5f8"),1,true)

## Submit this object's visual geometry in local coordinates. Physics and collision rules are handled separately.
func _draw() -> void:
	draw_hint_highlight()
	if not font:
		return
	var h: float = game.view_size.y
	var top: float = game.top_inset
	if game.death_time > 0.0: return
	if game.state != game.State.PLAYING: return
	# Final boss artwork now communicates damage through broken armor, sparks and smoke.
	draw_score_and_lives(top)
	if game.resume_ready_time > 0.0:
		centered("Ready", h * 0.45, 28, MINT)
		return
	if game.state == game.State.PLAYING:
		if game.combat.gravity_armed:
			draw_gravity_target()
		if game.boss_warning > 0.0:
			centered("LEVIATHAN APPROACHING" if game.pending_boss=="colossus" else "BOSS APPROACHING", top + 202, 25, Color("ffb86a"))
			centered(BOSS_NAMES.get(game.pending_boss, "UNKNOWN SIGNAL"), top + 231, 13, INK)
			if game.wing_fraction > 0.0:
				centered("Stay inside the marked combat area", top + 255, 13, MUTED)
		elif game.recovery_time > 0.0 and not game.gravity_is_active():
			centered("BOSS DEFEATED", h * 0.43, 26, MINT)
			if game.encounter != "practice":
				centered("Keep flying. The next sector awaits.", h * 0.43 + 29, 14, MUTED)
		if game.pickup_notice_time > 0.0:
			centered(game.pickup_notice, h - game.bottom_inset - 220, 15, Color("ffc56e"))
		if game.damage_flash > 0.0:
			if game.progress.reduced_effects:
				draw_rect(Rect2(Vector2(4,4), size - Vector2(8,8)), Color(1, 0.36, 0.32, game.damage_flash * 0.72), false, 3.0, true)
			else:
				draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.26, 0.22, game.damage_flash * 0.13))
		return

## Retained for older capture tools. Flight feedback now comes from the field,
## shield, engine and button states, never an instruction panel over the action.
func draw_boss_notice() -> void:
	pass

## A pulsing target in the selectable half makes the armed state explicit.
## The same point is used by the automatic shot; a held target previews its
## destination. Filled luminous chevrons avoid an opaque panel over the battle.
func gravity_target_position() -> Vector2:
	for touch in game.combat.aim_touches.values():
		if touch.gravity: return touch.at
	return game.combat.automatic_gravity_target()

func draw_gravity_target() -> void:
	var at: Vector2 = game.world_to_screen(gravity_target_position())
	var pulse := 0.5 + 0.5 * sin(game.visual_time * 4.0)
	for layer in range(3, 0, -1):
		draw_circle(at, 10.0 + layer * (8.0 + pulse * 3.0), Color(0.25, 0.67, 1.0, 0.016 * (4-layer)))
	for index in range(4):
		var outward := Vector2.from_angle(float(index) * PI * 0.5)
		var side := outward.orthogonal()
		var center := at + outward * (32.0 + pulse * 5.0)
		draw_colored_polygon(PackedVector2Array([center-outward*7.0, center+side*7.0+outward*3.0, center+outward, center-side*7.0+outward*3.0]), Color(0.5, 0.85, 1.0, 0.7 + pulse*0.2))
	draw_circle(at, 2.5, Color("d9f6ff"))
	text_at("PICK A TARGET", at + Vector2(-46, 60), 11, Color(0.64, 0.84, 1.0, 0.85))

func draw_hint_highlight() -> void:
	var action: String = game.flight_hints.highlighted_weapon()
	if action.is_empty(): return
	var at: Vector2
	var radius := 0.0
	if action == "shield":
		at = game.world_to_screen(game.ship.position)
		radius = game.combat.shield_radius()+8.0
	else:
		var button: Control = special_buttons()[SPECIAL_ACTIONS.find(action)]
		if not button.visible: return
		at = button.position+button.size*0.5
		radius = button.size.x*0.5+7.0
	var tint := Color(0.35,0.75,1.0,(0.65+0.25*sin(game.visual_time*5.0))*game.flight_hints.opacity())
	draw_arc(at,radius,0,TAU,64,tint,2.5,true)
	draw_line(at+Vector2(0,-radius-26),at+Vector2(0,-radius-10),tint,2.5,true)
	draw_colored_polygon(PackedVector2Array([at+Vector2(-5,-radius-14),at+Vector2(5,-radius-14),at+Vector2(0,-radius-6)]),tint)
