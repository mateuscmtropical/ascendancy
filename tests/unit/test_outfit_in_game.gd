extends GutTest
## A roupa no herói de verdade (a cena do jogador): começa sem nada por cima, com a defesa zero e
## a espada curta valendo 1 (o dano e o golpe de antes); vestir põe a malha skinada no esqueleto,
## o elmo esconde o cabelo, a defesa e a vida a mais chegam ao Vitals e a arma ao lutador; tirar
## devolve tudo. O inventário mostra as moedas, a aba Apparel e os totais embaixo do boneco.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController
var _inventory: Inventory
var _outfit: PlayerOutfit
var _vitals: Vitals
var _screen: InventoryScreen


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_inventory = _player.get_node("Inventory")
	_outfit = _inventory.get_node("PlayerOutfit")
	_vitals = _player.get_node("Vitals")
	_screen = _player.get_node("InventoryScreen")
	await wait_seconds(0.2)


func after_each() -> void:
	_screen.set_open(false)
	get_tree().paused = false


func test_the_hero_starts_as_before() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")

	assert_eq(_outfit.worn_meshes(), [], "nada por cima da roupa do corpo")
	assert_eq(_vitals.defense, 0.0)
	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), PlayerCombat.MAX_BY_POOL[Vitals.Pool.HEALTH])
	assert_eq(fighter.weapon.power, 1.0)
	assert_eq(fighter.weapon.reach, 0.0)
	assert_eq(fighter.weapon.speed, 1.0)


func test_the_coat_goes_on_the_skeleton_and_comes_off() -> void:
	var skeleton: Skeleton3D = (_player.get_node("CharacterModel") as CharacterModel).skeleton()
	var coat: MeshInstance3D

	_put_on(&"sobretudo_preto")
	coat = _outfit.worn_meshes()[0] as MeshInstance3D

	assert_eq(coat.get_parent(), skeleton, "a malha entra no esqueleto do herói")
	assert_eq(coat.get_node(coat.skeleton), skeleton, "e é ele que a deforma")
	assert_eq(_vitals.defense, 36.0)
	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 230.0)

	_inventory.unequip(&"sobretudo_preto")
	await wait_frames(2)

	assert_eq(_outfit.worn_meshes(), [])
	assert_eq(_vitals.defense, 0.0)
	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 200.0)


func test_the_helm_hides_the_hair() -> void:
	var skeleton: Skeleton3D = (_player.get_node("CharacterModel") as CharacterModel).skeleton()
	var hair: Array = skeleton.get_children().filter(
		func(child: Node) -> bool: return child.name.begins_with(PlayerOutfit.HAIR_PREFIX)
	)

	_put_on(&"elmo_ferro")

	assert_false(hair.is_empty())
	assert_false(hair.any(func(strand: Node3D) -> bool: return strand.visible))

	_inventory.unequip(&"elmo_ferro")

	assert_true(hair.all(func(strand: Node3D) -> bool: return strand.visible))


func test_every_piece_of_clothing_shows_on_the_body() -> void:
	var pieces: Array = ItemCatalog.ITEMS.keys().filter(
		func(item: StringName) -> bool:
			return ItemCatalog.ITEMS[item]["tab"] == ItemCatalog.Tab.APPAREL
	)

	for item in pieces:
		_put_on(item)

	assert_eq(_outfit.worn_meshes().size(), PlayerOutfit.APPAREL_SLOTS.size(), "um por lugar")

	for item in pieces:
		assert_true(ResourceLoader.exists(PlayerOutfit.WORN_PATH % [item, "female"]), item)


# O set do cavaleiro veste os modelos dele (tools_src/build_knight_set.py), um por lugar, com os
# status dele. Revisão de 21/12: o cabelo atravessava o elmo provisório.
func test_the_knight_set_shows_on_the_body() -> void:
	var skeleton: Skeleton3D = (_player.get_node("CharacterModel") as CharacterModel).skeleton()
	var hair: Array = skeleton.get_children().filter(PlayerOutfit.is_hair)

	for piece in BossPrizes.KNIGHT_SET:
		_put_on(piece)

	assert_eq(_outfit.worn_meshes().size(), BossPrizes.KNIGHT_SET.size() + 1, "and the cape")
	assert_eq(_vitals.defense, 91.0)
	assert_false(hair.is_empty())
	assert_false(hair.any(func(strand: Node3D) -> bool: return strand.visible), "o elmo cobre")


# Pedido do dono (21/12): o set inteiro tem de ser jogável. Sob ele a roupa do herói some (furava as
# placas), e tirar tudo devolve o herói como estava.
func test_the_whole_knight_set_replaces_the_clothes_and_comes_off() -> void:
	var skeleton: Skeleton3D = (_player.get_node("CharacterModel") as CharacterModel).skeleton()
	var clothes: Array = skeleton.get_children().filter(
		func(child: Node) -> bool:
			return child.name.contains("_Ranger_") or child.name == &"Head_Skin"
	)
	var hair: Array = skeleton.get_children().filter(PlayerOutfit.is_hair)
	var is_shown: Callable = func(part: Node3D) -> bool: return part.visible

	for piece in BossPrizes.KNIGHT_SET:
		_put_on(piece)

	assert_false(clothes.is_empty())
	assert_false(clothes.any(is_shown), "nothing of his clothes under the plates")

	for worn in _outfit.worn_meshes():
		assert_true(worn.visible and worn.get_parent() == skeleton, worn.name)

	assert_gt(skeleton.get_meta(WeaponMounts.BACK_ROOM_META), 0.0, "the buckler lies on the cape")

	_inventory.unequip(&"manoplas_cavaleiro")

	assert_true(clothes.any(is_shown), "bare arms show his sleeves again")

	for piece in BossPrizes.KNIGHT_SET:
		_inventory.unequip(piece)

	await wait_frames(2)

	assert_eq(_outfit.worn_meshes(), [])
	assert_eq(_vitals.defense, 0.0)
	assert_true(clothes.all(is_shown))
	assert_true(hair.all(is_shown))
	assert_eq(skeleton.get_meta(WeaponMounts.BACK_ROOM_META), 0.0, "the buckler is back in place")


# A espada do cavaleiro (21/12) é larga e comprida demais para a cintura: guardada vai nas costas,
# sem bainha, por fora do broquel e da capa; sacada vai à mão e a ponta não entra no chão.
func test_the_knights_great_sword_hangs_on_the_back_outside_the_shield() -> void:
	var skeleton: Skeleton3D = (_player.get_node("CharacterModel") as CharacterModel).skeleton()
	var hands: WeaponHands = _player.get_node("WeaponHands")
	var slung: Callable = func(child: Node) -> bool:
		return (
			child is BoneAttachment3D
			and child.get_child_count() > 0
			and not child.is_queued_for_deletion()
		)

	for piece in BossPrizes.KNIGHT_SET:
		_put_on(piece)

	_put_on(&"oathbreaker")
	hands.set_armed(false)
	await wait_frames(2)

	var holders: Array = skeleton.get_children().filter(slung)
	var swords: Array = holders.filter(
		func(holder: Node) -> bool: return holder.find_child("blade_tip", true, false) != null
	)

	assert_eq(swords.size(), 1)
	assert_eq(swords[0].bone_name, WeaponMounts.BACK_BONE)
	var has_scabbard: bool = holders.any(
		func(holder: Node) -> bool:
			return WeaponMounts.weapon_of(holder).has_meta(WeaponMounts.SCABBARD_META)
	)

	assert_false(has_scabbard, "none on the belt")

	hands.set_armed(true)
	await wait_frames(2)

	swords = skeleton.get_children().filter(slung).filter(
		func(holder: Node) -> bool: return holder.find_child("blade_tip", true, false) != null
	)

	assert_eq(swords.size(), 1)
	assert_eq(swords[0].bone_name, WeaponHands.MAIN_BONE)

	(_player.get_node("CharacterModel") as CharacterModel).play_animation(&"melee/Idle_Armed")
	await wait_seconds(0.6)

	var tip: Node3D = swords[0].find_child("blade_tip", true, false)

	assert_gt(tip.global_position.y - _player.global_position.y, -0.02, "the point stays out")


# Coordenação, 21/12: na rolagem a barra comprida da capa do cavaleiro atravessava o chão.
func test_the_knights_cape_stays_above_the_ground_in_a_roll() -> void:
	var model: CharacterModel = _player.get_node("CharacterModel")
	var skeleton: Skeleton3D = model.skeleton()
	var lowest: Array[float] = [INF]

	_player.set_physics_process(false)
	_put_on(&"peitoral_cavaleiro")

	var hems: Array = ApparelSway.sway_bones(skeleton).filter(
		func(bone: String) -> bool: return bone.ends_with("_4")
	)

	assert_eq(hems.size(), 5)
	await wait_seconds(0.5)
	skeleton.skeleton_updated.connect(
		func() -> void: lowest[0] = minf(lowest[0], _lowest_of(skeleton, hems))
	)
	model.play_animation(&"melee/Roll_Armed")

	for frame in 50:
		_player.global_position += Vector3.BACK * 5.0 / 60.0
		await wait_process_frames(1)

	assert_gt(lowest[0], 0.0, "the hem in the roll")


## A capa traz três correntes de quatro ossos soltos: entram no esqueleto do herói, balançam com o
## corpo (o pano fica para trás de quem anda) e o balanço sai junto com a capa.
func test_the_cloak_trails_behind_the_moving_hero_and_its_sway_leaves_with_it() -> void:
	var skeleton: Skeleton3D = (_player.get_node("CharacterModel") as CharacterModel).skeleton()
	var hem: Array[Vector3] = [Vector3.ZERO]
	var hem_at_rest: Vector3

	_player.set_physics_process(false)
	_put_on(&"gibao")
	# O balanço só existe no quadro: depois de desenhar, o esqueleto volta à pose da animação.
	skeleton.skeleton_updated.connect(
		func() -> void: hem[0] = _hem_from_hero(skeleton, skeleton.find_bone("sway_1_3"))
	)
	await wait_seconds(0.5)
	hem_at_rest = hem[0]

	assert_eq(_sways(skeleton).size(), 1, "one sway while the cloak is on")
	assert_eq((_sways(skeleton)[0] as ApparelSway).setting_count, 3, "three chains")
	assert_eq(ApparelSway.sway_bones(skeleton).size(), 12, "of four loose bones each")

	# O modelo olha para +Z: correr para lá é correr de frente, e o pano fica para -Z.
	for frame in 40:
		_player.global_position += (
			Vector3.BACK * PlayerController.SPEED_BY_STANCE[PlayerController.Stance.RUN] / 60.0
		)
		await wait_process_frames(1)

	assert_gt(hem_at_rest.z - hem[0].z, 0.15, "the hem stays behind")

	_inventory.unequip(&"gibao")
	await wait_frames(2)

	assert_eq(_sways(skeleton).size(), 0, "the sway goes with the cloak")

	_put_on(&"gibao")

	assert_eq(ApparelSway.sway_bones(skeleton).size(), 12, "the bones are not added twice")


## Two capes share the names of their bones but hang from different ones of the spine: the second
## one was laid out from the parent of the first and stood 24 cm off the back (review of 22/12).
func test_one_cape_after_the_other_hangs_where_its_piece_says() -> void:
	for piece: StringName in [&"gibao", &"peitoral_cavaleiro", &"gibao"]:
		_put_on(piece)

		assert_lt(_farthest_from_its_piece(ItemCatalog.info(piece)["cape"]), 0.001, piece)

		await wait_frames(2)


func test_the_longsword_reaches_further_in_the_hand() -> void:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")

	_put_on(&"espada_longa")

	assert_eq(fighter.weapon.power, 1.2)
	assert_eq(fighter.weapon.reach, 0.3)


func test_the_inventory_shows_the_coins_on_top() -> void:
	_screen.set_open(true)

	assert_eq(_screen.coins_text(), "%d coins" % _inventory.coins)

	_inventory.add_coins(25)

	assert_eq(_screen.coins_text(), "%d coins" % _inventory.coins, "o saldo segue as moedas")


func test_the_apparel_tab_lists_clothes_with_their_stats() -> void:
	_inventory.add_item(&"gibao", 1)
	_screen.set_open(true)
	_screen.show_tab(ItemCatalog.Tab.APPAREL)

	assert_eq(_screen.shown_items(), [&"gibao"])
	assert_eq(_screen.stats_text(), "Defense  +6\nMax Health  +20\nWeight  6")


func test_the_totals_under_the_figure_sum_what_is_worn() -> void:
	_put_on(&"peitoral_ferro")
	_screen.set_open(true)

	assert_string_contains(_screen.totals_text(), "Defense  20")
	assert_string_contains(_screen.totals_text(), "Damage taken  83%")
	assert_string_contains(_screen.totals_text(), "Load  15 / 30  Light")


## How far (m) the loose bones on the hero rest from where the model of the cape has them.
func _farthest_from_its_piece(cape: StringName) -> float:
	var skeleton: Skeleton3D = (_player.get_node("CharacterModel") as CharacterModel).skeleton()
	var model: Node = (load(PlayerOutfit.WORN_PATH % [cape, "male"]) as PackedScene).instantiate()
	var loose: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var gaps: Array = ApparelSway.sway_bones(loose).map(
		func(bone: String) -> float:
			var rest: Vector3 = loose.get_bone_global_rest(loose.find_bone(bone)).origin

			return rest.distance_to(skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin)
	)

	model.free()

	return gaps.max()


func _sways(skeleton: Skeleton3D) -> Array[Node]:
	return skeleton.find_children("*", "ApparelSway", false, false).filter(
		func(sway: Node) -> bool: return not sway.is_queued_for_deletion()
	)


## Onde a barra do pano está, no mundo, a partir do herói.
func _hem_from_hero(skeleton: Skeleton3D, hem: int) -> Vector3:
	var hem_in_world: Vector3 = (
		skeleton.global_transform * skeleton.get_bone_global_pose(hem).origin
	)

	return hem_in_world - _player.global_position


func _put_on(item: StringName) -> void:
	_inventory.add_item(item, 1)
	_inventory.equip(item)


## A altura do mais baixo destes ossos, no quadro do esqueleto (0 = os pés).
func _lowest_of(skeleton: Skeleton3D, bones: Array) -> float:
	var heights: Array = bones.map(
		func(bone: String) -> float:
			return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin.y
	)

	return heights.min()
