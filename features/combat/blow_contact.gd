class_name BlowContact
extends RefCounted
## What everybody sees, hears and feels at the point where a blow meets a creature: the burst
## (HitSparks), the sound of what was struck (BlowSounds) and, in the hands of whoever struck, the
## stop and the camera (BlowFeel), all by how much the blow meant (CombatFeel). Called after the
## damage is taken so the killing blow already carries its full weight.

## How far (m) a creature the ball struck still stops the hero with it.
const THROWN_REACH: float = 8.0


static func met(
	creature: Creature, impact: Impact, context: Node3D, point: Vector3, is_blocked: bool
) -> void:
	var feel: BlowFeel = BlowFeel.of(context)
	if is_blocked and feel != null:
		feel.fighter.was_blocked = true
	var weight: CombatFeel.Weight = _effect(
		creature,
		context,
		impact,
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
	elif context.has_method(&"land_on"):
		context.call(&"land_on", creature, impact, point)
	elif HitFreeze.decisive_spell(context, impact):
		var caster: PlayerController = BlowAuthor.of(context) as PlayerController
		if caster != null:
			caster._fighter.freeze.victim(creature, HitFreeze.Tier.HEAVY)
	elif context is Fireball:
		_land_ball(creature, impact, context)


## The ball that hurt a creature is felt as a light blow; the hero stops with it only from near,
## where he still stands behind his throw: far away he already runs, and would stumble for nothing.
static func _land_ball(creature: Creature, impact: Impact, ball: Node3D) -> void:
	var caster: PlayerController = BlowAuthor.of(ball) as PlayerController
	var feel: BlowFeel = BlowFeel.of(caster) if caster != null else null
	var freeze: HitFreeze

	if feel == null:
		return

	freeze = feel.fighter.freeze
	freeze.victim(creature, HitFreeze.Tier.LIGHT)

	if creature.global_position.distance_to(caster.global_position) <= THROWN_REACH:
		HitFreeze.hold(
			caster, caster.pose_player(), freeze.attacker_freeze_ms[HitFreeze.Tier.LIGHT]
		)

	feel.camera.impulse.strike(
		impact.direction,
		CombatFeel.throw_of(CombatFeel.Weight.SLASH),
		freeze.attacker_freeze_ms[HitFreeze.Tier.LIGHT] / 1000.0
	)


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
	var weight: CombatFeel.Weight = _effect(world, context, impact, point, matter, is_kill)
	if feel != null:
		feel.land(weight, impact.direction)
	return weight


static func _effect(
	host: Node,
	context: Node3D,
	impact: Impact,
	point: Vector3,
	matter: BlowSounds.Matter,
	is_kill: bool
) -> CombatFeel.Weight:
	var target := host as Creature
	var world := host.get_parent() if target != null else host
	var feel := BlowFeel.of(context)
	var is_steel: bool = matter == BlowSounds.Matter.STEEL
	var weight: CombatFeel.Weight = CombatFeel.Weight.LIGHT
	var sound: AudioStream
	var is_chest := target != null and target.species == Creature.Species.LOCKJAW

	# A spell has its own feel and sound (SpellCaster, Fireball): here only the burst.
	if feel != null:
		weight = CombatFeel.weight_of(feel.fighter, is_kill, impact.is_critical)
		sound = BlowSounds.contact_of(feel.fighter, matter, weight)
		sound = KeepSounds.pick(target, "jaw_hit" if is_chest else "armor_hit", sound)
		BlowSounds.play(world, sound, point, CombatFeel.VOLUME_BY_WEIGHT[weight])

	if feel != null and is_kill:
		var kill := KeepSounds.pick(
			target, "jaw_drop" if is_chest else "armor_kill", BlowSounds.KILL
		)
		BlowSounds.play(world, kill, point, BlowSounds.KILL_VOLUME_DB)

	# The starter spells burst in their own colour (land_on).
	if feel != null or not context.has_method(&"land_on"):
		HitSparks.burst(
			world, point, impact.direction, is_steel, CombatFeel.BURST_BY_WEIGHT[weight]
		)

	return weight
