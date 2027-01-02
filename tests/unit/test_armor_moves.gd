extends GutTest
## Os clipes das armaduras vivas (tools_src/armor_moves.py) no corpo delas: a estátua tem a pose da
## classe e desperta dela à guarda sem pulo, o pé de apoio não patina no passo, o cajado fica em pé
## na mão, quem bate está de frente, e quem sai de lado rola para onde vai e já chega mirando.

const SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const STEP: float = 1.0 / 60.0
## O pé a menos disto (m) do ponto mais baixo dele está no chão, e ali anda no máximo isto (m) por
## quadro.
const PLANTED: float = 0.006
const MAX_SLIP: float = 0.012
## Quanto (rad) um osso pode mudar de um clipe para o que continua dele: um joelho a mais de um dedo
## do lugar já se veria pular, e o que sobra some na emenda.
const SAME_POSE: float = 0.12
## O rosto (ou, deitada no ar, o alto da cabeça) no máximo a isto (rad) do herói na hora do acerto.
const FACING: float = 1.2
## De quando até quando (s) a maga está pendurada no cajado, e o guerreiro corre com a ponta no
## chão.
const HUNG: Vector2 = Vector2(0.56, 1.1)
const DRAGGED: Vector2 = Vector2(0.2, 0.46)
## O herói é um tronco desta grossura (m), e a cabeça de quem bate, uma bola desta.
const HERO_RADIUS: float = 0.2
const HEAD_RADIUS: float = 0.12

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_each_statue_stands_in_the_pose_of_its_class() -> void:
	var seen: Array = []

	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var statue: LivingArmorModel = _statue(role)
		var shown: Array = _pose(statue, &"Rest", 0.0)

		assert_eq(statue._animation_player.current_animation, "Rest", role)
		assert_false(seen.any(func(other: Array) -> bool: return _gap(other, shown) < 0.3), role)
		seen.append(shown)


## O despertar sai da estátua e acaba na guarda; e o golpe começa e acaba nela.
func test_the_clips_go_on_from_one_another() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var statue: LivingArmorModel = _statue(role)
		var player: AnimationPlayer = statue._animation_player
		var guard: Array = _pose(statue, &"Idle", 0.0)

		assert_lt(_gap(_pose(statue, &"Rest", 0.0), _pose(statue, &"Rouse", 0.0)), SAME_POSE, role)
		assert_lt(
			_gap(_pose(statue, &"Rouse", player.get_animation(&"Rouse").length), guard),
			SAME_POSE,
			role
		)
		player.add_animation_library(ArtBody.LIBRARY, ArtBody.library_of(_book(role)))

		for clip: StringName in player.get_animation_library(ArtBody.LIBRARY).get_animation_list():
			var path: StringName = StringName("%s/%s" % [ArtBody.LIBRARY, clip])

			assert_lt(
				_gap(_pose(statue, path, player.get_animation(path).length), guard),
				SAME_POSE,
				"%s ends in the guard" % clip
			)


## A corrida tocava a 61% do passo do clipe, e a espreita da assassina, com o andar agachado do
## herói, patinava. De lado e de costas o chão passa para o outro lado.
func test_no_foot_slides_in_the_gaits() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var statue: LivingArmorModel = _statue(role)
		var steps: Dictionary = ArmorGait.STEPS[role]

		for clip: StringName in steps:
			var way: float = ArmorGait.ANGLES[ArmorGait._way_of(clip)]
			var ground: Vector3 = Vector3.BACK.rotated(Vector3.UP, way) * steps[clip].x

			assert_true(statue._animation_player.has_animation(clip), "%s %s" % [role, clip])

			for foot: String in ["ball_l", "ball_r"]:
				assert_lt(
					_slip(statue, clip, foot, ground), MAX_SLIP, "%s %s %s" % [role, clip, foot]
				)


func test_the_staff_stands_up_in_the_fist() -> void:
	var statue: LivingArmorModel = _statue(ArmorTactics.MAGE)
	var skeleton: Skeleton3D = statue._body.get_node(CharacterModel.SKELETON_PATH)
	var hand: int = skeleton.find_bone(ArmorShotArts.ORB_LEAVES[0])

	# Correndo, ela o leva deitado ao lado.
	for clip: StringName in [&"Rest", &"Idle", &"Walk"]:
		_pose(statue, clip, 0.0)

		var fist: Transform3D = skeleton.get_bone_global_pose(hand)

		assert_gt((fist * (ArmorShotArts.ORB_LEAVES[1] as Vector3)).y, fist.origin.y + 0.4, clip)


## Ela dá duas voltas deitada em redor do cajado: ele fica em pé no mesmo lugar, e o pé que bate
## passa à frente dela na altura do peito.
func test_the_planted_staff_stands_still_while_she_goes_round_it() -> void:
	var statue: LivingArmorModel = _statue(ArmorTactics.MAGE)
	var skeleton: Skeleton3D = statue._body.get_node(CharacterModel.SKELETON_PATH)
	var hand: int = skeleton.find_bone(WeaponHands.MAIN_BONE)
	var foot: int = skeleton.find_bone(ArmorIron.KICKING_FOOT)
	var vault: Dictionary = ArmorShotArts.MAGE["moves"][&"staff_vault"]
	var clip: StringName = _worn(statue, vault)
	var stands: Vector3

	_pose(statue, clip, HUNG.x)
	stands = skeleton.get_bone_global_pose(hand) * WeaponHands.MAIN_GRIP_OFFSET

	for frame in int((HUNG.y - HUNG.x) / STEP):
		var fist: Transform3D

		_pose(statue, clip, HUNG.x + frame * STEP)
		fist = skeleton.get_bone_global_pose(hand)
		assert_lt((fist * WeaponHands.MAIN_GRIP_OFFSET).distance_to(stands), 0.03, "it stays")
		assert_lt(fist.basis.z.angle_to(Vector3.UP), 0.05, "and stands")

	for strike: Vector4 in vault["strikes"].slice(1):
		var kick: Vector3

		_pose(statue, clip, strike.x)
		kick = skeleton.get_bone_global_pose(foot).origin
		assert_gt(kick.z, 1.0, "ahead of her at %.2f" % strike.x)
		assert_between(kick.y, 0.8, 1.4)


func test_the_warrior_drags_the_point_on_the_ground_behind_him() -> void:
	var statue: LivingArmorModel = _statue(ArmorTactics.WARRIOR)
	var blade: ArmorIron = ArmorIron.all_of(statue)[0]
	var clip: StringName = _worn(statue, ArmorArts.WARRIOR["moves"][&"dragged_edge"])

	for frame in int((DRAGGED.y - DRAGGED.x) / STEP):
		var tip: Vector3

		_pose(statue, clip, DRAGGED.x + frame * STEP)
		tip = statue.to_local(blade.ends()[1])
		assert_between(tip.y, 0.0, 0.2, "on the ground")
		assert_lt(tip.z, -0.4, "behind him")


func test_each_step_rises_by_its_own_height_and_any_blow_can_hit_the_ground() -> void:
	var move: Dictionary = {
		"steps": [Vector3(0.0, 1.0, 1.0), Vector3(2.0, 3.0, 1.0)],
		"hops": [0.5, 0.2],
		"strikes": [Vector4(1.0, 1.0, 1.0, 90.0), Vector4(3.0, 1.0, 1.0, 90.0)],
	}

	assert_almost_eq(ArtBody._hop_height(move, 0.5), 0.5, 0.001)
	assert_almost_eq(ArtBody._hop_height(move, 1.5), 0.0, 0.001)
	assert_almost_eq(ArtBody._hop_height(move, 2.5), 0.2, 0.001)
	assert_false(ArtStrike.hits_ground(move, 1) or ArtStrike.hits_ground(move, 2))
	move["slams"] = true
	assert_true(ArtStrike.hits_ground(move, 2) and not ArtStrike.hits_ground(move, 1))
	move["slams"] = 1
	assert_true(ArtStrike.hits_ground(move, 1) and not ArtStrike.hits_ground(move, 2))


func test_each_step_can_stop_at_its_own_distance() -> void:
	var move: Dictionary = {"stops": [1.4, 1.0]}

	assert_eq(BossSteps.stop_of(move, 0), 1.4)
	assert_eq(BossSteps.stop_of(move, 1), 1.0)
	assert_eq(BossSteps.stop_of({"stop": 1.2}, 1), 1.2)
	assert_eq(BossSteps.stop_of({}, 0), BossSteps.STOP_SHORT)


## A assassina dava as estocadas de perto demais, com a cabeça dentro do peito dele.
func test_nobody_puts_the_head_through_the_hero() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var statue: LivingArmorModel = _statue(role)
		var skeleton: Skeleton3D = statue._body.get_node(CharacterModel.SKELETON_PATH)
		var head: int = skeleton.find_bone("Head")

		for name: StringName in _book(role)["moves"]:
			var move: Dictionary = _book(role)["moves"][name]

			if move.has("shoots"):
				continue

			for strike: Vector4 in move["strikes"]:
				var at: Vector3

				_pose(statue, _worn(statue, move), strike.x)
				at = skeleton.get_bone_global_pose(head).origin
				at.z -= _stands_at(move, strike.x)
				assert_gt(
					Vector2(at.x, at.z).length(),
					HERO_RADIUS + HEAD_RADIUS,
					"%s at %.2f" % [name, strike.x]
				)


## Uma versão do revés da assassina acabava de costas para ele. Quem dá a volta inteira pega em todo
## lado, olhe para onde olhar.
func test_whoever_strikes_looks_at_the_hero() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var statue: LivingArmorModel = _statue(role)
		var player: AnimationPlayer = statue._animation_player
		var skeleton: Skeleton3D = statue._body.get_node(CharacterModel.SKELETON_PATH)
		var head: int = skeleton.find_bone("Head")
		var straight: Basis = skeleton.get_bone_global_rest(head).basis.inverse()
		var ahead: Vector3 = straight * Vector3.BACK
		var crown: Vector3 = straight * Vector3.UP

		player.add_animation_library(ArtBody.LIBRARY, ArtBody.library_of(_book(role)))

		for name: StringName in _book(role)["moves"]:
			var move: Dictionary = _book(role)["moves"][name]

			# Quem atira fugindo o tem nas costas, e olha por cima do ombro (test_parting_orb).
			if move.has("roams"):
				continue

			for strike: Vector4 in move["strikes"].filter(_has_a_front):
				var neck: Basis
				var look: Vector3

				_pose(
					statue, "%s/%s" % [ArtBody.LIBRARY, String(move["clip"]).get_file()], strike.x
				)
				neck = skeleton.get_bone_global_pose(head).basis
				look = (neck * ahead) * Vector3(1.0, 0.0, 1.0)
				assert_lt(
					minf(look.angle_to(Vector3.BACK), (neck * crown).angle_to(Vector3.BACK)),
					FACING,
					"%s at %.2f" % [name, strike.x]
				)


func test_the_roll_goes_aside_head_first_and_ends_aiming() -> void:
	var sides: Dictionary[float, bool] = {}

	for draw in 6:
		var archer: Creature = _spawn(ArmorTactics.ARCHER, Vector3(0.0, 0.0, 12.0), draw)
		var artist: CreatureArtist = archer._artist
		var start: Vector3 = archer.global_position
		var way: Vector3 = ArmorShotArts.CROSSBOW["moves"][&"roll_bolt"]["aside"]
		var gone: Vector3

		artist._begin(&"roll_bolt")
		sides[artist._side] = true
		_act_until(archer, (way.x + way.y) * 0.5)
		assert_almost_eq(archer._body._lift.rotation.y, artist._side * PI * 0.5, 0.01, "head first")
		_act_until(archer, ArmorShotArts.CROSSBOW["moves"][&"roll_bolt"]["strikes"][0].x)
		gone = archer.global_position - start
		assert_almost_eq(gone.length(), way.z, 0.15)
		assert_gt(gone.dot(archer.global_basis.x * artist._side), way.z * 0.9)
		assert_almost_eq(archer._body._lift.rotation.y, 0.0, 0.001, "and faces the hero again")

	assert_eq(sides.size(), 2, "to either side")


## Quem não sai de lado sorteia o mesmo de antes: a luta dos outros bichos não muda.
func test_the_side_is_drawn_only_for_who_goes_aside() -> void:
	var first: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 3.0), 5)
	var other: Creature = _spawn(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 3.0), 5)

	first._artist._begin(&"windup_cut")
	other._random.randf_range(0.0, 1.0)
	assert_eq(first._random.randi(), other._random.randi())


## O clipe do golpe, já na biblioteca de quem o dá.
## O filme de 31/12 mostrou seis das nove cadeias da assassina abrindo com o mesmo salto.
func test_a_blow_just_used_gives_way_to_the_others() -> void:
	var assassin: Creature = _spawn(ArmorTactics.ASSASSIN, Vector3(0.0, 0.0, 5.0), 3)
	var artist: CreatureArtist = assassin._artist
	var fresh: float = ArtChoice.weight_of(artist, &"heart_seeker")

	artist._begin(&"heart_seeker")
	assert_almost_eq(ArtChoice.weight_of(artist, &"heart_seeker"), fresh * ArtChoice.STALE, 0.001)
	assert_almost_eq(
		ArtChoice.weight_of(artist, &"dash_stab"), 1.0, 0.001, "os outros não perdem nada"
	)
	artist._begin(&"spin_cut")
	artist._begin(&"heart_seeker")
	assert_lt(ArtChoice.weight_of(artist, &"heart_seeker"), fresh * 0.1, "de novo, ainda menos")

	for turn in ArtChoice.LATELY:
		artist._begin(&"flurry")

	assert_almost_eq(
		ArtChoice.weight_of(artist, &"heart_seeker"), fresh, 0.001, "descansado, volta inteiro"
	)


func _worn(statue: LivingArmorModel, move: Dictionary) -> StringName:
	if not statue._animation_player.has_animation_library(ArtBody.LIBRARY):
		statue._animation_player.add_animation_library(
			ArtBody.LIBRARY, ArtBody.library_of(_book(statue.role))
		)

	return StringName("%s/%s" % [ArtBody.LIBRARY, String(move["clip"]).get_file()])


func _has_a_front(strike: Vector4) -> bool:
	return strike.w < 360.0


## A que distância do herói o último passo antes deste segundo a deixou.
func _stands_at(move: Dictionary, second: float) -> float:
	var steps: Array = move["steps"]
	var last: int = steps.filter(func(step: Vector3) -> bool: return step.x < second).size() - 1

	return BossSteps.stop_of(move, last)


func _book(role: String) -> Dictionary:
	return ArtBook.BOOK_BY_ROLE.get(role, ArmorArts.WARRIOR)


## O maior passo (m) do pé enquanto está no chão, com o corpo andando a speed.
func _slip(statue: LivingArmorModel, clip: StringName, foot: String, ground: Vector3) -> float:
	var skeleton: Skeleton3D = statue._body.get_node(CharacterModel.SKELETON_PATH)
	var bone: int = skeleton.find_bone(foot)
	var seconds: float = statue._animation_player.get_animation(clip).length
	var spots: Array = []
	var lowest: float = INF
	var worst: float = 0.0

	for frame in int(seconds / STEP):
		var at: Vector3

		_pose(statue, clip, frame * STEP)
		at = skeleton.get_bone_global_pose(bone).origin
		spots.append(at + ground * frame * STEP)
		lowest = minf(lowest, at.y)

	for frame in range(1, spots.size()):
		if maxf(spots[frame].y, spots[frame - 1].y) < lowest + PLANTED:
			worst = maxf(worst, spots[frame].distance_to(spots[frame - 1]))

	return worst


## O giro de cada osso do corpo neste segundo do clipe.
func _pose(statue: LivingArmorModel, clip: StringName, second: float) -> Array:
	var skeleton: Skeleton3D = statue._body.get_node(CharacterModel.SKELETON_PATH)

	statue._animation_player.active = true
	statue._animation_player.play(clip, 0.0)
	statue._animation_player.seek(second, true)

	return range(skeleton.get_bone_count()).map(skeleton.get_bone_pose_rotation)


## O osso que mais muda de uma pose para a outra (rad).
func _gap(from: Array, to: Array) -> float:
	return (
		range(from.size())
		. map(func(bone: int) -> float: return (from[bone] as Quaternion).angle_to(to[bone]))
		. max()
	)


func _statue(role: String) -> LivingArmorModel:
	var statue: LivingArmorModel = autofree(SCENE.instantiate())

	statue.is_statue = true
	statue.role = role
	add_child(statue)

	return statue


func _act_until(creature: Creature, second: float) -> void:
	while creature._artist.is_busy() and creature._artist._clock < second:
		creature._artist.act(STEP)


func _spawn(role: String, spot: Vector3, draw: int) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = Creature.Species.LIVING_ARMOR
	creature.tactics = ArmorTactics.of_role(role)
	creature.is_archer = role == ArmorTactics.ARCHER
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.rotation.y = PI
	creature.group = [creature]
	creature.seed_random(draw)
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature
