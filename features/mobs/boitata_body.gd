class_name BoitataBody
extends RefCounted
## Onde fica cada osso da espinha do Boitatá: do peito para trás o corpo deita no caminho que o
## peito já percorreu (BoitataTrail), e do peito até a cabeça o pescoço é uma corrente de elos de
## tamanho fixo que relaxa a cada quadro a partir de onde estava (sobra em arco quando a cabeça
## recolhe, estica no bote, e chega atrasada como coisa viva), sem arrastar o corpo.
## Só conta posições e orientações no mundo; quem escreve no esqueleto é o Boitata.

## Vezes por quadro que a corrente do pescoço, depois de alisada, é puxada de volta ao tamanho.
const NECK_PASSES: int = 5
## Quanto cada elo vai para o meio dos vizinhos por quadro (0 corrente mole, 1 vara).
const NECK_STIFFNESS: float = 0.5
## A sobra do pescoço arqueia para cima (m por quadro), nunca para o chão.
const NECK_LIFT: float = 0.012
## Cabeça virada para trás com o pescoço esticado: se os elos soltos não alcançam mais que esta
## fração do tamanho deles, o primeiro elo sai do crânio direto para o peito.
const TAUT_SHARE: float = 0.97
## A cabeça fica entre estas frações do comprimento do pescoço longe do peito.
const NEAREST_HEAD_SHARE: float = 0.3
const FARTHEST_HEAD_SHARE: float = 0.93
## O pescoço não desce abaixo desta fração da altura do osso sobre a linha do chão.
const NECK_CLEARANCE_SHARE: float = 0.8

## Distância de cada osso atrás da junta da cabeça, ao longo do corpo (o 0 é a cabeça).
var distances: PackedFloat32Array = PackedFloat32Array()
## Altura do meio do corpo acima da barriga em cada osso.
var heights: PackedFloat32Array = PackedFloat32Array()
var neck_length: float = 0.0
## Resultado de solve(): meio de cada osso no mundo e orientação (Z para a cabeça, Y para as
## costas).
var positions: PackedVector3Array = PackedVector3Array()
var bases: Array[Basis] = []

var _neck_bones: int = 0
## A corrente do pescoço ainda não foi posta (primeira pose, ou o bicho mudou de lugar).
var _is_neck_laid: bool = false


func _init(
	bone_distances: PackedFloat32Array, bone_heights: PackedFloat32Array, neck_bones: int
) -> void:
	distances = bone_distances
	heights = bone_heights
	_neck_bones = neck_bones
	neck_length = bone_distances[neck_bones]
	positions.resize(bone_distances.size())
	bases.resize(bone_distances.size())
	bases.fill(Basis.IDENTITY)


## Comprimento do corpo que deita no caminho (do peito à ponta do rabo).
func ground_length() -> float:
	return distances[distances.size() - 1] - neck_length


## Meio do peito no mundo: onde o pescoço encontra o corpo deitado.
func chest_of(trail: BoitataTrail) -> Vector3:
	return trail.front() + Vector3.UP * heights[_neck_bones]


## A junta da cabeça mais perto de `wanted` que o pescoço alcança sem esticar nem embolar.
func reachable_head(trail: BoitataTrail, wanted: Vector3) -> Vector3:
	var chest: Vector3 = chest_of(trail)
	var offset: Vector3 = wanted - chest
	var span: float = offset.length()
	var allowed: float = clampf(
		span, neck_length * NEAREST_HEAD_SHARE, neck_length * FARTHEST_HEAD_SHARE
	)

	if span < 0.001:
		return chest + Vector3.UP * allowed

	return chest + offset * (allowed / span)


## Põe todos os ossos: `head` é o meio da junta da cabeça, `head_forward` para onde ela aponta e
## `head_ground` a altura do chão embaixo dela.
func solve(trail: BoitataTrail, head: Vector3, head_forward: Vector3, head_ground: float) -> void:
	_lay_body_on(trail)
	_pin_neck_ends(head, head_forward, chest_of(trail), trail.heading_at(0.0))

	_smooth_neck(lerpf(head_ground, trail.front().y, 0.5))

	for neck_pass in NECK_PASSES:
		_pull_neck_from_head()
		_pull_neck_from_chest()

	_orient_bones(head_forward)


## Maior erro, em fração, da distância entre ossos vizinhos em relação ao esqueleto parado.
func worst_spacing_error() -> float:
	var worst: float = 0.0

	for bone in range(1, positions.size()):
		var rise: float = heights[bone] - heights[bone - 1] if bone > _neck_bones else 0.0
		var rest_gap: float = Vector2(distances[bone] - distances[bone - 1], rise).length()
		var gap: float = positions[bone].distance_to(positions[bone - 1])

		worst = maxf(worst, absf(gap / rest_gap - 1.0))

	return worst


func _lay_body_on(trail: BoitataTrail) -> void:
	for bone in range(_neck_bones, positions.size()):
		var ground_point: Vector3 = trail.point_at(distances[bone] - neck_length)

		positions[bone] = ground_point + Vector3.UP * heights[bone]


## Esquece onde o pescoço estava: a próxima pose o deita reto da cabeça ao peito.
func reset_neck() -> void:
	_is_neck_laid = false


## Prende as pontas da corrente: a cabeça e o primeiro elo saem do crânio pelo eixo dele; o último
## elo sai do peito para a frente, já virando para a cabeça.
func _pin_neck_ends(
	head: Vector3, head_forward: Vector3, chest: Vector3, chest_forward: Vector3
) -> void:
	var last: int = _neck_bones - 1
	var rising: Vector3 = (chest_forward + (head - chest).normalized()).normalized()

	positions[0] = head
	positions[1] = head - head_forward * _gap(1)
	positions[last] = chest + rising * _gap(_neck_bones)

	if positions[1].distance_to(positions[last]) > (distances[last] - distances[1]) * TAUT_SHARE:
		positions[1] = head + (chest - head).normalized() * _gap(1)

	if _is_neck_laid:
		return

	_is_neck_laid = true

	for bone in range(2, last):
		positions[bone] = positions[1].lerp(positions[last], float(bone - 1) / (last - 1))


## Cada elo solto vai um pouco para o meio dos vizinhos (tira quinas), sobe um nada (a sobra vira
## arco para cima) e não desce do chão.
func _smooth_neck(ground_height: float) -> void:
	var floor_height: float = ground_height + heights[_neck_bones] * NECK_CLEARANCE_SHARE

	for bone in range(2, _neck_bones - 1):
		var middle: Vector3 = (positions[bone - 1] + positions[bone + 1]) * 0.5
		var eased: Vector3 = positions[bone].lerp(middle, NECK_STIFFNESS) + Vector3.UP * NECK_LIFT

		positions[bone] = Vector3(eased.x, maxf(eased.y, floor_height), eased.z)


func _pull_neck_from_head() -> void:
	for bone in range(2, _neck_bones - 1):
		var away: Vector3 = (positions[bone] - positions[bone - 1]).normalized()

		positions[bone] = positions[bone - 1] + away * _gap(bone)


func _pull_neck_from_chest() -> void:
	for bone in range(_neck_bones - 2, 1, -1):
		var away: Vector3 = (positions[bone] - positions[bone + 1]).normalized()

		positions[bone] = positions[bone + 1] + away * _gap(bone + 1)


## Tamanho do elo entre o osso `bone` e o anterior (mais perto da cabeça).
func _gap(bone: int) -> float:
	return distances[bone] - distances[bone - 1]


## Do rabo para a cabeça: no chão as costas ficam para cima; no pescoço o lado do osso é levado
## do osso de trás sem torcer (o pescoço pode subir a prumo sem a orientação virar de repente).
func _orient_bones(head_forward: Vector3) -> void:
	var last: int = positions.size() - 1
	var side: Vector3 = Vector3.RIGHT

	for bone in range(last, -1, -1):
		var ahead: Vector3 = positions[maxi(bone - 1, 0)]
		var behind: Vector3 = positions[mini(bone + 1, last)]
		var forward: Vector3 = head_forward if bone == 0 else (ahead - behind).normalized()

		if bone >= _neck_bones:
			side = Vector3.UP.cross(forward).normalized()
		else:
			side = (side - forward * side.dot(forward)).normalized()

		bases[bone] = Basis(side, forward.cross(side), forward)
