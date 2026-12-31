extends GutTest
## Os clipes das armaduras vivas (tools_src/armor_moves.py) no corpo delas: a estátua tem a pose da
## classe e desperta dela à guarda sem pulo, o pé de apoio não patina no passo, o cajado fica em pé
## na mão, quem bate está de frente, e quem sai de lado rola para onde vai e já chega mirando.

const SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const STEP: float = 1.0 / 60.0
const GAITS: Array[StringName] = [&"Walk", &"Run", &"Guard_Run"]
## O pé a menos disto (m) do ponto mais baixo dele está no chão, e ali anda no máximo isto (m) por
## quadro.
const PLANTED: float = 0.006
const MAX_SLIP: float = 0.012
## Quanto (rad) um osso pode mudar de um clipe para o que continua dele: um joelho a mais de um dedo
## do lugar já se veria pular, e o que sobra some na emenda.
const SAME_POSE: float = 0.12
## O rosto no máximo a isto (rad) do herói na hora do acerto.
const FACING: float = 1.2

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
## herói, patinava.
func test_no_foot_slides_in_the_gaits() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var statue: LivingArmorModel = _statue(role)

		for clip: StringName in GAITS.filter(statue._animation_player.has_animation):
			var speed: float = CreatureStride.CLIP_SPEED_BY_MODEL["living_armor_model"][clip]

			for foot: String in ["ball_l", "ball_r"]:
				assert_lt(
					_slip(statue, clip, foot, speed), MAX_SLIP, "%s %s %s" % [role, clip, foot]
				)


func test_the_staff_stands_up_in_the_fist() -> void:
	var statue: LivingArmorModel = _statue(ArmorTactics.MAGE)
	var skeleton: Skeleton3D = statue._body.get_node(CharacterModel.SKELETON_PATH)
	var hand: int = skeleton.find_bone(ArmorArts.ORB_LEAVES[0])

	# Correndo, ela o leva deitado ao lado.
	for clip: StringName in [&"Rest", &"Idle", &"Walk"]:
		_pose(statue, clip, 0.0)

		var fist: Transform3D = skeleton.get_bone_global_pose(hand)

		assert_gt((fist * (ArmorArts.ORB_LEAVES[1] as Vector3)).y, fist.origin.y + 0.4, clip)


## Uma versão do revés da assassina acabava de costas para ele.
func test_whoever_strikes_looks_at_the_hero() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var statue: LivingArmorModel = _statue(role)
		var player: AnimationPlayer = statue._animation_player
		var skeleton: Skeleton3D = statue._body.get_node(CharacterModel.SKELETON_PATH)
		var head: int = skeleton.find_bone("Head")
		var ahead: Vector3 = (
			skeleton.get_bone_global_rest(head).basis.inverse() * Vector3(0.0, 0.0, 1.0)
		)

		player.add_animation_library(ArtBody.LIBRARY, ArtBody.library_of(_book(role)))

		for name: StringName in _book(role)["moves"]:
			var move: Dictionary = _book(role)["moves"][name]

			for strike: Vector4 in move["strikes"]:
				var look: Vector3

				_pose(
					statue, "%s/%s" % [ArtBody.LIBRARY, String(move["clip"]).get_file()], strike.x
				)
				look = skeleton.get_bone_global_pose(head).basis * ahead
				look.y = 0.0
				assert_lt(look.angle_to(Vector3.BACK), FACING, "%s at %.2f" % [name, strike.x])


func test_the_roll_goes_aside_head_first_and_ends_aiming() -> void:
	var sides: Dictionary[float, bool] = {}

	for draw in 6:
		var archer: Creature = _spawn(ArmorTactics.ARCHER, Vector3(0.0, 0.0, 12.0), draw)
		var artist: CreatureArtist = archer._artist
		var start: Vector3 = archer.global_position
		var way: Vector3 = ArmorArts.CROSSBOW["moves"][&"roll_bolt"]["aside"]
		var gone: Vector3

		artist._begin(&"roll_bolt")
		sides[artist._side] = true
		_act_until(archer, (way.x + way.y) * 0.5)
		assert_almost_eq(archer._body._lift.rotation.y, artist._side * PI * 0.5, 0.01, "head first")
		_act_until(archer, ArmorArts.CROSSBOW["moves"][&"roll_bolt"]["strikes"][0].x)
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


func _book(role: String) -> Dictionary:
	return ArtBook.BOOK_BY_ROLE.get(role, ArmorArts.WARRIOR)


## O maior passo (m) do pé enquanto está no chão, com o corpo andando a speed.
func _slip(statue: LivingArmorModel, clip: StringName, foot: String, speed: float) -> float:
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
		spots.append(at + Vector3.BACK * speed * frame * STEP)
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
