extends Node2D
## Contoured 3D armor preserves the reference artwork in the 2D combat world.
const TEXTURES := {
	"black": preload("res://assets/bosses/black-hole.png"),
	"white": preload("res://assets/bosses/white-hole.png"),
	"asteroid": preload("res://assets/bosses/asteroid-forge.png"),
	"comet": preload("res://assets/bosses/asteroid-forge.png")
}
const Model = preload("res://scripts/boss_model.gd")
const Damage = preload("res://scripts/hull_damage.gd")
const SIZE := 272.0
var kind := "black"
var model: Node
var surface: MeshInstance2D
var finish: ShaderMaterial
var breaches: Node2D
var damage_visual: Node2D

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	model = Model.new()
	model.kind = kind
	model.albedo = TEXTURES.get(kind,TEXTURES.black)
	add_child(model)
	surface = MeshInstance2D.new()
	surface.texture = model.texture()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*Model.FRAME
	surface.mesh = quad
	# QuadMesh uses 3D UVs: its top vertex carries V=1. Flip only this
	# presentation quad so the camera texture and projected armor anchors agree.
	surface.scale.y = -1.0
	finish = model.finish
	add_child(surface)
	breaches = preload("res://scripts/boss_breaches.gd").new()
	breaches.texture = TEXTURES.get(kind,TEXTURES.black)
	breaches.model = model
	breaches.tint = Color("c493ff") if kind=="black" else (Color("8bddff") if kind=="white" else Color("ffc47c"))
	if kind == "comet":
		breaches.tint = Color("67e7ff")
		var ice_palette := ShaderMaterial.new()
		ice_palette.shader = preload("res://shaders/comet_palette.gdshader")
		breaches.material = ice_palette
	add_child(breaches)
	damage_visual = Damage.new()
	add_child(damage_visual)
	damage_visual.configure(Vector2.ONE * SIZE * 0.72, false)

## Damage spreads over fractions of boss health, never individual player hits.
## Armor breaks away and smoke develops as the hull weakens; hits never flash the hull.
func refresh(clock: float, remaining: float, charging: bool, delta: float = 0.0) -> void:
	if not is_instance_valid(surface):
		return
	remaining = clampf(remaining, 0.0, 1.0)
	breaches.advance(delta,remaining,clock)
	if is_instance_valid(model): model.pose(clock,remaining,charging,breaches.openings)
	damage_visual.advance(delta, 2 if remaining <= 0.36 else (1 if remaining <= 0.72 else 0))
