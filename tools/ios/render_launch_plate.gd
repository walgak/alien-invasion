extends SceneTree
## Render the exact in-game logo shader into an opaque native launch image.
## A tall black canvas crops only empty margins when UIKit scales it by width.

func _initialize() -> void:
	call_deferred("render_plate")

func render_plate() -> void:
	var output := ProjectSettings.globalize_path("res://../tools/ios/StudioPlate.png")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	var texture := load("res://assets/branding/mattit-studio.png") as Texture2D
	var shader := load("res://shaders/studio_splash.gdshader") as Shader
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1179, 3000)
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
	var material := ShaderMaterial.new()
	material.shader = shader
	logo.material = material
	var image_width := viewport.size.x * 1.85
	logo.size = Vector2(image_width, image_width * texture.get_height() / texture.get_width())
	logo.position = (Vector2(viewport.size) - logo.size) * 0.5
	viewport.add_child(logo)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var error := image.save_png(output)
	if error != OK:
		push_error("Could not save native launch artwork: %s" % error)
		quit(1)
		return
	var metadata := {
		"width": 1179, "height": 3000, "runtime_width_multiplier": 1.85,
		"logo_sha256": FileAccess.get_sha256("res://assets/branding/mattit-studio.png"),
		"shader_sha256": FileAccess.get_sha256("res://shaders/studio_splash.gdshader"),
		"plate_sha256": FileAccess.get_sha256(output),
	}
	var file := FileAccess.open(output + ".json", FileAccess.WRITE)
	file.store_string(JSON.stringify(metadata, "\t") + "\n")
	print("Rendered exact runtime studio artwork: ", output)
	quit()
