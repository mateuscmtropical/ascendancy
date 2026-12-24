extends "res://tests/shots/haven_walk.gd"
## O herói de verdade em Westfold, no jogo de verdade. Argumentos (depois de --):
## --walk=<climb,night,mites>: a escada do moinho, o cesto, a fenda, os lances pregados no elo, o
## baú e o pulo na meda; o trigal de noite, de costas e de frente para os espantalhos; um Linkmite
## que rola no ferro. [--film=1] esconde a interface para vídeo; CUE marca os quadros.

const CRACK_SLACK: float = 0.12
const RIDE_LIMIT: float = 90.0
const NIGHT: float = 0.78
const DAY: float = 0.2
## De que lado do ferro caído o herói espera o Linkmite, e a que passo (m/s) ele sai da frente.
const MITE_WAIT: Vector2 = Vector2(-12.0, 9.0)
const SIDESTEP: float = 7.0
## Quanto o Linkmite tem para virar, e de quão longe do herói ele rola (m).
const MITE_SECONDS: float = 60.0
const MITE_GAP: float = 7.0
## Mais longe ou mais perto que isto da distância de rolar, ele volta para ela (de perto só morde).
const MITE_SLACK: float = 2.5
## De onde o herói vem até eles (m).
const MITES_BORN: float = 68.0

var _acts: Dictionary[String, Callable] = {
	"climb": _climb, "night": _night, "mites": _mites, "talk": _talk
}


func _run_route() -> void:
	_town = (_hub.get_node("OpenWorld") as OpenWorld).westfold

	if _arguments.has("--film"):
		for layer in _player.find_children("*", "CanvasLayer", true, false):
			(layer as CanvasLayer).hide()

	for act in _arguments.get("--walk", "climb,night,mites").split(",", false):
		print("CUE inicio %s %d" % [act, Engine.get_process_frames()])
		await _acts[act].call()
		print("CUE fim %s %d" % [act, Engine.get_process_frames()])


func _climb() -> void:
	var stairs: Array[Vector3] = _way_of("mill")

	_hub.set_time_of_day(DAY)
	await _go("escada", stairs)

	if not await _ride():
		return

	if await _walk_on("elo", _way_of("link_stair")):
		Input.action_press(&"move_forward")
		await _pause(0.6)
		Input.action_release(&"move_forward")
		await _pause(6.0)
		_report("pulou da prancha")


## Espera um cesto passar na galeria, entra andando e sai na fenda.
func _ride() -> bool:
	var sails: MillSails = (_town as Westfold).sails
	var gallery: float = _player.global_position.y
	var crack: float = _way_of("link_stair")[0].y
	var started: float = _seconds()
	var basket: AnimatableBody3D

	while _seconds() - started < RIDE_LIMIT and basket == null:
		for one in sails.baskets:
			if _is_boarding(one, gallery):
				basket = one

		await get_tree().physics_frame

	if basket == null:
		_report("nenhum cesto passou")

		return false

	Input.action_press(&"move_forward")
	started = _seconds()

	while _flat_gap(basket) > 0.35 and _seconds() - started < 4.0:
		_camera().look_toward(basket.global_position + Vector3.DOWN)
		await get_tree().physics_frame

	Input.action_release(&"move_forward")
	_report("no cesto, a %.2f m do meio" % _flat_gap(basket))

	while _floor_of(basket) < crack - CRACK_SLACK and _seconds() - started < RIDE_LIMIT:
		_camera().look_toward(_way_of("link_stair")[1] + Vector3.UP)
		await get_tree().physics_frame

	_report("na altura da fenda em %.0f s" % (_seconds() - started))

	return absf(_player.global_position.y - crack) < 1.0


func _is_boarding(basket: AnimatableBody3D, gallery: float) -> bool:
	return (
		absf(_floor_of(basket) - gallery) < 0.35
		and _town.to_local(basket.global_position).x < Westfold.HUB.x + 0.2
	)


func _floor_of(basket: AnimatableBody3D) -> float:
	return basket.global_position.y - MillSails.FLOOR_DROP


func _flat_gap(basket: AnimatableBody3D) -> float:
	var gap: Vector3 = basket.global_position - _player.global_position

	return Vector2(gap.x, gap.z).length()


## De costas eles vêm; de frente param; perto, atacam. Diz a distância de cada um.
func _night() -> void:
	var post: Vector2 = ThresherField.posts()[0]
	var here: Vector2 = post + (WestfoldSite.HALT - post).normalized() * 34.0
	var at: Vector3 = Vector3(here.x, _height(here), here.y)

	# Só anoitece com o herói já olhando: enquanto o mundo carregava, eles chegavam.
	_hub.set_time_of_day(DAY)
	_player.global_position = at + Vector3.UP * 2.0
	await _wait_until_settled()
	await _stand_at(at)
	_player.set_physics_process(true)
	_look_at_post(post, 1.0)
	_hub.set_time_of_day(NIGHT)
	await _pause(2.0)
	_tell_threshers("de frente")

	for _turn in 3:
		_look_at_post(post, -1.0)
		await _pause(1.6)
		_tell_threshers("de costas")
		_look_at_post(post, 1.0)
		await _pause(1.6)
		_tell_threshers("de frente")

	await _pause(4.0)
	_tell_threshers("no fim")


func _look_at_post(post: Vector2, way: float) -> void:
	var toward: Vector3 = Vector3(post.x, 0.0, post.y) - _player.global_position

	toward.y = 0.0
	_camera().look_toward(_player.global_position + toward.normalized() * way * 20.0 + Vector3.UP)


func _tell_threshers(when: String) -> void:
	var away: Array[String] = []

	for beast in _beasts(Creature.Species.THRESHER):
		var gap: float = beast.global_position.distance_to(_player.global_position)

		if gap < 45.0:
			away.append("%.1f%s" % [gap, "*" if beast.mood() == Creature.Mood.HUNT else ""])

	print("WALK espantalhos %s: %s" % [when, ", ".join(away)])


## O herói fica entre um deles e o ferro, e sai de lado quando ele rola.
func _mites() -> void:
	var foe: Creature
	var stand: Vector3
	var away: Vector3 = Vector3(MITE_WAIT.x, 0.0, MITE_WAIT.y).normalized()
	var started: float
	var step: LinkmiteTactics.Step = LinkmiteTactics.Step.WALK

	_hub.set_time_of_day(DAY)
	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true

	# Nada nasce a menos de CreatureRings.RESPAWN_MIN_DISTANCE do herói: ele chega de longe.
	_player.global_position = (
		_on_ground(WestfoldSite.SHARD + MITE_WAIT.normalized() * MITES_BORN) + Vector3.UP * 2.0
	)
	await _wait_until_settled()

	while _beasts(Creature.Species.LINKMITE).is_empty():
		await _pause(0.5)

	print("WALK linkmites nascidos: %d" % _beasts(Creature.Species.LINKMITE).size())
	stand = _iron_facing(MITE_WAIT) + away * 1.5
	await _stand_at(_on_ground(Vector2(stand.x, stand.z)))
	_player.set_physics_process(true)
	started = _seconds()

	while _seconds() - started < MITE_SECONDS:
		await get_tree().physics_frame

		# Longe do herói o mundo os guarda e devolve: o de antes pode não existir mais.
		if not is_instance_valid(foe):
			foe = _beasts(Creature.Species.LINKMITE).pop_back()

			if foe != null:
				print("WALK linkmite a %.1f m" % _gap_to(foe))
				foe.died.connect(print.bind("WALK linkmite morreu").unbind(1))
				foe.tree_exiting.connect(_tell_leaving)

			continue

		var tactics: LinkmiteTactics = foe.tactics as LinkmiteTactics

		_camera().look_toward(foe.global_position + Vector3.UP * 0.4)

		if tactics.is_flipped(foe):
			print("WALK linkmite virou de costas em %.1f s" % (_seconds() - started))
			await _pause(3.0)

			return

		if tactics._step != step:
			step = tactics._step
			print("WALK linkmite passo %d a %.1f m" % [step, _gap_to(foe)])

			# Fechou-se: os dois voltam à linha do ferro, para a rolada ter onde bater.
			if step == LinkmiteTactics.Step.CURL:
				_player.global_position = _on_ground(Vector2(stand.x, stand.z)) + Vector3.UP * 0.1
				_put_mite(foe, stand + away * MITE_GAP)

		if step == LinkmiteTactics.Step.ROLL:
			_player.global_position += tactics._way.cross(Vector3.UP) * SIDESTEP / 60.0
		elif step == LinkmiteTactics.Step.WALK and absf(_gap_to(foe) - MITE_GAP) > MITE_SLACK:
			_put_mite(foe, stand + away * MITE_GAP)

	print("WALK nenhum linkmite virou; vivos: %d" % _beasts(Creature.Species.LINKMITE).size())

	if is_instance_valid(foe):
		print("WALK o ultimo: passo %d a %.1f m, alvo %s" % [step, _gap_to(foe), foe.prey])


func _tell_leaving() -> void:
	print("WALK linkmite saiu do mundo; herói em %s" % _player.global_position.snappedf(0.1))


func _put_mite(mite: Creature, spot: Vector3) -> void:
	mite.global_position = _on_ground(Vector2(spot.x, spot.z)) + Vector3.UP * 0.1


## Onde o ferro caído começa, vindo de fora por `side`.
func _iron_facing(side: Vector2) -> Vector3:
	var middle: Vector3 = _on_ground(WestfoldSite.SHARD) + Vector3.UP
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		middle + Vector3(side.x, 0.0, side.y), middle, 1
	)
	var hit: Dictionary = _player.get_world_3d().direct_space_state.intersect_ray(ray)

	return hit.get("position", middle)


## Quem está no terreiro de dia, e o moleiro.
func _talk() -> void:
	_hub.set_time_of_day(DAY)
	_player.global_position = _town.to_global((_town as Westfold).spot(3.0, 8.0)) + Vector3.UP
	await _wait_until_settled()
	await _pause(6.0)
	print("WALK gente: %d" % _town.find_children("*", "BeatWalker", true, false).size())


func _beasts(species: Creature.Species) -> Array[Creature]:
	var found: Array[Creature] = []

	for node in (_hub.get_node("OpenWorld") as OpenWorld).creatures.get_children():
		if node is Creature and (node as Creature).species == species:
			found.append(node as Creature)

	return found


func _gap_to(beast: Creature) -> float:
	return beast.global_position.distance_to(_player.global_position)


func _way_of(piece: String) -> Array[Vector3]:
	var way: Array[Vector3] = []

	way.assign(
		((_town as Westfold)._plan[piece]["way"] as Array).map(
			func(at: Array) -> Vector3: return Vector3(at[0], at[1], at[2])
		)
	)

	return _in_world(way)


func _on_ground(at: Vector2) -> Vector3:
	return Vector3(at.x, _height(at), at.y)


func _height(at: Vector2) -> float:
	return (_hub.get_node("OpenWorld") as OpenWorld).streamer.terrain.height_at(at.x, at.y)


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout
