extends Node
## Ar deslocado pela mão ou pelo pé. Um marcador no extremo de cada membro.
## Os eixos abaixo são locais do esqueleto do herói. Um único rastro por atacante.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
const HandToHand = preload("res://features/player/hand_to_hand.gd")
const LimbRibbon = preload("res://features/player/limb_ribbon.gd")
## Osso e gesto do peito no fim do golpe (frente, giro, inclinação).
const GESTURES: Dictionary[Move, Array] = {
	Move.JAB: [&"hand_l", Vector3(0.06, -0.08, -0.04)],
	Move.CROSS: [&"hand_r", Vector3(0.09, 0.13, 0.07)],
	Move.HOOK: [&"hand_l", Vector3(0.03, -0.18, -0.08)],
	Move.UPPERCUT: [&"hand_r", Vector3(-0.15, 0.11, 0.04)],
	Move.FRONT_KICK: [&"foot_r", Vector3(-0.12, 0.04, 0.035)],
	Move.ROUNDHOUSE_KICK: [&"foot_r", Vector3(-0.04, 0.17, 0.11)],
	Move.SIDE_KICK: [&"foot_l", Vector3(-0.08, -0.08, -0.16)],
}
const GAUNTLETS: Array[StringName] = [&"manoplas_ferro", &"manoplas_cavaleiro"]
const BOOTS: Array[StringName] = [&"botas_couro", &"grevas_ferro", &"grevas_cavaleiro"]

var _fighter: UnarmedFighter
var _model: CharacterModel
var _inventory: Inventory
var _anchor: BoneAttachment3D
var _markers: Dictionary[StringName,BoneAttachment3D] = {}
var _trail: LimbRibbon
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
	_markers.clear()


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
	var chest: Vector3 = gesture[1]
	HeroFeet.of(_model).strike.unarmed_turn = chest * (1.0 if equipped else 0.52)
	_attach(gesture[0], kick)
	_lead = 0.108 if equipped else 0.09
	_trail.life_seconds = 0.104 if equipped else 0.074
	_trail.color = Color(0.94, 0.97, 1.0, 0.19)
	_trail.echoes.clear()
	if equipped:
		_trail.color = Color(0.78, 0.92, 1.0, 0.37) if kick else Color(1.0, 0.83, 0.54, 0.44)
		_trail.echoes.append(Vector3(1.10, 1.20, 0.72))
	if kick:
		_lead += 0.04 if base == Move.ROUNDHOUSE_KICK else 0.016
		_trail.life_seconds += 0.025
	_trail.width = (0.16 if equipped else 0.105) * (1.3 if kick else 1.0)
	# O pé só risca o ar ao sair da silhueta do corpo, nunca ao armar atrás dele.
	_trail.clearance = 0.31 if base == Move.ROUNDHOUSE_KICK else (0.16 if kick else 0.28)
	set_physics_process(true)


func _has_gear(kick: bool) -> bool:
	if _inventory == null:
		return false
	if kick:
		return _inventory.equipped_in(ItemCatalog.Slot.LEGS) in BOOTS
	return _inventory.equipped_in(ItemCatalog.Slot.HANDS) in GAUNTLETS


func _attach(bone: StringName, kick: bool) -> void:
	if _trail == null:
		_trail = LimbRibbon.new()
		_trail.model = _model
		_trail.taper = 0.65
		_trail.is_soft_inside = true
		add_child(_trail)
	# O vínculo nasce no osso certo e continua lá quando o combo muda de lado.
	if not _markers.has(bone):
		var anchor := BoneAttachment3D.new()
		anchor.bone_name = bone
		_model.skeleton().add_child(anchor)
		var point := Node3D.new()
		point.position = Vector3.UP * (0.10 if kick else 0.074)
		anchor.add_child(point)
		_markers[bone] = anchor
	_anchor = _markers[bone]
	var marker := _anchor.get_child(0) as Node3D
	_trail.follow(marker, marker)


func _physics_process(_delta: float) -> void:
	var move := _fighter.current_move()
	var hit: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
	var after := (_fighter.move_seconds() - hit) / _fighter.animation_speed_of(move)
	if after > 0.058 or not _fighter.is_attacking():
		_stop()
	elif after >= -_lead and not _trail.is_cutting_now():
		_trail.start_cut()
