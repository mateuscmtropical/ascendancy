class_name BossOutfit
extends RefCounted
## Os chefes de corpo emprestado, BossCatalog "outfit". No corpo do bandido (BanditModel):
## "weapon", a arma da direita; "stone", o corpo inteiro em pedra com limo (o guardião afundado,
## como a armadura de pedra do Havel em Dark Souls); "wears", peças de art/apparel por cima (o
## casaco do capitão); "clips", golpe -> [clipe do herói, segundo do acerto] por acerto (estocada,
## chute e varrida de verdade, não o ataque do bandido esticado). No lobo: "coat", [claro, lombo],
## o alfa branco de gelo e não marrom como o bando (o lobo de gelo do Skyrim, a Moro de Mononoke).
## As peças "weapon__*" das trappings vão na ponta da arma.

const WEAPON_PIECE: String = "weapon"
const WEAPON_TIP: String = "blade_tip"
const LIBRARIES: Dictionary[String, AnimationLibrary] = {
	"melee": preload("res://art/animations/melee.glb"),
	"combat": preload("res://art/animations/combat.glb"),
	"links": preload("res://art/animations/sword_links.glb"),
}
const STONE_ROUGHNESS: float = 0.95
## A textura da roupa por baixo da tinta lia como roupa escura (foto de 20/12): a pedra do penhasco
## por cima, presa ao corpo em três eixos (sem costura de UV no corpo skinado).
const STONE_TEXTURE: Texture2D = preload("res://art/town/textures/T_RockTrim_BaseColor.png")
const STONE_NORMAL: Texture2D = preload("res://art/town/textures/T_RockTrim_Normal.png")
const STONE_TINT: Color = Color(0.62, 0.74, 0.64)
const STONE_SCALE: float = 2.5


## Arma, roupa e clipes no modelo; devolve as malhas novas (a roupa). O resto entra quando o
## modelo fica pronto (a arma só existe aí).
static func fit(model: Node3D, outfit: Dictionary, trappings: Array[MeshInstance3D]) -> Array:
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var worn: Array[MeshInstance3D] = []

	if outfit.has("weapon"):
		model.set(&"main_weapon", outfit["weapon"])

	if outfit.has("clips"):
		# A biblioteca do bandido comum é compartilhada. Cada chefe tem a sua.
		model.set(&"has_own_clips", true)

	if outfit.get("two_handed", false):
		var bandit: BanditModel = model as BanditModel

		skeleton.add_child(SpearGrip.new())
		bandit.off_weapon = ""
		bandit.clip_sources[&"Idle"] = &"melee/Sword_Idle_2H"
		for gait: StringName in [&"Walk", &"Guard_Walk"]:
			bandit.clip_sources[gait] = &"melee/Walk_Armed_2H"
		for gait: StringName in [&"Run", &"Guard_Run"]:
			bandit.clip_sources[gait] = &"melee/Run_Armed_2H"

	if outfit.has("coat"):
		_recoat(model, outfit["coat"])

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
	if outfit.has("clips"):
		_add_clips(model.get_node(^"AnimationPlayer") as AnimationPlayer, outfit)

	_tip_weapon(model, trappings)

	if outfit.get("stone", false):
		_turn_to_stone(model, trappings, worn)


static func _add_clips(player: AnimationPlayer, outfit: Dictionary) -> void:
	var clips: Dictionary = outfit["clips"]
	var moves: Dictionary = outfit.get("moves", {})
	var motion: StrikeSequence = outfit.get("motion")
	var library: AnimationLibrary = player.get_animation_library(&"")

	for move: StringName in clips:
		if motion != null and moves.has(move) and moves[move]["strikes"][0].y > 0.0:
			var timing := _timing(motion, moves[move])
			library.add_animation(move, timing.build(moves[move], clips[move], LIBRARIES))
			continue

		for index in clips[move].size():
			library.add_animation(clip_name(move, index), _clip(clips[move][index]))


static func _timing(base: StrikeSequence, move: Dictionary) -> StrikeSequence:
	# Somente o clipe. O relógio de acertos continua sendo o do golpe.
	# Segundos de disparo e extensão, fração da recuperação até a guarda.
	if not move.has("motion_timing"):
		return base
	var times: Vector3 = move["motion_timing"]
	var rhythm := StrikeSequence.new()
	rhythm.release_seconds = times.x
	rhythm.through_seconds = times.y
	rhythm.recover_share = times.z
	return rhythm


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

			if piece.name == &"weapon__trident":
				var tine := Node3D.new()

				tine.name = &"trident_tip"
				tine.position.y = SpearGrip.TIP - tip.position.y
				tip.add_child(tine)


static func _is_weapon_piece(piece: MeshInstance3D) -> bool:
	return BossTrappings.bone_of(piece) == WEAPON_PIECE


## O pelo tingido (CreatureCoat) noutra cor: claro e lombo.
static func _recoat(model: Node3D, coat: Array) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var dyed: BaseMaterial3D = mesh.get_active_material(surface) as BaseMaterial3D

			if dyed != null:
				mesh.set_surface_override_material(surface, _recolored(dyed, coat))


static func _recolored(dyed: BaseMaterial3D, coat: Array) -> BaseMaterial3D:
	var pale: BaseMaterial3D = dyed.duplicate()

	pale.albedo_color = coat[0]

	if pale.next_pass is ShaderMaterial:
		pale.next_pass = pale.next_pass.duplicate()
		(pale.next_pass as ShaderMaterial).set_shader_parameter(&"saddle", coat[1])

	return pale


## Cada material do corpo e das armas na cor da pedra, guardando o claro e escuro dele.
static func _turn_to_stone(model: Node3D, trappings: Array[MeshInstance3D], worn: Array) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh in trappings or mesh in worn:
			continue

		for surface in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(surface, _stone_of(mesh, surface))


static func _stone_of(mesh: MeshInstance3D, surface: int) -> Material:
	var material: StandardMaterial3D = mesh.get_active_material(surface) as StandardMaterial3D
	var stone: StandardMaterial3D

	if material == null:
		return null

	stone = material.duplicate()
	stone.albedo_texture = STONE_TEXTURE
	stone.albedo_color = STONE_TINT
	stone.normal_enabled = true
	stone.normal_texture = STONE_NORMAL
	stone.uv1_triplanar = true
	stone.uv1_scale = Vector3.ONE * STONE_SCALE
	stone.metallic = 0.0
	stone.roughness = STONE_ROUGHNESS

	return stone
