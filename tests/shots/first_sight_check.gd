extends Node
## Confere que nada compila shader na mão de quem joga: abre o jogo de verdade, do lançamento à
## escolha do personagem e dali por cada lugar, magia, bicho e chefe, contando as pipelines que o
## motor compilou em cada etapa. Entra como autoload (override.cfg, ver tools_src/first_sight.sh,
## que também apaga os caches de shader), para a cena principal carregar como na mão do jogador.
## Cada etapa sai numa linha. "desenho" sempre trava o quadro: ninguém tinha preparado aquela, e o
## desenho espera por ela. "malha" (carregou) e "superficie" (entrou na cena) compilam ao fundo e só
## travam se a peça aparece no mesmo quadro; "especial" troca aos poucos a versão geral pela rápida,
## sem esperar. Depois da tela de carregamento o certo é nada em "desenho" e quase nada nas outras.
## Não mede fps nem tempo. Argumentos (depois de --): [--only=etapa,...] só essas etapas; [--why]
## mostra quem tinha acabado de entrar na cena em cada quadro que compilou.

const USEC_PER_MSEC: float = 1000.0
const TRIP: String = "viagem_"
## Quem joga olha a tela de escolha por este tanto antes de clicar.
const CHOICE_SECONDS: float = 6.0
const SETTLE_LIMIT_SECONDS: float = 90.0
const DAY: float = 0.18
const NIGHT: float = 0.8
const GLIDE_SPEED: float = 12.0
const EYES: float = 1.2
const FIELD: Vector2 = Vector2(-1280.0, -768.0)
const CAMP: Vector2 = Vector2(1797.0, 487.0)
const FORT: Vector2 = Vector2(4258.0, 708.0)
const APPROACH: float = 110.0
const AVENUE: Array[Vector3] = [Vector3(0, 0, 8), Vector3(0, 0, -190), Vector3(0, 0, -290)]
## Pelos salões da masmorra fechada (HallsPlan), da entrada à porta do Aldric, e onde se luta.
const KEEP_WAY: Array[Vector3] = [
	Vector3(0.0, 3.3, 12.0),
	Vector3(26.0, 0.1, 12.0),
	Vector3(56.0, 0.1, 18.0),
	Vector3(60.0, -3.1, 60.0),
	Vector3(84.0, -3.1, 67.0),
	Vector3(92.0, 0.1, 12.0),
	Vector3(90.0, 3.3, -10.0),
	Vector3(50.0, 3.3, -20.0),
]
const AT_THE_GATE: Vector3 = Vector3(0.0, 0.0, 6.0)
const THRONE_FLOOR: Vector3 = Vector3(6.0, 3.3, -20.0)
const COUNTERS: Dictionary[String, Performance.Monitor] = {
	"tela": Performance.PIPELINE_COMPILATIONS_CANVAS,
	"malha": Performance.PIPELINE_COMPILATIONS_MESH,
	"superficie": Performance.PIPELINE_COMPILATIONS_SURFACE,
	"desenho": Performance.PIPELINE_COMPILATIONS_DRAW,
	"especial": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION,
}

var _hub: Hub
var _player: PlayerController
var _arguments: Dictionary[String, String] = {}
var _step: String = "abrir"
## Etapa -> contador -> pipelines compiladas nela.
var _compiled: Dictionary[String, Dictionary] = {"abrir": {}}
var _counts: Dictionary[String, int] = {}
## Com --why: o que entrou na cena desde o quadro anterior.
var _newcomers: Dictionary[String, int] = {}
var _glide: Curve3D
var _glided: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000

	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""

	if _arguments.has("--why"):
		get_tree().node_added.connect(_note_newcomer)

	_run()


func _process(delta: float) -> void:
	var fresh_now: Dictionary[String, int] = {}

	for title in COUNTERS:
		var count: int = int(Performance.get_monitor(COUNTERS[title]))
		var fresh: int = count - _counts.get(title, 0)

		if fresh > 0:
			_compiled[_step][title] = _compiled[_step].get(title, 0) + fresh
			fresh_now[title] = fresh

		_counts[title] = count

	if _arguments.has("--why"):
		_tell_why(fresh_now)

	if _glide != null:
		_slide(delta)


func _note_newcomer(node: Node) -> void:
	if node is GeometryInstance3D:
		_newcomers[_look_of(node)] = _newcomers.get(_look_of(node), 0) + 1


## De que cena o nó veio, a malha e os materiais dele: basta para achar quem falta aquecer.
func _look_of(node: GeometryInstance3D) -> String:
	var mesh: Mesh = null
	var paints: Array = [node.material_override, node.material_overlay]

	if node is MeshInstance3D:
		mesh = (node as MeshInstance3D).mesh
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		mesh = (node as MultiMeshInstance3D).multimesh.mesh

	for surface in 0 if mesh == null else mesh.get_surface_count():
		paints.append(mesh.surface_get_material(surface))

	return (
		"%s %s malha=%s %s"
		% [
			node.get_class(),
			str(node.get_path()).right(70),
			"" if mesh == null else mesh.resource_path.get_file(),
			paints.filter(func(paint: Material) -> bool: return paint != null).map(_name_of)
		]
	)


static func _name_of(paint: Material) -> String:
	if paint is ShaderMaterial and (paint as ShaderMaterial).shader != null:
		return (
			"%s<%s>"
			% [
				paint.resource_path.get_file(),
				(paint as ShaderMaterial).shader.resource_path.get_file()
			]
		)

	return paint.resource_path.get_file() + "|" + paint.resource_name


func _tell_why(fresh: Dictionary[String, int]) -> void:
	if fresh.keys().any(func(title: String) -> bool: return title != "especial"):
		print("CHECK por_que %s %s" % [_step, fresh])

		for look in _newcomers.keys().slice(0, 25):
			print("CHECK   %s x%d" % [look, _newcomers[look]])

	_newcomers.clear()


func _run() -> void:
	await _open_the_game()

	var steps: Dictionary[String, Callable] = {
		"comeco": _watch.bind(12.0),
		"magias": _cast_everything,
		"bichos": _meet_wolves,
		"mata": _see_forest,
		"acampamento": _enter_camp.bind("acampamento", CAMP),
		"forte": _enter_camp.bind("forte", FORT),
		"glasshaven": _see_glasshaven,
		"masmorra": _see_keep,
		"noite": _see_night,
		"tempestade": _see_storm,
	}
	var only: PackedStringArray = _arguments.get("--only", "").split(",", false)

	for step in steps:
		if only.is_empty() or step in only:
			_enter(step)
			await steps[step].call()

	_report()
	get_tree().quit()


func _open_the_game() -> void:
	# A tela de carregamento (Boot) ainda está na frente: o que compila atrás dela não trava ninguém.
	while (
		get_tree().root.has_node(^"Boot")
		or _find_hub() == null
		or not _hub.get_node(^"CharacterSelect").visible
	):
		await get_tree().process_frame

	await RenderingServer.frame_post_draw
	_enter("escolha")
	await _watch(CHOICE_SECONDS)
	_enter("comeco")
	(_hub.get_node(^"CharacterSelect") as CharacterSelect).choice_confirmed.emit(
		CharacterSelect.Choice.MALE
	)
	_player = _hub.get_node(^"Player") as PlayerController
	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true
	_hub.set_time_of_day(DAY)


func _find_hub() -> Hub:
	for node in get_tree().root.get_children():
		if node is Hub:
			_hub = node

	return _hub


func _enter(step: String) -> void:
	_step = step

	if not _compiled.has(step):
		_compiled[step] = {}


## Uma volta inteira da câmera em seconds.
func _watch(seconds: float) -> void:
	var began: int = Time.get_ticks_msec()
	var share: float = 0.0

	while share < 1.0:
		share = (Time.get_ticks_msec() - began) / USEC_PER_MSEC / seconds

		if _player != null and _glide == null:
			_camera().global_rotation.y = share * TAU

		await get_tree().process_frame


func _camera() -> PlayerCamera:
	return _player.get_node(^"CameraYaw")


## A magia sai no campo, longe das casas, como quem testa cada uma pela primeira vez.
func _cast_everything() -> void:
	await _travel("magias", FIELD)
	_tap(&"toggle_weapon")
	await _pause(1.0)

	for blow in 4:
		_tap(&"attack_punch" if blow % 2 == 0 else &"attack_kick")
		await _pause(0.7)

	for spell: Array in [
		["CleaveSpell", 1.5, 4.0],
		["FireballSpell", 2.0, 5.0],
		["ExplosionSpell", 6.0, 8.0],
		["DragonSpell", DragonSpell.CAST_SECONDS + 0.2, 12.0],
	]:
		var caster: Node = _player.get_node(NodePath(spell[0]))

		_enter(spell[0])
		_camera().look_toward(_player.global_position + Vector3(0.0, 0.0, -14.0))
		caster.begin_charge()
		await _pause(spell[1])
		caster.release()
		await _pause(spell[2])


func _meet_wolves() -> void:
	var rings: CreatureRings = _hub.get_node(^"OpenWorld/Creatures")

	for index in 3:
		var wolf: Creature = Creature.new()
		var spot: Vector3 = _player.global_position + Vector3(index * 2.0 - 2.0, 0.0, -6.0)

		wolf.species = Creature.Species.WOLF
		wolf.ground = rings.ground
		wolf.is_water = rings.is_water
		wolf.prey = _player
		wolf.position = Vector3(spot.x, rings.ground.call(spot.x, spot.z), spot.z)
		_hub.add_child(wolf)

	_camera().look_toward(_player.global_position + Vector3(0.0, 0.0, -14.0))
	await _strike_for(8.0)


func _see_forest() -> void:
	await _travel("mata", FIELD + Vector2(0.0, 260.0))
	await _watch(8.0)


## Chega andando de fora, para o lugar entrar em cena aos poucos, e luta no meio do bando.
func _enter_camp(step: String, spot: Vector2) -> void:
	var here: Vector2 = spot + Vector2(0.0, APPROACH)

	await _travel(step, here)
	await _glide_along([_on_ground(here), _on_ground(spot)])
	_enter(step + "_luta")
	await _strike_for(8.0)


func _see_glasshaven() -> void:
	var town: Node3D = _hub.get_node(^"OpenWorld").get("glasshaven")
	var way: Array = AVENUE.map(town.to_global)

	await _travel("glasshaven", Vector2(way[0].x, way[0].z))
	await _glide_along(way)
	await _watch(6.0)


func _see_keep() -> void:
	var door: KeepDoor = KeepVisit.castle_of(_hub.get_node(^"OpenWorld") as OpenWorld).door
	var gate: Vector3 = door.to_global(AT_THE_GATE)
	var throne: Vector3

	await _travel("masmorra", Vector2(gate.x, gate.z))
	door.enter()
	await door.entered
	await _pause(5.0)
	throne = door.halls.to_global(HallsDressing.THRONE + Vector3.UP * 2.0)
	await _glide_along(KEEP_WAY.map(door.halls.to_global))
	_enter("chefe")
	_player.global_position = door.halls.to_global(THRONE_FLOOR)
	_camera().look_toward(throne)
	await _strike_for(7.0)
	_enter("berserk")
	_enrage(door.halls.fight.boss)
	await _strike_for(10.0)


func _enrage(boss: Boss) -> void:
	var health: float = boss.vitals.maximum(Vitals.Pool.HEALTH)

	for blow in 12:
		if boss.phase > 1:
			return

		boss.vitals.take_damage(health * 0.1)
		await _pause(0.2)


func _see_night() -> void:
	await _travel("noite", Vector2(0.0, -13.0))
	_hub.set_time_of_day(NIGHT)
	await _watch(8.0)


func _see_storm() -> void:
	var storm: Storm = _hub.get_node(^"OpenWorld/Storm")

	_hub.set_time_of_day(DAY)
	storm.gather()
	await _watch(8.0)


func _travel(step: String, spot: Vector2) -> void:
	var began: int = Time.get_ticks_msec()

	_enter(TRIP + step)
	await (_hub.get_node(^"OpenWorld") as OpenWorld).travel_to(spot)
	await _pause(1.0)

	while not _hub.is_settled() and _since(began) < SETTLE_LIMIT_SECONDS:
		await get_tree().process_frame

	_enter(step)


static func _since(began_msec: int) -> float:
	return (Time.get_ticks_msec() - began_msec) / USEC_PER_MSEC


func _on_ground(spot: Vector2) -> Vector3:
	return Vector3(spot.x, _hub._streamer.terrain.height_at(spot.x, spot.y) + 0.3, spot.y)


func _glide_along(way: Array) -> void:
	var curve: Curve3D = Curve3D.new()

	for point: Vector3 in way:
		curve.add_point(point)

	_player.set_physics_process(false)
	_glided = 0.0
	_glide = curve

	while _glided < curve.get_baked_length():
		await get_tree().process_frame

	_glide = null
	_player.set_physics_process(true)


func _slide(delta: float) -> void:
	var ahead: Vector3

	_glided += minf(delta, 0.1) * GLIDE_SPEED
	ahead = _glide.sample_baked(_glided + 4.0)
	_player.global_position = _glide.sample_baked(_glided)

	if ahead.distance_to(_player.global_position) > 0.5:
		_camera().look_toward(ahead + Vector3.UP * EYES)
		_camera().global_rotation.y += sin(_glided * 0.12) * 0.5


## Golpes sem parar, virando para o bicho mais perto.
func _strike_for(seconds: float) -> void:
	var began: int = Time.get_ticks_msec()

	while _since(began) < seconds:
		_tap(&"attack_punch")
		await _pause(0.6)


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _tap(action: StringName) -> void:
	for is_pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()

		event.action = action
		event.pressed = is_pressed
		Input.parse_input_event(event)
		await get_tree().physics_frame
		await get_tree().physics_frame


func _report() -> void:
	for step in _compiled:
		print("CHECK %s %s" % [step, _compiled[step]])

	print("CHECK fim")
