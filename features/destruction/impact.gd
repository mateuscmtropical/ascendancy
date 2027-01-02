class_name Impact
extends RefCounted
## Um golpe ou uma magia chegando no cenário: de onde, para onde, até que distância e com quanta
## energia. Golpe redondo (soco, explosão) com length 0; corte em linha com length > 0, de origin
## até origin + direction * length. Só conta: quem quebra é Destruction.

## Quanto o pedaço voa para fora do golpe em vez de seguir a direção dele.
const OUTWARD_SHARE: float = 0.6
## Um pouco para cima: entulho que sai rente ao chão parece arrastado, não arremessado.
const LIFT: float = 0.35
## Seno da inclinação da lâmina a partir do qual o que ela solta escorrega ladeira abaixo.
const SLOPED_BLADE: float = 0.15

var origin: Vector3
var direction: Vector3
var radius: float
var energy: float
var length: float
## Corte largo: meia largura deitada da lâmina para cada lado da linha (0 = tubo redondo do raio).
## Dentro dela a energia chega cheia; fora, cai como na borda do raio.
var half_width: float = 0.0
## Inclinação da lâmina em volta do rumo, em radianos: 0 deitada, positiva com o lado direito (de
## quem corta) para cima.
var roll: float = 0.0
## O golpe inteiro de que este é um trecho (o corte chega em trechos, CleaveSpell); null = ele
## mesmo.
var whole: Impact
## Corte riscado em vários trechos: a lâmina inteira de cada trecho do risco (CleaveSpell). Só os
## pedaços em que o golpe chega têm isto (a lâmina inteira não guarda a lista em que ela está).
var parts: Array[Impact] = []
## Golpe de lâmina (o corte da espada): o machado das árvores do mundo (WildsChopping). Não é o
## corte mágico (is_cut), que tem plano de lâmina.
var is_edged: bool = false
## Magia: o broquel dos bichos segura golpe de mão, nunca ela, por mais fraca que seja (as magias
## iniciais têm menos energia que um corte forte).
var is_spell: bool = false
## A resolução de dano pode marcar um crítico sem alterar a energia do impacto.
var is_critical: bool = false
## Estouro de magia de área: raio da bola de fogo, que abre os anéis (BlastZones) nas plantas e o
## chão de cratera; 0 = não é um estouro (GroundBlast.impact_at).
var blast_radius: float = 0.0
## Quanto mais que um golpe comum este fere antes do teto do dano (Vitals.damage_from_energy): duas
## armas batendo juntas têm mais que uma.
var damage_room: float = 1.0


func _init(
	impact_origin: Vector3,
	impact_direction: Vector3,
	impact_radius: float,
	impact_energy: float,
	reach_length: float = 0.0
) -> void:
	origin = impact_origin
	direction = impact_direction.normalized()
	radius = impact_radius
	energy = impact_energy
	length = reach_length


## O mesmo golpe que other, a menos de slack metros de diferença na origem?
func is_like(other: Impact, slack: float) -> bool:
	return (
		origin.distance_to(other.origin) <= slack
		and direction.is_equal_approx(other.direction)
		and Vector4(radius, energy, length, half_width).is_equal_approx(
			Vector4(other.radius, other.energy, other.length, other.half_width)
		)
		and is_equal_approx(roll, other.roll)
		and is_equal_approx(blast_radius, other.blast_radius)
	)


## Ponto da linha do golpe mais perto de point (o próprio origin num golpe redondo).
func nearest_point_to(point: Vector3) -> Vector3:
	var along: float = clampf((point - origin).dot(direction), 0.0, length)

	return origin + direction * along


## A lâmina do corte (um dos parts, ou ele mesmo) que passa mais perto de point.
func part_nearest(point: Vector3) -> Impact:
	var nearest: Impact = self
	var nearest_distance: float = INF

	for part in parts:
		var distance: float = part.distance_to_blade(point)

		if distance < nearest_distance:
			nearest = part
			nearest_distance = distance

	return nearest


## Distância de point até a lâmina (o retângulo do comprimento pela largura dela).
func distance_to_blade(point: Vector3) -> float:
	var side: Vector3 = side_axis()
	var offset: Vector3 = point - origin
	var along: float = clampf(offset.dot(direction), 0.0, length)
	var across: float = clampf(offset.dot(side), -half_width, half_width)

	return point.distance_to(origin + direction * along + side * across)


## Energia que chega a point: quase cheia perto da linha do golpe (ou dentro da largura da
## lâmina), zero na borda do raio.
func energy_at(point: Vector3) -> float:
	var offset: Vector3 = point - nearest_point_to(point)
	var side: Vector3 = side_axis()
	var across: float = offset.dot(side)
	var beyond: float = maxf(absf(across) - half_width, 0.0)
	var distance: float = sqrt((offset - side * across).length_squared() + beyond * beyond)
	var share: float = 1.0 - pow(distance / radius, 2.0)

	return energy * maxf(share, 0.0)


## Lado da linha do golpe, ao longo da lâmina (zero num golpe que cai na vertical).
func side_axis() -> Vector3:
	return direction.cross(Vector3.UP).normalized().rotated(direction, -roll)


## O plano que a lâmina corta, com a normal para o lado de cima dela.
func blade_plane() -> Plane:
	return Plane(side_axis().cross(direction).normalized(), origin)


## Corte em linha: o que ele solta escorrega pelo plano do corte em vez de voar.
func is_cut() -> bool:
	return length > 0.0


## A lâmina passa na altura do caminho em que point está (por mais para o lado que ele fique).
func passes(point: Vector3) -> bool:
	var along: float = (point - origin).dot(direction)

	return along >= 0.0 and along <= length


## A linha da lâmina passa por cima de point, dentro da largura dela.
func covers(point: Vector3) -> bool:
	return absf((point - origin).dot(direction.cross(Vector3.UP).normalized())) <= half_width


## A lâmina está inclinada o bastante para o que ela solta descer a ladeira.
func is_sloped() -> bool:
	return is_cut() and absf(sin(roll)) >= SLOPED_BLADE


## Para onde um pedaço em point voa: para fora do golpe, puxado na direção dele e um pouco
## para cima. No corte, deitado para fora da linha: o topo cortado desliza de lado, e com
## a lâmina inclinada desce a ladeira que ela abriu.
func push_direction_at(point: Vector3) -> Vector3:
	var outward: Vector3 = point - nearest_point_to(point)
	var push: Vector3

	if is_sloped():
		outward = blade_plane().normal

	if is_cut():
		outward = outward.slide(direction) * Vector3(1.0, 0.0, 1.0)

		return side_axis() if outward.length_squared() < 0.0001 else outward.normalized()

	if outward.length_squared() < 0.0001:
		outward = direction

	push = outward.normalized() * OUTWARD_SHARE + direction * (1.0 - OUTWARD_SHARE)

	return (push + Vector3.UP * LIFT).normalized()
