class_name SwordFire
extends Node3D
## The fire of Aldric's great sword, and not of him: whoever has it in the hand has it all (owner,
## 2027-01-02: "esses efeitos tem que estar ligados a espada, pois na hora que o heroi pegar, ela
## deve fazer eles também"). What it gives off (KnightSwordFlare), what a cut of it leaves in the
## air (wrap_ribbon), the fire where it comes down on the floor (slam) and the cut that leaves the
## blade (KnightCrescent). He asks for each by the seconds of his clips (KnightModel, KnightWake,
## BossHazards); in the hands of the hero it lives on the sword, hung there with it
## (CarriedWeapons), and goes by his blows: which does what is told here. Numbers of Claude, the
## owner chose none.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
const NODE: NodePath = ^"SwordFire"
## The models that have it.
const BLADES: Array[String] = ["espada_renegada"]
## Where the hero lets it fall on the floor: how wide (m) it breaks and burns there.
const SLAMS: Dictionary[Move, float] = {
	Move.GREAT_CHOP_HIGH: 4.6,
	Move.GREAT_HEAVY: 5.6,
	Move.SLASH_PLUNGE: 6.2,
	Move.SLASH_SMASH: 3.6,
	Move.TWIN_HEAVY_SMASH: 5.2,
	Move.TWIN_FELL: 4.6,
}
## The blows that throw a cut of fire, and how it is tilted (KnightCrescent.throw).
const THROWS: Dictionary[Move, float] = {
	Move.GREAT_RISING: 1.2,
	Move.GREAT_HEAVY: PI * 0.5,
	Move.GREAT_RUNNING: -0.3,
	Move.SLASH_HEAVY: -0.5,
	Move.SLASH_RISING: 1.2,
	Move.TWIN_HEAVY_CUT: -0.2,
}
## The fire it throws has this part of the strength of the blow that threw it.
const THROWN_SHARE: float = 0.55
## The fire for each metre the floor breaks, and the dust.
const PYRE_SHARE: float = 0.85
const DUST: float = 2.2
const SHAKE: float = 200.0
## For this long (s) before a slam lands it gleams over his head.
const GLEAMS: float = 0.3

var _fighter: UnarmedFighter
var _model: CharacterModel
var _hand: ItemCatalog.Slot
var _sword: Node3D
var _flare: KnightSwordFlare
var _tip: Node3D
var _is_cutting: bool = false
var _has_gleamed: bool = false


static func is_on(weapon_name: String) -> bool:
	return BLADES.has(weapon_name)


## The sword comes down there: the floor breaks under its point and burns, along `ahead`.
static func slam(
	world: Node, spot: Vector3, ahead: Vector3, size: float, is_raging: bool = false
) -> KnightImpact:
	var color: Color = KnightPower.fire_of(float(is_raging))
	var impact: KnightImpact = KnightImpact.strike(world, spot, ahead, size, color)

	KnightPyre.burst(world, spot, ahead, size * PYRE_SHARE, is_raging)
	KnightDust.raise(world, spot, DUST)
	Destruction.shake_cameras(spot, SHAKE, world)

	return impact


## What a cut of it leaves in the air, on that ribbon; `is_on` false, the ribbon is steel again.
static func wrap_ribbon(ribbon: BladeTrail, is_on_it: bool) -> void:
	if not is_on_it:
		ribbon.look(null)

		return

	ribbon.look(KnightArms.cut_of(KnightArms.SWORD))


## The shape of that cut, over the one of every blade.
static func shape_ribbon(ribbon: BladeTrail) -> void:
	ribbon.inner_share = KnightArms.TRAIL_INNER_SHARE
	ribbon.life_seconds = KnightArms.TRAIL_SECONDS[KnightArms.SWORD] * 0.75
	ribbon.overreach = KnightArms.TRAIL_OVERREACH[KnightArms.SWORD] * 0.6
	ribbon.echoes = []


## On the sword in that hand of the hero; it goes with it.
static func mount(sword: Node3D, model: CharacterModel, hand: ItemCatalog.Slot) -> SwordFire:
	var fire: SwordFire = SwordFire.new()

	fire.name = String(NODE)
	fire._fighter = model.get_parent().get_node_or_null(^"UnarmedFighter")
	fire._model = model
	fire._hand = hand
	fire._sword = sword
	fire._tip = sword.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)

	if fire._fighter == null or fire._tip == null:
		fire.free()

		return null

	sword.add_child(fire)
	KnightStorm.warm(model.get_parent())

	return fire


func _ready() -> void:
	_flare = KnightSwordFlare.new(_sword)
	add_child(_flare)
	_fighter.arc_changed.connect(_on_arc_changed)
	_fighter.move_started.connect(_on_move_started)
	_fighter.move_finished.connect(_on_arc_changed.bind(false))
	_fighter.strike_reached.connect(_on_strike_reached)


func _process(delta: float) -> void:
	var is_held: bool = HitFreeze.is_held(_fighter.get_parent())

	_flare.follow(true, _is_cutting, _floor_under(_tip.global_position), 0.0 if is_held else delta)
	_gleam_before_the_fall()


## This sword is one of those that strike in the blow of now.
func _strikes() -> bool:
	var hands: Array = UnarmedFighter.BLADES_BY_ATTACK.get(_fighter.current_attack(), [])

	return (
		_fighter.is_attacking()
		and hands.has(_hand)
		and not _sword.get_parent().is_queued_for_deletion()
	)


func _on_arc_changed(is_on_its_way: bool) -> void:
	_is_cutting = is_on_its_way and _strikes()


func _on_move_started(_move: Move) -> void:
	_is_cutting = false
	_has_gleamed = false


func _gleam_before_the_fall() -> void:
	var move: Move = _fighter.current_move()
	var left: float

	if _has_gleamed or not _strikes() or not SLAMS.has(move):
		return

	left = FighterMoves.STRIKE_SECONDS_BY_MOVE[move] - _fighter.move_seconds()

	if left < GLEAMS:
		_has_gleamed = true
		_flare.catch_fire()


func _on_strike_reached(move: Move) -> void:
	var body: Node3D = _fighter.get_parent()
	var ahead: Vector3

	if not _strikes():
		return

	_flare.bite()
	ahead = _ahead()

	if SLAMS.has(move):
		var impact: Impact = _fighter.impact_of(move, body.global_position, ahead)
		var spot: Vector3 = impact.origin if move == Move.SLASH_PLUNGE else _tip.global_position

		slam(body, Vector3(spot.x, _floor_under(spot), spot.z), ahead, SLAMS[move])

	# with one of these in each hand, one cut is thrown
	if THROWS.has(move) and (_hand == ItemCatalog.Slot.MAIN_HAND or not _has_twin()):
		var strength: float = _fighter.impact_of(move, body.global_position, ahead).energy

		KnightCrescent.throw(
			body.get_parent(), body, THROWS[move], strength * THROWN_SHARE, false, ahead
		)


func _has_twin() -> bool:
	return _fighter.current_attack() == UnarmedFighter.Attack.TWIN


## At the locked enemy, or the way he looks.
func _ahead() -> Vector3:
	var player: PlayerController = _fighter.get_parent() as PlayerController
	var ahead: Vector3 = _model.global_basis.z

	if player != null and not player.lock_facing.is_zero_approx():
		ahead = player.lock_facing

	return ahead.slide(Vector3.UP).normalized()


## How high the ground is there: his own, he is on it.
func _floor_under(_spot: Vector3) -> float:
	return (_fighter.get_parent() as Node3D).global_position.y
