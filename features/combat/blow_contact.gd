class_name BlowContact
extends RefCounted
## What everybody sees, hears and feels at the point where a blow meets a creature: the burst
## (HitSparks), the sound of what was struck (BlowSounds) and, in the hands of whoever struck, the
## stop and the camera (BlowFeel), all by how much the blow meant (CombatFeel). Called after the
## damage is taken, so the blow that kills already weighs as one. Drawing and sound only: a server
## never needs it.


static func met(
	creature: Creature, impact: Impact, context: Node3D, point: Vector3, is_blocked: bool
) -> void:
	touch(
		creature.get_parent(),
		impact,
		context,
		point,
		BlowSounds.matter_of(creature, is_blocked),
		creature.vitals.is_dead()
	)


## The same for what is no Creature (the wheel of a cart, the Tower Roc).
static func touch(
	world: Node,
	impact: Impact,
	context: Node3D,
	point: Vector3,
	matter: BlowSounds.Matter,
	is_kill: bool
) -> void:
	var feel: BlowFeel = BlowFeel.of(context)
	var is_steel: bool = matter == BlowSounds.Matter.STEEL
	var weight: CombatFeel.Weight = CombatFeel.Weight.LIGHT
	var sound: AudioStream

	# A spell has its own feel and sound (SpellCaster, Fireball): here only the burst.
	if feel != null:
		weight = CombatFeel.weight_of(feel.fighter, is_kill)
		sound = BlowSounds.contact_of(feel.fighter, matter, weight)
		BlowSounds.play(world, sound, point, CombatFeel.VOLUME_BY_WEIGHT[weight])
		feel.land(weight, impact.direction)

	if feel != null and is_kill:
		BlowSounds.play(world, BlowSounds.KILL, point, BlowSounds.KILL_VOLUME_DB)

	HitSparks.burst(world, point, impact.direction, is_steel, CombatFeel.BURST_BY_WEIGHT[weight])
