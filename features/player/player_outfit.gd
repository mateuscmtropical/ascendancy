class_name PlayerOutfit
extends Node
## O que o herói veste e empunha, valendo na luta e aparecendo no corpo. A cada troca no
## Inventory (e a cada corpo novo, na escolha de personagem) soma os status das peças: a defesa
## e os máximos a mais vão para o Vitals, a força, o alcance e a velocidade da arma na mão para o
## UnarmedFighter, e carga acima de LOAD_LIMIT freia a volta da estamina (a carga pesada do Elden
## Ring). No corpo, cada peça com malha (art/apparel, tools_src/build_apparel.py) entra skinada no
## esqueleto do personagem, como as roupas do Quaternius, e as luvas e botas só tingem a parte do
## corpo que cobrem. Nada roda por quadro: tudo acontece na troca.

## Peso somado acima disto é carga pesada.
const LOAD_LIMIT: float = 30.0
## Carga pesada: a estamina volta 20% mais devagar (Elden Ring, carga pesada).
const HEAVY_STAMINA_REGEN: float = 0.8
const APPAREL_SLOTS: Array[ItemCatalog.Slot] = [
	ItemCatalog.Slot.HEAD,
	ItemCatalog.Slot.BODY,
	ItemCatalog.Slot.CLOAK,
	ItemCatalog.Slot.HANDS,
	ItemCatalog.Slot.LEGS,
]
## A malha que a peça põe no corpo ({sex}: Male ou Female, o corpo do personagem).
const WORN_SCENE_BY_ITEM: Dictionary[StringName, String] = {
	&"elmo_ferro": "res://art/apparel/elmo_ferro.glb",
	&"capuz": "res://art/apparel/capuz_{sex}.glb",
	&"peitoral_ferro": "res://art/apparel/peitoral_ferro.glb",
	&"gibao": "res://art/apparel/gibao.glb",
	&"capa_viagem": "res://art/apparel/capa_viagem.glb",
	&"sobretudo_couro": "res://art/apparel/sobretudo_couro.glb",
	&"sobretudo_preto": "res://art/apparel/sobretudo_preto.glb",
	&"grevas_ferro": "res://art/apparel/grevas_ferro.glb",
	&"manoplas_ferro": "res://art/apparel/manoplas_ferro.glb",
}
## Peças que tingem uma parte do corpo: a parte (o nome da malha depois de <Sexo>_<Roupa>_), a
## superfície e a cor multiplicada na textura.
const TINT_BY_ITEM: Dictionary[StringName, Dictionary] = {
	&"luvas_couro": {"part": "Arms", "surface": 1, "color": Color(0.45, 0.3, 0.2)},
	&"botas_couro": {"part": "Feet", "surface": 0, "color": Color(0.55, 0.38, 0.26)},
	&"grevas_ferro": {"part": "Feet", "surface": 0, "color": Color(0.62, 0.64, 0.7)},
	&"manoplas_ferro": {"part": "Arms", "surface": 1, "color": Color(0.6, 0.62, 0.68)},
}
## Elmo e capuz cobrem o cabelo (as sobrancelhas ficam).
const HIDES_HAIR: Dictionary[StringName, bool] = {&"elmo_ferro": true, &"capuz": true}
const HAIR_PREFIX: String = "Hair_"

var inventory: Inventory
var vitals: Vitals
var fighter: UnarmedFighter
var model: CharacterModel

var _worn: Array[Node3D] = []
## Partes do corpo tingidas e a superfície de cada uma.
var _tinted: Dictionary[MeshInstance3D, int] = {}


func _init() -> void:
	name = &"PlayerOutfit"


## Nasce filho do Inventory do jogador (Inventory._ready) e acha os irmãos dele no corpo.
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
	return _worn.filter(is_instance_valid)


func _apply_stats() -> void:
	var weapon: Dictionary = ItemCatalog.stats_of(inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND))
	var load: float = inventory.total_stat(ItemCatalog.Stat.WEIGHT)

	vitals.defense = inventory.total_stat(ItemCatalog.Stat.DEFENSE)
	vitals.set_bonus(Vitals.Pool.HEALTH, inventory.total_stat(ItemCatalog.Stat.HEALTH))
	vitals.set_bonus(Vitals.Pool.STAMINA, inventory.total_stat(ItemCatalog.Stat.STAMINA))
	vitals.regen_scale_by_pool[Vitals.Pool.STAMINA] = HEAVY_STAMINA_REGEN if is_heavy(load) else 1.0
	fighter.weapon_power = weapon.get(ItemCatalog.Stat.POWER, 1.0)
	fighter.weapon_reach = weapon.get(ItemCatalog.Stat.REACH, 0.0)
	fighter.weapon_speed = weapon.get(ItemCatalog.Stat.SPEED, 1.0)


## Tira a roupa posta e veste o que está equipado: malhas no esqueleto, tintas nas partes e o
## cabelo escondido sob elmo ou capuz.
func _dress() -> void:
	var skeleton: Skeleton3D = model.skeleton()
	var parts: Dictionary[String, MeshInstance3D] = {}
	var hair: Array[MeshInstance3D] = []
	var hides_hair: bool = false
	var sex: String = "Male"

	for worn in worn_meshes():
		worn.queue_free()

	for tinted in _tinted:
		if is_instance_valid(tinted):
			tinted.set_surface_override_material(_tinted[tinted], null)

	_worn.clear()
	_tinted.clear()

	for child in skeleton.get_children():
		var words: PackedStringArray = child.name.split("_")

		if child is MeshInstance3D and child.name.begins_with(HAIR_PREFIX):
			hair.append(child)
		elif child is MeshInstance3D and words.size() > 2 and not parts.has(words[2]):
			parts[words[2]] = child
			sex = words[0]

	for slot in APPAREL_SLOTS:
		var item: StringName = inventory.equipped_in(slot)

		hides_hair = hides_hair or HIDES_HAIR.has(item)
		_wear(item, skeleton, sex)
		_tint(item, parts)

	for strand in hair:
		strand.visible = not hides_hair


## Põe a malha da peça no esqueleto: ela vem skinada no mesmo esqueleto de 65 ossos.
func _wear(item: StringName, skeleton: Skeleton3D, sex: String) -> void:
	var scene: Node
	var mesh: MeshInstance3D

	if not WORN_SCENE_BY_ITEM.has(item):
		return

	scene = (load(WORN_SCENE_BY_ITEM[item].replace("{sex}", sex)) as PackedScene).instantiate()
	mesh = scene.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.get_parent().remove_child(mesh)
	scene.free()
	mesh.owner = null
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")
	mesh.layers = CharacterModel.BODY_LAYER
	_worn.append(mesh)


func _tint(item: StringName, parts: Dictionary[String, MeshInstance3D]) -> void:
	var tint: Dictionary = TINT_BY_ITEM.get(item, {})
	var part: MeshInstance3D = parts.get(tint.get("part", ""))
	var surface: int = tint.get("surface", 0)
	var material: StandardMaterial3D

	if part == null or surface >= part.mesh.get_surface_count():
		return

	material = part.mesh.surface_get_material(surface).duplicate()
	material.albedo_color = tint["color"]
	part.set_surface_override_material(surface, material)
	_tinted[part] = surface
