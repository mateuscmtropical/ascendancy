class_name NobleHalls
extends RefCounted
## O que dá a cada salão da masmorra fechada o tema dele, por cima da pedra (HallsPlan) e do que já
## estava lá (HallsDressing), em metros da planta. Dono (02/01): "acho que pode melhorar todas as
## salas, curti aquela imagem" (a folha do museu). A entrada é onde o senhor do castelo recebia; os
## juramentos, a capela da ordem, com um assento, um escudo e um estandarte para cada um dos
## catorze, e o do último arrancado; a cripta, o cemitério deles, com o lugar dele vazio na parede;
## as estrelas, um observatório com o relógio parado; o trono, uma corte de ouro. Os temas e as
## peças são escolha do Claude; cada kit está em tools_src/build_dungeon_kit_<nome>.py.

const KITS: Array[String] = [
	"res://art/dungeons/welcome_kit.glb",
	"res://art/dungeons/oaths_kit.glb",
	"res://art/dungeons/graves_kit.glb",
	"res://art/dungeons/stars_kit.glb",
	"res://art/dungeons/court_kit.glb",
]
## Peça da planta -> a que este cômodo tem no lugar dela. O corredor já tem o piso do salão a que
## leva.
const INSTEAD: Dictionary[String, Dictionary] = {
	"Threshold": WELCOME_FLOOR,
	"Grate passage": WELCOME_FLOOR,
	"Sworn stair": OATHS_FLOOR,
	"Hall of oaths": OATHS_FLOOR,
	"Crypt stair": GRAVES_FLOOR,
	"Crypt": GRAVES_FLOOR,
	"Low way": GRAVES_FLOOR,
	"Long gallery": GALLERY_FLOOR,
	"Star stair": STARS_FLOOR,
	"Star chamber": STARS_FLOOR,
	"King's way": COURT_FLOOR,
	"Throne hall": COURT_FLOOR,
}
const WELCOME_FLOOR: Dictionary = {
	"keep_floor_a": "welcome_floor",
	"keep_floor_b": "welcome_floor",
	"keep_floor_c": "welcome_floor"
}
const OATHS_FLOOR: Dictionary = {
	"keep_floor_a": "oaths_floor", "keep_floor_b": "oaths_floor", "keep_floor_c": "oaths_floor"
}
const GRAVES_FLOOR: Dictionary = {
	"keep_floor_a": "graves_floor_a",
	"keep_floor_b": "graves_floor_b",
	"keep_floor_c": "graves_floor_c"
}
const GALLERY_FLOOR: Dictionary = {
	"keep_floor_a": "gallery_floor",
	"keep_floor_b": "gallery_floor",
	"keep_floor_c": "gallery_floor"
}
const STARS_FLOOR: Dictionary = {
	"keep_floor_a": "stars_floor",
	"keep_floor_b": "stars_floor",
	"keep_floor_c": "stars_floor",
	"halls_vault_32": "stars_vault",
}
const COURT_FLOOR: Dictionary = {
	"keep_floor_a": "court_floor",
	"keep_floor_b": "court_floor",
	"keep_floor_c": "court_floor",
	"halls_vault_32": "court_vault",
}
## [peça, lugar, giro, tamanho], por cômodo, como HallsDressing.PROPS.
const PROPS: Dictionary[String, Array] = {
	"Threshold":
	[
		["welcome_north", Vector3(0.0, 3.2, 0.0), 0.0, 1.0],
		["welcome_west", Vector3(-8.0, 3.2, 8.0), 90.0, 1.0],
		["welcome_east", Vector3(8.0, 3.2, 8.0), -90.0, 1.0],
		["welcome_boar", Vector3(5.6, 7.3, 15.98), 180.0, 1.0],
		["welcome_wolf", Vector3(-5.6, 7.3, 15.98), 180.0, 1.0],
		["oaths_star", Vector3(0.0, 3.2, 5.4), 90.0, 0.5],
	],
	"Hall of oaths":
	[
		["oaths_north", Vector3(44.0, 0.0, 0.0), 0.0, 1.0],
		["oaths_south", Vector3(44.0, 0.0, 24.0), 180.0, 1.0],
		["oaths_altar", Vector3(64.0, 0.0, 12.0), -90.0, 1.0],
		["oaths_star", Vector3(47.2, 0.0, 12.0), 0.0, 1.0],
		["oaths_lectern", Vector3(55.8, 0.0, 15.0), -90.0, 1.0],
	],
	"Crypt":
	[
		["graves_west", Vector3(48.0, -3.2, 60.0), 90.0, 1.0],
		["graves_east", Vector3(72.0, -3.2, 60.0), -90.0, 1.0],
		["graves_south", Vector3(60.0, -3.2, 80.0), 180.0, 1.0],
		["graves_bearer", Vector3(57.9, -3.2, 73.5), 90.0, 1.0],
		["graves_bearer", Vector3(57.9, -3.2, 75.3), 90.0, 1.0],
		["graves_bearer", Vector3(62.1, -3.2, 73.5), -90.0, 1.0],
		["graves_bearer", Vector3(62.1, -3.2, 75.3), -90.0, 1.0],
	],
	"Star chamber":
	[
		["stars_dial", Vector3(76.0, 3.2, -20.0), 0.0, 1.0],
		["stars_armillary", Vector3(76.0, 3.22, -20.0), 20.0, 1.25],
		["stars_orrery", Vector3(76.0, 14.0, -20.0), 0.0, 1.0],
		["stars_north", Vector3(76.0, 3.2, -36.0), 0.0, 1.0],
		["stars_south", Vector3(76.0, 3.2, -4.0), 180.0, 1.0],
		["stars_east", Vector3(96.0, 3.2, -20.0), -90.0, 1.0],
		["stars_west", Vector3(56.0, 3.2, -20.0), 90.0, 1.0],
	],
	"Throne hall":
	[
		["court_north", Vector3(16.0, 3.2, -36.0), 0.0, 1.0],
		["court_south", Vector3(16.0, 3.2, -4.0), 180.0, 1.0],
		["court_west", Vector3(-12.0, 3.2, -20.0), 90.0, 1.0],
		["court_east", Vector3(44.0, 3.2, -20.0), -90.0, 1.0],
	],
}
## As lanternas da cripta, uma para cada um dos catorze; a dele nunca se acendeu. Lugar do gancho.
const LAMP_ROOM: String = "Crypt"
const LAMPS: Array[Vector3] = [
	Vector3(55.0, 9.4, 46.0),
	Vector3(65.0, 9.4, 46.0),
	Vector3(55.0, 9.4, 50.6),
	Vector3(65.0, 9.4, 50.6),
	Vector3(55.0, 9.4, 55.2),
	Vector3(65.0, 9.4, 55.2),
	Vector3(55.0, 9.4, 59.8),
	Vector3(65.0, 9.4, 59.8),
	Vector3(55.0, 9.4, 64.4),
	Vector3(65.0, 9.4, 64.4),
	Vector3(55.0, 9.4, 69.0),
	Vector3(65.0, 9.4, 69.0),
	Vector3(55.0, 9.4, 73.6),
	Vector3(65.0, 9.4, 73.6),
]
## Começos de nome de peças que não fazem sombra (HallRoom.NO_SHADOW): os pisos, as abóbadas, os
## panos, o que pende acima de toda luz e o que está encostado na parede.
const NO_SHADOW: Array[String] = [
	"welcome_",
	"oaths_floor",
	"oaths_star",
	"oaths_north",
	"oaths_south",
	"oaths_altar",
	"graves_floor",
	"graves_west",
	"graves_east",
	"graves_south",
	"graves_lamp",
	"stars_floor",
	"stars_dial",
	"stars_vault",
	"stars_orrery",
	"stars_north",
	"stars_south",
	"stars_east",
	"stars_west",
	"court_",
]


## A peça da planta [peça, lugar], já trocada pela deste cômodo.
static func dressed(piece: Array, title: String) -> Array:
	return [INSTEAD.get(title, {}).get(piece[0], piece[0]), piece[1]]


## O que este cômodo tem de seu: [peça, lugar, giro, tamanho].
static func props_of(title: String) -> Array:
	var found: Array = PROPS.get(title, []).duplicate()

	if title == LAMP_ROOM:
		for index in LAMPS.size():
			var is_his: bool = index == LAMPS.size() - 1

			found.append(
				["graves_lamp_dead" if is_his else "graves_lamp", LAMPS[index], index * 23.0, 1.0]
			)

	return found
