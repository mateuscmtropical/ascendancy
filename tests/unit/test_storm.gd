extends GutTest
## Tempestade (features/sky/storm.gd): fecha com a carga da explosão ou pelo clima do andar,
## escurece o dia, chove, relampeja com o trovão atrasado pela distância, e abre devolvendo tudo
## como estava.

const STEP: float = 0.1

var _storm: Storm
var _day_night: DayNightCycle
var _environment: Environment


func before_each() -> void:
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var camera: Camera3D = add_child_autofree(Camera3D.new())

	_environment = Environment.new()
	_environment.fog_density = 0.001
	world_environment.environment = _environment
	add_child_autofree(world_environment)
	add_child_autofree(sun)
	_day_night = DayNightCycle.new()
	_day_night.sun = sun
	_day_night.world_environment = world_environment
	_day_night.time_scale = 0.0
	add_child_autofree(_day_night)
	_storm = Storm.new()
	_storm.day_night = _day_night
	add_child_autofree(_storm)
	camera.make_current()


func test_a_clear_sky_costs_nothing() -> void:
	assert_false(_storm.is_awake())
	assert_false(_storm._rain._streaks.visible)
	assert_false(_storm._rain_player.playing)


## O primeiro raio segurava a tela 170 ms: o desenho dele era montado na hora.
func test_the_bolt_the_rain_and_the_hail_are_drawn_once_before_the_first_storm() -> void:
	var host: Node3D = add_child_autofree(Node3D.new())
	var drawn: Array

	_storm.warm_under(host)
	drawn = (host.find_children("*", "GeometryInstance3D", true, false).map(_look_of))

	for used: GeometryInstance3D in [
		_storm._bolts.bolt_of(0),
		_storm._rain._streaks,
		_storm._hail._stones._streaks,
		_storm._hail._hops._streaks,
	]:
		assert_has(drawn, _look_of(used))

		if not used.is_inside_tree():
			used.free()


func test_gathering_darkens_the_day_and_clearing_gives_it_back() -> void:
	var sunny: Vector3 = _light()

	_storm.gather()
	_run(Storm.GATHER_SECONDS + 1.0)
	assert_eq(_storm.amount, 1.0)
	assert_true(_storm._rain._streaks.visible, "chove")
	assert_lt(_light().x, sunny.x * 0.2, "o sol some")
	assert_gt(_light().z, sunny.z * 2.0, "a névoa engrossa")

	_storm.clear()
	_run(Storm.CLEAR_SECONDS + 2.0)
	assert_false(_storm.is_awake(), "e tudo para de rodar")
	assert_almost_eq(_light(), sunny, Vector3.ONE * 0.0001)


func test_the_blast_charge_closes_the_sky_and_it_stays_closed_after_the_blast() -> void:
	var spell: ExplosionSpell = autofree(ExplosionSpell.new())
	var full: Impact = Impact.new(Vector3.ZERO, Vector3.DOWN, 10.0, ExplosionSpell.MAX_ENERGY)

	_storm.listen_to(spell)
	spell.is_charging = true
	spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	spell.charge_started.emit()
	_run(Storm.GATHER_SECONDS + 0.2)
	assert_eq(_storm.amount, 1.0, "fecha antes de a carga encher e segurar")

	spell.is_charging = false
	spell.blasted.emit(full)
	_run(Storm.HOLD_SECONDS - 1.0)
	assert_eq(_storm.amount, 1.0, "o temporal cai depois do estouro")

	_run(Storm.CLEAR_SECONDS + 3.0)
	assert_eq(_storm.amount, 0.0, "e o céu abre")


## Dono, 19/12: o dragão "deve ter a chuva também e ficar escuro, igual na explosão".
func test_the_dragon_brings_the_storm_while_it_casts_and_flies_and_it_stays_after() -> void:
	var spell: DragonSpell = autofree(DragonSpell.new())
	var blow: Impact = Impact.new(Vector3.ZERO, Vector3.DOWN, 10.0, DragonSpell.ENERGY)

	_storm.listen_to(spell)
	spell.is_charging = true
	spell.charge_seconds = DragonSpell.CAST_SECONDS
	spell.charge_started.emit()
	_run(Storm.GATHER_SECONDS + 0.2)
	assert_eq(_storm.amount, 1.0, "escuro quando os círculos se fecham")
	assert_true(_storm._rain._streaks.visible, "e chove")

	spell.is_charging = false
	spell.released.emit(DragonSpell.ENERGY)
	_run(DragonClock.IMPACT_AT - 0.1)
	assert_eq(_storm.amount, 1.0, "o voo inteiro")

	spell.blasted.emit(blow)
	_run(5.0)
	assert_gt(_storm.amount, 0.7, "segue fechado depois do estouro")


## Depois do botão "restaurar mundo" os raios do temporal quebrariam o mundo refeito.
## O trovão batia tão alto quanto o estouro, por cima dele.
func test_the_thunder_stays_low_under_a_spell_and_five_seconds_after_its_blast() -> void:
	var spell: DragonSpell = autofree(DragonSpell.new())
	var low: float = Storm.NEAR_THUNDER_DB + Storm.THUNDER_HUSH_DB

	_storm.listen_to(spell)
	_storm.gather()
	assert_eq(_storm.thunder_db(true), Storm.NEAR_THUNDER_DB, "a storm alone thunders in full")

	spell.is_charging = true
	spell.charge_started.emit()
	assert_eq(_storm.thunder_db(true), low)

	spell.is_charging = false
	spell.released.emit(DragonSpell.ENERGY)
	_run(spell.flight_seconds())
	assert_eq(_storm.thunder_db(true), low)

	spell.blasted.emit(Impact.new(Vector3.ZERO, Vector3.DOWN, 1.0, DragonSpell.ENERGY))
	_run(Storm.THUNDER_HUSH_SECONDS - 0.5)
	assert_eq(_storm.thunder_db(false), Storm.FAR_THUNDER_DB + Storm.THUNDER_HUSH_DB)
	_run(1.0)
	assert_eq(_storm.thunder_db(true), Storm.NEAR_THUNDER_DB)


func test_restore_world_ends_the_storm_of_a_blast() -> void:
	var full: Impact = Impact.new(Vector3.ZERO, Vector3.DOWN, 10.0, ExplosionSpell.MAX_ENERGY)

	_storm._on_blasted(full)
	_run(Storm.GATHER_SECONDS + 0.2)
	assert_eq(_storm.amount, 1.0)

	Destruction.restore_world(get_tree())
	_run(1.0)
	assert_eq(_storm.amount, 0.0)


func test_a_closed_storm_throws_bolts_and_they_go_away() -> void:
	var most_bolts: int = 0

	_storm.gather()

	for step in 150:
		_storm._process(STEP)
		most_bolts = maxi(most_bolts, _storm._bolts.get_child_count())

	assert_gt(most_bolts, 2)
	_storm.set_process(false)

	await wait_seconds(StormBolts.SECONDS + 0.3)

	assert_eq(_storm._bolts.get_child_count(), 0, "raio nenhum fica aceso")


## O tempo piora junto com os círculos: nuvens, chuva, clarão dentro das nuvens, raio no chão,
## granizo.
func test_the_storm_gets_worse_in_stages() -> void:
	_storm.amount = Storm.BOLTS_FROM - 0.02
	assert_gt(Storm.rain_share(_storm.amount), 0.0, "já chove")
	assert_eq(Storm.hail_share(_storm.amount), 0.0)
	_thunder_for(20.0)
	assert_gt(_storm._flash, 0.0, "as nuvens acendem")
	assert_eq(_storm._bolts.get_child_count(), 0, "e raio nenhum desce ainda")

	_storm.amount = Storm.BOLTS_FROM + 0.1
	_thunder_for(20.0)
	assert_gt(_storm._bolts.get_child_count(), 0, "agora descem")
	assert_eq(Storm.hail_share(_storm.amount), 0.0)
	assert_eq(Storm.hail_share(1.0), 1.0, "o granizo é o último")


func test_the_hail_falls_and_hops_on_the_ground_under_the_camera() -> void:
	var ground: StaticBody3D = add_child_autofree(StaticBody3D.new())
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	ground.position.y = -2.0
	_storm.set_process(false)
	_storm._hail.fall(1.0)
	await wait_physics_frames(3)

	assert_true(_storm._hail._stones._streaks.visible)
	assert_true(_storm._hail._hops._streaks.visible)
	assert_almost_eq(
		HailFall.HOP_MATERIAL.get_shader_parameter(&"ground_point").y, -2.0, 0.01, "no chão"
	)

	_storm._hail.fall(0.0)
	assert_false(_storm._hail._stones._streaks.visible)
	assert_false(_storm._hail._hops._streaks.visible)
	assert_false(_storm._hail.is_physics_processing(), "parado, não custa nada")


## De perto o raio era uma barra branca de 5 m de largura feita de três retas.
func test_a_bolt_is_jagged_up_close_and_ends_where_it_strikes() -> void:
	var start: Vector3 = Vector3.UP * StormBolts.CLOUD_HEIGHT
	var points: PackedVector3Array = _storm._bolts._zigzag(
		start, -start, StormBolts.JOINTS, StormBolts.SWAY
	)

	assert_almost_eq(points[0], start, Vector3.ONE * 0.01)
	assert_almost_eq(points[-1], Vector3.ZERO, Vector3.ONE * 0.01)
	assert_lt(points[0].distance_to(points[1]), 8.0, "pedaços curtos")
	assert_true("away * thickest" in StormBolts.MATERIAL.shader.code)


func test_the_thunder_arrives_after_the_flash() -> void:
	assert_almost_eq(Storm.thunder_delay(680.0), 2.0, 0.01)
	assert_lt(Storm.NEAR_THUNDER, StormBolts.REACH.y, "há raio longe, que só ronca")


## O céu inteiro fica parado na placa de vídeo: o shader lê os globais, e sem eles o material
## quebra.
func test_the_storm_globals_exist() -> void:
	for global: StringName in [Storm.AMOUNT_GLOBAL, Storm.FLASH_GLOBAL]:
		assert_true(ProjectSettings.has_setting("shader_globals/%s" % global), global)


## No MultiMesh, NODE_POSITION_WORLD é a posição de cada risco: com ele a chuva ficava espalhada
## pela origem do mundo em vez de em volta de quem vê.
func test_the_rain_follows_the_camera() -> void:
	var code: String = RainFall.RAIN_MATERIAL.shader.code

	assert_false("= NODE_POSITION_WORLD" in code)
	assert_true("center = CAMERA_POSITION_WORLD" in code)


func test_both_worlds_are_built_by_the_same_module() -> void:
	for path: String in ["res://features/hub/hub.gd", "res://features/wilds/wilds.gd"]:
		var code: String = FileAccess.get_file_as_string(path)

		assert_true("OpenWorld.new()" in code, path)
		assert_false("WildsGrass.new()" in code, "%s monta a relva por conta própria" % path)


func test_the_storm_loops_never_run_out() -> void:
	for loop: AudioStreamOggVorbis in [Storm.RAIN_SOUND, Storm.WIND_SOUND, Storm.HAIL_SOUND]:
		assert_true(loop.loop, loop.resource_path)


## A onda de choque se ouve quando chega em quem ouve, não no estouro.
func test_the_shock_wave_is_heard_when_it_arrives() -> void:
	var wind: BlastWind = add_child_autofree(BlastWind.new(Vector3.RIGHT * 200.0, 800.0, 4.0, 1.0))
	var arrival: float = BlastWind.arrival_for(200.0, 800.0, 4.0)

	wind._process(arrival - 0.05)
	assert_eq(wind.get_child_count(), 0, "ainda não chegou")

	wind._process(0.1)
	wind._process(0.1)
	assert_eq(wind.get_child_count(), 1, "passou uma vez")


func _run(seconds: float) -> void:
	for step in ceili(seconds / STEP):
		_storm._process(STEP)


func _thunder_for(seconds: float) -> void:
	for step in ceili(seconds / STEP):
		_storm._count_down_bolt(get_viewport().get_camera_3d(), STEP)


## Sol, luz ambiente e névoa agora.
func _light() -> Vector3:
	_day_night.apply_sky()

	return Vector3(
		_day_night.sun.light_energy, _environment.ambient_light_energy, _environment.fog_density
	)


## Material e formato de vértice: o que decide que desenho o motor monta.
func _look_of(drawn: GeometryInstance3D) -> Array:
	var mesh: Mesh = (
		(drawn as MultiMeshInstance3D).multimesh.mesh
		if drawn is MultiMeshInstance3D
		else (drawn as MeshInstance3D).mesh
	)
	var material: Material = (
		drawn.material_override if drawn.material_override != null else mesh.surface_get_material(0)
	)

	return [
		drawn.get_class(), material, RenderingServer.mesh_get_surface(mesh.get_rid(), 0)["format"]
	]
