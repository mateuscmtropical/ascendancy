class_name ArtChoice
extends RefCounted
## Qual golpe do repertório o bicho de luta dá agora (CreatureArtist): o que alcança o herói a esta
## distância, pelo peso, pelo que ele está fazendo e pelo que o bicho já fez, nunca o mesmo duas
## vezes seguidas. Números do Claude.

## Quanto o golpe que responde ao herói pesa a mais na escolha.
const ANSWER: float = 3.0
## O herói mais longe que isto (graus) da frente dele está nas costas.
const BEHIND: float = 100.0
## O golpe repetido perde a graça: cada vez que saiu entre os últimos LATELY, pesa isto a menos. Sem
## isso a sorte abria seis das nove cadeias da assassina com o mesmo salto.
const STALE: float = 0.3
const LATELY: int = 6


## Um de names; is_leaping deixa os que fecham distância de longe entrarem. Vazio, nenhum alcança.
static func of(artist: CreatureArtist, names: Array, is_leaping: bool) -> StringName:
	var creature: Creature = artist._creature
	var weights: PackedFloat32Array = PackedFloat32Array()
	var choices: Array = []
	var distance: float = creature._distance_to_prey() / creature.size

	for move: StringName in names:
		var info: Dictionary = artist._moves[move]
		var reach: Vector2 = info["range"]
		var is_far: bool = not info.has("shoots") and reach.x >= ArtBook.FAR and not is_leaping

		# O tiro comprido vai até onde o posto dela alcança.
		if reach.y >= CreatureArcher.ARROW_RANGE:
			reach.y = ArmorPost.reach_of(creature, reach.y)

		if distance < reach.x or distance > reach.y or is_far or not _can(artist, info):
			continue

		choices.append(move)
		weights.append(weight_of(artist, move))

	if choices.size() > 1 and choices.has(artist._name):
		weights[choices.find(artist._name)] = 0.0

	return choices[creature._random.rand_weighted(weights)] if not choices.is_empty() else &""


static func weight_of(artist: CreatureArtist, move: StringName) -> float:
	var creature: Creature = artist._creature
	var info: Dictionary = artist._moves[move]
	var weight: float = info.get("weight", 1.0) * STALE ** artist._lately.count(move)
	var way: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)
	var is_behind: bool = creature.global_basis.z.angle_to(way) > deg_to_rad(BEHIND)

	if artist._combat == null:
		artist._combat = creature.prey.get_node_or_null(^"PlayerCombat") as PlayerCombat

	if is_behind and info.get("rounds", false):
		weight *= ANSWER

	if artist._combat == null:
		return weight

	if artist._combat.fighter.is_blocking() and info.get("breaks", false):
		weight *= ANSWER

	if artist._combat.dodge.is_rolling() and info.get("chases", false):
		weight *= ANSWER

	return weight


## Quem atira precisa ver; o que só a tática pede (asked) não abre cadeia por sorteio.
static func _can(artist: CreatureArtist, move: Dictionary) -> bool:
	if move.get("asked", false) and not artist.is_busy():
		return false

	return (
		not move.has("shoots")
		or artist._creature.tactics == null
		or ArmorTactics.sees(artist._creature)
	)
