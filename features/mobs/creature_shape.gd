class_name CreatureShape
extends RefCounted
## O corpo do bicho no espaço: a cápsula de Creature.BODY_BY_SPECIES (deitada ao longo da frente
## nos de quatro patas, em pé nos outros). Diz onde um golpe chega nela e quanto o bicho sai de
## dentro dos outros do bando e do jogador.

const LYING_SPECIES: Array[Creature.Species] = [Creature.Species.BOAR, Creature.Species.WOLF]
## Ninguém entra no outro: o bando se afasta até as cápsulas só encostarem, e ninguém entra no
## jogador (raio do corpo dele). Sem isso o bando todo se empilhava num ponto dentro do jogador,
## batia no mesmo instante e um corte só acertava todos.
const PREY_RADIUS: float = 0.4


## Ponto da cápsula mais perto da linha do golpe: é ali que a energia dele chega.
static func point_toward(creature: Creature, impact: Impact) -> Vector3:
	var size: Vector2 = Creature.BODY_BY_SPECIES[creature.species]
	var is_lying: bool = creature.species in LYING_SPECIES
	var axis: Vector3 = creature.global_basis.z if is_lying else Vector3.UP
	var lift: float = size.x if is_lying else size.y * 0.5
	var center: Vector3 = creature.global_position + Vector3.UP * lift
	var half_axis: float = maxf(size.y * 0.5 - size.x, 0.0)
	var impact_end: Vector3 = impact.origin + impact.direction * impact.length
	var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
		center - axis * half_axis, center + axis * half_axis, impact.origin, impact_end
	)

	return closest[0] + (closest[1] - closest[0]).limit_length(size.x)


## Quanto o bicho anda (no chão) para sair de dentro dos vivos do bando (cada um sai metade) e de
## dentro do jogador (sai tudo).
static func push_apart(creature: Creature, group: Array[Creature], prey: Node3D) -> Vector3:
	var size: float = Creature.BODY_BY_SPECIES[creature.species].x
	var push: Vector3 = Vector3.ZERO

	for member in group:
		var is_other: bool = member != creature and is_instance_valid(member)

		if is_other and not member.vitals.is_dead():
			var touching: float = size + Creature.BODY_BY_SPECIES[member.species].x

			push += _out_of(creature, member.global_position, touching) * 0.5

	if prey != null:
		push += _out_of(creature, prey.global_position, size + PREY_RADIUS)

	return push


## Quanto sair de perto de point para ficar a distance dele (zero se já está); no mesmo ponto, sai
## para um lado que depende de quem é (dois empilhados não saem juntos para o mesmo lado).
static func _out_of(creature: Creature, point: Vector3, distance: float) -> Vector3:
	var offset: Vector3 = creature.global_position - point
	var away: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var overlap: float = distance - away.length()
	var side: float = float(creature.get_instance_id() % 628) / 100.0

	if overlap <= 0.0:
		return Vector3.ZERO

	if away.length_squared() < 0.0001:
		away = Vector3(sin(side), 0.0, cos(side))

	return away.normalized() * overlap
