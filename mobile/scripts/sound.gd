extends Node
## Small original synthesized effects. No external recordings or audio plugins.

const MUSIC_VOLUME_DB := -16.0
const MUSIC_FADE_SECONDS := 0.55
const ALERT_PRIORITY := {
	"gravity_ready": 1, "gravity_prepare": 1, "shield_return": 1, "electron_stun": 1,
	"boss_warning": 2, "rift_warning": 3, "lane_warning": 3,
}
const IMPACT_PRIORITY := {"comet_blast": 1, "electron_blast": 1, "rift": 2, "boss_death": 3}

## The master flag also gives existing automated fixtures a way to mute all playback.
var enabled := true
var music_enabled := true
var effects_enabled := true
var streams: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0
var boss_music_active := false
var flight_music_active := false
var paused := false
var music := AudioStreamPlayer.new()
var fading_music := AudioStreamPlayer.new()
var music_mix := 0.0
var fading_mix := 0.0
var duck_time := 0.0
var duck_mix := 0.0
var alert_voice := AudioStreamPlayer.new()
var alert_priority := 0
var impact_voice := AudioStreamPlayer.new()
var impact_priority := 0
var hit_voice := AudioStreamPlayer.new()
var laser_voice := AudioStreamPlayer.new()
var laser_active := false
var gravity_filter := AudioEffectLowPassFilter.new()
var gravity_pan := AudioEffectPanner.new()
var gravity_mix := 0.0
var gravity_pitch := 1.0
var effects_bus := -1
static var music_stream: AudioStreamWAV
static var flight_stream: AudioStreamWAV
static var cached_effects: Dictionary = {}

## Godot calls this once after the node joins the scene; initialize child nodes and cached resources here.
func _ready() -> void:
	# Music stays stable; only in-world weapon/impact sound is lensed.
	effects_bus = AudioServer.get_bus_index("GravityEffects")
	if effects_bus < 0:
		AudioServer.add_bus()
		effects_bus = AudioServer.bus_count-1
		AudioServer.set_bus_name(effects_bus, "GravityEffects")
	else:
		while AudioServer.get_bus_effect_count(effects_bus) > 0:
			AudioServer.remove_bus_effect(effects_bus, 0)
	gravity_filter.cutoff_hz = 16000.0
	AudioServer.add_bus_effect(effects_bus, gravity_filter)
	AudioServer.add_bus_effect(effects_bus, gravity_pan)
	impact_voice.bus = "GravityEffects"
	hit_voice.bus = "GravityEffects"
	laser_voice.bus = "GravityEffects"
	if cached_effects.is_empty():
		prepare_effects()
	streams = cached_effects
	impact_voice.volume_db = -10.0
	add_child(impact_voice)
	hit_voice.volume_db = -10.0
	add_child(hit_voice)
	alert_voice.volume_db = -14.0
	add_child(alert_voice)
	laser_voice.volume_db = -23.0
	laser_voice.stream = streams["laser_loop"]
	add_child(laser_voice)
	add_child(music)
	add_child(fading_music)
	for i in range(8):
		var voice := AudioStreamPlayer.new()
		voice.bus = "GravityEffects"
		voice.volume_db = -20.0
		add_child(voice)
		voices.append(voice)
	warm_music()

func prepare_effects() -> void:
	var hull := layered_cue([Vector3(185, 78, 0.095), Vector3(108, 38, 0.27)], 0.20, 0.22)
	cached_effects = {
		"shot": tone(180, 85, 0.10, 0.0),
		"burst": tone(110, 42, 0.28, 0.12),
		"hit": hull,
		"hull_hit": hull,
		"win": tone(440, 880, 0.6, 0.0),
		"rift": rift_boom(),
		"boss_death": rift_boom(1.3),
		"fold": tone(130, 55, 0.3, 0.05),
		"pickup": tone(110, 220, 0.22, 0.0),
		"laser": tone(160, 70, 0.13, 0.04),
		"laser_loop": electric_loop(),
		"rocket": tone(95, 40, 0.18, 0.1),
		"boss_warning": layered_cue([Vector3(380, 310, 0.15), Vector3(520, 390, 0.25)], 0.19, 0.015),
		"rift_warning": layered_cue([Vector3(440, 285, 0.17), Vector3(265, 145, 0.26)], 0.35, 0.035),
		"lane_warning": layered_cue([Vector3(660, 632, 0.09), Vector3(660, 628, 0.09), Vector3(532, 490, 0.15)], 0.08, 0.0),
		"gravity_ready": layered_cue([Vector3(432, 555, 0.08), Vector3(648, 700, 0.17)], 0.18, 0.0),
		"gravity_prepare": layered_cue([Vector3(164, 365, 0.25), Vector3(410, 545, 0.13)], 0.27, 0.035),
		"shield_return": layered_cue([Vector3(620, 410, 0.065), Vector3(290, 520, 0.22)], 0.38, 0.09),
		"comet_blast": layered_cue([Vector3(720, 265, 0.075), Vector3(127, 42, 0.33)], 0.19, 0.24),
		"electron_stun": layered_cue([Vector3(260, 1250, 0.15)], 0.42, 0.19),
		"electron_blast": layered_cue([Vector3(345, 95, 0.105), Vector3(108, 45, 0.28)], 0.39, 0.18),
	}

## Warm ordinary and boss music separately during the studio screen.
func warm_music() -> void:
	await get_tree().create_timer(0.35).timeout
	if enabled and music_enabled and flight_stream == null:
		flight_stream = make_flight_music()
	await get_tree().create_timer(0.45).timeout
	if enabled and music_enabled and music_stream == null:
		music_stream = make_boss_music()

## Route a cached sound to its playback channel; dedicated channels protect hits and deep impacts from gunfire.
func play_effect(effect: String) -> void:
	if not enabled or not effects_enabled or paused or not streams.has(effect):
		return
	if ALERT_PRIORITY.has(effect):
		var priority: int = ALERT_PRIORITY[effect]
		if alert_voice.playing and alert_priority > priority:
			return
		alert_priority = priority
		alert_voice.stream = streams[effect]
		alert_voice.play()
		if priority >= 2:
			duck_time = maxf(duck_time, 0.48)
		return
	if IMPACT_PRIORITY.has(effect):
		var priority: int = IMPACT_PRIORITY[effect]
		if impact_voice.playing and (impact_priority > priority
				or (impact_voice.stream == streams[effect] and impact_voice.get_playback_position() < 0.10)):
			return
		impact_priority = priority
		impact_voice.stream = streams[effect]
		impact_voice.play()
		duck_time = maxf(duck_time, 0.35)
		return
	if effect in ["hit", "hull_hit"]:
		hit_voice.stream = streams[effect]
		hit_voice.play()
		duck_time = maxf(duck_time, 0.30)
		return
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % voices.size()
	voice.stream = streams[effect]
	voice.volume_db = -11.0 if effect == "burst" else -20.0
	voice.play()

## Stop flight audio when leaving a run. The dedicated hit voice may finish the final damage sound.
func silence() -> void:
	set_laser(false)
	alert_voice.stop()
	impact_voice.stop()
	for voice in voices:
		voice.stop()
	boss_music_active = false
	flight_music_active = false
	stop_music()
	duck_time = 0.0
	duck_mix = 0.0

## Select the boss or ordinary flight loop while retaining the shared mute/pause behavior.
func set_boss_music(active: bool) -> void:
	boss_music_active = active
	flight_music_active = true
	sync_enabled()

## Freeze music and stop transient sounds during pause; resume does not replay old impacts.
func set_paused(value: bool) -> void:
	paused = value
	if paused:
		hit_voice.stop()
		laser_voice.stop()
		alert_voice.stop()
		impact_voice.stop()
		for voice in voices:
			voice.stop()
		duck_time = 0.0
		duck_mix = 0.0
	sync_enabled()

## Apply sound preferences and select the correct cached music stream without restarting it every frame.
func sync_enabled() -> void:
	set_laser(laser_active)
	if not enabled or not effects_enabled:
		hit_voice.stop()
		alert_voice.stop()
		impact_voice.stop()
		for voice in voices:
			voice.stop()
		duck_time = 0.0
	if not enabled or not music_enabled or not flight_music_active:
		stop_music()
		return
	if boss_music_active and music_stream == null:
		music_stream = make_boss_music()
	if not boss_music_active and flight_stream == null:
		flight_stream = make_flight_music()
	var desired := music_stream if boss_music_active else flight_stream
	if music.playing and music.stream != desired:
		# Reversing a transition keeps both loops at their current playhead.
		var previous := music
		var previous_mix := music_mix
		music = fading_music
		music_mix = fading_mix
		fading_music = previous
		fading_mix = previous_mix
	if not music.playing or music.stream != desired:
		music.stop()
		music.stream = desired
		music_mix = 0.0
		music.volume_db = -80.0
		music.play()
	music.stream_paused = paused
	fading_music.stream_paused = paused

func stop_music() -> void:
	music.stop()
	fading_music.stop()
	music_mix = 0.0
	fading_mix = 0.0

func _process(delta: float) -> void:
	if paused:
		return
	duck_time = maxf(0.0, duck_time - delta)
	duck_mix = move_toward(duck_mix, 1.0 if duck_time > 0.0 else 0.0, delta * (16.0 if duck_time > 0.0 else 4.0))
	if not music.playing:
		return
	music_mix = move_toward(music_mix, 1.0, delta / MUSIC_FADE_SECONDS)
	fading_mix = move_toward(fading_mix, 0.0, delta / MUSIC_FADE_SECONDS)
	var base_db := MUSIC_VOLUME_DB - duck_mix * 5.0
	music.volume_db = base_db + linear_to_db(maxf(0.001, music_mix))
	if fading_music.playing:
		if fading_mix <= 0.0:
			fading_music.stop()
		else:
			fading_music.volume_db = base_db + linear_to_db(maxf(0.001, fading_mix))

## Start or stop the persistent electric hum only when the beam's active state changes.
func set_laser(active: bool) -> void:
	laser_active = active
	if active and enabled and effects_enabled and not paused:
		if not laser_voice.playing:
			laser_voice.play()
	else:
		laser_voice.stop()

## Loop endpoints must address an existing PCM frame. Android’s WAV mixer
## decodes the endpoint inclusively; using the sample count reads past data.
## Synthesize a one-second seamless electric hum from phase modulation and periodic high-frequency sparks.
func electric_loop() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var bytes := PackedByteArray()
	bytes.resize(22050 * 2)
	for i in range(22050):
		var t := float(i) / 22050.0
		var hum := sin(TAU * 110.0 * t + sin(TAU * 60.0 * t) * 1.8)
		var spark := sin(TAU * 880.0 * t) * pow(0.5 + 0.5 * sin(TAU * 17.0 * t), 12.0)
		bytes.encode_s16(i * 2, int((hum * 0.48 + spark * 0.12) * 26000))
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = 22050-1
	return stream

## Build and cache the original ambient PCM loop; all frequencies are in Hz and time is in seconds.
func make_flight_music() -> AudioStreamWAV:
	# Original sixteen-second space theme: soft chords and a rolling arpeggio.
	var rate := 22050
	var count := rate * 16
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var roots := [0, -3, -5, -2]
	var arp := [0, 7, 12, 15, 12, 7, 19, 7]
	for i in range(count):
		var t := float(i) / rate
		var chord_time := fmod(t, 4.0)
		var root_note: int = roots[int(t / 4.0)]
		var base := 110.0 * pow(2.0, root_note / 12.0)
		var pad_envelope := sin(PI * chord_time / 4.0)
		var pad := (sin(TAU * base * chord_time) + sin(TAU * base * pow(2.0, 3.0 / 12.0) * chord_time) * 0.6 + sin(TAU * base * 1.5 * chord_time) * 0.5) * pad_envelope * 0.16
		var note_time := fmod(t, 0.25)
		var hz := base * pow(2.0, float(arp[int(t * 4.0) % 8]) / 12.0)
		var bell := sin(TAU * hz * note_time) * exp(-note_time * 14.0) * minf(note_time * 100.0, 1.0) * 0.18
		var beat := fmod(t, 0.5)
		var pulse := sin(TAU * 55.0 * beat) * exp(-beat * 14.0) * 0.12
		bytes.encode_s16(i * 2, int(clampf(pad + bell + pulse, -1.0, 1.0) * 26000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count-1
	return stream

## Build the original bass-and-percussion boss loop as 16-bit PCM, generated once rather than per frame.
func make_boss_music() -> AudioStreamWAV:
	# Original eight-second loop: minor bass ostinato, pulse, kick and hats.
	var sample_rate := 22050
	var count := sample_rate * 8
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var notes := [0, 0, 7, 0, 3, 3, 10, 7, 0, 0, 7, 12, 3, 7, 10, 7]
	var random := RandomNumberGenerator.new()
	random.seed = 121
	for i in range(count):
		var t := float(i) / sample_rate
		var beat := fmod(t, 0.5)
		var note_time := fmod(t, 0.25)
		var index := int(t * 2.0) % notes.size()
		var hz := 55.0 * pow(2.0, float(notes[index]) / 12.0)
		var bass := (sin(TAU * hz * beat) + sin(TAU * hz * 2.0 * beat) * 0.25) * exp(-beat * 5.0) * minf(beat * 100.0, 1.0)
		var kick := sin(TAU * (45.0 * beat + 9.0 * (1.0 - exp(-beat * 25.0)))) * exp(-beat * 19.0)
		var hat := random.randf_range(-1.0, 1.0) * exp(-note_time * 95.0)
		var pad := (sin(TAU * 110.0 * t) + sin(TAU * 165.0 * t)) * 0.06
		var wave := bass * 0.42 + kick * 0.32 + hat * 0.08 + pad
		bytes.encode_s16(i * 2, int(clampf(wave, -1.0, 1.0) * 26000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count-1
	return stream

## Generate a short pitch sweep with a decaying envelope; the noise parameter mixes in deterministic grit.
func tone(start_hz: float, end_hz: float, duration: float, noise: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var count := int(duration * sample_rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	var random := RandomNumberGenerator.new()
	random.seed = 17
	for i in range(count):
		var t := float(i) / count
		phase += lerpf(start_hz, end_hz, t) / sample_rate
		var wave := lerpf(sin(phase * TAU), random.randf_range(-1, 1), noise)
		var envelope := minf(t * 30.0, 1.0) * pow(1.0 - t, 2.0)
		bytes.encode_s16(i * 2, int(wave * envelope * 26000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

## Build an audible signature from several short pitch sweeps. Each note has
## its own attack and release so successive notes work as notification cues.
func layered_cue(sweeps: Array[Vector3], overtone: float, noise: float) -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	var bytes := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 508
	for sweep in sweeps:
		var sample_count := roundi(sweep.z * SAMPLE_RATE)
		var offset := bytes.size()
		bytes.resize(offset + sample_count * 2)
		var phase := 0.0
		for index in range(sample_count):
			var progress := float(index) / maxf(1.0, sample_count - 1)
			phase += TAU * lerpf(sweep.x, sweep.y, progress) / SAMPLE_RATE
			var attack := smoothstep(0.0, 0.009, float(index) / SAMPLE_RATE)
			var envelope := attack * pow(1.0 - progress, 1.55)
			var note := lerpf(sin(phase), sin(phase * 2.03), overtone)
			var waveform := lerpf(note, rng.randf_range(-1.0, 1.0), noise)
			bytes.encode_s16(offset + index * 2, roundi(waveform * envelope * 23000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = bytes
	return stream

## Synthesize the low descending gravity/death impact. Duration controls the longer boss-death tail.
func rift_boom(duration: float = 0.88) -> AudioStreamWAV:
	var sample_rate := 22050
	var count := int(duration * sample_rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var main_phase := 0.0
	var sub_phase := 0.0
	var random := RandomNumberGenerator.new()
	random.seed = 31
	for i in range(count):
		var t := float(i) / count
		var bend := pow(t, 0.58)
		main_phase += lerpf(95.0, 24.0, bend) / sample_rate
		sub_phase += lerpf(52.0, 18.0, t) / sample_rate
		var main := sin(main_phase * TAU) * 0.68
		var sub := sin(sub_phase * TAU) * 0.42
		var grit := random.randf_range(-1.0, 1.0) * 0.035 * pow(1.0 - t, 1.5)
		var envelope := minf(t * 18.0, 1.0) * pow(1.0 - t, 1.35)
		bytes.encode_s16(i * 2, int((main + sub + grit) * envelope * 23000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = bytes
	return stream

## An artistic audio counterpart to lensing: black fields draw effects down in
## pitch and toward their center; white fields open the filter and deflect the
## stereo image away. Smooth interpolation avoids clicks or sudden level changes.
func update_gravity(wells: Array, listener: Vector2, delta: float) -> void:
	var strength := 0.0
	var pan := 0.0
	var white := false
	for well in wells:
		var amount := clampf(1.0-listener.distance_to(well.well_position)/650.0,0,1)
		if amount > strength:
			strength = amount
			white = well.kind == "white"
			pan = clampf((well.well_position.x-listener.x)/300.0,-0.65,0.65)*(-1 if white else 1)
	var blend := 1.0-exp(-delta*3.0)
	gravity_mix = lerpf(gravity_mix,strength,blend)
	gravity_pitch = lerpf(gravity_pitch,lerpf(1.0,1.07 if white else 0.82,strength),blend)
	gravity_filter.cutoff_hz = lerpf(gravity_filter.cutoff_hz,lerpf(16000.0,12500.0 if white else 2400.0,strength),blend)
	gravity_pan.pan = lerpf(gravity_pan.pan,pan,blend)
	for voice in voices + [impact_voice,hit_voice,laser_voice]:
		voice.pitch_scale = gravity_pitch
