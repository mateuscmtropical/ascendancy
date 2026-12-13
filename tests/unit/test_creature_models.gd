extends GutTest
## Os modelos dos bichos de luta do primeiro andar (art/creatures/<espécie>/<espécie>.glb): o que o
## CreatureBody espera deles. Espécie cujo modelo ainda não foi entregue é pulada.

const MODEL_PATH: String = "res://art/creatures/%s/%s.glb"
const BASE_CLIPS: Array[String] = ["Idle", "Walk", "Run", "Attack", "Hit", "Death"]
const EXTRA_CLIPS_BY_SPECIES: Dictionary[String, Array] = {"goblin": ["Shoot"]}
const LOOPING_CLIPS: Array[String] = ["Idle", "Walk", "Run"]
const HEIGHT_BY_SPECIES: Dictionary[String, float] = {
	"boar": 0.95,
	"wolf": 0.85,
	"slime_blob": 0.9,
	"slime": 0.9,
	"goblin_ragged": 1.1,
	"goblin": 1.2,
	# propostas à espera do dono (a gosma montinho, o lobo cinzento): mesmas exigências
	"slime_blob": 0.9,
	"wolf_grey": 0.85,
}
const HEIGHT_TOLERANCE: float = 0.1
const GROUND_TOLERANCE: float = 0.03
## O corpo morto tem de acabar deitado: o ponto mais alto abaixo desta parte da altura em pé.
const LYING_SHARE: float = 0.65
## O aviso do golpe (CreatureStats.WINDUP_BY_SPECIES) cabe dentro do clipe Attack.
const LONGEST_WINDUP: float = 0.55
const LEAST_LUNGE: float = 0.05
## Passeio e caça de cada espécie (CreatureStats.SPEED_BY_SPECIES, m/s): o jogo leva o corpo nessas
## velocidades e os clipes Walk e Run são no lugar, então o pé no chão tem de ir para trás na mesma
## velocidade ou patina. 0 = passo sem pé no chão (o pulo da gosma; a gosma montinho não tem pés).
const GAIT_SPEEDS_BY_SPECIES: Dictionary[String, Vector2] = {
	"boar": Vector2(1.0, 6.5),
	"wolf": Vector2(1.4, 7.5),
	"slime_blob": Vector2(0.0, 0.0),
	"slime": Vector2(1.5, 0.0),
	"goblin_ragged": Vector2(1.4, 5.2),
	"goblin": Vector2(1.3, 5.0),
	"slime_blob": Vector2(0.0, 0.0),
	"wolf_grey": Vector2(1.4, 7.5),
}
const FOOT_BONES: Array[String] = [
	"forefoot.L", "forefoot.R", "hindfoot.L", "hindfoot.R", "foot.L", "foot.R"
]
const GAIT_TOLERANCE: float = 0.15
## Pé a menos disto do ponto mais baixo dele no ciclo está no chão.
const STANCE_BAND: float = 0.012
const KEY_SECONDS: float = 1.0 / 30.0
## Ossos de cada perna ou braço (o nome sem o lado). Pele presa a duas pernas estica numa lâmina
## quando as patas se afastam (o lobo descansa com uma pata encostada na outra).
const LEG_BY_BONE_STEM: Dictionary[String, String] = {
	"shoulder": "front",
	"arm": "front",
	"hand": "front",
	"forearm": "front",
	"pastern": "front",
	"forefoot": "front",
	"thigh": "hind",
	"shin": "hind",
	"hock": "hind",
	"hindfoot": "hind",
	"foot": "hind",
}
const LEAST_HOLD: float = 0.02
## Ossos do rabo, da raiz à ponta. Rabo de um ou dois ossos gira inteiro feito vara no bote.
const TAIL_BONES: Array[String] = ["tail", "tail_tip", "tail_end"]
## Quanto o ângulo entre a raiz e a ponta do rabo muda, no mínimo, ao longo do Attack (graus).
const LEAST_TAIL_WHIP: float = 8.0
## Aresta que no Walk passa deste tanto do comprimento em descanso (e desta medida) foi puxada: a
## perna que solta a barriga numa faixa estreita arranca dela uma folha chapada a cada passo.
const STRETCH_RATIO: float = 2.5
const LEAST_STRETCHED_LENGTH: float = 0.05
const STRETCH_MOMENTS: int = 6
## Cantos de triângulo com aresta puxada que o pior instante do Walk pode ter (o lobo de faixa
## estreita tinha 114; os quatro modelos de hoje ficam entre 6 e 62).
const MOST_STRETCHED_CORNERS: int = 80
## O slime grande nunca abre o braço de lado no Attack além disto (a parte de lado da direção do
## braço: 1 é a pose de descanso do esqueleto, de braços em T; pendurado ele fica em 0,62 e o
## golpe antigo, de braços abertos, chegava a 0,97).
const MOST_ARM_OPEN: float = 0.88
const ARM_BONES: Array[String] = ["arm.L", "arm.R"]

## A gosma é um montinho de geleia sem membros: a largura é pelo menos esta parte da altura.
const LEAST_BLOB_WIDTH_SHARE: float = 0.85
## Quanto o queixo do lobo proposto gira, no mínimo, entre aberto e fechado no Attack (graus).
const LEAST_JAW_SWING: float = 20.0

## A gosma é um montinho de geleia sem membros: a largura é pelo menos esta parte da altura.
const LEAST_BLOB_WIDTH_SHARE: float = 0.85
## Quanto o queixo do lobo proposto gira, no mínimo, entre aberto e fechado no Attack (graus).
const LEAST_JAW_SWING: float = 20.0

## A gosma é um montinho de geleia sem membros: a largura é pelo menos esta parte da altura.
const LEAST_BLOB_WIDTH_SHARE: float = 0.85
## Quanto o queixo do lobo proposto gira, no mínimo, entre aberto e fechado no Attack (graus).
const LEAST_JAW_SWING: float = 20.0

var _model: Node3D
var _player: AnimationPlayer


func test_every_model_has_the_clips_the_creature_plays() -> void:
	for species: String in HEIGHT_BY_SPECIES:
		if not _open(species):
			continue

		for clip: String in BASE_CLIPS + EXTRA_CLIPS_BY_SPECIES.get(species, []):
			assert_true(_player.has_animation(clip), "%s has the clip %s" % [species, clip])


func test_only_the_gaits_and_the_idle_loop() -> void:
	for species: String in HEIGHT_BY_SPECIES:
		if not _open(species):
			continue

		for clip: String in _player.get_animation_list():
			var loops: bool = _player.get_animation(clip).loop_mode != Animation.LOOP_NONE

			assert_eq(loops, clip in LOOPING_CLIPS, "%s %s loop" % [species, clip])


func test_the_model_stands_on_the_origin_at_its_size() -> void:
	for species: String in HEIGHT_BY_SPECIES:
		if not _open(species):
			continue

		var box: AABB = _posed_box("Idle", 0.0)

		assert_almost_eq(box.position.y, 0.0, GROUND_TOLERANCE, "%s feet on the ground" % species)
		assert_almost_eq(
			box.end.y, HEIGHT_BY_SPECIES[species], HEIGHT_TOLERANCE, "%s height" % species
		)


## O bicho olha para +Z: no meio do Attack o corpo foi para a frente.
func test_the_attack_drives_the_body_forward() -> void:
	for species: String in HEIGHT_BY_SPECIES:
		if not _open(species):
			continue

		var seconds: float = _player.get_animation("Attack").length * 0.5
		var start: float = _posed_box("Attack", 0.0).get_center().z
		var strike: float = _posed_box("Attack", seconds).get_center().z

		assert_gt(strike, start + LEAST_LUNGE, "%s strikes toward +Z" % species)


func test_the_dead_body_ends_lying_on_the_ground() -> void:
	for species: String in HEIGHT_BY_SPECIES:
		if not _open(species):
			continue

		var seconds: float = _player.get_animation("Death").length
		var box: AABB = _posed_box("Death", seconds)
		var limit: float = HEIGHT_BY_SPECIES[species] * LYING_SHARE

		assert_lt(box.end.y, limit, "%s lies low when dead" % species)
		assert_almost_eq(box.position.y, 0.0, GROUND_TOLERANCE, "%s dead on the ground" % species)


## A gosma do jogo é um homenzinho verde em pé (braços, pernas, mais alto que largo).
## A proposta é um montinho.
func test_the_proposed_slime_is_a_blob_without_limbs() -> void:
	if not _open("slime_blob"):
		return

	var skeleton: Skeleton3D = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	var box: AABB = _posed_box("Idle", 0.0)

	for bone in skeleton.get_bone_count():
		assert_eq(_leg_of(skeleton.get_bone_name(bone)), "", skeleton.get_bone_name(bone))

	assert_gt(box.size.x, box.size.y * LEAST_BLOB_WIDTH_SHARE, "slime as wide as it is tall")
	assert_gt(box.size.z, box.size.y * LEAST_BLOB_WIDTH_SHARE, "slime as long as it is tall")


## O lobo do jogo não tem osso no queixo (a boca vem meio aberta do modelo e não morde).
func test_the_proposed_wolf_opens_its_jaw_and_bites() -> void:
	if not _open("wolf_grey"):
		return

	var skeleton: Skeleton3D = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	var jaw: int = skeleton.find_bone("jaw")
	var widest: float = 0.0
	var rest: Quaternion

	assert_gt(jaw, -1, "wolf_grey has a jaw bone")
	_player.play("Attack")
	_player.seek(0.0, true)
	rest = skeleton.get_bone_pose_rotation(jaw)

	for key in roundi(_player.get_animation("Attack").length / KEY_SECONDS) + 1:
		_player.seek(key * KEY_SECONDS, true)
		widest = maxf(widest, rad_to_deg(rest.angle_to(skeleton.get_bone_pose_rotation(jaw))))

	assert_gt(widest, LEAST_JAW_SWING, "wolf_grey jaw swings in the attack")


func test_the_attack_outlasts_the_warning_and_no_clip_sinks() -> void:
	for species: String in HEIGHT_BY_SPECIES:
		if not _open(species):
			continue

		assert_gt(_player.get_animation("Attack").length, LONGEST_WINDUP, species)

		for clip: String in _player.get_animation_list():
			var middle: float = _player.get_animation(clip).length * 0.5
			var floor_height: float = _posed_box(clip, middle).position.y

			assert_gt(
				floor_height, -2.0 * GROUND_TOLERANCE, "%s %s over the ground" % [species, clip]
			)


func test_the_feet_on_the_ground_keep_up_with_the_speed_of_the_game() -> void:
	for species: String in GAIT_SPEEDS_BY_SPECIES:
		if not _open(species):
			continue

		_check_gait(species, "Walk", GAIT_SPEEDS_BY_SPECIES[species].x)
		_check_gait(species, "Run", GAIT_SPEEDS_BY_SPECIES[species].y)


func test_no_skin_is_held_by_two_legs() -> void:
	for species: String in HEIGHT_BY_SPECIES:
		if not _open(species):
			continue

		var shared: int = 0

		for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			shared += _vertices_on_two_legs(mesh)

		assert_eq(shared, 0, "%s vertices held by two legs" % species)


func _vertices_on_two_legs(mesh: MeshInstance3D) -> int:
	var legs: Array[String] = []
	var shared: int = 0

	for bind in mesh.skin.get_bind_count():
		legs.append(_leg_of(mesh.skin.get_bind_name(bind)))

	for surface in mesh.mesh.get_surface_count():
		shared += _surface_vertices_on_two_legs(mesh.mesh.surface_get_arrays(surface), legs)

	return shared


func _surface_vertices_on_two_legs(arrays: Array, legs: Array[String]) -> int:
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per_vertex: int = bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var leg_by_vertex: Dictionary[int, String] = {}
	var shared: Dictionary[int, bool] = {}

	for slot in bones.size():
		var leg: String = legs[bones[slot]]
		var vertex: int = slot / per_vertex

		if leg.is_empty() or weights[slot] < LEAST_HOLD:
			continue

		if leg_by_vertex.get(vertex, leg) != leg:
			shared[vertex] = true

		leg_by_vertex[vertex] = leg

	return shared.size()


## "front.L" para o osso "forearm.L"; vazio para osso que não é de perna.
func test_a_tail_bends_along_its_length_in_the_attack() -> void:
	for species: String in HEIGHT_BY_SPECIES:
		if not _open(species):
			continue

		var skeleton: Skeleton3D = _model.find_child("Skeleton3D", true, false) as Skeleton3D

		# o toco de um osso só do javali não chicoteia; rabo comprido é o que tem mais de um osso
		if skeleton.find_bone(TAIL_BONES[1]) < 0:
			continue

		for bone: String in TAIL_BONES:
			assert_true(skeleton.find_bone(bone) >= 0, "%s has the tail bone %s" % [species, bone])

		assert_gt(
			_tail_whip(skeleton),
			LEAST_TAIL_WHIP,
			"%s: the end of the tail lags behind its root in the Attack" % species
		)


func test_the_big_slime_never_opens_its_arms_in_a_t_to_strike() -> void:
	if not _open("slime"):
		return

	var skeleton: Skeleton3D = _model.find_child("Skeleton3D", true, false) as Skeleton3D

	for bone: String in ARM_BONES:
		assert_true(skeleton.find_bone(bone) >= 0, "slime has the bone %s" % bone)
		assert_lt(_most_open(skeleton, skeleton.find_bone(bone)), MOST_ARM_OPEN, "slime: %s" % bone)


## O máximo, ao longo do Attack, da parte de lado da direção do osso (0 a 1).
func _most_open(skeleton: Skeleton3D, bone: int) -> float:
	var most: float = 0.0

	_player.play("Attack")

	for key in roundi(_player.get_animation("Attack").length / KEY_SECONDS) + 1:
		_player.seek(key * KEY_SECONDS, true)
		most = maxf(most, absf(skeleton.get_bone_global_pose(bone).basis.y.normalized().x))

	return most


## Quanto varia, ao longo do Attack, o ângulo entre o primeiro e o último osso do rabo (graus).
func _tail_whip(skeleton: Skeleton3D) -> float:
	var root: int = skeleton.find_bone(TAIL_BONES.front())
	var end: int = skeleton.find_bone(TAIL_BONES.back())
	var least: float = INF
	var most: float = -INF

	if end < 0:
		return 0.0

	_player.play("Attack")

	for key in roundi(_player.get_animation("Attack").length / KEY_SECONDS) + 1:
		_player.seek(key * KEY_SECONDS, true)

		var bend: float = rad_to_deg(
			skeleton.get_bone_global_pose(root).basis.y.angle_to(
				skeleton.get_bone_global_pose(end).basis.y
			)
		)

		least = minf(least, bend)
		most = maxf(most, bend)

	return most - least


func test_the_walk_pulls_no_sheet_of_skin_out_of_the_body() -> void:
	for species: String in HEIGHT_BY_SPECIES:
		if not _open(species):
			continue

		var seconds: float = _player.get_animation("Walk").length
		var worst: int = 0

		for moment in STRETCH_MOMENTS:
			worst = maxi(worst, _stretched_corners("Walk", seconds * moment / STRETCH_MOMENTS))

		assert_lt(worst, MOST_STRETCHED_CORNERS, "%s corners of stretched skin" % species)


func _stretched_corners(clip: String, seconds: float) -> int:
	var stretched: int = 0

	_player.play(clip)
	_player.seek(seconds, true)

	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		stretched += _mesh_stretched_corners(mesh, _skinned_points(mesh))

	return stretched


func _mesh_stretched_corners(mesh: MeshInstance3D, posed: PackedVector3Array) -> int:
	var stretched: int = 0
	var first: int = 0

	for surface in mesh.mesh.get_surface_count():
		var arrays: Array = mesh.mesh.surface_get_arrays(surface)
		var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]

		stretched += _surface_stretched_corners(
			rest, posed.slice(first, first + rest.size()), arrays[Mesh.ARRAY_INDEX]
		)
		first += rest.size()

	return stretched


func _surface_stretched_corners(
	rest: PackedVector3Array, posed: PackedVector3Array, indices: PackedInt32Array
) -> int:
	var stretched: int = 0

	for corner in indices.size():
		var from: int = indices[corner]
		var to: int = indices[corner - corner % 3 + (corner + 1) % 3]
		var length: float = posed[from].distance_to(posed[to])

		if (
			length > LEAST_STRETCHED_LENGTH
			and length > STRETCH_RATIO * rest[from].distance_to(rest[to])
		):
			stretched += 1

	return stretched


func _leg_of(bone: String) -> String:
	var leg: String = LEG_BY_BONE_STEM.get(bone.get_basename(), "")

	return "" if leg.is_empty() else "%s.%s" % [leg, bone.get_extension()]


func _check_gait(species: String, clip: String, speed: float) -> void:
	var skeleton: Skeleton3D = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	var feet: Array[String] = FOOT_BONES.filter(
		func(bone: String) -> bool: return skeleton.find_bone(bone) >= 0
	)

	if speed <= 0.0:
		return

	assert_false(feet.is_empty(), "%s has feet" % species)

	for foot: String in feet:
		assert_almost_eq(
			_stance_speed(skeleton, skeleton.find_bone(foot), clip),
			speed,
			GAIT_TOLERANCE * speed,
			"%s %s: %s keeps up with the ground" % [species, clip, foot]
		)


## A velocidade (m/s) com que o pé vai para trás enquanto está no chão, medida de chave em chave.
func _stance_speed(skeleton: Skeleton3D, bone: int, clip: String) -> float:
	var places: PackedVector3Array = PackedVector3Array()
	var lowest: float = INF
	var travelled: float = 0.0
	var steps: int = 0

	_player.play(clip)

	for key in roundi(_player.get_animation(clip).length / KEY_SECONDS) + 1:
		_player.seek(key * KEY_SECONDS, true)
		places.append(skeleton.get_bone_global_pose(bone).origin)
		lowest = minf(lowest, places[key].y)

	for key in places.size() - 1:
		var is_down: bool = maxf(places[key].y, places[key + 1].y) < lowest + STANCE_BAND

		travelled += places[key].z - places[key + 1].z if is_down else 0.0
		steps += int(is_down)

	return travelled / (maxi(steps, 1) * KEY_SECONDS)


func _open(species: String) -> bool:
	var path: String = MODEL_PATH % [species, species]

	if not ResourceLoader.exists(path):
		gut.p("%s model not delivered yet" % species)

		return false

	_model = (load(path) as PackedScene).instantiate()
	add_child_autofree(_model)
	_player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer

	return true


## A caixa da malha deformada pelo esqueleto no instante pedido do clipe, no espaço do modelo.
func _posed_box(clip: String, seconds: float) -> AABB:
	var points: PackedVector3Array = PackedVector3Array()

	_player.play(clip)
	_player.seek(seconds, true)

	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		points.append_array(_skinned_points(mesh))

	return _box_of(points)


func _skinned_points(mesh: MeshInstance3D) -> PackedVector3Array:
	var skeleton: Skeleton3D = mesh.get_node(mesh.skeleton) as Skeleton3D
	var to_model: Transform3D = _model.global_transform.affine_inverse() * skeleton.global_transform
	var joints: Array[Transform3D] = []
	var points: PackedVector3Array = PackedVector3Array()

	for bind in mesh.skin.get_bind_count():
		var bone: int = skeleton.find_bone(mesh.skin.get_bind_name(bind))

		joints.append(
			to_model * skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(bind)
		)

	for surface in mesh.mesh.get_surface_count():
		points.append_array(_surface_points(mesh.mesh.surface_get_arrays(surface), joints))

	return points


func _surface_points(arrays: Array, joints: Array[Transform3D]) -> PackedVector3Array:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per_vertex: int = bones.size() / vertices.size()
	var points: PackedVector3Array = PackedVector3Array()

	points.resize(vertices.size())

	for slot in bones.size():
		var vertex: int = slot / per_vertex

		points[vertex] += weights[slot] * (joints[bones[slot]] * vertices[vertex])

	return points


func _box_of(points: PackedVector3Array) -> AABB:
	var box: AABB = AABB(points[0], Vector3.ZERO)

	for point in points:
		box = box.expand(point)

	return box
