extends CanvasLayer
## Attached only to the launch scene: title-screen returns and script-based
## encounter probes never replay the studio introduction. The game renders
## beneath it so its initial material preparation completes during the hold.
const LOGO = preload("res://assets/branding/mattit-studio.png")
const SOFT_EDGES = preload("res://shaders/studio_splash.gdshader")
const HOLD_SECONDS := 3.0
const FADE_SECONDS := 0.5
var elapsed := 0.0
var surface := Control.new()
var backdrop := ColorRect.new()
var logo := TextureRect.new()

func _ready() -> void:
	add_child(surface)
	surface.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.color = Color.BLACK
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(backdrop)
	logo.texture = LOGO
	var edge_material := ShaderMaterial.new()
	edge_material.shader = SOFT_EDGES
	logo.material = edge_material
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(logo)
	get_viewport().size_changed.connect(update_layout)
	update_layout()

func update_layout() -> void:
	var view_size := get_viewport().get_visible_rect().size
	surface.size = view_size
	backdrop.size = view_size
	# The supplied image includes generous dark margins. Let those margins
	# extend beyond the sides on a phone while keeping its authentic wordmark
	# centered, legible and fully intact in both viewport orientations.
	var image_width := minf(view_size.x * 1.85, view_size.y * 1.7)
	logo.size = Vector2(image_width, image_width * float(LOGO.get_height()) / LOGO.get_width())
	logo.position = (view_size - logo.size) * 0.5

func _process(delta: float) -> void:
	var game := get_parent()
	if game.state != game.State.MENU:
		finish()
		return
	elapsed += delta
	var fade := smoothstep(HOLD_SECONDS, HOLD_SECONDS + FADE_SECONDS, elapsed)
	surface.modulate.a = 1.0 - fade
	if elapsed >= HOLD_SECONDS + FADE_SECONDS:
		finish()

func _input(event: InputEvent) -> void:
	var skip: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and not event.echo)
	if skip:
		pass # Keep the full three-second studio presentation.
		get_viewport().set_input_as_handled()

func finish() -> void:
	visible = false
	set_process(false)
	set_process_input(false)
	get_parent().on_splash_finished()
	queue_free()
