class_name WildsFloraHit
extends RefCounted
## Um impacto (Impact) visto pelas plantas do mundo gerado (WildsBreakables): se alcança a planta,
## quanta energia chega nela e se a magia é de fogo e queima ali.

## Voo do que quebra (m/s): base, ganho pela raiz da energia, teto e fração de subida.
const FLING_BASE: float = 2.5
const FLING_PER_ROOT_ENERGY: float = 0.25
const FLING_MAX: float = 12.0
const FLING_LIFT: float = 0.35

var impact: Impact
## Até onde a magia de fogo queima (0 se não é de fogo).
var fire_reach: float


func _init(strike: Impact, fire_reach_meters: float) -> void:
	impact = strike
	fire_reach = fire_reach_meters


## O pé da planta (x, z do mundo) está a até reach metros da linha do golpe?
func reaches(spot: Vector2, reach: float) -> bool:
	var ground: Vector3 = Vector3(spot.x, impact.origin.y, spot.y)
	var nearest: Vector3 = impact.nearest_point_to(ground)

	return Vector2(nearest.x, nearest.z).distance_squared_to(spot) <= reach * reach


## Energia que chega na planta em placed (pé no mundo) de altura height: no corte, na altura da
## lâmina (só se ela passa pela planta); no golpe redondo, no tronco.
func energy_on(placed: Transform3D, height: float) -> float:
	var base: float = placed.origin.y
	var strike_height: float = (
		clampf(impact.origin.y, base, base + height)
		if impact.is_cut()
		else base + minf(WildsBreakables.STRIKE_HEIGHT, height * 0.5)
	)

	return impact.energy_at(Vector3(placed.origin.x, strike_height, placed.origin.z))


## A magia de fogo queima o ponto?
func burns(point: Vector3) -> bool:
	var offset: Vector2 = Vector2(point.x - impact.origin.x, point.z - impact.origin.z)

	return fire_reach > 0.0 and offset.length() <= fire_reach


## Velocidade da planta quebrada em point: deitada para fora da linha do golpe (o estouro vem de
## cima, e empurrar para baixo deixaria a árvore arrancada de pé), com um pouco de subida.
func fling_velocity(point: Vector3, energy: float) -> Vector3:
	var away: Vector3 = point - impact.nearest_point_to(point)
	var speed: float = clampf(
		FLING_BASE + sqrt(maxf(energy, 0.0)) * FLING_PER_ROOT_ENERGY, FLING_BASE, FLING_MAX
	)

	away.y = 0.0

	if away.length_squared() < 0.0001:
		away = Vector3.FORWARD

	return away.normalized() * speed + Vector3.UP * speed * FLING_LIFT
