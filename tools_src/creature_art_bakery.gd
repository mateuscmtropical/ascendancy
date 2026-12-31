extends RefCounted
## As poses dos bichos comuns viradas em clipes, por esqueleto (bake_creature_arts.gd as grava). Não
## toca no ArtBook, que puxa o jogo inteiro: num script solto os autoloads não existem.

const SKIN: String = "res://art/creatures/%s/%s.glb"
## Poses de cada esqueleto: as do chefe, as curtas e as do arqueiro.
const SOURCES: Dictionary[String, Array] = {
	"wolf": ["res://features/floor/moves/frostmane_clips.gd", SmallClips.WOLF],
	"boar": ["res://features/floor/moves/ironhide_clips.gd", SmallClips.BOAR],
	"goblin": ["res://features/floor/moves/king_clips.gd", SmallClips.GOBLIN, ArcherClips.GOBLIN],
	"slime": ["res://features/floor/moves/mire_clips.gd", MireArms.CLIPS],
}
## Os repertórios que usam poses.
const BOOKS: Array[Dictionary] = [
	BeastArts.WOLF,
	BeastArts.BOAR,
	GoblinArts.GOBLIN,
	GoblinArts.RAGGED,
	GoblinArts.ARCHER,
	SlimeArts.BRUTE,
]


## Todas as bibliotecas que há para assar.
static func kinds() -> Array:
	return SOURCES.keys()


## Os clipes usados do esqueleto kind.
static func bake(kind: String) -> AnimationLibrary:
	var moves: GDScript = load(SOURCES[kind][0])
	var poses: Dictionary = moves.clips()
	var used: Dictionary = {}
	var model: Node = (load(SKIN % [kind, kind]) as PackedScene).instantiate()
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var library: AnimationLibrary = AnimationLibrary.new()

	for more: Dictionary in SOURCES[kind].slice(1):
		poses = poses.merged(more)

	if kind == "slime":
		poses = poses.merged(SlimeClips.clips())

	for clip: StringName in clips_used(kind):
		if poses.has(clip):
			used[clip] = poses[clip]

	# Never append the hand-authored moves to the library inside the packed
	# model. It is shared by every fresh instance, including ordinary wolves.
	player.remove_animation_library(&"")
	player.add_animation_library(&"", library)
	PoseClips.add_to(player, skeleton, moves.RIG, used)

	model.free()

	return library


static func clips_used(kind: String) -> Array:
	var names: Dictionary = {}

	for book: Dictionary in BOOKS:
		if book["baked"] != kind:
			continue

		for move: Dictionary in book["moves"].values():
			if move.has("clip"):
				names[move["clip"]] = true

		for gait: StringName in book.get("gaits", []):
			names[gait] = true

	return names.keys()
