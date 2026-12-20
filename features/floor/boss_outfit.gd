class_name BossOutfit
extends RefCounted
## Os chefes de gente no corpo do bandido (BanditModel), BossCatalog "outfit": "weapon" (a arma da
## direita), "stone" (o corpo inteiro vira pedra com limo, o guardião afundado, como a armadura de
## pedra do Havel em Dark Souls), "wears" (peças de art/apparel por cima, o casaco do capitão) e
## "clips" (golpe -> [clipe do herói, segundo do acerto] por acerto: o corte vira estocada, chute,
## varrida de verdade, não o ataque do bandido esticado). As peças "weapon__*" das trappings vão na
## ponta da arma.

const WEAPON_PIECE: String = "weapon"
const WEAPON_TIP: String = "blade_tip"
const LIBRARIES: Dictionary[String, AnimationLibrary] = {
	"melee": preload("res://art/animations/melee.glb"),
	"combat": preload("res://art/animations/combat.glb"),
}
const STONE_ROUGHNESS: float = 0.95


## Arma, roupa e clipes no modelo; devolve as malhas novas (a roupa). O resto entra quando o
## modelo fica pronto (a arma só existe aí).
static func fit(model: Node3D, outfit: Dictionary, trappings: Array[MeshInstance3D]) -> Array:
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var worn: Array[MeshInstance3D] = []

	if outfit.has("weapon"):
		model.set(&"main_weapon", outfit["weapon"])

	for item: StringName in outfit.get("wears", []):
		worn.append(PlayerOutfit.put_on(item, skeleton, "male"))

	model.ready.connect(_on_ready.bind(model, outfit, trappings, worn), CONNECT_ONE_SHOT)

	return worn


## Toca o clipe do acerto strike do golpe move, chegando no acerto daqui a windup segundos. Falso
## se o golpe não tem clipe próprio.
static func strike(
	body: Node, player: AnimationPlayer, move: StringName, index: int, windup: float
) -> bool:
	var name: StringName = clip_name(move, index)
	var hit: float

	if player == null or not player.has_animation(name):
		return false

	# Aviso longo: a preparação do clipe se arrasta, como o golpe atrasado dos chefes de Elden Ring.
	hit = player.get_animation(name).get_meta(&"hit", 0.0)
	body.call(&"_play_once", name, hit / maxf(windup, 0.05))

	return true


static func clip_name(move: StringName, index: int) -> StringName:
	return StringName("%s_%d" % [move, index])


static func _on_ready(
	model: Node3D, outfit: Dictionary, trappings: Array[MeshInstance3D], worn: Array
) -> void:
	_add_clips(model.get_node(^"AnimationPlayer") as AnimationPlayer, outfit.get("clips", {}))
	_tip_weapon(model, trappings)

	if outfit.get("stone", false):
		_turn_to_stone(model, trappings, worn)


static func _add_clips(player: AnimationPlayer, clips: Dictionary) -> void:
	var library: AnimationLibrary = player.get_animation_library(&"")

	for move: StringName in clips:
		for index in clips[move].size():
			library.add_animation(clip_name(move, index), _clip(clips[move][index]))


## O clipe do herói com o segundo do acerto anotado.
static func _clip(entry: Array) -> Animation:
	var parts: PackedStringArray = String(entry[0]).split("/")
	var clip: Animation = LIBRARIES[parts[0]].get_animation(parts[1]).duplicate()

	clip.loop_mode = Animation.LOOP_NONE
	clip.set_meta(&"hit", entry[1])

	return clip


static func _tip_weapon(model: Node3D, trappings: Array[MeshInstance3D]) -> void:
	var tip: Node3D = model.find_child(WEAPON_TIP, true, false) as Node3D

	for piece in trappings.filter(_is_weapon_piece):
		if tip != null:
			piece.get_parent().remove_child(piece)
			tip.add_child(piece)
			piece.transform = Transform3D.IDENTITY


static func _is_weapon_piece(piece: MeshInstance3D) -> bool:
	return BossTrappings.bone_of(piece) == WEAPON_PIECE


## Cada material do corpo e das armas na cor da pedra, guardando o claro e escuro dele.
static func _turn_to_stone(model: Node3D, trappings: Array[MeshInstance3D], worn: Array) -> void:
	var tint: Color = Color(0.36, 0.44, 0.38)

	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh in trappings or mesh in worn:
			continue

		for surface in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, _stone_of(mesh, surface, tint))


static func _stone_of(mesh: MeshInstance3D, surface: int, tint: Color) -> Material:
	var material: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
	var stone: StandardMaterial3D

	if material == null:
		return null

	stone = material.duplicate()
	stone.albedo_color = tint * (0.55 + material.albedo_color.get_luminance() * 0.6)
	stone.metallic = 0.0
	stone.roughness = STONE_ROUGHNESS

	return stone
