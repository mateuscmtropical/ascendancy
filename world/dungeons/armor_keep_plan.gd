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
## A estrada que chega ao portão das treze espadas e ao pé da escada de fora, na planta.
const ROAD: Rect2 = Rect2(-68.0, 23.0, 48.0, 10.0)
const FORECOURT: Rect2 = Rect2(-68.0, 10.0, 66.0, 13.0)
const FOOT: float = 1.5

# gdlint:ignore = class-variable-name
static var PAVED: Array[Rect2] = _paved()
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


static func _paved() -> Array[Rect2]:
	var paved: Array[Rect2] = []

	for room in KeepPlan.read().rooms:
		for part: Rect2i in room["at"]:
			paved.append(turned(Rect2(Vector2(part.position) * TILE, Vector2(part.size) * TILE)))

	return paved


static func _trodden() -> Array[Rect2]:
	var trodden: Array[Rect2] = [turned(ROAD), turned(FORECOURT)]

	trodden.append_array(PAVED.map(func(rect: Rect2) -> Rect2: return rect.grow(FOOT)))

	return trodden
