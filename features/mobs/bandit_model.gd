class_name BanditModel
extends Node3D
## Corpo do bandido (Creature.Species.BANDIT): um morador (art/characters/villager_male) de roupa
## escura com as armas iniciais do jogador, a espada curta na direita e o broquel na esquerda,
## presas pela pegada como em WeaponHands. Os clipes que o CreatureBody pede saem das bibliotecas
## do jogador, no mesmo esqueleto.

## Clipe do CreatureBody -> clipe das bibliotecas do jogador.
const CLIP_SOURCES: Dictionary[StringName, StringName] = {
	&"Idle": &"melee/Sword_Idle",
	&"Walk": &"melee/Walk_Armed",
	&"Run": &"melee/Run_Armed",
	# Rodeando à espera da vez ele anda de broquel erguido (a corrida de pernas abertas, recuando
	# depois do corte, lia como um pulo).
	&"Guard_Walk": &"melee/Block_Walk",
	&"Guard_Run": &"melee/Block_Run",
	# O corte 1 saindo da guarda, com a preparação longa: acerta quando o aviso do bandido acaba.
	&"Attack": &"melee/Slash_Windup",
	# O pesado do jogador: agacha, arma a espada atrás do ombro e avança (F10, a pose própria dele).
	&"Attack_Heavy": &"melee/Heavy_Slash",
	&"Hit": &"melee/Hit",
	# O golpe aparado no broquel, de uma vez só (a guarda de escudo, Blocking, é um laço).
	&"Block": &"melee/Shield_Hit",
	&"Death": &"ual1/Death01",
	# A outra queda da biblioteca do jogador (melee/Death) acaba com o corpo no ar.
	&"Death_B": &"armor/Warrior_Fall",
}
const LIBRARIES: Dictionary[StringName, AnimationLibrary] = {
	&"ual1": preload("res://art/animations/ual1.glb"),
	&"ual2": preload("res://art/animations/ual2.glb"),
	&"melee": preload("res://art/animations/melee.glb"),
	&"armor": preload("res://art/animations/armor_moves.glb"),
}
## A roupa de camponês escurecida para vermelho-terra: de longe o bando não se confunde com os
## moradores da vila.
const CLOTH_MATERIAL_PREFIX: String = "MI_Peasant"
const CLOTH_TINT: Color = Color(0.5, 0.24, 0.2)

## A biblioteca de clipes de cada lista de clip_sources, montada uma vez para todos os iguais.
static var _library_by_sources: Dictionary[int, AnimationLibrary] = {}
## As cenas do que eles vestem e seguram. Sem ninguém com elas na mão, cada bandido que nascia lia
## os arquivos do disco de novo.
static var _scene_by_path: Dictionary[String, PackedScene] = {}
static var _cloth_by_tint: Dictionary[Color, StandardMaterial3D] = {}

## A arma da direita (art/weapons/<nome>.glb); dada antes de entrar na árvore.
var main_weapon: String = WeaponHands.MAIN_WEAPON
## O que a esquerda segura; vazio, nada.
var off_weapon: String = WeaponHands.OFF_WEAPON
## Os eixos da arma da direita na mão, e quantas vezes o tamanho do arquivo as armas têm.
var main_grip: Basis = WeaponHands.MAIN_GRIP_BASIS
var weapon_size: float = 1.0
var cloth_tint: Color = CLOTH_TINT
## Os clipes deste corpo: os do bandido, com os que quem estende trocar.
var clip_sources: Dictionary[StringName, StringName] = CLIP_SOURCES.duplicate()

## Troca clipes depois de montado: a biblioteca é só dele, não a de todos os iguais.
var has_own_clips: bool = false

@onready var _body: Node3D = $Body
@onready var _animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	_add_clips()
	_dye_cloth()

	if not main_weapon.is_empty():
		_hold(main_weapon, WeaponHands.MAIN_BONE, main_grip, WeaponHands.MAIN_GRIP_OFFSET)

	if not off_weapon.is_empty():
		_hold(
			off_weapon,
			WeaponHands.OFF_BONE,
			WeaponHands.OFF_GRIP_BASIS,
			WeaponHands.OFF_GRIP_OFFSET
		)

	_animation_player.play(&"Idle")


## Lê a cena uma vez e a guarda para os próximos.
static func keep_scene(path: String) -> PackedScene:
	if not _scene_by_path.has(path):
		_scene_by_path[path] = load(path)

	return _scene_by_path[path]


func _add_clips() -> void:
	var key: int = clip_sources.hash()

	if has_own_clips:
		_animation_player.add_animation_library(&"", _make_library())

		return

	if not _library_by_sources.has(key):
		_library_by_sources[key] = _make_library()

	_animation_player.add_animation_library(&"", _library_by_sources[key])


func _make_library() -> AnimationLibrary:
	var library: AnimationLibrary = AnimationLibrary.new()

	for clip in clip_sources:
		var source: StringName = clip_sources[clip]
		var parts: PackedStringArray = String(source).split("/")
		var source_library: AnimationLibrary = LIBRARIES[StringName(parts[0])]

		library.add_animation(clip, source_library.get_animation(parts[1]))

	WholeClips.complete(library, _body.get_node(CharacterModel.SKELETON_PATH))

	return library


func _dye_cloth() -> void:
	for mesh: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		_dye_surfaces(mesh)


func _dye_surfaces(mesh: MeshInstance3D) -> void:
	for surface in mesh.mesh.get_surface_count():
		var material: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D

		if material == null or not material.resource_name.begins_with(CLOTH_MATERIAL_PREFIX):
			continue

		if not _cloth_by_tint.has(cloth_tint):
			_cloth_by_tint[cloth_tint] = material.duplicate()
			_cloth_by_tint[cloth_tint].albedo_color = cloth_tint

		mesh.set_surface_override_material(surface, _cloth_by_tint[cloth_tint])


## Prende a arma no osso pela pegada: o marcador de pegada cai no ponto da mão.
func _hold(weapon_name: String, bone: StringName, grip_basis: Basis, offset: Vector3) -> void:
	var skeleton: Skeleton3D = _body.get_node(CharacterModel.SKELETON_PATH)
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	var weapon: Node3D = keep_scene(WeaponHands.WEAPON_PATH % weapon_name).instantiate()
	var grip: Node3D = weapon.find_child(WeaponHands.GRIP_MARKER, true, false)

	attachment.bone_name = bone
	skeleton.add_child(attachment)
	weapon.basis = grip_basis.scaled(Vector3.ONE * weapon_size)
	weapon.position = offset - weapon.basis * grip.position
	attachment.add_child(weapon)
