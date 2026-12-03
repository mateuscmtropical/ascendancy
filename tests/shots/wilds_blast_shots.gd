extends Node3D
## Explosão no mundo gerado vista da câmera do jogador (atrás do ombro): prints e vídeo da cratera,
## do queimado e do fogo no chão de cratera (WildsScars). O relógio começa quando o mundo em volta
## termina de carregar.
## Argumentos (depois de --): [--seed=N] [--yaw=graus|auto|forest|mountain] [--pitch=graus] (auto: o
## rumo em que o alvo cai no campo mais aberto e plano; forest: no meio da mata; mountain: o jogador
## vai para o pé da encosta mais alta por perto; [--approach=metros] anda isso em direção a ela)
## [--spell=t,carga em segundos] dispara a magia de verdade do jogador (carrega em t, solta depois
## da carga); [--cleave=t,carga] e [--fireball=t,carga] o mesmo com o corte e a bola de fogo;
## [--stroke=x,y,x,y] risca o corte durante a carga, de um ponto da tela a outro (em alturas de
## tela a partir do meio, y para baixo: StrokeHand);
## [--scar=t,raio da bola de fogo] só abre um chão de cratera intacto no alvo (conferir a emenda);
## [--view=player|current|side|far|edge,...] câmera de cada print (current: a que o jogo mostra,
## também a vista de cima da mira; side: de lado e do alto, far: de longe,
## atrás do jogador, edge: rente à borda do chão de cratera; o último vale para os que sobrarem);
## [--shot-out=<png>]
## [--shot-times=s,s,...] prints nos instantes (um só: o caminho pedido; vários: _<índice> antes
## da extensão); [--record=segundos] fecha depois disso (gravar com tools_src/record.sh);
## [--hide-ui] (a cor da cena, SpellGrade, e o quadro de impacto, ImpactFrame, ficam; [--no-grade]
## tira os dois também, para medir o tamanho do fogo na tela sem o tingido);
## [--impact-design=seal|sun] escolhe o desenho do quadro de impacto (ImpactFrame.Design);
## [--measure] mede (ms de CPU) abrir, cavar, queimar, acertar as plantas e um passo do sarar de
## um chão de cratera da carga cheia, e fecha;
## [--frames] imprime no fim os quadros mais lentos (ms entre um quadro e outro) depois que o
## mundo assentou.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const HEADLESS_DISPLAY: String = "headless"
const SETTLE_SECONDS: float = 1.0
const SIDE_DISTANCE: float = 70.0
const FAR_DISTANCE: float = 240.0
const FAR_HEIGHT: float = 45.0
const SIDE_HEIGHT: float = 40.0
const EDGE_HEIGHT: float = 1.7
const YAW_STEPS: int = 24
const WATER_PROBES: int = 12
## Rumo com rio ou lago entre o jogador e o alvo perde para qualquer outro.
const WATER_PENALTY: float = 10.0
## Rumo em que um morro esconde do olho do jogador a base da explosão (até BASE_HEIGHT acima do
## chão do alvo) também perde: o print tem de mostrar a bola de fogo nascendo no chão.
const HIDDEN_BASE_PENALTY: float = 5.0
const BASE_HEIGHT: float = 3.0
const EYE_HEIGHT: float = 2.0
## Procura da montanha: lugares sorteados até tão longe, e a que distância dela o jogador fica.
const MOUNTAIN_PROBES: int = 1500
const MOUNTAIN_SEARCH: float = 2500.0
const MOUNTAIN_DISTANCE: float = 170.0
## Argumento -> magia do jogador que ele dispara (carrega em t, solta depois da carga).
const SPELL_NODES: Dictionary[String, String] = {
	"--spell": "ExplosionSpell",
	"--cleave": "CleaveSpell",
	"--fireball": "FireballSpell",
}
const IMPACT_DESIGNS: Dictionary[String, ImpactFrame.Design] = {
	"seal": ImpactFrame.Design.SHATTERED_SEAL,
	"sun": ImpactFrame.Design.BLACK_SUN,
}

var _arguments: Dictionary[String, String] = {}
var _ring_spot: Vector3 = Vector3.INF
var _target: Vector3
## Duração de cada quadro (ms) e o instante dele (s desde o mundo assentar), com --frames.
var _frame_times: PackedFloat32Array = PackedFloat32Array()
var _frame_moments: PackedFloat32Array = PackedFloat32Array()
var _timing_since_usec: int = 0
var _last_frame_usec: int = 0

@onready var _wilds: Wilds = $Wilds
@onready var _player: PlayerController = $Wilds/Player
@onready var _spell: ExplosionSpell = $Wilds/Player/ExplosionSpell
@onready var _scars: WildsScars = _wilds.open_world().scars
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	_read_arguments()
	_aim_player.call_deferred()
	_run.call_deferred()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()

	if _timing_since_usec > 0:
		_frame_times.append((now - _last_frame_usec) / 1000.0)
		_frame_moments.append((now - _timing_since_usec) / 1000000.0)

	_last_frame_usec = now


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""


func _aim_player() -> void:
	var yaw_node: Node3D = _player.get_node("CameraYaw")
	var pitch_node: Node3D = _player.get_node("CameraYaw/CameraPitch")
	var model: Node3D = _player.get_node("CharacterModel")

	if _arguments.get("--yaw") == "mountain":
		_arguments["--yaw"] = str(rad_to_deg(_go_to_mountain()))

	yaw_node.rotation.y = (
		_open_yaw(_arguments.get("--yaw") == "forest")
		if _arguments.get("--yaw") in ["auto", "forest"]
		else deg_to_rad(_arguments.get("--yaw", "0").to_float())
	)
	# O modelo olha para +Z e a câmera para -Z: de costas para a câmera, a mira fica à frente dela.
	model.rotation.y = yaw_node.rotation.y + PI
	pitch_node.rotation.x = deg_to_rad(_arguments.get("--pitch", "-12").to_float())

	if _arguments.has("--impact-design"):
		_player.get_node("ImpactFrame").design = IMPACT_DESIGNS[_arguments["--impact-design"]]

	if _arguments.has("--hide-ui"):
		_hide_interface()


## Leva o jogador ao pé da encosta que mais sobe até MOUNTAIN_DISTANCE dele; devolve o rumo dela.
func _go_to_mountain() -> float:
	var terrain: WildsTerrain = _wilds.streamer.terrain
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var best_rise: float = 0.0
	var best_yaw: float = 0.0
	var best_foot: Vector3 = _player.global_position
	var approach: float = _arguments.get("--approach", "0").to_float()

	random.seed = 1

	for probe in MOUNTAIN_PROBES:
		var yaw: float = random.randf() * TAU
		var away: Vector3 = Basis(Vector3.UP, random.randf() * TAU) * Vector3.FORWARD
		var foot: Vector3 = away * random.randf() * MOUNTAIN_SEARCH
		var top: Vector3 = foot + Basis(Vector3.UP, yaw) * Vector3.FORWARD * MOUNTAIN_DISTANCE

		foot.y = terrain.height_at(foot.x, foot.z)

		if (
			terrain.height_at(top.x, top.z) - foot.y > best_rise
			and not _crosses_water(terrain, top)
		):
			best_rise = terrain.height_at(top.x, top.z) - foot.y
			best_yaw = yaw
			best_foot = foot

	best_foot += Basis(Vector3.UP, best_yaw) * Vector3.FORWARD * approach
	best_foot.y = terrain.height_at(best_foot.x, best_foot.z)
	print("MOUNTAIN ", best_foot, " rise ", best_rise)
	_player.global_position = best_foot + Vector3.UP * 2.0
	_wilds.open_world().start_at(best_foot)

	return best_yaw


## Rumo (giro da câmera) em que o alvo da carga cheia (FULL_CAST_DISTANCE à frente) tem menos
## mata (ou mais, com wants_forest), chão mais plano, fica mais abaixo do jogador, sem água no
## caminho e com a base à vista.
func _open_yaw(wants_forest: bool) -> float:
	var terrain: WildsTerrain = _wilds.streamer.terrain
	var best_yaw: float = 0.0
	var best_score: float = -INF

	for step in YAW_STEPS:
		var yaw: float = TAU * step / YAW_STEPS
		var ahead: Vector3 = Basis(Vector3.UP, yaw) * Vector3.FORWARD
		var spot: Vector3 = _player.global_position + ahead * ExplosionSpell.FULL_CAST_DISTANCE
		var drop: float = (
			terrain.height_at(_player.global_position.x, _player.global_position.z)
			- terrain.height_at(spot.x, spot.z)
		)
		var score: float = (
			terrain.normal_at(spot.x, spot.z).y
			- terrain.forest_share(spot.x, spot.z) * (-4.0 if wants_forest else 2.0)
			+ clampf(drop, -4.0, 4.0) * 0.25
			- (WATER_PENALTY if _crosses_water(terrain, spot) else 0.0)
			- (HIDDEN_BASE_PENALTY if _hides_base(terrain, spot) else 0.0)
		)

		if score > best_score:
			best_score = score
			best_yaw = yaw

	return best_yaw


func _crosses_water(terrain: WildsTerrain, spot: Vector3) -> bool:
	for probe in WATER_PROBES + 1:
		var point: Vector3 = _player.global_position.lerp(spot, float(probe) / WATER_PROBES)

		if terrain.is_water_at(point.x, point.z):
			return true

	return false


## Um morro entre o olho do jogador e a base da explosão em spot.
func _hides_base(terrain: WildsTerrain, spot: Vector3) -> bool:
	var feet: Vector3 = _player.global_position
	var eye: Vector3 = Vector3(feet.x, terrain.height_at(feet.x, feet.z) + EYE_HEIGHT, feet.z)
	var base: Vector3 = Vector3(spot.x, terrain.height_at(spot.x, spot.z) + BASE_HEIGHT, spot.z)

	for probe in range(1, WATER_PROBES):
		var point: Vector3 = eye.lerp(base, float(probe) / WATER_PROBES)

		if terrain.height_at(point.x, point.z) > point.y:
			return true

	return false


func _run() -> void:
	var clock: SceneTreeTimer

	while not _wilds.is_settled():
		await get_tree().process_frame

	await get_tree().create_timer(SETTLE_SECONDS).timeout

	_target = _spell.aim_point()
	print("TARGET ", _target)
	clock = get_tree().create_timer(3600.0)

	if _arguments.has("--frames"):
		_timing_since_usec = Time.get_ticks_usec()

	if _arguments.has("--measure"):
		_measure()
		get_tree().quit()

		return

	for argument in SPELL_NODES:
		if _arguments.has(argument):
			_cast_later(
				_player.get_node(SPELL_NODES[argument]), _arguments[argument].split_floats(",")
			)

	if _arguments.has("--scar"):
		_open_scar_later(_arguments["--scar"].split_floats(","))

	if _arguments.has("--shot-out"):
		await _take_shots(clock)
	elif _arguments.has("--record"):
		await get_tree().create_timer(_arguments["--record"].to_float()).timeout

	if _arguments.has("--frames"):
		_print_slowest_frames()

	get_tree().quit()


## Os quadros mais lentos desde que o mundo assentou e quantos passaram de 20 ms.
func _print_slowest_frames() -> void:
	var order: Array = range(_frame_times.size())
	var over_budget: int = (
		Array(_frame_times).filter(func(ms: float) -> bool: return ms > 20.0).size()
	)

	order.sort_custom(
		func(first: int, second: int) -> bool: return _frame_times[first] > _frame_times[second]
	)
	print("FRAMES count=%d over20=%d" % [_frame_times.size(), over_budget])

	for index: int in order.slice(0, 8):
		print("FRAME %.1f ms at %.2f s" % [_frame_times[index], _frame_moments[index]])


func _measure() -> void:
	var fireball: float = ExplosionEffect.STRONG_RADIUS
	var started: int = Time.get_ticks_usec()
	var scar: WildsScar

	_scars.prepare_blast(_target, fireball)
	scar = _scars._scar_at(_target)
	print("MEASURE side=%.0f create=%.1f ms" % [scar.rect.size.x, _since_ms(started)])
	_print_slowest_job("open")
	_scars.dig_crater(
		_target,
		fireball * ExplosionSpell.CRATER_SHARE,
		fireball * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	_scars.scorch(_target, fireball * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.ignite(_target, fireball * ExplosionSpell.FIRE_SHARE)
	_print_slowest_job("blast")
	started = Time.get_ticks_usec()
	scar.fire.advance(0.0)
	print("MEASURE kindle=%.1f ms" % _since_ms(started))
	scar.ground._begin_heal()
	started = Time.get_ticks_usec()
	scar.ground._apply_heal_step(0.5)
	print("MEASURE heal_step=%.1f ms" % _since_ms(started))


## Faz a fila do WildsScars uma tarefa por vez e imprime a mais lenta e o total.
func _print_slowest_job(label: String) -> void:
	var slowest: float = 0.0
	var total: float = 0.0
	var count: int = 0

	while not _scars._jobs.is_empty():
		var job_name: String = _scars._jobs._jobs[0].get_method()
		var started: int = Time.get_ticks_usec()
		var elapsed: float

		_scars._jobs.run(0)
		elapsed = _since_ms(started)
		slowest = maxf(slowest, elapsed)
		total += elapsed
		count += 1
		print("MEASURE job %s %.1f ms" % [job_name, elapsed])

	print("MEASURE %s jobs=%d slowest=%.1f total=%.1f ms" % [label, count, slowest, total])


func _since_ms(started: int) -> float:
	return (Time.get_ticks_usec() - started) / 1000.0


func _cast_later(spell: Node, values: PackedFloat64Array) -> void:
	await get_tree().create_timer(values[0]).timeout

	spell.begin_charge()

	if spell is CleaveSpell and _arguments.has("--stroke"):
		var ends: PackedFloat64Array = _arguments["--stroke"].split_floats(",")

		StrokeHand.draw(spell, Vector2(ends[0], ends[1]), Vector2(ends[2], ends[3]))

	await get_tree().create_timer(values[1]).timeout

	# Corte e bola de fogo vão para a mira (o alvo da explosão), como pela roda no jogo.
	if spell.has_method(&"aim_at"):
		spell.aim_at(_target)

	spell.release()


func _open_scar_later(values: PackedFloat64Array) -> void:
	var scar: WildsScar

	await get_tree().create_timer(values[0]).timeout

	scar = _scars._scar_for(_target, values[1])
	_scars.flush_jobs()
	print("SCAR ", scar.rect if scar else Rect2())


func _take_shots(clock: SceneTreeTimer) -> void:
	var times: PackedFloat64Array = _arguments.get("--shot-times", "1").split_floats(",")
	var output: String = _arguments["--shot-out"]

	if DisplayServer.get_name() == HEADLESS_DISPLAY:
		await get_tree().create_timer(times[times.size() - 1]).timeout
		print("SHOT skipped (headless)")

		return

	for index in times.size():
		var elapsed: float = 3600.0 - clock.time_left

		await get_tree().create_timer(maxf(times[index] - elapsed, 0.0)).timeout

		_place_camera(index)
		await RenderingServer.frame_post_draw

		_save(output if times.size() == 1 else _indexed(output, index))


func _place_camera(index: int) -> void:
	var views: PackedStringArray = _arguments.get("--view", "player").split(",")
	var view: String = views[mini(index, views.size() - 1)]
	var player_camera: Camera3D = _player.get_node("CameraYaw").find_child("Camera3D")
	var away: Vector3 = (_target - _player.global_position).normalized()
	var side: Vector3 = away.cross(Vector3.UP)
	var scar: WildsScar = _scars.scars()[0] if not _scars.scars().is_empty() else null

	if view == "current":
		return

	if view == "player":
		_player.make_camera_current()

		return

	if view == "side":
		_camera.global_position = _target + side * SIDE_DISTANCE + Vector3.UP * SIDE_HEIGHT

	if view == "queda":
		if not _ring_spot.is_finite():
			_ring_spot = _densest_ring_spot()
		var out: Vector3 = (_ring_spot - _target).normalized()
		_camera.global_position = _ring_spot + out.cross(Vector3.UP) * 35.0 + out * 25.0 + Vector3.UP * 38.0
		_camera.far = player_camera.far
		_camera.look_at(_ring_spot)
		_camera.make_current()
		return

	if view == "far":
		_camera.global_position = _far_eye(away)

	if view == "edge" and scar:
		_camera.global_position = _edge_eye(scar, away)

	_camera.far = player_camera.far
	_camera.look_at(_target)
	_camera.make_current()


func _densest_ring_spot() -> Vector3:
	var feet: Array[Vector3] = []
	var best: Vector3 = _target
	var most: int = -1
	var ring: Vector2 = Vector2(1.3, 1.6) * ExplosionEffect.blast_radius_of(ExplosionSpell.MAX_ENERGY)
	print("SHOT ring ", ring)
	for view in _wilds.streamer.views_in(Rect2(_target.x - 260.0, _target.z - 260.0, 520.0, 520.0)):
		for key: int in view.chunk.flora:
			if WildsFloraBreaker.sort_of(WildsFlora.kind_of(key)) != WildsFloraBreaker.Sort.TREE:
				continue
			var buffer: PackedFloat32Array = view.chunk.flora[key]
			for index in buffer.size() / 12:
				feet.append(view.chunk.origin() + WildsChunkContent.read_transform(buffer, index * 12).origin)
	for foot in feet:
		var distance: float = Vector2(foot.x - _target.x, foot.z - _target.z).length()
		if distance < ring.x or distance > ring.y:
			continue
		var near: int = feet.filter(func(other: Vector3) -> bool: return other.distance_to(foot) < 25.0).size()
		if near > most:
			most = near
			best = foot
	print("SHOT ring spot ", best, " trees ", most, " distance ", best.distance_to(_target))
	return best


## Olho de longe, atrás do jogador, acima do chão de lá.
func _far_eye(away: Vector3) -> Vector3:
	var eye: Vector3 = _target - away * FAR_DISTANCE

	eye.y = maxf(_wilds.streamer.height_at(eye.x, eye.z), _target.y) + FAR_HEIGHT

	return eye


## Olho rente ao chão, do lado de fora da borda do chão de cratera mais perto do jogador.
func _edge_eye(scar: WildsScar, away: Vector3) -> Vector3:
	var half: float = scar.rect.size.x / 2.0
	var outside: Vector3 = _target - away * (half + 6.0)

	outside.y = _wilds.streamer.height_at(outside.x, outside.z) + EDGE_HEIGHT

	return outside


func _indexed(path: String, index: int) -> String:
	return "%s_%d.%s" % [path.get_basename(), index, path.get_extension()]


func _save(path: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()

	image.save_png(path)
	print("SHOT ", path, " fps=", Engine.get_frames_per_second())


func _hide_interface() -> void:
	var layers: Array[Node] = get_tree().root.find_children("*", "CanvasLayer", true, false)

	for layer in layers:
		var is_effect: bool = layer is SpellGrade or layer is ImpactFrame or layer is CleaveDrawing

		if not is_effect or _arguments.has("--no-grade"):
			(layer as CanvasLayer).hide()
