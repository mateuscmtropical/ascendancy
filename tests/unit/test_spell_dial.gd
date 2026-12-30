extends GutTest
## The wheel of spells (SpellDial): the medallions in two groups, and what the middle tells of the
## one he points at.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController
var _wheel: SpellWheel
var _dial: SpellDial


func before_each() -> void:
	_player = PLAYER.instantiate()
	add_child_autofree(_player)
	_wheel = _player.get_node("SpellWheel")
	_dial = _wheel._dial


func test_the_great_spells_and_the_quick_ones_are_apart_on_the_ring() -> void:
	var groups: Array[Vector2i] = _dial.groups()

	assert_eq(groups.size(), 2)
	assert_eq(groups[0].x, 0)
	assert_eq(groups[1], Vector2i(groups[0].y + 1, _wheel.spells.size() - 1))

	for index in _wheel.spells.size():
		assert_eq(_wheel.spells[index] is QuickSpell, index > groups[0].y)


func test_the_levels_go_up_with_the_intelligence() -> void:
	var fireball: Node3D = _player.get_node("FireballSpell")
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var before: Vector2i = _wheel.facts().levels_of(fireball)

	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, 99, _player.get_node("Vitals"))

	assert_eq(before.y, FireballLevels.table().count())
	assert_eq(_wheel.facts().levels_of(fireball), Vector2i(before.y, before.y))
	assert_eq(_wheel.facts().levels_of(_player.get_node("CleaveSpell")), Vector2i.ONE)


func test_it_draws_every_spell_known_locked_or_without_mana() -> void:
	var vitals: Vitals = _player.get_node("Vitals")
	var combat: PlayerCombat = _player.get_node("PlayerCombat")

	watch_signals(_dial)
	_wheel._open()

	for points in [1, 99]:
		combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, points, vitals)

		for mana in [0.0, vitals.maximum(Vitals.Pool.MANA)]:
			vitals.recall(Vitals.Pool.MANA, mana)

			for index in range(-1, _wheel.spells.size()):
				_dial.selected_index = index
				_dial.queue_redraw()
				await wait_process_frames(1)

	assert_signal_emitted(_dial, "draw")
	assert_true(_dial.visible)


func test_it_shows_his_mana_coming_back_while_he_chooses() -> void:
	var vitals: Vitals = _player.get_node("Vitals")

	vitals.recall(Vitals.Pool.MANA, 5.0)
	_wheel._open()
	await wait_process_frames(2)
	vitals.recall(Vitals.Pool.MANA, 40.0)
	await wait_process_frames(3)

	assert_almost_eq(float(_dial._shown_mana), 40.0, 2.0)
