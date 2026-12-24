class_name AnchorGuard
extends Node3D
## A guarda de Anchorfoot, a última antes do chefe do andar: duas lanças no arco da muralha, duas à
## entrada da rua, debaixo do elo caído, uma ronda de dois rua acima e rua abaixo e o sargento na
## praça. Fica de noite também, quando o povo recolhe (AnchorFolk). Só existe perto do jogador e
## entra um por quadro, como a guarnição dos postos (PostGarrison). Lugares em metros à direita e à
## frente do portão: números do Claude.

const WAKE_DISTANCE: float = 230.0
const SLEEP_DISTANCE: float = 260.0
const LOOK_SECONDS: float = 0.5
## Sentinelas de lança: metros do meio da rua para a direita, e à frente. Olham para quem sobe.
const SENTRIES: Array[Vector2] = [
	Vector2(-6.6, 3.4), Vector2(6.6, 3.4), Vector2(-4.7, 158.0), Vector2(4.7, 158.0)
]
const SERGEANT: Vector2 = Vector2(-5.2, 13.0)
## A ronda: de onde a onde na rua, de quanto em quanto se marca o caminho, e o lado de cada um.
const BEAT: Vector2 = Vector2(9.0, 150.0)
const BEAT_STEP: float = 7.0
const BEAT_ASIDE: Array[float] = [1.4, 2.7]
const BEHIND: float = 1.6

var _place: Anchorfoot
var _listener: Node3D
var _kit: Array[Resource] = []
var _recruits: Array[Callable] = []
var _is_awake: bool = false


func _init(place: Anchorfoot, listener: Node3D) -> void:
	name = "AnchorGuard"
	# Os soldados andam em coordenadas do mundo; o povoado é girado.
	top_level = true
	_place = place
	_listener = listener


func _ready() -> void:
	var clock: Timer = Timer.new()

	_kit = PostSoldier.kit()
	set_process(false)
	clock.wait_time = LOOK_SECONDS
	clock.autostart = true
	clock.timeout.connect(look_around)
	add_child(clock)


func _process(_delta: float) -> void:
	(_recruits.pop_front() as Callable).call()
	set_process(not _recruits.is_empty())


func look_around() -> void:
	var away: float = _listener.global_position.distance_to(AnchorGround.frame().origin)

	if _is_awake and away > SLEEP_DISTANCE:
		_is_awake = false
		_recruits.clear()
		set_process(false)
		members().map(func(soldier: Node) -> void: soldier.queue_free())
	elif not _is_awake and away < WAKE_DISTANCE:
		_is_awake = true
		_muster()
		set_process(true)


## Quem está de pé agora (testes).
func members() -> Array[Node]:
	return get_children().filter(func(one: Node) -> bool: return one is PostSoldier)


## O caminho da ronda no mundo, do portão à entrada da rua e de volta pelo mesmo lado.
static func beat_of(aside: float) -> PackedVector2Array:
	var there: PackedVector2Array = PackedVector2Array()
	var front: float = BEAT.x

	while front <= BEAT.y:
		there.append(_on_road(aside, front))
		front += BEAT_STEP

	var back: PackedVector2Array = there.slice(1, -1)

	back.reverse()
	there.append_array(back)

	return there


func _muster() -> void:
	for spot in SENTRIES:
		_recruits.append(_stand.bind(spot, PostSoldier.Arm.SPEAR, &""))

	_recruits.append(_stand.bind(SERGEANT, PostSoldier.Arm.SHEATHED_SWORD, &"ual2/Idle_FoldArms"))

	for index in BEAT_ASIDE.size():
		_recruits.append(_march.bind(index))


func _stand(spot: Vector2, arm: PostSoldier.Arm, gesture: StringName) -> void:
	var soldier: PostSoldier = _new_soldier(_on_road(spot.x, spot.y), _on_road(spot.x, spot.y + 1))

	soldier.arm = arm

	if not gesture.is_empty():
		soldier.idle_animation = gesture
		soldier.has_helmet = false

	add_child(soldier)


## Os dois começam juntos, um atrás do outro, e só param nas pontas.
func _march(index: int) -> void:
	var beat: PackedVector2Array = beat_of(BEAT_ASIDE[index])
	var way: Vector2 = (beat[1] - beat[0]).normalized()
	var soldier: PostSoldier = _new_soldier(beat[0] - way * BEHIND * index, beat[1])

	soldier.beat = beat
	soldier.stops = PackedInt32Array([0, beat.size() / 2])
	add_child(soldier)


func _new_soldier(here: Vector2, toward: Vector2) -> PostSoldier:
	var soldier: PostSoldier = PostSoldier.new_soldier()
	var number: int = members().size()

	soldier.name = "Guard%d" % number
	soldier.sex = "female" if number % 3 == 1 else "male"
	soldier.hair_color = PlaceCrew.HAIR_COLORS[number % PlaceCrew.HAIR_COLORS.size()]
	soldier.animation_offset_seconds = number * 0.7
	soldier.ground = _place.ground
	soldier.gives_way_to = _listener
	soldier.position = Vector3(here.x, float(_place.ground.call(here.x, here.y)), here.y)
	soldier.rotation.y = atan2(toward.x - here.x, toward.y - here.y)

	return soldier


## Um ponto do mundo a `aside` metros do meio da rua, `front` metros à frente do portão.
static func _on_road(aside: float, front: float) -> Vector2:
	var flat: Vector3 = (
		AnchorGround.frame() * Vector3(AnchorGround.road_at(front).x + aside, 0.0, front)
	)

	return Vector2(flat.x, flat.z)
