class_name WolfRhythm
extends Resource
## Ritmo da alcateia. Os golpes mantêm as chaves de dano e o aviso de abertura.
## Os tempos abaixo pertencem ao clipe, antes da variação de velocidade de CreatureArtist.

@export_range(0.0, 1.0, 0.01) var follow_chance: float = 0.75
@export_range(0.06, 0.24, 0.01, "suffix:s") var bite_carry: float = 0.1
@export_range(0.06, 0.24, 0.01, "suffix:s") var sweep_carry: float = 0.12
@export_range(0.0, 0.16, 0.01, "suffix:s") var linked_bite_start: float = 0.08
@export_range(0.0, 0.24, 0.01, "suffix:s") var linked_lunge_start: float = 0.12


func repertoire(source: Dictionary) -> Dictionary:
	var book: Dictionary = source.duplicate()
	var moves: Dictionary = source["moves"].duplicate()

	book["moves"] = moves
	book["go_on"] = follow_chance

	for name: StringName in moves:
		# O salto precisa aterrissar e o recuo já volta ao ataque sem espera.
		if name == &"back_hop" or name == &"pounce":
			continue
		var move: Dictionary = moves[name].duplicate()
		var sweep: bool = name == &"tail_whirl" or name == &"rake"
		move["carry"] = sweep_carry if sweep else bite_carry
		moves[name] = move

	moves[&"throat_bite"]["link"] = linked_bite_start
	moves[&"lunge_bite"]["link"] = linked_lunge_start

	return book
