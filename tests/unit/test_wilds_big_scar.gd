extends GutTest
## A cratera da carga cheia no mundo gerado: 100 m de raio numa grade larga, com a emenda certa e
## sem custar mais por quadro que a pequena.

const WORLD_SEED: int = 4242
const EDGE_TOLERANCE: float = 0.01
const EDGE_SPOTS: int = 12
## Folga para máquina lenta: de verdade são uns 3 ms para abrir e 10 ms para pôr na cena.
const SLOWEST_USEC: int = 25000
## O mesmo com `--render-thread safe`: a thread principal também faz o serviço da placa, que no jogo
## é da thread de desenho. São uns 24 ms contra 10, com a mesma folga.
const SLOWEST_WITH_DRAWING_USEC: int = 60000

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


func test_a_full_charge_opens_a_huge_crater_on_the_wide_grid() -> void:
	var fireball: float = ExplosionEffect.STRONG_RADIUS
	var depth: float = fireball * ExplosionSpell.CRATER_DEPTH_SHARE
	var before: float
	var started: int
	var scar: WildsScar

	autofree(WildsScar.for_prewarm())
	_streamer.solid_radius = 3
	_streamer.load_around(_spawn)
	before = _streamer.height_at(_spawn.x, _spawn.z)
	started = Time.get_ticks_usec()
	_scars.prepare_blast(_spawn, fireball)
	assert_lt(Time.get_ticks_usec() - started, SLOWEST_USEC, "abrir não trava o quadro")
	_scars.dig_crater(_spawn, fireball * ExplosionSpell.CRATER_SHARE, depth)
	_scars.scorch(_spawn, fireball * ExplosionSpell.SCORCH_SHARE, 1.0)
	scar = _scars._scar_at(_spawn)

	assert_not_null(scar)
	assert_eq(scar.ground.vertices_per_meter, WildsScar.WIDE_VERTICES_PER_METER)
	assert_lt(_flush_slowest_usec(), _slowest_allowed_usec(), "nem tarefa nenhuma da fila")
	assert_lt(scar.ground.height_at(_spawn), before - depth * 0.9, "cavou inteira")
	assert_lt(depth, WildsScarCollision.COLLISION_DROP, "a colisão antiga fica abaixo do fundo")

	for index in EDGE_SPOTS:
		var along: float = index * 0.37 * scar.rect.size.x / EDGE_SPOTS * 2.0
		var spot: Vector2 = scar.rect.position + Vector2(along, scar.rect.size.y * (index % 2))

		assert_almost_eq(
			scar.ground.height_at(Vector3(spot.x, 0.0, spot.y)),
			_streamer.height_at(spot.x, spot.y),
			EDGE_TOLERANCE
		)


## Na carga cheia o chão cobre dezenas de pedaços e o estouro vem 0,4 s depois de soltar: nessa hora
## as plantas de todos já têm de estar com as threads, contadas para a explosão prevista. Entregues
## depois da colisão (um pedaço por quadro), iam todas planta por planta no estouro.
func test_at_the_blast_every_chunk_has_its_plants_counted_for_it() -> void:
	var fireball: float = ExplosionEffect.STRONG_RADIUS
	var caster: ExplosionSpell = add_child_autoqfree(ExplosionSpell.new())
	var scar: WildsScar
	var under: Array[Vector2i]

	autofree(WildsScar.for_prewarm())
	_streamer.solid_radius = 3
	_streamer.load_around(_spawn)
	caster.global_position = _spawn + Vector3(0.0, 0.0, ExplosionSpell.MAX_CAST_DISTANCE)
	_scars.foresee_blast(_spawn, fireball, caster)
	_scars.flush_jobs()
	_scars.prepare_blast(_spawn, fireball)
	scar = _scars._scar_at(_spawn)
	under = _scars._chunks_under(scar.rect)
	_scars._jobs._release()

	# O silêncio antes do estouro: o chão entra na cena e a fila anda uma tarefa por pedaço.
	for job in under.size() + 1:
		_scars._jobs.run(0)

	_scars.dig_crater(
		_spawn, fireball * ExplosionSpell.CRATER_SHARE, fireball * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	_scars.scorch(_spawn, fireball * ExplosionSpell.SCORCH_SHARE, 1.0)

	while not under.all(scar.is_flora_ready):
		OS.delay_msec(1)

	assert_gt(under.size(), 20)
	assert_eq(under.filter(scar.has_foreseen_flora).size(), under.size())
	_scars.flush_jobs()


## Faz a fila inteira, uma tarefa por vez, com o relevo já feito na thread; devolve a mais demorada.
func _slowest_allowed_usec() -> int:
	return SLOWEST_WITH_DRAWING_USEC if RenderingServer.is_on_render_thread() else SLOWEST_USEC


func _flush_slowest_usec() -> int:
	var slowest: int = 0

	while _scars._jobs.is_held():
		OS.delay_msec(1)

	while not _scars._jobs.is_empty():
		var started: int = Time.get_ticks_usec()

		_scars._jobs.run(0)
		slowest = maxi(slowest, Time.get_ticks_usec() - started)

	gut.p("a tarefa mais demorada: %d us" % slowest)

	return slowest
