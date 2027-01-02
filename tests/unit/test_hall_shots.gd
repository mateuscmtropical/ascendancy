extends GutTest
## Os tiros das armaduras dentro da masmorra fechada, com os salões onde o jogo os põe: embaixo do
## portão do castelo, a quilômetros da origem do mundo. Ali o virote da arqueira e o orbe da maga
## nasciam fora da masmorra, e o dono via a animação sem nada sair (item 39, 01/01).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_hall_shots_progress.cfg"
## O portão no mundo (ArmorKeepPlan), com os salões KeepDoor.DEPTH abaixo.
const GATE: Vector3 = Vector3(-3898.0, 29.6, 4315.5)
const SHOOTERS: Array[String] = [ArmorTactics.ARCHER, ArmorTactics.MAGE]
## Da arma dela ao tiro que acabou de sair.
const AT_HAND: float = 2.6
const AHEAD: float = 7.0
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH

var _halls: KeepHalls
var _hero: PlayerController
var _combat: PlayerCombat
var _usual_ledger: String


func before_all() -> void:
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.set_physics_process(false)
	_combat = _hero.get_node(^"PlayerCombat")
	_halls = KeepHalls.raise()
	add_child(_halls)
	_halls.global_position = GATE + Vector3.DOWN * KeepDoor.DEPTH
	_halls.doorstep = GATE
	_halls.take_in(_hero, null)
	await wait_physics_frames(2)


func after_all() -> void:
	_halls.free()
	_hero.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


## Toda arqueira e toda maga, com cada um dos tiros dela: o tiro sai da mão e vai para o herói.
func test_every_shot_leaves_the_hand_of_who_shoots() -> void:
	var tried: int = 0

	for listed: Array in _posts():
		var guard: Creature = await _raise(listed)

		_hero.global_position = guard.global_position + guard.global_basis.z * AHEAD

		for name: StringName in _shots_of(guard):
			var move: Dictionary = guard._artist._moves[name]
			var shots: Array = _loosed_by(guard, move)

			tried += 1
			assert_eq(shots.size(), int(move["shoots"]), "%s %s" % [listed[1], name])

			for shot: Node3D in shots:
				assert_lt(
					shot.global_position.distance_to(guard.global_position),
					AT_HAND,
					"%s %s" % [listed[1], name]
				)
				var toward := shot.global_position.direction_to(_hero.global_position)
				var way: Vector3 = (
					shot._velocity.normalized()
					if shot is CreatureArrow
					else shot.global_position.direction_to(shot.target)
				)
				assert_gt(way.dot(toward), 0.0, "%s %s" % [listed[1], name])
				shot.free()

		guard.free()

	assert_gt(tried, 20)


## Sem nada montado à mão: ela o vê, atira, e ele se fere de longe.
func test_who_stands_in_their_sight_is_hurt_from_afar() -> void:
	for role in SHOOTERS:
		var listed: Array = _posts().filter(func(one: Array) -> bool: return one[1] == role)[0]
		var guard: Creature = await _raise(listed)
		var hurt: float = 0.0

		_combat.vitals.refill()
		_hero.global_position = guard.global_position + guard.global_basis.z * AHEAD
		guard.seed_random(7)
		guard.alert()

		for _tick in 60 * 8:
			await get_tree().physics_frame
			hurt = _combat.vitals.maximum(HEALTH) - _combat.vitals.value(HEALTH)

			if hurt > 0.0:
				break

		assert_gt(hurt, 0.0, role)
		guard.free()


func _posts() -> Array:
	return HallsDressing.GUARDS.filter(func(listed: Array) -> bool: return listed[1] in SHOOTERS)


func _raise(listed: Array) -> Creature:
	var band: HallGuards = _halls.guards[listed[0]]

	band.dismiss()
	band._raise_one(listed)
	await wait_physics_frames(2)

	return band.band()[0]


func _shots_of(guard: Creature) -> Array:
	return guard._artist._moves.keys().filter(
		func(name: StringName) -> bool: return guard._artist._moves[name].has("shoots")
	)


## Os tiros que este golpe acabou de pôr no ar.
func _loosed_by(guard: Creature, move: Dictionary) -> Array:
	var before: Array = guard.get_parent().get_children()

	ArtStrike.land(guard, move, move["strikes"][0], 1, 1.0)

	return guard.get_parent().get_children().filter(
		func(one: Node) -> bool:
			return one not in before and (one is CreatureArrow or one is ArmorSpells)
	)
