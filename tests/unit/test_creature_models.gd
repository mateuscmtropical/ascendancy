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
	"slime": 0.9,
	"goblin": 1.2,
}
const HEIGHT_TOLERANCE: float = 0.1
const GROUND_TOLERANCE: float = 0.03
## O corpo morto tem de acabar deitado: o ponto mais alto abaixo desta parte da altura em pé.
const LYING_SHARE: float = 0.65
## O aviso do golpe (Creature.WINDUP_BY_SPECIES) cabe dentro do clipe Attack.
const LONGEST_WINDUP: float = 0.55
const LEAST_LUNGE: float = 0.05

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
