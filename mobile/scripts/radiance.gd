extends RefCounted
## Shared soft light for small emissive objects. One tiny gradient and additive
## material avoid per-projectile lights, blur passes, and full-screen bloom.
static var halo: GradientTexture2D
static var additive: CanvasItemMaterial

static func texture() -> GradientTexture2D:
	if halo == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0,0.16,0.42,0.72,1.0])
		ramp.colors = PackedColorArray([Color(1,1,1,0.55),Color(1,1,1,0.35),Color(1,1,1,0.14),Color(1,1,1,0.035),Color(1,1,1,0)])
		halo = GradientTexture2D.new()
		halo.gradient = ramp
		halo.width = 64
		halo.height = 64
		halo.fill = GradientTexture2D.FILL_RADIAL
		halo.fill_from = Vector2(0.5,0.5)
		halo.fill_to = Vector2(1.0,0.5)
	return halo

static func material() -> CanvasItemMaterial:
	if additive == null:
		additive = CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return additive

static func sprite() -> Sprite2D:
	var light := Sprite2D.new()
	light.texture = texture()
	light.material = material()
	light.show_behind_parent = true
	return light
