class_name AreaSpell
extends Node3D
## Magia que cai numa área do chão escolhida por quem joga (a explosão e o dragão): a mira, que
## anda pelo mapa em metros a partir de quem conjura e é levada pela vista de cima (AimDrone), os
## sinais que o corpo, as mãos e a câmera ouvem, e as marcas no chão (GroundBlast).

signal blasted(impact: Impact)
## A carga começou, foi solta com força para disparar, ou foi solta cedo demais e apagou: quem
## anima o corpo (SpellCaster) ouve os três.
signal charge_started
signal aim_locked
signal released(energy: float)
signal fizzled

const AIM_PROBE_HEIGHT: float = 120.0
## Num salão o chão se procura de perto: do alto, o raio parava no telhado.
const ROOM_PROBE_HEIGHT: float = 5.0
## Quanto antes das paredes do salão a mira para.
const ROOM_MARGIN: float = 4.0
## A full charge: from here up the blast stops the poses for an instant (HitFreeze).
const DECISIVE_ENERGY: float = 2400.0

## De onde sai o "para frente" em que a mira começa: a câmera ou, sem ela, o modelo do personagem.
@export var aim_from: Node3D
@export var aim_camera: PlayerCamera

var is_charging: bool = false
var charge_seconds: float = 0.0
## Onde a magia vai cair depois que a mira travou; Vector3.INF antes.
var locked_target: Vector3 = Vector3.INF
## Onde a mira está, em metros (x, z) a partir de quem conjura.
var aim_offset: Vector2 = Vector2.ZERO
## O salão fechado em que ela tem de caber, no mundo (quem põe é o lugar: KeepHalls); sem volume,
## é a céu aberto.
var room: AABB = AABB()
var ground_blast: GroundBlast


func _ready() -> void:
	ground_blast = GroundBlast.new(self)
	add_child(ground_blast)


## Até onde a mira vai, em metros de quem conjura.
func farthest_cast() -> float:
	return 0.0


## Solta agora, ela dispara? Antes disso só apaga, sem custar mana.
func is_ready_to_fire() -> bool:
	return true


## Solta, ainda no ar: até acabar, nenhuma outra magia de área começa (SpellWheel.can_use), senão as
## duas disputam a câmera e o silêncio.
func is_in_flight() -> bool:
	return false


## Segundos entre soltar e o estouro.
func flight_seconds() -> float:
	return 0.0


## Quanto o resto do mundo abaixa (dB) agora, para se ouvir a magia (ExplosionHearing).
func world_dip_db() -> float:
	return 0.0


func charge_ratio() -> float:
	return 0.0


## Onde a magia cai agora: no lugar travado ou, antes, na mira.
func target_now() -> Vector3:
	return locked_target


func is_indoors() -> bool:
	return room.has_volume()


## Leva a mira por step metros (x, z), até o alcance dela e, num salão, até as paredes. Travada,
## fica.
func move_aim(step: Vector2) -> void:
	if can_move_target():
		aim_offset = _between_walls((aim_offset + step).limit_length(farthest_cast()))


func can_move_target() -> bool:
	return is_charging and not locked_target.is_finite()


## Rumo deitado do olhar.
func _ahead() -> Vector2:
	var forward: Vector3 = (
		-aim_camera.global_basis.z if aim_camera != null else aim_from.global_basis.z
	)

	return Vector2(forward.x, forward.z).normalized()


## O chão na mira, nunca mais perto que nearest metros. Num salão, quem tem a parede na frente a
## leva para o meio dele.
func _ground_at_aim(nearest: float) -> Vector3:
	var away: Vector2 = aim_offset if aim_offset.length() > 1.0 else _ahead()
	var reach: Vector2 = _between_walls(away.normalized() * maxf(away.length(), nearest))
	var probe: float = ROOM_PROBE_HEIGHT if is_indoors() else AIM_PROBE_HEIGHT

	if is_indoors() and reach.length() < nearest:
		reach = _between_walls(_to_the_middle() * nearest)

	var spot: Vector3 = global_position + Vector3(reach.x, 0.0, reach.y)
	var ground: Vector3 = Destruction.ground_under(spot, probe, self)

	return ground if ground.is_finite() else spot


## offset (x, z a partir de quem conjura) sem passar das paredes do salão.
func _between_walls(offset: Vector2) -> Vector2:
	if not is_indoors():
		return offset

	var here: Vector2 = _flat(global_position)
	var center: Vector2 = _flat(room.get_center())
	var half_size: Vector2 = _flat(room.size) * 0.5
	var inset: Vector2 = Vector2(minf(ROOM_MARGIN, half_size.x), minf(ROOM_MARGIN, half_size.y))
	var span: Vector2 = (half_size - inset).maxf(0.0)
	var corner: Vector2 = center - span
	var far_corner: Vector2 = center + span

	return (here + offset).clamp(corner, far_corner) - here


func _to_the_middle() -> Vector2:
	var way: Vector2 = _flat(room.get_center()) - _flat(global_position)

	return way.normalized() if way.length() > 1.0 else _ahead()


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func is_decisive(energy: float) -> bool:
	return energy >= DECISIVE_ENERGY


func _distance_to_caster(target: Vector3) -> float:
	return Vector2(global_position.x - target.x, global_position.z - target.z).length()
