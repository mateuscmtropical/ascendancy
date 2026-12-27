class_name ArtStrike
extends RefCounted
## O acerto de um golpe do repertório (CreatureArtist): a mão ou a boca pega o herói no alcance e no
## arco (BossStrike), o arco e o cajado soltam o tiro, e o que bate no chão levanta poeira.

## Altura da poeira de quem bate no chão, por tamanho do corpo.
const DUST_HEIGHT: float = 0.7
## Desvio de cada flecha de um leque (rad).
const FAN: float = 0.16
## De onde sai o naco de lodo: metros à frente e parte da altura do corpo.
const GLOB_FROM: Vector2 = Vector2(1.6, 0.85)


## O acerto de número count (de 1) de move; power, a parte da força da espécie que o livro usa.
static func land(
	creature: Creature, move: Dictionary, strike: Vector4, count: int, power: float = 1.0
) -> void:
	var energy: float = CreatureStats.ENERGY_BY_SPECIES[creature.species] * strike.y * power
	var reach: float = strike.z * creature.size

	if move.has("shoots"):
		_shoot(creature, move, strike.y * power)

		return

	creature._voice.sound(CreatureVoice.Phase.STRIKE)

	if move.has("spikes"):
		IceSpike.line(
			creature.get_parent(),
			DungeonKit.of(BossHazards.COLD_KIT).mesh_of(BossHazards.SPIKE),
			move["spikes"],
			creature,
			energy
		)

		return

	if move.has("spits"):
		_spit(creature, energy, move)

		return

	if move.has("clouds"):
		SporeCloud.lay(creature, creature.global_position)

	if move.get("slams", false) and count == (move["strikes"] as Array).size():
		FallDust.burst(
			creature.get_parent(),
			creature.global_position + creature.global_basis.z * reach * move.get("dust_at", 0.5),
			DUST_HEIGHT * creature.body_size().y
		)

	BossStrike.land(creature, creature.prey, Vector4(strike.x, energy, reach, strike.w), false)
	creature._feud.bite(Vector4(strike.x, energy, reach, strike.w))


## O naco de lodo: cai onde o herói está agora, com o anel já no chão.
static func _spit(creature: Creature, energy: float, move: Dictionary) -> void:
	var target: Vector3 = creature.prey.global_position
	var from: Vector3 = (
		creature.global_position
		+ Vector3.UP * creature.body_size().y * GLOB_FROM.y
		+ creature.global_basis.z * GLOB_FROM.x * creature.size
	)

	from = ShotCharge.muzzle_of(creature, move, from)

	if creature.ground.is_valid():
		target.y = creature.ground.call(target.x, target.z)

	if not is_nan(target.y):
		BogGlob.fling(
			creature,
			from,
			target,
			Vector2(move["spits"], energy),
			move.get("tint", BogGlob.LUMP_COLOR)
		)


## O que ela atira no lugar da flecha, se tem (HoarskullModel).
static func _missile_of(creature: Creature) -> Mesh:
	var model: Node = creature._body._model

	return model.call(&"missile") if model != null and model.has_method(&"missile") else null


## Uma flecha, um leque delas ou o orbe da maga; share é a parte da força do tiro da espécie.
static func _shoot(creature: Creature, move: Dictionary, share: float) -> void:
	var count: int = move["shoots"]
	var energy: float = CreatureArcher.ARROW_ENERGY * share
	var chest: Vector3 = creature.prey.global_position + Vector3.UP * CreatureArcher.ARROW_HEIGHT
	var from: Vector3 = (
		creature.global_position
		+ Vector3.UP * CreatureArcher.ARROW_HEIGHT
		+ creature.global_basis.z * 0.5
	)

	from = ShotCharge.muzzle_of(creature, move, from)

	for index in count:
		var angle: float = (index - (count - 1) * 0.5) * FAN
		var target: Vector3 = from + (chest - from).rotated(Vector3.UP, angle)

		if creature.tactics != null and creature.tactics.role == ArmorTactics.MAGE:
			ArmorSpells.loose(creature, energy, target, from)
		else:
			CreatureArrow.loose(creature, from, target, energy, _missile_of(creature))

	creature._voice.sound(
		(
			CreatureVoice.Phase.STRIKE
			if creature.tactics != null and creature.tactics.role == ArmorTactics.MAGE
			else CreatureVoice.Phase.BOWSTRING
		)
	)
