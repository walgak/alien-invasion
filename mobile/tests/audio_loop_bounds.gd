extends SceneTree
func _initialize(): run.call_deferred()
func run():
	var sound=load("res://scripts/sound.gd").new()
	root.add_child(sound)
	var streams=[sound.electric_loop(),sound.make_flight_music(),sound.make_boss_music()]
	var failed:=false
	for stream in streams:
		var frames:int=stream.data.size()/2
		var valid:bool=stream.loop_begin>=0 and stream.loop_end<frames and stream.loop_end>stream.loop_begin
		print("PASS: " if valid else "FAIL: ","PCM loop ",frames," frames ends at ",stream.loop_end)
		failed=failed or not valid
		var playback=stream.instantiate_playback()
		for rate in [0.82,1.0,1.07]:
			playback.start(float(stream.loop_end-10)/stream.mix_rate)
			var mixed=playback.mix_audio(rate,2048)
			var finite:bool=mixed.size()==2048
			for frame in mixed: finite=finite and is_finite(frame.x) and is_finite(frame.y)
			print("PASS: " if finite else "FAIL: ","Native mixer crosses loop end at pitch ",rate)
			failed=failed or not finite
			playback.stop()
	sound.queue_free()
	await process_frame
	quit(1 if failed else 0)
