extends Node2D
## Finite forge-core fragmentation, owned by the same visual lifetime as boss
## destruction so mission/tutorial transitions cannot cut it short.
const Core = preload("res://scripts/boss_core.gd")
var kind := "asteroid"
var game: Node2D
var age := 0.0
var core: Node2D
var fire: ColorRect
func _ready() -> void:
	fire = ColorRect.new()
	fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fire.size = Vector2.ONE*220.0
	fire.position = -fire.size*0.5
	fire.material = ShaderMaterial.new()
	fire.material.shader = preload("res://shaders/death_fire.gdshader")
	add_child(fire)
	game.gravity_fields.visual_shockwave(position)
	if is_instance_valid(core):
		# Retain the actual final pose and GPU texture as the shell breaks.
		core.reparent(self, false)
		core.position = Vector2.ZERO
	else:
		core = Core.new()
		add_child(core)
	core.freeze()
	game.burst(position,Color("ffae57"),36)
	game.sound.play_effect("burst")
	game.combat.vibrate("hit")
	var mesh := ArrayMesh.new()
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	# Polar fractured slabs retain the reactor texture without a square grid.
	for ring in range(3):
		for sector in range(11):
			var inner := float(ring)/3.0*0.55
			var outer := float(ring+1)/3.0*0.55
			var angle := float(sector)/11.0*TAU
			var next_angle := float(sector+1)/11.0*TAU
			var a := Vector2.ONE*0.5+Vector2.from_angle(angle+ring*0.14)*inner
			var b := Vector2.ONE*0.5+Vector2.from_angle(next_angle+ring*0.14)*inner
			var c := Vector2.ONE*0.5+Vector2.from_angle(next_angle+(ring+1)*0.14)*outer
			var d := Vector2.ONE*0.5+Vector2.from_angle(angle+(ring+1)*0.14)*outer
			for triangle in [[a,b,c],[a,c,d]]:
				if ring==0 and triangle[0]==triangle[1]: continue
				var center: Vector2=(triangle[0]+triangle[1]+triangle[2])/3.0
				for uv: Vector2 in triangle:
					vertices.append((uv-Vector2.ONE*.5)*Core.SIZE)
					uvs.append(uv)
					colors.append(Color(center.x,center.y,float(sector%5)/4.0,1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_COLOR]=colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	core.surface.mesh = mesh
	# Unlike QuadMesh, these explicit 2D vertices have upright UVs already.
	core.surface.scale.y = 1.0
	core.finish.set_shader_parameter("exploding",true)
func step(delta: float) -> void:
	age += delta
	fire.material.set_shader_parameter("age",maxf(0.0,age-0.1))
	fire.material.set_shader_parameter("light_strength", 0.5 if game.progress.reduced_effects else 1.0)
	fire.modulate.a = 1.0-smoothstep(0.65,1.35,age)
	core.finish.set_shader_parameter("explosion_age",age)
	if age >= 1.5:
		game.gravity_fields.collapses.erase(self)
		queue_free()
