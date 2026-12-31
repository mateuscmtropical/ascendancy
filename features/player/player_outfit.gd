class_name PlayerOutfit
extends Node
## O que o herói veste e empunha, valendo na luta e aparecendo no corpo. A cada troca no
## Inventory (e a cada corpo novo, na escolha de personagem) soma os status das peças: a defesa
## e os máximos a mais vão para o Vitals, a força, o alcance e a velocidade da arma na mão para o
## UnarmedFighter, e carga acima de LOAD_LIMIT freia a volta da estamina (a carga pesada do Elden
## Ring). No corpo, cada peça (art/apparel/<peça>_<male|female>.glb, tools_src/build_apparel.py)
## entra skinada no esqueleto do personagem, como as roupas do Quaternius: uma malha a mais, de
## material opaco simples. Nada roda por quadro: tudo acontece na troca. A capa vem com a peça do
## peito ("cape" no cartão dela) e só ela traz ossos novos, os do pano solto, que balançam com o
## corpo enquanto está vestida (ApparelSway).
## Nasce filho do Inventory do jogador (Inventory._ready) e acha os irmãos dele no corpo.

## Peso somado acima disto é carga pesada.
const LOAD_LIMIT: float = 30.0
## Carga pesada: a estamina volta 20% mais devagar (Elden Ring, carga pesada).
const HEAVY_STAMINA_REGEN: float = 0.8
const APPAREL_SLOTS: Array[ItemCatalog.Slot] = [
	ItemCatalog.Slot.HEAD,
	ItemCatalog.Slot.BODY,
	ItemCatalog.Slot.HANDS,
	ItemCatalog.Slot.LEGS,
]
## A malha da peça no corpo de cada sexo (o mesmo esqueleto, proporções diferentes).
const WORN_PATH: String = "res://art/apparel/%s_%s.glb"
## Elmo e capuz cobrem o cabelo (as sobrancelhas ficam).
const HIDES_HAIR: Dictionary[StringName, bool] = {
	&"elmo_ferro": true,
	&"capuz": true,
	&"elmo_cavaleiro": true,
}
const HAIR_PREFIX: String = "Hair_"
const FEMALE_PREFIX: String = "Female_"
## Capas feitas para cair sobre placas: folga para a arma guardada.
const CLOTH_PADDING: Dictionary[StringName, float] = {
	&"capa_cavaleiro": ApparelSway.KNIGHT_PADDING,
}
## O broquel nas costas afasta-se isto vezes a folga da capa: o pano assenta entre os dois.
const BACK_ROOM_SHARE: float = 1.2
## A roupa (e a cabeça) do herói que some sob o set fechado do cavaleiro: pedaço do nome da malha
## -> peças que juntas a cobrem inteira. Sem isso a ombreira, as braçadeiras e o cinto dele furavam
## as placas.
const COVERED_BY: Dictionary[String, Array] = {
	"Head_Skin": [&"elmo_cavaleiro"],
	"Eyes": [&"elmo_cavaleiro"],
	"Eyebrows": [&"elmo_cavaleiro"],
	"_Ranger_Body": [&"peitoral_cavaleiro"],
	"_Ranger_Acc_": [&"peitoral_cavaleiro"],
	"_Ranger_Arms_Bracer": [&"manoplas_cavaleiro"],
	"_Ranger_Arms": [&"peitoral_cavaleiro", &"manoplas_cavaleiro"],
	"_Ranger_Feet": [&"grevas_cavaleiro"],
	"_Ranger_Legs": [&"grevas_cavaleiro"],
}

static var _worn_scenes: Dictionary[String, PackedScene] = {}

var inventory: Inventory
var vitals: Vitals
var fighter: UnarmedFighter
var model: CharacterModel

## A malha posta de cada peça.
var _worn: Dictionary[StringName, Node3D] = {}


func _init() -> void:
	name = &"PlayerOutfit"


func _ready() -> void:
	var body: Node = get_parent().get_parent()

	inventory = get_parent() as Inventory
	vitals = body.get_node(^"Vitals") as Vitals
	fighter = body.get_node(^"UnarmedFighter") as UnarmedFighter
	model = body.get_node(^"CharacterModel") as CharacterModel
	inventory.equipment_changed.connect(refresh)
	model.body_built.connect(_dress)
	refresh()


## Carga pesada para um peso somado.
static func is_heavy(load: float) -> bool:
	return load > LOAD_LIMIT


## Status e corpo de novo, com o que está equipado agora.
func refresh() -> void:
	_apply_stats()
	_dress()


## As malhas de roupa postas no corpo agora (testes e prints).
func worn_meshes() -> Array[Node3D]:
	var meshes: Array[Node3D] = []

	meshes.assign(_worn.values().filter(is_instance_valid))

	return meshes


func _apply_stats() -> void:
	var right: WieldedWeapon = WieldedWeapon.of(inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND))
	var left: WieldedWeapon = WieldedWeapon.of(inventory.equipped_in(ItemCatalog.Slot.OFF_HAND))
	var load: float = inventory.total_stat(ItemCatalog.Stat.WEIGHT)

	vitals.defense = inventory.total_stat(ItemCatalog.Stat.DEFENSE)
	vitals.set_bonus(Vitals.Pool.HEALTH, inventory.total_stat(ItemCatalog.Stat.HEALTH))
	vitals.set_bonus(Vitals.Pool.STAMINA, inventory.total_stat(ItemCatalog.Stat.STAMINA))
	var combat := inventory.get_parent().get_node_or_null(^"PlayerCombat") as PlayerCombat
	if combat != null:
		combat.attributes.worn_intelligence = int(
			inventory.total_stat(ItemCatalog.Stat.INTELLIGENCE)
		)
		combat.poise = inventory.total_stat(ItemCatalog.Stat.POISE)
	vitals.set_bonus(Vitals.Pool.MANA, inventory.total_stat(ItemCatalog.Stat.MANA))
	var regen := 1.0 + 0.01 * inventory.total_stat(ItemCatalog.Stat.RECOVERY)
	vitals.regen_scale_by_pool[Vitals.Pool.STAMINA] = (
		regen * (HEAVY_STAMINA_REGEN if is_heavy(load) else 1.0)
	)
	fighter.weapon = right
	fighter.weapon_by_attack = {
		UnarmedFighter.Attack.OFF_SLASH: left,
		UnarmedFighter.Attack.TWIN: WieldedWeapon.pair(right, left),
	}


func _dress() -> void:
	dress(model, inventory, _worn)


## Deixa em body só a roupa que gear tem equipada, com o cabelo escondido sob elmo ou capuz. worn
## guarda a malha posta de cada peça: a que continua vestida fica onde está (a capa não recomeça a
## balançar porque o elmo mudou). Também veste o boneco da mochila (HeroStage).
static func dress(
	body: CharacterModel, gear: Inventory, worn: Dictionary[StringName, Node3D]
) -> void:
	var skeleton: Skeleton3D = body.skeleton()
	var hair: Array[Node] = skeleton.get_children().filter(is_hair)
	var sex: String = "female" if skeleton.get_children().any(_is_female_part) else "male"
	var hides_hair: bool = false
	var pieces: Array[StringName] = pieces_of(gear)

	hides_hair = pieces.any(func(piece: StringName) -> bool: return HIDES_HAIR.has(piece))

	for piece: StringName in worn.keys():
		_take_off(piece, worn, skeleton, pieces.has(piece))

	for piece: StringName in pieces:
		if not worn.has(piece) and _worn_scene(piece, sex) != null:
			worn[piece] = put_on(piece, skeleton, sex)

	for strand: Node3D in hair:
		strand.visible = not hides_hair

	skeleton.set_meta(WeaponMounts.BACK_ROOM_META, pieces.reduce(_roomiest, 0.0) * BACK_ROOM_SHARE)

	for cloth: Node3D in skeleton.get_children().filter(_is_hero_cloth):
		cloth.visible = not is_covered(cloth.name, pieces)


## The meshes for what gear wears: one per place, and the cape that comes with the chest piece.
static func pieces_of(gear: Inventory) -> Array[StringName]:
	var pieces: Array[StringName] = []

	for slot in APPAREL_SLOTS:
		var item: StringName = gear.equipped_in(slot)

		pieces.append(ItemCatalog.info(item).get("worn", GearRoll.kind_of(item)))
		pieces.append(ItemCatalog.info(item).get("cape", &""))

	return pieces.filter(func(piece: StringName) -> bool: return piece != &"")


## Tira a malha da peça, a não ser que siga vestida e ainda esteja neste esqueleto (trocar de corpo
## leva o antigo embora).
static func _take_off(
	piece: StringName, worn: Dictionary[StringName, Node3D], skeleton: Skeleton3D, is_kept: bool
) -> void:
	var is_there: bool = is_instance_valid(worn[piece])

	if is_kept and is_there and worn[piece].get_parent() == skeleton:
		return

	if is_there:
		worn[piece].queue_free()

	worn.erase(piece)


## Põe a malha da peça no esqueleto: ela vem skinada no mesmo esqueleto de 65 ossos. Os ossos de
## pano solto que a peça traz entram antes dela, e o balanço deles sai junto com a malha.
static func put_on(item: StringName, skeleton: Skeleton3D, sex: String) -> MeshInstance3D:
	var scene: Node = _worn_scene(item, sex).instantiate()
	var mesh: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var loose: Skeleton3D = mesh.get_parent()
	var padding: float = CLOTH_PADDING.get(item, 0.0)
	var sways: Array = [ApparelSway.BONE_PREFIX, ApparelSway.PLUME_PREFIX].map(
		func(prefix: String) -> SkeletonModifier3D:
			return ApparelSway.attach(loose, skeleton, padding, prefix)
	)

	mesh.get_parent().remove_child(mesh)
	scene.free()
	mesh.owner = null
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")
	mesh.layers = CharacterModel.BODY_LAYER

	for sway: SkeletonModifier3D in sways.filter(is_instance_valid):
		mesh.tree_exited.connect(sway.queue_free)

	return mesh


## Se as peças vestidas cobrem inteira a malha da roupa do herói com este nome.
static func is_covered(cloth: String, items: Array[StringName]) -> bool:
	if items.has(&"elmo_ferro") and ["Head_Skin", "Eyes", "Eyebrows"].any(cloth.contains):
		return true

	if items.has(&"manoplas_ferro") and cloth.contains("_Ranger_Arms_Bracer"):
		return true

	return COVERED_BY.keys().any(
		func(part: String) -> bool: return cloth.contains(part) and COVERED_BY[part].all(items.has)
	)


## The room (m) the thickest cape so far needs, for the reduce over the pieces.
static func _roomiest(room: float, piece: StringName) -> float:
	return maxf(room, CLOTH_PADDING.get(piece, 0.0))


static func _is_hero_cloth(child: Node) -> bool:
	return child is MeshInstance3D and COVERED_BY.keys().any(child.name.contains)


static func is_hair(child: Node) -> bool:
	return child is MeshInstance3D and child.name.begins_with(HAIR_PREFIX)


static func _worn_scene(item: StringName, sex: String) -> PackedScene:
	var path: String = WORN_PATH % [item, sex]

	if _worn_scenes.has(path):
		return _worn_scenes[path]

	var loaded: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null

	_worn_scenes[path] = loaded

	return loaded


static func _is_female_part(child: Node) -> bool:
	return child.name.begins_with(FEMALE_PREFIX)
