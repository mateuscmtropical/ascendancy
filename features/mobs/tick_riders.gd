class_name TickRiders
extends Node3D
## Shellticks agarrados a quem anda: na barriga da Old Barrow e no lombo do gado solto. Vão junto
## com o hospedeiro enquanto esperam (ShelltickTactics.HANG); quem passa por perto os derruba, e aí
## são bichos do chão como os outros. Os do gado já beberam: caem cheios, lentos, e estouram. Sem o
## hospedeiro, os que ainda esperavam somem com ele. Números do Claude.

signal cleared

const HERD: Array[Creature.Species] = [Creature.Species.COW, Creature.Species.PIG]
## Uma em cada tantas cabeças de gado solto tem um.
const ONE_IN: int = 5
## Onde ele fica no lombo (altura, para trás), em partes do comprimento do corpo (body_size), que
## num bicho de quatro patas está deitado: o lombo fica a pouco mais da metade dele.
const ON_THE_BACK: Vector2 = Vector2(0.545, 0.12)
## Para onde a pele do hospedeiro está virada, no tick: a barriga para baixo, o lombo para cima (um
## fio torto, que o giro de meia volta exata não tem eixo).
const UNDERSIDE: Vector3 = Vector3.DOWN
const TOPSIDE: Vector3 = Vector3(0.05, 1.0, 0.0)
## Barriga mais baixa que isto (ela deitou) os esconde.
const LOWEST: float = 1.6
## Soltos e longe assim do herói, somem.
const FORGOTTEN: float = 150.0

var host: Node3D
var prey: Node3D
var ground: Callable
var is_water: Callable

var _is_on_top: bool = false
var _ticks: Array[Creature] = []
var _seat_of: Dictionary[Creature, Vector3] = {}


## O gado solto do mato: às vezes um deles carrega um.
static func infest(cattle: Creature) -> void:
	if cattle.species not in HERD or cattle.pen.has_area() or randi() % ONE_IN > 0:
		return

	bother(cattle)


static func bother(cattle: Creature) -> TickRiders:
	var riders: TickRiders = TickRiders.new()
	var size: Vector2 = cattle.body_size()

	riders.host = cattle
	riders.prey = cattle.prey
	riders.ground = cattle.ground
	riders.is_water = cattle.is_water
	riders._is_on_top = true
	riders.top_level = true
	cattle.get_parent().add_child(riders)
	riders.seat(Vector3(0.0, size.y * ON_THE_BACK.x, -size.y * ON_THE_BACK.y))

	return riders


## Mais um, agarrado em spot (no espaço do hospedeiro).
func seat(spot: Vector3) -> Creature:
	var tick: Creature = Creature.new()
	var mind: ShelltickTactics = ArmorTactics.of_role(ShelltickTactics.ROLE) as ShelltickTactics

	mind.perch = 0.0
	mind.hold = TOPSIDE if _is_on_top else UNDERSIDE
	mind.blood = 1.0 if _is_on_top else 0.0
	tick.species = Creature.Species.SHELLTICK
	tick.tactics = mind
	tick.ground = ground
	tick.is_water = is_water
	tick.prey = prey
	tick.group = _ticks
	tick.position = host.global_transform * spot
	tick.died.connect(_lose)
	_ticks.append(tick)
	_seat_of[tick] = spot
	add_child(tick)
	_carry(tick)

	return tick


func ticks() -> Array[Creature]:
	return _ticks


func _physics_process(_delta: float) -> void:
	for tick in _ticks.duplicate():
		if (tick.tactics as ShelltickTactics).step == ShelltickTactics.Step.HANG:
			_carry(tick)
		elif prey != null and tick.global_position.distance_to(prey.global_position) > FORGOTTEN:
			_drop_out(tick)

	if _ticks.is_empty():
		queue_free()


## O pé dele fica no chão debaixo de onde está agarrado, como o do teto de uma caverna.
func _carry(tick: Creature) -> void:
	var mind: ShelltickTactics = tick.tactics as ShelltickTactics
	var at: Vector3
	var floor_height: float

	if not is_instance_valid(host) or (host is Creature and (host as Creature).vitals.is_dead()):
		_drop_out(tick)

		return

	at = host.global_transform * _seat_of[tick]
	floor_height = ground.call(at.x, at.z)

	if is_nan(floor_height):
		return

	tick.global_position = Vector3(at.x, floor_height, at.z)
	tick.global_rotation.y = host.global_rotation.y
	tick.home = tick.global_position
	mind.perch = at.y - floor_height
	tick.visible = _is_on_top or mind.perch > LOWEST


func _lose(tick: Creature) -> void:
	_ticks.erase(tick)

	if _ticks.is_empty():
		cleared.emit()


func _drop_out(tick: Creature) -> void:
	_ticks.erase(tick)
	tick.queue_free()
