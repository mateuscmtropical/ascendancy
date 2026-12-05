extends GutTest
## O rastejar do Boitatá diante de tronco e pedra: o ponto-guia contorna em vez de atravessar.

const FRAME: float = 1.0 / 60.0
const SECONDS: int = 20
const HUNT_SPEED: float = 6.0
const FAR_TARGET: Vector3 = Vector3(40.0, 0.0, 0.0)
## (x, z, raio) um pouco fora do eixo: de frente exato, nada decide o lado.
const TREE: Vector3 = Vector3(12.0, 0.2, 0.8)


func test_without_blockers_the_guide_walks_straight_through_the_tree() -> void:
	var gait: BoitataGait = BoitataGait.new(Vector3.ZERO, Vector3.RIGHT)
	var closest: float = _walk_past_the_tree(gait)

	assert_lt(closest, TREE.z, "sem o dado, atravessa o tronco")


func test_guide_keeps_the_clearance_and_still_gets_past_the_tree() -> void:
	var gait: BoitataGait = BoitataGait.new(Vector3.ZERO, Vector3.RIGHT)
	var closest: float
	var wanted: float = TREE.z + BoitataGait.BLOCKER_CLEARANCE

	gait.blockers = func(_point: Vector3) -> PackedVector3Array: return PackedVector3Array([TREE])
	closest = _walk_past_the_tree(gait)

	assert_gte(closest, wanted - 0.01, "nunca entra na folga do tronco")
	assert_gt(gait.position.x, TREE.x + 4.0, "contornou e seguiu para o alvo")


func test_a_blocker_far_from_the_path_changes_nothing() -> void:
	var straight: BoitataGait = BoitataGait.new(Vector3.ZERO, Vector3.RIGHT)
	var aware: BoitataGait = BoitataGait.new(Vector3.ZERO, Vector3.RIGHT)
	var distant: Vector3 = Vector3(12.0, 20.0, 0.8)

	aware.blockers = func(_point: Vector3) -> PackedVector3Array:
		return PackedVector3Array([distant])
	_walk_past_the_tree(straight)
	_walk_past_the_tree(aware)

	assert_eq(aware.position, straight.position)


## Dois troncos a 2,5 m um do outro com o alvo bem no meio do vão: com a folga cheia de cada um os
## dois círculos se empurravam e o guia ficava preso na boca do vão para sempre.
func test_guide_squeezes_through_a_gap_between_two_trunks_instead_of_jamming() -> void:
	var gait: BoitataGait = BoitataGait.new(Vector3.ZERO, Vector3.RIGHT)
	var pair: PackedVector3Array = PackedVector3Array(
		[Vector3(12.0, 1.25, 0.4), Vector3(12.0, -1.25, 0.4)]
	)

	gait.blockers = func(_point: Vector3) -> PackedVector3Array: return pair
	_walk_past_the_tree(gait)

	assert_gt(gait.position.x, TREE.x + 4.0, "passou pelo vão")


## Anda SECONDS segundos até o alvo e devolve a menor distância do guia ao centro da árvore.
func _walk_past_the_tree(gait: BoitataGait) -> float:
	var closest: float = INF

	for frame in SECONDS * 60:
		gait.advance(FRAME, FAR_TARGET, HUNT_SPEED)
		closest = minf(
			closest, Vector2(gait.position.x - TREE.x, gait.position.z - TREE.y).length()
		)

	return closest
