extends SceneTree
## Exercise actual reusable surface geometry across seeds, viewport shapes,
## cycle boundaries and arbitrary seeks. No player-save access is needed.
const CosmicScenery = preload("res://scripts/cosmic_scenery.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS: " if ok else "FAIL: ") + label)
	if not ok:
		failures += 1

func vertical_bounds(surface: ColorRect) -> Vector2:
	var bounds := Vector2(INF, -INF)
	for corner in [Vector2.ZERO, Vector2(surface.size.x, 0.0), surface.size, Vector2(0.0, surface.size.y)]:
		var point: Vector2 = surface.get_transform() * corner
		bounds.x = minf(bounds.x, point.y)
		bounds.y = maxf(bounds.y, point.y)
	return bounds

func snapshot(scenery: Node2D) -> Array:
	var state: Array = [scenery.slot_event_ids.duplicate(), scenery.slot_feature_ids.duplicate()]
	for slot in range(scenery.SLOT_COUNT):
		var surface: ColorRect = scenery.surfaces[slot]
		state.append([surface.position, surface.size, surface.rotation, surface.visible, scenery.materials[slot].get_shader_parameter("opacity")])
	return state

func same_snapshot(first: Array, second: Array) -> bool:
	if first[0] != second[0] or first[1] != second[1]:
		return false
	for index in range(2, first.size()):
		# Control stores rectangles as float32 edge offsets. Moving a rectangle
		# can round its reported size by a fraction of one thousandth of a pixel.
		if first[index][0].distance_to(second[index][0]) > 0.001 or first[index][1].distance_to(second[index][1]) > 0.001:
			return false
		if first[index][2] != second[index][2] or first[index][3] != second[index][3] or first[index][4] != second[index][4]:
			return false
	return true

func run() -> void:
	var scenery := CosmicScenery.new(731927)
	root.add_child(scenery)
	check(scenery.atlases_ready(), "both scenery atlases load")
	if not scenery.atlases_ready():
		scenery.free()
		quit(1)
		return
	var original_surfaces := scenery.surfaces.duplicate()
	var original_materials := scenery.materials.duplicate()
	var original_atlases := scenery.atlases.duplicate()
	var arenas := [Vector2(540.0, 960.0), Vector2(540.0, 1200.0), Vector2(393.0, 852.0), Vector2(960.0, 540.0), Vector2(1200.0, 540.0)]
	var all_gaps := true
	var all_bounds := true
	var all_speeds := true
	var no_overlapping_scenery := true
	var all_decks := true
	var no_repeats := true
	var minimum_gap := INF
	var examined_pairs := 0
	for seed_index in range(48):
		scenery.sequence_seed = 97 + seed_index * 130363
		scenery.slot_event_ids.fill(-1)
		var last_feature := -1
		for cycle in range(6):
			var deck: Array = scenery.deck_for_cycle(cycle)
			var sorted := deck.duplicate()
			sorted.sort()
			all_decks = all_decks and sorted == range(scenery.FEATURE_COUNT)
			for feature in deck:
				no_repeats = no_repeats and feature != last_feature
				last_feature = feature
		for arena in arenas:
			var interval: float = scenery.feature_interval(arena)
			var maximum_height: float = scenery.maximum_feature_height(arena)
			# Starts, middles and ends include the complete rotation range.
			for event_id in range(2, 38):
				for phase in [-0.49, 0.0, 0.49]:
					var time: float = scenery.event_center_time(arena, event_id) + phase * interval
					scenery.update_scenery(arena, time)
					var upper: ColorRect = scenery.surfaces[event_id % scenery.SLOT_COUNT]
					var lower: ColorRect = scenery.surfaces[(event_id - 1) % scenery.SLOT_COUNT]
					var upper_bounds := vertical_bounds(upper)
					var lower_bounds := vertical_bounds(lower)
					var gap := lower_bounds.x - upper_bounds.y
					minimum_gap = minf(minimum_gap, gap / arena.y)
					all_gaps = all_gaps and gap >= arena.y - 0.001
					all_bounds = all_bounds and upper_bounds.y - upper_bounds.x <= maximum_height + 0.001 and lower_bounds.y - lower_bounds.x <= maximum_height + 0.001
					var visible_count := 0
					for surface in scenery.surfaces:
						visible_count += 1 if surface.visible else 0
					no_overlapping_scenery = no_overlapping_scenery and visible_count <= 1
					examined_pairs += 1
				var center_time: float = scenery.event_center_time(arena, event_id)
				scenery.update_scenery(arena, center_time)
				var moving: ColorRect = scenery.surfaces[event_id % scenery.SLOT_COUNT]
				var before_y: float = moving.position.y + moving.size.y * 0.5
				scenery.update_scenery(arena, center_time + 0.5)
				var after_y: float = moving.position.y + moving.size.y * 0.5
				all_speeds = all_speeds and absf((after_y - before_y) / 0.5 - 12.0) < 0.01
	check(all_gaps, "%d adjacent rotated-surface pairs leave at least a screen gap (minimum %.3f screens)" % [examined_pairs, minimum_gap])
	check(all_bounds, "conservative height bound contains every sampled scale and rotation")
	check(no_overlapping_scenery, "viewport never contains two decorative scenery pieces together")
	check(all_speeds, "all seeds and viewport shapes move at 12 logical px/s")
	check(scenery.SCROLL_SPEED > 5.0 and scenery.SCROLL_SPEED < 22.0, "scenery is faster than distant clouds and slower than planets")
	check(all_decks and no_repeats, "all twelve features occur once per deck without adjacent boundary repeats")

	var stable_arena := Vector2(540.0, 1200.0)
	var stable_time: float = scenery.event_center_time(stable_arena, 25) + 2.347
	scenery.update_scenery(stable_arena, stable_time)
	var stable_state := snapshot(scenery)
	for frame in range(100):
		scenery.update_scenery(stable_arena, stable_time)
	check(same_snapshot(snapshot(scenery), stable_state), "paused absolute time keeps every surface and opacity unchanged")
	scenery.update_scenery(Vector2(1200.0, 540.0), 123456.0)
	scenery.update_scenery(stable_arena, stable_time)
	check(same_snapshot(snapshot(scenery), stable_state), "arbitrary distant seek and viewport change return to identical art and transforms")
	scenery.update_scenery(stable_arena, 0.0)
	var opening_visible := 0
	for surface in scenery.surfaces:
		opening_visible += 1 if surface.visible else 0
	check(opening_visible == 1 and scenery.slot_event_ids[0] == 0, "first feature starts in view without a cluster or negative events")
	check(scenery.surfaces == original_surfaces and scenery.materials == original_materials and scenery.atlases == original_atlases and scenery.get_child_count() == scenery.SLOT_COUNT, "long journeys reuse the same three surfaces, materials and two atlases")
	scenery.free()
	print("SCENERY SPACING: %d passed; %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)
