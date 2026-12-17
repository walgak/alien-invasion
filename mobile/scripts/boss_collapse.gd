extends Node2D
## Fragments retain the boss's last rendered 3D pose and structural damage.
## Authored energy is blended and advected continuously over the real pieces;
## the eight reference poses never dictate the cadence of the physical breakup.
## The actual gravity field still begins at 0.65s and lasts eight seconds.
const DeathShader = preload("res://shaders/boss_destruction.gdshader")
const SHEETS := {
	"black": preload("res://assets/bosses/destruction/black-collapse.png"),
	"white": preload("res://assets/bosses/destruction/white-burst.png"),
	"asteroid": preload("res://assets/bosses/destruction/asteroid-shatter.png")
}
# The supplied frames vary slightly in spacing. Explicit pixel bounds keep a
# neighbor's wing out of the frame, and reactor pivots keep the effect anchored.
const BOUNDARIES := {
	"black": [0, 317, 604, 872, 1145, 1426, 1698, 1929, 2172],
	"white": [0, 279, 515, 795, 1056, 1381, 1630, 1891, 2172],
	"asteroid": [0, 289, 551, 809, 1085, 1374, 1646, 1908, 2172]
}
const PIVOTS := {
	"black": [Vector2(167,350), Vector2(464,350), Vector2(740,354), Vector2(1015,355), Vector2(1302,365), Vector2(1570,370), Vector2(1822,373), Vector2(2050,380)],
	"white": [Vector2(143,355), Vector2(397,355), Vector2(658,357), Vector2(927,360), Vector2(1207,360), Vector2(1492,364), Vector2(1757,364), Vector2(2027,366)],
	"asteroid": [Vector2(155,354), Vector2(420,356), Vector2(681,358), Vector2(945,357), Vector2(1225,358), Vector2(1509,363), Vector2(1765,367), Vector2(2028,360)]
}
# The strips were packed into narrow cells. Restoring each intact hull to the
# 272px gameplay footprint prevents an abrupt skinny-shape change on death.
const PIXELS_PER_UNIT := {
	"black": Vector2(1.0 / 0.84, 1.0 / 0.65),
	"white": Vector2(1.0 / 0.98, 1.0 / 0.70),
	"asteroid": Vector2(1.0 / 0.94, 1.0 / 0.765)
}
const OPEN_TIME := 0.65
const DURATION := 1.45
const SOURCE_FADE_TIME := 0.15
# Summed fractional render deltas must not postpone a boundary by one frame.
const TIME_EPSILON := 0.000000001
const QUAD_SIZE := 360.0
var game: Node2D
var kind := "black"
var tint := Color("a45cff")
var size := 1.8
var age := 0.0
var opened := false
var hull: Node2D
var sheet: MeshInstance2D
var finish: ShaderMaterial
static var cached_mesh: ArrayMesh
var source_breach_ages := PackedFloat32Array()
var source_breach_openings := PackedFloat32Array()
var frozen_model: Node

func _ready() -> void:
	if not source_breach_ages.is_empty():
		hull.artwork.breaches.ages = source_breach_ages
		hull.artwork.breaches.openings = source_breach_openings
		hull.refresh_artwork()

func configure(source: Node2D) -> void:
	position = source.body_position
	kind = source.kind
	tint = source.hole_color
	size = source.well_scale * 1.8
	z_as_relative = false
	z_index = 28
	var snapshot: Texture2D
	var frame_size := 320.0
	if is_instance_valid(source.artwork) and is_instance_valid(source.artwork.get("model")):
		# Retain the viewport itself: reading GPU pixels back or building a second
		# 3D boss on this frame would stall the defeat animation on mobile.
		frozen_model = source.artwork.model
		frozen_model.freeze()
		snapshot = frozen_model.texture()
		frame_size = frozen_model.FRAME
		source.artwork.model = null
		frozen_model.reparent(self)
		var frozen_surface := MeshInstance2D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * frame_size
		frozen_surface.mesh = quad
		# Keep the upright canvas orientation of the live boss. The fracture
		# mesh below already supplies conventional top-to-bottom 2D UVs.
		frozen_surface.scale.y = -1.0
		frozen_surface.texture = snapshot
		frozen_surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		hull = frozen_surface
		add_child(hull)
	else:
		# Legacy fixtures and detached old art retain their compatible fallback.
		# A live 3D boss always keeps its own armor as the fragment source.
		hull = game.Boss.new()
		hull.game = game
		hull.kind = kind
		hull.hole_color = tint
		hull.animation_time = source.animation_time
		hull.max_health = source.max_health
		hull.health = source.health
		hull.collapse_snapshot = true
		add_child(hull)
		if is_instance_valid(source.artwork):
			source_breach_ages = source.artwork.breaches.ages.duplicate()
			source_breach_openings = source.artwork.breaches.openings.duplicate()
		hull.queue_redraw()
	sheet = MeshInstance2D.new()
	sheet.texture = snapshot if snapshot != null else SHEETS[reference_kind(kind)]
	sheet.mesh = fracture_mesh()
	# The same bounded fracture mesh covers a capital ship's entire frozen
	# viewport. UVs stay normalized instead of cutting out only its center.
	if kind=="colossus": sheet.scale = Vector2.ONE*(frame_size/320.0)
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	finish = make_finish(kind, snapshot, 320.0 if kind=="colossus" else frame_size)
	sheet.material = finish
	add_child(sheet)
	refresh_sheet()

## Simulation time, not wall time: a pause freezes every piece and frame blend.
func step(delta: float) -> void:
	if delta <= 0.0 or is_queued_for_deletion():
		return
	age += delta
	refresh_sheet()
	if age + TIME_EPSILON >= OPEN_TIME and not opened:
		opened = true
		if kind in ["black", "white"] and game.state == game.State.PLAYING:
			open_death_well()
	if age + TIME_EPSILON >= DURATION:
		game.gravity_fields.collapses.erase(self)
		queue_free()

## Only the gravity bosses produce a new field. Their previous cannon or active
## attack lives in a separate detached node and is never touched by this effect.
func open_death_well() -> void:
	var well = game.Boss.new()
	well.game = game
	well.kind = kind
	well.hole_color = tint
	well.lingering = true
	well.phase = "active"
	well.body_position = position
	well.well_position = position
	well.well_scale = size
	well.well_duration = game.Boss.ACTIVE_SECONDS * 2.0
	game.add_child(well)
	game.lingering_wells.append(well)
	game.combat.vibrate(kind + "_spawn")
	game.sound.play_effect("rift")

## One material update drives every shard, spark and energy curve continuously.
func refresh_sheet() -> void:
	var changeover := smoothstep(0.0, SOURCE_FADE_TIME, age)
	if hull.visible:
		hull.modulate.a = 1.0 - changeover
		if age >= SOURCE_FADE_TIME:
			hull.hide()
	finish.set_shader_parameter("effect_time", age)
	finish.set_shader_parameter("opacity", changeover * (1.0 - smoothstep(1.05, DURATION, age)))
	finish.set_shader_parameter("light_strength", 0.5 if game.progress.reduced_effects else 1.0)

static func make_finish(boss_kind: String, snapshot: Texture2D = null, frame_size: float = 320.0) -> ShaderMaterial:
	var comet := boss_kind == "comet"
	var capital := boss_kind == "colossus"
	boss_kind = reference_kind(boss_kind)
	var material := ShaderMaterial.new()
	material.shader = DeathShader
	material.set_shader_parameter("sheet_texture", snapshot if snapshot != null else SHEETS[boss_kind])
	material.set_shader_parameter("model_snapshot", snapshot != null)
	material.set_shader_parameter("source_frame_size", frame_size)
	material.set_shader_parameter("pixels_per_unit", PIXELS_PER_UNIT[boss_kind])
	material.set_shader_parameter("frame_a", Vector4(0.5, 110.0, BOUNDARIES[boss_kind][1] - 0.5, 610.0))
	material.set_shader_parameter("pivot_a", PIVOTS[boss_kind][0])
	material.set_shader_parameter("boss_kind", 0 if boss_kind == "black" else (1 if boss_kind == "white" else 2))
	material.set_shader_parameter("comet_palette",comet)
	material.set_shader_parameter("capital_palette",capital)
	material.set_shader_parameter("reference_texture", SHEETS[boss_kind])
	var reference_frames := PackedVector4Array()
	var reference_pivots := PackedVector2Array()
	for index in range(8):
		reference_frames.append(Vector4(BOUNDARIES[boss_kind][index] + 1.5, 85.0, BOUNDARIES[boss_kind][index + 1] - 1.5, 635.0))
		reference_pivots.append(PIVOTS[boss_kind][index])
	material.set_shader_parameter("reference_frames", reference_frames)
	material.set_shader_parameter("reference_pivots", reference_pivots)
	return material

static func reference_kind(boss_kind: String) -> String:
	if boss_kind=="comet": return "asteroid"
	if boss_kind=="colossus": return "white"
	return boss_kind

## A shared, deterministic irregular mesh is built during shader warmup.
## Armor chunks and 64 sparks are vertices, never per-frame nodes.
static func fracture_mesh() -> ArrayMesh:
	if cached_mesh != null:
		return cached_mesh
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var attributes := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 314159
	var grid := 11
	var sites := PackedVector2Array()
	for y in range(grid):
		for x in range(grid):
			var point := (Vector2(x,y) + Vector2(rng.randf_range(0.15,0.85), rng.randf_range(0.15,0.85))) / float(grid)
			sites.append((point - Vector2.ONE * 0.5) * QUAD_SIZE)
	# Voronoi fracture cells have varied five/six-sided silhouettes. A triangle
	# fan tessellates each cell, but all vertices share one rigid-piece motion.
	for center in sites:
		var polygon := PackedVector2Array([Vector2(-180,-180), Vector2(180,-180), Vector2(180,180), Vector2(-180,180)])
		for other in sites:
			if center == other or center.distance_squared_to(other) > 120.0 * 120.0: continue
			var normal: Vector2 = other - center
			var midpoint: Vector2 = (other + center) * 0.5
			var clipped := PackedVector2Array()
			for i in range(polygon.size()):
				var a := polygon[i]
				var b := polygon[(i+1) % polygon.size()]
				var da := (a-midpoint).dot(normal)
				var db := (b-midpoint).dot(normal)
				if da <= 0.0: clipped.append(a)
				if (da <= 0.0) != (db <= 0.0): clipped.append(a.lerp(b, da/(da-db)))
			polygon = clipped
		var encoded := center / QUAD_SIZE + Vector2.ONE * 0.5
		var attribute := Color(encoded.x, encoded.y, rng.randf(), 1.0)
		for i in range(1,polygon.size()-1):
			for index in [0,i,i+1]:
				vertices.append(polygon[index])
				uvs.append(polygon[index] / QUAD_SIZE + Vector2.ONE * 0.5)
				attributes.append(attribute)
	# A single broad energy surface, then small moving sparks. Per-vertex alpha
	# selects the primitive type; it is data, not display opacity.
	var corners := [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]
	for index in [0,1,2,0,2,3]:
		vertices.append(corners[index] * 310.0)
		uvs.append(corners[index] * 0.5 + Vector2.ONE * 0.5)
		attributes.append(Color(0.5,0.5,0.0,0.0))
	for spark in range(64):
		var bearing := TAU * float(spark) / 64.0 + rng.randf_range(-0.04,0.04)
		var center := Vector2.from_angle(bearing) * rng.randf_range(20.0,120.0)
		var encoded := center / QUAD_SIZE + Vector2.ONE * 0.5
		var attribute := Color(encoded.x, encoded.y, rng.randf(), 0.5)
		for index in [0,1,2,0,2,3]:
			vertices.append(corners[index])
			uvs.append(corners[index] * 0.5 + Vector2.ONE * 0.5)
			attributes.append(attribute)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = attributes
	cached_mesh = ArrayMesh.new()
	cached_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return cached_mesh
