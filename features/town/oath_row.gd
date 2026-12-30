class_name OathRow
extends Node3D
## Os cavaleiros de pedra da estrada do Renegado (docs/review/andar1_completo.md, §6.3): os que
## juraram com ele, todos de costas para o castelo, com o nome raspado da peanha; uns sem cabeça,
## uns no chão. O último, longe, é o único que olha para trás. De dia uma velha limpa a peanha de um
## deles. Referência: a chegada ao Castelo Morne em Elden Ring. Números e falas do Claude.

const MODELS: String = "res://art/secrets/%s.gltf"
const PIECES: Array[String] = ["oath_knight", "oath_knight_headless", "oath_knight_fallen"]
const SEEN_TO: float = 420.0
## Onde (x, z), para onde olha (graus) e qual peça: ao lado da estrada, a partir do castelo.
const KNIGHTS: Array[Vector4] = [
	Vector4(-4022.7, 4043.3, -179.1, 0),
	Vector4(-4007.9, 4043.1, -179.1, 1),
	Vector4(-4004.0, 3983.8, 176.0, 2),
	Vector4(-4018.8, 3982.8, 176.0, 0),
	Vector4(-4014.3, 3912.3, 170.9, 0),
	Vector4(-3972.7, 3842.8, 150.1, 2),
	Vector4(-3985.5, 3835.5, 150.1, 0),
	Vector4(-3926.4, 3765.8, 137.8, 0),
	Vector4(-3915.4, 3775.7, 137.8, 1),
	Vector4(-3853.3, 3695.9, 148.2, 0),
	Vector4(-3830.7, 3586.7, 165.6, 0),
	Vector4(-3816.3, 3590.4, 165.6, 2),
	Vector4(-3790.2, 3472.4, 172.2, 0),
	Vector4(-3804.9, 3470.4, 172.2, 1),
	Vector4(-3758.5, 3318.3, -22.3, 0),
]
## O chão limpo em volta de cada um; o caído (sempre para longe da pista) ocupa mais.
const ROOM: Array[float] = [2.6, 2.9, 6.4]
## O que se lê na peanha, por cavaleiro.
const WORDS: Dictionary[int, String] = {
	0: "Fourteen swore. One shut the gate.",
	9: "A name was here.\nSomeone took great care to remove it.",
	14: "He alone looks back.\nHe alone did not swear.",
}
const WORDS_HEIGHT: float = 2.5
const PLINTH_REACH: float = 3.0
## De quem a velha cuida, e onde ela fica (à direita e à frente dele).
const TENDED: int = 9
const MOURNER: Array[Dictionary] = [
	{
		"body": WestfoldFolk.WOMAN,
		"at": Vector2(0.5, 2.05),
		"to": Vector2(0.0, 0.0),
		"idle": &"ual1/Fixing_Kneeling",
	},
]

var ground: Callable
var knights: Array[Node3D] = []
var stones: Dictionary[int, CarvedStone] = {}
var folk: WestfoldFolk


func _init(world_ground: Callable, day_night: DayNightCycle, listener: Node3D) -> void:
	var tended: Vector4 = KNIGHTS[TENDED]

	name = "OathRow"
	ground = world_ground
	position = Vector3(tended.x, float(ground.call(tended.x, tended.y)), tended.y)
	rotation_degrees.y = tended.z

	for index in KNIGHTS.size():
		_stand(index)

	if listener != null:
		folk = WestfoldFolk.new(self, day_night, listener)
		folk.standing = MOURNER
		folk.walks = []
		add_child(folk)


## Ali não nasce árvore nem pedra. Lida pelas threads do mundo: só constantes.
static func is_kept(x: float, z: float, margin: float) -> bool:
	for knight in KNIGHTS:
		var reach: float = ROOM[int(knight.w)] + margin

		if absf(x - knight.x) < reach and absf(z - knight.y) < reach:
			return true

	return false


## Um ponto (à direita, à frente do cavaleiro de quem a velha cuida) neste nó, no chão do mundo.
func spot(right: float, front: float) -> Vector3:
	var flat: Vector3 = transform * Vector3(right, 0.0, front)

	return Vector3(right, float(ground.call(flat.x, flat.z)) - position.y, front)


func _stand(index: int) -> void:
	var place: Vector4 = KNIGHTS[index]
	var knight: Node3D = BuiltPiece.raise(MODELS, PIECES[int(place.w)], true, SEEN_TO)
	var here: Transform3D = Transform3D(
		Basis(Vector3.UP, deg_to_rad(place.z)),
		Vector3(place.x, float(ground.call(place.x, place.y)), place.y)
	)

	knight.transform = transform.affine_inverse() * here
	add_child(knight)
	knights.append(knight)

	if WORDS.has(index):
		var stone: CarvedStone = CarvedStone.new(
			WORDS[index], WORDS_HEIGHT, "Read the plinth", PLINTH_REACH
		)

		stone.position = Vector3(0.0, 0.0, 1.7)
		knight.add_child(stone)
		stones[index] = stone
