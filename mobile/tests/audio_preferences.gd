extends SceneTree
## Exercise the running scene's two audio switches, cue priority and effects preset.
const Progress = preload("res://scripts/progress.gd")
var game: Node2D
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
	print(("PASS: " if condition else "FAIL: ")+label)

func run() -> void:
	var save_path := "user://audio-preferences-%d.cfg" % OS.get_process_id()
	var legacy := ConfigFile.new()
	legacy.set_value("settings", "sound", false)
	legacy.set_value("settings", "distortion_strength", 0.65)
	legacy.save(save_path)
	OS.set_environment("ALIEN_SAVE_PATH", save_path)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.set_process(false)
	game.progress.vibration_enabled = false
	game.start_run()
	var sound: Node = game.sound
	check(not sound.music_enabled and not sound.effects_enabled, "legacy mute applies to both audio switches")
	game.toggle_sound()
	sound.play_effect("hull_hit")
	check(sound.hit_voice.playing and not sound.music.playing, "effects can play alone")
	game.toggle_music()
	var cruise: AudioStreamPlayer = sound.music
	sound._process(sound.MUSIC_FADE_SECONDS)
	game.toggle_sound()
	check(cruise.playing and not sound.hit_voice.playing, "muting effects leaves the music playhead running")
	sound.set_boss_music(true)
	sound._process(sound.MUSIC_FADE_SECONDS * 0.5)
	check(sound.music.playing and sound.fading_music == cruise and cruise.playing
		and is_equal_approx(sound.music_mix,0.5) and is_equal_approx(sound.fading_mix,0.5), "boss arrival crossfades both loops")
	sound.set_boss_music(false)
	check(sound.music == cruise and cruise.playing, "reversing a crossfade keeps the original player")
	sound._process(sound.MUSIC_FADE_SECONDS)
	check(not sound.fading_music.playing, "crossfade retires the inactive loop")
	game.toggle_sound()
	sound.play_effect("lane_warning")
	sound.play_effect("gravity_ready")
	sound._process(0.09)
	check(sound.alert_voice.stream == sound.streams.lane_warning and sound.music.volume_db < sound.MUSIC_VOLUME_DB,
		"lane warning protects its alert voice and ducks the music")
	sound.play_effect("boss_death")
	sound.play_effect("electron_blast")
	check(sound.impact_voice.stream == sound.streams.boss_death, "a smaller detonation preserves a live boss impact")
	sound.set_paused(true)
	check(cruise.stream_paused and not sound.alert_voice.playing and not sound.impact_voice.playing
		and sound.duck_time == 0.0, "pause freezes music and clears the transient alert and ducking")
	sound.set_paused(false)
	sound.alert_voice.stop()
	game.combat.gravity_charge = 9.0
	game.combat.add_gravity_charge()
	check(game.combat.gravity_shots() == 1 and sound.alert_voice.stream == sound.streams.gravity_ready,
		"the earned gravity shot plays its own cue")
	var unique_cues := {}
	for key in ["boss_warning", "rift_warning", "lane_warning", "gravity_ready", "gravity_prepare",
			"shield_return", "hull_hit", "comet_blast", "electron_stun", "electron_blast"]:
		var stream: AudioStreamWAV = sound.streams[key]
		unique_cues[hash(stream.data)] = not stream.data.is_empty()
	check(unique_cues.size() == 10 and not unique_cues.values().has(false), "all ten signals have distinct, nonempty PCM")

	game.burst(game.ship.position, Color.WHITE, 35)
	check(game.shake_time > 0.0, "full effects use impact shake")
	game.toggle_reduced_effects()
	var fireball: ShaderMaterial = game.combat_presentation.fireballs[0].material
	var lens: ShaderMaterial = game.space_folds.material
	check(game.shake_time == 0.0 and game.shake_strength == 0.0, "reduced effects immediately stop current shake")
	check(is_equal_approx(fireball.get_shader_parameter("light_strength"), game.combat_presentation.REDUCED_LIGHT)
		and is_equal_approx(lens.get_shader_parameter("refraction_strength"),0.32)
		and is_equal_approx(lens.get_shader_parameter("effect_glow"),0.45), "preset softens a live cloudburst and the background lens")
	game.burst(game.ship.position, Color.WHITE, 35)
	check(game.shake_time == 0.0, "new impacts strictly honor reduced effects")
	game.combat.laser_stock = 1
	game.combat.activate_laser()
	game.combat.press(0,game.ship.position)
	game.update_laser(1.0 / 60.0)
	check(is_instance_valid(game.laser) and is_equal_approx(game.laser.visual_brightness,0.55)
		and not game.laser.beam_segments.is_empty(), "the preset dims the playable beam without removing collision segments")
	game.toggle_reduced_effects()
	check(is_equal_approx(lens.get_shader_parameter("refraction_strength"),0.65)
		and is_equal_approx(fireball.get_shader_parameter("light_strength"),1.0), "disabling the preset restores individual display preferences")
	game.toggle_reduced_effects()
	game.toggle_music()
	var reopened := Progress.new()
	check(not reopened.music_enabled and reopened.sound_enabled and reopened.reduced_effects,
		"both audio switches and the preset survive a reload independently")
	sound.enabled = false
	sound.sync_enabled()
	await create_timer(0.1).timeout
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(save_path)
	print("AUDIO PREFERENCES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
