extends GutTest
## O chefe que apanha dobra o tronco para longe do golpe e volta, sem perder o golpe dele nem tirar
## os pés do chão (BossRecoil), e o golpe segurado no broquel brilha e faz o corpo ceder.

const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
const BOSSES: Array[StringName] = [
	&"floor_boss",
	&"boss_2",
	&"boss_3",
	&"mini_island",
	&"mini_east",
	&"mini_north",
	&"mini_southwest",
	&"mini_south"
]
const HEADS: Array[String] = ["Head", "head"]
const FEET: Array[String] = ["foot_l", "foot_r", "foot.L", "foot.R", "hindfoot.L", "forefoot.L"]

var _most: float = 0.0
var _foot_moved: float = 0.0
var _still: Dictionary[int, Transform3D] = {}


func test_every_boss_bends_away_and_comes_back() -> void:
	for id in BOSSES:
		var boss: Boss = _standing(id)
		var body: BossBody = boss._boss_body()
		var rig: Skeleton3D = body._model.find_children("*", "Skeleton3D", true, false)[0]
		var clip: StringName = body._animation_player.current_animation

		await wait_process_frames(3)
		body._animation_player.active = false
		_still.clear()
		_most = 0.0
		_foot_moved = 0.0
		# Depois da atualização o esqueleto devolve a pose do clipe: mede-se nela.
		rig.skeleton_updated.connect(_measure.bind(rig))
		rig.set_bone_pose_scale(0, rig.get_bone_pose_scale(0))
		await wait_process_frames(2)
		body.slid(-boss.global_basis.z * TUNING.push_most)
		body._flinch_tween.kill()

		for frame in 90:
			await wait_process_frames(1)

			if not body._recoil.active:
				break

		assert_between(_most, 6.0, 60.0, "%s bends" % id)
		assert_lt(_foot_moved, 0.02, "%s keeps its feet" % id)
		assert_false(body._recoil.active, "%s settles" % id)
		assert_eq(body._animation_player.assigned_animation, String(clip), "%s keeps its clip" % id)
		boss.free()


func test_the_flinch_does_not_push_the_boss_nor_stop_its_blow() -> void:
	var boss: Boss = _standing(&"mini_east")
	var spot: Vector3 = boss.global_position
	var played: float

	boss._start_move(&"quick_cuts")
	played = boss._boss_body()._animation_player.current_animation_position
	boss._boss_body().show_hit()

	assert_eq(boss._boss_body().slid(Vector3.BACK), Vector3.ZERO)
	assert_eq(boss.global_position, spot)
	assert_eq(boss.current_move(), &"quick_cuts")
	assert_eq(boss._boss_body()._animation_player.current_animation, "quick_cuts")
	assert_eq(boss._boss_body()._animation_player.current_animation_position, played)


func test_a_blocked_blow_shines_like_steel_and_gives_way_a_little() -> void:
	var ground: Node3D = add_child_autofree(Node3D.new())
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.GOBLIN, false)
	ground.add_child(body)
	body.show_hit(true)

	assert_true(body._is_flash_shown, "shines")
	assert_ne(body._flash_look, CreatureFlinch.flash_look(false), "not the white of a wound")
	assert_eq(body.slid(Vector3.BACK, true), Vector3.ZERO, "stands where it is")

	body._flinch_tween.pause()
	body._flinch_tween.custom_step(CreatureFlinch.OUT_SECONDS)

	var tilt: float = body._model.basis.y.angle_to(body._model_rest.basis.y)
	var whole: float = CreatureFlinch.LEAN_BY_SPECIES[Creature.Species.GOBLIN]

	assert_between(tilt, whole * 0.2, whole * 0.7, "less than from a wound")
	body.show_hit()
	assert_eq(body._flash_look, CreatureFlinch.flash_look(false), "white again when it hurts")


func _standing(id: StringName) -> Boss:
	var boss: Boss = add_child_autofree(Boss.new(id))
	var prey: Node3D = add_child_autofree(Node3D.new())

	prey.position = Vector3(0.0, 0.0, 3.0)
	boss.prey = prey
	boss.set_physics_process(false)
	boss._state = Boss.State.CHASE

	return boss


## O quanto a cabeça e os pés saíram de onde estavam na primeira medida.
func _measure(rig: Skeleton3D) -> void:
	var head: int = HEADS.map(rig.find_bone).max()
	var up: Vector3 = rig.get_bone_global_pose(head).basis.y

	for bone: int in FEET.map(rig.find_bone) + [head]:
		if bone >= 0 and not _still.has(bone):
			_still[bone] = rig.get_bone_global_pose(bone)

	_most = maxf(_most, rad_to_deg(_still[head].basis.y.angle_to(up)))

	for bone: int in FEET.map(rig.find_bone):
		if bone >= 0:
			_foot_moved = maxf(
				_foot_moved, _still[bone].origin.distance_to(rig.get_bone_global_pose(bone).origin)
			)
