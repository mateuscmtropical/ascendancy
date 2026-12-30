class_name TravelLanding
extends RefCounted
## Onde o herói pousa quando o mapa o manda para um ponto (OpenWorld.travel_to): o lugar livre mais
## perto dali, no chão e plano, e não no telhado, na torre ou na encosta. Como a viagem rápida do
## Skyrim, que deixa na porta e não em cima da cidade.

## Espiral de procura: quantos pontos, o passo (metros) e o giro (ângulo de ouro) entre eles.
const TRIES: int = 160
const STEP: float = 3.5
const TURN: float = 2.39996
## De quão alto procura o chão, e a diferença até ele que ainda é calçada ou degrau, não telhado.
const LOOK_FROM: float = 60.0
const LOOK_BELOW: float = 3.0
const FLAT_NORMAL: float = 0.85
const HIGHEST_STEP: float = 1.2
## Folga acima do chão para o corpo não nascer preso nele.
const CLEARANCE: float = 0.3
const FLOOR_STEPS: int = 20


## O lugar livre mais perto de spot (x, z); ground dá a altura do chão em (x, z). Sem nenhum à
## volta, o próprio spot.
static func near(space: PhysicsDirectSpaceState3D, spot: Vector2, ground: Callable) -> Vector3:
	for attempt in TRIES:
		var away: Vector2 = Vector2.from_angle(attempt * TURN) * sqrt(attempt) * STEP
		var place: Vector3 = _standing_at(space, spot + away, ground)

		if place.is_finite():
			return place

	return Vector3(spot.x, ground.call(spot.x, spot.y) + CLEARANCE, spot.y)


## Há chão logo abaixo de here, dentro de casa e de masmorra também? Espera uns passos de física: a
## colisão de um pedaço novo só vale depois dele.
static func finds_floor(world: World3D, here: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		here + Vector3.UP * CLEARANCE, here + Vector3.DOWN * HIGHEST_STEP, PlayerCamera.AIM_MASK
	)

	for _step in FLOOR_STEPS:
		await (Engine.get_main_loop() as SceneTree).physics_frame

		if not world.direct_space_state.intersect_ray(ray).is_empty():
			return true

	return false


## Onde se fica de pé em spot; Vector3.INF em cima de construção, encosta ou sem chão.
static func _standing_at(
	space: PhysicsDirectSpaceState3D, spot: Vector2, ground: Callable
) -> Vector3:
	var height: float = ground.call(spot.x, spot.y)
	var here: Vector3 = Vector3(spot.x, height, spot.y)
	var hit: Dictionary = space.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			here + Vector3.UP * LOOK_FROM, here + Vector3.DOWN * LOOK_BELOW, PlayerCamera.AIM_MASK
		)
	)

	if hit.is_empty() or hit["normal"].y < FLAT_NORMAL:
		return Vector3.INF

	if absf(hit["position"].y - height) > HIGHEST_STEP:
		return Vector3.INF

	return hit["position"] + Vector3.UP * CLEARANCE
