class_name SimActorScan
extends RefCounted
## Acha os atores com IA que existem agora no mundo: moradores de ronda, bichos fixos da cena
## (carroças), bichos de rebanho (guardados pelo CreatureRings) e o Boitatá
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

	for animal in fauna.get_children() if fauna != null else []:
		var is_herd: bool = animal is Creature and CreatureHerd.has((animal as Creature).species)

		_add_if(found, animal, "herd:" + animal.name, SimActor.Kind.HERD, is_herd)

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
		_add_if(
			found,
			child,
			"static:" + str(world.get_path_to(child)),
			SimActor.Kind.CARRIAGE,
			child is Carriage
		)


static func _add_if(
	found: Dictionary[String, SimActor], node: Node, actor_id: String, kind: SimActor.Kind, ok: bool
) -> void:
	if ok:
		found[actor_id] = SimActor.new(actor_id, kind, node as Node3D)
