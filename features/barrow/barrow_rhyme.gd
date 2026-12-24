class_name BarrowRhyme
extends Node3D
## O segredo das quatro paradas (docs/review/andar1_completo.md, §6.1): ao pé de cada placa há uma
## pedra com um pedaço de rima. Lidas na ordem da volta, dizem quando a Old Barrow dorme de verdade;
## daí em diante, deitada numa parada de noite, ela deixa abrir a porta de pedra do casco
## (BarrowDoor). A rima sabida fica no arquivo do progresso. Números do Claude.

signal learnt

const SECTION: String = "old_barrow"
const KEY: String = "rhyme"
const STONE: String = "res://art/secrets/%s.gltf"
const SEEN_TO: float = 140.0
## Do poste da parada: ao lado dele, do lado da estrada.
const BESIDE: Vector3 = Vector3(-1.7, 0.0, 0.5)
## Mais alta que o capim em volta.
const SIZE: float = 1.35
const HEIGHT: float = 2.1
const LINES: Array[String] = [
	"Round she goes and never tires,\nor so the halt-men say.",
	"She naps at noon, she naps at dusk,\nand that is only play.",
	"But when the moon lies on the lake\nand every road is still,",
	"she sleeps for true. Go knock behind,\nand she will let you in.",
]

var stones: Array[CarvedStone] = []
var is_learnt: bool = false

var _read: int = 0


func _init() -> void:
	name = "Rhyme"
	is_learnt = was_learnt()


## Põe a pedra da parada halt ao lado do poste dela.
func add_to(stop: Node3D, halt: int) -> void:
	var stone: CarvedStone = CarvedStone.new(LINES[halt], HEIGHT)
	var slab: Node3D = BuiltPiece.raise(STONE, "rhyme_stone", false, SEEN_TO)

	stone.name = "Rhyme"
	stone.position = BESIDE
	slab.scale = Vector3.ONE * SIZE
	stone.add_child(slab)
	stone.read.connect(_on_read.bind(halt))
	stop.add_child(stone)
	stones.append(stone)


static func was_learnt() -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, KEY, false)


## Quantos pedaços já foram lidos na ordem.
func read_so_far() -> int:
	return _read


## Fora da ordem, a rima recomeça do que foi lido.
func _on_read(halt: int) -> void:
	if is_learnt:
		return

	_read = _read + 1 if halt == _read else (1 if halt == 0 else 0)

	if _read < LINES.size():
		return

	is_learnt = true
	_keep()
	learnt.emit()


func _keep() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, KEY, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the rhyme to %s" % BossLedger.path)
