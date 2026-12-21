class_name BlowFeel
extends Node
## The weight of the player's melee blow when it lands: the world stops for an instant (HitStop)
## and the camera shakes. A swing through the air gives nothing. What counts as landing: a
## breakable piece in the reach of a sword cut, the ground under a plunge, and any creature that
## the blow really hurt (Creature.take_world_impact calls landed). Spells have their own feel
## (SpellCaster): their strike comes from another node and never passes here.

signal blow_felt(stop_seconds: float, shake: float)

## One-handed blow; with two hands on the hilt or a heavy weapon the stop is longer.
const HIT_STOP_SECONDS: float = 0.07
const HEAVY_HIT_STOP_SECONDS: float = 0.1
## The blow arrives, then time stops: it sells the hit.
const HIT_STOP_DELAY_SECONDS: float = 0.03
## The camera moves shake² * PlayerCamera.SHAKE_MAX_OFFSET: 0.22 gave 2 cm, which no recording
## showed (review of 13/12); 0.4 gives about 7 cm. Claude's number, the owner chose none.
const HIT_SHAKE: float = 0.4
## The plunge lands with the whole body.
const PLUNGE_SHAKE: float = 0.5

@export var fighter: UnarmedFighter
@export var model: CharacterModel
@export var camera: PlayerCamera

## One stop and one shake per strike, however many creatures and pieces it reaches.
var _has_felt_strike: bool = false


## Connected before whoever breaks the scenery at the strike (the player's own _ready comes after
## its children's): the check sees the pieces before they fall.
func _ready() -> void:
	fighter.strike_reached.connect(_on_strike_reached)
	# The first burst would stall on compiling its materials: one goes off under the ground at load
	# (after the body is ready: it cannot take children while it sets up its own).
	_warm_sparks.call_deferred()


## A blow struck by context hurt a creature; only the player's own body carries a BlowFeel.
static func landed(context: Node) -> void:
	var feel: BlowFeel = context.get_node_or_null(^"BlowFeel") as BlowFeel

	if feel != null:
		feel.feel_creature_hit()


func feel_creature_hit() -> void:
	var is_heavy: bool = fighter.is_two_handed or fighter.wields_heavy_weapon()

	_feel(HEAVY_HIT_STOP_SECONDS if is_heavy else HIT_STOP_SECONDS, HIT_SHAKE)


func _on_strike_reached(move: UnarmedFighter.Move) -> void:
	var body: Node3D = get_parent() as Node3D
	var impact: Impact

	_has_felt_strike = false

	if not UnarmedFighter.BLADES_BY_ATTACK.has(fighter.current_attack()):
		return

	if move == UnarmedFighter.Move.SLASH_PLUNGE:
		_feel(HIT_STOP_SECONDS, PLUNGE_SHAKE)

		return

	impact = fighter.impact_of(move, body.global_position, model.global_basis.z)

	if not Destruction.find_pieces_in_reach(impact, body.get_world_3d()).is_empty():
		_feel(HIT_STOP_SECONDS, HIT_SHAKE)


func _warm_sparks() -> void:
	var body: Node3D = get_parent() as Node3D

	if body != null and body.is_inside_tree():
		HitSparks.burst(
			body, body.global_position + Vector3.DOWN * EffectPrewarm.DEPTH, Vector3.FORWARD, false
		)


func _feel(stop_seconds: float, shake: float) -> void:
	if _has_felt_strike:
		return

	_has_felt_strike = true
	HitStop.stop(get_tree(), stop_seconds, HIT_STOP_DELAY_SECONDS)
	camera.shake(shake)
	blow_felt.emit(stop_seconds, shake)
