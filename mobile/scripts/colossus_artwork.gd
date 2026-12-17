extends Node2D
const Model = preload("res://scripts/colossus_model.gd")
const Radiance = preload("res://scripts/radiance.gd")
var model: Node
var surface: MeshInstance2D
var finish: ShaderMaterial
var active_reactor := 0
var strengths := Vector3.ONE
var glows: Array[Sprite2D] = []
var reactor_marks := Node2D.new()

func _ready() -> void:
	model = Model.new()
	add_child(model)
	surface = MeshInstance2D.new()
	surface.texture = model.texture()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*Model.FRAME
	surface.mesh = quad
	surface.scale.y = -1.0
	add_child(surface)
	finish = model.finish
	for index in range(3):
		var glow := Radiance.sprite()
		glow.scale = Vector2.ONE*1.8
		glow.modulate = Color(1.0,.34,.1,.2)
		add_child(glow)
		glows.append(glow)
	reactor_marks.z_index = 4
	add_child(reactor_marks)
	reactor_marks.draw.connect(draw_reactor_marks)

func set_reactors(active: int, health: Vector3) -> void:
	active_reactor = active
	strengths = health

func refresh(clock: float, remaining: float, charging: bool, _delta: float = 0.0) -> void:
	if not is_instance_valid(model): return
	model.set_reactors(active_reactor,strengths)
	model.pose(clock,remaining,charging)
	for index in range(glows.size()):
		glows[index].position = model.project_reactor(index)
		glows[index].modulate.a = (0.12+sin(clock*2.5)*0.025) if index==active_reactor else 0.012
	reactor_marks.queue_redraw()

func draw_reactor_marks() -> void:
	if not is_instance_valid(model): return
	for index in range(3):
		var at: Vector2 = model.project_reactor(index)
		if index == active_reactor:
			# Alternating gaps make the live aperture distinct from a closed rim.
			for quarter in range(4):
				var angle := float(quarter)*PI*0.5+0.20
				reactor_marks.draw_arc(at, 43.0, angle, angle+1.12, 12, Color("ffbb80", 0.85), 2.0, true)
		elif strengths[index] <= 0.01:
			var damage_tint := Color("89635e", 0.80)
			reactor_marks.draw_line(at-Vector2(13.0,13.0), at+Vector2(13.0,13.0), damage_tint, 2.0, true)
			reactor_marks.draw_line(at+Vector2(-13.0,13.0), at+Vector2(13.0,-13.0), damage_tint, 2.0, true)
			var clock: float = model.finish.get_shader_parameter("visual_time")
			var blink := fmod(floorf(clock*17.0)+index*7.0,13.0)
			if blink <= 2.0:
				var points := PackedVector2Array()
				for part in range(6):
					points.append(at+Vector2((part/5.0-.5)*43.0,sin(part*6.7+blink)*11.0))
				reactor_marks.draw_polyline(points,Color(1,.3,.08,.22),6,true)
				reactor_marks.draw_polyline(points,Color(1,.88,.64,.9),1.4,true)
		else:
			# Sealed reactors carry short parallel closure bars.
			for y in [-4.0, 4.0]:
				reactor_marks.draw_line(at+Vector2(-11.0,y),at+Vector2(11.0,y),Color("8195a3",0.57),1.7,true)
