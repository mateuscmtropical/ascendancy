class_name HallGuards
extends Node3D
## As armaduras vivas de um salão da masmorra fechada (HallsDressing.GUARDS): nascem uma por quadro
## quando o herói entra na masmorra, esperam na pose delas, acordam ao vê-lo e, caídas, não voltam
## enquanto ele não sair (cair e acordar no fogo da entrada não as traz de volta). Um bando só por
## salão: o golpe numa chama as de perto.

## Todas caíram.
signal fell

var title: String = ""
var prey: Node3D
## (x, z) do mundo -> altura do piso.
var ground: Callable

var _band: Array[Creature] = []
var _unborn: Array = []
var _left: int = 0


static func of_room(room_title: String) -> HallGuards:
	var guards: HallGuards = HallGuards.new()

	guards.name = "Guards"
	guards.title = room_title
	guards.set_process(false)

	return guards


## Um corpo por quadro: montar um custa de 5 a 13 ms.
func _process(_delta: float) -> void:
	if _unborn.is_empty():
		set_process(false)

		return

	_raise_one(_unborn.pop_front())


## Todas de volta aos postos, as mortas também.
func call_up() -> void:
	dismiss()
	_unborn = HallsDressing.guards_of(title)
	_left = _unborn.size()
	set_process(true)


func dismiss() -> void:
	for guard in _band.filter(is_instance_valid):
		guard.queue_free()

	_band.clear()
	_unborn = []
	_left = 0
	set_process(false)


## Quantas ainda não caíram.
func left() -> int:
	return _left


func band() -> Array[Creature]:
	return _band


## listed: uma linha de HallsDressing.GUARDS.
func _raise_one(listed: Array) -> void:
	var guard: Creature = Creature.new()
	var role: String = listed[1]
	var post: Rect2 = HallsDressing.post_of(title, role)
	var spot: Vector2 = listed[3]

	post.position += Vector2(global_position.x, global_position.z)
	guard.species = Creature.Species.LIVING_ARMOR
	guard.prey = prey
	guard.ground = ground
	guard.pen = post
	guard.position = Vector3(spot.x, HallsGround.height_at(spot.x, spot.y), spot.y)
	guard.rotation.y = deg_to_rad(listed[4])
	guard.is_archer = role == ArmorTactics.ARCHER
	guard.tactics = ArmorTactics.of_role(role, listed[2])
	guard.tactics.far_sight = listed[5]
	guard.tactics.storey = HallsDressing.STOREY_BY_ROOM.get(title, ArmorTactics.STOREY)
	guard.group = _band
	guard.died.connect(_on_died)
	_band.append(guard)
	add_child(guard, true)


func _on_died(guard: Creature) -> void:
	_band.erase(guard)
	_left -= 1

	if _left <= 0:
		fell.emit()
