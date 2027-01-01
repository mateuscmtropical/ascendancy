class_name KnightPower
extends RefCounted
## What the weapons of the forsworn knight are charged with (owner, 2027-01-01: "fazer raio nas
## adagas e fogo na espada grande, ai na terceira fase combinar os 2"), for all that draws it: how
## much fire (x) and how much lightning (y) each has, before the last phase and in it, and the
## colours of both. Numbers of Claude, the owner chose none.

const CALM: Dictionary[StringName, Vector2] = {
	KnightArms.DAGGERS: Vector2(0.0, 1.0),
	KnightArms.SWORD: Vector2(1.0, 0.0),
}
const FURY: Dictionary[StringName, Vector2] = {
	KnightArms.DAGGERS: Vector2(0.75, 1.0),
	KnightArms.SWORD: Vector2(1.0, 1.0),
}
## The power in the steel of the great sword and the tongues that leave its edges (PowerWisps), and
## the sparks off it (BladeEnergy): of fire, in the place of the blue of his armour.
const FLAMES: ShaderMaterial = preload("res://art/vfx/knight_fire_wisps.tres")
const STEEL: ShaderMaterial = preload("res://art/vfx/knight_fire_power.tres")
const SPARKS: GradientTexture1D = preload("res://art/vfx/knight_fire_sparks.tres")
## The fire on what is around it, and its sparks.
const FIRE: Color = Color(1.0, 0.42, 0.09)
## What the fire cools to at the brink of each tongue: ember, and in the last phase the violet of
## his fury, so that the lightning and the fire are of one piece.
const BRINK: Color = Color(0.58, 0.11, 0.0)
const FURY_BRINK: Color = Color(0.62, 0.08, 0.82)
const BLUE: Color = Color(0.25, 0.62, 1.0)


## How much fire and how much lightning that weapon has.
static func of(weapon: StringName, is_raging: bool) -> Vector2:
	return (FURY if is_raging else CALM).get(weapon, Vector2.ZERO)


## What the fire cools to.
static func brink_of(is_raging: bool) -> Color:
	return FURY_BRINK if is_raging else BRINK


## The steel of the great sword is of fire while it burns, and of the colour of his armour when it
## does not.
static func dress(sword: Node3D, is_burning: bool, is_raging: bool) -> void:
	var energy: BladeEnergy = BladeEnergy.of(sword)

	if is_burning:
		PowerWisps.dress(sword, FLAMES, STEEL)
		energy.spark(SPARKS)
	elif is_raging:
		PowerWisps.enrage(sword)
		energy.enrage()
	else:
		PowerWisps.dress(sword, PowerWisps.MATERIAL, PowerWisps.POWER)
		energy.spark(null)


## A material with that shader and the fire it draws with (BlackFire).
static func painted(shader: Shader) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = shader
	look.set_shader_parameter(&"fire", BlackFire.FIRE)
	look.set_shader_parameter(&"noise", BlackFire.NOISE)

	return look
