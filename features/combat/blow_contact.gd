class_name BlowContact
extends RefCounted
## What everybody sees, hears and feels at the point where a blow meets a creature: the burst
## (HitSparks), the sound of what was struck (BlowSounds) and, in the hands of whoever struck, the
## stop and the camera (BlowFeel), all by how much the blow meant (CombatFeel). Called after the
## damage is taken so the killing blow already carries its full weight.


static func met(
	creature: Creature, impact: Impact, context: Node3D, point: Vector3, is_blocked: bool
) -> void:
	var feel: BlowFeel = BlowFeel.of(context)
	if is_blocked and feel != null:
		feel.fighter.was_blocked = true
	var weight: CombatFeel.Weight = _effect(
		creature.get_parent(),
		impact,
		feel,
		point,
		BlowSounds.matter_of(creature, is_blocked),
		creature.vitals.is_dead()
	)
	if feel != null:
		var tier: HitFreeze.Tier = (
			HitFreeze.Tier.BLOCK if is_blocked else HitFreeze.tier_of(feel.fighter, weight)
		)
		feel.land(weight, impact.direction, is_blocked)
		feel.fighter.freeze.victim(creature, tier)
	elif HitFreeze.decisive_spell(context, impact):
		var caster: PlayerController = BlowAuthor.of(context) as PlayerController
		if caster != null:
			caster._fighter.freeze.victim(creature, HitFreeze.Tier.HEAVY)


## The same for what is no Creature (the wheel of a cart, the Tower Roc).
static func touch(
	world: Node,
	impact: Impact,
	context: Node3D,
	point: Vector3,
	matter: BlowSounds.Matter,
	is_kill: bool
) -> CombatFeel.Weight:
	var feel: BlowFeel = BlowFeel.of(context)
	var weight: CombatFeel.Weight = _effect(world, impact, feel, point, matter, is_kill)
	if feel != null:
		feel.land(weight, impact.direction)
	return weight


static func _effect(
	world: Node,
	impact: Impact,
	feel: BlowFeel,
	point: Vector3,
	matter: BlowSounds.Matter,
	is_kill: bool
) -> CombatFeel.Weight:
	var is_steel: bool = matter == BlowSounds.Matter.STEEL
	var weight: CombatFeel.Weight = CombatFeel.Weight.LIGHT
	var sound: AudioStream

	# A spell has its own feel and sound (SpellCaster, Fireball): here only the burst.
	if feel != null:
		weight = CombatFeel.weight_of(feel.fighter, is_kill, impact.is_critical)
		sound = BlowSounds.contact_of(feel.fighter, matter, weight)
		BlowSounds.play(world, sound, point, CombatFeel.VOLUME_BY_WEIGHT[weight])

	if feel != null and is_kill:
		BlowSounds.play(world, BlowSounds.KILL, point, BlowSounds.KILL_VOLUME_DB)

	HitSparks.burst(world, point, impact.direction, is_steel, CombatFeel.BURST_BY_WEIGHT[weight])

	return weight
