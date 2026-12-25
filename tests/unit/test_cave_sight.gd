extends GutTest
## O que a placa deixa de desenhar das cavernas e do que há em volta delas, sem mudar a imagem.
## A casca dentro da rocha das cavernas (DungeonCave.OCCLUDER) poupa a placa de desenhar a mata
## atrás das paredes. Ela não pode passar na frente de nada que o jogador vê.

const EYE: float = 1.6
## Olhos espalhados pelo chão da caverna, e pedaços da casca que cada um confere.
const EYES: int = 60
const LOOKS: int = 160
const SEED: int = 25
const ROOF: float = 60.0

var _cave: DungeonCave


func after_each() -> void:
	if is_instance_valid(_cave):
		_cave.free()


func test_the_occluder_is_only_on_with_the_camera_inside_and_the_hero_in_view() -> void:
	var plan: Dictionary = _caves()[0]
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	var hero: Node3D = Node3D.new()
	var camera: Camera3D = Camera3D.new()

	dice.seed = SEED
	_open(plan)
	add_child_autofree(hero)
	add_child_autofree(camera)
	camera.make_current()
	await wait_physics_frames(2)

	var eye: Vector3 = _eyes(plan, dice)[0]
	var wall: Vector3 = _hit(eye, eye + Vector3.RIGHT * ROOF)["position"]

	hero.global_position = eye + Vector3.DOWN * DungeonCave.HERO_CHEST
	camera.global_position = eye.lerp(wall, 0.8)
	assert_false(_is_hiding(), "nobody to follow")
	_cave.air.hero = hero
	assert_true(_is_hiding())
	camera.global_position = wall + Vector3.RIGHT
	assert_false(_is_hiding(), "from within the rock the whole cave would vanish")
	camera.global_position = eye + Vector3.UP * 400.0
	assert_false(_is_hiding(), "from outside the hill is what counts")


func _is_hiding() -> bool:
	_cave.air._process(0.1)

	return _cave.air.hides.visible


## De qualquer canto do chão, a rocha aparece antes da casca.
func test_the_rock_always_stands_before_the_occluder() -> void:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()

	dice.seed = SEED

	for plan in _caves():
		_open(plan)
		await wait_physics_frames(2)
		assert_eq(_shown_spots(_eyes(plan, dice), dice), [], plan["skin"])
		_cave.free()


## O miolo da caverna era desenhado do outro lado do mapa, atrás do morro.
func test_what_is_inside_the_rock_ends_with_it() -> void:
	var hero: Node3D = Node3D.new()

	add_child_autofree(hero)
	hero.position.y = 900.0

	for place in WildsPlace.all_of(FloorLayout.of_floor(1)):
		var dungeon: CaveDungeon = _place(place, hero)

		if dungeon == null:
			continue

		var rooms: Array = dungeon.constants()["CAVE"]["air"]
		var whole: AABB = rooms.reduce(func(all: AABB, one: AABB) -> AABB: return all.merge(one))
		var endless: Array = dungeon.find_children("*", "GeometryInstance3D", true, false).filter(
			func(one: GeometryInstance3D) -> bool: return one.visibility_range_end == 0.0
		)

		assert_eq(endless.filter(dungeon._is_indoors), [], dungeon.name)
		assert_gt(endless.size(), 0, "%s: the yard is still seen from afar" % dungeon.name)
		assert_lt(whole.size.length(), DungeonCave.SEEN, "nothing vanishes from inside")
		dungeon.free()


func _place(place: WildsPlace, hero: Node3D) -> CaveDungeon:
	if place.kind != WildsPlace.Kind.DUNGEON:
		return null

	var made: Dungeon = Dungeon.make(place)

	add_child(made)

	if not made is CaveDungeon:
		made.free()
		return null

	made.station_boss(hero)

	return made


func _caves() -> Array[Dictionary]:
	var found: Array[Dictionary] = []

	for boss: StringName in DungeonCatalog.BY_BOSS:
		var plan: Dictionary = DungeonCatalog.BY_BOSS[boss]["plan"].get_script_constant_map()

		if plan.has("CAVE"):
			found.append(plan["CAVE"])

	return found


func _open(plan: Dictionary) -> void:
	_cave = DungeonCave.new(plan)
	add_child(_cave)


func _eyes(plan: Dictionary, dice: RandomNumberGenerator) -> Array[Vector3]:
	var ground: CaveFloor = load(plan["floor"])
	@warning_ignore("integer_division")
	var rows: int = ground.heights.size() / ground.columns
	var found: Array[Vector3] = []

	while found.size() < EYES:
		var x: float = ground.corner.x + dice.randf() * ground.columns * ground.step
		var z: float = ground.corner.y + dice.randf() * rows * ground.step
		var eye: Vector3 = Vector3(x, ground.height_at(x, z) + EYE, z)

		if eye.is_finite() and _is_in_the_open(eye):
			found.append(eye)

	return found


## Junto de uma parede inclinada, a altura de um olho já fica dentro da rocha, onde a câmera não
## vai: subindo do chão até ele a rocha aparece no meio, ou dele para cima não há teto.
func _is_in_the_open(eye: Vector3) -> bool:
	var ground: Dictionary = _hit(eye, eye + Vector3.DOWN * EYE * 1.5)

	if ground.is_empty() or _hit(eye, eye + Vector3.UP * ROOF).is_empty():
		return false

	if not _hit(ground["position"] + Vector3.UP * 0.1, eye).is_empty():
		return false

	return _cave.air.boxes.any(func(room: AABB) -> bool: return room.has_point(eye))


## [olho, pedaço da casca] sem rocha no meio.
func _shown_spots(eyes: Array[Vector3], dice: RandomNumberGenerator) -> Array:
	var shell: ArrayOccluder3D = _cave.air.hides.occluder
	var found: Array = []

	for eye in eyes:
		for look in LOOKS:
			@warning_ignore("integer_division")
			var first: int = dice.randi_range(0, shell.indices.size() / 3 - 1) * 3
			var spot: Vector3 = Vector3.ZERO

			for corner in 3:
				spot += shell.vertices[shell.indices[first + corner]] / 3.0

			# O raio da física às vezes passa pela emenda de duas faces: aí decide a pele desenhada.
			if _hit(eye, spot).is_empty() and not _is_rock_drawn(eye, spot):
				found.append([eye, spot])

	return found


func _is_rock_drawn(from: Vector3, to: Vector3) -> bool:
	for piece: MeshInstance3D in _cave.get_node("Skin").find_children(
		"*", "MeshInstance3D", true, false
	):
		var faces: PackedVector3Array = piece.mesh.get_faces()

		for first in range(0, faces.size(), 3):
			if (
				Geometry3D.segment_intersects_triangle(
					from, to, faces[first], faces[first + 1], faces[first + 2]
				)
				!= null
			):
				return true

	return false


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)

	return _cave.get_world_3d().direct_space_state.intersect_ray(ray)
