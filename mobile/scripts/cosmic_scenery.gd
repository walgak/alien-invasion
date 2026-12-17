extends Node2D
## Reusable near-background scenery, composited behind the procedural planets.
## Absolute simulation time determines every selection and transform, so pause
## and arbitrary test seeks cannot consume randomness or change the sequence.

const SceneryShader = preload("res://shaders/cosmic_scenery.gdshader")
const ATLAS_PATHS := [
	"res://assets/backgrounds/cosmic-atlas-a.png",
	"res://assets/backgrounds/cosmic-atlas-b.png"
]
const FEATURE_COUNT := 12
const SLOT_COUNT := 3
## Logical pixels per second: clouds drift at 5 and planets at 22. Scenery is
## the next-nearest layer after planets, independent of screen or sprite size.
const SCROLL_SPEED := 12.0
const MIN_WIDTH := 0.63
const MAX_WIDTH := 0.96
const MAX_ANGLE := 0.24
const MAX_TURN := 0.10
var sequence_seed := 731927
var maximum_aspect := 1.0

var surfaces: Array[ColorRect] = []
var materials: Array[ShaderMaterial] = []
var atlases: Array[Texture2D] = []
var slot_event_ids: Array[int] = [-1, -1, -1]
var slot_feature_ids: Array[int] = [-1, -1, -1]
var slot_x := PackedFloat32Array([0.0, 0.0, 0.0])
var slot_width := PackedFloat32Array([0.0, 0.0, 0.0])
var slot_aspect := PackedFloat32Array([1.0, 1.0, 1.0])
var slot_sway := PackedFloat32Array([0.0, 0.0, 0.0])
var slot_phase := PackedFloat32Array([0.0, 0.0, 0.0])
var slot_angle := PackedFloat32Array([0.0, 0.0, 0.0])
var slot_turn := PackedFloat32Array([0.0, 0.0, 0.0])
var slot_opacity := PackedFloat32Array([0.0, 0.0, 0.0])

func _init(seed_value: int = -1) -> void:
	# A fresh journey on each app launch; deterministic within that journey so
	# pausing or seeking never rerolls a feature already in view.
	var random := RandomNumberGenerator.new()
	random.randomize()
	sequence_seed = seed_value if seed_value >= 0 else random.randi_range(1, 1000000000)
	for slot in range(SLOT_COUNT):
		var surface := ColorRect.new()
		surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
		surface.visible = false
		var finish := ShaderMaterial.new()
		finish.shader = SceneryShader
		surface.material = finish
		add_child(surface)
		surfaces.append(surface)
		materials.append(finish)
	reload_atlases()

## Atlas dimensions may differ; each image still has two columns and three rows.
## This explicit reload also lets a render fixture attach freshly generated art.
func reload_atlases() -> void:
	atlases.clear()
	maximum_aspect = 0.0
	for path in ATLAS_PATHS:
		var texture: Texture2D = load(path) if ResourceLoader.exists(path) else null
		atlases.append(texture)
		if texture != null:
			var atlas_size := texture.get_size()
			maximum_aspect = maxf(maximum_aspect, (atlas_size.y / 3.0) / (atlas_size.x / 2.0))
	slot_event_ids.fill(-1)

func atlases_ready() -> bool:
	return atlases.size() == 2 and atlases[0] != null and atlases[1] != null

## Each chronology block contains every feature exactly once. The boundary
## adjustment only swaps the first two cards, leaving the previous last stable.
func deck_for_cycle(cycle: int) -> Array[int]:
	var deck := shuffled_deck(maxi(cycle, 0))
	if cycle > 0:
		var previous := shuffled_deck(cycle - 1)
		if deck[0] == previous[FEATURE_COUNT - 1]:
			var first := deck[0]
			deck[0] = deck[1]
			deck[1] = first
	return deck

func shuffled_deck(cycle: int) -> Array[int]:
	var random := RandomNumberGenerator.new()
	random.seed = sequence_seed + cycle * 104729
	var deck: Array[int] = []
	for feature in range(FEATURE_COUNT):
		deck.append(feature)
	for index in range(FEATURE_COUNT - 1, 0, -1):
		var other := random.randi_range(0, index)
		var value := deck[index]
		deck[index] = deck[other]
		deck[other] = value
	return deck

## Public deterministic progression hook for tests; feature IDs 0..5 use atlas
## A and 6..11 atlas B, in row-major order.
func feature_for_event(event_id: int) -> int:
	if event_id < 0:
		return -1
	var cycle := int(event_id / FEATURE_COUNT)
	return deck_for_cycle(cycle)[event_id % FEATURE_COUNT]

## Called only when a recycled slot receives a new event, never every frame.
func configure_event(slot: int, event_id: int) -> void:
	slot_event_ids[slot] = event_id
	var feature := feature_for_event(event_id)
	slot_feature_ids[slot] = feature
	var atlas_index := int(feature / 6)
	var cell_index := feature % 6
	var texture := atlases[atlas_index]
	materials[slot].set_shader_parameter("atlas", texture)
	materials[slot].set_shader_parameter("cell", Vector4(float(cell_index % 2) * 0.5, float(int(cell_index / 2)) / 3.0, 0.5, 1.0 / 3.0))
	var atlas_size := texture.get_size()
	slot_aspect[slot] = (atlas_size.y / 3.0) / (atlas_size.x / 2.0)
	var random := RandomNumberGenerator.new()
	random.seed = sequence_seed + event_id * 130363 + 47
	# Alternate screen halves while varying the exact location; a broad feature
	# can crop gently into the edge, leaving the centre open for ships and fire.
	var side := -1.0 if event_id % 2 == 0 else 1.0
	slot_x[slot] = 0.5 + side * random.randf_range(0.19, 0.32)
	slot_width[slot] = random.randf_range(MIN_WIDTH, MAX_WIDTH)
	slot_sway[slot] = random.randf_range(0.022, 0.055)
	slot_phase[slot] = random.randf_range(0.0, TAU)
	slot_angle[slot] = random.randf_range(-MAX_ANGLE, MAX_ANGLE)
	slot_turn[slot] = random.randf_range(-MAX_TURN, MAX_TURN)
	slot_opacity[slot] = random.randf_range(0.43, 0.55)
	var hue := random.randf_range(-0.10, 0.10)
	materials[slot].set_shader_parameter("hue_cos", cos(hue))
	materials[slot].set_shader_parameter("hue_sin", sin(hue))
	materials[slot].set_shader_parameter("brightness", random.randf_range(0.57, 0.71))

## Bound the full vertical extent at every allowed scale and rotation. The
## rectangle's height is width * (aspect * cos(angle) + sin(angle)); use its
## maximum over the complete tilt range, including the slow turn in flight.
func maximum_feature_height(arena: Vector2) -> float:
	var angle := minf(MAX_ANGLE + MAX_TURN * 0.5, atan(1.0 / maxf(maximum_aspect, 0.001)))
	return arena.x * MAX_WIDTH * (maximum_aspect * cos(angle) + sin(angle))

## Even the largest two rotated rectangles have a whole empty screen between
## their edges. Transparent atlas margins give the visible art extra room.
## The pixel margin protects the lower bound from floating-point roundoff.
func event_pitch(arena: Vector2) -> float:
	return arena.y + maximum_feature_height(arena) + 1.0

func feature_interval(arena: Vector2) -> float:
	return event_pitch(arena) / SCROLL_SPEED

## Public staging hook: centre an event for visual probes without assuming a
## particular viewport, aspect ratio, art size or old fixed 26-second cadence.
func event_center_time(arena: Vector2, event_id: int) -> float:
	return float(maxi(event_id, 0)) * feature_interval(arena)

## Only three transforms and opacity uniforms change per frame. Node, texture
## and material counts stay fixed through arbitrarily many scenery cycles.
func update_scenery(arena: Vector2, visual_time: float) -> void:
	if not atlases_ready():
		return
	var maximum_height := maximum_feature_height(arena)
	var pitch := event_pitch(arena)
	# Event zero starts in view. Each later event enters from beyond the top;
	# subtraction makes all centres translate at exactly SCROLL_SPEED.
	var travel := maxf(visual_time, 0.0) * SCROLL_SPEED
	var newest_event := int(floor((travel + arena.y * 0.5 + maximum_height * 0.5) / pitch))
	for surface in surfaces:
		surface.visible = false
	for offset in range(SLOT_COUNT):
		var event_id := newest_event - offset
		if event_id < 0:
			continue
		var slot := event_id % SLOT_COUNT
		if slot_event_ids[slot] != event_id:
			configure_event(slot, event_id)
		var center_y := arena.y * 0.5 + travel - float(event_id) * pitch
		var progress := clampf((center_y + maximum_height * 0.5) / (arena.y + maximum_height), 0.0, 1.0)
		var extent := arena.x * slot_width[slot]
		var size := Vector2(extent, extent * slot_aspect[slot])
		var center := Vector2(arena.x * (slot_x[slot] + sin(progress * PI + slot_phase[slot]) * slot_sway[slot]), center_y)
		var surface := surfaces[slot]
		surface.size = size
		surface.pivot_offset = size * 0.5
		surface.position = center - size * 0.5
		surface.rotation = slot_angle[slot] + (progress - 0.5) * slot_turn[slot]
		var half_height := (size.x * absf(sin(surface.rotation)) + size.y * absf(cos(surface.rotation))) * 0.5
		surface.visible = center_y + half_height > 0.0 and center_y - half_height < arena.y
		var fade := smoothstep(0.0, 0.13, progress) * (1.0 - smoothstep(0.84, 1.0, progress))
		materials[slot].set_shader_parameter("opacity", slot_opacity[slot] * fade)
