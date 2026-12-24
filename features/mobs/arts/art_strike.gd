class_name ArtStrike
extends RefCounted
## O acerto de um golpe do repertório (CreatureArtist): a mão ou a boca pega o herói no alcance e no
## arco (BossStrike), o arco e o cajado soltam o tiro, e o que bate no chão levanta poeira.

## Altura da poeira de quem bate no chão, por tamanho do corpo.
const DUST_HEIGHT: float = 0.7
## Desvio de cada flecha de um leque (rad).
const FAN: float = 0.16


## O acerto de número count (de 1) de move; power, a parte da força da espécie que o livro usa.
static func land(
	creature: Creature, move: Dictionary, strike: Vector4, count: int, power: float = 1.0
) -> void:
	var energy: float = CreatureStats.ENERGY_BY_SPECIES[creature.species] * strike.y * power
	var reach: float = strike.z * creature.size

	if move.has("shoots"):
		_shoot(creature, move["shoots"], strike.y * power)

		return

	creature._voice.sound(CreatureVoice.Phase.STRIKE)

	if move.get("slams", false) and count == (move["strikes"] as Array).size():
		FallDust.burst(
			creature.get_parent(),
			creature.global_position + creature.global_basis.z * reach * move.get("dust_at", 0.5),
			DUST_HEIGHT * creature.body_size().y
		)

	BossStrike.land(creature, creature.prey, Vector4(strike.x, energy, reach, strike.w), false)


## Uma flecha, um leque delas ou o orbe da maga; share é a parte da força do tiro da espécie.
static func _shoot(creature: Creature, count: int, share: float) -> void:
	var energy: float = CreatureArcher.ARROW_ENERGY * share
	var chest: Vector3 = creature.prey.global_position + Vector3.UP * CreatureArcher.ARROW_HEIGHT
	var from: Vector3 = (
		creature.global_position
		+ Vector3.UP * CreatureArcher.ARROW_HEIGHT
		+ creature.global_basis.z * 0.5
	)

	for index in count:
		var angle: float = (index - (count - 1) * 0.5) * FAN
		var target: Vector3 = from + (chest - from).rotated(Vector3.UP, angle)

		if creature.tactics != null and creature.tactics.role == ArmorTactics.MAGE:
			ArmorSpells.loose(creature, energy, target)
		else:
			CreatureArrow.loose(creature, from, target, energy)

	creature._voice.sound(
		(
			CreatureVoice.Phase.STRIKE
			if creature.tactics != null and creature.tactics.role == ArmorTactics.MAGE
			else CreatureVoice.Phase.BOWSTRING
		)
	)
