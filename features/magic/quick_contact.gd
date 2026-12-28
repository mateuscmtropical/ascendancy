class_name QuickContact
extends RefCounted
## What a starter spell gives back when it hurts a creature, on the frame of the contact, with the
## same pieces as a blow (BlowContact calls it for whoever has land_on): the creature stops
## (HitFreeze, target_freeze_ms), the view is thrown along the hit (CameraImpulse) and the hit
## sounds. The white flash, the push and the flinch are the creature's own (Creature). The hero is
## stopped too (attacker_freeze_ms) only by what he hits with his hand still out and at arm's
## length: held by a dart that lands far away while he already runs, he would stumble for nothing.

## How near (m) the creature must be for the hero to stop with it.
const HAND_REACH: float = 4.0


static func land(
	spell: QuickSpell, creature: Creature, way: Vector3, weight: CombatFeel.Weight
) -> void:
	var player: PlayerController = spell.caster() as PlayerController
	var feel: BlowFeel
	var tier: HitFreeze.Tier

	if player == null:
		return

	if creature.vitals.is_dead():
		weight = CombatFeel.Weight.KILL

	feel = BlowFeel.of(player)
	tier = tier_of(weight)
	player._fighter.freeze.victim(creature, tier)

	if _is_hand_on(player, creature):
		HitFreeze.hold(
			player, player.pose_player(), player._fighter.freeze.attacker_freeze_ms[tier]
		)

	if feel != null and feel.camera != null:
		feel.camera.impulse.strike(
			way,
			CombatFeel.throw_of(weight),
			player._fighter.freeze.attacker_freeze_ms[tier] / 1000.0
		)


static func tier_of(weight: CombatFeel.Weight) -> HitFreeze.Tier:
	if weight == CombatFeel.Weight.LIGHT:
		return HitFreeze.Tier.LIGHT

	return HitFreeze.Tier.SWORD if weight == CombatFeel.Weight.SLASH else HitFreeze.Tier.HEAVY


static func _is_hand_on(player: PlayerController, creature: Creature) -> bool:
	var cast: QuickCast = player.get_node_or_null(^"QuickCast") as QuickCast
	var reach: float = HAND_REACH + creature.body_size().x

	return (
		cast != null
		and cast.is_casting()
		and creature.global_position.distance_to(player.global_position) <= reach
	)
