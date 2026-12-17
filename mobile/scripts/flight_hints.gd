extends RefCounted
## Brief advice follows available equipment and live threats. No input handling,
## gameplay pauses, random messages, or queued advice after its context is gone.
const DURATION := 5.5
const SPACING := 18.0
var game: Node2D
var message := ""
var current := ""
var age := 0.0
var clock := 0.0
var next_hint := 3.0
var poll := 0.0
var seen: Dictionary = {}
var intro_shown := false
var break_index := 0
var break_age := 0.0
var break_active := false
var break_tip := ""
const QUIET_TIPS := [
	"Crowded screen? The cannon button targets several aliens at once.",
	"Tap an alien to spend one homing cannon.",
	"Keep five cannons for a volley; target singles with fewer.",
	"Intercept sparking scouts before they leave to earn points and build toward gravity shots.",
	"Save laser time: release your finger between targets.",
	"A shield can send falling asteroids back at enemies.",
	"Vivid blue plasma hits harder than normal triple shots.",
	"Lightning clears crowds. Save it for a packed screen.",
	"Gravity pulling? Tap repeatedly. Holding does not resist.",
	"Asteroids reflect lasers. Move to change the reflection."
]

func quiet_window() -> bool:
	if game.state != game.State.PLAYING or game.tutorial.active or game.death_time > 0.0: return false
	if game.missions.active: return game.missions.completing and game.missions.cushion_age > 0.0
	return game.recovery_time > 0.0 and game.enemies.is_empty() and game.asteroids.is_empty() and not game.gravity_is_active() and not game.presentation_effects_busy() and not game.returning_to_cruise and not game.projectiles.any(func(shot): return shot.hostile)

func displayed_text() -> String:
	if quiet_window() and break_active: return break_tip
	return message if allowed() else ""

func displayed_opacity() -> float:
	return smoothstep(0.0,0.2,break_age) if quiet_window() else opacity()


func reset() -> void:
	message = ""
	current = ""
	age = 0.0
	clock = 0.0
	next_hint = 3.0
	poll = 0.0
	seen.clear()
	break_active = false
	break_age = 0.0

func allowed() -> bool:
	return game.run_difficulty == "extreme_easy" and game.state == game.State.PLAYING and not game.tutorial.active and game.death_time <= 0.0 and game.boss_warning <= 0.0 and game.recovery_time <= 0.0 and not (game.missions.active and (game.missions.completing or game.missions.escaped))

func candidates() -> Dictionary:
	var options: Dictionary = {}
	if game.combat.gravity_blocks_control():
		options["resist"] = "Gravity taking over? Tap repeatedly to resist. Holding won’t help."
		return options
	var aliens := 0
	var urgent := false
	for enemy in game.enemies:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not game.target_is_exposed(enemy,"enemy"): continue
		aliens += 1
		urgent = urgent or enemy.escape_warning_age >= 0.0
	var ammo: int = game.combat.missiles
	if urgent and ammo > 0:
		options["escape"] = "Sparking scout about to leave? Tap it to send one homing cannon."
	if (aliens >= 5 or (aliens >= 3 and game.lives == 1)) and ammo >= 5:
		options["crowd"] = "Feeling overwhelmed? Tap the cannon button to hit several aliens at once."
	if aliens >= 4 and ammo > 0 and ammo < 5:
		options["last_cannons"] = "Few cannons left? Tap the most urgent alien to fire just one."
	if aliens+game.asteroids.size() >= 6 and game.combat.electron_stock > 0 and game.electron_beam.active.is_empty() and game.electron_beam.pending.is_empty():
		options["electron"] = "Screen crowded? The lightning button unleashes your electron strike."
	if is_instance_valid(game.boss):
		if game.boss.kind == "comet":
			options["forge"] = "Fire at a comet when the arc at the shield rim lights up. The blast overloads the Forge."
		elif game.boss_is_shielded():
			options["guards"] = "Boss protected? Clear its small alien guards to expose the hull."
	if game.combat.shield_time > 2.0 and not game.asteroids.is_empty():
		options["shield"] = "Shield active: get below a falling asteroid to send it back at the aliens."
	if aliens >= 3 and game.combat.laser_stock > 0 and not game.combat.laser_active:
		options["laser"] = "Laser stored: tap its button, then hold to fire. Lift to save its charge."
	var saving_cannons: bool = game.missions.active and game.missions.MISSIONS[game.missions.index].skill_key in ["no_cannons","cannon_saved"]
	if (not intro_shown or current == "start") and clock <= 12.0 and aliens > 0 and ammo > 0 and not saving_cannons:
		options["start"] = "You have cannons. Tap an alien for a homing shot; save volleys for a crowd."
	return options

func step(delta: float) -> void:
	if game.state != game.State.PLAYING: return
	if quiet_window():
		if not break_active:
			break_tip = QUIET_TIPS[break_index%QUIET_TIPS.size()]
			break_index += 1
			break_age = 0.0
			break_active = true
		break_age += delta
		return
	break_active = false
	if not allowed(): return
	clock += delta
	if not current.is_empty():
		age += delta
		if age >= DURATION:
			message = ""
			current = ""
	poll -= delta
	if poll > 0.0: return
	poll = 0.25
	var options := candidates()
	if not current.is_empty():
		if not options.has(current):
			message = ""
			current = ""
		return
	if clock < next_hint: return
	for key in options:
		if seen.has(key): continue
		current = key
		message = options[key]
		age = 0.0
		seen[key] = true
		if key == "start": intro_shown = true
		next_hint = clock+DURATION+SPACING
		return

func opacity() -> float:
	return smoothstep(0.0,0.3,age)*(1.0-smoothstep(DURATION-0.5,DURATION,age)) if not current.is_empty() else 0.0

func highlighted_weapon() -> String:
	if not allowed() or quiet_window() or message.is_empty(): return ""
	match current:
		"start", "crowd", "escape", "last_cannons": return "cannon"
		"electron": return "electron"
		"laser": return "laser"
		"shield": return "shield"
	return ""
