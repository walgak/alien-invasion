extends Node2D
## The real hull flexes as a connected mesh, tears, ignites, then releases a
## screen-sized pressure wave. Everything stays below the opaque horizon mask.
const DURATION := 2.6
const BLACK_SWALLOW_FINISH := 2.15
const Artwork = preload("res://scripts/ship_artwork.gd")
const Fire = preload("res://shaders/death_fire.gdshader")
var game: Node2D
var pieces: Array[Dictionary] = []
var hull_texture: Texture2D = Artwork.FIGHTER_TEXTURE
var frame_size := Vector2.ZERO
var cause := "shot"
var exploded := false
var explosion_at := Vector2.ZERO
var explosion_age := -1.0
var fire: ColorRect
var hull_mesh: MeshInstance2D
var contact_marker := Node2D.new()

func _init() -> void:
	z_index = 30

## Build the bounded fire surface once; it cannot receive touches or leak in
## front of the gravity field's z=32 event-horizon mask.
func _ready() -> void:
	hull_mesh = MeshInstance2D.new()
	add_child(hull_mesh)
	fire = ColorRect.new()
	fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fire.size = Vector2.ONE * 420.0
	fire.material = ShaderMaterial.new()
	fire.material.shader = Fire
	fire.visible = false
	add_child(fire)
	contact_marker.z_index = 1
	add_child(contact_marker)
	contact_marker.draw.connect(draw_contact_marker)

func begin(kind: String) -> void:
	cause = kind
	pieces.clear()
	exploded = false
	explosion_age = -1.0
	explosion_at = game.death_origin
	material = null
	game.ship.model.freeze()
	hull_texture = game.ship.model.texture()
	frame_size = Vector2.ONE*game.ship.model.FRAME
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_textured_panels(game.weapons.level)
	if cause == "white":
		var at: Vector2 = game.death_origin
		var bounds: Rect2 = game.physical_playfield()
		var distances := [at.x-bounds.position.x, bounds.end.x-at.x, at.y-bounds.position.y, bounds.end.y-at.y]
		match distances.find(distances.min()):
			0: explosion_at.x = bounds.position.x+3.0
			1: explosion_at.x = bounds.end.x-3.0
			2: explosion_at.y = bounds.position.y+3.0
			3: explosion_at.y = bounds.end.y-3.0
	if is_instance_valid(fire):
		fire.visible = false
		fire.position = explosion_at - fire.size * 0.5
	game.ship.visible = false
	refresh_hull_mesh()

## UVs retain the armor, canopy, blue lights and upgrade hardpoints. Shared
## vertices bend together until the tear phase, preventing an early tile effect.
## Exactly 240 triangles are reused for the full animation at every tier.
func add_textured_panels(level: int) -> void:
	var size := frame_size if frame_size != Vector2.ZERO else Artwork.size_for(level)
	for row in range(12):
		for column in range(10):
			var a := Vector2(float(column)/10.0, float(row)/12.0)
			var b := a + Vector2(0.1, 0.0)
			var c := a + Vector2(0.1, 1.0/12.0)
			var d := a + Vector2(0.0, 1.0/12.0)
			for uv in [PackedVector2Array([a,b,c]), PackedVector2Array([a,c,d])]:
				var points := PackedVector2Array()
				for point in uv:
					points.append(((point-Vector2.ONE*0.5)*size*game.ship.scale).rotated(game.ship.rotation))
				var center := (points[0]+points[1]+points[2])/3.0
				for index in range(3):
					points[index] -= center
				pieces.append({"shape": points, "uv": uv, "offset": center, "spin": sin(float(pieces.size())*13.7)*3.5})

func animation_age() -> float:
	return clampf(DURATION-game.death_time, 0.0, DURATION)

## A short inward buckle precedes ignition for every cause. Gunfire has the
## quickest compression; impacts and horizons give the stressed hull more time.
## Fire and outward debris retain their original post-ignition presentation.
func ignition_delay() -> float:
	match cause:
		"shot": return 0.14
		"asteroid": return 0.34
		_: return 0.40

func step(_delta: float) -> void:
	contact_marker.queue_redraw()
	if game.death_time <= 0.0:
		if is_instance_valid(fire):
			fire.visible = false
		refresh_hull_mesh()
		return
	var delay := ignition_delay()
	if not exploded and animation_age() >= delay:
		exploded = true
		explosion_age = 0.0
		game.sound.play_effect("burst")
		game.combat.vibrate("hit")
	if exploded:
		explosion_age = animation_age()-delay
	if is_instance_valid(fire):
		fire.visible = exploded and explosion_age < (BLACK_SWALLOW_FINISH if cause=="black" else 1.2)
		fire.material.set_shader_parameter("light_strength", 0.5 if game.progress.reduced_effects else 1.0)
		fire.scale = Vector2.ONE
		fire.rotation = 0.0
		fire.position = explosion_at-fire.size*0.5
		if cause == "black":
			# Plating disappears first, then the remaining fire spirals inward.
			# The z=32 horizon mask clips it at contact; nothing emerges behind it.
			var swallow := smoothstep(0.85,BLACK_SWALLOW_FINISH,explosion_age)
			var relative: Vector2 = explosion_at-game.death_target
			var center: Vector2 = game.death_target+relative.rotated(swallow*0.65)*(1.0-swallow)
			fire.rotation = relative.angle()+swallow*0.65
			fire.scale = Vector2(1.0-swallow,1.0-swallow*swallow)
			fire.position = center-(fire.size*fire.scale*0.5).rotated(fire.rotation)
			fire.material.set_shader_parameter("age",maxf(0.0,minf(explosion_age,0.58)))
		else:
			fire.material.set_shader_parameter("age",maxf(explosion_age,0.0))
	refresh_hull_mesh()

func clear() -> void:
	pieces.clear()
	exploded = false
	explosion_age = -1.0
	if is_instance_valid(fire):
		fire.visible = false
	refresh_hull_mesh()
	contact_marker.queue_redraw()

## Mark the real point of impact during the quiet tail of the loss animation.
## The marker shares the death clock and disappears with the last distortion.
func draw_contact_marker() -> void:
	if game.death_time <= 0.0 or not game.death_contact.is_finite():
		return
	var age := animation_age()
	var fade := smoothstep(1.16, 1.39, age)*(1.0-smoothstep(2.32, DURATION, age))
	if fade <= 0.0:
		return
	var at: Vector2 = game.death_contact
	var radius := lerpf(22.0, 13.0, smoothstep(1.16, 1.68, age))
	for angle in [0.18, PI*0.5+0.18, PI+0.18, PI*1.5+0.18]:
		contact_marker.draw_arc(at, radius, angle, angle+0.96, 9, Color("361b29", fade*0.78), 5.1, true)
		contact_marker.draw_arc(at, radius, angle, angle+0.96, 9, Color("ffb7a0", fade*0.91), 1.8, true)
	contact_marker.draw_circle(at, 2.0, Color("fff1de", fade), true)

## The background refraction pass consumes this expanding wave. Its front
## travels beyond the farthest corner before the menu appears, never stopping
## at an arbitrary visible ring. No outline is drawn over the game objects.
func warp_state() -> Dictionary:
	if game == null or game.death_time <= 0.0:
		return {}
	var wave_end := 1.7 if cause == "black" else DURATION
	var progress := clampf((animation_age()-0.90)/(wave_end-0.90), 0.0, 1.0)
	if progress <= 0.0:
		return {}
	var farthest := 0.0
	for corner in [Vector2.ZERO, Vector2(game.arena.x,0), game.arena, Vector2(0,game.arena.y)]:
		farthest = maxf(farthest, explosion_at.distance_to(corner))
	return {"at": explosion_at, "radius": 20.0 + pow(progress,0.8)*farthest*1.45,
		"strength": 24.0*(1.0-smoothstep(0.70,1.0,progress)), "fade": 1.0-progress}

## The connected metal buckles towards its own center before tearing. Different
## compression axes convey the cause, but none can stretch armor outwards during
## the initial collapse. The radius clamp also bounds folded wing-tip motion.
func strained_vertex(point: Vector2, age: float) -> Vector2:
	var stress := smoothstep(0.0, ignition_delay(), age)
	var axis := Vector2.UP.rotated(game.ship.rotation)
	if cause == "black":
		axis = (game.death_target-game.death_origin).normalized()
	elif cause == "white":
		axis = (explosion_at-game.death_origin).normalized()
	if axis.length_squared() < 0.1:
		axis = Vector2.UP.rotated(game.ship.rotation)
	var side := axis.orthogonal()
	var along := point.dot(axis)
	var across := point.dot(side)
	var axial_crush := 0.53
	var lateral_crush := 0.43
	var pleat := 0.07
	match cause:
		"black":
			axial_crush = 0.48
			lateral_crush = 0.78
			pleat = 0.10
		"white":
			axial_crush = 0.83
			lateral_crush = 0.32
			pleat = 0.085
		"asteroid":
			axial_crush = 0.72
			lateral_crush = 0.66
			pleat = 0.12
		"ram", "impact":
			axial_crush = 0.76
			lateral_crush = 0.40
			pleat = 0.09
	# Multiplying pleats by distance makes the center remain fixed. Continuous
	# shared vertices give bent plates rather than prematurely detached tiles.
	var bent := axis*(along*(1.0-stress*axial_crush)+sin(across*0.11)*point.length()*pleat*stress)
	bent += side*across*(1.0-stress*lateral_crush)
	return bent.limit_length(point.length()*(1.0-stress*0.34))

func refresh_hull_mesh() -> void:
	if not is_instance_valid(hull_mesh): return
	if game == null or game.death_time <= 0.0 or pieces.is_empty():
		hull_mesh.mesh = null
		return
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var age := animation_age()
	for i in range(pieces.size()):
		# A fully consumed panel has zero area. Omit it instead of asking the
		# renderer to triangulate three identical points at the event horizon.
		if cause == "black" and age >= 1.32+float(i%5)*0.020:
			continue
		var piece: Dictionary = pieces[i]
		var offset: Vector2 = piece.offset
		var snap := maxf(0.0,age-ignition_delay()-float(i%7)*0.018)
		var bent_center := strained_vertex(offset,age)
		var transformed := PackedVector2Array()
		var alpha := 1.0
		for point in piece.shape:
			var vertex := strained_vertex(offset+point,age)
			# The fold is continuous up to the snap; individual panels then curl
			# around their own center as their newly torn edges become visible.
			vertex = bent_center+(vertex-bent_center).rotated(piece.spin*snap)
			if cause == "black":
				var swallow := clampf((age-0.24-float(i%5)*0.020)/1.08,0.0,1.0)
				var relative: Vector2 = game.death_origin+vertex-game.death_target
				vertex = game.death_target+relative.rotated(swallow*0.42)*(1.0-swallow*swallow)
			else:
				var crush := clampf(age/ignition_delay(),0.0,1.0)
				var direction := (offset+Vector2(0.001,0)).normalized()
				vertex += game.death_origin.lerp(explosion_at,crush)+direction*snap*snap*(75.0+float(i%7)*24.0)
				alpha = 1.0-smoothstep(0.75,1.75,age)
			transformed.append(vertex)
		# Submit explicit triangles, never triangulate folded or subpixel plates.
		# One mesh also avoids hundreds of per-panel texture draw commands on iOS.
		if absf((transformed[1]-transformed[0]).cross(transformed[2]-transformed[0])) < 0.02: continue
		for corner in range(3):
			vertices.append(Vector3(transformed[corner].x,transformed[corner].y,0))
			uvs.append(piece.uv[corner])
			colors.append(Color(1,1,1,alpha))
	if vertices.is_empty():
		hull_mesh.mesh = null
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	hull_mesh.texture = hull_texture
	hull_mesh.mesh = mesh
