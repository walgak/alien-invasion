extends SceneTree

const Game = preload("res://scripts/game.gd")
const Progress = preload("res://scripts/progress.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + label)
	if not condition:
		failures += 1

func run() -> void:
	var save_path := "user://flight_width_%d.cfg" % OS.get_process_id()
	OS.set_environment("ALIEN_SAVE_PATH", save_path)
	var game := Game.new()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.sound.enabled = false
	game.start_run()
	game.wave_timer = 100.0
	game.asteroid_timer = 100.0
	var width: float = game.view_size.x
	var wing_setting := OS.get_environment("ALIEN_FLIGHT_WINGS")
	var wing := wing_setting.to_float() if wing_setting in ["0", "0.25", "0.5"] else 0.25
	var camera_limit := width * 2.0 * wing
	check(is_equal_approx(game.arena.x, width + camera_limit), "the selected wings expand the world and preserve the portrait viewport")
	check(is_equal_approx(game.world_to_screen(game.ship.position).x, width * 0.5), "launch frames the ship at the center")

	game.ship.position = Vector2(game.flight_bounds().end.x, game.cruise_position().y)
	game.ship.target_position = game.ship.position
	game.update_flight_camera(0.0, true)
	check(is_equal_approx(game.camera_left, camera_limit), "camera follows the ship to the right edge")
	var ship_screen: Vector2 = game.world_to_screen(game.ship.position)
	check(ship_screen.is_equal_approx(game.get_viewport().canvas_transform * game.ship.position),
		"the screen-to-world mapping matches the game canvas")
	check(game.interface.size.is_equal_approx(game.view_size)
		and game.interface.get_canvas_transform().is_equal_approx(Transform2D.IDENTITY), "HUD stays anchored in screen coordinates")

	var view: Rect2 = game.visible_playfield()
	var clipped: PackedVector2Array = game.clipped_shot_segment(Vector2(view.position.x - 80.0, 300.0), Vector2(view.end.x + 80.0, 300.0))
	check(clipped.size() == 2 and is_equal_approx(clipped[0].x, view.position.x)
		and is_equal_approx(clipped[1].x, view.end.x), "hits are clipped to the visible part of a swept shot")
	var offscreen := game.spawn_enemy(Vector2(view.position.x - 80.0, 300.0), Vector2.ZERO)
	check(not game.target_is_exposed(offscreen, "enemy"), "an alien outside the current camera cannot be targeted")
	game.remove_enemy(offscreen)

	game.waves_spawned = 0
	game.spawn_enemy_group()
	var wave_starts_in_view := true
	for enemy in game.enemies.duplicate():
		wave_starts_in_view = wave_starts_in_view and enemy.position.x >= view.position.x and enemy.position.x <= view.end.x
		game.remove_enemy(enemy)
	check(wave_starts_in_view, "a player in the wings still receives ordinary waves")
	var formation: Array = [
		game.spawn_enemy(Vector2.ZERO, Vector2.ZERO), game.spawn_enemy(Vector2.ZERO, Vector2.ZERO),
		game.spawn_enemy(Vector2.ZERO, Vector2.ZERO),
	]
	game.formations.create(formation)
	var group: Dictionary = game.formations.groups[0]
	var route: Vector2 = game.formations.orbit_at(group, 1.0)
	game.ship.position.x = game.flight_bounds().position.x
	game.update_flight_camera(0.0, true)
	check(is_zero_approx(game.camera_left), "camera follows the ship to the left edge")
	check(game.formations.orbit_at(group, 1.0).is_equal_approx(route), "moving the camera leaves formation paths in world space")
	for enemy in formation:
		game.remove_enemy(enemy)

	game.ship.position.x = game.flight_bounds().end.x
	game.ship.target_position = game.ship.position
	game.update_flight_camera(0.0, true)
	game.boss_timer = 0.0
	game.update_director(0.1)
	var sector: Rect2 = game.boss_playfield()
	check(game.boss_warning > 0.0 and is_equal_approx(sector.size.x, width)
		and is_equal_approx(sector.position.x, game.camera_left), "boss warning stages one visible combat area with no pan jump")
	game.pending_boss = "colossus"
	game.update_director(3.1)
	var capital: Node2D = game.boss
	capital.step(2.41)
	check(absf(capital.body_position.x - sector.get_center().x) <= 12.0, "Leviathan patrols the marked combat area")
	capital.safe_lane = 1
	capital.fire_lanes()
	var lanes_correct: bool = game.projectiles.size() == 4
	for shot in game.projectiles:
		var lane := floori((shot.position.x - sector.position.x) / (width / 3.0))
		lanes_correct = lanes_correct and lane in [0, 2]
	check(lanes_correct, "Leviathan volleys respect the same three lanes as the warning")
	var white_well := game.Boss.new()
	white_well.game = game
	if wing > 0.0:
		game.ship.position.x = sector.position.x + 1.0
		check(not white_well.touches_screen_edge(), "camera and boss edges do not turn into lethal gravity walls")
	game.ship.position.x = game.arena.x - 1.0
	check(white_well.touches_screen_edge(), "white-hole collisions still use the actual world edge")
	game.tutorial.active = true
	game.ship.position.x = game.training_playfield().position.x + 1.0
	check(white_well.touches_screen_edge(), "the fixed tutorial frame retains its practice boundary")
	game.tutorial.active = false
	game.ship.position.x = game.flight_bounds().end.x
	white_well.free()
	game.defeat_boss(capital)
	game.gravity_fields.clear_collapses()
	game.returning_to_cruise = false
	game.update_director(0.1)
	check(game.boss_sector_left < 0.0 and is_equal_approx(game.flight_bounds().size.x, game.arena.x - 70.0),
		"the flight wings reopen after the encounter")

	game.progress.record_score("endless", 3900)
	game.add_score(100)
	game.progress.save()
	var reopened := Progress.new()
	check(reopened.best_for("endless") == 3900 and reopened.best_for(game.flight_record_key()) == game.score,
		"the playtest saves its own record and preserves the original record")
	game.free()
	DirAccess.remove_absolute(save_path)
	quit(0 if failures == 0 else 1)
