extends Node
## Ar deslocado pela mão ou pelo pé. As duas bordas acompanham o mesmo osso até depois do contato.
## Os eixos abaixo são locais do esqueleto do herói. Um único rastro por atacante.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
const HandToHand = preload("res://features/player/hand_to_hand.gd")
## Osso, eixo transversal e gesto do peito no fim do golpe (frente, giro, inclinação).
const GESTURES: Dictionary[Move, Array] = {
	Move.JAB: [&"hand_l", Vector3(0, 1, 1), Vector3(0.06, -0.08, -0.04)],
	Move.CROSS: [&"hand_r", Vector3(0, 1, 1), Vector3(0.09, 0.13, 0.07)],
	Move.HOOK: [&"hand_l", Vector3.LEFT, Vector3(0.03, -0.18, -0.08)],
	Move.UPPERCUT: [&"hand_r", Vector3.RIGHT, Vector3(-0.15, 0.11, 0.04)],
	Move.FRONT_KICK: [&"foot_r", Vector3.FORWARD, Vector3(-0.12, 0.04, 0.035)],
	Move.ROUNDHOUSE_KICK: [&"foot_r", Vector3.LEFT, Vector3(-0.04, 0.17, 0.11)],
	Move.SIDE_KICK: [&"foot_l", Vector3.RIGHT, Vector3(-0.08, -0.08, -0.16)],
}
const GAUNTLETS: Array[StringName] = [&"manoplas_ferro", &"manoplas_cavaleiro"]
const BOOTS: Array[StringName] = [&"botas_couro", &"grevas_ferro", &"grevas_cavaleiro"]

var _fighter: UnarmedFighter
var _model: CharacterModel
var _inventory: Inventory
var _anchor: BoneAttachment3D
var _inner: Node3D
var _outer: Node3D
var _trail: BladeTrail
var _lead: float


func setup(fighter: UnarmedFighter, model: CharacterModel, inventory: Inventory) -> void:
	_fighter = fighter
	_model = model
	_inventory = inventory
	set_physics_process(false)
	fighter.move_started.connect(_begin)
	fighter.move_finished.connect(_stop)
	model.body_built.connect(_on_body_built)


func _on_body_built() -> void:
	_stop()
	_anchor = null
	_inner = null
	_outer = null


func _stop() -> void:
	if is_instance_valid(_trail):
		_trail.stop_cut()
	set_physics_process(false)


func _begin(move: Move) -> void:
	_stop()
	var base: Move = HandToHand.FLYING.get(move, move)
	if (
		not GESTURES.has(base)
		or _fighter.animation_of(move) != FighterMoves.ANIMATION_BY_MOVE[move]
	):
		return
	var gesture: Array = GESTURES[base]
	var kick := _fighter.current_attack() == UnarmedFighter.Attack.KICK
	var equipped := _has_gear(kick)
	var chest: Vector3 = gesture[2]
	HeroFeet.of(_model).strike.unarmed_turn = chest * (1.0 if equipped else 0.52)
	if not is_instance_valid(_anchor):
		_attach()
	_anchor.bone_name = gesture[0]
	_lead = 0.092 if equipped else 0.073
	_trail.life_seconds = 0.104 if equipped else 0.074
	_trail.color = Color(0.94, 0.97, 1.0, 0.19)
	_trail.echoes.clear()
	if equipped:
		_trail.color = Color(0.78, 0.92, 1.0, 0.37) if kick else Color(1.0, 0.83, 0.54, 0.44)
		_trail.echoes.append(Vector3(1.10, 1.20, 0.72))
	if kick:
		_lead += 0.04 if base == Move.ROUNDHOUSE_KICK else 0.016
		_trail.life_seconds += 0.025
	var axis: Vector3 = gesture[1]
	var half := axis.normalized() * (0.097 if equipped else 0.068) * (1.5 if kick else 1.0)
	var center := Vector3.UP * (0.105 if kick else 0.058)
	_inner.position = center - half
	_outer.position = center + half
	set_physics_process(true)


func _has_gear(kick: bool) -> bool:
	if _inventory == null:
		return false
	if kick:
		return _inventory.equipped_in(ItemCatalog.Slot.LEGS) in BOOTS
	return _inventory.equipped_in(ItemCatalog.Slot.HANDS) in GAUNTLETS


func _attach() -> void:
	_anchor = BoneAttachment3D.new()
	_model.skeleton().add_child(_anchor)
	_inner = Node3D.new()
	_outer = Node3D.new()
	_anchor.add_child(_inner)
	_anchor.add_child(_outer)
	if _trail == null:
		_trail = BladeTrail.new()
		_trail.inner_share = 0.0
		_trail.taper = 0.65
		_trail.is_soft_inside = true
		add_child(_trail)
	_trail.follow(_inner, _outer)


func _physics_process(_delta: float) -> void:
	var move := _fighter.current_move()
	var hit: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
	var after := (_fighter.move_seconds() - hit) / _fighter.animation_speed_of(move)
	if after > 0.045 or not _fighter.is_attacking():
		_stop()
	elif after >= -_lead and not _trail.is_cutting_now():
		_trail.start_cut()
