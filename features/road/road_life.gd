class_name RoadLife
extends Node3D
## A vida das estradas do andar: os viajantes (RoadWalk, RoadCompany), os encontros de cada trecho
## (RoadCalendar, RoadMeeting), a carroça queimada de quem ninguém ajudou, a loja do carroceiro
## salvo na parada (RoadStand) e o povo que espera a Old Barrow (BarrowWelcome). Tudo é conta do
## relógio do mundo; só o que está perto do jogador existe. Distâncias: números do Claude.

const LOOK_SECONDS: float = 0.5
const COMPANY_WAKE: float = 150.0
const COMPANY_SLEEP: float = 185.0
const MEETING_WAKE: float = 160.0
## A lasca cai longe, para se ver a luz e ir atrás.
const SPLINTER_WAKE: float = 380.0
const MEETING_SLACK: float = 45.0
## Com a Old Barrow a menos disto do lugar, o encontro não acorda.
const BARROW_ROOM: float = 140.0

var ground: RoadGround = RoadGround.new()
var calendar: RoadCalendar
var walks: Array[RoadWalk] = []
var listener: Node3D
var day_seconds: float
var barrow: OldBarrow

var _companies: Dictionary[int, RoadCompany] = {}
## O grupo que está chegando (número do caminho, ou -1), um corpo por quadro: a 150 m ninguém se vê
## ainda, e três ou quatro corpos num quadro só travavam a corrida.
var _arriving: int = -1
var _newcomers: RoadCompany
var _meetings: Dictionary[String, RoadMeeting] = {}
var _wrecks: Dictionary[String, Node3D] = {}
var _look_left: float = 0.31
var _stands: RoadStand = RoadStand.new(self)


func _init(trails: WildsTrails, places: Array[WildsPlace], old_barrow: OldBarrow) -> void:
	var lines: Array[RoadLine] = RoadLine.all_of(trails)

	name = "RoadLife"
	barrow = old_barrow
	ground.trails = trails
	ground.places = places
	walks = RoadWalk.all_on(lines)
	calendar = RoadCalendar.new(lines, ground)


func _ready() -> void:
	add_to_group(Destruction.RESTORABLE_GROUP)
	RoadParty.get_ready()
	RoadLedger.load_into(calendar, barrow.clock.call(), day_seconds)
	add_child(BarrowWelcome.new(barrow, ground, listener))
	add_child(_stands)

	for beaten in calendar.tolls_beaten:
		# O caderno das missões entra na cena depois das estradas.
		_tell_the_quest.call_deferred()


## O jogo fechou: guarda a hora das estradas de quem já decidiu algo nelas.
func _exit_tree() -> void:
	if not calendar.outcomes.is_empty() and is_instance_valid(barrow):
		RoadLedger.save(calendar, barrow.clock.call())


func _process(delta: float) -> void:
	var clock: float = barrow.clock.call()

	_look_left -= delta

	if _look_left <= 0.0:
		_look_left = LOOK_SECONDS
		look_around(clock, false)

	if _newcomers != null and _newcomers.settle_one(clock):
		_welcome()

	for company: RoadCompany in _companies.values():
		company.follow(clock, delta)


## Acorda o que está perto do jogador e desfaz o que ficou longe. Os viajantes chegam na hora, ou
## (at_once falso) um grupo por vez, espalhado por quadros.
func look_around(clock: float, at_once: bool = true) -> void:
	var here: Vector2 = Vector2(listener.global_position.x, listener.global_position.z)

	if at_once and _newcomers != null:
		_newcomers.settle(clock)
		_welcome()

	for index in walks.size():
		_look_at_company(index, here, clock, at_once)

	for stretch in calendar.stretches_near(here, SPLINTER_WAKE):
		var shift: int = calendar.shift_of(stretch, clock)

		_look_at_meeting(calendar.meeting(stretch, shift), here)
		_look_at_wreck(calendar.meeting(stretch, shift - 1), here)

	for id: String in _meetings.keys():
		var meeting: RoadMeeting = _meetings[id]
		var is_over: bool = calendar.shift_of(meeting.met.stretch, clock) != meeting.met.shift
		var away: float = meeting.met.spot.distance_to(here)
		var reach: float = _wake_of(meeting.met) + MEETING_SLACK

		# O turno que vira não apaga a cena na frente do jogador.
		if away > (COMPANY_WAKE if is_over else reach) and not meeting.is_busy():
			meeting.queue_free()
			_meetings.erase(id)

	for id: String in _wrecks.keys():
		var spot: Vector3 = _wrecks[id].position

		if Vector2(spot.x, spot.z).distance_to(here) > MEETING_WAKE + MEETING_SLACK:
			_wrecks[id].queue_free()
			_wrecks.erase(id)


## "Restaurar mundo": as estradas esquecem o que o jogador fez, e os encontros recomeçam.
func restore() -> void:
	calendar.outcomes.clear()
	calendar.tolls_beaten = 0
	RoadLedger.save(calendar, barrow.clock.call())
	_stands.close_all()

	for id: String in _meetings:
		_meetings[id].queue_free()

	_meetings.clear()


func companies() -> Array[RoadCompany]:
	return _companies.values()


func meetings() -> Array[RoadMeeting]:
	return _meetings.values()


func is_awake(id: String) -> bool:
	return _meetings.has(id)


func wrecks() -> Array[Node3D]:
	return _wrecks.values()


func _look_at_company(index: int, here: Vector2, clock: float, at_once: bool) -> void:
	var walk: RoadWalk = walks[index]
	var away: float = walk.line.point_at(walk.travelled_at(clock, day_seconds)).distance_to(here)

	if _companies.has(index) and away > COMPANY_SLEEP:
		_companies[index].queue_free()
		_companies.erase(index)
	elif _companies.has(index) or away >= COMPANY_WAKE:
		return
	elif _newcomers == null:
		var company: RoadCompany = RoadCompany.new(walk)

		company.ground = ground
		company.day_seconds = day_seconds
		company.listener = listener
		company.barrow_at = barrow.whereabouts
		_arriving = index
		_newcomers = company
		add_child(company)

		if at_once:
			company.settle(clock)
			_welcome()


## O grupo que chegava está inteiro e passa a seguir a estrada.
func _welcome() -> void:
	_companies[_arriving] = _newcomers
	_newcomers = null
	_arriving = -1


func _wake_of(met: RoadCalendar.Meeting) -> float:
	return SPLINTER_WAKE if met.kind == RoadCalendar.Kind.SPLINTER else MEETING_WAKE


## Pedágio vencido conta para a missão do carreteiro (QuestCatalog.Quest.TOLL), pedida ou não.
func _keep(outcome: StringName) -> void:
	if outcome == RoadCalendar.BEATEN:
		calendar.tolls_beaten += 1
		_tell_the_quest()

	RoadLedger.save(calendar, barrow.clock.call())


func _tell_the_quest() -> void:
	if is_inside_tree():
		get_tree().call_group(QuestLog.GROUP, &"achieve", QuestCatalog.Quest.TOLL)


func _look_at_meeting(met: RoadCalendar.Meeting, here: Vector2) -> void:
	if met == null or _meetings.has(met.id()) or met.spot.distance_to(here) > _wake_of(met):
		return

	# O carroceiro salvo já foi para a parada (RoadStand).
	if met.kind == RoadCalendar.Kind.AMBUSH and calendar.outcome_of(met) == RoadCalendar.SAVED:
		return

	if met.kind == RoadCalendar.Kind.TOLL and calendar.are_tolls_broken():
		_leave_posts(met)

		return

	if barrow.whereabouts().distance_to(met.spot) < BARROW_ROOM:
		return

	var meeting: RoadMeeting = RoadMeeting.of(met)

	if met.kind in [RoadCalendar.Kind.AMBUSH, RoadCalendar.Kind.SPLINTER]:
		met.spot = ground.clear_spot(met.spot, RoadCalendar.NEEDED[met.kind])

	meeting.met = met
	meeting.calendar = calendar
	meeting.ground = ground
	meeting.listener = listener
	meeting.decided.connect(_keep)
	_meetings[met.id()] = meeting
	add_child(meeting)


## Os pedágios acabaram: dos que haveria sobram os dois mourões, sem a vara.
func _leave_posts(met: RoadCalendar.Meeting) -> void:
	if _wrecks.has(met.id()):
		return

	var way: Vector2 = met.line.heading_at(met.travelled)
	var posts: Node3D = RoadGoods.piece(
		"toll_posts", Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), ground.at(met.spot))
	)

	add_child(posts)
	_wrecks[met.id()] = posts


## Ninguém ajudou o carroceiro do turno que passou: sobrou a carroça queimada.
func _look_at_wreck(met: RoadCalendar.Meeting, here: Vector2) -> void:
	if (
		met == null
		or met.kind != RoadCalendar.Kind.AMBUSH
		or calendar.outcome_of(met) == RoadCalendar.SAVED
		or _wrecks.has(met.id())
		or _meetings.has(met.id())
		or met.spot.distance_to(here) > MEETING_WAKE
	):
		return

	var way: Vector2 = met.line.heading_at(met.travelled)
	var wreck: Node3D = RoadGoods.piece(
		"wagon_wreck", Transform3D(Basis(Vector3.UP, atan2(way.x, way.y)), ground.at(met.spot))
	)

	add_child(wreck)
	wreck.add_child(RoadGoods.solid(Vector3(2.0, 1.3, 3.5), Vector3(0.0, 0.65, 0.15)))
	_wrecks[met.id()] = wreck
	wreck.add_child(TroddenGround.new(Vector3.ZERO, RoadAmbush.TRODDEN))
