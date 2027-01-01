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
## The light of his fire, its embers and its sparks (owner, 2027-01-01: "O fogo do Aldric tem que
## ser azul, e quando ele vai pra terceira barra de vida ficar roxo com ele"). The fire itself has
## the tones of knight_fire.gdshaderinc, by the share of his fury (HUE: 0 blue, 1 purple).
const FIRE: Color = Color(0.12, 0.4, 1.0)
const FURY_FIRE: Color = Color(0.56, 0.2, 1.0)
const HUE: StringName = &"fury"
const BLUE: Color = Color(0.25, 0.62, 1.0)


## How much fire and how much lightning that weapon has.
static func of(weapon: StringName, is_raging: bool) -> Vector2:
	return (FURY if is_raging else CALM).get(weapon, Vector2.ZERO)


## The light of his fire with that share of his fury.
static func fire_of(fury: float) -> Color:
	return FIRE.lerp(FURY_FIRE, fury)


## A material with that shader and the fire it draws with (BlackFire).
static func painted(shader: Shader) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = shader
	look.set_shader_parameter(&"fire", BlackFire.FIRE)
	look.set_shader_parameter(&"noise", BlackFire.NOISE)

	return look
