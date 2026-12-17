extends SceneTree
## Use the game's own shader to prepare Android's masked system-splash icon.
## The studio wordmark fits within the central two-thirds safe area.
func _initialize() -> void:
	render_assets.call_deferred()

func render_assets() -> void:
	var native_error: int = await render_icon("res://../tools/android/StudioIcon.png",864,1.7)
	var boot_error: int = await render_icon("res://assets/branding/mattit-studio-android-boot.png",1024,1.85)
	quit(0 if native_error == OK and boot_error == OK else 1)

func render_icon(path: String, pixels: int, image_ratio: float) -> int:
	var output := ProjectSettings.globalize_path(path)
	var texture := load("res://assets/branding/mattit-studio.png") as Texture2D
	var viewport := SubViewport.new()
	viewport.size = Vector2i(pixels,pixels)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(viewport.size)
	viewport.add_child(black)
	var logo := TextureRect.new()
	logo.texture = texture
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.material = ShaderMaterial.new()
	logo.material.shader = load("res://shaders/studio_splash.gdshader")
	logo.size = Vector2(pixels*image_ratio,pixels*image_ratio*texture.get_height()/texture.get_width())
	logo.position = (Vector2(viewport.size)-logo.size)*0.5
	viewport.add_child(logo)
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	var result := picture.save_png(output)
	print("Android studio mark: ",output)
	viewport.free()
	return result
