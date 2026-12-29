extends GutTest
## Quadros da conferência. Mede os triângulos em skeleton_updated, antes de o
## Godot devolver os ossos à pose sem os modificadores.

const KING_POSES: Dictionary[StringName, Array] = {
	&"Idle": [0.23],
	&"Run": [0.1, 0.28, 0.41],
	&"chain_haul": [0.9, 2.68, 2.97, 3.05],
	&"cleaver_combo": [0.37, 0.8, 1.5],
	&"throne_leap": [0.74, 1.01, 1.3, 1.6],
}
const KNIGHT_POSES: Dictionary[StringName, Array] = {
	&"Idle": [0.3],
	&"Run": [0.1, 0.3],
	&"falling_scissors": [0.45, 0.78, 1.0, 1.3],
	&"viper_lunge": [0.55, 0.85],
	&"fang_flurry": [0.5, 0.82, 1.1, 1.4],
}

var _cloth: SkinnedPoints
var _body: SkinnedPoints
var _edges: PackedInt32Array
var _crossings: int
var _longest: float
var _lowest: float


func after_each() -> void:
	_body = null
	_edges.clear()


func test_both_wearable_capes_are_single_panels() -> void:
	for sex in ["male", "female"]:
		var scene: PackedScene = load(PlayerOutfit.WORN_PATH % ["capa_cavaleiro", sex])
		var root: Node = autofree(scene.instantiate())
		var mesh: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
		assert_eq(mesh.mesh.get_surface_count(), 1)
		_assert_connected(mesh.mesh)


## Cada triângulo deve pertencer ao mesmo pedaço da gola até a barra.
func _assert_connected(mesh: Mesh) -> void:
	var arrays: Array = mesh.surface_get_arrays(0)
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var neighbours: Dictionary[int, Array] = {}
	for face in range(0, faces.size(), 3):
		for side in 3:
			var a: int = faces[face + side]
			var b: int = faces[face + (side + 1) % 3]
			neighbours.get_or_add(a, []).append(b)
	var pending: Array[int] = [faces[0]]
	while not pending.is_empty():
		var next: int = pending.pop_back()
		if neighbours.has(next):
			pending.append_array(neighbours[next])
			neighbours.erase(next)
	assert_true(neighbours.is_empty(), "sem farrapos soltos")


## Perto de 0,67 s a parte presa à coluna fica mais baixa que a barra.
func test_the_whole_panel_clears_the_roll_on_both_bodies() -> void:
	for sex in ["male", "female"]:
		var hero: CharacterModel = (
			preload("res://features/player/character_model.tscn").instantiate()
		)
		hero.body_scene = load("res://art/characters/adventurer_%s.gltf" % sex)
		add_child_autofree(hero)
		var rig: Skeleton3D = hero.skeleton()
		var cloth: MeshInstance3D = PlayerOutfit.put_on(&"capa_cavaleiro", rig, sex)
		_cloth = SkinnedPoints.new(cloth, rig, 1, false)
		var player: AnimationPlayer = hero.get_node(^"AnimationPlayer")
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.play(&"melee/Roll_Armed", 0.0)
		for frame in range(30, 53):
			player.seek(frame / 60.0, true)
			rig.skeleton_updated.connect(_measure, CONNECT_ONE_SHOT)
			await rig.skeleton_updated
			assert_gt(_lowest, 0.0, "%s no quadro %d" % [sex, frame])
		var count: int = rig.get_bone_count()
		cloth.queue_free()
		await wait_frames(2)
		PlayerOutfit.put_on(&"capa_cavaleiro", rig, sex)
		assert_eq(rig.get_bone_count(), count)


func test_the_kings_skirt_and_legs_do_not_cut_the_panel() -> void:
	var boss: Boss = Boss.new(&"floor_boss")
	boss.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(boss)
	boss.set_physics_process(false)
	var model: Node3D = boss._boss_body()._model
	var rig: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var skin: MeshInstance3D = model.find_child("Goblin", true, false)
	_cloth = SkinnedPoints.new(model.find_child("chest__cape", true, false), rig, 1, false)
	_body = SkinnedPoints.new(skin, rig, 1, false)
	_edges = _trunk_and_legs(skin)
	assert_gt(_edges.size(), 1000)
	await _sample(rig, boss._boss_body()._animation_player, KING_POSES)


func test_the_knights_hem_is_one_panel_even_during_the_leap() -> void:
	var knight: KnightModel = preload("res://features/floor/knight_model.tscn").instantiate()
	add_child_autofree(knight)
	var rig: Skeleton3D = knight._body.get_node(CharacterModel.SKELETON_PATH)
	var skin: MeshInstance3D = rig.find_children("*", "MeshInstance3D", false, false)[0]
	var cape: MeshInstance3D = MeshInstance3D.new()
	var panel: ArrayMesh = ArrayMesh.new()
	for surface in skin.mesh.get_surface_count():
		if skin.mesh.surface_get_material(surface).resource_name == "M_KnightCloth":
			panel.add_surface_from_arrays(
				Mesh.PRIMITIVE_TRIANGLES, skin.mesh.surface_get_arrays(surface)
			)
	assert_eq(panel.get_surface_count(), 1)
	_assert_connected(panel)
	cape.mesh = panel
	cape.skin = skin.skin
	_cloth = SkinnedPoints.new(cape, rig, 1, false)
	cape.free()
	await _sample(rig, knight.get_node("AnimationPlayer"), KNIGHT_POSES)


func _sample(rig: Skeleton3D, player: AnimationPlayer, poses: Dictionary) -> void:
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip: StringName in poses:
		player.play(clip, 0.0)
		for second: float in poses[clip]:
			player.seek(second, true)
			rig.skeleton_updated.connect(_measure, CONNECT_ONE_SHOT)
			await rig.skeleton_updated
			var spot: String = "%s %.2f" % [clip, second]
			assert_eq(_crossings, 0, spot)
			assert_between(_longest, 0.01, 0.16, spot)
			assert_gt(_lowest, 0.0, spot)


func _measure() -> void:
	var cloth: PackedVector3Array = _cloth.now()
	var corners: PackedVector3Array
	_longest = 0.0
	_lowest = INF
	_crossings = 0
	for index in _cloth.faces():
		var point: Vector3 = cloth[index]
		corners.append(point)
		_lowest = minf(_lowest, point.y)
		if corners.size() % 3 == 0:
			_longest = maxf(_longest, point.distance_to(corners[-2]))
			_longest = maxf(_longest, point.distance_to(corners[-3]))
			_longest = maxf(_longest, corners[-2].distance_to(corners[-3]))
	if _body == null:
		return
	var surface: TriangleMesh = TriangleMesh.new()
	var skin: PackedVector3Array = _body.now()
	surface.create_from_faces(corners)
	for edge in range(0, _edges.size(), 2):
		var hit: Dictionary = surface.intersect_segment(skin[_edges[edge]], skin[_edges[edge + 1]])
		if not hit.is_empty():
			_crossings += 1


## Roupa e pernas, sem braços nem armas. Duas faces dividem cada aresta interna.
func _trunk_and_legs(skin: MeshInstance3D) -> PackedInt32Array:
	var arrays: Array = skin.mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept: Array[bool] = []
	var edges: PackedInt32Array
	for vertex in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var bone: StringName = BossTrappings.main_bone(skin.skin, arrays, vertex)
		kept.append(
			(
				bone in [&"hips", &"spine", &"chest"]
				or bone.begins_with("thigh")
				or bone.begins_with("shin")
				or bone.begins_with("foot")
			)
		)
	for triangle in range(0, indices.size(), 3):
		for side in 3:
			var a: int = indices[triangle + side]
			var b: int = indices[triangle + (side + 1) % 3]
			if a < b and kept[a] and kept[b]:
				edges.append(a)
				edges.append(b)
	return edges
