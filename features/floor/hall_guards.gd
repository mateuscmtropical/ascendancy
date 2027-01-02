class_name HallGuards
extends Node3D
## As armaduras vivas de um salão da masmorra fechada (HallsDressing.GUARDS): nascem uma por quadro
## quando o herói entra na masmorra, esperam na pose delas, acordam ao vê-lo e, caídas, não voltam
## até a morte do herói ou a vitória. Um bando só por
## salão: o golpe numa chama as de perto. No primeiro salão acordam de duas em duas (AT_ONCE).

## Todas caíram.
signal fell
signal vacated(post: String)

## Cada salão mais fundo guarda com armaduras mais fortes (pedido do dono, 01/01).
const GRADE_BY_ROOM: Dictionary[String, ArmorRank.Grade] = {
	"Hall of oaths": ArmorRank.Grade.SWORN,
	"Crypt": ArmorRank.Grade.GRAVEBOUND,
	"Long gallery": ArmorRank.Grade.GILDED,
	"Star chamber": ArmorRank.Grade.STARBOUND,
}

## Quantas acordam de cada vez: as outras esperam estas caírem. Dono (02/01): "No primeiro nível
## acho que da pra ser essa quantidade, mas irem sendo ativadas de 2 em duas". Nos outros salões,
## todas.
const AT_ONCE: Dictionary[String, int] = {"Hall of oaths": 2}
## O respiro entre a queda das últimas e o despertar das seguintes.
const BREATH_SECONDS: float = 1.4

var title: String = ""
var prey: Node3D
## (x, z) do mundo -> altura do piso.
var ground: Callable
## (de onde, até onde) -> o próximo ponto do caminho (KeepHalls.way_at).
var path: Callable

var _band: Array[Creature] = []
var _unborn: Array = []
var _left: int = 0
var _born: int = 0
var _breath: float = 0.0


static func of_room(room_title: String) -> HallGuards:
	var guards: HallGuards = HallGuards.new()

	guards.name = "Guards"
	guards.title = room_title
	guards.set_process(false)

	return guards


## Um corpo por quadro: montar um custa de 5 a 13 ms. Depois, a vez de cada uma.
func _process(delta: float) -> void:
	if not _unborn.is_empty():
		_raise_one(_unborn.pop_front())
	elif _band.any(_is_waiting):
		_keep_turns(delta)
	else:
		set_process(false)


## Todas de volta aos postos, as mortas também.
func call_up(fallen: Dictionary = {}) -> void:
	dismiss()
	for listed: Array in HallsDressing.guards_of(title):
		if not fallen.has(_post_key(listed)):
			_unborn.append(listed)
	_left = _unborn.size()
	set_process(true)


func dismiss() -> void:
	for guard in _band.filter(is_instance_valid):
		guard.queue_free()

	_band.clear()
	_unborn = []
	_left = 0
	_born = 0
	_breath = BREATH_SECONDS
	set_process(false)


## Quantas ainda não caíram.
func left() -> int:
	return _left


func band() -> Array[Creature]:
	return _band


## Quem saiu do jogo sem cair (um corpo apagado por fora) não pode deixar o salão trancado.
func settle() -> void:
	if _left > 0 and _unborn.is_empty() and not _band.any(is_instance_valid):
		_band.clear()
		_left = 0
		fell.emit()


## Acordadas ou prontas para acordar há alguma? As que esperam ficam; senão, o respiro e as
## seguintes, que vêm por si.
func _keep_turns(delta: float) -> void:
	# A que o herói golpeou antes da hora não espera mais.
	for guard in _band.filter(_is_waiting):
		if guard.mood() != Creature.Mood.WANDER:
			guard.tactics.is_waiting = false

	if PlayerCombat.is_fallen(prey) or _band.any(_is_up):
		_breath = BREATH_SECONDS

		return

	_breath -= delta

	if _breath > 0.0:
		return

	for guard: Creature in _band.filter(_is_waiting).slice(0, AT_ONCE[title]):
		guard.tactics.is_waiting = false
		CreatureRoam.notice(guard)


static func _is_waiting(guard: Variant) -> bool:
	return is_instance_valid(guard) and guard.tactics.is_waiting


static func _is_up(guard: Variant) -> bool:
	return is_instance_valid(guard) and not guard.tactics.is_waiting


## listed: uma linha de HallsDressing.GUARDS.
func _raise_one(listed: Array) -> void:
	var guard: Creature = Creature.new()
	var role: String = listed[1]
	var post: Rect2 = _in_world(HallsDressing.post_of(title, role))
	var spot: Vector2 = listed[3]

	guard.species = Creature.Species.LIVING_ARMOR
	guard.prey = prey
	guard.ground = ground
	guard.pen = post
	guard.position = Vector3(spot.x, HallsGround.height_at(spot.x, spot.y), spot.y)
	guard.rotation.y = deg_to_rad(listed[4])
	guard.is_archer = role == ArmorTactics.ARCHER
	guard.tactics = ArmorTactics.of_role(role, listed[2])
	guard.tactics.far_sight = listed[5]
	if listed[2] == "kneel":
		guard.tactics.presence = ArmorTactics.KNEEL_PRESENCE
	guard.tactics.rank = ArmorRank.of(GRADE_BY_ROOM[title])
	guard.tactics.is_waiting = _born >= AT_ONCE.get(title, _born + 1)
	_born += 1

	if HallsDressing.STOREY_BY_ROOM.has(title):
		guard.tactics.storey = HallsDressing.STOREY_BY_ROOM[title]
		guard.tactics.post = ArmorPost.of(path, post, _in_world(HallsDressing.post_of(title)))
		guard.tactics.post.reach = HallsDressing.REACH_BY_ROLE.get(role, 0.0)

	guard.group = _band
	guard.died.connect(_on_died.bind(_post_key(listed)))
	_band.append(guard)
	add_child(guard, true)


func _in_world(area: Rect2) -> Rect2:
	area.position += Vector2(global_position.x, global_position.z)

	return area


static func _post_key(listed: Array) -> String:
	return "%s/%s/%s" % [listed[0], listed[1], listed[3]]


func _on_died(guard: Creature, post: String) -> void:
	if not _band.has(guard):
		return
	_band.erase(guard)
	vacated.emit(post)
	_left -= 1

	if _left <= 0:
		fell.emit()
