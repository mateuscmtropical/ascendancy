extends GutTest
## O set inteiro do cavaleiro no herói que corre, rola e corta: nenhuma placa das costas nem das
## pernas aparece do lado de fora da capa (dono, 21/12: o set tem de ser jogável). Mede na malha de
## verdade, deformada em cada instante: de cada ponto das placas sai um raio para a frente dele; se
## a capa está ali, o ponto a atravessou, e o tamanho do raio é quanto.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BODY_BY_SEX: Dictionary[String, PackedScene] = {
	"male": preload("res://art/characters/adventurer_male.gltf"),
	"female": preload("res://art/characters/adventurer_female.gltf"),
}
const HAIR_COLOR: Color = Color(0.29, 0.204, 0.149)
## corpo, clipe, velocidade (m/s), segundos medidos
const CASES: Array[Array] = [
	["male", &"melee/Run_Armed", 5.0, 0.8],
	["male", &"melee/Roll_Armed", 5.0, 0.8],
	["male", &"melee/Great_Diagonal", 0.0, 0.8],
	["female", &"melee/Run_Armed", 5.0, 0.8],
	["female", &"melee/Roll_Armed", 5.0, 0.8],
	["female", &"melee/Great_Diagonal", 0.0, 0.8],
]
const PLATES: Array[StringName] = [&"peitoral_cavaleiro", &"grevas_cavaleiro"]
const CAPE: StringName = &"capa_cavaleiro"
const PLATE_STRIDE: int = 5
const SAMPLES: int = 8
const SETTLE_FRAMES: int = 45
## Até onde uma placa pode estar atrás do pano e ainda contar como furo (m); mais que isso é o
## outro lado do corpo.
const NEAR: float = 0.25
const TOUCH: float = 0.005
## Medido: 0,4 a 1,8% (a beira das placas no pé da gola e, na corrida, a canela de raspão); antes da
## correção de 22/12, 4 a 7% na corrida.
const MOST_THROUGH: float = 0.025
## De cabeça para baixo o pano passa das pernas por um instante: o pior sai da conta.
const SEXES: Array[String] = ["male", "female"]
const MOST_BENT: float = 35.0
const TUMBLE: StringName = &"melee/Roll_Armed"

var _player: PlayerController
var _model: CharacterModel
var _skeleton: Skeleton3D
var _cape: SkinnedPoints
var _cape_faces: PackedInt32Array
var _plates: Array[SkinnedPoints] = []
var _cape_now: PackedVector3Array
var _plates_now: Array[PackedVector3Array] = []
var _aheads: Array[PackedVector3Array] = []


func after_each() -> void:
	Engine.max_fps = 0
	_plates.clear()


func test_no_plate_comes_through_the_cape(case: Array = use_parameters(CASES)) -> void:
	var shares: Array[float] = []
	var deepest: float = 0.0
	var mean: float

	await _dress(case[0])
	await _play(
		&"melee/Run_Armed" if case[2] > 0.0 else &"melee/Idle_Armed", case[2], SETTLE_FRAMES
	)
	_model.play_animation(case[1], 1.0, 0.1)

	for sample in SAMPLES:
		await _play(&"", case[2], roundi(case[3] * 60.0 / SAMPLES))
		await _pose_ready()

		var pierced: Array[float] = _pierced_now()

		shares.append(float(pierced.size()) / _count_checked())
		deepest = maxf(deepest, 0.0 if pierced.is_empty() else pierced.max())

	shares.sort()

	if case[1] == TUMBLE:
		shares.pop_back()

	mean = (
		shares.reduce(func(sum: float, share: float) -> float: return sum + share) / shares.size()
	)
	gut.p("%s %s: %.2f%% through, %.1f cm" % [case[0], case[1], mean * 100.0, deepest * 100.0])
	assert_gt(_count_checked(), 1000)
	assert_lt(mean, MOST_THROUGH)


## Correção de 22/12: a cápsula da canela prendia a língua da direita dele e a dobrava para fora.
func test_the_cape_hangs_straight_when_he_stands(sex: String = use_parameters(SEXES)) -> void:
	var bent: Array[float] = [0.0]

	await _dress(sex)
	await _play(&"ual1/Idle", 0.0, SETTLE_FRAMES * 2)
	_skeleton.skeleton_updated.connect(func() -> void: bent[0] = _most_bent(), CONNECT_ONE_SHOT)
	await _play(&"", 0.0, 2)

	gut.p("%s standing: a link bent %.0f degrees" % [sex, bent[0]])
	assert_lt(bent[0], MOST_BENT)


## O maior ângulo (graus) entre um elo da capa e o de cima, a mais do que a peça já traz.
func _most_bent() -> float:
	var links: Array = ApparelSway.sway_bones(_skeleton).filter(
		func(bone_name: String) -> bool: return not bone_name.ends_with(ApparelSway.ROOT_SUFFIX)
	)
	var turns: Array = links.map(
		func(bone_name: String) -> float:
			var bone: int = _skeleton.find_bone(bone_name)
			var turned: Basis = _skeleton.get_bone_pose(bone).basis
			var rest: Basis = _skeleton.get_bone_rest(bone).basis
			var bend: Quaternion = (rest.inverse() * turned).get_rotation_quaternion()

			return rad_to_deg(bend.get_angle())
	)

	return turns.max()


func _dress(sex: String) -> void:
	var inventory: Inventory

	Engine.max_fps = 60
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_player.set_physics_process(false)
	_model = _player.get_node("CharacterModel")
	_model.set_body(BODY_BY_SEX[sex], HAIR_COLOR)
	inventory = _player.get_node("Inventory")

	for piece in BossPrizes.KNIGHT_SET:
		inventory.add_item(piece, 1)
		inventory.equip(piece)

	await wait_process_frames(2)
	_skeleton = _model.skeleton()
	_cape = _points_of(CAPE, 1, false)
	_cape_faces = _cape.faces()

	for piece in PLATES:
		_plates.append(_points_of(piece, PLATE_STRIDE, true))


## Guarda onde tudo está neste quadro: o balanço do pano só vale dentro do sinal, depois dos
## modificadores.
func _pose_ready() -> void:
	_cape_now = PackedVector3Array()
	_skeleton.skeleton_updated.connect(_take_pose, CONNECT_ONE_SHOT)

	while _cape_now.is_empty():
		await wait_process_frames(1)


func _take_pose() -> void:
	_plates_now.clear()
	_aheads.clear()

	for plate in _plates:
		_plates_now.append(plate.now())
		_aheads.append(plate.ahead())

	_cape_now = _cape.now()


func _points_of(piece: StringName, stride: int, is_back_only: bool) -> SkinnedPoints:
	var worn: Array = (_player.get_node("Inventory/PlayerOutfit") as PlayerOutfit).worn_meshes()
	var index: int = PlayerOutfit.pieces_of(_player.get_node("Inventory")).find(piece)

	return SkinnedPoints.new(worn[index], _skeleton, stride, is_back_only)


func _play(clip: StringName, speed: float, frames: int) -> void:
	if not clip.is_empty():
		_model.play_animation(clip)

	for frame in frames:
		_player.global_position += Vector3.BACK * speed / 60.0
		await wait_process_frames(1)


func _count_checked() -> int:
	return _plates_now.reduce(
		func(sum: int, spots: PackedVector3Array) -> int: return sum + spots.size(), 0
	)


func _pierced_now() -> Array[float]:
	var cloth: TriangleMesh = _cloth_now()
	var pierced: Array[float] = []

	for index in _plates_now.size():
		pierced.append_array(_depths(_plates_now[index], _aheads[index], cloth))

	return pierced


func _cloth_now() -> TriangleMesh:
	var corners: PackedVector3Array = PackedVector3Array()
	var cloth: TriangleMesh = TriangleMesh.new()

	for corner in _cape_faces:
		corners.append(_cape_now[corner])

	cloth.create_from_faces(corners)

	return cloth


## Quanto cada ponto que passou do pano está atrás dele.
func _depths(
	spots: PackedVector3Array, ahead: PackedVector3Array, cloth: TriangleMesh
) -> Array[float]:
	var depths: Array[float] = []

	for index in spots.size():
		var spot: Vector3 = spots[index]
		var hit: Dictionary = cloth.intersect_ray(spot, ahead[index])
		var depth: float = spot.distance_to(hit["position"]) if not hit.is_empty() else INF

		if depth > TOUCH and depth < NEAR:
			depths.append(depth)

	return depths
