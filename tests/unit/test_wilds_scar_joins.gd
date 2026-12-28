extends GutTest
## Chões de cratera que se juntam (WildsScars): a explosão que encosta em outra cava num chão só.

const WORLD_SEED: int = 4242
const FIREBALL: float = 3.0

var _streamer: WildsStreamer
var _scars: WildsScars
var _spawn: Vector3


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)


func test_a_blast_next_to_a_scar_joins_both_keeping_the_old_crater() -> void:
	var first: WildsScar = _blast_at(_spawn)
	var crater_floor: float = first.ground.height_at(_spawn)
	var water_hole: Vector3 = WildsCraterWater.circles()[0]
	var nearby: Vector3 = _spawn + Vector3(first.rect.size.x * 0.6, 0.0, 0.0)
	var joined: WildsScar = _blast_at(nearby)

	assert_eq(_scars.scars().size(), 1, "um chão só")
	assert_ne(joined, first)
	assert_true(joined.rect.encloses(first.rect))
	assert_almost_eq(joined.ground.height_at(_spawn), crater_floor, 0.05, "a cratera velha fica")
	assert_true(
		WildsCraterWater.circles().has(water_hole),
		"a água não reaparece sobre a cratera que passou para o chão novo"
	)
	assert_eq(WildsCraterWater.circles().size(), 2, "as duas crateras continuam abertas")
	joined.ground.restore()
	await wait_process_frames(2)
	assert_true(WildsCraterWater.circles().is_empty(), "ao sarar a água toda volta")


func test_scars_joined_again_before_the_first_join_is_placed_keep_every_crater() -> void:
	var first: WildsScar = _blast_at(_spawn)
	var crater_floor: float = first.ground.height_at(_spawn)
	var step: Vector3 = Vector3(first.rect.size.x * 0.6, 0.0, 0.0)

	_scars.prepare_blast(_spawn + step, FIREBALL)
	_scars.prepare_blast(_spawn + step * 2.0, FIREBALL)
	# Aos poucos, como no jogo: o chão que sai já foi embora quando o segundo entra.
	await wait_until(_scars._jobs.is_empty, 20.0)
	await wait_process_frames(2)

	assert_eq(_scars.scars().size(), 1, "um chão só")
	assert_false(is_instance_valid(first), "o que saiu é apagado no fim")
	assert_almost_eq(_scars.height_at(_spawn), crater_floor, 0.05, "a cratera velha fica")


func test_a_blast_inside_a_scar_reuses_it() -> void:
	var first: WildsScar = _blast_at(_spawn)
	var again: WildsScar = _blast_at(_spawn + Vector3(0.5, 0.0, 0.5))

	assert_eq(again, first)


func _blast_at(center: Vector3) -> WildsScar:
	var radius: float = FIREBALL * ExplosionSpell.CRATER_SHARE

	_scars.dig_crater(center, radius, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE)
	_scars.scorch(center, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()

	return _scars._scar_at(center)
