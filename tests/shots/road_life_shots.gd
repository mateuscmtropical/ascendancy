extends "res://tests/shots/action_bench.gd"
## A vida das estradas no jogo de verdade. Argumentos (depois de --): --shot-out=<png> e
## --scenes=<peddlers,pilgrims,camp,wagon,drovers,patrol,courier,talk,ambush,wreck,toll,
## splinter,welcome,stand>: acha a hora e o lugar de cada cena
## pela conta do relógio, espera a gente andar um pouco e tira a foto.

## Parte do dia, olho e alvo de cada cena (direita, altura, frente; metros a partir do meio dela).
const VIEWS: Dictionary[String, Array] = {
	"peddlers": [0.2, Vector3(-3.4, 1.7, 5.2), Vector3(0.0, 1.0, -0.6)],
	"pilgrims": [0.44, Vector3(-3.0, 1.6, 4.6), Vector3(0.0, 1.1, -0.4)],
	"wagon": [0.2, Vector3(-4.6, 1.8, 5.6), Vector3(0.0, 0.9, 1.4)],
	"drovers": [0.42, Vector3(-3.6, 1.7, 4.4), Vector3(0.2, 0.9, -3.0)],
	"patrol": [0.75, Vector3(-2.8, 1.6, 4.4), Vector3(0.0, 1.1, -0.8)],
	"courier": [0.3, Vector3(-3.2, 1.5, 5.4), Vector3(0.0, 1.3, 0.0)],
	"talk": [0.4, Vector3(-2.6, 1.7, 5.4), Vector3(0.0, 1.6, 0.0)],
	"camp": [0.75, Vector3(-3.6, 1.9, 5.0), Vector3(0.0, 0.7, -0.8)],
	"ambush": [0.3, Vector3(-6.4, 2.4, 6.2), Vector3(0.0, 0.8, 0.0)],
	"wreck": [0.4, Vector3(-4.6, 2.1, 4.6), Vector3(0.0, 0.6, 0.0)],
	"toll": [0.35, Vector3(3.2, 2.0, -9.5), Vector3(-0.4, 1.2, 0.0)],
	"getaway": [0.35, Vector3(-6.2, 2.2, 8.4), Vector3(0.0, 1.0, 1.8)],
	"broken": [0.35, Vector3(-6.2, 2.2, 7.0), Vector3(0.0, 0.8, 1.2)],
	"splinter": [0.53, Vector3(-6.0, 2.0, 9.0), Vector3(0.0, 2.2, 0.0)],
	"welcome": [0.6, Vector3(-19.0, 2.2, 13.0), Vector3(-12.5, 1.7, 0.0)],
	"stand": [0.4, Vector3(-3.4, 2.1, 8.6), Vector3(0.0, 1.1, 1.0)],
}
const KINDS: Dictionary[String, RoadCalendar.Kind] = {
	"ambush": RoadCalendar.Kind.AMBUSH,
	"wreck": RoadCalendar.Kind.AMBUSH,
	"stand": RoadCalendar.Kind.AMBUSH,
	"toll": RoadCalendar.Kind.TOLL,
	"splinter": RoadCalendar.Kind.SPLINTER,
	"getaway": RoadCalendar.Kind.GETAWAY,
	"broken": RoadCalendar.Kind.GETAWAY,
}
const TRAVELLERS: Dictionary[String, RoadParty.Kind] = {
	"peddlers": RoadParty.Kind.PEDDLERS,
	"pilgrims": RoadParty.Kind.PILGRIMS,
	"wagon": RoadParty.Kind.CARTERS,
	"drovers": RoadParty.Kind.DROVERS,
	"patrol": RoadParty.Kind.PATROL,
	"courier": RoadParty.Kind.COURIER,
	"talk": RoadParty.Kind.PILGRIMS,
	"camp": RoadParty.Kind.PEDDLERS,
}
const LIVE_SECONDS: float = 6.0
const HERO_AWAY: float = 24.0
## A carroça roubada foge de quem ela vê: nestas cenas ele fica longe e atrás.
const UNSEEN: float = -60.0

var _life: RoadLife
var _sky: DayNightCycle
var _eye: Camera3D = Camera3D.new()


func _run_route() -> void:
	_life = (_hub.get_node("OpenWorld") as OpenWorld).road_life
	_sky = _hub.get_node("DayNight")
	# O jogo põe o herói na praça depois de começar: só então ele fica onde a cena o põe.
	await _wait_until_settled()
	add_child(_eye)
	_eye.fov = 62.0
	_eye.far = OpenWorld.CAMERA_FAR
	# Parado de vez: sem isto ele caía pelo chão que ainda não carregou e voltava para a praça.
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_player.hide()

	for layer in _hub.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()

	for scene in _arguments.get("--scenes", "").split(",", false):
		await _photograph(scene)


func _photograph(scene: String) -> void:
	var view: Array = VIEWS[scene]
	var stage: Transform3D = _stage_of(scene, view[0])

	_sky.time_scale = 0.0
	_put_hero(scene, stage)
	_life.barrow.settle()
	await _wait_until_settled()
	_put_hero(scene, stage)
	_sky.time_scale = 1.0
	await get_tree().create_timer(LIVE_SECONDS).timeout

	if TRAVELLERS.has(scene) and scene != "camp":
		stage = await _company_stage(scene, stage.origin)

	if scene in ["getaway", "broken"]:
		stage = await _getaway_stage(scene == "broken")

	_eye.look_at_from_position(_over(stage, view[1]), _over(stage, view[2]))
	_eye.make_current()

	for _frame in 4:
		await RenderingServer.frame_post_draw

	get_viewport().get_texture().get_image().save_png(
		"%s_%s.png" % [_arguments["--shot-out"].trim_suffix(".png"), scene]
	)
	print(
		(
			"SHOT %s em %s, herói em %s"
			% [scene, stage.origin.round(), _player.global_position.round()]
		)
	)


func _put_hero(scene: String, stage: Transform3D) -> void:
	_player.global_position = (
		stage * Vector3(0.0, 0.0, UNSEEN if scene in ["getaway", "broken"] else HERO_AWAY)
	)


## Acerta o relógio e diz onde a cena é e para onde fica a frente dela.
func _stage_of(scene: String, share: float) -> Transform3D:
	var day: float = _sky.cycle_seconds()

	if scene == "welcome":
		return _welcome_stage(day)

	if KINDS.has(scene):
		return _meeting_stage(scene, share, day)

	for walk in _life.walks:
		var clock: float = share * day
		var travelled: float = walk.travelled_at(clock, day)
		var camp: Vector3 = _life.ground.beside_road(walk.line, travelled, RoadCompany.CAMP_RADIUS)

		if walk.kind != TRAVELLERS[scene]:
			continue

		if scene == "camp" and camp == Vector3.INF:
			continue

		_set_clock(clock)

		if scene == "camp":
			var fire: Vector2 = Vector2(camp.x, camp.y)

			return _facing(fire, walk.line.point_at(camp.z) - fire)

		return _facing(
			walk.line.point_at(travelled), walk.line.heading_at(travelled) * walk.way_at(clock, day)
		)

	return Transform3D.IDENTITY


func _meeting_stage(scene: String, share: float, day: float) -> Transform3D:
	for stretch in _life.calendar.stretch_count():
		for number in 6:
			var clock: float = (number + share) * day
			var shift: int = (
				_life.calendar.shift_of(stretch, clock) - (1 if scene == "wreck" else 0)
			)
			var met: RoadCalendar.Meeting = _life.calendar.meeting(stretch, shift)

			if met == null or met.kind != KINDS[scene]:
				continue

			_set_clock(clock)

			if _life.barrow.whereabouts().distance_to(met.spot) < 300.0:
				continue

			if scene == "stand":
				_life.calendar.outcomes[met.id()] = RoadCalendar.SAVED

				return _stand_stage(clock)

			return _facing(met.spot, met.line.heading_at(met.travelled))

	return Transform3D.IDENTITY


## A carroça roubada onde ela já vai; com is_broken, um instante depois de perder a roda.
func _getaway_stage(is_broken: bool) -> Transform3D:
	var getaway: RoadGetaway

	for meeting in _life.meetings():
		getaway = meeting as RoadGetaway if meeting is RoadGetaway else getaway

	if is_broken:
		getaway.wheels[1].health = 0.0
		getaway.wheels[1].broke.emit(getaway.wheels[1])
		await get_tree().create_timer(0.9).timeout

	return _facing(getaway.met.spot, getaway._forward())


func _stand_stage(clock: float) -> Transform3D:
	var stand: RoadStand = _life.get_node("Stands")
	var halt: int = stand.halts_open(clock).keys()[0]
	var road: BarrowRoad = _life.barrow.road
	var middle: Vector2 = road.point_at(road.halts[halt]["travelled"] + RoadStand.ALONG)

	return _facing(stand.spot_of(halt), middle - stand.spot_of(halt))


## A primeira chegada de noite a uma parada.
func _welcome_stage(day: float) -> Transform3D:
	var road: BarrowRoad = _life.barrow.road

	for number in 40:
		var clock: float = number * day * 0.25

		for halt in road.halts.size():
			var arrival: float = clock + _life.barrow.timetable.seconds_until(halt, clock)
			var share: float = fposmod(arrival / day, 1.0)
			var travelled: float = road.halts[halt]["travelled"]

			if share > 0.53 and share < 0.9:
				_set_clock(arrival - LIVE_SECONDS - 2.0)

				return _facing(road.point_at(travelled), road.heading_at(travelled))

	return Transform3D.IDENTITY


## O grupo onde ele já vai; em "talk", parado e contando o que sabe.
func _company_stage(scene: String, spot: Vector3) -> Transform3D:
	var company: RoadCompany = _nearest_company(spot, TRAVELLERS[scene])
	var leader: RoadWalker = company.people()[0]
	var front: Vector3 = leader.global_basis.z

	if scene == "talk":
		_player.global_position = leader.global_position + front * 3.0
		company.talk.tell()
		await get_tree().create_timer(2.0).timeout

	return _facing(
		Vector2(leader.global_position.x, leader.global_position.z), Vector2(front.x, front.z)
	)


func _nearest_company(spot: Vector3, kind: RoadParty.Kind) -> RoadCompany:
	var near: Array[RoadCompany] = _life.companies().filter(
		func(company: RoadCompany) -> bool: return company.kind() == kind
	)

	near.sort_custom(
		func(one: RoadCompany, other: RoadCompany) -> bool:
			return (
				one.people()[0].global_position.distance_to(spot)
				< other.people()[0].global_position.distance_to(spot)
			)
	)

	return near[0]


func _facing(spot: Vector2, front: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(front.x, front.y)), _life.ground.at(spot))


func _over(stage: Transform3D, local: Vector3) -> Vector3:
	var spot: Vector3 = stage * Vector3(local.x, 0.0, local.z)

	spot.y = _life.ground.height.call(spot.x, spot.z) + local.y

	return spot


func _set_clock(clock: float) -> void:
	_sky.game_seconds = clock - _sky.start_time_of_day * _sky.cycle_seconds()
