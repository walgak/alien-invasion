extends Button
const Glass = preload("res://shaders/menu_glass.gdshader")
const Ripple = preload("res://shaders/menu_ripple.gdshader")
const Deck = preload("res://scripts/ui_theme.gd")
const RIPPLE_MARGIN := 26.0
var lens := ColorRect.new()
var ripple := ColorRect.new()
var ripple_finish := ShaderMaterial.new()
var light_mode := false
var icon_kind := ""
var accent := false
var card_index := -1
var medals := 0
var face := StyleBoxEmpty.new()
var clock := 0.0
var finish := ShaderMaterial.new()
func _ready() -> void:
	# All exterior waves draw below every button face, including close rows.
	z_index = 1
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_font_size_override("font_size",18)
	add_theme_color_override("font_color",Color("e6f7ff"))
	add_theme_color_override("font_hover_color",Color.WHITE)
	for state in ["normal","hover","pressed","disabled"]:
		add_theme_stylebox_override(state,face)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("99deff")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(28)
	add_theme_stylebox_override("focus",focus)
	finish.shader = Glass
	ripple_finish.shader = Ripple
	ripple.material = ripple_finish
	ripple.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ripple.z_index = -1
	add_child(ripple)
	lens.material = finish
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.show_behind_parent = true
	add_child(lens)
func _process(delta: float) -> void:
	clock += delta
	finish.set_shader_parameter("clock",clock)
	finish.set_shader_parameter("light_mode",1.0 if light_mode else 0.0)
	finish.set_shader_parameter("accent",1.0 if accent else 0.0)
	finish.set_shader_parameter("locked",1.0 if disabled else 0.0)
	finish.set_shader_parameter("card",1.0 if card_index>=0 else 0.0)
	face.content_margin_left = 57.0 if card_index>=0 else 12.0
	face.content_margin_right = 10.0
	add_theme_color_override("font_disabled_color",Color("607685"))
	ripple.visible = lens.visible
	ripple.position = Vector2.ONE * -RIPPLE_MARGIN
	ripple.size = size + Vector2.ONE * RIPPLE_MARGIN * 2.0
	ripple_finish.set_shader_parameter("extent",size)
	ripple_finish.set_shader_parameter("clock",clock)
	ripple_finish.set_shader_parameter("light_mode",1.0 if light_mode else 0.0)
	ripple_finish.set_shader_parameter("card",1.0 if card_index>=0 else 0.0)
	# Text-only actions sit directly over the dark space scene in either theme.
	var ink := Color("123657") if light_mode and lens.visible else Color("e6f7ff")
	add_theme_color_override("font_color",ink)
	add_theme_color_override("font_hover_color",ink.lightened(0.2))
	queue_redraw()
	lens.size = size
	finish.set_shader_parameter("extent",size)
	finish.set_shader_parameter("hovered",1.0 if is_hovered() or has_focus() else 0.0)

func _draw() -> void:
	if card_index>=0:
		var color := Color("5d7683") if disabled else Deck.ACCENT
		draw_string(Deck.DISPLAY,Vector2(15,size.y*0.5+8),"%02d"%card_index,HORIZONTAL_ALIGNMENT_LEFT,-1,27,color)
		for index in range(3):
			var filled: bool = bool(medals & (1<<index))
			draw_circle(Vector2(64+index*10,size.y-16),2.0,Deck.AMBER if filled else Color(0.35,0.47,0.55,0.4))
		return
	if icon_kind.is_empty(): return
	var ink := Color("123657") if light_mode else Color("e6f7ff")
	var c := size*0.5
	if icon_kind == "home":
		draw_polyline(PackedVector2Array([c+Vector2(-17,-1),c+Vector2(0,-16),c+Vector2(17,-1)]),ink,2.8,true)
		draw_polyline(PackedVector2Array([c+Vector2(-12,-4),c+Vector2(-12,15),c+Vector2(-4,15),c+Vector2(-4,4),c+Vector2(4,4),c+Vector2(4,15),c+Vector2(12,15),c+Vector2(12,-4)]),ink,2.8,true)
	elif icon_kind == "settings":
		draw_arc(c,11,0,TAU,40,ink,3,true)
		draw_arc(c,4,0,TAU,24,ink,2.5,true)
		for i in range(8):
			var direction := Vector2.from_angle(float(i)*TAU/8.0)
			draw_line(c+direction*13,c+direction*18,ink,4,true)
