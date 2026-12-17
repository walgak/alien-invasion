extends "res://scripts/asteroid.gd"
## Ice and vapor share the ore collision rules, but every broken fragment
## detonates. The tail follows velocity, independently of the tumbling nucleus.
const Vapor = preload("res://shaders/comet_vapor.gdshader")
var blast_family: Dictionary = {}
var blast_immunity := 0.0
var forge_id := 0
var launch_direction := Vector2.DOWN
var emerging := false
var vapor: ColorRect
var vapor_material: ShaderMaterial

func _ready() -> void:
	visual_kind = "ice"
	super._ready()
	vapor = ColorRect.new()
	vapor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vapor.show_behind_parent = true
	vapor_material = ShaderMaterial.new()
	vapor_material.shader = Vapor
	vapor_material.set_shader_parameter("seed", float(posmod(visual_seed, 197)) / 7.0)
	vapor.material = vapor_material
	add_child(vapor)
	update_vapor()
	queue_redraw()

func is_volatile_ice() -> bool:
	return true

func inherit_fragment(piece: Dictionary) -> void:
	super.inherit_fragment(piece)
	update_vapor()

func advance(delta: float, target: Vector2 = Vector2.ZERO) -> void:
	blast_immunity = maxf(0.0, blast_immunity-delta)
	if player_deflected: emerging = false
	if emerging:
		var forge: Node2D = instance_from_id(forge_id) if forge_id != 0 else null
		if is_instance_valid(forge) and forge == get_parent().boss:
			var distance: float = position.distance_to(forge.body_position)
			# An approximately one-second exposed-rim window precedes the throw.
			var release := smoothstep(forge.shield_radius()+radius*0.25, forge.shield_radius()+radius+30.0, distance)
			velocity = launch_direction * lerpf(48.0, 235.0, release)
			if release >= 1.0: emerging = false
		else:
			emerging = false
	super.advance(delta,target)
	update_vapor()
	queue_redraw()

func wake_direction() -> Vector2:
	var direction := -velocity.normalized().rotated(-rotation)
	return Vector2.UP.rotated(-rotation) if direction == Vector2.ZERO else direction

func wake_length() -> float:
	return visible_nucleus_radius() * 3.3 + minf(velocity.length() * 0.22, 66.0)

func visible_nucleus_radius() -> float:
	return RockGeometry.extent(ore_profile.polygon, RockGeometry.centroid(ore_profile.polygon)) * artwork.scale.x

func update_vapor() -> void:
	var direction := wake_direction()
	var nucleus := visible_nucleus_radius()
	vapor.rotation = direction.angle() - PI * 0.5
	vapor.size = Vector2(nucleus * 2.7, wake_length())
	vapor.position = artwork.position + direction * nucleus * 0.24 - Vector2.RIGHT.rotated(vapor.rotation) * vapor.size.x * 0.5
	vapor_material.set_shader_parameter("visual_time", visual_time)
	vapor_material.set_shader_parameter("activity", lerpf(0.62, 1.0, smoothstep(0.0, 150.0, velocity.length())))

func _draw() -> void:
	var direction := wake_direction()
	var side := direction.orthogonal()
	var length := wake_length()
	var seed := float(posmod(visual_seed, 211))
	var nucleus := visible_nucleus_radius()
	# Water beads tumble through the vapor and evaporate. Their scale follows
	# the nucleus, keeping small ice fragments distinct from stone splinters.
	for index in range(7):
		var t := fposmod(visual_time * (0.57 + 0.065 * index) + index * 0.371 + seed * 0.11, 1.0)
		var spread := sin(index * 2.40 + seed) * nucleus * (0.15 + t * 0.61)
		var at := artwork.position + direction * (nucleus * 0.43 + t * length * 0.82) + side * spread
		var alpha := (1.0 - smoothstep(0.31, 1.0, t)) * smoothstep(0.02, 0.18, t)
		var size := clampf(nucleus * (0.05 + (index % 3) * 0.009), 0.85, 2.4) * (1.0 - t * 0.70)
		draw_circle(at, size, Color(0.27, 0.56, 0.72, alpha * 0.74), true)
		draw_circle(at - Vector2(0.31, 0.40) * size, size * 0.48, Color(0.89, 0.97, 1.0, alpha * 0.90), true)
