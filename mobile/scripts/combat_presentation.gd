extends Node2D
## Short, bounded layered explosions. The caller supplies gameplay delta so
## smoke, fragments and shock fronts freeze with the flight, including pause.
const Radiance = preload("res://scripts/radiance.gd")
const Fireball = preload("res://shaders/combat_fireball.gdshader")
const MAX_BURSTS := 16
const MAX_IMPACTS := 28
const BURST_SECONDS := 0.86
const IMPACT_SECONDS := 0.14
const REDUCED_LIGHT := 0.48
var bursts: Array[Dictionary] = []
var impacts: Array[Dictionary] = []
var sequence := 0
var fireballs: Array[ColorRect] = []
var reduced_effects := false:
	set(value):
		reduced_effects = value
		sync_fireballs()
		queue_redraw()

func _init() -> void:
	z_index = 8

func _ready() -> void:
	for index in range(MAX_BURSTS):
		var surface := ColorRect.new()
		surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
		surface.show_behind_parent = true
		surface.material = ShaderMaterial.new()
		surface.material.shader = Fireball
		surface.hide()
		add_child(surface)
		fireballs.append(surface)
	sync_fireballs()

func sync_fireballs() -> void:
	for index in range(fireballs.size()):
		var surface := fireballs[index]
		if index >= bursts.size() or bursts[index].age >= 0.48:
			surface.hide()
			continue
		var event: Dictionary = bursts[index]
		var cool: bool = event.tint.b > event.tint.r*1.12
		var half_size: float = 51.0*event.power
		surface.position = event.at-Vector2.ONE*half_size
		surface.size = Vector2.ONE*half_size*2.0
		surface.material.set_shader_parameter("event_age",event.age)
		surface.material.set_shader_parameter("event_seed",event.seed)
		surface.material.set_shader_parameter("plume_color",event.tint.lerp(Color("8abaff"),0.3) if cool else Color("ff833c"))
		surface.material.set_shader_parameter("hot_color",Color("c6e9ff") if cool else Color("ffd397"))
		surface.material.set_shader_parameter("light_strength", REDUCED_LIGHT if reduced_effects else 1.0)
		surface.show()

func random_at(seed_value: float, index: float) -> float:
	return fposmod(sin(seed_value*12.9898+index*78.233)*43758.5453,1.0)

func burst(at: Vector2, tint: Color, count: int) -> void:
	if count <= 0: return
	if count < 9:
		impact(at,tint,clampf(float(count)/5.0,0.5,1.2))
		return
	sequence += 1
	if bursts.size() >= MAX_BURSTS:
		# Retire the oldest cosmetic event. Simulation damage never enters this
		# pool, and burst lifetime still participates in completion bookkeeping.
		bursts.pop_front()
	bursts.append({"at":at,"tint":tint,"age":0.0,"seed":float(sequence),"power":clampf(float(count)/18.0,0.65,1.7)})
	sync_fireballs()
	queue_redraw()

func impact(at: Vector2, tint: Color, intensity: float = 1.0) -> void:
	sequence += 1
	if impacts.size() >= MAX_IMPACTS: impacts.pop_front()
	impacts.append({"at":at,"tint":tint,"age":0.0,"power":clampf(intensity,0.3,1.7),"seed":float(sequence)})
	queue_redraw()

func clear() -> void:
	bursts.clear()
	impacts.clear()
	sync_fireballs()
	queue_redraw()

func busy() -> bool:
	return not bursts.is_empty() or not impacts.is_empty()

func step(delta: float) -> void:
	for pool in [bursts,impacts]:
		var duration := BURST_SECONDS if pool == bursts else IMPACT_SECONDS
		for index in range(pool.size()-1,-1,-1):
			pool[index].age += delta
			if pool[index].age >= duration: pool.remove_at(index)
	sync_fireballs()
	if busy() or delta > 0.0: queue_redraw()

func halo(at: Vector2, radius: float, tint: Color, alpha: float) -> void:
	draw_texture_rect(Radiance.texture(),Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2.0),false,Color(tint,alpha))

func _draw() -> void:
	for event in bursts: draw_burst(event)
	var light_strength := REDUCED_LIGHT if reduced_effects else 1.0
	for event in impacts:
		var t: float = event.age/IMPACT_SECONDS
		var flash: float = pow(1.0-t,2.0)
		var radius: float = event.power*(4.0+t*7.0)
		halo(event.at,radius*3.5,event.tint,flash*0.85*light_strength)
		draw_circle(event.at,radius*(1.0-t*0.55),Color("dcefff",flash*light_strength))
		for index in range(4):
			var direction := Vector2.from_angle(random_at(event.seed,index)*TAU)
			var distance: float = event.power*(2.0+t*24.0)
			draw_line(event.at+direction*distance,event.at+direction*(distance+4.0*(1.0-t)),Color(event.tint,flash),1.2,true)

func draw_burst(event: Dictionary) -> void:
	var age: float = event.age
	var t := age/BURST_SECONDS
	var power: float = event.power
	var at: Vector2 = event.at
	var tint: Color = event.tint
	var heat := Color("ffd397")
	var plume := Color("ff833c")
	# Energy detonations keep their cool signature; hot metal carries a warm
	# center so the initial rupture is readable over both nebula and black sky.
	if tint.b > tint.r*1.12:
		plume = tint.lerp(Color("8abaff"),0.30)
		heat = Color("c6e9ff")
	var bloom := (1.0-smoothstep(0.06,0.43,age)) * (REDUCED_LIGHT if reduced_effects else 1.0)
	halo(at,(34.0+26.0*t)*power,plume,bloom*0.68)
	# Smoke expands after the white-hot rupture rather than appearing as flat
	# dots at the instant the hull disappears.
	for index in range(4):
		var direction := Vector2.from_angle(random_at(event.seed,index)*TAU)
		var spread := (8.0+t*22.0)*power
		var center := at+direction*spread+Vector2(0,-t*10.0)
		var smoke_radius := (7.0+t*14.0)*power*(0.72+random_at(event.seed,index+10)*0.45)
		var opacity := smoothstep(0.12,0.36,age)*(1.0-smoothstep(0.33,0.86,age))
		halo(center,smoke_radius*1.65,Color(0.028,0.046,0.063),opacity*0.78)
	# One thin pressure front, followed by solid armor and fast incandescent
	# trails. All geometry is deterministic and consumes no gameplay RNG.
	if age < 0.35:
		var shock := age/0.35
		draw_arc(at,(9.0+shock*44.0)*power,0.0,TAU,40,Color(plume,(1.0-shock)*0.25),1.0,true)
	var travel := (1.0-exp(-t*3.0))*72.0*power
	var remaining := 1.0-smoothstep(0.23,0.86,age)
	for index in range(7):
		var angle := float(index)*2.399963+random_at(event.seed,index+20)*0.64
		var direction := Vector2.from_angle(angle)
		var speed := 0.45+random_at(event.seed,index+30)*0.65
		var center := at+direction*travel*speed
		var turn := angle+t*(random_at(event.seed,index+40)-0.5)*13.0
		var axis := Vector2.from_angle(turn)
		var side := axis.orthogonal()
		var size := (1.7+random_at(event.seed,index+50)*2.5)*power
		var shard := PackedVector2Array([center+axis*size*1.8,center+side*size,center-axis*size*0.8,center-side*size*0.65])
		draw_colored_polygon(shard,Color(0.23,0.30,0.36,remaining))
		draw_line(shard[0],shard[1],Color(0.62,0.75,0.82,remaining*0.75),0.8,true)
		if age < 0.48:
			var spark_alpha := 1.0-smoothstep(0.08,0.48,age)
			var spark: Vector2 = at+direction*travel*(speed+0.22)
			draw_line(spark-direction*(5.0+10.0*(1.0-t))*power,spark,Color(heat,spark_alpha),1.1,true)
