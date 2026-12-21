class_name LivingArmorModel
extends BanditModel
## Corpo da armadura viva (Creature.Species.LIVING_ARMOR): a casca oca de
## art/creatures/living_armor/living_armor_body.glb (tools_src/build_living_armor.py) no esqueleto
## do herói, com a espada longa e o broquel e os clipes do bandido. Nasce congelada na guarda e de
## olhos apagados, como estátua (o Armos do Zelda, a Animated Armor do D&D): acorda quando o
## Creature dela sai do passeio, e então anima e os olhos acendem em azul-frio. Estátua de enfeite
## (is_statue) nunca acorda: o jogador não sabe qual vai se mexer.

const EYES_MATERIAL: String = "M_ArmorEyes"
const EYES_GLOW: float = 6.0
const WAKE_SECONDS: float = 0.5

## Enfeite da masmorra: fica parada para sempre.
var is_statue: bool = false

var _is_awake: bool = false
var _eyes: StandardMaterial3D


func _init() -> void:
	main_weapon = "espada_longa"


func _ready() -> void:
	super._ready()
	_eyes = _own_eyes()
	_eyes.emission_energy_multiplier = 0.0
	_animation_player.advance(0.0)
	_animation_player.active = false


func _process(_delta: float) -> void:
	var creature: Creature = _creature()

	if is_statue or creature == null or creature.mood() == Creature.Mood.WANDER:
		return

	wake()


func wake() -> void:
	_is_awake = true
	_animation_player.active = true
	create_tween().tween_property(_eyes, "emission_energy_multiplier", EYES_GLOW, WAKE_SECONDS)
	set_process(false)


func is_awake() -> bool:
	return _is_awake


## O bicho que veste este corpo (Creature > CreatureBody > elevação > modelo), se houver.
func _creature() -> Creature:
	var above: Node = get_parent()

	while above != null and not above is Creature:
		above = above.get_parent()

	return above as Creature


## Uma cópia só desta armadura do material dos olhos, já posta na malha.
func _own_eyes() -> StandardMaterial3D:
	for mesh: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		var eyes: StandardMaterial3D = _take_eyes(mesh)

		if eyes != null:
			return eyes

	return StandardMaterial3D.new()


func _take_eyes(mesh: MeshInstance3D) -> StandardMaterial3D:
	var surface: int = range(mesh.mesh.get_surface_count()).find_custom(
		func(index: int) -> bool:
			var look: Material = mesh.get_active_material(index)

			return look != null and look.resource_name == EYES_MATERIAL
	)

	if surface < 0:
		return null

	mesh.set_surface_override_material(surface, mesh.get_active_material(surface).duplicate())

	return mesh.get_surface_override_material(surface) as StandardMaterial3D
