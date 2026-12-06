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
const BURNING_GROUNDS: Array[GroundSurface.Kind] = [
	GroundSurface.Kind.GRASS, GroundSurface.Kind.DIRT
]
## O sulco em U cavado no chão (pedido do dono: a bola pesada afunda a terra): fundo pela meia
## largura do rastro, até MAX_GROOVE_DEPTH; sobe para a GPU a cada SETTLE_EVERY trechos.
const GROOVE_DEPTH_SHARE: float = 0.25
const MAX_GROOVE_DEPTH: float = 0.45
const SETTLE_EVERY: int = 4
## Passo (m) com que se procura, na linha do voo, o chão perto o bastante da bola para queimar.
const PROBE_STEP: float = 4.0

## Raio atual da bola (a cheia incha no voo, e o calor alcança mais longe junto).
var ball_radius: float

var _ball: Node3D
var _caster: Node3D
var _flown: float = 0.0
var _last_point: Vector3 = Vector3.INF
var _burners: Array[WildsBreakables] = []
var _grasses: Array[WildsGrass] = []
## Quem cava o sulco no mundo gerado (null fora dele) e quantos trechos esperam subir.
var _marks: WildsSpellMarks
var _unsettled: int = 0


func _init(ball: Node3D, start_radius: float, caster: Node3D) -> void:
	_ball = ball
	ball_radius = start_radius
	_caster = caster

	for node in ball.get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		if node is WildsBreakables:
			_burners.append(node)

	for node in ball.get_tree().get_nodes_in_group(WildsGrass.GROUP):
		_grasses.append(node)

	for node in ball.get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		if node is WildsSpellMarks:
			_marks = node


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


## Grama e terra queimam (o mundo gerado, o chão de cratera dele, canteiros e sebes da vila);
## pedra e madeira, não.
static func burns(collider: Object) -> bool:
	return GroundSurface.of(collider) in BURNING_GROUNDS


## A bola sai em direction e voa até reach metros, inchando até max_radius: abre já o chão de
## cratera onde ela vai passar perto o bastante do chão para cavar o sulco, parando no primeiro
## obstáculo real e sem seguir debaixo do terreno.
func open_ground(direction: Vector3, max_radius: float, reach: float) -> void:
	var start: Vector3 = _ball.global_position
	var heading: Vector3 = direction.normalized()
	var heat_reach: float = reach_for(max_radius)
	var limit: float
	var low: Vector2 = Vector2(INF, -INF)
	var last_along: float = 0.0
	var last_clearance: float = -1.0
	var along: float
	var spot: Vector3
	var ground: float
	var clearance: float
	var crossing: float

	if _marks == null:
		return

	limit = _flight_limit(start, heading, reach)

	for probe in ceili(limit / PROBE_STEP) + 1:
		along = minf(probe * PROBE_STEP, limit)
		spot = start + heading * along
		ground = _marks.scars.height_at(spot)

		if is_nan(ground):
			last_clearance = -1.0
			continue

		clearance = spot.y - ground

		if clearance < 0.0:
			if last_clearance >= 0.0:
				crossing = lerpf(last_along, along, last_clearance / (last_clearance - clearance))
				low = Vector2(minf(low.x, crossing), maxf(low.y, crossing))

			break

		if clearance <= heat_reach:
			low = Vector2(minf(low.x, along), maxf(low.y, along))

		last_along = along
		last_clearance = clearance

	if low.x > low.y:
		return

	_marks.open_groove(
		start + heading * low.x, start + heading * low.y, max_radius * WIDTH_SHARE * 0.5
	)


## A bola estourou ou sumiu: o resto do sulco sobe para a GPU.
func finish() -> void:
	if _marks != null:
		_marks.settle_groove()

	_unsettled = 0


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
		ScorchTrail.place(_ball.get_tree().root, _last_point, point, hit.normal, width)

		for grass in _grasses:
			grass.burn_along(_last_point, point, width * 0.5)

		_dig_groove(point, width * 0.5)

	_burn_plants_along(point, width * 0.5)

	_last_point = point


## As plantas queimam no trecho inteiro desde o último ponto, não só nos pontos a cada STEP: o
## alcance é menor que STEP e as flores entre eles ficavam de pé.
func _burn_plants_along(point: Vector3, half_width: float) -> void:
	var from: Vector3 = point if _last_point == Vector3.INF else _last_point
	var spots: int = ceili(from.distance_to(point) / maxf(half_width, 0.5)) + 1
	var fire_cell: float = half_width / WildsBreakables.SPREAD_BURN_REACH

	for spot_index in spots * _burners.size():
		var share: float = float(spot_index % spots) / maxf(spots - 1, 1)

		_burners[spot_index / spots].burn_at(from.lerp(point, share), fire_cell)


func _dig_groove(point: Vector3, half_width: float) -> void:
	var depth: float = minf(half_width * GROOVE_DEPTH_SHARE, MAX_GROOVE_DEPTH)

	if _marks == null:
		return

	_marks.dig_groove(_last_point, point, half_width, depth)
	_marks.ignite(point, half_width, _caster)
	_unsettled += 1

	if _unsettled >= SETTLE_EVERY:
		finish()


## Distância até o primeiro obstáculo na linha do voo (mesma máscara de impacto da bola).
func _flight_limit(start: Vector3, direction: Vector3, reach: float) -> float:
	var world: World3D = _ball.get_world_3d()
	var query: PhysicsRayQueryParameters3D
	var hit: Dictionary

	if world == null:
		return reach

	query = PhysicsRayQueryParameters3D.create(start, start + direction * reach, Fireball.HIT_MASK)
	hit = world.direct_space_state.intersect_ray(query)

	return reach if hit.is_empty() else start.distance_to(hit.position)


func _near_caster(point: Vector3) -> bool:
	return (
		_caster != null
		and is_instance_valid(_caster)
		and _caster.global_position.distance_to(point) < CASTER_SAFE_RADIUS
	)
