extends RefCounted
## The reference hull and four additional airframes share a flight footprint.
const ALIEN_TEXTURE = preload("res://assets/ships/alien-fighter.png")
const PlayerArtwork = preload("res://scripts/ship_artwork.gd")
const Variants = preload("res://scripts/alien_variants.gd")
const VARIANT_COUNT := Variants.COUNT
const PLAYER_SIZE_RATIO := 1.2

## Divide, rather than subtract 20%: the player's base hull is 1.2x the alien.
## Upgraded player hulls may still expand according to their existing tiers.
static func size_for() -> Vector2:
	return PlayerArtwork.size_for(0) / PLAYER_SIZE_RATIO

static func rect_for() -> Rect2:
	var size := size_for()
	return Rect2(-size * 0.5, size)

## Pixel-measured UV landmarks on the source sprite (nose points down).
static func point_at(uv: Vector2) -> Vector2:
	return (uv-Vector2.ONE*0.5)*size_for()

static func muzzle_local(side: int, design: int = 0) -> Vector2:
	if design > 0:
		var port: Vector3 = Variants.GUN_PORTS[design]
		return Vector2(port.x * side, port.y)
	return point_at(Vector2(0.5+float(side)*0.168, 0.765))

## EngineBurn faces up through a PI rotation. Negate the source-space points
## here so the parent rotation places each plume on its actual violet nozzle.
static func nozzles(design: int = 0) -> PackedVector2Array:
	if design > 0:
		var port: Vector3 = Variants.JET_PORTS[design]
		return PackedVector2Array([Vector2(port.x, -port.y), Vector2(-port.x, -port.y)])
	return PackedVector2Array([-point_at(Vector2(0.393,0.291)), -point_at(Vector2(0.607,0.291))])
