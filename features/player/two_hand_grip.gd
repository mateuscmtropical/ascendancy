class_name TwoHandGrip
extends Node
## A pegada de duas mãos (sem escudo, o botão do escudo troca): o golpe ganha GRIP_POWER e o corpo
## toca os clipes de duas mãos (melee/*_2H e o combo Great_*, tools_src/sword_holds.py), em que a
## mão esquerda já vem no cabo, BAKED_SPACING abaixo da direita: é o lugar do marcador grip_off
## das espadas. Aqui fica só o acerto para a arma cujo grip_off é em outro ponto (machado, maça,
## clava, lança): um OffHandReach leva a mão esquerda até lá. Com espada não há IK nenhum.
## WeaponHands liga o acerto ao esqueleto e à arma de agora (attach) toda vez que põe as armas.

const GRIP_POWER: float = 1.3
const OFF_GRIP_MARKER: String = "grip_off"
## Onde os clipes põem a mão esquerda, no eixo da arma a partir da pegada (m; -Y é o pomo).
const BAKED_SPACING: float = -0.0875
## Arma com o grip_off a menos disto do lugar dos clipes não precisa de acerto.
const SPACING_TOLERANCE: float = 0.02

var is_two_handed: bool = false:
	set = _set_two_handed

var _reach: OffHandReach


func _init() -> void:
	name = &"TwoHandGrip"


## Quanto o golpe ganha pela pegada de agora.
func power() -> float:
	return GRIP_POWER if is_two_handed else 1.0


## Quanto a mão esquerda tem de andar no cabo desta arma além do que o clipe já dá (m, no eixo
## da arma); zero para a espada.
static func shift_for(weapon: Node3D) -> float:
	var off_grip: Node3D = weapon.find_child(OFF_GRIP_MARKER, true, false)
	var grip: Node3D = weapon.find_child(WeaponHands.GRIP_MARKER, true, false)
	var shift: float

	if off_grip == null or grip == null:
		return 0.0

	shift = off_grip.position.y - grip.position.y - BAKED_SPACING

	return shift if absf(shift) > SPACING_TOLERANCE else 0.0


## Liga o acerto à arma na mão (weapon) do corpo de model; null em weapon desliga.
func attach(model: CharacterModel, weapon: Node3D) -> void:
	detach()

	if weapon == null or is_zero_approx(shift_for(weapon)):
		return

	_reach = OffHandReach.new()
	_reach.shift = shift_for(weapon)
	_reach.active = is_two_handed
	model.skeleton().add_child(_reach)


func detach() -> void:
	if is_instance_valid(_reach):
		_reach.queue_free()

	_reach = null


func _set_two_handed(should_hold: bool) -> void:
	is_two_handed = should_hold

	if is_instance_valid(_reach):
		_reach.active = should_hold
