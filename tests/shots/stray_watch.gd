extends Node
## Quem nasce no lugar errado: os salões ficam a quilômetros da origem do mundo, e o efeito posto
## com o lugar do mundo como se fosse o de dentro do nó pai some lá longe (foi assim com o virote da
## arqueira e o orbe da maga). A cada nó que entra na cena espera SETTLE passos e imprime "LONGE",
## com o dono e a distância, se ele ficou a mais de FAR de hero. O que fica bem na origem do mundo
## não conta: é fita de rastro, que se desenha com pontos do mundo. keep_halls_film --strays.

const FAR: float = 160.0
const SETTLE: int = 4

var hero: Node3D
## Quantos já passaram por aqui, para se ver que ele olhou.
var seen: int = 0

## [nó, em que passo entrou].
var _new: Array[Array] = []
var _told: Dictionary[String, bool] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_note)


func _physics_process(_delta: float) -> void:
	while not _new.is_empty() and Engine.get_physics_frames() - int(_new[0][1]) >= SETTLE:
		var born: Variant = _new.pop_front()[0]

		if is_instance_valid(born) and born.is_inside_tree():
			_judge(born)


func _exit_tree() -> void:
	print("LONGE: %d nós olhados, %d fora do lugar" % [seen, _told.size()])


func _note(node: Node) -> void:
	if node is Node3D:
		_new.append([node, Engine.get_physics_frames()])


func _judge(born: Node3D) -> void:
	var away: float = born.global_position.distance_to(hero.global_position)
	var maker: String = _maker_of(born)

	seen += 1

	if away < FAR or born.global_position.is_zero_approx() or _told.has(maker):
		return

	_told[maker] = true
	print("LONGE %s a %.0f m: %s, em %s" % [born.get_class(), away, maker, born.get_path()])


## O script dele ou de quem o pôs ali.
static func _maker_of(born: Node) -> String:
	while born != null and born.get_script() == null:
		born = born.get_parent()

	return "ninguém" if born == null else (born.get_script() as Script).resource_path
