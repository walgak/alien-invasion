extends Node2D
## Render stars, gas, scenery and planets in depth order in one sky texture.
## SpaceFolds refracts that composite, so even the distant stars lens correctly.
## Physical tides remain subtle and independent from this optical displacement.
const SKY_SHADER = preload("res://shaders/space_background.gdshader")
const OCEAN_WORLD = preload("res://assets/backgrounds/nasa-blue-marble-2048.png")
const STAR_SHADER = preload("res://shaders/distant_stars.gdshader")
const CosmicScenery = preload("res://scripts/cosmic_scenery.gd")
const PlanetCatalog = preload("res://scripts/planet_catalog.gd")
const MAX_FIELDS := 4
const STAR_PARALLAX := 0.04
const GAS_PARALLAX := 0.10
const SCENERY_PARALLAX := 0.23
const PLANET_PARALLAX := 0.36
const OPENING_FADE := Vector2(0.36, 0.76)
const SECTOR_FADE := Vector2(0.94, 2.14)
const WEATHER_BLEND_SECONDS := 4.5
const WEATHER := [
	{"grade": Vector3(0.74, 1.05, 1.46), "light": Vector3(-0.87,-0.33,0.67), "wind": 0.32},
	{"grade": Vector3(1.70, 0.93, 0.48), "light": Vector3(0.81,-0.55,0.71), "wind": 0.69},
	{"grade": Vector3(1.31, 0.65, 1.35), "light": Vector3(0.22,0.82,0.86), "wind": 0.22},
	{"grade": Vector3(0.51, 1.43, 1.15), "light": Vector3(-0.76,0.65,0.64), "wind": 0.47},
	{"grade": Vector3(1.54, 0.67, 0.76), "light": Vector3(0.05,-0.93,0.94), "wind": 0.12},
]
var arena_size := Vector2(540.0,960.0)
var sky_material := ShaderMaterial.new()
var cloud_material := ShaderMaterial.new()
var star_material := ShaderMaterial.new()
var celestial_viewport: SubViewport
var celestial_surface: ColorRect
var cloud_surface: ColorRect
var star_surface: ColorRect
var cosmic_scenery: Node2D
var wind_strength := 0.45
var previous_time := 0.0
var planet_catalog := PlanetCatalog.worlds()
var planet_index := -1
var planet_origin_time := 0.0
var planet_origin_index := 0
var planet_visibility := 1.0
var queued_planet := -1
var planet_fade_start := 0.0
var planet_fade_duration := Vector2.ZERO
var planet_fade_from := 1.0
var planet_deck: Array[int] = []
var route_random := RandomNumberGenerator.new()
var flight_active := false
var flight_sector := 0
var weather_index := -1
var weather_start := 0.0
var weather_from_light := Vector3(-0.60, -0.72, 0.85)
var weather_from_grade := Vector3.ONE
var weather_from_wind := 0.45
var weather_light := weather_from_light
var weather_grade := weather_from_grade

func _init(route_seed: int = -1) -> void:
	if route_seed < 0:
		route_random.randomize()
	else:
		route_random.seed = route_seed
	star_material.shader = STAR_SHADER
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("ocean_world",OCEAN_WORLD)
	sky_material.set_shader_parameter("render_clouds",false)
	cloud_material.shader = SKY_SHADER
	cloud_material.set_shader_parameter("render_planets",false)
	celestial_viewport = SubViewport.new()
	celestial_viewport.transparent_bg = false
	celestial_viewport.disable_3d = true
	celestial_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	celestial_viewport.handle_input_locally = false
	add_child(celestial_viewport)
	star_surface = ColorRect.new()
	star_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_surface.material = star_material
	celestial_viewport.add_child(star_surface)
	# Gas uses a separate lightweight pass so it cannot wash over nearer art.
	# Both passes skip the other layer's expensive noise/planet calculations.
	cloud_surface = ColorRect.new()
	cloud_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloud_surface.material = cloud_material
	celestial_viewport.add_child(cloud_surface)
	# Painted rifts, shattered worlds and debris share the same sky texture and
	# refraction. Procedural planets render afterwards and naturally occlude them.
	cosmic_scenery = CosmicScenery.new()
	celestial_viewport.add_child(cosmic_scenery)
	celestial_surface = ColorRect.new()
	celestial_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	celestial_surface.material = sky_material
	celestial_viewport.add_child(celestial_surface)
	update_background(arena_size,0.0)

## Flight starts can seek ahead within the planet layer. Gas, stars and near
## scenery retain their own continuous clocks and travel distances.
func begin_flight(time: float) -> void:
	flight_active = true
	flight_sector = 0
	advance_scenery(time, OPENING_FADE)

func advance_scenery(time: float, fade: Vector2) -> void:
	queued_planet = draw_planet()
	planet_fade_start = time
	planet_fade_duration = fade
	planet_fade_from = planet_visibility
	weather_index = route_random.randi_range(0, WEATHER.size() - 1) if weather_index < 0 else (weather_index + 1) % WEATHER.size()
	weather_start = time
	weather_from_light = weather_light
	weather_from_grade = weather_grade
	weather_from_wind = wind_strength

func draw_planet() -> int:
	if planet_deck.is_empty():
		for index in range(planet_catalog.size()):
			planet_deck.append(index)
		for index in range(planet_deck.size() - 1, 0, -1):
			var other := route_random.randi_range(0, index)
			var kept := planet_deck[index]
			planet_deck[index] = planet_deck[other]
			planet_deck[other] = kept
	var previous := queued_planet if queued_planet >= 0 else planet_index
	# Prefer a visibly different material while dealing every authored world.
	var previous_surface: int = planet_catalog[previous].mode
	for index in range(planet_deck.size() - 1, -1, -1):
		if planet_catalog[planet_deck[index]].mode != previous_surface:
			return planet_deck.pop_at(index)
	for index in range(planet_deck.size() - 1, -1, -1):
		if planet_deck[index] != previous:
			return planet_deck.pop_at(index)
	# A very long sector can reach the final card through ordinary background
	# travel. Keep it in the deck until that world has left the viewport.
	return (previous + 1) % planet_catalog.size()

func update_planet_travel(arena: Vector2, time: float) -> void:
	if planet_fade_duration != Vector2.ZERO:
		var swap_time := planet_fade_start + planet_fade_duration.x
		if time < swap_time:
			planet_visibility = planet_fade_from * (1.0 - smoothstep(planet_fade_start, swap_time, time))
		else:
			if queued_planet >= 0:
				planet_origin_index = queued_planet
				planet_origin_time = swap_time
				queued_planet = -1
			planet_visibility = smoothstep(swap_time, swap_time + planet_fade_duration.y, time)
			if planet_visibility >= 1.0:
				planet_fade_duration = Vector2.ZERO
	var world_time := maxf(0.0, time - planet_origin_time)
	var next_planet := posmod(planet_origin_index + PlanetCatalog.pass_index(arena.y, world_time), planet_catalog.size())
	if next_planet != planet_index:
		planet_index = next_planet
		apply_planet(planet_catalog[planet_index])
	sky_material.set_shader_parameter("planet_time", world_time)
	sky_material.set_shader_parameter("planet_visibility", planet_visibility)

func update_weather(time: float) -> void:
	var style: Dictionary = WEATHER[weather_index]
	var blend := smoothstep(weather_start, weather_start + WEATHER_BLEND_SECONDS, time)
	weather_light = weather_from_light.lerp(style.light, blend)
	weather_grade = weather_from_grade.lerp(style.grade, blend)
	wind_strength = lerpf(weather_from_wind, style.wind, blend)
	sky_material.set_shader_parameter("world_light", weather_light)
	cloud_material.set_shader_parameter("sector_grade", weather_grade)

## Existing light/jitter callers keep using sky_material. Supplying the game
## additionally exposes a bounded set of active tides and sector wind strength.
func update_background(arena: Vector2, time: float, game: Node2D = null) -> void:
	arena_size = arena
	var logical_size := Vector2i(ceili(arena.x),ceili(arena.y))
	if celestial_viewport.size != logical_size:
		celestial_viewport.size = logical_size
		celestial_surface.size = arena
		cloud_surface.size = arena
		star_surface.size = arena
	star_material.set_shader_parameter("arena_size",arena)
	star_material.set_shader_parameter("visual_time",time)
	var camera_left: float = game.camera_left if game != null else 0.0
	var pan: float = camera_left - (game.arena.x - arena.x) * 0.5 if game != null else 0.0
	star_material.set_shader_parameter("camera_pan",pan * STAR_PARALLAX)
	cloud_material.set_shader_parameter("camera_pan",pan * GAS_PARALLAX)
	cosmic_scenery.position.x = -pan * SCENERY_PARALLAX
	sky_material.set_shader_parameter("camera_pan",pan * PLANET_PARALLAX)
	cosmic_scenery.update_scenery(arena, time)
	sky_material.set_shader_parameter("arena_size",arena)
	sky_material.set_shader_parameter("visual_time",time)
	cloud_material.set_shader_parameter("arena_size",arena)
	cloud_material.set_shader_parameter("visual_time",time)
	var fields := PackedVector4Array()
	if game != null:
		for well in game.gravity_fields.active_wells():
			if fields.size() >= MAX_FIELDS:
				break
			fields.append(Vector4(well.well_position.x-camera_left,well.well_position.y,-1.0 if well.kind == "black" else 1.0,well.well_scale))
		if flight_active and game.state == game.State.PLAYING and game.encounter == "endless":
			var cleared: int = game.bosses_defeated + game.colossi_defeated
			if cleared > flight_sector:
				flight_sector = cleared
				advance_scenery(time, SECTOR_FADE)
		if not flight_active:
			var weather := [0.85,0.34,0.10,0.012]
			var target: float = weather[(game.bosses_defeated*3)%4]
			wind_strength = lerpf(wind_strength,target,1.0-exp(-maxf(0.0,time-previous_time)*0.3))
	update_planet_travel(arena, time)
	if flight_active:
		update_weather(time)
	sky_material.set_shader_parameter("field_count",fields.size())
	cloud_material.set_shader_parameter("field_count",fields.size())
	fields.resize(MAX_FIELDS)
	sky_material.set_shader_parameter("gravity_fields",fields)
	cloud_material.set_shader_parameter("gravity_fields",fields)
	previous_time = time
	queue_redraw()

func apply_planet(planet: Dictionary) -> void:
	var palette: PackedColorArray = planet.palette
	var air: Color = planet.atmosphere
	var rings: Dictionary = planet.rings
	var tint: Color = rings.get("tint",Color.TRANSPARENT)
	var moons: Array = planet.moons
	var moon_orbits := PackedVector4Array()
	var moon_materials := PackedVector4Array()
	moon_orbits.resize(3)
	moon_materials.resize(3)
	for i in range(moons.size()):
		var moon: Dictionary = moons[i]
		var mineral: Color = moon.color
		moon_orbits[i] = Vector4(moon.radius,moon.orbit.x,moon.orbit.y,moon.phase)
		moon_materials[i] = Vector4(mineral.r,mineral.g,mineral.b,moon.surface)
	sky_material.set_shader_parameter("world_surface",planet.mode)
	sky_material.set_shader_parameter("world_placement",Vector2(planet.center,planet.radius))
	sky_material.set_shader_parameter("world_shape",planet.shape)
	sky_material.set_shader_parameter("world_landmark",planet.feature)
	sky_material.set_shader_parameter("world_shadow",Vector3(palette[0].r,palette[0].g,palette[0].b))
	sky_material.set_shader_parameter("world_body",Vector3(palette[1].r,palette[1].g,palette[1].b))
	sky_material.set_shader_parameter("world_accent",Vector3(palette[2].r,palette[2].g,palette[2].b))
	sky_material.set_shader_parameter("world_air",Vector4(air.r,air.g,air.b,air.a))
	sky_material.set_shader_parameter("world_seed",float(planet_index))
	sky_material.set_shader_parameter("ring_extent",rings.get("extent",Vector4.ZERO))
	sky_material.set_shader_parameter("ring_tint",Vector4(tint.r,tint.g,tint.b,tint.a))
	sky_material.set_shader_parameter("ring_pattern",rings.get("pattern",0))
	sky_material.set_shader_parameter("moon_count",moons.size())
	sky_material.set_shader_parameter("moon_orbits",moon_orbits)
	sky_material.set_shader_parameter("moon_materials",moon_materials)

func celestial_texture() -> ViewportTexture:
	# Existing callers set sky lighting/jitter after update_background and then
	# fetch this texture for SpaceFolds. Copy jitter here to keep both layers on
	# the same camera frame while retaining the existing sky_material API.
	var jitter: Variant = sky_material.get_shader_parameter("camera_jitter")
	cloud_material.set_shader_parameter("camera_jitter",jitter if jitter != null else Vector2.ZERO)
	return celestial_viewport.get_texture()
