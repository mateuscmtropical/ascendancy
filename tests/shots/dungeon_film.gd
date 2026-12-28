extends "res://tests/shots/dungeon_tour.gd"
## O passeio filmado por uma masmorra de chefe no mundo de verdade: a câmera anda pelo caminho dela
## na altura dos olhos, vira para o que está nos pontos pedidos e termina na sala do chefe. Rodar
## com --write-movie <avi> --fixed-fps 30. Argumentos além dos de dungeon_tour.gd: --bosses=<um>,
## [--speed=7: m/s], [--by=x,y,z;!x,y,z...: pontos por onde passar, nas medidas da planta, só no
## castelo; antes do que tem "!", ou sem caminho a pé, há um corte; um quarto
## número é a velocidade dali até o próximo corte], [--look=x,y,z;...: o que chama
## o olhar, na planta], [--most=90: segundos de filme].

const SMOOTH: float = 3.2
const SMOOTH_STEPS: int = 8
const LOOK_AHEAD: float = 6.5
const TURN: float = 2.2
## A que distância um ponto de --look puxa o olhar.
const DRAWS_WITHIN: float = 14.0
const DRAWS_UP: float = 1.7
const HOLD_SECONDS: float = 1.8
const FIRST_WAIT: float = 60.0

var _speed: float
var _left: float
## Começo do trecho -> a velocidade dele, quando não é a de todos.
var _pace: Dictionary[Vector3, float] = {}
var _sights: Array[Vector3] = []


func _visit(dungeon: Dungeon) -> void:
	var legs: Array = await _legs_of(dungeon)

	_speed = _arguments.get("--speed", "7").to_float()
	_left = _arguments.get("--most", "90").to_float()
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.near = 0.05

	for leg: Array[Vector3] in legs:
		await _settle_at(leg)
		print("FILM corte em %.1f s" % (Engine.get_frames_drawn() / 30.0))
		await _walk(leg)
		await _hold(_drawn_by(_camera.global_position - _camera.global_basis.z * LOOK_AHEAD))

	await _hold(
		dungeon.arena_center() + Vector3.UP * DRAWS_UP if _sights.is_empty() else _sights.back()
	)


## Os trechos sem corte; o último termina na sala do chefe.
func _legs_of(dungeon: Dungeon) -> Array:
	var way: Array[Vector3] = await _way_of(dungeon)
	var legs: Array = []
	var leg: Array[Vector3] = []
	var trail: KeepTrail

	if not dungeon is KeepDungeon or not _arguments.has("--by"):
		return [way]

	trail = KeepTrail.new(dungeon)
	leg.append(way[0])

	for listed in _arguments["--by"].split(";", false):
		var spot: Vector3 = _on_plan(dungeon, listed)
		var more: Array[Vector3] = trail.between(leg.back(), spot)

		if more.size() < 2 or listed.begins_with("!"):
			legs.append(leg)
			leg = [spot] as Array[Vector3]

			if listed.get_slice_count(",") > 3:
				_pace[spot] = listed.get_slice(",", 3).to_float()
		else:
			leg.append_array(more.slice(1))

	for listed in _arguments.get("--look", "").split(";", false):
		_sights.append(_on_plan(dungeon, listed))

	leg.append_array(trail.between(leg.back(), way.back()).slice(1))
	legs.append(leg)

	return legs.filter(func(one: Array) -> bool: return one.size() > 1)


static func _on_plan(dungeon: KeepDungeon, listed: String) -> Vector3:
	var numbers: PackedFloat64Array = listed.trim_prefix("!").split_floats(",")

	return dungeon.keep.to_global(Vector3(numbers[0], numbers[1], numbers[2]))


## A câmera na ponta do trecho, com o lugar carregado; o que se filma aqui sai na montagem.
func _settle_at(leg: Array[Vector3]) -> void:
	var started: float = Time.get_ticks_msec() / 1000.0

	_camera.look_at_from_position(_eye(leg, 0.0), _eye(leg, LOOK_AHEAD))
	_move_hero()

	while (
		_wilds.streamer.complete_rings() < NEAR_RINGS
		and Time.get_ticks_msec() / 1000.0 - started < FIRST_WAIT
	):
		await get_tree().process_frame

	await get_tree().create_timer(SETTLE_SECONDS).timeout


func _walk(leg: Array[Vector3]) -> void:
	var long: float = _length_of(leg)
	var speed: float = _pace.get(leg[0], _speed)
	var gone: float = 0.0

	while gone < long and _left > 0.0:
		var delta: float = get_process_delta_time()

		gone += speed * delta
		_left -= delta
		_camera.global_position = _eye(leg, gone)
		_turn_to(_drawn_by(_eye(leg, gone + LOOK_AHEAD)), delta)
		_move_hero()
		await get_tree().process_frame


func _hold(target: Vector3) -> void:
	var until: float = HOLD_SECONDS

	while until > 0.0:
		until -= get_process_delta_time()
		_turn_to(target, get_process_delta_time())
		await get_tree().process_frame


## O ponto pedido mais perto, à frente ou ao lado, chama o olhar.
func _drawn_by(ahead: Vector3) -> Vector3:
	var best: Vector3 = ahead
	var least: float = DRAWS_WITHIN

	for spot in _sights:
		var away: float = _camera.global_position.distance_to(spot)

		if away < least and away > 2.0:
			best = spot
			least = away

	return best


func _turn_to(target: Vector3, delta: float) -> void:
	var wanted: Basis = _camera.global_transform.looking_at(target).basis

	_camera.global_basis = (_camera.global_basis.orthonormalized().slerp(
		wanted.orthonormalized(), 1.0 - exp(-TURN * delta)
	))


## A média do caminho em volta deste metro: os quadrados da planta fazem zigue-zague.
func _eye(leg: Array[Vector3], meters: float) -> Vector3:
	var total: Vector3 = Vector3.ZERO

	for step in SMOOTH_STEPS + 1:
		total += _along(leg, maxf(meters + SMOOTH * (2.0 * step / SMOOTH_STEPS - 1.0), 0.0))

	return total / (SMOOTH_STEPS + 1) + Vector3.UP * EYE_HEIGHT


## Os bichos e a névoa seguem o herói: ele, invisível, vai com a câmera.
func _move_hero() -> void:
	_wilds.open_world().player.global_position = _camera.global_position
