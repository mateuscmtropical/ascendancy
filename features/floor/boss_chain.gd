class_name BossChain
extends RefCounted
## A escolha do próximo golpe do chefe (Boss): o que abre uma corrente e o que emenda nela,
## sorteados pelo peso entre os que alcançam o herói, para a mesma corrente não sair duas vezes
## seguidas.

## Chance de seguir na corrente quando algum golpe alcança. Número do Claude, dono não escolheu.
const GO_ON: float = 0.8
## Com o herói mais longe que isto da frente dele (graus), ele está nas costas. Número do Claude.
const BEHIND: float = 100.0


## Com o herói (prey) nas costas do chefe, só os golpes de names que pegam em volta, se
## algum alcança: rodar para trás dele não é lugar seguro (o Cavaleiro do Crisol, a Margit).
static func against(names: Array, moves: Dictionary, boss: Node3D, prey: Node3D) -> Array:
	var to_prey: Vector3 = (prey.global_position - boss.global_position) * Vector3(1.0, 0.0, 1.0)
	var is_behind: bool = boss.global_basis.z.angle_to(to_prey) > deg_to_rad(BEHIND)
	var around: Array = names.filter(
		func(move: StringName) -> bool: return moves[move]["strikes"][0].w >= 360.0
	)

	return around if is_behind and not around.is_empty() else names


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
