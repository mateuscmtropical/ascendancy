class_name PlaceCrew
extends Node3D
## A gente de um tipo de lugar do andar (guarnição do posto, povo da vila): só existe perto do
## jogador e entra um por quadro, porque todos juntos travavam o jogo na chegada. Quem herda diz
## quem são (_muster). Distâncias: números do Claude.

const WAKE_DISTANCE: float = 130.0
const SLEEP_DISTANCE: float = 155.0
const LOOK_SECONDS: float = 0.4
const HAIR_COLORS: Array[Color] = [
	Color("4a3426"), Color("2b1d14"), Color("7a5230"), Color("8c8378")
]

var places: Array[WildsPlace] = []
var listener: Node3D
## Altura do chão em (x, z); NAN onde o chão não carregou.
var ground: Callable

## Lugar -> o nó com a gente dele, só dos acordados.
var _crews: Dictionary[int, Node3D] = {}
## Quem falta entrar no lugar acordado por último. Os lugares do mesmo tipo ficam a quilômetros um
## do outro, e look_around esvazia os de longe antes de acordar o de perto: nunca há dois
## acordando juntos.
var _recruits: Array[Callable] = []


func _ready() -> void:
	var clock: Timer = Timer.new()
	var offset: float = float(absi(hash(name)) % 35) * 0.01

	set_process(false)
	clock.wait_time = LOOK_SECONDS + offset
	clock.one_shot = true
	clock.autostart = true
	clock.timeout.connect(_on_clock_tick.bind(clock))
	add_child(clock)


func _on_clock_tick(clock: Timer) -> void:
	if clock.one_shot:
		clock.one_shot = false
		clock.wait_time = LOOK_SECONDS
		clock.start()

	look_around()


func _process(_delta: float) -> void:
	(_recruits.pop_front() as Callable).call()
	set_process(not _recruits.is_empty())


static func places_of(kind: WildsPlace.Kind, places_in: Array[WildsPlace]) -> Array[WildsPlace]:
	return places_in.filter(func(place: WildsPlace) -> bool: return place.kind == kind)


## Acorda a gente do lugar de que o jogador chegou perto e desfaz a de que ele se afastou.
func look_around() -> void:
	for place in places:
		if _crews.has(place.id) and _away_from(place) > SLEEP_DISTANCE:
			_crews[place.id].queue_free()
			_crews.erase(place.id)
			_recruits.clear()
			set_process(false)

	for place in places:
		if not _crews.has(place.id) and _away_from(place) < WAKE_DISTANCE:
			_wake(place)


## Quem está de pé agora (testes).
func members() -> Array[Node]:
	return find_children("*", "BeatWalker", true, false)


func _away_from(place: WildsPlace) -> float:
	return place.distance_to_core(listener.global_position.x, listener.global_position.z)


func _wake(place: WildsPlace) -> void:
	var crew: Node3D = Node3D.new()

	crew.name = "Crew%d" % place.id
	add_child(crew)
	_crews[place.id] = crew
	_muster(place, crew)
	set_process(not _recruits.is_empty())


## Põe em _recruits quem vive no lugar; cada um entra em crew no seu quadro.
func _muster(_place: WildsPlace, _crew: Node3D) -> void:
	pass


## Põe walker em crew, no ponto (x, z) do mundo here, virado para facing, a lift metros do chão.
func _enlist(
	crew: Node3D,
	walker: BeatWalker,
	place: WildsPlace,
	here: Vector2,
	facing: Vector2,
	lift: float = 0.0
) -> BeatWalker:
	var number: int = crew.get_child_count()
	var height: float = ground.call(here.x, here.y)

	walker.name = "%s%d" % [walker.get_script().get_global_name(), number]
	walker.hair_color = HAIR_COLORS[number % HAIR_COLORS.size()]
	walker.animation_offset_seconds = number * 0.7
	walker.ground = ground
	walker.gives_way_to = listener
	walker.position = Vector3(
		here.x, lift + (place.floor_at(here.x, here.y) if is_nan(height) else height), here.y
	)
	walker.rotation.y = atan2(facing.x - here.x, facing.y - here.y)
	crew.add_child(walker)

	return walker
