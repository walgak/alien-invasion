extends RefCounted
## Shield forces change momentum over time. Collision protection belongs to the
## game; this field never repairs a contact by moving an actor to the rim.

const STATE := &"shield_deflection_motion"
const MAX_TURN_RATE := 4.2
const RETURN_SECONDS := 0.72
const FIELD_STEP := 1.0 / 120.0

## Return whether the field changed this actor's momentum this step. Rocks on a
## centered approach brake and retrace their incoming line. Other approaches
## follow a continuous, speed-preserving curve around the shield.
static func steer(actor: Node2D, center: Vector2, shield_radius: float, delta: float, is_rock: bool) -> bool:
	if delta <= 0.0:
		return false
	var velocity: Vector2 = actor.velocity
	var state: Dictionary = actor.get_meta(STATE, {})
	var speed := velocity.length()
	var radius: float = actor.collision_radius() if is_rock else 0.0
	# Faster objects begin turning earlier, keeping a readable radius of curvature.
	var field_speed: float = state.speed if state.get("returning", false) else speed
	var reach := shield_radius + radius + maxf(120.0, field_speed * 0.45)
	var offset := actor.position - center
	var distance := offset.length()
	if distance >= reach:
		if not state.is_empty(): actor.remove_meta(STATE)
		return false
	# A moving ship can carry the field away during a catch. Release the rock
	# with its current momentum rather than finishing a reversal in empty space.
	if state.get("returning", false):
		return advance_return(actor, state, delta)
	if speed < 0.001:
		return false
	var direction := velocity / speed
	var radial := offset / distance if distance > 0.001 else -direction
	var approach := -direction.dot(radial)
	if state.is_empty():
		if approach <= 0.0:
			return false
		if is_rock and approach > 0.94:
			# The integral of the first half of the cosine catch is speed*T/PI.
			# Start that far from the visible surface, leaving only a small gap at
			# the stop. Account for entry during this frame before a fast rock moves.
			var return_reach := shield_radius + radius + speed * RETURN_SECONDS / PI + 8.0
			var entry_time := maxf(0.0, (distance - return_reach) / (speed * approach))
			if entry_time > delta:
				return false
			state = {"returning": true, "direction": direction, "speed": speed, "elapsed": -entry_time}
			actor.set_meta(STATE, state)
			return advance_return(actor, state, delta)
		# Keep the chosen side through the whole encounter, including a head-on
		# projectile, so a changing radial cannot make the turn change its mind.
		state = {"side": 1.0 if direction.cross(radial) >= 0.0 else -1.0}
		actor.set_meta(STATE, state)
	var side: float = state.side
	var local_position := actor.position
	var remaining := delta
	# Sample the force along its predicted path, avoiding different curvature at
	# 30/60/120 Hz. Only velocity is returned; the actor still owns its movement.
	while remaining > 0.000001:
		var step := minf(remaining, FIELD_STEP)
		offset = local_position - center
		distance = offset.length()
		radial = offset / distance if distance > 0.001 else -direction
		var tangent := radial.rotated(-side * PI * 0.5)
		var desired := (radial * 0.55 + tangent * 1.4).normalized()
		var error := direction.angle_to(desired)
		# Once aligned with the escape path, do not turn back toward the shield.
		var turn := maxf(0.0, error * side)
		var depth := clampf((reach - distance) / maxf(90.0, reach - shield_radius - radius), 0.0, 1.0)
		var strength := smoothstep(0.0, 1.0, depth)
		var angle := minf(turn, MAX_TURN_RATE * strength * step) * side
		direction = direction.rotated(angle)
		local_position += direction * speed * step
		remaining -= step
	actor.velocity = direction * speed
	return not actor.velocity.is_equal_approx(velocity)

## A cosine velocity has zero force at entry and exit and crosses zero halfway
## through the catch. No normalization or angle flip hides the stopping phase.
static func advance_return(actor: Node2D, state: Dictionary, delta: float) -> bool:
	var elapsed := minf(float(state.elapsed) + delta, RETURN_SECONDS)
	state.elapsed = elapsed
	actor.velocity = state.direction * float(state.speed) * cos(PI * elapsed / RETURN_SECONDS)
	if elapsed >= RETURN_SECONDS:
		actor.remove_meta(STATE)
	else:
		actor.set_meta(STATE, state)
	return true
