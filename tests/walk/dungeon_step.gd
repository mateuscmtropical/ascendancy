extends "res://tests/walk/dungeon_visitor.gd"
## A masmorra jogada passo a passo por quem não joga em tempo real (um modelo de linguagem): o jogo
## fica pausado; a cada pedido ele anda um pouco, para, tira a foto da tela e escreve em texto curto
## o que o herói percebe. Fala por arquivos numa pasta (--room=): lê acao.txt, apaga-o, e grava
## tela.jpg e estado.txt (este por último). diario.jsonl guarda, só para quem confere, por onde ele
## andou e quanto do caminho fez. Rodar com --fixed-fps 30 e --bosses=<um chefe>.
## Uma ação por linha ou separadas por ";": andar|correr|tras|esquerda|direita <segundos>;
## virar <graus, + é direita>; olhar <graus, + é para cima>; pular; pular_correndo; golpe [vezes];
## defender <segundos>; esquiva; usar; pocao; esperar <segundos>; fim.

const DOES: Dictionary[String, Array] = {
	"andar": [&"move_forward"],
	"correr": [&"move_forward", &"sprint"],
	"tras": [&"move_back"],
	"esquerda": [&"move_left"],
	"direita": [&"move_right"],
	"defender": [&"attack_kick"],
	"esperar": [],
}
const LONGEST: float = 6.0
const BLOW_SECONDS: float = 0.55
const EYES: float = 1.1
const FEELS: float = 12.0
const SEES: float = 30.0
const DROP: float = 3.0
const COMPASS: Array[String] = ["N", "NE", "L", "SE", "S", "SO", "O", "NO"]
const SIDES: Dictionary[String, float] = {
	"frente": 0.0, "direita": 90.0, "trás": 180.0, "esquerda": 270.0
}
const SWORD: StringName = &"espada_longa"
const HEALS: float = 0.5
const DRINKS: int = 5

var _place: Dungeon
var _way: Array[Vector3] = []
var _room: String
var _turns: int = 0
var _drinks: int = DRINKS
var _news: PackedStringArray = []
var _is_done: bool = false
var _furthest: float = 0.0


func _visit(dungeon: Dungeon) -> void:
	var start: Vector3

	_place = dungeon
	_room = _arguments["--room"]
	process_mode = Node.PROCESS_MODE_ALWAYS
	_wilds.process_mode = Node.PROCESS_MODE_PAUSABLE
	_way = await _way_into(dungeon)
	start = _way[0] + _outward(_way) * OUTSIDE

	if dungeon is KeepDungeon:
		start = _way[0]
	else:
		start.y = _wilds.streamer.terrain.height_at(start.x, start.z)

	_arm_hero()
	_combat.hurt.connect(
		func(damage: float, _from: Vector3) -> void: _news.append("levou %d de dano" % damage)
	)
	await _stand_at(start)
	_camera().look_toward(_way[0] + Vector3.UP * 1.6)
	(dungeon.get_node(^"BossFight") as BossFight).won.connect(_on_won)
	await _show("começo")

	while not _is_done:
		await _answer(_wait_for_words())


func _on_won() -> void:
	_news.append("o chefe caiu")


func _arm_hero() -> void:
	var level: int = BossCatalog.of(_place.boss_id)["level"]
	var bag: Inventory = _player.get_node(^"Inventory")

	_combat.set_level(level)
	bag.add_item(SWORD, 1)
	bag.equip(SWORD)
	_combat.vitals.refill()


## Pausado, espera o pedido sem gastar a placa.
func _wait_for_words() -> String:
	var path: String = _room.path_join("acao.txt")
	var words: String

	while not FileAccess.file_exists(path):
		OS.delay_msec(120)

	words = FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(path)

	return words


func _answer(words: String) -> void:
	var before: Vector3 = _player.global_position

	get_tree().paused = false

	for line in words.replace(";", "\n").split("\n", false):
		await _do(line.strip_edges().split(" ", false))

	get_tree().paused = true
	_news.append("andou %.1f m" % before.distance_to(_player.global_position))

	if before.y - _player.global_position.y > DROP:
		_news.append("desceu %.1f m" % (before.y - _player.global_position.y))

	await _show(words.strip_edges())


func _do(parts: PackedStringArray) -> void:
	var amount: float

	if parts.is_empty():
		return

	amount = parts[1].to_float() if parts.size() > 1 else 1.0

	if DOES.has(parts[0]):
		await _hold(DOES[parts[0]], clampf(amount, 0.1, LONGEST))

		return

	match parts[0]:
		"virar":
			_camera().global_rotation.y -= deg_to_rad(amount)
			await _hold([], 0.1)
		"olhar":
			_camera().rotate_by_mouse(
				Vector2(0.0, -deg_to_rad(amount) / PlayerCamera.MOUSE_SENSITIVITY)
			)
			await _hold([], 0.1)
		"pular":
			await _leap([])
		"pular_correndo":
			await _leap([&"move_forward", &"sprint"])
		"golpe":
			for _blow in clampi(roundi(amount), 1, 6):
				_tap(&"attack_punch")
				await _hold([], BLOW_SECONDS)
		"esquiva":
			_tap(&"dodge")
			await _hold([], 0.6)
		"usar":
			_tap(&"interact")
			await _hold([], 0.8)
		"pocao":
			_drink()
			await _hold([], 0.5)
		"fim":
			_is_done = true
		_:
			_news.append("não entendi: %s" % " ".join(parts))


func _drink() -> void:
	if _drinks == 0:
		_news.append("sem poções")

		return

	_drinks -= 1
	_combat.vitals.restore(Vitals.Pool.HEALTH, _combat.vitals.maximum(Vitals.Pool.HEALTH) * HEALS)


func _hold(actions: Array, seconds: float) -> void:
	var until: float = _seconds() + seconds

	for action: StringName in actions:
		Input.action_press(action)

	while _seconds() < until:
		await get_tree().physics_frame

	for action: StringName in actions:
		Input.action_release(action)


func _leap(actions: Array) -> void:
	for action: StringName in actions:
		Input.action_press(action)

	await _hold([], 0.25)
	# O toque duplo é o voo do dono: aqui dois pulos seguidos são dois pulos.
	_player._last_jump_press_seconds = -1.0
	_tap(&"jump")
	await _hold([], 0.75)

	for action: StringName in actions:
		Input.action_release(action)


func _show(asked: String) -> void:
	var text: String

	get_tree().paused = true
	_turns += 1

	# A foto é do quadro parado.
	for _frame in 3:
		await RenderingServer.frame_post_draw

	get_viewport().get_texture().get_image().save_jpg(_room.path_join("tela.jpg"), 0.85)
	text = _state()
	_keep_diary(asked)
	_news.clear()
	_write(_room.path_join("estado.txt.novo"), text)
	DirAccess.rename_absolute(_room.path_join("estado.txt.novo"), _room.path_join("estado.txt"))


## O que o herói percebe, sem contar o caminho.
func _state() -> String:
	var lines: PackedStringArray = ["passo: %d" % _turns]
	var vitals: Vitals = _combat.vitals

	(
		lines
		. append(
			(
				"vida %d%%, fôlego %d%%, poções %d"
				% [
					roundi(vitals.share(Vitals.Pool.HEALTH) * 100.0),
					roundi(vitals.share(Vitals.Pool.STAMINA) * 100.0),
					_drinks,
				]
			)
		)
	)
	lines.append("olhando para %s" % COMPASS[posmod(roundi(_heading() / 45.0), 8)])
	lines.append("parede ou objeto a: %s" % _walls())
	lines.append("bichos à vista: %s" % _foes())
	lines.append("aviso na tela: %s" % _prompts())
	lines.append("chão à frente: %s" % _ground_ahead())
	lines.append("aconteceu: %s" % (", ".join(_news) if not _news.is_empty() else "nada"))

	return "\n".join(lines) + "\n"


## Rumo do olhar em graus: 0 é o norte, 90 o leste.
func _heading() -> float:
	return fposmod(-rad_to_deg(_camera().global_rotation.y), 360.0)


func _ahead(turn: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, _camera().global_rotation.y - deg_to_rad(turn))


func _walls() -> String:
	var found: PackedStringArray = []

	for side in SIDES:
		var away: float = _ray(
			_player.global_position + Vector3.UP * EYES, _ahead(SIDES[side]) * FEELS
		)

		found.append("%s %s" % [side, "%.1f m" % away if away < FEELS else "livre (%d m+)" % FEELS])

	return ", ".join(found)


func _ground_ahead() -> String:
	var foot: Vector3 = _player.global_position + _ahead(0.0) * 1.8
	var deep: float = _ray(foot + Vector3.UP * EYES, Vector3.DOWN * 20.0) - EYES

	if deep > DROP:
		return "buraco (%s)" % ("%.0f m" % deep if deep < 18.0 else "sem fundo à vista")

	return "desce %.1f m" % deep if deep > 0.5 else "firme"


func _ray(from: Vector3, way: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + way, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)

	return way.length() if hit.is_empty() else from.distance_to(hit["position"])


func _foes() -> String:
	var found: PackedStringArray = []
	var boss: Boss = (_place.get_node(^"BossFight") as BossFight).boss

	for node in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var foe: Creature = node as Creature

		if foe != null and _is_seen(foe):
			(
				found
				. append(
					(
						"%s a %d m (%s)%s"
						% [
							Creature.Species.keys()[foe.species].to_lower(),
							roundi(foe.global_position.distance_to(_player.global_position)),
							_side_of(foe.global_position),
							" atacando" if foe.mood() == Creature.Mood.HUNT else "",
						]
					)
				)
			)

	if boss != null and _is_seen(boss):
		(
			found
			. append(
				(
					"CHEFE a %d m (%s), vida %d%%"
					% [
						roundi(boss.global_position.distance_to(_player.global_position)),
						_side_of(boss.global_position),
						roundi(boss.vitals.share(Vitals.Pool.HEALTH) * 100.0),
					]
				)
			)
		)

	return ", ".join(found) if not found.is_empty() else "nenhum"


func _is_seen(foe: Node3D) -> bool:
	var from: Vector3 = _player.global_position + Vector3.UP * EYES
	var way: Vector3 = foe.global_position + Vector3.UP * EYES - from

	return way.length() < SEES and _ray(from, way) >= way.length() - 0.8


func _side_of(spot: Vector3) -> String:
	var away: Vector3 = spot - _player.global_position
	var turn: float = wrapf(rad_to_deg(atan2(away.x, -away.z)) - _heading(), -180.0, 180.0)

	if absf(turn) < 12.0:
		return "em frente"

	return "%d° à %s" % [absi(roundi(turn)), "direita" if turn > 0.0 else "esquerda"]


func _prompts() -> String:
	var found: PackedStringArray = []

	for label: Label3D in _wilds.find_children("*", "Label3D", true, false):
		if (
			label.is_visible_in_tree()
			and label.global_position.distance_to(_player.global_position) < 5.0
		):
			found.append(label.text)

	return ", ".join(found) if not found.is_empty() else "nenhum"


func _keep_diary(asked: String) -> void:
	var path: String = _room.path_join("diario.jsonl")
	var share: float = _share_done()
	var file: FileAccess

	_furthest = maxf(_furthest, share)
	file = FileAccess.open(
		path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE
	)
	file.seek_end()
	(
		file
		. store_line(
			(
				JSON
				. stringify(
					{
						"turn": _turns,
						"asked": asked,
						"spot": _place.to_local(_player.global_position).snappedf(0.1),
						"share": snappedf(share, 0.01),
						"furthest": snappedf(_furthest, 0.01),
						"life": snappedf(_combat.vitals.share(Vitals.Pool.HEALTH), 0.01),
						"news": ", ".join(_news),
					}
				)
			)
		)
	)
	file.close()


## Que parte do caminho até o chefe fica atrás do ponto dele mais perto do herói.
func _share_done() -> float:
	var best: int = 0

	for index in _way.size():
		var here: float = _way[index].distance_squared_to(_player.global_position)

		if here < _way[best].distance_squared_to(_player.global_position):
			best = index

	return float(best) / maxf(_way.size() - 1, 1.0)


static func _write(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)

	file.store_string(text)
	file.close()
