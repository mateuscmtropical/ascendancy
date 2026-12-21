class_name BossChain
extends RefCounted
## A escolha do próximo golpe do chefe (Boss): o que abre uma corrente, sorteado pelo peso entre os
## que alcançam o herói.


## Um golpe de names (nomes em moves), sorteado pelo peso; last só se for o único.
static func pick(
	names: Array, moves: Dictionary, last: StringName, random: RandomNumberGenerator
) -> StringName:
	var fresh: Array = names.filter(func(move: StringName) -> bool: return move != last)
	var choices: Array = fresh if not fresh.is_empty() else names
	var weights: PackedFloat32Array = PackedFloat32Array()

	if choices.is_empty():
		return &""

	for move: StringName in choices:
		weights.append(moves[move].get("weight", 1.0))

	return choices[random.rand_weighted(weights)]
