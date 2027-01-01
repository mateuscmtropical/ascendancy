extends GutTest
## Lentidão temporária no herói (item 14: PlayerController.slow, chamada pelo orbe de fuga da maga):
## reduz andar, trotar e correr para a fração pedida durante o tempo dado e volta ao normal depois.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)

	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)


func after_each() -> void:
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	Input.action_release(&"walk")


func test_slow_reduces_walk_jog_and_sprint_and_wears_off() -> void:
	await wait_physics_frames(10)

	# Trota a velocidade cheia, depois aplica lentidão 60% por 1,2 s.
	Input.action_press(&"move_forward")
	await wait_physics_frames(45)
	var full_jog: float = Vector2(_player.velocity.x, _player.velocity.z).length()

	_player.slow(0.6, 1.2)
	await wait_physics_frames(30)
	var slowed_jog: float = Vector2(_player.velocity.x, _player.velocity.z).length()

	assert_almost_eq(slowed_jog, full_jog * 0.6, 0.25, "jogging slowed to ~60% of normal speed")

	# Correndo (sprint) também fica reduzido a ~60%.
	Input.action_press(&"sprint")
	_player.slow(0.6, 1.2)
	await wait_physics_frames(35)
	var slowed_sprint: float = Vector2(_player.velocity.x, _player.velocity.z).length()

	assert_almost_eq(
		slowed_sprint,
		PlayerController.SPEED_BY_STANCE[PlayerController.Stance.SPRINT] * 0.6,
		0.35,
		"sprinting slowed to ~60% of normal speed"
	)

	# Andando (walk) também fica reduzido a ~60%.
	Input.action_release(&"sprint")
	Input.action_press(&"walk")
	_player.slow(0.6, 1.2)
	await wait_physics_frames(30)
	var slowed_walk: float = Vector2(_player.velocity.x, _player.velocity.z).length()

	assert_almost_eq(
		slowed_walk,
		PlayerController.SPEED_BY_STANCE[PlayerController.Stance.WALK] * 0.6,
		0.15,
		"walking slowed to ~60% of normal speed"
	)

	# Depois de 1,2 s volta à velocidade cheia.
	Input.action_release(&"walk")
	await wait_physics_frames(90)
	var recovered_jog: float = Vector2(_player.velocity.x, _player.velocity.z).length()

	assert_almost_eq(recovered_jog, full_jog, 0.2, "speed recovers after slow expires")


func test_slow_keeps_stronger_share_and_longer_duration_when_reapplied() -> void:
	await wait_physics_frames(5)
	_player.slow(0.7, 0.5)
	_player.slow(0.55, 1.2)
	assert_almost_eq(_player._gait.slow_scale(), 0.55, 0.001, "keeps stronger slow")
	_player.slow(0.8, 0.4)
	assert_almost_eq(_player._gait.slow_scale(), 0.55, 0.001, "weaker slow does not override")
	assert_almost_eq(_player._gait._slow_left, 1.2, 0.05, "shorter slow does not shorten")


func test_mage_parting_orb_hit_slows_the_hero() -> void:
	var mage: Creature = Creature.new()
	var chest: Vector3
	var orb: ArmorSpells

	mage.species = Creature.Species.LIVING_ARMOR
	mage.tactics = ArmorTactics.of_role(ArmorTactics.MAGE)
	mage.prey = _player
	mage.ground = func(_x: float, _z: float) -> float: return 0.0
	mage.position = Vector3(0.0, 0.0, 6.0)
	mage.group = [mage]
	add_child_autofree(mage)
	mage.set_physics_process(false)
	await wait_physics_frames(5)

	chest = _player.global_position + Vector3.UP
	orb = ArmorSpells.loose(mage, 12.0, chest, chest + Vector3.BACK * 1.2)
	orb.binds = 1.2
	orb._physics_process(0.2)

	assert_almost_eq(
		_player._gait.slow_scale(),
		ArmorSpells.BOUND_SHARE,
		0.001,
		"parting orb binds and slows the hero"
	)
