class_name CreatureBodyTables
extends RefCounted
## Tabelas de modelos, nomes, cores e montagem dos enfeites do corpo do bicho (CreatureBody).
## Separado do CreatureBody para o arquivo dele caber no limite de linhas.

const MODEL_PATH: String = "res://art/creatures/%s/%s.glb"
const NAME_BY_SPECIES: Dictionary[Creature.Species, String] = {
	Creature.Species.BOAR: "boar",
	Creature.Species.SLIME: "slime_blob",
	Creature.Species.SLIME_BRUTE: "slime",
	Creature.Species.WOLF: "wolf",
	Creature.Species.GOBLIN_RAGGED: "goblin_ragged",
	Creature.Species.GOBLIN: "goblin",
	Creature.Species.BANDIT: "bandit",
	Creature.Species.COW: "cow",
	Creature.Species.HORSE: "horse",
	Creature.Species.PIG: "pig",
	Creature.Species.ZEBRA: "zebra",
	Creature.Species.LIVING_ARMOR: "living_armor",
	Creature.Species.THRESHER: "thresher",
	Creature.Species.LINKMITE: "linkmite",
	Creature.Species.SHELLTICK: "shelltick",
	Creature.Species.LOCKJAW: "lockjaw",
	Creature.Species.GLOAMWING: "gloamwing",
	Creature.Species.BRINEBELL: "brinebell",
	Creature.Species.DELVEMAW: "delvemaw",
	Creature.Species.HOARSKULL: "hoarskull",
	Creature.Species.MURKCAP: "murkcap",
	Creature.Species.BANDIT_CHIEF: "bandit_chief",
}
## Corpo montado em cena própria em vez do glb da espécie.
const MODEL_PATH_BY_SPECIES: Dictionary[Creature.Species, String] = {
	Creature.Species.BANDIT: "res://features/mobs/bandit_model.tscn",
	Creature.Species.LIVING_ARMOR: "res://features/mobs/living_armor_model.tscn",
	Creature.Species.COW: "res://art/town/farm/animals/cow.gltf",
	Creature.Species.HORSE: "res://art/town/farm/animals/horse.gltf",
	Creature.Species.PIG: "res://art/town/farm/animals/pig.gltf",
	Creature.Species.ZEBRA: "res://art/town/farm/animals/zebra.gltf",
	Creature.Species.THRESHER: "res://features/westfold/thresher_model.tscn",
	Creature.Species.LINKMITE: "res://features/westfold/linkmite_model.tscn",
	Creature.Species.SHELLTICK: "res://features/mobs/shelltick_model.tscn",
	Creature.Species.LOCKJAW: "res://features/mobs/lockjaw_model.tscn",
	Creature.Species.GLOAMWING: "res://features/mobs/gloamwing_model.tscn",
	Creature.Species.BRINEBELL: "res://features/mobs/brinebell_model.tscn",
	Creature.Species.DELVEMAW: "res://features/mobs/delvemaw_model.tscn",
	Creature.Species.HOARSKULL: "res://features/mobs/hoarskull_model.tscn",
	Creature.Species.MURKCAP: "res://features/mobs/murkcap_model.tscn",
	Creature.Species.BANDIT_CHIEF: "res://features/mobs/bandit_chief_model.tscn",
}
## Espécie sem modelo próprio ainda usa o desta outra (em vez da cápsula), na altura dela em
## CreatureStats.HEIGHT_BY_SPECIES: o goblin de tanguinha veste o goblin 2, menor.
const STAND_IN_BY_SPECIES: Dictionary[Creature.Species, Creature.Species] = {
	Creature.Species.GOBLIN_RAGGED: Creature.Species.GOBLIN,
}
const COLOR_BY_SPECIES: Dictionary[Creature.Species, Color] = {
	Creature.Species.BOAR: Color(0.45, 0.28, 0.16),
	Creature.Species.SLIME: Color(0.35, 0.85, 0.3),
	Creature.Species.SLIME_BRUTE: Color(0.18, 0.58, 0.22),
	Creature.Species.WOLF: Color(0.5, 0.52, 0.58),
	Creature.Species.GOBLIN_RAGGED: Color(0.68, 0.74, 0.34),
	Creature.Species.GOBLIN: Color(0.55, 0.62, 0.2),
	Creature.Species.BANDIT: Color(0.45, 0.2, 0.18),
	Creature.Species.COW: Color(0.9, 0.87, 0.82),
	Creature.Species.HORSE: Color(0.45, 0.28, 0.18),
	Creature.Species.PIG: Color(0.9, 0.65, 0.62),
	Creature.Species.ZEBRA: Color(0.85, 0.83, 0.8),
	Creature.Species.LIVING_ARMOR: Color(0.42, 0.45, 0.5),
	Creature.Species.THRESHER: Color(0.85, 0.7, 0.35),
	Creature.Species.LINKMITE: Color(0.4, 0.38, 0.42),
	Creature.Species.SHELLTICK: Color(0.62, 0.2, 0.16),
	Creature.Species.LOCKJAW: Color(0.5, 0.3, 0.16),
	Creature.Species.GLOAMWING: Color(0.35, 0.95, 0.85),
	Creature.Species.BRINEBELL: Color(0.25, 0.8, 0.85),
	Creature.Species.DELVEMAW: Color(0.7, 0.42, 0.25),
	Creature.Species.HOARSKULL: Color(0.55, 0.8, 1.0),
	Creature.Species.MURKCAP: Color(0.95, 0.5, 0.2),
	Creature.Species.BANDIT_CHIEF: Color(0.32, 0.12, 0.12),
}
## Quanto da cor da espécie acende no fim de quem é pintado por vértice (CreatureVanish).
const PAINTED_GLOW: float = 0.5
const ARCHER_COLOR: Color = Color(0.4, 0.5, 0.15)
const SHOWN_NAME_BY_SPECIES: Dictionary[Creature.Species, String] = {
	Creature.Species.BOAR: "Boar",
	Creature.Species.SLIME: "Slime",
	Creature.Species.SLIME_BRUTE: "Great Slime",
	Creature.Species.WOLF: "Wolf",
	Creature.Species.GOBLIN_RAGGED: "Ragged Goblin",
	Creature.Species.GOBLIN: "Goblin",
	Creature.Species.BANDIT: "Bandit",
	Creature.Species.COW: "Cow",
	Creature.Species.HORSE: "Horse",
	Creature.Species.PIG: "Pig",
	Creature.Species.ZEBRA: "Zebra",
	Creature.Species.LIVING_ARMOR: "Living Armor",
	Creature.Species.THRESHER: "Thresher",
	Creature.Species.LINKMITE: "Linkmite",
	Creature.Species.SHELLTICK: "Shelltick",
	Creature.Species.LOCKJAW: "Lockjaw",
	Creature.Species.GLOAMWING: "Gloamwing",
	Creature.Species.BRINEBELL: "Brinebell",
	Creature.Species.DELVEMAW: "Delvemaw",
	Creature.Species.HOARSKULL: "Hoarskull",
	Creature.Species.MURKCAP: "Murkcap",
	Creature.Species.BANDIT_CHIEF: "Bandit Leader",
}
const GUARD_CLIP_BY_GAIT: Dictionary[StringName, StringName] = {
	&"Walk": &"Guard_Walk",
	&"Run": &"Guard_Run",
}
## Quanto acima e abaixo do pé se olha o piso em que o corpo cai (m).
const FLOOR_PROBE: float = 1.0
## A força com que o baque do corpo toca (Destruction.loudness_of): perto de um golpe pesado.
const FALL_ENERGY: float = 500.0
const BODY_FALL_SOUND: AudioStream = preload("res://art/audio/creatures/body_fall.tres")
const BODY_FALL_ENERGY: float = 280.0
const BAR_WIDTH: float = 1.0
const BAR_HEIGHT: float = 0.12
const BAR_ABOVE: float = 0.25
## Metros fora da tela em que a barra ainda é desenhada.
const BAR_CULL_MARGIN: float = 4.0
const NAME_PIXEL_SIZE: float = 0.0009
const CRYSTAL_ABOVE_BAR: float = 0.3
const HEALTH_FULL_COLOR: Color = Color(0.42, 0.8, 0.22)
const HEALTH_HALF_COLOR: Color = Color(0.96, 0.8, 0.18)
const HEALTH_LOW_COLOR: Color = Color(0.88, 0.16, 0.13)
const GREEN_SHARE: float = 0.6
const YELLOW_SHARE: float = 0.3
const RED_SHARE: float = 0.2
const NOTICE_MARK_ABOVE_BAR: float = 0.75
const NOTICE_COLOR: Color = Color(1.0, 0.85, 0.15)
const NOTICE_MARK_SCREEN_SIZE: float = 0.0012
const BAR_SHADER: Shader = preload("res://features/mobs/creature_bar.gdshader")

static var _bar_material: ShaderMaterial


## Caminho do modelo da espécie (cena própria ou glb).
static func model_path_for(species: Creature.Species) -> String:
	var model_name: String = NAME_BY_SPECIES[species]
	var glb_path: String = MODEL_PATH % [model_name, model_name]
	var is_missing: bool = not ResourceLoader.exists(glb_path)

	if is_missing and STAND_IN_BY_SPECIES.has(species):
		return model_path_for(STAND_IN_BY_SPECIES[species])

	return MODEL_PATH_BY_SPECIES.get(species, glb_path)


## Cor da barra para esta parte da vida (0 a 1).
static func health_color(share: float) -> Color:
	var fade: float = smoothstep(YELLOW_SHARE, GREEN_SHARE, share)

	if share <= RED_SHARE:
		return HEALTH_LOW_COLOR

	return HEALTH_HALF_COLOR.lerp(HEALTH_FULL_COLOR, fade)


## Monta a barra de vida e o rótulo do nome sobre top e prende em owner.
static func build_bar(owner: Node3D, bar: MeshInstance3D, name_tag: Label3D, top: float) -> void:
	var quad: QuadMesh = QuadMesh.new()

	if _bar_material == null:
		_bar_material = ShaderMaterial.new()
		_bar_material.shader = BAR_SHADER

	quad.size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	quad.material = _bar_material
	bar.mesh = quad
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position.y = top + BAR_ABOVE
	# O shader segura a barra na borda de cima da tela: sem a folga, ela some antes disso.
	bar.extra_cull_margin = BAR_CULL_MARGIN
	bar.visible = false
	owner.add_child(bar)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.fixed_size = true
	name_tag.pixel_size = NAME_PIXEL_SIZE
	name_tag.font_size = 28
	name_tag.outline_size = 8
	name_tag.no_depth_test = true
	name_tag.position.y = BAR_HEIGHT
	name_tag.offset = Vector2(0.0, 18.0)
	name_tag.visible = false
	bar.add_child(name_tag)


## O "!" amarelo que aparece quando o bicho vê o jogador.
static func make_notice_mark(top: float) -> Label3D:
	var label: Label3D = Label3D.new()

	label.text = "!"
	label.font_size = 96
	label.outline_size = 24
	label.modulate = NOTICE_COLOR
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.fixed_size = true
	label.pixel_size = NOTICE_MARK_SCREEN_SIZE
	label.no_depth_test = true
	label.position.y = top + BAR_ABOVE + NOTICE_MARK_ABOVE_BAR

	return label


## Monta a cápsula provisória da espécie e devolve a altura dela (para a barra).
static func build_capsule(
	owner: Node3D,
	capsule_node: MeshInstance3D,
	material: StandardMaterial3D,
	species: Creature.Species,
	is_archer: bool
) -> Dictionary:
	var size: Vector2 = CreatureStats.BODY_BY_SPECIES[species]
	var is_lying: bool = species in CreatureShape.LYING_SPECIES
	var capsule: CapsuleMesh = CapsuleMesh.new()
	var nose: MeshInstance3D = MeshInstance3D.new()
	var nose_mesh: BoxMesh = BoxMesh.new()
	var top: float = size.x * 2.0 if is_lying else size.y
	var color: Color = ARCHER_COLOR if is_archer else COLOR_BY_SPECIES[species]

	material.albedo_color = color
	capsule.radius = size.x
	capsule.height = maxf(size.y, size.x * 2.0)
	capsule.material = material
	capsule_node.mesh = capsule
	capsule_node.rotation.x = PI * 0.5 if is_lying else 0.0
	capsule_node.position.y = size.x if is_lying else size.y * 0.5
	nose_mesh.size = Vector3.ONE * size.x * 0.5
	nose_mesh.material = material
	nose.mesh = nose_mesh
	nose.position = Vector3(0.0, top * 0.7, size.y * 0.5 if is_lying else size.x)
	owner.add_child(nose)
	owner.add_child(capsule_node)

	return {"top": top, "color": color}


## Acha o esqueleto e o osso da cabeça do modelo (bone -1 sem esqueleto ou sem cabeça).
static func find_head(model: Node3D) -> Dictionary:
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	var skeleton: Skeleton3D

	if skeletons.is_empty():
		return {"skeleton": null, "bone": -1}

	skeleton = skeletons[0] as Skeleton3D

	for bone in skeleton.get_bone_count():
		if skeleton.get_bone_name(bone).to_lower().contains("head"):
			return {"skeleton": skeleton, "bone": bone}

	return {"skeleton": skeleton, "bone": -1}


## Ajusta a altura do modelo para a espécie, tinge o pelo e junta a sombra numa malha só.
static func prepare_model(
	model: Node3D, meshes: Array[GeometryInstance3D], species: Creature.Species
) -> Dictionary:
	var top: float = 0.0
	var model_scale: float = 1.0

	for mesh in meshes:
		top = maxf(top, (mesh.transform * mesh.get_aabb()).end.y)

	# Quem paira diz até onde vai: as peças dele nascem em volta do meio do corpo.
	if model is ArtModel:
		top = (model as ArtModel).top()

	if CreatureStats.HEIGHT_BY_SPECIES.has(species) and top > 0.0:
		model_scale = CreatureStats.HEIGHT_BY_SPECIES[species] / top
		model.scale *= model_scale
		top = CreatureStats.HEIGHT_BY_SPECIES[species]

	CreatureCoat.dye(meshes, species)

	if species == Creature.Species.SLIME_BRUTE:
		BossSheen.wet(meshes)

	SingleShadow.cast_from(model)

	return {"top": top, "scale": model_scale}


## Parado e passos repetem: os modelos da fazenda não trazem os clipes em laço.
static func loop_gaits(player: AnimationPlayer, species: Creature.Species) -> void:
	if species == Creature.Species.SLIME_BRUTE:
		SlimeClips.wear(player, load(ArtBody.BAKED % "slime"))

	for clip in CreatureBody.GAIT_CLIPS.filter(player.has_animation):
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR


## Escolhe o clipe de passo pela velocidade no chão (e de guarda quando rodeando com broquel).
static func gait_clip(
	player: AnimationPlayer, ground_speed: float, walk_speed: float, is_wary: bool
) -> StringName:
	var clip: StringName = CreatureBody.IDLE_CLIP

	if ground_speed > walk_speed * CreatureBody.RUN_SHARE:
		clip = CreatureBody.RUN_CLIP
	elif ground_speed > CreatureBody.STILL_SPEED:
		clip = CreatureBody.WALK_CLIP

	if clip != CreatureBody.IDLE_CLIP and not player.has_animation(clip):
		clip = (
			CreatureBody.WALK_CLIP
			if player.has_animation(CreatureBody.WALK_CLIP)
			else CreatureBody.SLOW_WALK_CLIP
		)

	if is_wary and player.has_animation(GUARD_CLIP_BY_GAIT.get(clip, &"")):
		return GUARD_CLIP_BY_GAIT[clip]

	return clip


## Solta a poeira da queda no chão embaixo de body (FallDust), a do piso em que ele cai.
static func raise_dust(body: Node3D, top: float) -> void:
	var world: Node

	if not body.is_inside_tree():
		return

	world = body.get_tree().current_scene
	FallDust.burst(
		world if world != null else body.get_tree().root,
		body.global_position,
		top * body.global_basis.get_scale().y,
		_is_over_stone(body)
	)


## O barulho do corpo no chão: o fall_sound do modelo (armadura na pedra) ou o baque padrão.
static func sound_the_fall(body: Node3D, model: Node3D) -> AudioStreamPlayer3D:
	if not body.is_inside_tree():
		return null

	if model != null and &"fall_sound" in model and model.fall_sound != null:
		return Destruction.play_sound_at(
			model.fall_sound, body.global_position, FALL_ENERGY, body
		)

	return Destruction.play_sound_at(
		BODY_FALL_SOUND, body.global_position, BODY_FALL_ENERGY, body
	)


## Uma olhada só para o chão, por queda.
static func _is_over_stone(body: Node3D) -> bool:
	var from: Vector3 = body.global_position + Vector3.UP * FLOOR_PROBE
	var hit: Dictionary = body.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			from, body.global_position + Vector3.DOWN * FLOOR_PROBE, Destruction.WORLD_LAYER
		)
	)

	return not hit.is_empty() and GroundSurface.of(hit["collider"]) == GroundSurface.Kind.STONE


## Põe entre as malhas do corpo as armas que model segura: elas entram na mão quando ele entra na
## árvore (BanditModel._ready), depois de o corpo anotar as dele. Sem isto o dono se desfazia e o
## cajado ficava inteiro no chão, até sumir de uma vez.
static func take_in_weapons(model: Node3D, meshes: Array[GeometryInstance3D]) -> void:
	if model == null:
		return

	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh not in meshes and CreatureCinder.is_solid(mesh):
			meshes.append(mesh)


## Inicia o efeito de sumiço (CreatureVanish) sobre body e devolve o nó dele.
static func start_vanish(
	body: Node3D,
	meshes: Array[GeometryInstance3D],
	player: AnimationPlayer,
	top: float,
	done: Callable,
	burned: bool
) -> CreatureVanish:
	var effect: CreatureVanish = CreatureVanish.new()

	effect.is_burned = burned

	if body is CreatureBody:
		effect.painted_glow = COLOR_BY_SPECIES[(body as CreatureBody)._species] * PAINTED_GLOW

	body.add_child(effect)
	effect.play(body, meshes, player, top, done)

	return effect


## A barra ou o cristal aparecem para a câmera agora (ou sem câmera, em teste)?
## Barra e cristal acompanham a cabeça de lado, na mesma altura, só enquanto algum aparece.
## Devolve 1 quando leu a pose da cabeça na CPU (a conta dos testes), 0 quando não precisou.
static func hold_over_head(
	body: Node3D, skeleton: Skeleton3D, bone: int, bar: MeshInstance3D, crystal: KarmaCrystal
) -> int:
	var head: Vector3

	if not should_hold_over_head(body, bone, bar, crystal):
		return 0

	head = body.to_local(skeleton.to_global(skeleton.get_bone_global_pose(bone).origin))

	if bar.visible:
		bar.position = Vector3(head.x, bar.position.y, head.z)

	if crystal != null:
		crystal.position = Vector3(head.x, crystal.position.y, head.z)

	return 1


static func should_hold_over_head(
	body: Node3D, head_bone: int, bar: MeshInstance3D, crystal: KarmaCrystal
) -> bool:
	var camera: Camera3D
	var reach: float = CreatureBody.CRYSTAL_FOLLOW_DISTANCE

	if head_bone < 0:
		return false

	if bar.visible:
		return true

	if crystal == null or not crystal.visible:
		return false

	camera = body.get_viewport().get_camera_3d() if body.is_inside_tree() else null

	if camera == null:
		return true

	return camera.global_position.distance_squared_to(body.global_position) <= reach * reach
