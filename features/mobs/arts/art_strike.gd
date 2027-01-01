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

	if hits_ground(move, count):
		FallDust.burst(
			creature.get_parent(),
			creature.global_position + creature.global_basis.z * reach * move.get("dust_at", 0.5),
			DUST_HEIGHT * creature.body_size().y
		)

	_strike_body(creature, move, Vector4(strike.x, energy, reach, strike.w), count)
	creature._feud.bite(Vector4(strike.x, energy, reach, strike.w))


## O acerto de número count (de 1) bate no chão: o último (slams), ou o que slams diz.
static func hits_ground(move: Dictionary, count: int) -> bool:
	var which: Variant = move.get("slams", false)

	return count == (which if which is int else (move["strikes"] as Array).size() if which else 0)


## A armadura viva mostra o golpe dela (ArmorStrikes) pelo que o herói fez dele.
static func _strike_body(creature: Creature, move: Dictionary, strike: Vector4, count: int) -> void:
	var strikes: ArmorStrikes = _strikes_of(creature)
	var combat: PlayerCombat

	if strikes != null:
		combat = creature.prey.get_node_or_null(^"PlayerCombat") as PlayerCombat

	if combat != null:
		combat.answer = PlayerCombat.Answer.NONE

	BossStrike.land(creature, creature.prey, strike, false)

	if strikes != null:
		strikes.landed(move, count, combat)


static func _strikes_of(creature: Creature) -> ArmorStrikes:
	var worn: LivingArmorModel = creature._body._model as LivingArmorModel

	return worn.strikes if worn != null else null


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
	var strikes: ArmorStrikes = _strikes_of(creature)
	var arrow: CreatureArrow
	var energy: float = CreatureArcher.ARROW_ENERGY * share
	var chest: Vector3 = CreatureArcher.aim_at(creature)
	var ahead: Vector3 = creature.global_basis.z

	# Quem atira correndo pode estar de costas para ele.
	if move.has("roams"):
		ahead = creature._flat(chest - creature.global_position).normalized()

	var from: Vector3 = (
		creature.global_position + Vector3.UP * CreatureArcher.ARROW_HEIGHT + ahead * 0.5
	)

	from = ShotCharge.muzzle_of(creature, move, from)

	if strikes != null:
		strikes.loosed(from, chest)

	for index in count:
		var angle: float = (index - (count - 1) * 0.5) * FAN
		var target: Vector3 = from + (chest - from).rotated(Vector3.UP, angle)

		if creature.tactics != null and creature.tactics.role == ArmorTactics.MAGE:
			ArmorSpells.loose(creature, energy, target, from).binds = move.get("binds", 0.0)
		else:
			arrow = CreatureArrow.loose(creature, from, target, energy, _missile_of(creature))

			if strikes != null:
				SoulBolt.dress(arrow, ArmorStrikes.tint_of(strikes.role))

	creature._voice.sound(
		(
			CreatureVoice.Phase.STRIKE
			if creature.tactics != null and creature.tactics.role == ArmorTactics.MAGE
			else CreatureVoice.Phase.BOWSTRING
		)
	)
