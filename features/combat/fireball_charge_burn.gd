class_name FireballChargeBurn
extends RefCounted
## O calor da bola de fogo carregando nas mãos (FireballSpell): pedido do dono, as plantas em volta
## queimam e o chão embaixo dela vira terra queimada, crescendo com a carga e ficando queimado. A
## cada STEP_CHARGE a mais de carga olha o chão embaixo da bola: na grama põe a terra queimada do
## rastro (ScorchTrail), tira a grama (WildsGrass.burn_along), queima as plantas até o vórtice e,
## no mundo gerado, abre o chão de cratera e acende nele o fogo vivo da explosão.

## Carga em que o chão começa a queimar e de quanto em quanto ele cresce.
const MIN_CHARGE: float = 0.3
const STEP_CHARGE: float = 0.1
## Até onde (m) embaixo da bola o chão ainda queima.
const GROUND_REACH: float = 3.0
## Raio do chão queimado e das plantas que pegam fogo pelo raio do vórtice da carga (o dono achou
## pequeno do tamanho do vórtice: o calor passa bem dele).
const GROUND_SHARE: float = 2.2
const PLANT_SHARE: float = 3.0

var _ball: Node3D
var _caster: Node3D
## Quem abre o chão de cratera e acende o fogo no mundo gerado (null fora dele).
var _marks: WildsSpellMarks
var _is_ground_open: bool = false
var _next_charge: float = MIN_CHARGE
var _burners: Array[WildsBreakables] = []
var _grasses: Array[WildsGrass] = []
## A mancha redonda acesa embaixo da bola: cresce no lugar e só esfria quando ela sai das mãos.
var _patch: ScorchTrail


func _init(ball: Node3D, caster: Node3D = null) -> void:
	_ball = ball
	_caster = caster

	for node in ball.get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		if node is WildsBreakables:
			_burners.append(node)

	for node in ball.get_tree().get_nodes_in_group(WildsGrass.GROUP):
		_grasses.append(node)

	for node in ball.get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		if node is WildsSpellMarks:
			_marks = node


## Raio (m) do chão queimado embaixo da bola nessa carga.
static func ground_radius_for(charge_ratio: float) -> float:
	return FireballSwirl.reach_for(Fireball.ball_radius_for(charge_ratio)) * GROUND_SHARE


## A bola saiu das mãos (arremesso ou desistência): o chão embaixo começa a esfriar.
func release() -> void:
	if is_instance_valid(_patch):
		_patch.burn()

	_patch = null


## A carga subiu para charge_ratio (0 a 1).
func update(charge_ratio: float) -> void:
	if charge_ratio < _next_charge:
		return

	_next_charge = charge_ratio + STEP_CHARGE
	_burn_under(charge_ratio)


func _burn_under(charge_ratio: float) -> void:
	var from: Vector3 = _ball.global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * GROUND_REACH, FireballTrail.GROUND_MASK
	)
	var hit: Dictionary = _ball.get_world_3d().direct_space_state.intersect_ray(query)
	var radius: float = ground_radius_for(charge_ratio)
	var plant_reach: float = radius / GROUND_SHARE * PLANT_SHARE
	var across: Vector3 = Vector3.RIGHT * 0.01
	var point: Vector3

	if hit.is_empty() or not FireballTrail.burns(hit.collider):
		return

	point = hit.position

	if is_instance_valid(_patch):
		_patch.grow_round(point, hit.normal, radius)
	else:
		_patch = ScorchTrail.place_round(_ball.get_tree().root, point, hit.normal, radius)

	for grass in _grasses:
		grass.burn_along(point - across, point + across, radius)

	for burner in _burners:
		burner.burn_at(point, plant_reach / WildsBreakables.SPREAD_BURN_REACH)

	_light_ground(point, radius)


## No mundo gerado: na primeira vez abre o chão de cratera do tamanho do queimado cheio, e a cada
## passo acende nele o fogo vivo do tamanho de agora.
func _light_ground(point: Vector3, radius: float) -> void:
	if _marks == null:
		return

	if not _is_ground_open:
		_marks.open_groove(point, point, ground_radius_for(1.0))
		_is_ground_open = true

	_marks.ignite(point, radius, _caster)
