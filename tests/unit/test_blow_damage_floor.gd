extends GutTest
## O mesmo golpe de mão no mesmo bicho tira sempre quase o mesmo (F05 da comparação com os Souls):
## pegando de raspão ainda tira 70% do dano cheio, nunca zero. Magia continua caindo com a distância
## e golpe que não encosta continua sem tirar nada.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SWORD_ENERGY: float = 60.0
const RADIUS: float = 1.0

var _player: PlayerController


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_player.position = Vector3(0.0, 0.0, 30.0)


func test_a_grazing_hand_blow_takes_most_of_its_full_damage() -> void:
	var full: float = _damage_at(0.0, _player)
	var grazing: float = _damage_at(RADIUS * 0.95, _player)

	assert_gt(full, 0.0)
	assert_almost_eq(grazing, full * CreatureBlows.HAND_BLOW_FLOOR_SHARE, 0.5)


func test_the_same_blow_never_swings_more_than_the_floor_allows() -> void:
	var full: float = _damage_at(0.0, _player)

	for step in 10:
		var damage: float = _damage_at(RADIUS * step / 10.0, _player)

		assert_between(damage, full * CreatureBlows.HAND_BLOW_FLOOR_SHARE - 0.01, full + 0.01)


func test_a_blow_that_does_not_touch_takes_nothing() -> void:
	assert_eq(_damage_at(RADIUS * 3.0, _player), 0.0)


func test_a_spell_still_falls_off_with_distance() -> void:
	var spell: Node3D = add_child_autofree(Node3D.new())
	var full: float = _damage_at(0.0, spell)
	var grazing: float = _damage_at(RADIUS * 0.95, spell)

	assert_lt(grazing, full * 0.5, "a borda da magia tira bem menos que o centro")


func test_the_floor_is_only_for_hand_blows_of_the_player() -> void:
	var blast: Impact = Impact.new(Vector3.ZERO, Vector3.FORWARD, 4.0, 400.0)

	assert_eq(
		CreatureBlows.damage_of(blast, 10.0, _player.get_node("ExplosionSpell")),
		Vitals.damage_from_energy(10.0)
	)


## Dano que um golpe redondo de by, com o centro a away metros da pele do bicho, tira de um slime
## grande (aguenta vários golpes).
func _damage_at(away: float, by: Node3D) -> float:
	var creature: Creature = Creature.new()
	var body_radius: float

	creature.species = Creature.Species.SLIME_BRUTE
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	add_child_autofree(creature)
	body_radius = CreatureStats.BODY_BY_SPECIES[creature.species].x

	var before: float = creature.vitals.value(Vitals.Pool.HEALTH)
	var height: float = CreatureStats.BODY_BY_SPECIES[creature.species].y * 0.5
	var center: Vector3 = Vector3(0.0, height, body_radius + away)

	creature.take_world_impact(Impact.new(center, Vector3.FORWARD, RADIUS, SWORD_ENERGY), by)

	return before - creature.vitals.value(Vitals.Pool.HEALTH)
