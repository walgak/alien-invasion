extends Node2D
## Local clouds occupy the flight plane, independently of the distant scenery.
## One half-resolution field is shared by both sides of the actors' depth plane.
const FOG_SHADER = preload("res://shaders/flight_fog.gdshader")
const FLOW_SPEED := 135.0
const HOME_FLOW_SPEED := 28.0
const MAX_WAKES := 12
const WAKE_SECONDS := 1.65
const WAKE_INTERVAL := 0.12
const RESOLUTION_SCALE := 0.5
const COMPOSITE_CODE := """shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
varying vec4 surface_tint;
void vertex() { surface_tint = COLOR; }
void fragment() {
	vec4 cloud = texture(TEXTURE,UV);
	COLOR = vec4(cloud.rgb*surface_tint.rgb*surface_tint.a,cloud.a*surface_tint.a);
}
"""
var game: Node2D
var clock := 0.0
var travel := 0.0
var flow_speed := HOME_FLOW_SPEED
var wakes: Array[Dictionary] = []
var fog_viewport := SubViewport.new()
var fog_material := ShaderMaterial.new()
var fog_surface := ColorRect.new()
var base_surface := TextureRect.new()
var veil_surface := TextureRect.new()
var _wake_timer := 0.0
var _previous_ship := Vector2.ZERO
var _has_previous_ship := false
var _ship_velocity := Vector2.ZERO
var _view_size := Vector2.ZERO
var _last_ship_uniform := Vector4.ZERO

func _init() -> void:
	fog_viewport.name = "FlightFogField"
	fog_viewport.transparent_bg = true
	fog_viewport.disable_3d = true
	fog_viewport.handle_input_locally = false
	fog_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	fog_viewport.size = Vector2i(270,480)
	add_child(fog_viewport)
	fog_material.shader = FOG_SHADER
	fog_surface.material = fog_material
	fog_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog_viewport.add_child(fog_surface)
	# Transparent viewport textures already contain premultiplied color. Normal
	# alpha blending would darken the cloud edges a second time on both planes.
	var composite_shader := Shader.new()
	composite_shader.code = COMPOSITE_CODE
	var composite_material := ShaderMaterial.new()
	composite_material.shader = composite_shader
	for surface in [base_surface,veil_surface]:
		surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
		surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		surface.texture = fog_viewport.get_texture()
		surface.material = composite_material
		add_child(surface)
	base_surface.name = "BelowFlightPlane"
	base_surface.z_index = -3
	base_surface.modulate = Color(0.68,0.79,0.9,0.48)
	veil_surface.name = "AboveFlightPlane"
	veil_surface.z_index = 3
	veil_surface.modulate = Color(0.88,0.94,1.0,0.74)

func configure(owner_game: Node2D) -> void:
	game = owner_game
	refresh()

## The game supplies simulation time; neither the shader nor this node uses TIME
## or an autonomous process, so menus, tutorial holds and pause freeze the fog.
func step(delta: float) -> void:
	if not is_instance_valid(game) or delta <= 0.0:
		return
	clock += delta
	var target_speed := HOME_FLOW_SPEED if game.state == game.State.MENU else FLOW_SPEED
	flow_speed = lerpf(flow_speed,target_speed,1.0-exp(-delta*1.8))
	travel += flow_speed*delta
	for index in range(wakes.size()-1,-1,-1):
		wakes[index].age += delta
		wakes[index].at.y += flow_speed*delta
		if wakes[index].age >= WAKE_SECONDS:
			wakes.remove_at(index)
	if is_instance_valid(game.ship) and game.ship.visible:
		var at: Vector2 = game.ship.position
		if _has_previous_ship:
			var measured := (at-_previous_ship)/delta
			# Respawning or resizing never leaves an enormous cut across the field.
			if measured.length() > 2600.0:
				_has_previous_ship = false
				_ship_velocity = Vector2.ZERO
			else:
				_ship_velocity = _ship_velocity.lerp(measured,1.0-exp(-delta*12.0))
		_previous_ship = at
		_has_previous_ship = true
		_wake_timer += delta
		if _wake_timer >= WAKE_INTERVAL:
			_wake_timer = fmod(_wake_timer,WAKE_INTERVAL)
			var exhaust: Vector2 = Vector2(0.0,44.0).rotated(game.ship.rotation)
			wakes.append({"at":at+exhaust,"age":0.0,"strength":clampf(0.46+_ship_velocity.length()/760.0,0.46,0.94)})
			if wakes.size() > MAX_WAKES:
				wakes.pop_front()
	else:
		_has_previous_ship = false
		_ship_velocity = Vector2.ZERO
	_refresh_wakes()
	fog_material.set_shader_parameter("visual_time",clock)
	fog_material.set_shader_parameter("travel",travel)
	fog_material.set_shader_parameter("ship_velocity",_ship_velocity)
	fog_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	refresh()

## Refresh can run while paused: it changes layout, never animation state.
func refresh() -> void:
	if not is_instance_valid(game):
		return
	var view_size: Vector2 = game.view_size
	if view_size != _view_size:
		_view_size = view_size
		fog_viewport.size = Vector2i(maxi(1,ceili(view_size.x*RESOLUTION_SCALE)),maxi(1,ceili(view_size.y*RESOLUTION_SCALE)))
		fog_surface.size = Vector2(fog_viewport.size)
		base_surface.size = view_size
		veil_surface.size = view_size
		fog_material.set_shader_parameter("arena_size",view_size)
		fog_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if position.x != game.camera_left:
		position.x = game.camera_left
		fog_material.set_shader_parameter("camera_left",position.x)
		fog_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var ship_uniform := Vector4(0.0,0.0,0.0,0.0)
	if is_instance_valid(game.ship) and game.ship.visible:
		ship_uniform = Vector4(game.ship.position.x,game.ship.position.y,game.ship.rotation,1.0)
	if ship_uniform != _last_ship_uniform:
		_last_ship_uniform = ship_uniform
		fog_material.set_shader_parameter("ship",ship_uniform)
		fog_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

## A run reset clears local turbulence while preserving the travelling world.
func clear() -> void:
	wakes.clear()
	_wake_timer = 0.0
	_has_previous_ship = false
	_ship_velocity = Vector2.ZERO
	_refresh_wakes()
	fog_material.set_shader_parameter("ship_velocity",Vector2.ZERO)
	fog_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _refresh_wakes() -> void:
	var points := PackedVector4Array()
	for wake in wakes:
		var fraction: float = wake.age/WAKE_SECONDS
		points.append(Vector4(wake.at.x,wake.at.y,40.0+fraction*60.0,wake.strength*(1.0-fraction)*(1.0-fraction)))
	fog_material.set_shader_parameter("wake_count",points.size())
	points.resize(MAX_WAKES)
	fog_material.set_shader_parameter("wakes",points)

func cloud_texture() -> ViewportTexture:
	return fog_viewport.get_texture()
