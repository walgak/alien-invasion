extends Node2D
## Collection and attraction are handled by the game, so drops pause with play.

const HIT_RADIUS := 12.0
var kind := "weapon"
var previous_position := Vector2.ZERO
var age := 0.0
var velocity := Vector2(0.0, 82.0)
var phase := 0.0

## Advance this actor by delta seconds and retain its previous position for swept collision checks.
func advance(delta: float) -> void:
	previous_position = position
	var sway_before := sin(age * 2.1 + phase)
	age += delta
	position += velocity * delta
	# Integrating the offset keeps the same gentle path at every frame rate.
	position.x += (sin(age * 2.1 + phase) - sway_before) * 8.0
	queue_redraw()

## Submit this object's visual geometry in local coordinates. Physics and collision rules are handled separately.
func _draw() -> void:
	# A small luminous badge has a distinct silhouette from solid hostile ships.
	draw_set_transform(Vector2(0,sin(age*2.4+phase)*1.2), 0.0, Vector2.ONE * 0.72)
	var tint := Color("7cf3b7") if kind == "life" else Color("ffc56e")
	if kind == "shield":
		tint = Color("73d5ff")
	elif kind == "laser":
		tint = Color("d2a3ff")
	elif kind == "electron":
		tint = Color("9cfaff")
	elif kind == "missiles":
		tint = Color("ff9b73")
	var pulse := 0.5 + 0.5 * sin(age * 3.0)
	var glow = preload("res://scripts/radiance.gd").texture()
	draw_texture_rect(glow,Rect2(-Vector2.ONE*38,Vector2.ONE*76),false,Color(tint,0.25+pulse*0.08))
	var diamond := PackedVector2Array([
		Vector2(-10,-21),Vector2(10,-21),Vector2(21,-10),Vector2(21,10),
		Vector2(10,21),Vector2(-10,21),Vector2(-21,10),Vector2(-21,-10),Vector2(-10,-21)
	])
	# A machined supply capsule has a dark face, lit alloy bevel, corner seals
	# and a single identifying color. It stays distinct from hostile ordnance.
	var inset := diamond.duplicate()
	for i in range(inset.size()):
		inset[i] *= 0.84
	for edge in range(8):
		var rim := PackedVector2Array([diamond[edge], diamond[edge + 1], inset[edge + 1], inset[edge]])
		var lit_edge := edge in [0,6,7]
		draw_colored_polygon(rim, Color("95b5c5").lerp(tint,0.32) if lit_edge else Color("203343"))
	draw_colored_polygon(inset,Color("0a1824"))
	draw_polyline(inset,Color(tint,0.48),1.0,true)
	draw_line(Vector2(-10,-19),Vector2(9,-19),Color(0.87,0.96,1,0.7),0.8,true)
	for corner in [-1,1]:
		draw_line(Vector2(corner*18,-7),Vector2(corner*18,7),Color(tint,0.85),1.6,true)
	if kind == "electron":
		draw_colored_polygon(PackedVector2Array([Vector2(3,-14),Vector2(-9,2),Vector2(-1,2),Vector2(-4,14),Vector2(10,-3),Vector2(2,-3)]),tint)
	elif kind == "missiles":
		draw_colored_polygon(PackedVector2Array([Vector2(0, -12), Vector2(6, 2), Vector2(6, 10), Vector2(0, 6), Vector2(-6, 10), Vector2(-6, 2)]), tint)
	elif kind == "shield":
		draw_arc(Vector2(0, -3), 10, 0, PI, 20, tint, 3, true)
		draw_line(Vector2(-10, -3), Vector2(10, -3), tint, 3, true)
	elif kind == "laser":
		draw_line(Vector2(0, -12), Vector2(0, 12), tint, 4, true)
		draw_line(Vector2(-6, -5), Vector2(6, -5), Color.WHITE, 2, true)
	elif kind == "life":
		draw_line(Vector2(0.0, -8.0), Vector2(0.0, 8.0), tint, 5.0, true)
		draw_line(Vector2(-8.0, 0.0), Vector2(8.0, 0.0), tint, 5.0, true)
	else:
		# Paired upward chevrons read as a weapon upgrade at small phone sizes.
		draw_polyline(PackedVector2Array([
			Vector2(-7.0, -1.0), Vector2(0.0, -8.0), Vector2(7.0, -1.0)
		]), tint, 3.0, true)
		draw_polyline(PackedVector2Array([
			Vector2(-7.0, 7.0), Vector2(0.0, 0.0), Vector2(7.0, 7.0)
		]), tint, 3.0, true)
