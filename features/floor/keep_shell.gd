class_name KeepShell
extends DungeonKeep
## O castelo das armaduras vivas visto do mundo quando ninguém entra por ele (SealedKeep): os muros
## e os telhados do mapa do dono, com os sólidos deles e um desenho por peça. Piso, objeto, estátua,
## baú, água e luz ficam de fora: são o que só se via lá dentro. Do portão antigo (oath_gate) fica
## só o sólido: as folhas e as espadas de hoje são da SealedKeep.

const OUTER: Array[String] = [
	"curtain_stub",
	"keep_bartizan",
	"keep_door",
	"keep_footing",
	"keep_gable",
	"keep_hoarding",
	"keep_parapet",
	"keep_slate",
	"keep_standard",
	"keep_timber",
	"keep_wall",
	"oath_headframe",
]


## without: os cômodos que somem, com o muro fechado no lugar (KeepPlan.read).
static func raise(without: Array[String]) -> KeepShell:
	var shell: KeepShell = KeepShell.new()

	shell.name = "KeepShell"
	shell.plan = KeepPlan.read("", without)
	shell._kit = DungeonKit.of_all(KITS)
	shell._build()

	return shell


func _build() -> void:
	var rooms: KeepRooms = KeepRooms.new(plan)
	var cold_pieces: Dictionary[String, Mesh] = {}

	plan.rooms.map(_raise_room.bind(rooms))
	plan.data["dressing"].map(_dress)

	for letter in _pieces_by_region:
		_pieces_by_region[letter] = _pieces_by_region[letter].filter(
			func(piece: Array) -> bool: return _is_among(piece[0], OUTER)
		)
		_show_region(letter, cold_pieces)
