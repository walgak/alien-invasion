extends SceneTree
var game: Node2D
var failures := 0
var checks := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ")+label)
	if not ok: failures += 1
func advance(seconds: float) -> void:
	for i in range(ceili(seconds*60.0)):
		game._process(1.0/60.0)
		game.interface.frontend._process(1.0/60.0)
func run() -> void:
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/polish-flow-record.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	var front=game.interface.frontend
	check(front.tribute.visible and front.tribute.text=="developed with Godot Engine","Home keeps the text-only engine tribute")
	game.progress.appearance="light"
	front.refresh()
	front.buttons[1]._process(0.1)
	check(front.buttons[1].light_mode and front.buttons[1].finish.get_shader_parameter("light_mode")==1.0,"Menu controls have a light material")
	var clock: float=front.buttons[1].clock
	front.buttons[1]._process(0.1)
	check(front.buttons[1].clock>clock,"Menu distortion uses a live visual clock")
	game.start_run()
	game.interface.refresh()
	check(game.interface.gravity_button.light_mode,"Flight controls use the selected light palette")
	game.pause_run()
	check(not front.title.visible and front.buttons[0].visible and front.buttons[0].text=="Tap anywhere to continue" and not front.buttons[0].lens.visible,"Pause keeps the tap-to-continue message as a text-only action")
	check(front.buttons[1].icon_kind=="settings" and front.buttons[2].icon_kind=="home","Pause exposes only settings and home icons")
	front.activate(1)
	check(game.state==game.State.PAUSED and front.page=="settings","Settings icon preserves paused play")
	front.activate(15)
	var release:=InputEventScreenTouch.new()
	release.position=Vector2(90,740)
	release.pressed=false
	game._unhandled_input(release)
	check(game.state==game.State.PLAYING,"Tapping elsewhere resumes without restarting")
	game.finish_run(false)
	advance(2.45)
	check(front.blur_amount==0.0 and not front.content.visible,"No blur or menu before the final death pulse finishes")
	game.gravity_fields.add_exit(game.ship.position,"black",1.0)
	advance(0.3)
	check(front.blur_amount==0.0 and not front.content.visible,"Residual distortion delays the menu too")
	advance(0.95)
	check(front.blur_amount>0.0 and front.blur_amount<1.0 and front.content.visible,"Menu eases in after the last visual")
	advance(0.25)
	check(front.blur_amount>0.97,"Post-effect menu transition completes quickly")
	game.show_title()
	game.ship.modulate.a=0.2
	game.shield_visual.modulate.a=0.2
	game.show_title()
	check(game.ship.modulate.a==1.0 and game.shield_visual.modulate.a==1.0,"Leaving practice restores visual opacity")
	game.progress.appearance="dark"
	game.progress.save()
	var reopened=load("res://scripts/progress.gd").new()
	check(reopened.appearance=="dark" and not reopened.light_controls(),"Control appearance persists")
	print("POLISH FLOW: %d checks, %d failures"%[checks,failures])
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
