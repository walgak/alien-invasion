extends RefCounted
const Difficulty = preload("res://scripts/difficulty_rules.gd")
const Missions = preload("res://scripts/mission_catalog.gd")
const FLIGHT_WIDTH_KEYS := ["endless_two_axis", "endless_quarter_wings", "endless_half_wings"]
const BOSS_LOG_KINDS := ["black", "white", "asteroid", "comet", "colossus"]
const PILOT_FEAT_KEYS := ["clean_interceptions", "boss_rock_return", "reflected_laser_kill", "comet_boss_hit"]
## A local record only. ALIEN_SAVE_PATH isolates automated checks from real saves.

var best_by_mode := {
	"endless": 0, "fleet": 0, "black": 0, "white": 0, "asteroid": 0,
	"endless_two_axis": 0, "endless_quarter_wings": 0, "endless_half_wings": 0,
}
var onboarding_seen := false
var tutorial_completed := false
var unlocked_mission := 0
var mission_medals: Dictionary = {}
var difficulty := "normal"
var difficulty_chosen := false
var separate_difficulties := false
var mode_difficulties := {"endless":"normal","mission":"normal"}
var last_difficulties: Dictionary = {}
var early_losses := {"endless":0,"mission":0}
var difficulty_hint_shown := {"endless":false,"mission":false}
var boss_log: Dictionary = {}
var pilot_feats: Dictionary = {}
var sound_enabled := true
var music_enabled := true
var reduced_effects := false
var vibration_enabled := true
var screen_shake_enabled := true
var laser_brightness := 1.0
var distortion_strength := 1.0
var appearance := "system"
var save_path := "user://flight_record.cfg"
var last_error := OK

## Construct defaults before this object enters the scene tree; do not depend on ready child nodes here.
func _init() -> void:
	var override_path := OS.get_environment("ALIEN_SAVE_PATH")
	if not override_path.is_empty():
		save_path = override_path
	var config := ConfigFile.new()
	if config.load(save_path) == OK:
		difficulty = str(config.get_value("difficulty","shared","normal"))
		if difficulty not in Difficulty.ORDER: difficulty="normal"
		difficulty_chosen = config.get_value("difficulty","chosen",true)==true
		separate_difficulties = config.get_value("difficulty","separate",false)==true
		for mode in mode_difficulties:
			early_losses[mode] = clampi(int(config.get_value("difficulty",mode+"_early_losses",0)),0,100)
			difficulty_hint_shown[mode] = config.get_value("difficulty",mode+"_hint_shown",false)==true
			var value: String = str(config.get_value("difficulty",mode,difficulty))
			mode_difficulties[mode] = value if value in Difficulty.ORDER else "normal"
			var last: String = str(config.get_value("difficulty","last_"+mode,""))
			if last in Difficulty.ORDER: last_difficulties[mode]=last
		# Endless is now the only flight mode. Keep the pilot's chosen endless
		# tuning when migrating an older save that split campaign difficulty.
		if separate_difficulties:
			difficulty = str(mode_difficulties.endless)
			separate_difficulties = false
		onboarding_seen = config.get_value("training", "seen", true) == true
		tutorial_completed = config.get_value("training", "completed", false) == true
		unlocked_mission = clampi(int(config.get_value("missions", "unlocked", 0)), 0, Missions.entries().size()-1)
		var saved_medals = config.get_value("missions","medals",{})
		if saved_medals is Dictionary: mission_medals = saved_medals
		# A completed review batch unlocks the newly available next chapter.
		# Earlier builds could only persist index 9, even after winning level 10.
		for key in mission_medals:
			if str(key).begins_with("first-rift@") and int(mission_medals[key]) & 1:
				unlocked_mission = maxi(unlocked_mission,mini(10,Missions.entries().size()-1))
		appearance = str(config.get_value("settings","appearance","system"))
		if appearance not in ["system","light","dark"]: appearance = "system"
		# Previous bests did not identify the difficulty used, so keep those
		# keys without making them the target for any newly scoped record.
		var record_keys := best_by_mode.keys()
		for width_key in FLIGHT_WIDTH_KEYS:
			for difficulty_key in Difficulty.ORDER:
				record_keys.append(flight_record_key(width_key, difficulty_key))
		for mode in record_keys:
			var value = config.get_value("records", mode, config.get_value("record", "best", 0) if mode == "fleet" else 0)
			if value is int and (value != 0 or best_by_mode.has(mode)):
				best_by_mode[mode] = clampi(value, 0, 999999999)
		load_pilot_log(config)
		var sound = config.get_value("settings", "sound", true)
		if sound is bool:
			sound_enabled = sound
		music_enabled = config.get_value("settings", "music", sound_enabled) == true
		reduced_effects = config.get_value("settings", "reduced_effects", false) == true
		vibration_enabled = config.get_value("settings", "vibration", true) == true
		screen_shake_enabled = config.get_value("settings", "screen_shake", true) == true
		laser_brightness = clampf(float(config.get_value("settings", "laser_brightness", 1.0)), 0.45, 1.0)
		distortion_strength = clampf(float(config.get_value("settings", "distortion_strength", 1.0)), 0.4, 1.0)

## Write scores and sound preference to ConfigFile; save_path can be redirected by test environment variables.
func save() -> void:
	var config := ConfigFile.new()
	for mode in best_by_mode:
		config.set_value("records", mode, best_by_mode[mode])
	config.set_value("difficulty","shared",difficulty)
	config.set_value("difficulty","chosen",difficulty_chosen)
	config.set_value("difficulty","separate",separate_difficulties)
	for mode in mode_difficulties:
		config.set_value("difficulty",mode+"_early_losses",early_losses[mode])
		config.set_value("difficulty",mode+"_hint_shown",difficulty_hint_shown[mode])
		config.set_value("difficulty",mode,mode_difficulties[mode])
		config.set_value("difficulty","last_"+mode,last_difficulties.get(mode,""))
	config.set_value("training", "seen", onboarding_seen)
	config.set_value("training", "completed", tutorial_completed)
	config.set_value("missions", "unlocked", unlocked_mission)
	config.set_value("missions", "medals", mission_medals)
	config.set_value("pilot_log", "bosses", boss_log)
	config.set_value("pilot_log", "feats", pilot_feats)
	config.set_value("settings", "appearance", appearance)
	config.set_value("settings", "sound", sound_enabled)
	config.set_value("settings", "music", music_enabled)
	config.set_value("settings", "reduced_effects", reduced_effects)
	config.set_value("settings", "vibration", vibration_enabled)
	config.set_value("settings", "screen_shake", screen_shake_enabled)
	config.set_value("settings", "laser_brightness", laser_brightness)
	config.set_value("settings", "distortion_strength", distortion_strength)
	last_error = config.save(save_path)
	if last_error != OK:
		push_warning("The local flight record could not be saved: %s" % error_string(last_error))

func load_pilot_log(config: ConfigFile) -> void:
	var saved_bosses = config.get_value("pilot_log", "bosses", {})
	if saved_bosses is Dictionary:
		for kind in BOSS_LOG_KINDS:
			var entry = saved_bosses.get(kind)
			if entry is Dictionary:
				boss_log[kind] = {
					"victories": log_count(entry.get("victories")),
					"practice_victories": log_count(entry.get("practice_victories")),
				}
	var saved_feats = config.get_value("pilot_log", "feats", {})
	if saved_feats is Dictionary:
		for action in PILOT_FEAT_KEYS:
			pilot_feats[action] = log_count(saved_feats.get(action))

func log_count(value: Variant) -> int:
	return clampi(value, 0, 999999999) if value is int else 0

func boss_unlocked(kind: String) -> bool:
	return boss_log.has(kind)

## Save a new encounter immediately so its practice survives an interrupted flight.
func record_boss_encounter(kind: String) -> void:
	if kind in BOSS_LOG_KINDS and not boss_unlocked(kind):
		boss_log[kind] = {"victories": 0, "practice_victories": 0}
		save()

func record_boss_victory(kind: String) -> void:
	if boss_unlocked(kind):
		boss_log[kind].victories = log_count(boss_log[kind].victories + 1)

func record_practice_victory(kind: String) -> void:
	if boss_unlocked(kind):
		boss_log[kind].practice_victories = log_count(boss_log[kind].practice_victories + 1)

func record_pilot_feat(action: String, amount: int = 1) -> void:
	if action in PILOT_FEAT_KEYS and amount > 0:
		pilot_feats[action] = log_count(int(pilot_feats.get(action, 0)) + amount)

## Return the saved best for this score category without changing storage.
func best_for(mode: String) -> int:
	return int(best_by_mode.get(mode, 0))

func flight_record_key(width_key: String, difficulty_key: String) -> String:
	return "%s@%s" % [width_key, difficulty_key if difficulty_key in Difficulty.ORDER else "normal"]

## Update the in-memory high score only; game.gd decides when to flush it to disk.
func record_score(mode: String, score: int) -> void:
	if mode not in ["training","mission"]:
		best_by_mode[mode] = maxi(best_for(mode), score)

func light_controls() -> bool:
	if appearance == "light": return true
	if appearance == "dark": return false
	return DisplayServer.is_dark_mode_supported() and not DisplayServer.is_dark_mode()

func cycle_appearance() -> void:
	appearance = {"system":"light","light":"dark","dark":"system"}.get(appearance,"system")
	save()

func difficulty_for(mode: String) -> String:
	return str(mode_difficulties.get(mode,difficulty)) if separate_difficulties else difficulty

func set_difficulty(key: String, mode: String) -> void:
	difficulty_chosen = true
	if separate_difficulties: mode_difficulties[mode]=key
	else: difficulty=key
	early_losses[mode]=0
	difficulty_hint_shown[mode]=false
	save()
