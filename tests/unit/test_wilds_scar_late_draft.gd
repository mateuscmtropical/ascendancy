extends GutTest
## A explosão prevista que chega antes de o chão de cratera dela entrar na cena (a fila ainda tem o
## estrago anterior): a previsão não pode se perder no caminho. O fogo prepara os emissores e as
## plantas entram contadas, como quando o chão já estava na cena (wilds_scars.gd).

const WORLD_SEED: int = 4242
const FIREBALL: float = 20.0
const BOLT: float = 3.0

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


## O estouro cava e queima antes de a fila pôr o chão na cena: o chão prevê o fogo e as plantas, e a
## cratera prevista aparece (antes o queimado limpava a previsão antes de o chão entrar).
func test_a_blast_before_the_foreseen_ground_is_placed_still_uses_the_foresight() -> void:
	var scar: WildsScar = _open_foreseen_scar()
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)

	assert_false(scar.is_inside_tree(), "o chão ainda espera a vez na fila")
	_blast_without_flushing()
	_scars.flush_jobs()

	assert_not_null(scar.shown, "a cratera prevista foi mostrada")
	assert_true(scar.fire._emitters.is_processing(), "o fogo preparou os emissores")
	assert_null(scar.draft, "a previsão foi gasta depois")
	assert_not_null(scar.flora_of(coords), "as plantas do pedaço foram entregues")


## Outro estrago chega entre o estouro e a vez do chão: a cratera prevista não vale mais e não é
## posta por cima do que veio depois.
func test_a_damage_that_lands_before_the_queued_crater_cancels_it() -> void:
	var scar: WildsScar = _open_foreseen_scar()

	_scars.keep_clear_of = _caster
	_scars.keep_clear_radius = ExplosionSpell.CASTER_SAFE_RADIUS
	_scars.dig_crater(
		_spawn, FIREBALL * ExplosionSpell.CRATER_SHARE, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	_scars.dig_crater(_spawn + Vector3(3.0, 0.0, 0.0), BOLT, 1.0)
	_scars.flush_jobs()

	assert_null(scar.draft)
	assert_null(scar.shown, "a previsão que ficou velha não é mostrada")


func _open_foreseen_scar() -> WildsScar:
	_scars.foresee_blast(_spawn, FIREBALL, _caster)
	_scars.flush_jobs()
	_scars.prepare_blast(_spawn, FIREBALL)

	return _scars._scar_at(_spawn)


func _blast_without_flushing() -> void:
	_scars.keep_clear_of = _caster
	_scars.keep_clear_radius = ExplosionSpell.CASTER_SAFE_RADIUS
	_scars.dig_crater(
		_spawn, FIREBALL * ExplosionSpell.CRATER_SHARE, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	_scars.scorch(_spawn, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
