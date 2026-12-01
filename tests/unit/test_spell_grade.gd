extends GutTest
## Cor da cena com a explosão (SpellGrade): as curvas medidas na gravação de referência, a escala
## pela força, a volta ao normal no cancelamento e o tempo real durante a parada do estrondo.

## Média da cena de referência antes da carga e os alvos medidos nela (docs de handoff).
const SCENE: Color = Color(0.43, 0.61, 0.52)
const CHARGED: Color = Color(0.49, 0.23, 0.25)
const BLASTED: Color = Color(0.87, 0.60, 0.36)
const COLOR_TOLERANCE: float = 0.02
## Excesso de vermelho da referência (sobre o normal, 0,43) dividido pelo do pico, nos segundos
## depois do pico do laranja.
const BLAST_REFERENCE: Dictionary[float, float] = {
	1.13: 0.886,
	2.13: 0.773,
	2.63: 0.705,
	3.63: 0.568,
	4.63: 0.432,
	6.13: 0.295,
	7.63: 0.18,
}
const CURVE_TOLERANCE: float = 0.03
## Carga (0 a 1) e quanto a cena já tinha ido para o magenta na referência (verde caindo).
const CHARGE_REFERENCE: Dictionary[float, float] = {
	0.27: 0.16,
	0.58: 0.39,
	0.8: 0.68,
	1.0: 1.0,
}
const CHARGE_TOLERANCE: float = 0.1

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	Engine.time_scale = 1.0


func test_a_full_charge_turns_the_reference_scene_dark_magenta() -> void:
	var graded: Color = SpellGrade.grade_color(SCENE, 1.0, 0.0)

	_assert_color(graded, CHARGED)
	assert_lt(_lightness(graded), _lightness(SCENE) - 0.12, "the world darkens")


func test_the_blast_turns_the_reference_scene_hot_orange() -> void:
	var graded: Color = SpellGrade.grade_color(SCENE, 0.0, 1.0)

	_assert_color(graded, BLASTED)
	assert_gt(graded.s, 0.55, "saturated orange")


## A bola de fogo (quase branca) continua mais clara e menos laranja que o céu tingido em volta.
func test_the_fireball_stays_brighter_than_the_orange_sky() -> void:
	var fireball: Color = SpellGrade.grade_color(Color(1.0, 0.97, 0.9), 0.0, 1.0)
	var sky: Color = SpellGrade.grade_color(Color(0.62, 0.74, 0.88), 0.0, 1.0)

	assert_gt(fireball.b, sky.b + 0.2, "the ball keeps its white heart")
	assert_gt(fireball.get_luminance(), sky.get_luminance())
	assert_gt(sky.r, sky.b * 1.6, "the sky turns orange")


func test_no_spell_leaves_the_scene_untouched() -> void:
	_assert_color(SpellGrade.grade_color(SCENE, 0.0, 0.0), SCENE)


func test_the_charge_eases_in_like_the_reference() -> void:
	for ratio in CHARGE_REFERENCE:
		assert_almost_eq(
			SpellGrade.charge_amount_for(ratio), CHARGE_REFERENCE[ratio], CHARGE_TOLERANCE
		)

	assert_lt(SpellGrade.charge_amount_for(0.5), 0.3, "slow until halfway")
	assert_eq(SpellGrade.charge_amount_for(2.0), 1.0)


func test_the_orange_peaks_then_fades_like_the_reference() -> void:
	var hold: float = SpellGrade.BLAST_HOLD_SECONDS

	assert_eq(SpellGrade.blast_amount_at(0.0, 1.0), 0.0, "starts from nothing")
	assert_eq(SpellGrade.blast_amount_at(SpellGrade.BLAST_RISE_SECONDS, 1.0), 1.0, "quick rise")
	assert_eq(SpellGrade.blast_amount_at(hold, 1.0), 1.0, "full under the impact frame")

	for seconds in BLAST_REFERENCE:
		assert_almost_eq(
			SpellGrade.blast_amount_at(hold + seconds, 1.0),
			BLAST_REFERENCE[seconds],
			CURVE_TOLERANCE,
			"%.2f s after the peak" % seconds
		)

	assert_lt(SpellGrade.blast_amount_at(hold + 8.0, 1.0), 0.2, "nearly back in ~8 s")
	assert_eq(SpellGrade.blast_amount_at(hold + 20.0, 1.0), 0.0, "gone for good")


func test_weaker_blasts_barely_tint() -> void:
	var full: float = SpellGrade.blast_amount_at(0.5, 1.0)
	var strong: float = SpellGrade.blast_amount_at(0.5, 0.8)
	var half: float = SpellGrade.blast_amount_at(0.5, 0.5)
	var weak: float = SpellGrade.blast_amount_at(0.5, 0.2)

	assert_gt(full, strong)
	assert_gt(strong, half)
	assert_lt(half, 0.1, "below half the strength, almost nothing")
	assert_eq(weak, 0.0)


func test_a_full_charge_reaches_full_orange_on_the_blast() -> void:
	var strength: float = ExplosionEffect.strength_of(ExplosionSpell.MAX_ENERGY)

	assert_eq(SpellGrade.blast_peak_for(strength), 1.0)


func test_charging_tints_and_a_fizzle_brings_the_colour_back() -> void:
	var spell: ExplosionSpell = _spell()
	var grade: SpellGrade = _grade(spell)

	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS * 0.8
	await wait_process_frames(2)

	assert_almost_eq(
		grade.charge_amount(), SpellGrade.charge_amount_for(spell.charge_ratio()), 0.05
	)
	assert_gt(grade.charge_amount(), 0.6, "deep magenta near the full charge")

	spell.cancel()
	await wait_seconds(SpellGrade.FADE_SECONDS + 0.15)

	assert_eq(grade.charge_amount(), 0.0, "back to normal after a cancel")
	assert_eq(grade.blast_amount(), 0.0)


func test_a_short_release_fizzles_back_to_normal() -> void:
	var spell: ExplosionSpell = _spell()
	var grade: SpellGrade = _grade(spell)

	await wait_physics_frames(2)
	spell.begin_charge()
	await wait_process_frames(2)
	spell.release()
	await wait_seconds(SpellGrade.FADE_SECONDS + 0.15)

	assert_eq(grade.charge_amount(), 0.0)


func test_the_released_charge_holds_its_colour_until_the_blast() -> void:
	var spell: ExplosionSpell = _spell()
	var grade: SpellGrade = _grade(spell)
	var held: float

	await wait_physics_frames(2)
	spell.begin_charge()
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	await wait_process_frames(2)
	spell.release()
	await wait_seconds(ExplosionSpell.HUSH_SECONDS * 0.5)
	held = grade.charge_amount()

	assert_eq(held, 1.0, "the hush keeps the magenta")

	await wait_seconds(ExplosionSpell.HUSH_SECONDS * 0.5 + 0.3)

	assert_eq(grade.charge_amount(), 0.0, "the blast takes the magenta away")
	assert_gt(grade.blast_amount(), 0.9, "and paints the world orange")


## A parada do estrondo (Engine.time_scale baixo) não pode congelar a cor: ela corre sem a escala
## do tempo.
func test_the_orange_runs_on_real_time_during_the_hit_stop() -> void:
	var spell: ExplosionSpell = _spell()
	var grade: SpellGrade = _grade(spell)
	var full: Impact = Impact.new(Vector3.ZERO, Vector3.DOWN, 1.0, ExplosionSpell.MAX_ENERGY)
	var started: int
	var before: float
	var real_seconds: float

	await wait_process_frames(1)
	spell.blasted.emit(full)
	Engine.time_scale = 0.05
	await wait_process_frames(2)
	before = grade.blast_seconds()
	started = Time.get_ticks_usec()

	while Time.get_ticks_usec() - started < 400000:
		await get_tree().process_frame

	real_seconds = (Time.get_ticks_usec() - started) / 1000000.0
	Engine.time_scale = 1.0

	assert_almost_eq(grade.blast_seconds() - before, real_seconds, 0.15, "unscaled clock")
	assert_gt(grade.blast_amount(), 0.95, "the orange already rose")


func test_the_hud_stays_above_the_tint() -> void:
	var grade: SpellGrade = _grade(_spell())
	var wheel_layer: int = 5

	assert_lt(grade.layer, wheel_layer)


func _spell() -> ExplosionSpell:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var body: Node3D = Node3D.new()
	var spell: ExplosionSpell = ExplosionSpell.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	_stage.add_child(floor_body)
	_stage.add_child(body)
	spell.aim_from = body
	_stage.add_child(spell)

	return spell


func _grade(spell: ExplosionSpell) -> SpellGrade:
	var grade: SpellGrade = SpellGrade.new()

	grade.explosion_spell = spell
	_stage.add_child(grade)

	return grade


func _assert_color(actual: Color, expected: Color) -> void:
	assert_almost_eq(actual.r, expected.r, COLOR_TOLERANCE, "red")
	assert_almost_eq(actual.g, expected.g, COLOR_TOLERANCE, "green")
	assert_almost_eq(actual.b, expected.b, COLOR_TOLERANCE, "blue")


## Luz HLS, como a ferramenta de medida da curva de cor.
func _lightness(color: Color) -> float:
	return (maxf(color.r, maxf(color.g, color.b)) + minf(color.r, minf(color.g, color.b))) / 2.0


## Fogo saturado (bola de fogo, crosta) continua laranja-vermelho vivo no estouro, sem virar o
## pêssego lavado da cena em volta.
func test_saturated_fire_keeps_its_colour_under_the_orange() -> void:
	var fire: Color = Color(0.95, 0.4, 0.08)
	var graded: Color = SpellGrade.grade_color(fire, 0.0, 1.0)
	var grass: Color = SpellGrade.grade_color(Color(0.35, 0.6, 0.25), 0.0, 1.0)

	assert_gt(graded.r - graded.b, 0.7, "still saturated")
	assert_gt(grass.r, grass.g, "the green field still turns orange")
