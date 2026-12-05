class_name SimActorScan
extends RefCounted
## Acha os atores com IA que existem agora no mundo: moradores de ronda, bichos fixos da cena
## (fazenda, carroças), bichos do mundo gerado (guardados pelo WildsFaunaKeeper) e o Boitatá
## acordado. Chamado de tempos em tempos porque o mundo gerado cria e tira bichos sozinho.

const NPC_GROUP: StringName = &"townsfolk"
const BOITATA_ID: String = "boitata"


## Atores de agora, por id. `lair` é o BoitataLair (ou null).
static func scan(
	world: Node, static_roots: Array, fauna: Node, lair: Node
) -> Dictionary[String, SimActor]:
	var found: Dictionary[String, SimActor] = {}

	_add_npcs(found, world)

	for root_name: String in static_roots:
		_add_static_children(found, world.get_node_or_null(root_name), world)

	for animal in fauna.get_children():
		_add_if(
			found, animal, "wild:" + animal.name, SimActor.Kind.WILD_ANIMAL, animal is WildAnimal
		)

	if lair != null and lair.call("boitata") != null:
		found[BOITATA_ID] = SimActor.new(BOITATA_ID, SimActor.Kind.BOITATA, lair.call("boitata"))

	return found


static func _add_npcs(found: Dictionary[String, SimActor], world: Node) -> void:
	for node in world.get_tree().get_nodes_in_group(NPC_GROUP):
		var npc: WalkingNpc = node as WalkingNpc
		var is_patrol: bool = npc != null and npc.activity == WalkingNpc.Activity.PATROL

		_add_if(found, npc, "npc:" + str(world.get_path_to(node)), SimActor.Kind.NPC, is_patrol)


static func _add_static_children(
	found: Dictionary[String, SimActor], parent: Node, world: Node
) -> void:
	if parent == null:
		return

	for child in parent.get_children():
		var kind: SimActor.Kind = SimActor.Kind.CARRIAGE
		var is_known: bool = child is Carriage or child is FarmAnimal

		if child is FarmAnimal:
			kind = SimActor.Kind.FARM_ANIMAL

		_add_if(found, child, "static:" + str(world.get_path_to(child)), kind, is_known)


static func _add_if(
	found: Dictionary[String, SimActor], node: Node, actor_id: String, kind: SimActor.Kind, ok: bool
) -> void:
	if ok:
		found[actor_id] = SimActor.new(actor_id, kind, node as Node3D)
