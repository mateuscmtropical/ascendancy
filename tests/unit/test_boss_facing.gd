extends GutTest
## O cavaleiro bate para o lado em que o herói está (dono, 22/12: "estava atacando ao contrário do
## que o lado que meu personagem estava"): quem anda em volta dele não fica nas costas, e a luta é
## no nível do herói. Medido antes: 30% dos golpes saíam com o herói atrás dele.

const STEP: float = 1.0 / 60.0
const FIGHT_SECONDS: float = 60.0
const AROUND: float = 2.2
## Graus por segundo em volta dele: andando (3,5 m/s) e correndo.
const PACES: Array[float] = [90.0, 150.0]
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _boss: Boss
var _target: Node3D


func before_each() -> void:
	_target = add_child_autofree(Node3D.new())
	_target.position = Vector3(0.0, 0.0, AROUND)
	_boss = Boss.new(&"boss_2")
	_boss.prey = _target
	_boss.ground = func(_x: float, _z: float) -> float: return 0.0
	_boss.seed_random(11)
	add_child_autofree(_boss)
	_boss.set_physics_process(false)


func test_no_blow_goes_away_from_a_hero_who_circles_him(
	pace: float = use_parameters(PACES)
) -> void:
	for phase in [1, 2, 3]:
		var off: Array = _circle(phase, pace)
		var worst: float = off.max()

		gut.p("%d deg/s, phase %d: %d blows, worst %.0f off" % [pace, phase, off.size(), worst])
		assert_gt(off.size(), 20)
		assert_lt(worst, 90.0)


## A masmorra dele fica girada meia volta no mundo: ele ia até o herói e batia de costas.
func test_he_faces_the_hero_inside_a_dungeon_that_was_turned() -> void:
	var dungeon: Node3D = add_child_autofree(Node3D.new())

	dungeon.rotation.y = PI
	_boss.reparent(dungeon, false)
	_boss.rouse()

	for off in _circle(1, PACES[0]):
		assert_lt(off, 90.0)

	_boss.reparent(self, false)


func test_a_hero_behind_him_gets_a_turning_blow() -> void:
	_boss.rouse()
	_target.position = Vector3(0.0, 0.0, -AROUND)

	assert_eq(_boss.pick_move(AROUND), &"whirling_fangs")
	_boss.phase = 2
	_boss._weapon = KnightArms.SWORD
	assert_eq(_boss.pick_move(AROUND), &"wide_spin")


func test_a_boss_fights_at_the_level_of_a_hero_above_him() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var own: int = BossCatalog.of(&"boss_2")["level"]

	add_child_autofree(player)
	player.set_physics_process(false)
	(player.get_node(^"PlayerCombat") as PlayerCombat).set_level(own + 10)
	_boss.prey = player
	assert_eq(_boss.level, own)
	_boss.rouse()

	assert_eq(_boss.level, own + 10)
	assert_almost_eq(
		HeroLevel.boss_share(_boss.level) * HeroLevel.damage_scale(own + 10), 1.0, 0.001
	)

	(player.get_node(^"PlayerCombat") as PlayerCombat).set_level(1)
	assert_eq(HeroLevel.met_by(player, own), own, "never below his own")


## Quantos graus o herói estava fora da frente dele em cada acerto que não pega em volta.
func _circle(phase: int, pace: float) -> Array:
	var off: Array = []
	var angle: float = 0.0

	_boss.rouse()
	_boss.phase = phase
	_boss._weapon = KnightArms.DAGGERS if phase == 1 else KnightArms.SWORD

	for frame in roundi(FIGHT_SECONDS / STEP):
		angle += deg_to_rad(pace) * STEP
		_target.global_position = (
			_boss.global_position + Vector3(sin(angle), 0.0, cos(angle)) * AROUND
		)
		off.append_array(_off_if_landing())
		_boss._physics_process(STEP)

	_boss.stand_down()

	return off


func _off_if_landing() -> Array:
	if _boss.current_move() == &"" or _boss.seconds_to_strike() > STEP:
		return []

	if _boss._next_strike().w >= 360.0:
		return []

	var to_target: Vector3 = _target.global_position - _boss.global_position

	return [rad_to_deg(_boss.global_basis.z.angle_to(to_target))]
