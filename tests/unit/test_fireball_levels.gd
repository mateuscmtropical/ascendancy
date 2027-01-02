extends GutTest
## The levels of the fireball (FireballLevels, owner 27/12): the Intelligence of the hero says how
## far he can charge it, each level is stronger than the one before, and the player can see and hear
## which one he is on.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const INTELLIGENCE: HeroAttributes.Stat = HeroAttributes.Stat.INTELLIGENCE
const MANA: Vitals.Pool = Vitals.Pool.MANA
const STEP: float = 1.0 / 60.0

var _player: PlayerController
var _wheel: SpellWheel
var _vitals: Vitals
var _spell: FireballSpell
var _levels: FireballLevels = FireballLevels.table()


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_wheel = _player.get_node("SpellWheel")
	_vitals = _player.get_node("Vitals")
	_spell = _player.get_node("FireballSpell")


func test_the_table_has_a_line_for_every_level_and_only_goes_up() -> void:
	assert_eq(_levels.intelligence.size(), _levels.seconds.size())
	assert_eq(
		_levels.intelligence[0],
		HeroAttributes.START_LEVEL,
		"the first level is the starter fireball: no points needed"
	)
	assert_almost_eq(
		_levels.top_of(FireballLevels.CLASSIC), FireballSpell.FULL_CHARGE_SECONDS, 0.001
	)
	assert_lt(_levels.count(), FireballLevels.NUMERALS.size(), "every level has a numeral")
	assert_lte(_levels.count(), FireballPowerVoice.LEVEL_SOUNDS.size(), "and a sound")
	assert_eq(_levels.burst_radius.size(), _levels.count(), "and a burst")
	assert_eq(_levels.burst_seconds.size(), _levels.count())
	assert_lte(_levels.count() - 1, FireballRings.MAX_RINGS, "and a ring")

	for level in range(2, _levels.count() + 1):
		assert_gt(_levels.intelligence[level - 1], _levels.intelligence[level - 2])
		assert_gt(_levels.top_of(level), _levels.top_of(level - 1))


func test_more_intelligence_charges_further_and_hits_harder() -> void:
	var last_energy: float = 0.0
	var last_radius: float = 0.0

	for level in range(1, _levels.count() + 1):
		_learn(_levels.intelligence[level - 1])
		_charge_for(10.0)

		var energy: float = _spell.energy_for(_spell.charge_seconds, _spell.top_seconds())

		assert_eq(_spell.top_level(), level)
		assert_eq(_spell.level_now(), level, "held on and on, it stops at the hero's level")
		assert_almost_eq(_spell.charge_ratio() * 2.0, _levels.top_of(level), 0.01)
		assert_gt(energy, last_energy, "level %d is stronger" % level)
		assert_gt(Fireball.radius_for(energy), last_radius, "and opens wider")

		last_energy = energy
		last_radius = Fireball.radius_for(energy)
		_wheel.cancel_cast()


func test_one_point_short_stays_on_the_level_before() -> void:
	for level in range(2, _levels.count() + 1):
		_learn(_levels.intelligence[level - 1] - 1)

		assert_eq(_spell.top_level(), level - 1)


func test_each_level_sounds_once_of_its_own_and_opens_a_ring() -> void:
	var heard: Array[AudioStream] = []

	watch_signals(_spell)
	_learn(_levels.intelligence[-1])
	_spell.level_reached.connect(func(_level: int) -> void: heard.append(_level_player().stream))
	_charge_for(10.0)

	assert_signal_emit_count(_spell, "level_reached", _levels.count())
	assert_signal_emit_count(_spell, "fully_charged", 1, "the full bell only at the hero's top")
	assert_eq(_spell._held_ball._rings._shown, _levels.count() - 1)

	assert_eq(heard, FireballPowerVoice.LEVEL_SOUNDS)

	_wheel.cancel_cast()


## The power under the chord: barely there on the first level, whole on the last.
func test_the_power_in_the_hands_grows_with_the_charge() -> void:
	var power: AudioStreamPlayer3D = _spell._voice._power_player
	var first: float

	_learn(_levels.intelligence[-1])
	_charge_for(_levels.top_of(1))
	first = power.volume_db
	_wheel.cancel_cast()
	await wait_physics_frames(2)
	_charge_for(10.0)

	assert_true(power.playing)
	assert_almost_eq(power.volume_db, FireballPowerVoice.POWER_DB.y, 0.1)
	assert_gt(power.volume_db, first + 6.0)

	_wheel.cancel_cast()


func test_only_the_levels_past_the_old_full_add_weight_to_the_blast() -> void:
	assert_eq(FireballSpell.over_share(1.0), 0.0)
	assert_gt(FireballSpell.over_share(_levels.top_of(4) / _levels.top_of(3)), 0.0)
	assert_almost_eq(FireballSpell.over_share(_levels.top_of(5) / _levels.top_of(3)), 1.0, 0.001)


func test_past_the_old_full_charge_the_fire_turns_blue() -> void:
	var before: Color = Fireball.glow_color_for(1.0)
	var fourth: Color = Fireball.glow_color_for(_levels.top_of(4) / _levels.top_of(3))
	var fifth: Color = Fireball.glow_color_for(_levels.top_of(5) / _levels.top_of(3))

	assert_eq(Fireball.blue_heat_for(1.0), 0.0, "up to there it is the fire it always was")
	assert_gt(fourth.b, before.b)
	assert_gt(fifth.b, fourth.b)
	assert_almost_eq(Fireball.blue_heat_for(_levels.top_of(5) / _levels.top_of(3)), 1.0, 0.001)


## With little mana the charge stopped before the first level, or went on past what the bar paid.
func test_the_charge_stops_at_the_level_the_mana_pays() -> void:
	_learn(_levels.intelligence[-1])
	_vitals.refill()
	_vitals.spend(MANA, _vitals.value(MANA) - 20.0)
	_charge_for(10.0)

	assert_eq(_spell.level_now(), 2, "20 of mana pays the second level (19.9) and not the third")

	_wheel.release_cast()

	assert_between(_vitals.value(MANA), 0.0, 0.5)


func test_the_stronger_levels_cost_more_mana() -> void:
	var last_cost: float = 0.0

	for level in range(1, _levels.count() + 1):
		_learn(_levels.intelligence[level - 1])
		_vitals.refill()
		_charge_for(10.0)

		var cost: float = _wheel.release_cost(_spell)

		assert_gt(cost, last_cost)
		last_cost = cost
		_wheel.cancel_cast()


func test_the_wheel_says_the_level_and_what_the_next_one_asks() -> void:
	var index: int = _wheel.spells.find(_spell)

	assert_eq(_wheel.spell_notes()[index], "Level I, II at %d" % _levels.intelligence[1])

	_learn(_levels.intelligence[-1])

	assert_eq(_wheel.spell_notes()[index], "Level V")


func test_the_marks_under_the_crosshair_follow_the_spells_with_levels() -> void:
	_wheel._charge(_spell)

	assert_eq(_wheel._crosshair.leveled, _spell)

	_wheel.cancel_cast()
	_wheel._crosshair.show_for(_player.get_node("ExplosionSpell"))

	assert_null(_wheel._crosshair.leveled)


## The bench spell with no hero behind it goes to the full charge it always had.
func test_with_no_hero_it_charges_to_the_old_full() -> void:
	_spell.combat = null

	assert_eq(_spell.top_level(), FireballLevels.CLASSIC)
	assert_almost_eq(_spell.top_seconds(), FireballSpell.FULL_CHARGE_SECONDS, 0.001)


func _learn(points: int) -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")

	combat.attributes.set_level(INTELLIGENCE, points, _vitals)


func _charge_for(seconds: float) -> void:
	_wheel._charge(_spell)

	for tick in ceili(seconds / STEP):
		_spell._physics_process(STEP)


func _level_player() -> AudioStreamPlayer3D:
	return _spell._voice._level_player


func test_level_counts_keep_every_matching_entry_even_if_an_export_is_unordered() -> void:
	var levels := FireballLevels.new()
	levels.intelligence = PackedInt32Array([13, 7, 10, 10, 20])
	levels.seconds = PackedFloat32Array([1.5, 0.25, 0.75, 0.75, 2.25])

	assert_eq(levels.unlocked_by(6), 0)
	assert_eq(levels.unlocked_by(10), 3)
	assert_eq(levels.unlocked_by(20), 5)
	assert_eq(levels.reached_after(0.749 - 0.00001), 1)
	assert_eq(levels.reached_after(0.749 + 0.00001), 3)
	assert_eq(levels.reached_after(3.0), 5)

