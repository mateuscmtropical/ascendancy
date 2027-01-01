class_name ArmorKeepPlan
extends RefCounted
## O que o mundo precisa saber da masmorra das armaduras vivas (KeepPlan, armor_keep.json) antes de
## montá-la (DungeonCatalog, WildsPlace), e o que a luta do chefe precisa. Ela entra girada meia
## volta: a planta é alta ao norte e o terreno do ponto do dono, ao sul. Os retângulos de
## OUTLINE, PAVED e TRODDEN já estão girados, em metros a partir do zero da planta; o resto é da
## planta (KeepDungeon gira o nó).

const TILE: float = KeepPlan.TILE
## O meio da luta e o quanto dali já é perto do trono; a sala inteira é a arena (KeepDungeon.room).
const ARENA_CENTER: Vector3 = Vector3(156.0, 0.0, 322.0)
const ARENA_RADIUS: float = 15.0
const FOG_DOOR_SPOT: Vector3 = Vector3(154.0, 0.0, 284.0)
## Os degraus do estrado (keep_dais): onde começam, o fundo, a altura e o quanto cada um estreita.
const DAIS_FRONT: float = 329.0
const DAIS_TREAD: float = 0.75
const DAIS_RISE: float = 0.24
const DAIS_STEPS: int = 6
const DAIS_HALF: float = 9.0
const DAIS_NARROWING: float = 0.55
const FOOT: float = 1.5
## Raio do capim amassado em volta de uma armadura caída (m).
const BED: float = 1.5
## Cômodos do mapa do dono que o castelo fechado não tem mais do lado de fora (SealedKeep): a escada
## de cerco pulava o muro.
const GONE: Array[String] = ["Siege stair"]
## O portão das treze espadas, na planta girada. O que vem a seguir é do chão diante dele, no espaço
## dele (x para a direita de quem chega, z para fora), como SealedKeep.FRONT.
const GATE: Vector2 = Vector2(0.0, -16.0)
## O caminho que os pés gastaram do portão para fora (WornYard): x, z e metade da largura da terra.
## Largo diante da porta, trilha a 40 m dela, sumido a 80.
const WALKED: Array[Vector3] = [
	Vector3(0.0, 0.0, 7.0),
	Vector3(-0.4, 6.0, 6.8),
	Vector3(0.1, 11.0, 5.6),
	Vector3(0.7, 16.0, 4.2),
	Vector3(-0.4, 23.0, 3.1),
	Vector3(-1.4, 31.0, 2.4),
	Vector3(-0.2, 40.0, 1.9),
	Vector3(1.8, 50.0, 1.6),
	Vector3(0.8, 60.0, 1.3),
	Vector3(-1.6, 70.0, 0.8),
	Vector3(-3.0, 82.0, -2.4),
]
## A torre e o torreão redondos da casa de portão, que a planta não tem: x, z e raio.
const TOWERS: Array[Vector3] = [Vector3(-8.5, 3.4, 5.1), Vector3(6.0, 2.5, 3.2)]
## As armaduras que caíram guardando o portão (KeepYard): [classe, pose de LivingArmorModel, lugar,
## giro]. A relva está amassada embaixo delas.
const FALLEN: Array[Array] = [
	["assassin", "fallen", Vector2(-3.1, 30.2), 205.0],
	["warrior", "felled", Vector2(-4.7, 25.2), 35.0],
	["archer", "fallen", Vector2(4.1, 24.0), -60.0],
	["assassin", "felled", Vector2(-7.4, 16.2), 150.0],
	["mage", "fallen", Vector2(7.5, 17.9), 15.0],
	["warrior", "kneel", Vector2(-7.3, 12.4), 20.0],
	["archer", "felled", Vector2(-11.2, 10.4), 190.0],
	["warrior", "fallen", Vector2(8.8, 11.6), 78.0],
]

# gdlint:ignore = class-variable-name
static var PAVED: Array[Rect2] = _paved([])
## Os que estão de pé no mundo.
# gdlint:ignore = class-variable-name
static var STANDING: Array[Rect2] = _paved(GONE)
# gdlint:ignore = class-variable-name
static var OUTLINE: Rect2 = PAVED.reduce(
	func(all: Rect2, one: Rect2) -> Rect2: return all.merge(one), PAVED[0]
)
# gdlint:ignore = class-variable-name
static var TRODDEN: Array[Rect2] = _trodden()


## A altura do piso da arena no ponto da planta: o chão ou o degrau do estrado.
static func arena_floor(x: float, z: float) -> float:
	var step: int = mini(floori((z - DAIS_FRONT) / DAIS_TREAD), DAIS_STEPS - 1)
	var is_on_it: bool = step >= 0 and absf(x - ARENA_CENTER.x) < DAIS_HALF - DAIS_NARROWING * step

	return DAIS_RISE * (step + 1) if is_on_it else 0.0


## Meia volta em torno do zero da planta.
static func turned(rect: Rect2) -> Rect2:
	return Rect2(-rect.end, rect.size)


## O pátio pisado diante do portão, com o zero da planta em origin.
static func yard(origin: Vector2) -> WornYard:
	var walls: Array[Rect2] = []

	walls.assign(
		STANDING.map(func(rect: Rect2) -> Rect2: return Rect2(rect.position + origin, rect.size))
	)

	return WornYard.make(
		_before_gate(WALKED, origin),
		_before_gate(TOWERS, origin),
		_before_gate(FALLEN.map(_bed_of), origin),
		walls
	)


## Do espaço do portão (x, z, medida) para o mundo.
static func _before_gate(spots: Array, origin: Vector2) -> Array[Vector3]:
	var moved: Array[Vector3] = []
	var gate: Vector2 = origin + GATE

	for at: Vector3 in spots:
		moved.append(Vector3(gate.x + at.y, gate.y - at.x, at.z))

	return moved


## O chão amassado por quem caiu ali.
static func _bed_of(listed: Array) -> Vector3:
	return Vector3(listed[2].x, listed[2].y, BED)


static func _paved(without: Array[String]) -> Array[Rect2]:
	var paved: Array[Rect2] = []

	for room in KeepPlan.read("", without).rooms:
		for part: Rect2i in room["at"]:
			paved.append(turned(Rect2(Vector2(part.position) * TILE, Vector2(part.size) * TILE)))

	return paved


static func _trodden() -> Array[Rect2]:
	var trodden: Array[Rect2] = []

	trodden.assign(PAVED.map(func(rect: Rect2) -> Rect2: return rect.grow(FOOT)))

	return trodden
