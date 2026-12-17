extends Node2D
## Six bounded armor failures: textured panels leave their sockets, then exposed
## wiring shorts intermittently. The game clock freezes both on pause.
const CENTERS := [Vector2(.17,.48),Vector2(.77,.66),Vector2(.50,.18),Vector2(.28,.28),Vector2(.51,.85),Vector2(.84,.40)]
var ages := PackedFloat32Array([-1,-1,-1,-1,-1,-1])
var openings := PackedFloat32Array([0,0,0,0,0,0])
var clock := 0.0
var model: Node
var texture: Texture2D
var tint := Color("c493ff")
func advance(delta: float, health: float, time: float) -> void:
	clock = time
	for i in range(6):
		if 1.0-health >= 0.12+i*0.14 and ages[i]<0.0: ages[i]=0.0
		if ages[i]>=0.0:
			ages[i] += delta
			openings[i] = smoothstep(0.0,0.24,ages[i])
	queue_redraw()
func _draw() -> void:
	for i in range(6):
		if ages[i]<0.0: continue
		var at: Vector2 = model.project_anchor(CENTERS[i]) if is_instance_valid(model) else (CENTERS[i]-Vector2.ONE*0.5)*272.0
		var age := ages[i]
		var radius := (0.050+float(i%3)*0.013)*272.0
		if age<1.5:
			for part in range(3):
				var direction: Vector2 = (at+Vector2.from_angle(part*TAU/3+i)*32).normalized()
				var shift: Vector2 = direction*(age*80+age*age*45)
				var points := PackedVector2Array()
				var uvs := PackedVector2Array()
				var back := PackedVector2Array()
				var basis := Basis(Vector3(0.7,0.4+part*0.3,0.3).normalized(),age*(2.5+part))
				var normal := basis*Vector3.FORWARD
				var alpha := 1.0-smoothstep(0.8,1.5,age)
				for corner in range(5):
					var angle := (part+float(corner)/4)*TAU/3
					var local := Vector2.from_angle(angle)*radius*(0.85+sin(angle*7+i)*0.15) if corner>0 else Vector2.ZERO
					uvs.append(CENTERS[i]+local/272.0)
					var tilted := basis*Vector3(local.x,local.y,0)
					var perspective := 150.0/(150.0-tilted.z)
					var face := at+shift+Vector2(tilted.x,tilted.y)*perspective
					points.append(face)
					back.append(face+Vector2(normal.x,normal.y)*3.5)
				for edge in range(points.size()):
					var next := (edge+1)%points.size()
					if absf((points[next]-points[edge]).cross(back[edge]-points[edge]))>0.01:
						draw_colored_polygon(PackedVector2Array([points[edge],points[next],back[next],back[edge]]),Color(0.075,0.11,0.16,alpha))
				var light := 0.38+0.62*absf(normal.z)
				if normal.z>0: draw_colored_polygon(points,Color(0.10*light,0.14*light,0.20*light,alpha))
				else: draw_polygon(points,PackedColorArray([Color(light,light,light,alpha)]),uvs,texture)
		var phase := fmod(clock*1.17+i*0.37,1.0)
		if phase<0.21 and age>0.15:
			var arc := PackedVector2Array()
			for j in range(6):
				arc.append(at+Vector2((float(j)/5-0.5)*radius*1.8,sin(j*7.3+floor(clock*28)+i)*radius*0.45))
			draw_polyline(arc,Color(tint,0.20),5,true)
			draw_polyline(arc,tint.lightened(0.55),1.3,true)
			for j in range(3):
				var ray := Vector2.from_angle(i*2.3+j*2.1+phase*4)
				draw_line(at+ray*radius*phase*5,at+ray*(radius*phase*5+5),Color(tint,1-phase/0.21),1.4,true)
