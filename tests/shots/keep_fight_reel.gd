extends "res://tests/shots/place_bench.gd"
## As armaduras vivas em movimento, no jogo de verdade, para gravar (Movie Maker): o assassino dando
## a volta até as costas, o arqueiro atirando, a maga curando a companheira e o cavaleiro levantando
## do trono. O herói não morre nem revida. Cada tomada imprime "CUES nome primeiro_quadro
## último_quadro", para cortar o carregamento fora. [--takes=nome,...] só essas.

const HURT_SHARE: float = 0.6
const CAMERA_EASE: float = 4.0
const FOV: float = 55.0
## Pontos em metros da planta: onde o herói fica, para onde olha, de onde se filma. role: a classe
## que se filma, a mais perto dali; with: a outra, que divide o quadro com ela; close: filma só a
## que se filma, a mais perto dali; with: a outra, que divide o quadro com ela; close: filma só
## a primeira, desta distância dela; wait: onde o herói espera o mundo carregar, para nada
## começar sem a câmera.
	"assassino":
	{
		"hero": Vector3(139, 25.6, 60),
		"facing": Vector3.RIGHT,
		"camera": Vector3(136, 29.2, 67),
		"role": "assassin",
		"seconds": 10.0,
	},
	"arqueiro":
	{
		"hero": Vector3(204, 3.2, 250),
		"facing": Vector3.BACK,
		"camera": Vector3(206.4, 5.6, 244),
		"role": "archer",
		"seconds": 8.0,
	},
	"mago":
	{
		"hero": Vector3(204, 3.2, 248),
		"facing": Vector3.BACK,
		"camera": Vector3(206.8, 6.0, 246),
		"close": Vector3(1.8, 0.7, -4.5),
		"role": "mage",
		"with": "warrior",
		"seconds": 9.0,
	},
	"cavaleiro":
	{
		"wait": Vector3(156, 0, 286),
		"hero": Vector3(156, 0, 314),
		"facing": Vector3.BACK,
		"camera": Vector3(151.0, 1.9, 326),
		"role": "",
		"seconds": 11.0,
	},
}

var _lens: Camera3D = Camera3D.new()
var _aim_at: Vector3
var _filmed: Array[Node3D] = []


func _run_route() -> void:
	var chosen: PackedStringArray = _arguments.get("--takes", "").split(",", false)

	(_player.find_children("*", "Vitals", true, false)[0] as Vitals).god_mode = true
	_lens.fov = FOV
	add_child(_lens)

	for layer: CanvasLayer in _hub.find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	for take in TAKES:
		if chosen.is_empty() or take in chosen:
			await _film(take, TAKES[take])


func _film(take: String, info: Dictionary) -> void:
	var keep: Node3D = _keep()
	var facing: Vector3 = keep.global_basis * info["facing"]
	var first: int

	_player.is_input_enabled = false
	await _stand(keep.to_global(info.get("wait", info["hero"])))
	_player.global_position = keep.to_global(info["hero"])
	_filmed = _cast_of(info)
	_player.get_node("CharacterModel").global_rotation.y = atan2(facing.x, facing.z)
	_lens.global_position = keep.to_global(info["camera"])
	_aim_at = _middle()
	_lens.look_at(_aim_at)
	_lens.make_current()
	_player.set_physics_process(true)
	print("SHOT %s elenco=%s" % [take, _filmed.map(_describe)])

	if info.has("with"):
		_hurt(_filmed[1])

	if info.has("close"):
		_filmed = [_filmed[0]]
		_lens.global_position = _filmed[0].global_position + keep.global_basis * info["close"]

	first = Engine.get_process_frames()
	await get_tree().create_timer(info["seconds"]).timeout
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])
	_filmed = []


## Quem o quadro acompanha: a armadura da classe, e a outra ou o herói; no trono, o chefe e o herói.
func _cast_of(info: Dictionary) -> Array[Node3D]:
	var cast: Array[Node3D] = []

	if info["role"] == "":
		cast.append((_keep().get_node("BossFight") as BossFight).boss)
		cast.append(_player)

		return cast

	cast.append(_nearest(info["role"]))
	cast.append(_nearest(info["with"]) if info.has("with") else _player)

	return cast


func _nearest(role: String) -> Creature:
	var near: Array = _hub.find_children("*", "Creature", true, false).filter(
		func(creature: Creature) -> bool:
			return creature.tactics != null and creature.tactics.role == role
	)

	near.sort_custom(
		func(one: Creature, other: Creature) -> bool:
			return _away(one.global_position) < _away(other.global_position)
	)

	return near[0]


func _away(spot: Vector3) -> float:
	return spot.distance_squared_to(_player.global_position)


func _hurt(creature: Creature) -> void:
	creature.vitals.take_damage(creature.vitals.maximum(Vitals.Pool.HEALTH) * HURT_SHARE)
	creature._alert_group()


func _describe(actor: Node3D) -> String:
	return "%s %s" % [actor.name, _keep().to_local(actor.global_position).snappedf(0.1)]


func _middle() -> Vector3:
	var alive: Array = _filmed.filter(is_instance_valid)
	var sum: Vector3 = alive.reduce(
		func(total: Vector3, actor: Node3D) -> Vector3: return total + actor.global_position,
		Vector3.ZERO
	)

	return sum / maxi(alive.size(), 1) + Vector3.UP * EYES


func _process(delta: float) -> void:
	if _filmed.is_empty():
		return

	_aim_at = _aim_at.lerp(_middle(), minf(CAMERA_EASE * delta, 1.0))
	_lens.look_at(_aim_at)
