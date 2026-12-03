extends GutTest

const FRAMES_PER_TICK: int = 10
const FIRE_RADIUS: float = 12.0

var _ground: BlastGround
var _fire: FireGrid


class MeasuredGround:
	extends BlastGround

	var heights_asked: int = 0

	func height_at(world_point: Vector3) -> float:
		heights_asked += 1

		return super(world_point)


func before_each() -> void:
	_ground = BlastGround.new()
	_ground.size = 48.0
	_ground.vertices_per_meter = 2
	_ground.has_grass = false
	_fire = FireGrid.new()
	_fire.ground = _ground
	_fire.random_seed = 7
	add_child_autofree(_ground)
	add_child_autofree(_fire)
	_fire.ignite(Vector3.ZERO, FIRE_RADIUS)

	while not _fire._kindling.is_empty():
		_fire._kindle()


## Um fogo de explosão tem milhares de células: todas no mesmo quadro davam um soluço a cada tique.
func test_a_big_fire_burns_a_share_of_its_cells_each_frame() -> void:
	var lit: int = _fire.burning_cell_count()
	var share: int = ceili(lit / float(FRAMES_PER_TICK)) + 1
	var most_in_a_frame: int = 0

	for frame in FRAMES_PER_TICK - 1:
		var before: PackedFloat32Array = _fire._seconds_left.duplicate()

		_fire.advance(FireGrid.TICK_SECONDS / FRAMES_PER_TICK)
		most_in_a_frame = maxi(most_in_a_frame, _burnt_since(before))

	assert_gt(lit, 300, "fogo grande")
	assert_between(most_in_a_frame, 1, share)


func test_frames_or_one_step_burn_every_cell_once_per_tick() -> void:
	var before: PackedFloat32Array = _fire._seconds_left.duplicate()
	var cells: Array = _fire._burning.keys()

	for frame in FRAMES_PER_TICK + 1:
		_fire.advance(FireGrid.TICK_SECONDS / FRAMES_PER_TICK)

	for cell_index: int in cells:
		assert_between(
			before[cell_index] - _fire._seconds_left[cell_index],
			FireGrid.TICK_SECONDS * 0.9,
			FireGrid.TICK_SECONDS * 2.1
		)

	_fire.advance(120.0)

	assert_eq(_fire.burning_cell_count(), 0, "o fogo morre sozinho")


func test_restoring_in_the_middle_of_a_tick_forgets_its_cells() -> void:
	_fire.advance(FireGrid.TICK_SECONDS * 0.5)
	_fire.restore()
	_fire.advance(FireGrid.TICK_SECONDS)

	assert_eq(_fire.burning_cell_count(), 0)
	assert_eq(Array(_fire._seconds_left).min(), 0.0, "nenhuma célula apagada continua queimando")


## O fogo do estouro cheio tenta 400 células por quadro e quase todas já estão queimadas pela
## explosão: a altura do chão (a conta cara) é só de quem acende.
func test_a_cell_that_does_not_light_never_asks_the_height() -> void:
	var ground: MeasuredGround = MeasuredGround.new()
	var fire: FireGrid = FireGrid.new()
	var lit: int

	ground.size = 48.0
	ground.vertices_per_meter = 2
	ground.has_grass = false
	fire.ground = ground
	fire.random_seed = 7
	add_child_autofree(ground)
	add_child_autofree(fire)
	ground.scorch(Vector3.ZERO, FIRE_RADIUS * 0.8, 1.0)
	ground.heights_asked = 0
	fire.ignite(Vector3.ZERO, FIRE_RADIUS)

	while not fire._kindling.is_empty():
		fire._kindle()

	lit = fire.burning_cell_count()
	assert_between(lit, 50, 400, "só a borda ainda verde acende")
	assert_eq(ground.heights_asked, lit)


## Células que queimaram neste passo (as que já estavam acesas e perderam tempo).
func _burnt_since(before: PackedFloat32Array) -> int:
	var burnt: int = 0

	for cell_index in before.size():
		burnt += 1 if _fire._seconds_left[cell_index] < before[cell_index] else 0

	return burnt
