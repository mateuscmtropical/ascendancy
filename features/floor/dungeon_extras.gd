class_name DungeonExtras
extends RefCounted
## O que só alguma masmorra tem, lido das constantes da planta dela: EXTRA_CHESTS ([pé, giro]),
## EXTRA_GATES ([pé, alavanca, quanto sobe]), LAVA ([retângulo, altura]) e STATUES ([pé, giro],
## armaduras de enfeite que nunca acordam).

const STATUE_SCENE: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const STATUE_RANGE: float = 90.0


static func dress(dungeon: Dungeon, kit: DungeonKit, constants: Dictionary) -> void:
	for spot: Array in constants.get("EXTRA_CHESTS", []):
		dungeon.add_child(_chest(kit, spot), true)

	for spot: Array in constants.get("EXTRA_GATES", []):
		dungeon.add_child(DungeonGate.make(kit, spot[0], spot[1], spot[2]), true)

	for pool: Array in constants.get("LAVA", []):
		dungeon.add_child(DungeonLava.make(pool[0], pool[1]), true)

	for spot: Array in constants.get("STATUES", []):
		dungeon.add_child(_statue(spot), true)
		dungeon.add_child(_statue_body(spot), true)


static func _chest(kit: DungeonKit, spot: Array) -> DungeonChest:
	var chest: DungeonChest = DungeonChest.make(kit)

	chest.position = spot[0]
	chest.rotation_degrees.y = spot[1]

	return chest


## Do tamanho da que acorda, para uma não se distinguir da outra.
static func _statue(spot: Array) -> LivingArmorModel:
	var statue: LivingArmorModel = STATUE_SCENE.instantiate()
	var meshes: Array[GeometryInstance3D] = []

	meshes.assign(statue.find_children("*", "GeometryInstance3D", true, false))
	CreatureBodyTables.prepare_model(statue, meshes, Creature.Species.LIVING_ARMOR)

	for mesh in meshes:
		mesh.visibility_range_end = STATUE_RANGE

	statue.name = "Statue"
	statue.is_statue = true
	statue.position = spot[0]
	statue.rotation_degrees.y = spot[1]
	SightClearer.watch(statue, DungeonKeep.STATUE_SIGHT)

	return statue


## Ao lado, porque ela vem encolhida e corpo não se escala. Sem ele a câmera parava dentro dela.
static func _statue_body(spot: Array) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = DungeonKeep.STATUE_SIZE
	body.name = "StatueBody"
	body.position = spot[0]
	body.rotation_degrees.y = spot[1]
	DungeonGate.add_solids(body, [[box, Transform3D(Basis(), Vector3.UP * box.size.y * 0.5)]])

	return body
