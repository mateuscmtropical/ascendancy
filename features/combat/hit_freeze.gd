class_name HitFreeze
extends Resource
## The stop of a blow that lands: it belongs to the two bodies, never to the tree (no
## Engine.time_scale). Only their poses and steps stop; sparks, camera, sound and buttons go on. Of
## two stops at once the longer wins. The milliseconds are the owner's (26/12).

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


## A spell at its full power also stops the pose of who threw it and of who it struck.
static func decisive_spell(context: Node, impact: Impact) -> bool:
	return context.has_method(&"is_decisive") and context.call(&"is_decisive", impact.energy)


func victim(target: Node3D, tier: Tier) -> void:
	_hold_pose_of(target, target_freeze_ms[tier])


func incoming(player: Node3D, source: Node, tier: Tier) -> void:
	_hold_pose_of(player, target_freeze_ms[tier])
	_hold_pose_of(source, attacker_freeze_ms[tier])


## Who can be held tells which AnimationPlayer poses it (pose_player: the hero, the creatures, the
## roc). Asked by name and not by class: naming them here made the fighter load the hero, his spells
## and their scenes in a circle, and the dragon's blast came out an empty scene.
static func _hold_pose_of(body: Node, milliseconds: int) -> void:
	if body != null and body.has_method(&"pose_player"):
		hold(body, body.call(&"pose_player"), milliseconds)


## `active` leaves the pace and the clip to the model, even if it goes into Hit or Death meanwhile.
static func hold(body: Node, animation: AnimationPlayer, milliseconds: int) -> void:
	var timer: SceneTreeTimer
	var seconds: float = milliseconds / 1000.0
	var is_posed: bool = animation != null and animation.active

	if milliseconds <= 0 or not body.is_inside_tree():
		return

	if is_held(body):
		timer = body.get_meta(HOLD)
		timer.time_left = maxf(timer.time_left, seconds)
		_freeze_upper_body(body, true)

		return

	if is_posed:
		animation.active = false

	_freeze_upper_body(body, true)
	timer = body.get_tree().create_timer(seconds, false, false, true)
	body.set_meta(HOLD, timer)
	timer.timeout.connect(
		_release.bind(weakref(body), weakref(animation) if is_posed else null), CONNECT_ONE_SHOT
	)


static func _release(body_ref: WeakRef, animation_ref: WeakRef) -> void:
	var body: Node = body_ref.get_ref()
	var animation: AnimationPlayer = animation_ref.get_ref() if animation_ref != null else null

	if body != null:
		body.remove_meta(HOLD)
		_freeze_upper_body(body, false)

	if animation != null:
		animation.active = true


static func _freeze_upper_body(body: Node, is_frozen: bool) -> void:
	if body.has_method(&"freeze_upper_body"):
		body.call(&"freeze_upper_body", is_frozen)
