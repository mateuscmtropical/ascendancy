class_name WildsFloraHit
extends RefCounted
## Um impacto (Impact) visto pelas plantas do mundo gerado (WildsBreakables): se alcança a planta,
## quanta energia chega nela e se a magia é de fogo e queima ali.

## Voo do que quebra (m/s): base, ganho pela raiz da energia, teto e fração de subida.
const FLING_BASE: float = 2.5
const FLING_PER_ROOT_ENERGY: float = 0.25
const FLING_MAX: float = 12.0
const FLING_LIFT: float = 0.35
## O que a lâmina solta escorrega nela (m/s) e tomba com o próprio peso.
const CUT_SLIDE_SPEED: float = 3.0
## O estrago corre do centro para fora em anéis desta largura (m).
const RING_WIDTH: float = 3.0
const LUCK_STEPS: int = 1000
## Abertura (rad) em volta do rumo em que o vento derruba.
const FALL_SPREAD: float = 0.6

var impact: Impact
## Até onde a magia de fogo queima (0 se não é de fogo).
var fire_reach: float
## Raio da bola de fogo da magia de explosão, que tem anéis (BlastZones); 0 nos outros golpes.
var blast_radius: float = 0.0
## (x, z) -> altura do chão do mundo como nasceu (NAN onde não há), para quem conta numa thread.
var ground: Callable
## Quando o golpe caiu (Time.get_ticks_msec); a conta pode vir antes dele.
var struck_msec: int = 0
## O golpe é do jogador (BlowAuthor): só o que ele destrói rende madeira e pedra (WildsHarvest).
var is_by_player: bool = false
## Onde (no mundo) a conta viu cada planta que quebra e voa -> como ela voa.
var thrown_from: Dictionary[Transform3D, WildsThrownPlant] = {}

## O que está em pé e, depois de tudo isso, o miúdo de chão (dezenas de milhares numa explosão).
var _jobs_by_ring: Dictionary[int, Array] = {}
var _low_jobs_by_ring: Dictionary[int, Array] = {}


func _init(strike: Impact, fire_reach_meters: float) -> void:
	impact = strike
	fire_reach = fire_reach_meters


## O golpe da magia context (o fogo da explosão vai além do estouro dela) ou de outra coisa.
static func of_spell(strike: Impact, context: Node3D) -> WildsFloraHit:
	var hit: WildsFloraHit = WildsFloraHit.new(
		strike, strike.radius if context is Fireball else 0.0
	)

	hit.is_by_player = BlowAuthor.of(context) is PlayerController

	if context is ExplosionSpell:
		hit.blast_radius = ExplosionEffect.blast_radius_of(strike.energy)
		hit.fire_reach = hit.blast_radius * ExplosionSpell.FIRE_SHARE

	return hit


## O que fica a até reach metros da linha do golpe cabe neste retângulo (x, z do mundo).
func area(reach: float) -> Rect2:
	var start: Vector2 = Vector2(impact.origin.x, impact.origin.z)
	var finish: Vector3 = impact.origin + impact.direction * impact.length

	return Rect2(start, Vector2.ZERO).expand(Vector2(finish.x, finish.z)).grow(reach)


## O pé da planta (x, z do mundo) está a até reach metros da linha do golpe?
func reaches(spot: Vector2, reach: float) -> bool:
	var start: Vector2 = Vector2(impact.origin.x, impact.origin.z)
	var finish: Vector3 = impact.origin + impact.direction * impact.length
	var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(
		spot, start, Vector2(finish.x, finish.z)
	)

	return nearest.distance_squared_to(spot) <= reach * reach


## Até onde o golpe alcança o que está em pé e, mais curto, o miúdo de chão.
func standing_reach() -> float:
	return maxf(low_reach(), blast_radius * BlastZones.FELL_SHARE)


func low_reach() -> float:
	return maxf(impact.radius + impact.half_width, fire_reach)


func has_zones() -> bool:
	return blast_radius > 0.0


## No meio da explosão nada sobra, nem tronco voando.
func vaporizes(point: Vector3) -> bool:
	return has_zones() and _zone_at(point) == BlastZones.Zone.VAPOR


## O vento derruba o que está em point? Na beira do anel cada planta tem a sua sorte, sempre igual.
func fells(point: Vector3) -> bool:
	var luck: float = float(hash(point) % LUCK_STEPS) / LUCK_STEPS
	var chance: float = BlastZones.fell_chance(_distance_to(point), blast_radius)

	return has_zones() and _zone_at(point) == BlastZones.Zone.FELL and luck < chance


func is_beyond_fire(point: Vector3) -> bool:
	return has_zones() and _zone_at(point) > BlastZones.Zone.BURN


## Para longe do centro, com um desvio próprio de cada árvore.
func fall_direction(point: Vector3) -> Vector2:
	var away: Vector2 = Vector2(point.x - impact.origin.x, point.z - impact.origin.z)
	var turn: float = (float(hash(point.z) % LUCK_STEPS) / LUCK_STEPS - 0.5) * FALL_SPREAD

	return (away.normalized() if away.length() > 0.01 else Vector2.RIGHT).rotated(turn)


## Anel (0 = centro) em que o pé da planta (x, z do mundo) está; no corte, a partir de quem golpeou.
func ring_of(spot: Vector2) -> int:
	return int(spot.distance_to(Vector2(impact.origin.x, impact.origin.z)) / RING_WIDTH)


func add_job(ring: int, job: Callable) -> void:
	_jobs_by_ring.get_or_add(ring, []).append(job)


func add_low_job(ring: int, job: Callable) -> void:
	_low_jobs_by_ring.get_or_add(ring, []).append(job)


## Tudo o que add_job juntou, do anel de dentro para o de fora, e então o que add_low_job juntou: as
## árvores caem com a onda de choque, sem esperar a relva.
func jobs_outward() -> Array[Callable]:
	var jobs: Array[Callable] = _outward(_jobs_by_ring) + _outward(_low_jobs_by_ring)

	# As tarefas seguram este golpe: guardadas aqui, ele nunca seria solto.
	_jobs_by_ring.clear()
	_low_jobs_by_ring.clear()

	return jobs


## Energia que chega na planta em placed (pé no mundo) de altura height: no corte, onde a lâmina
## cruza o tronco (só se ela passa por ele); no golpe redondo, no tronco.
func energy_on(placed: Transform3D, height: float) -> float:
	var foot: Vector3 = placed.origin
	var strike_height: float = minf(WildsBreakables.STRIKE_HEIGHT, height * 0.5)

	if undermines(foot):
		return impact.energy

	if impact.is_cut():
		strike_height = clampf(_blade_height_over(foot), 0.0, height)

	return impact.energy_at(foot + Vector3.UP * strike_height)


## O corte abre o talho (CutTrench) debaixo da planta com o pé em foot: ela vai embora com a terra.
func undermines(foot: Vector3) -> bool:
	return impact.is_cut() and CutTrench.undermines(impact, foot)


## A lâmina parte o tronco da árvore com o pé em foot (em vez de arrancar a árvore)?
func slices(foot: Vector3) -> bool:
	return impact.is_cut() and not undermines(foot)


## Chega na planta em placed (do mundo) mais energia do que ela aguenta?
func beats(placed: Transform3D, kind: WildsFlora.Kind) -> bool:
	return (
		energy_on(placed, WildsFloraDebris.height_of(kind, placed))
		> WildsBreakables.RESISTANCE_BY_SORT[WildsFloraBreaker.sort_of(kind)]
	)


## Algo do golpe chega na planta em pé em placed (do mundo), quebre ela ou não?
func touches(placed: Transform3D, kind: WildsFlora.Kind) -> bool:
	return (
		burns(placed.origin)
		or fells(placed.origin)
		or energy_on(placed, WildsFloraDebris.height_of(kind, placed)) > 0.0
	)


## Quanto acima de foot a lâmina passa; com ela em pé, a altura da linha dela ali.
func _blade_height_over(foot: Vector3) -> float:
	var blade: Plane = impact.blade_plane()

	if absf(blade.normal.y) < Impact.SLOPED_BLADE:
		return impact.nearest_point_to(foot).y - foot.y

	return -blade.distance_to(foot) / blade.normal.y


## A magia de fogo queima o ponto?
func burns(point: Vector3) -> bool:
	return fire_reach > 0.0 and _distance_to(point) <= fire_reach


func _zone_at(point: Vector3) -> BlastZones.Zone:
	return BlastZones.zone_at(_distance_to(point), blast_radius)


func _distance_to(point: Vector3) -> float:
	return Vector2(point.x - impact.origin.x, point.z - impact.origin.z).length()


## Velocidade da planta quebrada em point: deitada para fora da linha do golpe (o estouro vem de
## cima, e empurrar para baixo deixaria a árvore arrancada de pé), com um pouco de subida.
func fling_velocity(point: Vector3, energy: float) -> Vector3:
	if impact.is_cut():
		return impact.push_direction_at(point) * CUT_SLIDE_SPEED

	var away: Vector3 = point - impact.nearest_point_to(point)
	var speed: float = clampf(
		FLING_BASE + sqrt(maxf(energy, 0.0)) * FLING_PER_ROOT_ENERGY, FLING_BASE, FLING_MAX
	)

	away.y = 0.0

	if away.length_squared() < 0.0001:
		away = Vector3.FORWARD

	return away.normalized() * speed + Vector3.UP * speed * FLING_LIFT


static func _outward(jobs_by_ring: Dictionary[int, Array]) -> Array[Callable]:
	var rings: Array = jobs_by_ring.keys()
	var jobs: Array[Callable] = []

	rings.sort()

	for ring: int in rings:
		jobs.append_array(jobs_by_ring[ring])

	return jobs
