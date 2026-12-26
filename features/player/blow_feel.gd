class_name BlowFeel
extends Node
## The weight of the player's melee blow when it lands: the swing stops at contact (HitFreeze)
## and the camera shakes. A swing through the air gives nothing. What counts as landing: a
## breakable piece in the reach of a sword cut, the ground under a plunge, and any creature that
## the blow really hurt (Creature.take_world_impact calls landed). Spells have their own feel
## (SpellCaster): their strike comes from another node and never passes here. The numbers, by what
## the blow meant, are CombatFeel's.

signal blow_felt(stop_seconds: float, shake: float)

@export var fighter: UnarmedFighter
@export var model: CharacterModel
@export var camera: PlayerCamera

## The weight already felt in this strike (-1: none): one stop and one shake per strike, however
## many creatures and pieces it reaches, unless a later one weighs more (the one that dies).
var _felt_weight: int = -1


## Connected before whoever breaks the scenery at the strike (the player's own _ready comes after
## its children's): the check sees the pieces before they fall.
func _ready() -> void:
	fighter.strike_reached.connect(_on_strike_reached)
	# The first burst would stall on compiling its materials: one goes off under the ground at load
	# (after the body is ready: it cannot take children while it sets up its own).
	_warm_sparks.call_deferred()


## The feel of the body that struck, if it carries one (only the player's own).
static func of(context: Node) -> BlowFeel:
	return context.get_node_or_null(^"BlowFeel") as BlowFeel


## A blow of that weight, travelling along `direction`, hurt a creature.
func land(weight: CombatFeel.Weight, direction: Vector3) -> void:
	_feel(weight, direction)


func _on_strike_reached(move: UnarmedFighter.Move) -> void:
	var body: Node3D = get_parent() as Node3D
	var impact: Impact

	_felt_weight = -1

	if not UnarmedFighter.BLADES_BY_ATTACK.has(fighter.current_attack()):
		return

	if move == UnarmedFighter.Move.SLASH_PLUNGE:
		_feel(CombatFeel.Weight.HEAVY, Vector3.DOWN)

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


func _feel(weight: CombatFeel.Weight, direction: Vector3) -> void:
	var tier: HitFreeze.Tier = (
		HitFreeze.Tier.BLOCK if fighter.was_blocked else HitFreeze.tier_of(fighter, weight)
	)
	var milliseconds: int = fighter.freeze.attacker_freeze_ms[tier]
	var stop_seconds: float = milliseconds / 1000.0
	var shake: float = CombatFeel.SHAKE_BY_WEIGHT[weight]

	HitFreeze.hold(get_parent(), model._animation_player, milliseconds)
	if weight <= _felt_weight:
		return

	if _felt_weight >= 0:
		shake -= CombatFeel.SHAKE_BY_WEIGHT[_felt_weight as CombatFeel.Weight]

	_felt_weight = weight
	camera.shake(shake, direction * CombatFeel.NUDGE_BY_WEIGHT[weight])
	blow_felt.emit(stop_seconds, shake)
