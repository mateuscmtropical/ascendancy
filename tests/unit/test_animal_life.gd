extends GutTest
## Bichos de pasto com vida (AnimalLife): apanham do golpe do mundo, fogem e, sem vida, caem na
## morte do modelo e somem no efeito dos bichos de luta. O corpo deles (CreatureBody.adopt) tem o
## cristal e é alvo da trava de mira.

const COW: PackedScene = preload("res://art/town/farm/animals/cow.gltf")
const MODELS: Array[PackedScene] = [
	COW,
	preload("res://art/town/farm/animals/pig.gltf"),
	preload("res://art/town/farm/animals/horse.gltf"),
	preload("res://art/town/farm/animals/zebra.gltf"),
]
## Quanto o ponto mais alto do esqueleto desce na morte (a mesma conta dos bichos de luta).
const FALLEN_SHARE: float = 0.85


func test_a_blow_hurts_the_cow_and_it_runs_away() -> void:
	var cow: FarmAnimal = _animal(COW)
	var life: AnimalLife = cow.get_node("AnimalLife")

	await wait_frames(1)
	life.take_world_impact(_blow_at(cow, 40.0), add_child_autofree(Node3D.new()))

	assert_lt(life.vitals.value(Vitals.Pool.HEALTH), AnimalLife.HEALTH_BY_MODEL[COW.resource_path])
	assert_true(cow._is_fleeing, "it runs from the blow")

	await wait_process_frames(2)

	assert_true(cow.body.is_bar_shown(), "the hit shows the health bar")


func test_enough_blows_bring_it_down_and_it_leaves_the_blows_alone() -> void:
	var cow: FarmAnimal = _animal(COW)
	var life: AnimalLife = cow.get_node("AnimalLife")

	await wait_frames(1)
	life.take_world_impact(_blow_at(cow, 5000.0), add_child_autofree(Node3D.new()))

	assert_true(life.vitals.is_dead())
	assert_true(cow.is_down)
	assert_false(life.is_in_group(Destruction.WORLD_IMPACT_GROUP), "the body takes no more blows")


func test_every_animal_is_a_lock_target_with_a_crystal() -> void:
	for model in MODELS:
		var animal: FarmAnimal = _animal(model)

		assert_true(animal.body.is_in_group(TargetLock.GROUP), model.resource_path)
		assert_not_null(KarmaCrystal.of(animal), model.resource_path)


## P3: the crystal floated 0.67 m over the middle of the back and read as loose from the animal.
func test_the_crystal_sits_over_the_head() -> void:
	var old_height: float = (
		CreatureBody.BAR_ABOVE + CreatureBody.BAR_HEIGHT + CreatureBody.CRYSTAL_ABOVE_BAR
	)

	for model in MODELS:
		var animal: FarmAnimal = _animal(model)
		var crystal: KarmaCrystal = KarmaCrystal.of(animal)
		var meshes: Array[Node] = animal.find_children("*", "MeshInstance3D", true, false)
		var tops: Array = meshes.map(func(mesh: Node) -> float: return mesh.get_aabb().end.y)

		assert_gt(crystal.position.z, 0.3, "%s: in front, over the head" % model.resource_path)
		assert_lt(crystal.position.y, tops.max() + old_height, "%s: lower" % model.resource_path)
		assert_gt(crystal.position.y, tops.max(), "%s: above the animal" % model.resource_path)


## P3: the animal fell without the jolt of the blow; the killing blow jolts it too.
func test_the_killing_blow_jolts_the_body_away() -> void:
	var cow: FarmAnimal = _animal(COW)
	var life: AnimalLife = cow.get_node("AnimalLife")
	var model: Node3D = cow.body._model
	var rest: Basis = model.basis

	var has_leaned: bool = false

	await wait_frames(1)
	life.take_world_impact(_blow_at(cow, 5000.0), add_child_autofree(Node3D.new()))
	# Watched every frame, not at one instant: on a busy machine one frame can outlast the jolt.
	for _frame in 10:
		has_leaned = has_leaned or not model.basis.is_equal_approx(rest)
		await wait_frames(1)

	assert_true(cow.is_down)
	assert_true(has_leaned, "the body leans away from the blow")


func test_the_locked_animal_shows_its_bar_before_any_hit() -> void:
	var cow: FarmAnimal = _animal(COW)

	cow.body.mark(true)
	assert_true(cow.body.is_bar_shown(), "locked: the bar is up")

	cow.body.mark(false)
	assert_false(cow.body.is_bar_shown(), "released: the bar goes")


## Dono, 19/12: "não estão sendo tratados como mobs normais, que aparecem o nome e tem barra de
## vida e dropam coisas".
func test_every_animal_shows_its_name_and_leaves_loot_and_xp_to_the_player() -> void:
	var player: PlayerController = autofree(PlayerController.new())
	var bag: Inventory = _player_bag()

	for model in MODELS:
		var animal: FarmAnimal = _animal(model)
		var life: AnimalLife = animal.get_node("AnimalLife")
		var path: String = model.resource_path

		animal.body.mark(true)
		assert_eq(animal.body._name_tag.text, AnimalLife.NAME_BY_MODEL[path])
		assert_true(animal.body._name_tag.is_visible_in_tree(), path)
		assert_gt(AnimalLife.XP_BY_MODEL[path], 0.0)

		life.take_world_impact(_blow_at(animal, 5000.0), player)

		for item: StringName in AnimalLife.LOOT_BY_MODEL[path]:
			assert_false(ItemCatalog.info(item).is_empty(), item)
			assert_true(bag.count_of(item) > 0 or AnimalLife.LOOT_BY_MODEL[path][item] < 1.0, item)


func test_an_animal_the_player_did_not_kill_leaves_nothing() -> void:
	var bag: Inventory = _player_bag()
	var life: AnimalLife = _animal(COW).get_node("AnimalLife")

	life.take_world_impact(_blow_at(life.get_parent(), 5000.0), add_child_autofree(Node3D.new()))

	assert_true(life.vitals.is_dead())
	assert_eq(bag.count_of(&"raw_beef"), 0)


func test_burned_meat_comes_out_roasted() -> void:
	assert_eq(CreatureLoot.as_left(&"raw_beef", true), &"roast_meat")
	assert_eq(CreatureLoot.as_left(&"raw_pork", true), &"roast_meat")
	assert_eq(CreatureLoot.as_left(&"hide", true), &"hide")


func test_every_animal_has_a_death_that_ends_on_the_ground() -> void:
	for model in MODELS:
		var animal: FarmAnimal = _animal(model)
		var player: AnimationPlayer = _player(animal)
		var skeleton: Skeleton3D = animal.find_child("Skeleton3D", true, false)
		var standing: float = _top(skeleton)

		assert_eq(animal.body.death_clips().size(), 1, model.resource_path)
		player.play(&"Death")
		player.seek(player.get_animation(&"Death").length, true)
		assert_lt(_top(skeleton), standing * FALLEN_SHARE, model.resource_path)


## A fuga deixa o passo acelerado e, de longe ou fora da câmera, a animação fica parada: a morte
## toca no passo normal de qualquer jeito, e só depois dela o corpo some e sai da cena.
func test_a_killed_animal_falls_at_normal_pace_then_vanishes_and_leaves() -> void:
	var cow: FarmAnimal = _animal(COW)
	var life: AnimalLife = cow.get_node("AnimalLife")
	var player: AnimationPlayer = _player(cow)

	await wait_frames(1)
	player.speed_scale = 5.0
	player.active = false
	life.take_world_impact(_blow_at(cow, 5000.0), add_child_autofree(Node3D.new()))

	assert_false(cow.body.is_in_group(TargetLock.GROUP), "leaves the lock targets at once")
	assert_eq(player.current_animation, "Death")
	assert_eq(player.speed_scale, 1.0)
	assert_true(player.active)
	assert_true(player.can_process(), "the clip runs off screen too")
	assert_eq(_vanishes(cow), 0, "still falling")

	await wait_seconds(player.get_animation(&"Death").length + 0.3)

	assert_eq(_vanishes(cow), 0, "on the ground, it lies still a while")

	await wait_seconds(CreatureBody.CORPSE_SECONDS)

	assert_eq(_vanishes(cow), 1, "then it vanishes in the effect")

	await wait_seconds(CreatureVanish.HOLD_SECONDS + CreatureVanish.SPARK_SECONDS + 0.3)

	assert_false(is_instance_valid(cow), "gone after the effect")


func test_a_dying_wild_animal_is_not_frozen_mid_death() -> void:
	var zebra: WildAnimal = WildAnimal.new()

	zebra.model_scene = MODELS[3]
	add_child_autofree(zebra)
	zebra.fall()
	zebra.set_frozen(true)

	assert_true(_player(zebra).active, "the death plays to the end")


func _animal(model: PackedScene) -> FarmAnimal:
	var animal: FarmAnimal = FarmAnimal.new()

	animal.model_scene = model
	animal.pen = Rect2(-20.0, -20.0, 40.0, 40.0)
	add_child_autofree(animal)

	return animal


func _player_bag() -> Inventory:
	var body: Node = Node.new()
	var bag: Inventory = Inventory.new()

	body.add_child(bag)
	add_child_autofree(body)

	return bag


func _player(animal: FarmAnimal) -> AnimationPlayer:
	return animal.find_child("AnimationPlayer", true, false) as AnimationPlayer


func _vanishes(animal: FarmAnimal) -> int:
	return animal.find_children("*", "CreatureVanish", true, false).size()


## A altura do osso mais alto, no espaço do esqueleto.
func _top(skeleton: Skeleton3D) -> float:
	var heights: Array = range(skeleton.get_bone_count()).map(
		func(bone: int) -> float: return skeleton.get_bone_global_pose(bone).origin.y
	)

	return heights.max()


func _blow_at(cow: FarmAnimal, energy: float) -> Impact:
	var chest: Vector3 = cow.global_position + Vector3.UP * cow.body_size.y * 0.5

	return Impact.new(chest + Vector3.BACK * 2.0, Vector3.FORWARD, 3.0, energy)
