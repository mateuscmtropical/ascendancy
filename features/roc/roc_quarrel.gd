class_name RocQuarrel
extends RefCounted
## A briga com a Tower Roc, para quem mexeu no ninho ou bateu nela. No ninho: bicada (recua a cabeça
## e desce) e rajada (abre as asas, dois golpes de vento de frente). Longe dela, ou depois de alguns
## golpes, sobe e mergulha: grita, o anel no chão mostra onde a pata vai bater, e ela sai de cima.
## Rolar para o lado livra dos três; depois da bicada e da patada ela fica aberta. Com pouca vida
## ela desiste e voa para a outra torre. Quem se afasta, ela deixa. Números do Claude.

enum Act { CHOOSE, PECK, BUFFET, CLIMB, SHRIEK, DIVE, REST }

const HEALTH: float = 900.0
const GIVES_UP: float = 0.3
const FORGETS: float = 95.0
## Bicada: [quando pega, dano, alcance, arco]; e quanto dura o clipe com a folga.
const PECK: Vector4 = Vector4(0.86, 34.0, 6.6, 60.0)
const PECK_SECONDS: float = 2.3
const GUST: Vector4 = Vector4(0.0, 14.0, 13.0, 100.0)
const GUSTS: Array[float] = [1.0, 1.7]
const BUFFET_SECONDS: float = 2.9
const GROUND_ACTS: int = 3
const RING: Vector2 = Vector2(38.0, 20.0)
const SHRIEK_SECONDS: float = 1.1
## A partir do anel fixo: quanto falta para a pata; o raio e o dano dela.
const DIVE_SECONDS: float = 1.15
const CLAWS: Vector2 = Vector2(3.4, 46.0)
const DIVES: int = 2
const REST_SECONDS: float = 2.2

var health: float = HEALTH
var act: Act = Act.CHOOSE

var _roc: TowerRoc
var _hero: PlayerController
var _clock: float = 0.0
var _acts: int = 0
var _dives: int = 0
var _from: Vector3
var _mark: Vector3


func _init(roc: TowerRoc, hero: PlayerController) -> void:
	_roc = roc
	_hero = hero


func start() -> void:
	if _roc.state == TowerRoc.State.QUARREL:
		return

	RocTrust.lose()
	health = HEALTH
	_acts = 0
	_dives = 0
	_roc.enter(TowerRoc.State.QUARREL)
	_go(Act.REST)
	_roc.play(&"Threat", 0.15)
	_roc.sound(&"cry", 0.4)


func hurt(damage: float) -> void:
	if _roc.state in [TowerRoc.State.LEAVE, TowerRoc.State.FLY, TowerRoc.State.LAND]:
		return

	start()
	health -= damage

	if act == Act.REST and _clock > 0.4:
		_roc.play(&"Hurt", 0.05)


func advance(delta: float) -> void:
	_clock += delta

	if PlayerCombat.is_fallen(_hero) or _far() > FORGETS:
		_make_peace(_roc.home)
	elif health < HEALTH * GIVES_UP and act in [Act.CHOOSE, Act.REST]:
		_make_peace((_roc.home + 1) % _roc.towers.size())
	else:
		_perform(delta)


func _perform(delta: float) -> void:
	match act:
		Act.CHOOSE:
			_choose(delta)
		Act.PECK:
			_peck(delta)
		Act.BUFFET:
			_buffet(delta)
		Act.CLIMB:
			_climb(delta)
		Act.SHRIEK:
			_shriek(delta)
		Act.DIVE:
			_dive(delta)
		Act.REST:
			_rest(delta)


func _choose(delta: float) -> void:
	var is_on_ground: bool = _roc.tower().has_on_top(_hero)

	_roc.face(_hero.global_position, delta * 1.6)

	if _clock < 0.35:
		return

	if not is_on_ground or _acts >= GROUND_ACTS:
		_go(Act.CLIMB)
		_roc.follow(_ring())
		_roc.play(&"TakeOff", 0.2, 1.5)
	elif _acts % 2 == 0 and _far() < PECK.z:
		_go(Act.PECK)
		_roc.play(&"Peck", 0.12)
	else:
		_go(Act.BUFFET)
		_roc.play(&"Buffet", 0.2)
		_roc.sound(&"call")

	_acts += 1


func _peck(delta: float) -> void:
	# Segue o herói até o recuo acabar; daí o bico vai aonde mirou.
	if _clock < PECK.x - 0.22:
		_roc.face(_hero.global_position, delta * 1.4)

	if _is_time(PECK.x, delta):
		_roc.sound(&"peck")
		BossStrike.land(_roc, _hero, PECK, true)

	if _clock > PECK_SECONDS:
		_go(Act.CHOOSE)


func _buffet(delta: float) -> void:
	if _clock < GUSTS[0] - 0.2:
		_roc.face(_hero.global_position, delta)

	for gust in GUSTS:
		if _is_time(gust, delta):
			_roc.sound(&"wing")
			FallDust.burst(_roc.get_parent(), _roc.global_transform * Vector3(0, 0, 3), 3.0)
			BossStrike.land(_roc, _hero, GUST, false)

	if _clock > BUFFET_SECONDS:
		_go(Act.CHOOSE)


## Sobe em volta da torre até ficar de frente para o herói.
func _climb(delta: float) -> void:
	if _clock < 0.65:
		return

	_roc.advance_route(delta, 30.0)
	_roc.global_transform = _roc.global_transform.interpolate_with(
		_roc.route().frame(), minf(delta * 5.0, 1.0)
	)

	if _roc.route().is_over():
		_go(Act.SHRIEK)
		_roc.play(&"Fly", 0.3, 1.3)
		_roc.sound(&"cry")


## Parada no ar, batendo asa, virada para ele.
func _shriek(delta: float) -> void:
	_roc.face(_hero.global_position, delta * 3.0)

	if _clock < SHRIEK_SECONDS:
		return

	_from = _roc.global_position
	_mark = _ground_under(_hero.global_position)
	WarnRing.lay(_roc.get_parent(), _mark, CLAWS.x, DIVE_SECONDS)
	_roc.play(&"Dive", 0.2)
	_go(Act.DIVE)


func _dive(delta: float) -> void:
	var share: float = clampf(_clock / DIVE_SECONDS, 0.0, 1.0)
	var ahead: Vector3 = ((_mark - _from) * Vector3(1, 0, 1)).normalized()
	var way: Vector3

	if _clock <= DIVE_SECONDS:
		var next: Vector3 = _from.lerp(_mark, share * share * (1.6 - 0.6 * share))

		way = next - _roc.global_position
		_roc.global_position = next

		if way.length() > 0.01 and share < 0.72:
			_roc.global_basis = _roc.global_basis.slerp(
				Basis.looking_at(way.normalized(), Vector3.UP, true), minf(delta * 8.0, 1.0)
			)
		else:
			_roc.play(&"Strike", 0.08)
			_roc.global_basis = _roc.global_basis.slerp(
				Basis.looking_at(ahead, Vector3.UP, true), minf(delta * 12.0, 1.0)
			)

	if _is_time(DIVE_SECONDS, delta):
		_roc.sound(&"thud")
		BossStrike.land(_roc, _hero, Vector4(0.0, CLAWS.y, CLAWS.x, 360.0), true)
		_dives += 1

	# Depois da patada fica no chão, aberta, antes de subir outra vez.
	if _clock > DIVE_SECONDS + 0.45:
		_roc.play(&"Perch", 0.4)
		_go(Act.REST)


func _rest(delta: float) -> void:
	if _clock > 0.6:
		_roc.face(_hero.global_position, delta * 0.6)

	if _clock < REST_SECONDS:
		return

	if _dives >= DIVES or (_dives == 0 and _acts == 0):
		_acts = 0
		_dives = 0

	_go(Act.CHOOSE)


func _go(next: Act) -> void:
	act = next
	_clock = 0.0


func _make_peace(goal: int) -> void:
	_roc.quit_quarrel(goal)


func _is_time(moment: float, delta: float) -> bool:
	return _clock >= moment and _clock - delta < moment


func _far() -> float:
	return _roc.global_position.distance_to(_hero.global_position)


## Meia volta em torno do herói, subindo, a partir de onde ela está.
func _ring() -> Array[Vector3]:
	var middle: Vector3 = _hero.global_position
	var start: Vector3 = _roc.global_position
	var ahead: float = _roc.rotation.y
	var points: Array[Vector3] = [start + Vector3.UP]

	points.append(start + Vector3(sin(ahead), 0.45, cos(ahead)) * 16.0)

	for step in range(1, 4):
		var angle: float = ahead + step * 0.95

		points.append(
			middle + Vector3(sin(angle) * RING.x, RING.y * (0.6 + 0.14 * step), cos(angle) * RING.x)
		)

	return points


func _ground_under(spot: Vector3) -> Vector3:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP, spot + Vector3.DOWN * 40.0, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _roc.get_world_3d().direct_space_state.intersect_ray(ray)

	return hit["position"] if not hit.is_empty() else spot
