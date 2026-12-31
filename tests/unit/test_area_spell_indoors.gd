extends GutTest
## As magias que caem numa área do mapa (AreaSpell) dentro de um salão fechado: a explosão cabe
## entre o piso, as paredes e a abóbada, a câmera de mira não atravessa o telhado, e o dragão, que
## desce do céu, não vem.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const EFFECT_SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")
const HALL: AABB = AABB(Vector3(-20.0, -1.0, -12.0), Vector3(40.0, 17.0, 24.0))
const ROOF: float = 16.0
const SETTLE_SECONDS: float = 1.6

var _player: PlayerController
var _spell: ExplosionSpell
var _drone: AimDrone


func before_each() -> void:
	_add_slab(Vector3.DOWN * 0.5)
	_add_slab(Vector3.UP * (ROOF + 0.5))
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_player.global_position = Vector3(0.0, 0.1, 9.0)
	_spell = _player.get_node(^"ExplosionSpell")
	_drone = _player.get_node(^"AimDrone")
	_player.make_camera_current()
	_spell.room = HALL
	await wait_physics_frames(2)


func after_each() -> void:
	_spell.cancel()


## Do alto o alvo parava em cima do telhado; encostado na parede, ele vai para o meio do salão.
func test_the_aim_stays_on_the_floor_between_the_walls() -> void:
	var inside: AABB = HALL.grow(-AreaSpell.ROOM_MARGIN + 0.01)

	_spell.begin_charge()

	for step: Vector2 in [Vector2(90.0, 0.0), Vector2(-200.0, 90.0), Vector2(0.0, -300.0)]:
		var target: Vector3

		_spell.move_aim(step)
		target = _spell.target_now()
		assert_almost_eq(target.y, 0.0, 0.05, str(step))
		assert_true(inside.has_point(Vector3(target.x, 7.0, target.z)), str(step))
		assert_gt(_spell._distance_to_caster(target), ExplosionSpell.ROOM_NEAREST - 0.1, str(step))


func test_the_aiming_view_stays_in_the_hall_with_the_target_in_the_middle() -> void:
	var screen: Vector2 = get_viewport().get_visible_rect().size

	_spell.begin_charge()

	for aim: Vector2 in [Vector2(0.0, -14.0), Vector2(15.0, -9.0), Vector2(-15.0, -9.0)]:
		var seen: Vector2

		_spell.aim_offset = aim
		await wait_seconds(SETTLE_SECONDS)
		seen = _drone.unproject_position(_spell.target_now()) / screen

		assert_true(_drone.current)
		assert_true(HALL.has_point(_drone.global_position), "%s: under the roof" % aim)
		assert_gt(_drone.global_position.y, 8.0, "%s: from above" % aim)
		assert_between(seen.x, 0.4, 0.6, str(aim))
		assert_between(seen.y, 0.45, 0.75, str(aim))


## O estouro cheio só enche o salão, os círculos param na abóbada e o chão do mundo, que está por
## cima do salão, fica como estava.
func test_the_whole_blast_stays_in_the_hall() -> void:
	var ground: BlastGround = BlastGround.new()
	var crown: float
	var impact: Impact

	add_child_autofree(ground)
	ground.get_node(^"Body").collision_layer = 0
	watch_signals(_spell)
	_spell.begin_charge()
	crown = _spell._effect.charge_radius * MagicCircleStack.LAYOUT[-1].x
	assert_between(crown, 11.0, ROOF)

	_spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	_spell.release()
	await wait_seconds(ExplosionSpell.HUSH_SECONDS + 0.4)
	impact = get_signal_parameters(_spell, "blasted")[0]

	assert_eq(impact.energy, ExplosionSpell.MAX_ENERGY, "all the strength of the charge")
	assert_almost_eq(impact.blast_radius, HALL.size.z * 0.5, 0.01)
	assert_almost_eq(ground.height_at(impact.origin), 0.0, 0.01, "no hole in the world above")


## O fogo de qualquer carga cabe debaixo da abóbada, e a nuvem, que nasceria acima do telhado, nem
## aparece.
func test_there_is_fire_but_no_cloud() -> void:
	var effect: ExplosionEffect = EFFECT_SCENE.instantiate()
	var cloud: MushroomCloud = effect.get_node(^"Mushroom")

	add_child_autofree(effect)
	effect.play_blast(ExplosionSpell.MAX_ENERGY, true)
	await wait_seconds(MushroomCloud.CAP_APPEAR_DELAY + 0.3)

	assert_true(cloud._fireball.is_visible_in_tree())
	assert_lt(cloud._radius * MushroomCloud.FIREBALL_END_SHARE, ROOF * 0.5)

	for part: Node3D in [cloud._body, cloud._cap_puffs, cloud._condensation, cloud._smoke_balls]:
		assert_false(part.is_visible_in_tree(), part.name)


## Os círculos do dragão ficam a 100 m de altura: debaixo de um teto ele não vem, e a roda diz por
## quê.
func test_the_dragon_needs_the_open_sky_and_the_wheel_says_so() -> void:
	var dragon: DragonSpell = _player.get_node(^"DragonSpell")
	var combat: PlayerCombat = _player.get_node(^"PlayerCombat")
	var wheel: SpellWheel = _player.get_node(^"SpellWheel")

	combat.attributes.set_level(
		HeroAttributes.Stat.INTELLIGENCE, HeroAttributes.MAX_LEVEL, combat.vitals
	)
	dragon.room = HALL
	assert_false(wheel.can_use(dragon))
	assert_eq(SpellFacts.refusal_of(dragon), SpellFacts.NEEDS_THE_SKY)
	wheel.call(&"_charge", dragon)
	assert_null(wheel.charging_spell)

	dragon.room = AABB()
	assert_true(wheel.can_use(dragon))
	assert_eq(SpellFacts.refusal_of(dragon), SpellFacts.IN_THE_AIR)


func _add_slab(middle: Vector3) -> void:
	var slab: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(120.0, 1.0, 120.0)
	slab.add_child(shape)
	slab.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(slab)
	slab.global_position = middle
