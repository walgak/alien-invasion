extends SceneTree
## Render real gameplay-size warnings and the new eased formation flight.
var game: Node2D
var directory: String
func _initialize(): run.call_deferred()
func capture(label: String) -> Image:
	game.interface.refresh()
	game.refresh_space()
	for alien in game.enemies: alien.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	result.save_png(directory.path_join(label+".png"))
	return result
func run():
	directory=OS.get_environment("ALIEN_CAPTURE_DIR")
	if directory.is_empty():
		quit(1)
		return
	OS.set_environment("ALIEN_SAVE_PATH","/tmp/alien-warning-capture-record.cfg")
	root.size=Vector2i(540,960)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.get_node("MattitStudio").free()
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled=false
	game.progress.vibration_enabled=false
	game.start_run()
	var colors := [Color("a45cff"),Color("ff9b32"),Color("50d895")]
	for index in range(3):
		var alien=game.spawn_enemy(Vector2(100+index*170,game.ship.position.y-120.0),Vector2(0,180))
		alien.set_palette(colors[index])
		alien.update_damage_visual(0.1)
		alien.engine_burn.advance(0.1)
	var ordinary: Image=await capture("ordinary-flight")
	for alien in game.enemies: alien.update_escape_warning(0.7,game.arena.y,true)
	var charged: Image=await capture("escape-warning")
	var visible_warning: bool = game.enemies.all(func(alien):return alien.escape_warning_age>=0.0 and alien.escape_radiance.visible)
	var changed := ordinary.get_data()!=charged.get_data()
	print("PASS: all three actual hulls have visible escape warnings" if visible_warning else "FAIL: capture did not activate every warning")
	print("PASS: escape sparks and glow change rendered pixels" if changed else "FAIL: escape warning is not visibly different")
	for alien in game.enemies: alien.update_escape_warning(0.07,game.arena.y,true)
	var after: Image=await capture("escape-warning-next-frame")
	var frozen: Image=await capture("escape-warning-frozen")
	var animated := after.get_data()!=charged.get_data()
	var identical := after.get_data()==frozen.get_data()
	print("PASS: escape sparks visibly animate with simulation time" if animated else "FAIL: escape warning does not animate")
	print("PASS: frozen escape warning renders identical pixels" if identical else "FAIL: frozen escape warning changed pixels")
	game.start_run()
	var members: Array=[]
	for index in range(8): members.append(game.spawn_enemy(Vector2.ZERO,Vector2.ZERO))
	game.formations.create(members)
	game.formations.groups[0].path=1
	game.formations.groups[0].side=1
	game.formations.groups[0].seed=1
	game.ship.invulnerable=1000.0
	for frame in range(60*5):
		game.formations.step(1.0/60.0)
		game.update_enemies(1.0/60.0)
		game.combat.update_attitudes(1.0/60.0)
		game.flight_fog.step(1.0/60.0)
		game.update_projectiles(1.0/60.0)
	await capture("formation-single-file")
	for frame in range(60*3):
		game.formations.step(1.0/60.0)
		game.update_enemies(1.0/60.0)
		game.combat.update_attitudes(1.0/60.0)
		game.flight_fog.step(1.0/60.0)
		game.update_projectiles(1.0/60.0)
	await capture("formation-wavy-turn")
	for frame in range(60*19):
		game.formations.step(1.0/60.0)
		game.update_enemies(1.0/60.0)
		game.combat.update_attitudes(1.0/60.0)
		game.flight_fog.step(1.0/60.0)
		game.update_projectiles(1.0/60.0)
	await capture("formation-dive-intent")
	var committed: bool = game.enemies.all(func(alien):return alien.escape_warning_age>=0.0 and not alien.get_meta("formation_departing",false))
	print("PASS: entire line charges before its fishing dive" if committed else "FAIL: early dive charge missing")
	for frame in range(60*3):
		game.formations.step(1.0/60.0)
		game.update_enemies(1.0/60.0)
		game.combat.update_attitudes(1.0/60.0)
		game.flight_fog.step(1.0/60.0)
		game.update_projectiles(1.0/60.0)
	await capture("formation-fishing-dive")
	game.queue_free()
	await process_frame
	quit(0 if identical and visible_warning and changed and animated and committed else 1)
