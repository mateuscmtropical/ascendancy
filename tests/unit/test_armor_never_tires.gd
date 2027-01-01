extends GutTest
## Nenhuma armadura viva se cansa (item 44 do dono, 01/01): "os assassinos estão ficando com tempo
## de fadiga, não pode ter isso"; "no Elden Ring e no DMC é assim, o boss para e se movimenta, não
## fica cansado". A abertura delas é andar em volta do herói, de pé na guarda e de olhos nele
## (test_armor_hunting). Aqui fica proibida a pose, nos clipes, nos golpes e no corpo delas.

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const STEP: float = 1.0 / 60.0
const SECONDS: float = 24.0
const GUARD: StringName = &"Idle"
const WEARY: Array[String] = ["wind", "tire", "breath", "pant", "spent", "wear", "exhaust", "rest"]
## O quanto (m) a cabeça desce com o corpo inclinado de quem corre.
const LEANS: float = 0.15
## Em quanto tempo (s) ela volta à guarda depois de um golpe.
const SETTLES: float = 0.4
## A que passo (m/s) o herói vai atrás dela, e de que distância (m) bate.
const ADVANCE: float = 4.6
const SWORD: float = 1.4

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_no_clip_of_theirs_shows_weariness() -> void:
	for clip: String in ArtBook.LIBRARIES[&"armor"].get_animation_list():
		var own: String = clip.get_slice("_", 1).to_lower()

		assert_false(WEARY.any(func(word: String) -> bool: return own.begins_with(word)), clip)


## Um golpe que não acerta, não anda e não atira seria só um descanso.
func test_no_move_of_theirs_is_only_a_rest() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var moves: Dictionary = _spawn(role)._artist._moves

		for move: StringName in moves:
			assert_true(
				(
					not moves[move].get("strikes", []).is_empty()
					or not moves[move].get("steps", []).is_empty()
				),
				"%s %s" % [role, move]
			)


## Entre os golpes a cabeça dela nunca desce da altura da guarda: arfando, a da assassina caía para
## menos de um metro.
func test_between_blows_they_stay_up_in_their_guard() -> void:
	for role: String in LivingArmorModel.BODY_BY_ROLE:
		var armor: Creature = _spawn(role)
		var player: AnimationPlayer = armor.pose_player()
		var guard: float = _guard_height(armor)
		var lowest: float = INF
		var free: float = 0.0

		armor.alert()

		for step in ceili(SECONDS / STEP):
			_lead(armor)
			armor._physics_process(STEP)
			player.advance(STEP)
			free = 0.0 if armor._artist.is_busy() else free + STEP

			if free > SETTLES:
				lowest = minf(lowest, _head_height(armor))

		assert_gt(lowest, guard - LEANS, "%s, in its guard %.2f" % [role, guard])


## Até onde a cabeça desce na guarda parada.
func _guard_height(armor: Creature) -> float:
	var player: AnimationPlayer = armor.pose_player()
	var lowest: float = INF

	player.play(GUARD, 0.0)
	player.advance(0.0)

	for share in 8:
		player.advance(player.current_animation_length / 8.0)
		lowest = minf(lowest, _head_height(armor))

	return lowest


func _head_height(armor: Creature) -> float:
	var skeleton: Skeleton3D = armor._body._head_skeleton
	var head: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone("Head"))

	return (skeleton.global_transform * head.origin).y - armor.global_position.y


func _lead(armor: Creature) -> void:
	var way: Vector3 = (armor.global_position - _prey.global_position).slide(Vector3.UP)

	if way.length() > SWORD:
		_prey.global_position += way.normalized() * ADVANCE * STEP

	_prey.look_at(armor.global_position + Vector3.FORWARD * 0.001, Vector3.UP, true)


func _spawn(role: String) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = ARMOR
	creature.tactics = ArmorTactics.of_role(role)
	creature.tactics.rank = ArmorRank.of(ArmorRank.Grade.SWORN)
	creature.is_archer = role == ArmorTactics.ARCHER
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = Vector3(0.0, 0.0, 6.0)
	creature.group = [creature]
	creature.seed_random(3)
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature
