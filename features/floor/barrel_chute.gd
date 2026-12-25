class_name BarrelChute
extends ErrandPost
## A rampa dos barris da torre dos contrabandistas: com o herói na subida, um bandido no alto
## chuta barris que descem rolando por ela (RollingBarrel), cada um por uma faixa: dois
## espaçados e depois dois quase juntos. Desvia-se de lado, pula-se ou quebra-se com um golpe.
## Para quando o herói chega no bandido, ou o acerta de longe; morto ele, outro do bando toma o
## lugar. Referência: as ladeiras com quem rola barris e pedras do Dark Souls e do Donkey Kong.
## Números do Claude.

signal sent(barrel: RollingBarrel)

const PUSHER: Creature.Species = Creature.Species.BANDIT
const GESTURE: StringName = &"arts/Kick_Front"
const HIT_SECONDS: float = 0.36
## O tempo até o chute seguinte, em roda: a dupla no fim fecha duas faixas das três.
const RHYTHM: Array[float] = [2.2, 2.2, 0.95]
const FIRST_SECONDS: float = 0.5
## Quanto o barril seguinte leva para rolar da pilha até o pé dele.
const LOAD_SECONDS: float = 0.4
## O lado de cada faixa, em metros do meio da rampa.
const LANES: Array[float] = [-1.4, 0.0, 1.4]
## O herói mais perto que isto do bandido: ele larga os barris e luta.
const CLOSE: float = 4.5
## Até onde do meio da rampa, para o lado e em altura, o herói ainda está nela.
const RAMP_REACH: float = 4.0
const RAMP_HEIGHT: float = 2.5
## Quanto a curva da rampa arredonda cada ponto dela.
const ROUNDING: float = 6.0
const PIECE: String = "barrel_loose"
const STAVE: String = "barrel_stave"

## O meio da rampa, de cima para baixo, em (x, 0, z) do mundo.
var line: Curve3D = Curve3D.new()

var _kit: DungeonKit
var _pile: Vector3
var _next: MeshInstance3D = MeshInstance3D.new()
var _wait: float = FIRST_SECONDS
var _is_kicking: bool = false
var _count: int = 0
var _lane: int = 1


## row (a planta, em metros dela): stand, area, pile (de onde os barris saem) e line (a rampa).
static func make(kit: DungeonKit, row: Dictionary, floor_at: Callable) -> BarrelChute:
	var chute: BarrelChute = BarrelChute.new()

	chute.name = "BarrelChute"
	chute.ground = floor_at
	chute.hush_seconds = 6.0
	chute._kit = kit
	chute._row = row

	return chute


func _ready() -> void:
	super()
	_draw_line(_row["line"])
	_pile = _on_floor(_flat_corner() + _row["pile"])
	global_position = _on_floor(_flat_corner() + _row["line"][0])
	_next.mesh = _kit.mesh_of(PIECE)
	add_child(_next)
	_load(1.0)


## Os barris que rolam somem, e um espera no alto.
func restore() -> void:
	super()
	_load(1.0)

	for barrel in find_children("*", "RollingBarrel", true, false):
		barrel.queue_free()


## O herói está na rampa, longe do bandido.
func _is_wanted() -> bool:
	var spot: Vector3 = prey.global_position * Vector3(1, 0, 1)
	var middle: Vector3 = line.get_closest_point(spot)
	var rise: float = prey.global_position.y - _on_floor(Vector2(middle.x, middle.z)).y

	return (
		spot.distance_to(middle) <= RAMP_REACH
		and absf(rise) <= RAMP_HEIGHT
		and prey.global_position.distance_to(stand) > CLOSE
	)


func _can_go(bandit: Creature) -> bool:
	return (
		bandit.species == PUSHER
		and bandit.mood() != Creature.Mood.FLEE
		and bandit.global_position.distance_to(prey.global_position) > CLOSE
	)


func _is_over() -> bool:
	return super() or not _is_wanted()


func _send(bandit: Creature) -> void:
	_wait = FIRST_SECONDS
	_is_kicking = false
	_count = 0
	super(bandit)


func _work(delta: float) -> void:
	worker._face(worker._flat(global_position - worker.global_position), delta)
	_wait -= delta

	if _is_kicking:
		if _wait <= 0.0:
			_kick()

		return

	_load(1.0 - (_wait - HIT_SECONDS) / LOAD_SECONDS)

	if _wait <= HIT_SECONDS:
		_is_kicking = true
		_load(1.0)
		worker._body._play_once(GESTURE)


func _kick() -> void:
	var barrel: RollingBarrel = RollingBarrel.new()

	# Nunca a mesma faixa duas vezes seguidas.
	_lane = (_lane + randi_range(1, LANES.size() - 1)) % LANES.size()
	barrel.line = line
	barrel.lane = LANES[_lane]
	barrel.ground = ground
	barrel.prey = prey
	barrel.author = worker
	barrel.mesh = _kit.mesh_of(PIECE)
	barrel.stave = _kit.mesh_of(STAVE)
	add_child(barrel)
	Destruction.play_sound_at(Destruction.HIT_WOOD, global_position, 60.0, self)
	_is_kicking = false
	_wait = RHYTHM[_count % RHYTHM.size()]
	_count += 1
	_load(0.0)
	sent.emit(barrel)


## share: do caminho da pilha ao pé do bandido que o barril seguinte já rolou.
func _load(share: float) -> void:
	var from: Vector3 = _pile - global_position
	var part: float = clampf(share, 0.0, 1.0)

	_next.visible = part > 0.0
	_next.position = from.lerp(Vector3.ZERO, smoothstep(0.0, 1.0, part))
	_next.position.y += RollingBarrel.RADIUS
	_next.basis = RollingBarrel.turned(-from, from.length() * (part - 1.0))


func _draw_line(points: Array) -> void:
	for index in points.size():
		var before: Vector2 = points[maxi(index - 1, 0)]
		var after: Vector2 = points[mini(index + 1, points.size() - 1)]
		var spot: Vector2 = points[index] + _flat_corner()
		var pull: Vector3 = Vector3(after.x - before.x, 0.0, after.y - before.y) / ROUNDING

		line.add_point(Vector3(spot.x, 0.0, spot.y), -pull, pull)
