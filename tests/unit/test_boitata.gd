extends GutTest
## O Boitatá em cena (features/mobs/boitata.tscn): modelo leve com a espinha de ossos, corpo do
## tamanho certo deitado no chão, couro que as magias acertam e marcas de lava só dele.

const BOITATA_SCENE: PackedScene = preload("res://features/mobs/boitata.tscn")
const MULA_SCENE: PackedScene = preload("res://features/mobs/mula_sem_cabeca.tscn")
const MAX_TRIANGLES: int = 30000
const MAX_TEXTURE_SIDE: int = 2048
const LENGTH_RANGE: Vector2 = Vector2(12.0, 16.0)
const GROUND_HEIGHT: float = 3.0
const FRAME: float = 1.0 / 60.0

var _boitata: Boitata
var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)
	_prey.global_position = Vector3(0.0, GROUND_HEIGHT, 5000.0)
	_boitata = BOITATA_SCENE.instantiate() as Boitata
	_boitata.ground = func(_x: float, _z: float) -> float: return GROUND_HEIGHT
	_boitata.prey = _prey
	add_child_autofree(_boitata)


func test_the_model_is_light() -> void:
	var mesh: Mesh = (_boitata.find_child(Boitata.MESH_NAME) as MeshInstance3D).mesh
	var triangles: int = 0

	for surface in mesh.get_surface_count():
		@warning_ignore("integer_division")
		triangles += mesh.surface_get_array_index_len(surface) / 3

	assert_between(mesh.get_surface_count(), 1, 2)
	assert_between(triangles, 5000, MAX_TRIANGLES)

	for texture: Texture2D in [
		_boitata.body_material.get_shader_parameter("albedo_texture"),
		_boitata.body_material.get_shader_parameter("normal_texture"),
	]:
		assert_between(texture.get_width(), 256, MAX_TEXTURE_SIDE)


func test_the_body_is_as_long_as_a_giant_snake() -> void:
	var length: float = _boitata.body.distances[_boitata.body.distances.size() - 1]

	assert_between(length, LENGTH_RANGE.x * 0.9, LENGTH_RANGE.y, "head joint to last tail bone")
	assert_eq(_boitata.body.positions.size(), 25, "head + 24 spine bones")


func test_it_lies_on_the_ground_it_was_given() -> void:
	var body: BoitataBody = _boitata.body

	for frame in 30:
		_boitata._process(FRAME)

	for bone in range(Boitata.NECK_BONES, body.positions.size()):
		var belly: float = body.positions[bone].y - body.heights[bone]

		assert_almost_eq(belly, GROUND_HEIGHT, 0.03, "bone %d" % bone)

	assert_gt(
		body.positions[0].y, GROUND_HEIGHT + body.heights[0], "the head is held off the floor"
	)


func test_bones_keep_their_spacing_through_a_whole_fight() -> void:
	var worst: float = 0.0

	_prey.global_position = _boitata.chest_point() + Vector3(8.0, 0.0, 26.0)

	for frame in 1500:
		_boitata._process(FRAME)
		worst = maxf(worst, _boitata.body.worst_spacing_error())

	assert_true(_boitata.brain.is_fighting(), "it went for the prey")
	assert_lt(worst, 0.12, "no stretched or squashed segment (m) in alert, chase and attacks")


func test_a_spell_on_the_body_staggers_it() -> void:
	var middle: Vector3 = _boitata.body.positions[14]

	Destruction.strike(Impact.new(middle + Vector3(1.0, 0.4, 0.0), Vector3.LEFT, 5.0, 900.0), _prey)

	assert_eq(_boitata.brain.state, BoitataBrain.State.STAGGER)


func test_a_spell_far_away_does_not() -> void:
	var far: Vector3 = _boitata.chest_point() + Vector3(60.0, 0.0, 0.0)

	Destruction.strike(Impact.new(far, Vector3.LEFT, 5.0, 900.0), _prey)

	assert_eq(_boitata.brain.state, BoitataBrain.State.REST)


## Ele só conhece o chão: sem arrombar, atravessava a parede das casas como fantasma.
func test_fighting_it_smashes_the_wall_in_its_way() -> void:
	var wall: BlockRuin = BlockRuin.new()
	var brick: BreakablePiece

	add_child_autofree(wall)
	brick = wall.find_children("*", "BreakablePiece", true, false)[0]
	wall.global_position += _boitata.chest_point() + Vector3.UP - brick.global_position
	await wait_physics_frames(2)
	_boitata.brain.state = BoitataBrain.State.CHASE
	_boitata._physics_process(FRAME)
	await wait_physics_frames(2)

	assert_gt(_loose_in(wall), 0)


func _loose_in(wall: Node) -> int:
	var pieces: Array[Node] = wall.find_children("*", "BreakablePiece", true, false)

	return pieces.filter(func(piece: BreakablePiece) -> bool: return piece.is_loose).size()


func test_spells_can_aim_at_its_hide() -> void:
	var hide: BoitataHide = _boitata.get_node("Hide")

	assert_ne(hide.collision_layer & Destruction.BREAKABLE_LAYER, 0, "fireball and aim see it")
	assert_eq(hide.collision_layer & 1, 0, "not world: the player camera does not hit it")
	assert_gt(hide.get_child_count(), 8, "spheres along the body")


func test_fire_dims_when_it_is_staggered() -> void:
	var calm_burn: float

	for frame in 60:
		_boitata._process(FRAME)

	calm_burn = _boitata.get_burn()
	_boitata.brain.take_hit(3000.0, _boitata.chest_point() + Vector3(5.0, 0.0, 0.0))

	for frame in 60:
		_boitata._process(FRAME)

	assert_lt(_boitata.get_burn(), calm_burn - 0.2)


## Regressão: as marcas de lava eram sub-recursos divididos por todas as instâncias da cena (um
## bicho apagava e movia as marcas do outro).
func test_each_creature_owns_its_lava_marks() -> void:
	var mula: Node3D = MULA_SCENE.instantiate()
	var other_mula: Node3D = MULA_SCENE.instantiate()
	var mine: MultiMeshInstance3D = _boitata.find_child("LavaMarks").get_node("Stains")
	var hers: MultiMeshInstance3D
	var other: MultiMeshInstance3D

	add_child_autofree(mula)
	add_child_autofree(other_mula)
	hers = mula.find_child("LavaMarks").get_node("Stains")
	other = other_mula.find_child("LavaMarks").get_node("Stains")

	assert_ne(mine.multimesh, hers.multimesh)
	assert_ne(hers.multimesh, other.multimesh, "two of the same creature too")
	assert_ne(
		(hers.get_parent() as LavaMarks).stain_material,
		(other.get_parent() as LavaMarks).stain_material
	)


## Regressão: a pose ignorava a orientação de repouso dos ossos e a malha saía torcida de lado.
func test_lying_straight_ahead_it_keeps_the_shape_it_was_modelled_in() -> void:
	var skeleton: Skeleton3D = _boitata.find_child("Skeleton3D") as Skeleton3D
	var bone: int = skeleton.find_bone("Spine20")
	var rest: Basis = skeleton.get_bone_rest(bone).basis
	var posed: Basis = skeleton.get_bone_pose(bone).basis.orthonormalized()

	assert_gt(posed.y.dot(rest.y), 0.99, "back of the bone where the model has it")
	assert_gt(posed.z.dot(rest.z), 0.99, "length of the bone where the model has it")


func test_bite_stays_closed_and_the_throat_releases_after_inhaling() -> void:
	var brain := _boitata.brain
	brain.state = BoitataBrain.State.STRIKE
	for time in [0.0, Boitata.BITE_SECONDS, 0.23]:
		brain.seconds_in_state = time
		assert_eq(BoitataBody.gape(brain, 1.0, Boitata.BITE_SECONDS), 1.0 if time == 0.0 else 0.0)
	var body := _boitata.body
	brain.state = BoitataBrain.State.INHALE
	brain.seconds_in_state = 0.85
	var full := body.throat(brain, body.neck_length * 0.5)
	assert_gt(full, 0.1)
	assert_eq(body.throat(brain, 0.0), 0.0)
	brain.state = BoitataBrain.State.BREATH
	brain.seconds_in_state = 0.0
	assert_eq(body.throat(brain, body.neck_length * 0.5), full)
	brain.seconds_in_state = 0.7
	assert_eq(body.throat(brain, body.neck_length * 0.5), 0.0)
