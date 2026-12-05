class_name FireballTrail
extends RefCounted
## O calor da bola de fogo em voo baixo queima a grama embaixo dela: a cada STEP metros olha o chão
## logo abaixo e, se for grama perto o bastante, deixa um trecho de rastro preto (ScorchTrail) desde
## o último ponto queimado e queima as plantas ali (WildsBreakables.burn_at, a mesma queima do fogo
## da explosão). Quanto mais perto do chão e maior a bola, mais largo e escuro. Pedra, madeira,
## terra ou bola alta não marcam nada, e o rastro recomeça depois do vão. Só a bola carregada de
## MIN_CHARGE para cima queima (pedido do dono: o rastro é sinal de poder, não de qualquer faísca).

## Carga mínima (0..1, a de FireballSpell.charge_for) para a bola deixar rastro.
const MIN_CHARGE: float = 0.7
## Metros de voo entre uma olhada no chão e outra (= comprimento de cada trecho).
const STEP: float = 2.5
## Altura até onde o calor chega: base mais uma parte do raio da bola (bola fraca na altura da mão
## não queima o chão plano; a cheia, sim).
const REACH_BASE: float = 0.9
const REACH_SHARE: float = 2.0
## Largura do rastro pelo raio da bola, colado no chão; longe dele afina até WIDTH_FAR_SHARE.
const WIDTH_SHARE: float = 3.2
const WIDTH_FAR_SHARE: float = 0.55
const MIN_WIDTH: float = 0.5
## Folga sem queimado em volta de quem lançou.
const CASTER_SAFE_RADIUS: float = 1.5
const GROUND_MASK: int = Destruction.WORLD_LAYER

## Raio atual da bola (a cheia incha no voo, e o calor alcança mais longe junto).
var ball_radius: float

var _ball: Node3D
var _caster: Node3D
var _flown: float = 0.0
var _last_point: Vector3 = Vector3.INF
var _burners: Array[WildsBreakables] = []
var _grasses: Array[WildsGrass] = []


func _init(ball: Node3D, start_radius: float, caster: Node3D) -> void:
	_ball = ball
	ball_radius = start_radius
	_caster = caster

	for node in ball.get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		if node is WildsBreakables:
			_burners.append(node)

	for node in ball.get_tree().get_nodes_in_group(WildsGrass.GROUP):
		_grasses.append(node)


## Se a bola lançada com essa carga (0..1) queima o chão por onde passa.
static func leaves_trail(charge_ratio: float) -> bool:
	return charge_ratio >= MIN_CHARGE


## Até que altura acima do chão a bola desse raio ainda queima.
static func reach_for(radius: float) -> float:
	return REACH_BASE + radius * REACH_SHARE


## Largura do rastro da bola desse raio a height metros do chão (zero fora do alcance).
static func width_for(radius: float, height: float) -> float:
	var closeness: float = 1.0 - clampf(height / reach_for(radius), 0.0, 1.0)

	if closeness <= 0.0:
		return 0.0

	return maxf(radius * WIDTH_SHARE * lerpf(WIDTH_FAR_SHARE, 1.0, closeness), MIN_WIDTH)


## Só grama queima (o mundo gerado inteiro e os canteiros e sebes da vila).
static func burns(collider: Object) -> bool:
	return GroundSurface.of(collider) == GroundSurface.Kind.GRASS


## A bola voou step metros: a cada STEP olha o chão embaixo dela.
func advance(step: float) -> void:
	_flown += step

	if _flown < STEP:
		return

	_flown = fmod(_flown, STEP)
	_look_down()


func _look_down() -> void:
	var from: Vector3 = _ball.global_position
	var reach: float = reach_for(ball_radius)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * reach, GROUND_MASK
	)
	var hit: Dictionary = _ball.get_world_3d().direct_space_state.intersect_ray(query)
	var point: Vector3
	var width: float

	if hit.is_empty() or not burns(hit.collider) or _near_caster(hit.position):
		_last_point = Vector3.INF

		return

	point = hit.position
	width = width_for(ball_radius, from.y - point.y)

	if _last_point != Vector3.INF:
		ScorchTrail.place(
			_ball.get_tree().root, _last_point, point, hit.normal, width, width / _full_width()
		)

		for grass in _grasses:
			grass.burn_along(_last_point, point, width * 0.5)

	for burner in _burners:
		burner.burn_at(point, width * 0.5 / WildsBreakables.SPREAD_BURN_REACH)

	_last_point = point


func _full_width() -> float:
	return maxf(ball_radius * WIDTH_SHARE, MIN_WIDTH)


func _near_caster(point: Vector3) -> bool:
	return (
		_caster != null
		and is_instance_valid(_caster)
		and _caster.global_position.distance_to(point) < CASTER_SAFE_RADIUS
	)
