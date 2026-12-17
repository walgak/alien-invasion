extends Control
## Small looping diagrams explain gestures before the unobstructed practice.
const ShipArt = preload("res://scripts/ship_artwork.gd")
var stage := 0
var clock := 0.0
func advance(delta: float) -> void:
	clock += delta
	queue_redraw()
func _draw() -> void:
	var t := fmod(clock,3.0)/3.0
	var center := size*Vector2(0.5,0.65)
	var ship_at := center
	if stage in [0,4,7]: ship_at.x += sin(t*TAU)*size.x*0.22
	if stage == 0: ship_at.y += cos(t*TAU)*9.0
	draw_texture_rect(ShipArt.FIGHTER_TEXTURE,Rect2(ship_at-Vector2(22,22),Vector2(44,44)),false)
	var blue := Color("79dfff")
	if stage == 0:
		for i in range(4):
			var y := fmod(t*100.0+i*24.0,100.0)
			draw_line(ship_at+Vector2(0,-25-y),ship_at+Vector2(0,-34-y),blue,2.0,true)
	elif stage == 1:
		var alien := Vector2(size.x*0.22,15+t*(size.y-25))
		var visibility := 1.0-smoothstep(0.8,1.0,t)
		draw_circle(alien,10,Color(Color("ed878f"),visibility))
		if t>0.30:
			for side in [-1.0, 1.0]:
				var reach := 14.0+sin(clock*38.0+side)*4.0
				var spark := PackedVector2Array([alien+Vector2(7.0*side,-1.0),alien+Vector2(11.0*side,-2.0),alien+Vector2(reach*side,-9.0)])
				draw_polyline(spark,Color(Color("f597ff"),visibility),2.0,true)
	elif stage in [2,8]:
		draw_circle(Vector2(size.x*0.24,30),17,Color("947be5") if stage==2 else blue)
		for i in range(3):
			var pulse := fmod(t*6+i*0.3,1.0)
			draw_arc(ship_at,25+pulse*13,0,TAU,36,Color(blue,1-pulse),2,true)
	elif stage == 3:
		var target := Vector2(size.x*0.65,26)
		draw_arc(target,14,0,TAU,30,blue,2,true)
		draw_circle(ship_at.lerp(target,t),5,Color("c09aff"))
	elif stage == 4:
		draw_arc(ship_at,31,0,TAU,40,blue,2,true)
		var travel := t*2 if t<0.5 else (1-t)*2
		draw_circle(Vector2(ship_at.x,12+travel*(ship_at.y-44)),9,Color("bda38d"))
	elif stage in [5,6]:
		var rock := Vector2(center.x,35-(t*25 if stage==6 else 0))
		draw_line(ship_at-Vector2(0,24),rock,blue,3,true)
		draw_circle(rock,12,Color("bda38d"))
		if stage==5: draw_line(rock,rock+Vector2(65,-22),blue,2,true)
	elif stage==7:
		draw_string(ThemeDB.fallback_font,Vector2(size.x*0.7,34),"♥",HORIZONTAL_ALIGNMENT_LEFT,-1,27,Color("ff999f"))
	elif stage in [9,10]:
		var count := 3 if stage == 9 else 4
		var arrival := 0.54 if stage == 9 else 0.28
		var explosion := arrival if stage == 9 else arrival + 0.17
		for i in range(count):
			var target := Vector2(size.x * (0.24 + 0.52 * float(i) / float(count - 1)), 24.0 + float(i % 2) * 13.0)
			if t < explosion:
				draw_colored_polygon(PackedVector2Array([target+Vector2(0,8),target+Vector2(-7,-3),target+Vector2(0,-6),target+Vector2(7,-3)]),Color("ed878f"))
			if stage == 9 and t >= 0.16 and t < arrival:
				var rocket := ship_at.lerp(target, smoothstep(0.16, arrival, t))
				draw_line(rocket, rocket.lerp(ship_at, 0.14), blue, 2.4, true)
			if stage == 10 and t >= arrival and t < explosion:
				draw_polyline(PackedVector2Array([ship_at,ship_at.lerp(target,0.5)+Vector2(8,-5),target]),Color(blue,0.8),1.5,true)
			if t >= explosion and t < explosion+0.36:
				var ripple := (t-explosion)/0.36
				draw_arc(target,5.0+ripple*14.0,0,TAU,24,Color(blue,1.0-ripple),2.0,true)
		var button_at := Vector2(size.x*0.12, size.y-21.0)
		draw_circle(button_at, 14.0, Color(blue,0.17))
		draw_arc(button_at, 14.0, 0, TAU, 32, blue, 1.5, true)
		if stage == 9:
			for i in [-1,0,1]:
				draw_line(button_at+Vector2(i*5,-6), button_at+Vector2(i*5,6), blue, 2.0, true)
		else:
			draw_polyline(PackedVector2Array([button_at+Vector2(3,-8),button_at+Vector2(-4,1),button_at+Vector2(3,0),button_at+Vector2(-2,8)]),blue,2.0,true)
	if stage in [0,2,3,4,7,8]:
		var finger := ship_at+Vector2(28,15)
		if stage==3: finger=Vector2(size.x*0.65,26)
		draw_circle(finger,8,Color(blue,0.30))
		draw_arc(finger,11,0,TAU,24,blue,2,true)
