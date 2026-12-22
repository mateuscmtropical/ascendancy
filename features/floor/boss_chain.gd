class_name BossChain
extends RefCounted
## A escolha do próximo golpe do chefe (Boss): o que abre uma corrente e o que emenda nela,
## sorteados pelo peso entre os que alcançam o herói, para a mesma corrente não sair duas vezes
## seguidas.

## Chance de seguir na corrente quando algum golpe alcança. Número do Claude, dono não escolheu.
const GO_ON: float = 0.8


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


## O golpe que emenda, entre options, com names os que alcançam o herói agora; vazio, a corrente
## acaba. last é o que emendou aqui da última vez; go_on, a chance de seguir.
static func follow(
	options: Array,
	names: Array,
	moves: Dictionary,
	last: StringName,
	random: RandomNumberGenerator,
	go_on: float = GO_ON
) -> StringName:
	if options.is_empty() or random.randf() > go_on:
		return &""

	return pick(options.filter(names.has), moves, last, random)
