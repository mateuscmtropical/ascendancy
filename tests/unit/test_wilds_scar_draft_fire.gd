extends GutTest
## O fogo que anda no chão de uma cratera antiga enquanto a explosão que a junta está sendo
## carregada: ao aparecer a cratera prevista (WildsScarGround.show_blast) o queimado e a brasa novos
## ficam, como numa explosão que ninguém previu.

const WORLD_SEED: int = 4242
const FIREBALL: float = 20.0
const BOLT: float = 3.0
## A brasa que o teste acende no meio da explosão, e o queimado no canto do quadrado dela.
const EMBER: float = 0.6
const CORNER_BURN: float = 1.0

var _streamer: WildsStreamer
var _scars: WildsScars
var _spawn: Vector3
var _caster: ExplosionSpell


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_caster = add_child_autoqfree(ExplosionSpell.new())
	_caster.global_position = _spawn + Vector3(0.0, 0.0, 18.0)


func after_each() -> void:
	_scars.restore()
	_scars.flush_jobs()


## O queimado que o fogo pintou nos cantos do quadrado (fora do círculo da explosão) e a brasa dele
## no meio sobrevivem à troca pela cratera prevista.
func test_the_fire_that_moved_since_the_draft_stays_when_the_crater_shows() -> void:
	var scar: WildsScar = _joined_scar_with_a_foreseen_blast()
	var ground: WildsScarGround = scar.ground
	var area: Rect2i = scar.draft.mask_area
	var corner: Vector2i = area.position + Vector2i(2, 2)
	var middle: Vector2i = area.get_center()

	assert_eq(_byte(scar.draft.mask.get_data(), ground, corner, BlastGround.BURN_CHANNEL), 0)
	ground.scorch(_world_of(ground, corner), 1.0, CORNER_BURN)
	ground.heat(_world_of(ground, middle), 2.0, EMBER)

	_blast()

	assert_gt(_byte(ground.mask(), ground, corner, BlastGround.BURN_CHANNEL), 200, "queimado")
	assert_gt(_byte(ground.mask(), ground, middle, BlastGround.HEAT_CHANNEL), 100, "brasa")
	assert_gt(_byte(ground.mask(), ground, middle, BlastGround.BURN_CHANNEL), 200, "e a cratera")


## Sem fogo novo a cratera prevista entra inteira, igual à que ninguém previu.
func test_without_new_fire_the_foreseen_mask_is_the_unforeseen_one() -> void:
	var scar: WildsScar = _joined_scar_with_a_foreseen_blast()
	var foreseen: PackedByteArray
	var plain: PackedByteArray

	_blast()
	foreseen = scar.ground.mask().duplicate()
	_scars.restore()
	_scars.flush_jobs()
	_small_blast()
	_blast()
	plain = _scars._scar_at(_spawn).ground.mask().duplicate()

	assert_eq(foreseen, plain)


## As plantas contadas para a cratera prevista leem o queimado que o fogo já deixou dentro do
## quadrado dela, que a troca da máscara preserva (WildsForeseenGround.burn_at).
func test_the_foreseen_ground_keeps_the_burn_the_fire_left_inside_the_square() -> void:
	var samples: int = 3
	var drafted: PackedByteArray = PackedByteArray()
	var live: PackedByteArray = PackedByteArray()
	var seen: WildsForeseenGround
	var relief: GroundRelief = GroundRelief.new(PackedFloat32Array([0.0, 0.0, 0.0, 0.0]), 2.0, 2)

	drafted.resize(samples * samples * BlastGround.MASK_CHANNELS)
	live.resize(drafted.size())
	live[(samples + 1) * BlastGround.MASK_CHANNELS] = 255
	seen = (
		WildsForeseenGround
		. new(
			PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
			drafted,
			Rect2i(0, 0, samples, samples),
			relief,
			Vector3.ZERO,
			1.0
		)
		. seen_over(live)
	)

	assert_eq(seen.burn_at(Vector3(1.0, 0.0, 1.0)), 1.0)


## A cratera antiga que a explosão junta, com o chão da explosão já pronto e posto na cena.
func _joined_scar_with_a_foreseen_blast() -> WildsScar:
	_small_blast()
	_scars.foresee_blast(_spawn, FIREBALL, _caster)
	_scars.flush_jobs()
	_scars.prepare_blast(_spawn, FIREBALL)
	_scars.flush_jobs()

	return _scars._scar_at(_spawn)


func _small_blast() -> void:
	var spot: Vector3 = _spawn + Vector3(14.0, 0.0, 6.0)

	_scars.keep_clear_of = null
	_scars.prepare_blast(spot, BOLT)
	_scars.dig_crater(spot, BOLT * ExplosionSpell.CRATER_SHARE, 1.0)
	_scars.scorch(spot, BOLT * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()


func _blast() -> void:
	_scars.keep_clear_of = _caster
	_scars.keep_clear_radius = ExplosionSpell.CASTER_SAFE_RADIUS
	_scars.prepare_blast(_spawn, FIREBALL)
	_scars.dig_crater(
		_spawn, FIREBALL * ExplosionSpell.CRATER_SHARE, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	_scars.scorch(_spawn, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()


## O byte do canal na amostra sample da máscara de ground.
func _byte(mask: PackedByteArray, ground: WildsScarGround, sample: Vector2i, channel: int) -> int:
	return mask[
		(sample.y * ground._samples_per_side + sample.x) * BlastGround.MASK_CHANNELS + channel
	]


func _world_of(ground: WildsScarGround, sample: Vector2i) -> Vector3:
	var local: Vector2 = (
		Vector2(sample) / ground.vertices_per_meter - Vector2.ONE * ground.size / 2.0
	)

	return ground.to_global(Vector3(local.x, 0.0, local.y))
