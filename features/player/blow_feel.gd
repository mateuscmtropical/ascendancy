class_name BlowFeel
extends Node
## The weight of the player's melee blow when it lands: the swing stops at contact (HitFreeze)
## and the view is thrown along it. A swing through the air gives nothing. What counts as landing: a
## breakable piece in the reach of a sword cut, the ground under a plunge, and any creature that
## the blow really hurt (Creature.take_world_impact calls landed). Spells have their own feel
## (SpellCaster): their strike comes from another node and never passes here. The numbers, by what
## the blow meant, are CombatFeel's.

signal blow_felt(stop_seconds: float, throw_metres: float)

const LimbArc = preload("res://features/player/limb_arc.gd")
const HandToHand = preload("res://features/player/hand_to_hand.gd")

## How much of the way the camera is thrown comes from where the blade went, and not only from where
## the blow points.
const SWING_SHARE: float = 0.6
## Where the blade that comes out of a jump meets the ground ahead of him (m), and the dust it
## raises there (FallDust: the height in metres of a body that falls).
const PLUNGE_DUST_AHEAD: float = 1.1
const PLUNGE_DUST: float = 0.55

@export var fighter: UnarmedFighter
@export var model: CharacterModel
@export var camera: PlayerCamera

## The weight already felt in this strike (-1: none): one stop and one throw per strike, however
## many creatures and pieces it reaches, unless a later one weighs more (the one that dies).
var _felt_weight: int = -1


## Connected before whoever breaks the scenery at the strike (the player's own _ready comes after
## its children's): the check sees the pieces before they fall.
func _ready() -> void:
	HandToHand.dress(model._animation_player, model.skeleton())
	var arc := LimbArc.new()
	arc.name = &"LimbArc"
	add_child(arc)
	arc.setup(fighter, model, get_parent().get_node_or_null(^"Inventory") as Inventory)
	fighter.strike_reached.connect(_on_strike_reached)
	# The first burst would stall on compiling its materials: one goes off under the ground at load
	# (after the body is ready: it cannot take children while it sets up its own).
	_warm_sparks.call_deferred()


## The feel of the body that struck, if it carries one (only the player's own).
static func of(context: Node) -> BlowFeel:
	return context.get_node_or_null(^"BlowFeel") as BlowFeel


## A blow of that weight, travelling along `direction`, hurt a creature.
func land(weight: CombatFeel.Weight, direction: Vector3, is_blocked: bool = false) -> void:
	_feel(weight, direction, is_blocked)


func _on_strike_reached(move: UnarmedFighter.Move) -> void:
	var body: Node3D = get_parent() as Node3D
	var impact: Impact

	_felt_weight = -1

	if not UnarmedFighter.BLADES_BY_ATTACK.has(fighter.current_attack()):
		return

	if move == UnarmedFighter.Move.SLASH_PLUNGE:
		_feel(CombatFeel.Weight.HEAVY, Vector3.DOWN)
		FallDust.burst(
			body.get_parent(),
			body.global_position + model.global_basis.z.normalized() * PLUNGE_DUST_AHEAD,
			PLUNGE_DUST
		)

		return

	impact = fighter.impact_of(move, body.global_position, model.global_basis.z)

	if not Destruction.find_pieces_in_reach(impact, body.get_world_3d()).is_empty():
		_feel(CombatFeel.weight_of(fighter, false), impact.direction)


func _warm_sparks() -> void:
	var body: Node3D = get_parent() as Node3D

	if body != null and body.is_inside_tree():
		HitSparks.burst(
			body, body.global_position + Vector3.DOWN * EffectPrewarm.DEPTH, Vector3.FORWARD, false
		)


func _feel(weight: CombatFeel.Weight, direction: Vector3, is_blocked: bool = false) -> void:
	# The recoil belongs to the swing, but this stop belongs to this particular contact.
	var tier: HitFreeze.Tier = (
		HitFreeze.Tier.BLOCK if is_blocked else HitFreeze.tier_of(fighter, weight)
	)
	var milliseconds: int = fighter.freeze.attacker_freeze_ms[tier]
	var stop_seconds: float = milliseconds / 1000.0
	var metres: float = CombatFeel.throw_of(weight)

	HitFreeze.hold(get_parent(), model._animation_player, milliseconds)
	if weight <= _felt_weight:
		return

	_felt_weight = weight
	camera.impulse.strike(_way_of(direction), metres, stop_seconds)
	blow_felt.emit(stop_seconds, metres)


## O impulso no contato acompanha o sentido do golpe. A intensidade continua em CombatFeel.
func _way_of(direction: Vector3) -> Vector3:
	var sweep: PackedVector3Array = (
		get_parent().blade_sweep() if get_parent().has_method(&"blade_sweep") else []
	)

	var move := fighter.current_move()
	if (
		fighter.is_attacking()
		and fighter.animation_of(move) == FighterMoves.ANIMATION_BY_MOVE[move]
	):
		if move in [FighterMoves.Move.ROUNDHOUSE_KICK, FighterMoves.Move.FLYING_ROUNDHOUSE_KICK]:
			return direction.normalized().lerp(model.global_basis.x.normalized(), 0.4)
		if move == FighterMoves.Move.UPPERCUT:
			return direction.normalized().lerp(Vector3.UP, 0.46)
		if move == FighterMoves.Move.HOOK:
			return direction.normalized().lerp(-model.global_basis.x.normalized(), 0.42)

	if sweep.size() < 4:
		return direction.normalized()

	return direction.normalized().lerp((sweep[3] - sweep[1]).normalized(), SWING_SHARE)
