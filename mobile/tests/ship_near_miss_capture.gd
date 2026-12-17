extends SceneTree
const Ship = preload("res://scripts/ship.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var folder := OS.get_environment("ALIEN_CAPTURE_DIR")
	if folder.is_empty():
		quit(1)
		return
	root.size=Vector2i(720,960)
	RenderingServer.set_default_clear_color(Color("070d18"))
	var scene := Node2D.new()
	root.add_child(scene)
	for index in range(12):
		var ship := Ship.new()
		ship.position=Vector2(120+(index%3)*240,115+(index/3)*225)
		scene.add_child(ship)
		ship.weapon_level=4
		ship.hull_health=2
		var threat := Node2D.new()
		var t: float = [0.0,0.24,0.48,0.08,0.16,0.24,0.36,0.48,0.60,0.78,0.96,1.12][index]
		if index>=3: ship.record_swipe(Vector2(220,0),0.1)
		ship.consider_near_miss(threat,[ship.position+Vector2(36,-100),ship.position+Vector2(36,100)])
		ship.update_damage_visual(t)
		ship.scale=Vector2.ONE*1.3
		ship.engine_burn.set_load(0.08)
		ship.engine_burn.advance(0.25)
		threat.free()
		var label:=Label.new()
		label.text=("Subtle tilt" if index<3 else "Two rolls")+" · %.2fs"%t
		label.position=ship.position+Vector2(-82,80)
		label.add_theme_font_size_override("font_size",17)
		scene.add_child(label)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("ship-near-miss-poses.png"))
	quit(0)
