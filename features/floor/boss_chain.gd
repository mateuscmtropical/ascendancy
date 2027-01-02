class_name BossChain
extends RefCounted
## A escolha do próximo golpe do chefe (Boss): o que abre uma corrente e o que emenda nela,
## sorteados pelo peso entre os que alcançam o herói, para a mesma corrente não sair duas vezes
## seguidas.

## Chance de seguir na corrente quando algum golpe alcança. Número do Claude, dono não escolheu.
const GO_ON: float = 0.8
## Com o herói mais longe que isto da frente dele (graus), ele está nas costas. Número do Claude.
const BEHIND: float = 100.0
## Quanto pesa a mais o golpe que responde ao herói: breaks contra o escudo erguido, chases contra
## quem rola. Número do Claude.
const ANSWER: float = 2.5


## Com o herói (prey) nas costas do chefe, só os golpes de names que pegam em volta, se
## algum alcança: rodar para trás dele não é lugar seguro (o Cavaleiro do Crisol, a Margit).
static func against(names: Array, moves: Dictionary, boss: Node3D, prey: Node3D) -> Array:
	var to_prey: Vector3 = (prey.global_position - boss.global_position) * Vector3(1.0, 0.0, 1.0)
	var is_behind: bool = boss.global_basis.z.angle_to(to_prey) > deg_to_rad(BEHIND)
	var around: Array = names.filter(
		func(move: StringName) -> bool: return moves[move]["strikes"][0].w >= 360.0
	)

	return around if is_behind and not around.is_empty() else names


## O golpe que abriu a corrente em que last saiu, quando um leva sempre ao outro (leads): é esse
## que não sai de novo logo depois dela.
static func opener(last: StringName, moves: Dictionary) -> StringName:
	for move: StringName in moves:
		if last != &"" and moves[move].get("leads", &"") == last:
			return opener(move, moves)

	return last


## Um golpe de names (nomes em moves), sorteado pelo peso; last só se for o único.
static func pick(
	names: Array,
	moves: Dictionary,
	last: StringName,
	random: RandomNumberGenerator,
	prey: Node3D = null
) -> StringName:
	var fresh: Array = names.filter(func(move: StringName) -> bool: return move != last)
	var choices: Array = fresh if not fresh.is_empty() else names
	var weights: PackedFloat32Array = PackedFloat32Array()

	if choices.is_empty():
		return &""

	for move: StringName in choices:
		weights.append(moves[move].get("weight", 1.0) * answer(moves[move], prey))

	return choices[random.rand_weighted(weights)]


## O golpe que emenda no de agora (then, no BossCatalog), entre os que alcançam o herói; vazio, a
## corrente acaba. O que emendou aqui da última vez só sai de novo se for o único. Um golpe que
## leva a outro (leads) leva sempre, esteja o herói onde estiver.
static func next(boss: Boss) -> StringName:
	if boss._move.has("leads"):
		return boss._move["leads"]

	var options: Array = boss._move.get("then", {}).get(boss.phase, [])
	var rage: Dictionary = BossCatalog.rage_of(boss.boss_id, boss.phase)
	var longest: int = boss._info.get("chain", {}).get(boss.phase, 1)
	var last: StringName = boss._links.get(boss._last_move, &"")

	if options.is_empty() or boss._chain >= longest:
		return &""

	if boss._random.randf() > rage.get("go_on", boss._info.get("go_on", GO_ON)):
		return &""

	return pick(
		options.filter(boss._in_reach(boss._distance_to_prey()).has),
		boss._info["moves"],
		last,
		boss._random,
		boss.prey
	)


## Quanto o golpe move responde ao que o herói está fazendo agora (1, nada).
static func answer(move: Dictionary, prey: Node3D) -> float:
	var combat: PlayerCombat = (
		prey.get_node_or_null(^"PlayerCombat") as PlayerCombat if prey != null else null
	)

	if combat == null:
		return 1.0

	if combat.fighter.is_blocking() and move.get("breaks", false):
		return ANSWER

	return ANSWER if combat.dodge.is_rolling() and move.get("chases", false) else 1.0
