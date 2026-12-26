class_name HitFreeze
extends Resource
## A parada pertence ao corpo, nunca à árvore. O prazo mais longo vence no mesmo golpe.
enum Tier { LIGHT, SWORD, HEAVY, BLOCK }

const HOLD: StringName = &"_contact_hold"

@export var attacker_freeze_ms: Dictionary[Tier, int] = {
	Tier.LIGHT: 35, Tier.SWORD: 65, Tier.HEAVY: 110, Tier.BLOCK: 80
}
@export var target_freeze_ms: Dictionary[Tier, int] = {
	Tier.LIGHT: 50, Tier.SWORD: 85, Tier.HEAVY: 140, Tier.BLOCK: 90
}


static func tier_of(fighter: UnarmedFighter, weight: CombatFeel.Weight) -> Tier:
	if weight == CombatFeel.Weight.LIGHT:
		return Tier.LIGHT
	if (
		weight == CombatFeel.Weight.SLASH
		and not fighter.is_two_handed
		and not fighter.wields_heavy_weapon()
	):
		return Tier.SWORD
	return Tier.HEAVY


static func is_held(body: Node) -> bool:
	return body != null and body.has_meta(HOLD)


static func decisive_spell(context: Node, impact: Impact) -> bool:
	if context is CleaveSpell:
		return context.is_decisive(impact.energy)
	return context is AreaSpell and impact.energy >= ExplosionSpell.MAX_BOOM_ENERGY


func victim(target: Node3D, tier: Tier) -> void:
	if target is Creature:
		hold(target, target._body._animation_player, target_freeze_ms[tier])
	elif target is TowerRoc:
		hold(target, target._player, target_freeze_ms[tier])


func incoming(player: PlayerController, source: Node, tier: Tier) -> void:
	hold(player, player._model._animation_player, target_freeze_ms[tier])
	if source is Creature:
		hold(source, source._body._animation_player, attacker_freeze_ms[tier])
	elif source is TowerRoc:
		hold(source, source._player, attacker_freeze_ms[tier])


## active deixa o ritmo e o clipe a cargo do modelo, inclusive se ele entrar em Hit ou Death.
static func hold(body: Node, animation: AnimationPlayer, milliseconds: int) -> void:
	if milliseconds <= 0 or not body.is_inside_tree():
		return
	var timer: SceneTreeTimer = body.get_meta(HOLD, null) if is_held(body) else null
	var seconds: float = milliseconds / 1000.0
	if timer != null:
		timer.time_left = maxf(timer.time_left, seconds)
		return
	var resume: bool = animation != null and animation.active
	if resume:
		animation.active = false
	if body is PlayerController and body._model._upper_body != null:
		body._model._upper_body.frozen = true
	timer = body.get_tree().create_timer(seconds, false, false, true)
	body.set_meta(HOLD, timer)

	timer.timeout.connect(
		_release.bind(weakref(body), weakref(animation) if resume else null), CONNECT_ONE_SHOT
	)


static func _release(body_ref: WeakRef, animation_ref: WeakRef) -> void:
	var body: Node = body_ref.get_ref()
	var animation: AnimationPlayer = animation_ref.get_ref() if animation_ref != null else null
	if body != null:
		body.remove_meta(HOLD)
		if body is PlayerController and body._model._upper_body != null:
			body._model._upper_body.frozen = false
	if animation != null:
		animation.active = true
