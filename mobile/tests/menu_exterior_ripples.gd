extends SceneTree
const Bubble = preload("res://scripts/menu_glass.gd")
var failures := 0
var checks := 0
var buttons: Array[Button] = []
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS: " if ok else "FAIL: ")+label)
func capture(at: float) -> Image:
	for button in buttons:
		button.clock=at
		button._process(0.0)
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func differences(a: Image,b: Image,area: Rect2i) -> int:
	var count:=0
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			if a.get_pixel(x,y)!=b.get_pixel(x,y): count+=1
	return count
func run() -> void:
	root.size=Vector2i(520,330)
	root.content_scale_size=Vector2i(520,330)
	var backdrop:=ColorRect.new()
	backdrop.size=Vector2(520,330)
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var material:=ShaderMaterial.new()
	var shader:=Shader.new()
	shader.code="shader_type canvas_item; void fragment(){vec2 p=UV*vec2(52.,33.); float pattern=0.5+0.5*sin(p.x)*cos(p.y); COLOR=vec4(vec3(0.02,0.05,0.12)+vec3(0.1,0.2,0.3)*pattern,1.);}"
	material.shader=shader
	backdrop.material=material
	root.add_child(backdrop)
	for y in [100.0,172.0]:
		var button:=Bubble.new()
		button.position=Vector2(130,y)
		button.size=Vector2(260,64)
		button.text="Levels" if y==100 else "Settings"
		root.add_child(button)
		button.set_process(false)
		buttons.append(button)
	for light in [false,true]:
		for button in buttons: button.light_mode=light
		var a:=await capture(1.0)
		var b:=await capture(1.45)
		var mode: String="Light" if light else "Dark"
		check(differences(a,b,Rect2i(162,110,194,44))==0,mode+" first button face remains stable")
		check(differences(a,b,Rect2i(162,182,194,44))==0,mode+" adjacent button face remains stable")
		check(differences(a,b,Rect2i(165,76,190,22))>100,mode+" ripple visibly moves outside the button")
	check(buttons[0].get_rect()==Rect2(Vector2(130,100),Vector2(260,64)),"Exterior wave leaves the button hit rectangle unchanged")
	check(buttons[0].ripple.mouse_filter==Control.MOUSE_FILTER_IGNORE,"Exterior wave cannot intercept taps")
	buttons[0].lens.hide()
	buttons[0]._process(0.1)
	check(not buttons[0].ripple.visible,"Text-only start action has no stray wave")
	print("EXTERIOR MENU RIPPLES: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
