extends ColorRect
## One refraction pass for the complete sky, including its distant stars.
## Actors and controls remain crisp above the optically distorted background.

const MAX_LENSES := 8
const MAX_STRANDS := 6
const MAX_TAP_RIPPLES := 16
const SOLAR_WIND_PARALLAX := 0.5
const PlayerWell = preload("res://scripts/player_well.gd")
const FoldShader = preload("res://shaders/space_folds.gdshader")
var lens_count := 0
var strand_count := 0
var tap_ripple_count := 0
var white_edge_strength := 0.0
var white_edge_release := 0.0

## Construct defaults before this object enters the scene tree; do not depend on ready child nodes here.
func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = -20
	material = ShaderMaterial.new()
	material.shader = FoldShader

## Pack visible lens and tether geometry into fixed-size shader arrays, keeping GPU work bounded.
func update_effects(game: Node2D) -> void:
	var view_bounds: Rect2 = game.visible_playfield()
	size = view_bounds.size
	position = view_bounds.position
	material.set_shader_parameter("camera_left", position.x)
	material.set_shader_parameter("wind_pan", (position.x - (game.arena.x-size.x) * 0.5) * SOLAR_WIND_PARALLAX)
	material.set_shader_parameter("celestial_texture",game.space_background.celestial_texture())
	material.set_shader_parameter("solar_activity",game.space_background.wind_strength)
	var lenses := PackedVector4Array()
	var styles := PackedVector4Array()
	# An alpha of zero uses the usual cool fold tint; active wells supply their
	# own palette so the refracted sky agrees with the visible accretion flow.
	var lens_colors := PackedVector4Array()
	lens_colors.resize(MAX_LENSES)
	# Only active fields carry a travelled wave phase. Other optical effects
	# retain their own clocks; -1 identifies them to the fragment shader.
	var wave_distances := PackedFloat32Array()
	wave_distances.resize(MAX_LENSES)
	wave_distances.fill(-1.0)
	var strands := PackedVector4Array()
	var strand_styles := PackedVector4Array()
	var boss: Node2D = game.boss
	white_edge_strength = 0.0
	white_edge_release = 0.0
	for well in game.gravity_fields.active_wells():
		if well.kind == "white":
			white_edge_strength = 1.0
	for effect in game.gravity_fields.exits:
		if effect.kind == "white":
			white_edge_release = maxf(white_edge_release, 1.0 - clampf(effect.age / 1.2, 0.0, 1.0))
	# Safe-area insets identify rounded home-indicator iPhones. Keep desktop and
	# square displays square; a conservative corner follows the physical inset.
	var corner_radius := clampf(game.bottom_inset * 1.5, 24.0, 58.0) if OS.get_name() == "iOS" and game.bottom_inset > 0.0 else 0.0
	material.set_shader_parameter("screen_corner_radius", corner_radius)
	material.set_shader_parameter("edge_strength", white_edge_strength)
	material.set_shader_parameter("edge_release", white_edge_release)
	material.set_shader_parameter("visual_time", game.visual_time)
	# Only collected equipment keeps a standing dome. Resistance taps use a
	# separate pool so each press has its own outward front after finger release.
	var full_shield: bool = game.combat.shield_time > 0.0
	if game.ship.visible and game.death_time <= 0.0 and full_shield:
		# Restore the earlier concentrated warp radius inside the new, larger
		# protective dome. Hull coverage/physics still use the full shield radius.
		var warp_radius: float = game.combat.shield_radius() / 1.2
		lenses.append(Vector4(game.ship.position.x, game.ship.position.y, warp_radius+90.0, 13.5))
		styles.append(Vector4(warp_radius, 1.0, 3.0, game.visual_time))
	# Keep lens distortion on the fallback horizon during a gravity death.
	if game.death_time > 0.0 and game.death_is_gravity and game.death_synthetic:
		var radius: float = game.death_radius
		lenses.append(Vector4(game.death_target.x, game.death_target.y, radius + 125.0, 1.4))
		styles.append(Vector4(radius, -1.0, 0.0, game.visual_time))
		var tint: Color = game.death_hole_color
		lens_colors[lenses.size()-1] = Vector4(tint.r, tint.g, tint.b, 1.0)
	if is_instance_valid(boss) and boss.visible and boss.holds_steering():
		append_active_well(boss, lenses, styles, lens_colors, wave_distances)
	for well in game.lingering_wells:
		if well.kind in ["black", "white"] and well.holds_steering():
			append_active_well(well, lenses, styles, lens_colors, wave_distances)
	# Colliding white pressure fronts have their own outward-moving optical
	# surface before both fields release. Fronts never alter lethal core size.
	for well in game.gravity_fields.active_wells():
		if well.kind == "white" and lenses.size() < MAX_LENSES:
			var front: float = well.get("pressure_front_radius") if well.get("pressure_front_radius") != null else 0.0
			if front > 31.0*well.well_scale+1.0:
				lenses.append(Vector4(well.well_position.x,well.well_position.y,front+80.0,1.8))
				styles.append(Vector4(front,1.0,2.0,game.visual_time))
	var collapses: Variant = game.gravity_fields.get("collapses")
	if collapses is Array:
		for collapse in collapses:
			if collapse.kind not in ["black", "white"]:
				continue
			if lenses.size() >= MAX_LENSES:
				break
			var progress: float = clampf(collapse.age/collapse.OPEN_TIME,0.0,1.0)
			var radius := lerpf(110.0,8.0,progress) if collapse.kind == "black" else lerpf(20.0,155.0,progress)
			lenses.append(Vector4(collapse.position.x,collapse.position.y,radius+75.0,2.0))
			styles.append(Vector4(radius,-1.0 if collapse.kind == "black" else 1.0,2.0,game.visual_time))
	# Boss immunity reads as the same refractive bubble as the player's shield.
	# This visual does not change the guard-based damage gate.
	if is_instance_valid(boss) and boss.visible and (game.boss_is_shielded() or boss.has_player_gravity_threat()) and lenses.size() < MAX_LENSES:
		var guards: Array = game.enemies.filter(func(enemy: Node2D) -> bool: return enemy.shield_guard)
		var shield_strength := float(guards.size()) / maxf(1.0, boss.guard_total)
		var gravity_shield: bool = boss.has_player_gravity_threat()
		lenses.append(Vector4(boss.body_position.x, boss.body_position.y, boss.shield_radius() + 81.0, 8.5 if gravity_shield else 2.0 + shield_strength * 4.5))
		styles.append(Vector4(boss.shield_radius(), 1.0, 3.0, game.visual_time))
	# Manual targeting and the final third-second of automatic targeting share
	# the same refraction clock, so both launches gather plasma before firing.
	var gravity_preparation: float = game.combat.gravity_preparation_time()
	if gravity_preparation >= 0.0 and lenses.size() < MAX_LENSES:
		var muzzle: Vector2 = game.ship.muzzle_position(game.weapons.level, 0, true)
		var preparation: float = 1.0 - clampf(gravity_preparation * 3.0, 0.0, 1.0)
		lenses.append(Vector4(muzzle.x, muzzle.y, 75.0, 1.5 + preparation * 2.5))
		styles.append(Vector4(4.0 + (1.0 - preparation) * 20.0, -1.0, 1.0, game.visual_time))
	if game.death_visual.has_method("warp_state") and lenses.size() < MAX_LENSES:
		var death_warp: Dictionary = game.death_visual.warp_state()
		if not death_warp.is_empty():
			var at: Vector2 = death_warp.at
			var radius: float = death_warp.radius
			lenses.append(Vector4(at.x, at.y, radius + 100.0, death_warp.strength))
			styles.append(Vector4(radius, 1.0, 4.0, game.visual_time))
	# Ordinary shockwaves retain the lens pool. Tap fronts have independent
	# bounded uniforms and cannot displace active gravity wells or be starved.
	for wave in game.gravity_fields.shockwaves:
		if lenses.size() >= MAX_LENSES:
			break
		var progress: float = clampf((wave.age - 0.35) / 0.75, 0.0, 1.0)
		var radius: float = maxf(14.0, wave.radius * progress)
		lenses.append(Vector4(wave.at.x, wave.at.y, radius + 70.0, 1.8 * (1.0 - progress)))
		styles.append(Vector4(radius, 1.0, 2.0, game.visual_time))
	for effect in game.gravity_fields.exits:
		if lenses.size() >= MAX_LENSES:
			break
		var black: bool = effect.kind == "black"
		var age: float = effect.age
		var radius: float = effect.radius + clampf(age / 0.95, 0.0, 1.0) * 180.0
		if black and age < 0.55:
			radius = (effect.radius + 95.0) * (1.0 - age / 0.55)
		lenses.append(Vector4(effect.at.x, effect.at.y, radius + 75.0, 1.5 * (1.0 - age / 1.2)))
		styles.append(Vector4(maxf(radius, 2.0), -1.0 if black else 1.0, 2.0, game.visual_time))
	for well in game.lingering_wells:
		if well.kind == "asteroid" and lenses.size() < MAX_LENSES:
			var core: Vector2 = well.body_position + Vector2(0, 42)
			lenses.append(Vector4(core.x, core.y, 65.0, 0.4))
			styles.append(Vector4(15.0, -1.0, 1.0, well.animation_time))
		if well.kind not in ["black", "white"]:
			continue
		if lenses.size() >= MAX_LENSES:
			break
		if well is PlayerWell and well.phase == "warning":
			lenses.append(Vector4(well.cannon_position.x, well.cannon_position.y, 57.0, 0.85))
			styles.append(Vector4(10.0, -1.0, 1.0, well.animation_time))
			continue
		# Active wells were already packed ahead of cosmetic pulses above.
	if is_instance_valid(boss) and boss.visible:
		if boss.kind in ["black", "white"] and boss.phase in ["warning", "active"]:
			if boss.phase == "warning" and lenses.size() < MAX_LENSES:
				lenses.append(Vector4(boss.well_position.x, boss.well_position.y, 112.0, 0.3))
				styles.append(Vector4(25.0, 1.0 if boss.kind == "white" else -1.0, 0.0, boss.animation_time))
				set_well_color(boss, lenses.size() - 1, lens_colors)
			if boss.cannon_active:
				if lenses.size() < MAX_LENSES:
					lenses.append(Vector4(boss.cannon_position.x, boss.cannon_position.y, 57.0, 0.85))
					styles.append(Vector4(10.0, 1.0, 1.0, boss.animation_time))
				var tail: Vector2 = boss.cannon_position - boss.cannon_velocity.normalized() * 112.0
				strands.append(Vector4(tail.x, tail.y, boss.cannon_position.x, boss.cannon_position.y))
				strand_styles.append(Vector4(20.0, 0.75, boss.animation_time, 1.0))
		elif boss.kind == "asteroid" and boss.phase in ["active", "clearing"] and lenses.size() < MAX_LENSES:
			lenses.append(Vector4(boss.body_position.x, boss.body_position.y, 87.0, 0.28))
			styles.append(Vector4(36.0, -1.0, 1.0, boss.animation_time))
	for rock in game.asteroids:
		if lenses.size() < MAX_LENSES and view_bounds.grow(rock.radius + 39.0).has_point(rock.position):
			var strength := 0.65 if rock.motion_phase != "flight" else 0.3
			lenses.append(Vector4(rock.position.x, rock.position.y, rock.radius + 39.0, strength))
			styles.append(Vector4(rock.radius * 0.85, -1.0, 1.0, game.visual_time))
		if rock.fold_life > 0.0 and strands.size() < MAX_STRANDS and fold_visible(view_bounds, rock.fold_origin, rock.position, 16.0 + rock.radius * 0.2):
			var alpha: float = rock.fold_life / rock.RELEASE_FADE_SECONDS
			strands.append(Vector4(rock.fold_origin.x, rock.fold_origin.y, rock.position.x, rock.position.y))
			strand_styles.append(Vector4(16.0 + rock.radius * 0.2, alpha, game.visual_time, -1.0))
	for enemy in game.enemies:
		if not enemy.summoned or enemy.fold_life <= 0.0:
			continue
		if lenses.size() < MAX_LENSES and view_bounds.grow(58.0).has_point(enemy.position):
			lenses.append(Vector4(enemy.position.x, enemy.position.y, 58.0, 0.5))
			styles.append(Vector4(22.0, -1.0, 1.0, game.visual_time))
		if strands.size() < MAX_STRANDS and fold_visible(view_bounds, enemy.fold_origin, enemy.position, 20.0):
			strands.append(Vector4(enemy.fold_origin.x, enemy.fold_origin.y, enemy.position.x, enemy.position.y))
			strand_styles.append(Vector4(20.0, enemy.fold_life / enemy.RELEASE_FADE_SECONDS, game.visual_time, -1.0))
	lens_count = mini(lenses.size(), MAX_LENSES)
	strand_count = mini(strands.size(), MAX_STRANDS)
	lenses.resize(MAX_LENSES)
	styles.resize(MAX_LENSES)
	strands.resize(MAX_STRANDS)
	strand_styles.resize(MAX_STRANDS)
	material.set_shader_parameter("arena_size", size)
	material.set_shader_parameter("lens_count", lens_count)
	material.set_shader_parameter("lenses", lenses)
	material.set_shader_parameter("lens_styles", styles)
	material.set_shader_parameter("lens_colors", lens_colors)
	material.set_shader_parameter("wave_distances", wave_distances)
	material.set_shader_parameter("wave_length", game.gravity_fields.RIPPLE_WAVELENGTH)
	material.set_shader_parameter("strand_count", strand_count)
	material.set_shader_parameter("strands", strands)
	material.set_shader_parameter("strand_styles", strand_styles)
	var tap_ripples: PackedVector4Array = game.combat.tap_ripple_parameters()
	tap_ripple_count = mini(tap_ripples.size(),MAX_TAP_RIPPLES) if game.ship.visible and game.death_time<=0.0 else 0
	tap_ripples.resize(MAX_TAP_RIPPLES)
	material.set_shader_parameter("tap_ripple_count",tap_ripple_count)
	material.set_shader_parameter("tap_ripples",tap_ripples)
	var reduced: bool = game.progress.reduced_effects
	var strength: float = game.progress.distortion_strength
	material.set_shader_parameter("refraction_strength", minf(strength, 0.32) if reduced else strength)
	material.set_shader_parameter("effect_glow", 0.45 if reduced else 1.0)
	# This pass presents the complete sky, so it remains visible without lenses.
	visible = true

func fold_visible(view_bounds: Rect2, from: Vector2, to: Vector2, width: float) -> bool:
	return Rect2(from, to - from).abs().grow(width * 2.8).intersects(view_bounds)

## Amplify only active gravity throats; all shield, pulse and tether values stay
## independent. The shared eight-lens budget bounds fragment work on the phone.
func append_active_well(well: Node2D, lenses: PackedVector4Array, styles: PackedVector4Array, colors: PackedVector4Array, waves: PackedFloat32Array) -> void:
	if lenses.size() >= MAX_LENSES:
		return
	# Reach every corner even if a merging field moves beyond the screen. The
	# ellipse safety margin preserves the existing local throat shape while the
	# new circular lake waves extend across the complete background.
	var reach := 0.0
	for corner in [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]:
		reach = maxf(reach, well.well_position.distance_to(position + corner))
	lenses.append(Vector4(well.well_position.x, well.well_position.y, reach / 0.83 + 112.0, 1.4))
	styles.append(Vector4(well.game.gravity_fields.core_radius(well), 1.0 if well.kind == "white" else -1.0, 0.0, well.animation_time))
	waves[lenses.size()-1] = well.game.gravity_fields.ripple_distance(well)
	set_well_color(well, lenses.size() - 1, colors)

## White holes keep an icy fold tint while black holes inherit their owner's
## stable color, including the player's blue wells and merged/lingering fields.
func set_well_color(well: Node2D, index: int, colors: PackedVector4Array) -> void:
	var tint: Color = Color("b9f8ff") if well.kind == "white" else well.hole_color
	colors[index] = Vector4(tint.r, tint.g, tint.b, 1.0)
