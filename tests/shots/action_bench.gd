extends "res://tests/shots/standard_bench.gd"
## Medida curta de fps por ação (~3 min), com as opções gráficas do dono: teleporta o herói para um
## campo aberto do mundo e faz cada ação uma vez. Magia que carrega sai em duas linhas, a carga e o
## que vem depois de soltar. Cada linha: fps mediano, fps dos 5% piores quadros e o pior quadro.
## A primeira rodada numa máquina nova só aquece os shaders; valem as três seguintes.
## [--only=ação,...] só essas ações (ACTIONS); [--why] mostra os quadros mais lentos de cada etapa e
## onde o tempo foi (FrameProbe; com os scripts de profile_all.py, também as funções);
## [--graphics=NOME:opção,...] troca opções do menu (GameSettings.Setting) por cima das do dono;
## [--shots=pasta] salva um print no meio de cada etapa (trava um quadro: não vale como medida).

const OWNER_GRAPHICS: Dictionary[GameSettings.Setting, int] = {
	GameSettings.Setting.VSYNC: 0,
	GameSettings.Setting.MAX_FPS: 0,
	GameSettings.Setting.RENDER_SCALE: 100,
	GameSettings.Setting.MSAA: 1,
	GameSettings.Setting.SCREEN_SPACE_AA: 2,
	GameSettings.Setting.SHADOWS: 1,
	GameSettings.Setting.AMBIENT_OCCLUSION: 1,
	GameSettings.Setting.INDIRECT_LIGHT: 1,
	GameSettings.Setting.GLOW: 1,
}
## O campo tem esse tempo para carregar inteiro: com o mundo ainda montando pedaços numa thread,
## uma máquina de poucos núcleos mede a carga do mundo, não a ação.
const WORLD_LIMIT_MSEC: int = 240000
const WORST_FRAMES_SHARE: float = 0.05
const AFTER_CAST_SECONDS: float = 8.0
## O voo do dragão acaba de ser medido este tanto antes da batida.
const DRAGON_MARGIN: float = 0.3
const DODGE_PERIOD: float = 0.9
const PACK_SIZE: int = 3
const PACK_AHEAD: float = 6.0
const PACK_GAP: float = 2.0
## Até onde procurar a árvore a cortar, e de que distância do pé dela.
const TREE_SEARCH: float = 40.0
const TREE_REACH: float = 1.6
## O campo: o lugar mais plano e seco, com pouca mata, na volta da vila; a explosão vai para leste
## dele e o dragão para oeste, cada um num chão ainda inteiro.
const FIELD_PROBES: int = 400
const FIELD_RING: Vector2 = Vector2(450.0, 900.0)
const FIELD_FOREST: float = 0.15
const EAST: float = -PI / 2.0
const WEST: float = PI / 2.0

var _probe: FrameProbe
## Ação -> o que ela faz, na ordem da medida (as que destroem mais por último).
var _actions: Dictionary[String, Callable] = {
	"correr": _run_around,
	"espada": _swing_sword,
	"pulo_esquiva": _jump_and_dodge,
	"arvore": _chop_tree,
	"luta": _fight_pack,
	"corte": _cast_near.bind("corte", "CleaveSpell", CLEAVE_CHARGE),
	"bola_de_fogo": _cast_near.bind("bola_de_fogo", "FireballSpell", FIREBALL_CHARGE),
	"explosao":
	_cast_far.bind("explosao", "ExplosionSpell", ExplosionSpell.FULL_CHARGE_SECONDS, EAST),
	"dragao": _call_dragon,
}


func _start_game() -> void:
	super._start_game()

	for setting in OWNER_GRAPHICS:
		GameSettings.choose(setting, OWNER_GRAPHICS[setting])

	for choice in String(_arguments.get("--graphics", "")).split(",", false):
		var parts: PackedStringArray = choice.split(":")

		GameSettings.choose(GameSettings.Setting[parts[0]], parts[1].to_int())

	if _arguments.has("--why"):
		_probe = FrameProbe.new()
		add_child(_probe)


func _run_route() -> void:
	var chosen: PackedStringArray = _arguments.get("--only", "").split(",", false)
	var field: Vector2 = _find_field()

	print("BENCH campo %s" % field)
	await _arrive(field, 0.0)

	for action in _actions:
		if chosen.is_empty() or action in chosen:
			_place_player(field)
			_face(0.0)
			await get_tree().create_timer(1.0).timeout
			await _actions[action].call()

	_print_wreckage()


func _wait_until_settled() -> void:
	var started_msec: int = Time.get_ticks_msec()

	await get_tree().create_timer(1.0).timeout

	while not _hub.is_settled() and Time.get_ticks_msec() - started_msec < WORLD_LIMIT_MSEC:
		await get_tree().process_frame

	print(
		"BENCH mundo pronto=%s em_ms=%d" % [_hub.is_settled(), Time.get_ticks_msec() - started_msec]
	)


func _find_field() -> Vector2:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var best: Vector2 = TOWN
	var best_roughness: float = INF

	random.seed = RANDOM_SEED

	for probe in FIELD_PROBES:
		var away: float = random.randf_range(FIELD_RING.x, FIELD_RING.y)
		var spot: Vector2 = TOWN + Vector2.from_angle(random.randf() * TAU) * away
		var reach: Vector2 = Vector2(ExplosionSpell.FULL_CAST_DISTANCE, 0.0)
		var roughness: float = [spot, spot + reach, spot - reach].map(_roughness).max()

		if roughness < best_roughness:
			best = spot
			best_roughness = roughness

	return best


## Quanto o chão de point foge de plano, seco, solto da vila e com pouca mata.
func _roughness(point: Vector2) -> float:
	var terrain: WildsTerrain = _hub._streamer.terrain
	var is_unfit: bool = (
		terrain.is_water_at(point.x, point.y) or terrain.is_cleared(point.x, point.y, 40.0)
	)

	return (
		(1.0 - terrain.normal_at(point.x, point.y).y) * 4.0
		+ absf(terrain.forest_share(point.x, point.y) - FIELD_FOREST)
		+ (10.0 if is_unfit else 0.0)
	)


func _run_around() -> void:
	_press_run()
	await _record("correr", 7.0, _sweep_running)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")


func _swing_sword() -> void:
	_tap(&"toggle_weapon")
	await get_tree().create_timer(1.0).timeout
	_repeat(&"attack_punch", 7, BLOWS_PERIOD)
	await _record("espada", 5.0)
	_tap(&"toggle_weapon")


## Golpes de espada no tronco da árvore mais alta do campo, até ela cair.
func _chop_tree() -> void:
	var tree: Vector3 = _hub._streamer.breakables.tallest_tree_near(
		_player.global_position, TREE_SEARCH
	)

	_place_player(Vector2(tree.x, tree.z + TREE_REACH))
	_tap(&"toggle_weapon")
	await get_tree().create_timer(1.0).timeout
	_repeat(&"attack_punch", 12, BLOWS_PERIOD)
	await _record("arvore", 9.0)
	_tap(&"toggle_weapon")


func _jump_and_dodge() -> void:
	_repeat(&"jump", 3, DODGE_PERIOD * 2.0)
	get_tree().create_timer(DODGE_PERIOD).timeout.connect(
		_repeat.bind(&"dodge", 3, DODGE_PERIOD * 2.0)
	)
	Input.action_press(&"move_forward")
	await _record("pulo_esquiva", 5.5)
	Input.action_release(&"move_forward")


func _fight_pack() -> void:
	var rings: CreatureRings = _hub.get_node("OpenWorld/Creatures")
	var pack: Array[Creature] = []

	for index in PACK_SIZE:
		var creature: Creature = Creature.new()
		var spot: Vector3 = _player.global_position + Vector3(index * PACK_GAP, 0.0, -PACK_AHEAD)

		creature.species = Creature.Species.WOLF
		creature.ground = rings.ground
		creature.is_water = rings.is_water
		creature.prey = _player
		creature.group = pack
		creature.position = Vector3(spot.x, rings.ground.call(spot.x, spot.z), spot.z)
		pack.append(creature)
		_hub.add_child(creature)

	_tap(&"toggle_weapon")
	await get_tree().create_timer(1.0).timeout
	_repeat(&"attack_punch", 10, BLOWS_PERIOD)
	await _record("luta", 7.0)
	_tap(&"toggle_weapon")

	for creature: Variant in pack:
		if is_instance_valid(creature):
			creature.queue_free()


func _cast_near(step: String, spell: String, charge: float) -> void:
	_look_near()
	await _cast_and_record(step, _player.get_node(spell), charge)


func _cast_far(step: String, spell: String, charge: float, heading: float) -> void:
	_face(heading)
	await _cast_and_record(step, _player.get_node(spell), charge)


## _look_near do roteiro padrão mira um ponto fixo do mundo; aqui é à frente do herói, no chão.
func _look_near() -> void:
	_camera().look_toward(_player.global_position + Vector3(0.0, 0.0, -NEAR_AIM))


## O dragão voa antes de bater: o voo sai numa linha e o estouro noutra.
func _call_dragon() -> void:
	var dragon: DragonSpell = _player.get_node("DragonSpell")

	_face(WEST)
	dragon.begin_charge()
	await _record("dragao_carga", DragonSpell.CAST_SECONDS + 0.2)
	dragon.release()
	await _record("dragao_voo", dragon.flight_seconds() - DRAGON_MARGIN)
	await _record("dragao_estouro", AFTER_CAST_SECONDS + DRAGON_MARGIN)


func _cast_and_record(step: String, spell: Node, charge: float) -> void:
	spell.begin_charge()
	await _record(step + "_carga", charge)
	spell.release()
	await _record(step, AFTER_CAST_SECONDS)


func _repeat(action: StringName, times: int, period: float) -> void:
	for blow in times:
		_tap(action)
		await get_tree().create_timer(period).timeout


func _tap(action: StringName) -> void:
	for is_pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()

		event.action = action
		event.pressed = is_pressed
		Input.parse_input_event(event)
		# O jogo lê o aperto no quadro seguinte.
		await get_tree().physics_frame
		await get_tree().physics_frame


func _record(step: String, seconds: float, turn: Callable = Callable()) -> void:
	if _probe != null:
		_probe.begin()

	if _arguments.has("--shots"):
		get_tree().create_timer(minf(seconds / 2.0, 2.5)).timeout.connect(_shoot.bind(step))

	await super._record(step, seconds, turn)


func _shoot(step: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()

	image.save_jpg("%s/%s.jpg" % [_arguments["--shots"], step])


func _print_step(
	step: String, frames: PackedFloat64Array, medians: Array[float], _whole_seconds: int
) -> void:
	var slowest: PackedFloat64Array = frames.duplicate()

	slowest.sort()
	slowest.reverse()
	slowest.resize(maxi(ceili(frames.size() * WORST_FRAMES_SHARE), 1))
	print(
		(
			"BENCH acao %s mediana=%.0f piores5=%.0f pior_ms=%.0f gpu_ms=%.1f cpu_ms=%.1f"
			% [
				step,
				MILLISECONDS_PER_SECOND / _median(frames),
				MILLISECONDS_PER_SECOND * slowest.size() / _sum(slowest),
				slowest[0],
				medians[0],
				medians[1],
			]
		)
	)

	if _probe != null:
		_probe.print_report(step)
