extends Node2D
## The forge's own basalt casing and mechanical reactor survive its armor.
## A closed 3D reactor keeps the forge's stone and molten inner flow.
## This is cosmetic: the detached boss still owns tethers and expiry.
const TEXTURE = preload("res://assets/bosses/asteroid-forge.png")
const Finish = preload("res://shaders/boss_core.gdshader")
const Model = preload("res://scripts/boss_model.gd")
const SIZE := 124.0
var surface: MeshInstance2D
var finish: ShaderMaterial
var model: Node

func _ready() -> void:
	model = Model.new()
	model.kind = "asteroid"
	model.core_only = true
	model.albedo = TEXTURE
	add_child(model)
	surface = MeshInstance2D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * SIZE
	surface.mesh = quad
	# QuadMesh UVs are inverted vertically in the 2D canvas.
	surface.scale.y = -1.0
	surface.texture = model.texture()
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	finish = ShaderMaterial.new()
	finish.shader = Finish
	finish.set_shader_parameter("frame_size", Model.FRAME)
	surface.material = finish
	add_child(surface)
	refresh(0.0, false)

func refresh(clock: float, summoning: bool) -> void:
	if not is_instance_valid(model): return
	model.pose(clock, 1.0, summoning, PackedFloat32Array([0,0,0,0,0,0]))

func freeze() -> void:
	model.freeze()
