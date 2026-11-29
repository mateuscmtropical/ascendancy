class_name WildsSpellMarks
extends Node
## Marcas no chão do mundo gerado das magias que não são a explosão (ela chama WildsScars direto):
## a bola de fogo que bate no chão comum abre ali um chão de cratera pequeno com cova chamuscada e
## fogo, e o corte deita a relva alta (WildsGrass.cut_along) na linha da lâmina. Fica no grupo
## Destruction.WORLD_IMPACT_GROUP; criado pelo WildsScars, que é quem cava.

## A bola de fogo só marca o chão se bateu até isso acima ou abaixo dele (não num tronco no alto).
const GROUND_REACH: float = 1.5
## Até onde o fogo da bola pega, pelo raio do estouro dela.
const FIRE_SHARE: float = 1.1

var scars: WildsScars


func _ready() -> void:
	add_to_group(Destruction.WORLD_IMPACT_GROUP)


func take_world_impact(impact: Impact, context: Node3D) -> void:
	if impact.is_cut():
		_cut_grass(impact)

	if context is Fireball:
		_mark_fireball(impact, context)


func _cut_grass(impact: Impact) -> void:
	if scars.grass:
		scars.grass.cut_along(
			impact.origin,
			impact.origin + impact.direction * impact.length,
			maxf(impact.half_width, impact.radius)
		)


## No chão de cratera que já existe quem cava é a própria bola (Fireball._mark_ground).
func _mark_fireball(impact: Impact, fireball: Fireball) -> void:
	var point: Vector3 = impact.origin
	var radius: float = impact.radius
	var ground_height: float = scars.streamer.height_at(point.x, point.z)
	var spot: Vector2 = Vector2(point.x, point.z)
	var is_on_scar: bool = scars.scars().any(
		func(scar: WildsScar) -> bool: return scar.rect.has_point(spot)
	)

	if is_on_scar or absf(point.y - ground_height) > GROUND_REACH:
		return

	scars.keep_clear_of = fireball.caster
	scars.keep_clear_radius = Fireball.CASTER_SAFE_RADIUS
	scars.prepare_blast(point, radius)
	scars.dig_crater(point, radius * Fireball.CRATER_SHARE, radius * Fireball.CRATER_DEPTH_SHARE)
	scars.scorch(point, radius * Fireball.SCORCH_SHARE, Fireball.SCORCH_AMOUNT)
	scars.ignite(point, radius * FIRE_SHARE)
