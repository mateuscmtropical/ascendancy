class_name OldBarrow
extends Node3D
## Old Barrow, a colina que anda: um bicho do tamanho de um morro que dá a volta no sul do andar com
## uma feira amarrada nas costas. Chega à parada de casa, deita, a cauda vira rampa e o povo sobe;
## toca o sino, levanta e segue. Quem perdeu corre atrás e pula no cesto. Onde ela está sai só do
## relógio do céu (BarrowTimetable) e cada pata só do que ela andou (BarrowGait).
##
## Causa e efeito: a pata que pousa treme o chão e a câmera, levanta poeira e bate em quem estiver
## embaixo (bicho, cerca, herói); pancada nela não tira pedaço, mas ela arregala o olho e geme.

## Uma pata pousou aqui.
signal answered
signal stepped(sole: Vector3)

const ROAD_NAME: String = "Barrow Road"
## Mais longe que isto do jogador ela não é desenhada nem posta em pose.
const SIGHT: float = 3200.0
## Daqui para fora a pose muda FAR_GAP em FAR_GAP segundos: o que ela anda nesse tempo não se vê.
const CLOSE: float = 320.0
const FAR_GAP: float = 0.12
## Até aqui os passos tremem, batem e levantam poeira.
const FELT: float = 170.0
## Metade do comprimento em que mede a ladeira, e quanto dela o convés acompanha.
const HALF_BODY: float = 9.0
const SLOPE_SHARE: float = 0.6
const STEP_ENERGY: float = 45.0
const STEP_RADIUS: float = 2.4
const STEP_SHAKE: float = 26.0
const STEP_DUST: float = 3.2
const STEP_SOUND: AudioStream = preload("res://art/audio/land_dirt.tres")
const STEP_PITCH: float = 0.34
const GROAN: AudioStream = preload("res://art/audio/creatures/cow_moo.tres")
const GROAN_PITCH: float = 0.3
const GROAN_GAP_SECONDS: float = 6.0
const GROAN_MIN_ENERGY: float = 15.0
const ANSWER_FROM: float = 90.0
## A caixa em cima do casco que conta como "a bordo", no tronco.
const ABOARD: AABB = AABB(Vector3(-7.0, 8.6, -20.0), Vector3(14.0, 16.0, 32.0))

## Segundos desde o nascer do sol do primeiro dia.
var clock: Callable
## (x, z) -> chão do andar, também onde nada carregou.
var ground: Callable
var listener: Node3D
var road: BarrowRoad
var timetable: BarrowTimetable
var moment: BarrowTimetable.Moment
var body: BarrowBody = BarrowBody.new()
var basket: BarrowBasket = BarrowBasket.new()
var fair: BarrowFair = BarrowFair.new()
var raid: BarrowRaid = BarrowRaid.new()
var stowaway: BarrowStowaway = BarrowStowaway.new()
var rhyme: BarrowRhyme = BarrowRhyme.new()
var door: BarrowDoor = BarrowDoor.new(rhyme)
var ticks: BarrowTicks = BarrowTicks.new()

## Pata e passo -> a sola plantada, dos passos em curso.
var _planted: Dictionary[Vector2i, Transform3D] = {}
var _last_step: Dictionary[BarrowGait.Leg, float] = {}
var _groan_wait: float = 0.0
var _unposed: float = 0.0
var _is_shown: bool = true


func _init(trails: WildsTrails, day_seconds: float) -> void:
	name = "OldBarrow"
	process_physics_priority = -10
	road = BarrowRoad.new(trails.points_of(ROAD_NAME), trails.halts)
	timetable = BarrowTimetable.new(road.length, road.halts, day_seconds)
	body.stride = BarrowGait.stride_for(road.length)
	add_child(body)
	add_child(basket)
	add_child(raid)
	body.hull.add_child(BarrowFair.tree())
	body.hull.add_child(BarrowGreens.new())
	body.hull.add_child(fair)
	body.hull.add_child(door)
	body.hull.add_child(stowaway)
	fair.harden(body.hull)
	body.hull.struck.connect(feel_blow)
	raid.hull = body.hull
	raid.fair = fair


func _ready() -> void:
	raid.prey = listener
	add_child(BarrowHalts.new(self))
	add_child(rhyme)
	ticks.hull = body.hull
	ticks.head = body.head()
	ticks.prey = listener
	ticks.ground = ground
	add_child(ticks)
	settle()


func _physics_process(delta: float) -> void:
	moment = timetable.moment_at(clock.call())
	_groan_wait = maxf(_groan_wait - delta, 0.0)
	_unposed += delta
	var away: float = _away()

	_show(away < SIGHT)

	if _is_shown and (away < CLOSE or _unposed >= FAR_GAP):
		_move(_unposed)
		_unposed = 0.0


## As placas das paradas ficam: é longe dela que se quer saber quando ela vem. Fora de vista ela
## também sai da física: o casco e as patas não ficam parados na estrada, invisíveis.
func _show(is_in_sight: bool) -> void:
	if is_in_sight == _is_shown:
		return

	_is_shown = is_in_sight

	for part: Node3D in [body, basket, raid]:
		part.visible = is_in_sight
		part.process_mode = (
			Node.PROCESS_MODE_INHERIT if is_in_sight else Node.PROCESS_MODE_DISABLED
		)


## Põe tudo em pose neste instante, sem esperar a física (nascimento, testes, prints).
func settle() -> void:
	moment = timetable.moment_at(clock.call())
	_move(0.0)


func is_aboard(at: Vector3) -> bool:
	return (
		ABOARD.has_point(body.hull.global_transform.affine_inverse() * at) or basket.is_inside(at)
	)


## Onde ela está agora, no chão (o mapa e os marcos).
func whereabouts() -> Vector2:
	return road.point_at(timetable.moment_at(clock.call()).travelled)


func _move(delta: float) -> void:
	var pace: float = moment.speed / timetable.walk_speed
	var here: Vector3 = listener.global_position if listener != null else Vector3.INF
	var foot: Vector3
	var night: bool = _is_night()

	body.pose(_stand_at(moment.travelled), moment, pace, _sole_at)
	body.live(delta, moment, here, night)
	door.is_asleep = moment.halt >= 0 and moment.sit >= 1.0 and night
	foot = body.hull.global_transform * BarrowBasket.TOP
	basket.follow(
		delta,
		body.hull.global_transform,
		ground.call(foot.x, foot.z),
		here,
		listener != null and is_aboard(here) and not basket.is_inside(here)
	)

	if delta > 0.0:
		_make_room(delta)
		_feel_steps(pace)
		# _make_room pode ter deslocado o cavaleiro. Consulte de novo após o passo.
		var away: float = _away()

		fair.follow(delta, away, moment)
		ticks.follow(moment, away)
		stowaway.follow(night, int(clock.call() / timetable.day_seconds))
		stowaway.visible = fair.visible
		raid.follow(delta, moment, pace, night, listener != null and is_aboard(here))


## Tira o herói de baixo da barriga que desce e do caminho das patas no ar.
func _make_room(delta: float) -> void:
	var hero: CharacterBody3D = listener as CharacterBody3D

	if hero == null or _away() > FELT:
		return

	BarrowRoom.leave_belly(hero, body.hull.global_transform, moment.sit, delta)

	for leg: BarrowGait.Leg in BarrowGait.HIPS:
		if BarrowGait.step_at(leg, moment.travelled, body.stride).y > 0.0:
			BarrowRoom.leave_foot(hero, body.soles[leg], body.hull.global_basis.z)


## O tronco no nível do chão, com o rumo e parte da ladeira da estrada.
func _stand_at(travelled: float) -> Transform3D:
	var front: Vector2 = road.point_at(travelled + HALF_BODY)
	var rear: Vector2 = road.point_at(travelled - HALF_BODY)
	var high: float = ground.call(front.x, front.y)
	var low: float = ground.call(rear.x, rear.y)
	var way: Vector3 = Vector3(front.x - rear.x, (high - low) * SLOPE_SHARE, front.y - rear.y)
	var middle: Vector2 = (front + rear) * 0.5

	return Transform3D(
		Basis.looking_at(way, Vector3.UP, true), Vector3(middle.x, (high + low) * 0.5, middle.y)
	)


## A sola da pata no pouso step: o ponto da estrada, a meia largura para o lado dela.
func _sole_at(leg: BarrowGait.Leg, step: float) -> Transform3D:
	var key: Vector2i = Vector2i(leg, int(step))
	var travelled: float
	var heading: Vector2
	var spot: Vector2

	if _planted.has(key):
		return _planted[key]

	if _planted.size() > 24:
		_planted.clear()

	travelled = BarrowGait.plant_at(leg, step, body.stride)
	heading = road.heading_at(travelled, HALF_BODY)
	# +x do tronco é a esquerda de quem anda: (z, -x) do rumo no plano.
	spot = road.point_at(travelled) + Vector2(heading.y, -heading.x) * BarrowGait.HIPS[leg].x
	_planted[key] = Transform3D(
		Basis.looking_at(Vector3(heading.x, 0.0, heading.y), Vector3.UP, true),
		Vector3(spot.x, ground.call(spot.x, spot.y), spot.y)
	)

	return _planted[key]


func _feel_steps(pace: float) -> void:
	for leg: BarrowGait.Leg in BarrowGait.HIPS:
		var step: float = BarrowGait.step_at(leg, moment.travelled, body.stride).x
		var has_landed: bool = _last_step.get(leg, step) != step

		_last_step[leg] = step

		if has_landed and pace > 0.05 and _away() < FELT:
			_stamp(body.soles[leg], pace)


## Energia do tremor de câmera em cada pisada: desligado a bordo (o balanço do casco já dá o passo).
func step_shake_energy(pace: float) -> float:
	if listener != null and is_aboard(listener.global_position):
		return 0.0

	return STEP_SHAKE * pace


func _stamp(sole: Vector3, pace: float) -> void:
	var thud: AudioStreamPlayer3D = Destruction.play_sound_at(
		STEP_SOUND, sole, STEP_ENERGY * 3.0, self
	)
	var shake_energy: float = step_shake_energy(pace)

	thud.pitch_scale = STEP_PITCH
	thud.unit_size = 22.0
	FallDust.burst(self, sole, STEP_DUST * pace)
	if shake_energy > 0.0:
		Destruction.shake_cameras(sole, shake_energy, self)
	Destruction.strike(
		Impact.new(sole + Vector3.UP * 0.5, Vector3.DOWN, STEP_RADIUS, STEP_ENERGY * pace), self
	)
	stepped.emit(sole)


## A pancada que o casco levou (BarrowHide).
func feel_blow(energy: float) -> void:
	var groan: AudioStreamPlayer3D

	if energy < GROAN_MIN_ENERGY or _groan_wait > 0.0:
		return

	_groan_wait = GROAN_GAP_SECONDS
	body.startle()
	groan = Destruction.play_sound_at(GROAN, body.head().global_position, STEP_ENERGY * 2.0, self)
	groan.pitch_scale = GROAN_PITCH
	groan.unit_size = 30.0


## De noite ela responde ao elo tocado no Grande Lago (LinkClimb); ao chamado da companheira
## (LakeSleeper, is_kin), a qualquer hora. De tão longe não se ouviria: o
## som sai do lado em que ela está, perto o bastante do jogador.
func answer(is_kin: bool = false) -> void:
	var toward: Vector3
	var call: AudioStreamPlayer3D

	if listener == null or not (is_kin or _is_night()):
		return

	toward = body.head().global_position - listener.global_position
	call = Destruction.play_sound_at(
		GROAN, listener.global_position + toward.limit_length(ANSWER_FROM), STEP_ENERGY * 2.0, self
	)
	call.pitch_scale = GROAN_PITCH
	call.unit_size = 45.0
	answered.emit()


func _away() -> float:
	if listener == null:
		return 0.0

	var here: Vector2 = road.point_at(moment.travelled)
	var hero: Vector3 = listener.global_position

	return here.distance_to(Vector2(hero.x, hero.z))


func _is_night() -> bool:
	return not SkyClock.is_daytime(fposmod(clock.call() / timetable.day_seconds, 1.0))
