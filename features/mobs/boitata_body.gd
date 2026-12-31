class_name BoitataBody
extends RefCounted
## Onde fica cada osso da espinha do Boitatá: do peito para trás o corpo deita no caminho que o
## peito já percorreu (BoitataTrail), e do peito até a cabeça o pescoço é uma curva só, do tamanho
## exato dele: sai do peito para a frente e chega na cabeça pelo eixo dela, e o que sobra de
## comprimento vira arco (S de cobra armada) em vez de quina. Não guarda nada de um quadro para o
## outro: a mesma cabeça dá sempre o mesmo pescoço.
## Só conta posições e orientações no mundo; quem escreve no esqueleto é o Boitata.

## Trechos retos em que a curva do pescoço é medida.
const NECK_SAMPLES: int = 16
## Vezes que o tamanho dos braços da curva é cortado ao meio até ela ter o comprimento do pescoço.
const NECK_SEARCHES: int = 8
## A sobra do pescoço vira uma barriga só, para a frente do peito (a cabeça alta ou de lado: o
## pescoço sai rente ao chão e sobe, como cobra armada), com este tanto para cima (a cabeça baixa à
## frente: o pescoço arqueia) e este tanto de lado, que evita a virada brusca entre as duas.
const BULGE_UP: float = 0.35
const BULGE_ASIDE: float = 0.15
## Quanto da barriga vale no peito: pouco, para o pescoço sair na direção do corpo.
const CHEST_BULGE_SHARE: float = 0.25
## A cabeça fica entre estas frações do comprimento do pescoço longe do peito.
const NEAREST_HEAD_SHARE: float = 0.8
const FARTHEST_HEAD_SHARE: float = 0.975
## A cabeça não passa para trás do peito: fica pelo menos esta fração do pescoço à frente dele.
const LEAST_AHEAD_SHARE: float = 0.45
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
## A curva do pescoço em trechos retos, do peito à cabeça, e o comprimento andado até cada ponto.
var _neck_curve: PackedVector3Array = PackedVector3Array()
var _neck_walked: PackedFloat32Array = PackedFloat32Array()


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
	_neck_curve.resize(NECK_SAMPLES + 1)
	_neck_walked.resize(NECK_SAMPLES + 1)


## Comprimento do corpo que deita no caminho (do peito à ponta do rabo).
func ground_length() -> float:
	return distances[distances.size() - 1] - neck_length


## Meio do peito no mundo: onde o pescoço encontra o corpo deitado.
func chest_of(trail: BoitataTrail) -> Vector3:
	return trail.front() + Vector3.UP * heights[_neck_bones]


## A junta da cabeça mais perto de `wanted` que o pescoço alcança sem esticar nem embolar.
func reachable_head(trail: BoitataTrail, wanted: Vector3) -> Vector3:
	var chest: Vector3 = chest_of(trail)
	var heading: Vector3 = trail.heading_at(0.0)
	var offset: Vector3 = wanted - chest
	var ahead: float = maxf(offset.dot(heading), neck_length * LEAST_AHEAD_SHARE)
	var kept: Vector3 = offset + heading * (ahead - offset.dot(heading))
	var span: float = kept.length()
	var allowed: float = clampf(
		span, neck_length * NEAREST_HEAD_SHARE, neck_length * FARTHEST_HEAD_SHARE
	)

	return chest + kept * (allowed / span)


## Põe todos os ossos: `head` é o meio da junta da cabeça, `head_forward` para onde ela aponta e
## `head_ground` a altura do chão embaixo dela.
func solve(trail: BoitataTrail, head: Vector3, head_forward: Vector3, head_ground: float) -> void:
	_lay_body_on(trail)
	_bend_neck(chest_of(trail), trail.heading_at(0.0), head)
	_keep_neck_above(lerpf(head_ground, trail.front().y, 0.5))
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


## Maior dobra, em graus, entre dois elos vizinhos da cabeça até o primeiro elo deitado no chão.
func worst_bend_degrees() -> float:
	var worst: float = 0.0

	for bone in range(1, _neck_bones + 1):
		var before: Vector3 = positions[bone - 1] - positions[bone]
		var after: Vector3 = positions[bone] - positions[bone + 1]

		worst = maxf(worst, rad_to_deg(before.angle_to(after)))

	return worst


func _lay_body_on(trail: BoitataTrail) -> void:
	for bone in range(_neck_bones, positions.size()):
		var ground_point: Vector3 = trail.point_at(distances[bone] - neck_length)

		positions[bone] = ground_point + Vector3.UP * heights[bone]


## Acha a curva do tamanho do pescoço entre o peito e a cabeça e põe os ossos nela. O braço do peito
## sai na direção do corpo (sem quina) e o da cabeça chega pela reta entre os dois; a barriga afasta
## ambos para o mesmo lado, e a busca acha o afastamento que dá o comprimento do pescoço.
func _bend_neck(chest: Vector3, chest_forward: Vector3, head: Vector3) -> void:
	var third: Vector3 = (head - chest) / 3.0
	var along: Vector3 = third.normalized()
	var level: Vector3 = along if absf(along.y) < 0.99 else chest_forward
	var aside: Vector3 = level.cross(Vector3.UP).normalized() * BULGE_ASIDE
	var bulge: Vector3 = (
		((chest_forward + Vector3.UP * BULGE_UP).slide(along) + aside).normalized() * neck_length
	)
	var leave: Vector3 = chest + chest_forward * third.length()
	var least: float = 0.0
	var most: float = 1.5
	var share: float

	for search in NECK_SEARCHES:
		share = (least + most) * 0.5
		_measure_neck(
			chest, leave + bulge * share * CHEST_BULGE_SHARE, head - third + bulge * share, head
		)

		if _neck_walked[NECK_SAMPLES] < neck_length:
			least = share
		else:
			most = share

	for bone in _neck_bones:
		positions[bone] = _neck_point(1.0 - distances[bone] / neck_length)


## Mede a curva de Bézier destes quatro pontos em NECK_SAMPLES trechos retos.
func _measure_neck(start: Vector3, leave: Vector3, arrive: Vector3, end: Vector3) -> void:
	_neck_curve[0] = start
	_neck_walked[0] = 0.0

	for sample in range(1, NECK_SAMPLES + 1):
		var share: float = float(sample) / NECK_SAMPLES
		var point: Vector3 = start.bezier_interpolate(leave, arrive, end, share)

		_neck_curve[sample] = point
		_neck_walked[sample] = _neck_walked[sample - 1] + point.distance_to(_neck_curve[sample - 1])


## Ponto da curva medida a esta fração do comprimento dela (0 peito, 1 cabeça).
func _neck_point(share: float) -> Vector3:
	var walked: float = share * _neck_walked[NECK_SAMPLES]
	var sample: int = clampi(_neck_walked.bsearch(walked), 1, NECK_SAMPLES)
	var stretch: float = _neck_walked[sample] - _neck_walked[sample - 1]
	var along: float = (walked - _neck_walked[sample - 1]) / maxf(stretch, 0.0001)

	return _neck_curve[sample - 1].lerp(_neck_curve[sample], along)


## O pescoço não entra no chão: cada elo fica pelo menos a uma fração da altura do corpo dele.
func _keep_neck_above(ground_height: float) -> void:
	var floor_height: float = ground_height + heights[_neck_bones] * NECK_CLEARANCE_SHARE

	for bone in range(1, _neck_bones):
		positions[bone].y = maxf(positions[bone].y, floor_height)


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


## Fechar antes de escrever a pose, já no quadro de contato. Só afrouxa
## no recuo. Não altera a mira do focinho nem a posição que recebe o dano.
static func gape(brain: BoitataBrain, wanted: float, contact: float) -> float:
	if brain.state != BoitataBrain.State.STRIKE:
		return wanted
	return wanted * (1.0 - smoothstep(contact - 0.055, contact, brain.seconds_in_state))


## Worm, 9,5–12,5 s. O impulso sobe pela curva, do peito para a boca.
## A garganta enche na inspiração e esvazia quando o fogo sai.
func throat(brain: BoitataBrain, behind: float) -> float:
	if behind >= neck_length or behind <= 0.0:
		return 0.0
	var share := behind / neck_length
	var wave := 0.0
	match brain.state:
		BoitataBrain.State.INHALE:
			wave = smoothstep(0.38 * (1.0 - share), 0.82, brain.seconds_in_state)
		BoitataBrain.State.BREATH:
			wave = 1.0 - smoothstep(0.24 * share, 0.64, brain.seconds_in_state)
	return 0.105 * wave * sin(PI * share)
