class_name LivingArmorModel
extends BanditModel
## Corpo da armadura viva (Creature.Species.LIVING_ARMOR): a casca oca de
## art/creatures/living_armor/, uma por classe (BODY_BY_ROLE), no esqueleto do herói e com os clipes
## do bandido. Nasce congelada na guarda e de olhos apagados, como estátua (o Armos do Zelda, a
## Animated Armor do D&D), e fora dos alvos da trava de mira, que a entregaria de longe: acorda
## quando o Creature dela sai do passeio, e então anima, os olhos acendem em azul-frio e a névoa de
## dentro escapa (ArmorSoul). De volta ao lugar, congela de novo. Estátua de enfeite
## (is_statue) nunca acorda: o jogador não sabe qual vai se mexer.

const EYES_MATERIAL: String = "M_ArmorEyes"
const VOID_MATERIAL: String = "M_ArmorVoid"
const METALS: Array[String] = ["M_ArmorPlate", "M_ArmorRim"]
## Os amassados e riscos do ferro: a textura de reboco que as casas já carregam.
const DENTS: Texture2D = preload("res://art/town/textures/T_Plaster_Normal.png")
const MOVES_1: AnimationLibrary = preload("res://art/animations/ual1.glb")
const MOVES_2: AnimationLibrary = preload("res://art/animations/ual2.glb")
## Em que pose ela espera, além da guarda ("").
const REST_CLIPS: Dictionary[String, Array] = {
	"sit": [MOVES_1, &"Sitting_Idle"],
	"kneel": [MOVES_1, &"Fixing_Kneeling"],
	"crouch": [MOVES_1, &"Crouch_Idle"],
	"attention": [MOVES_1, &"Idle"],
	"slump": [MOVES_2, &"Zombie_Idle"],
	# Caída de vez: o fim do clipe.
	"fallen": [MOVES_1, &"Death01", true],
	"lean": [MOVES_2, &"Idle_Rail"],
}
const MEND_CLIP: StringName = &"Mend"
## Com que cada classe luta (ArmorTactics) e os clipes dela no lugar dos da espada com broquel. A
## besta e o cajado são de tools_src/build_armor_arms.py, feitos para os clipes de mira e de magia.
const MAIN_BY_ROLE: Dictionary[String, String] = {
	ArmorTactics.WARRIOR: "espada_longa",
	ArmorTactics.ASSASSIN: "adaga",
	ArmorTactics.ARCHER: "besta",
	ArmorTactics.MAGE: "cajado",
}
## A casca de cada classe. Estátua sem classe é guerreiro.
const BODY_BY_ROLE: Dictionary[String, String] = {
	ArmorTactics.WARRIOR: "res://art/creatures/living_armor/living_armor_warrior.glb",
	ArmorTactics.ASSASSIN: "res://art/creatures/living_armor/living_armor_assassin.glb",
	ArmorTactics.ARCHER: "res://art/creatures/living_armor/living_armor_archer.glb",
	ArmorTactics.MAGE: "res://art/creatures/living_armor/living_armor_mage.glb",
}
const FREE_CLIPS: Dictionary[StringName, StringName] = {
	&"Idle": &"melee/Sword_Idle_Free",
	&"Walk": &"melee/Walk_Armed_Free",
	&"Run": &"melee/Run_Armed_Free",
	&"Hit": &"melee/Hit_Free",
}
const CLIPS_BY_ROLE: Dictionary[String, Dictionary] = {
	ArmorTactics.ASSASSIN:
	{
		&"Guard_Walk": &"ual1/Crouch_Fwd",
		&"Guard_Run": &"ual1/Crouch_Fwd",
		&"Attack_Heavy": &"melee/Heavy_Thrust_Free",
	},
	ArmorTactics.ARCHER: {&"Idle": &"ual1/Pistol_Idle", &"Shoot": &"ual1/Pistol_Shoot"},
	ArmorTactics.MAGE:
	{
		&"Idle": &"melee/Idle_Armed_Free",
		&"Shoot": &"ual1/Spell_Simple_Shoot",
		MEND_CLIP: &"ual1/Spell_Simple_Idle",
	},
}
## O escudo da ordem, no lugar do broquel de madeira do bandido.
const WARRIOR_SHIELD: String = "escudo_do_juramento"
## Azul fundo e força baixa: a cor clara do arquivo, acesa a 6, saía branca na tela.
const EYES_COLOR: Color = Color(0.02, 0.17, 1.0)
const EYES_GLOW: float = 4.0
const EYES_FERVOR: float = 9.0
const WAKE_SECONDS: float = 0.5
## O pano quase preto destas duas era uma mancha de longe: a luz de borda (força, tinta) desenha o
## contorno e as dobras. A da arqueira é menor: inteira, a calça dela saía cinza clara.
const CLOTH_MATERIAL: String = "M_ArmorCloth"
const RIM_LIT: Dictionary[String, Vector2] = {
	ArmorTactics.ASSASSIN: Vector2(0.4, 0.3),
	ArmorTactics.ARCHER: Vector2(0.25, 0.3),
}
## As pedras das costas da maga e o losango da assassina acendem com os olhos: só conta como olho o
## que está acima disto (m).
const FACE_FROM: float = 1.5

## Uma ArrayMesh compartilhada por visual, não uma malha nova para cada criatura.
static var _shell_by_role: Dictionary[String, Mesh] = {}
## O meio dos olhos de cada casca, na pose de descanso: de lá saem a luz e a névoa (ArmorSoul).
static var _eyes_by_shell: Dictionary[Mesh, Vector3] = {}

## Enfeite da masmorra: fica parada para sempre.
var is_statue: bool = false
## Uma das REST_CLIPS; dada antes de entrar na árvore.
var rest_pose: String = ""
## A classe (ArmorTactics); a do bicho dela, se houver. Vazia, luta como o guerreiro.
var role: String = ""

## O que se vê dos golpes dela; vazio antes do primeiro despertar.
var strikes: ArmorStrikes

var _is_awake: bool = false
var _eyes: StandardMaterial3D
var _creature: Creature
var _glow: Tween
var _soul: ArmorSoul


func _init() -> void:
	main_weapon = "espada_longa"
	off_weapon = WARRIOR_SHIELD
	has_own_clips = true


func _ready() -> void:
	_creature = _find_creature()
	_arm_for_role()
	_dress_for_role()
	super._ready()
	_body.find_children("*", "MeshInstance3D", true, false).filter(_is_shell).map(_weather)
	_eyes = _own_eyes()
	_eyes.emission = EYES_COLOR

	if role == ArmorTactics.MAGE:
		_play_mending_once()

	_eyes.emission_energy_multiplier = 0.0

	if REST_CLIPS.has(rest_pose):
		_take_rest_pose(REST_CLIPS[rest_pose])

	_animation_player.advance(0.0)
	_animation_player.active = false
	_offer_to_lock(false)
	set_process(not is_statue)


## A arma, a mão esquerda e os clipes da classe.
func _arm_for_role() -> void:
	if _creature != null and _creature.tactics != null:
		role = _creature.tactics.role
		rest_pose = _creature.tactics.rest_pose

	main_weapon = MAIN_BY_ROLE.get(role, main_weapon)

	if CLIPS_BY_ROLE.has(role):
		off_weapon = ""
		clip_sources.merge(FREE_CLIPS, true)
		clip_sources.merge(CLIPS_BY_ROLE[role], true)


## CreatureBody guarda os nós de desenho e cabeça e prepara a sombra antes de entrar na árvore.
## Troca só o recurso da casca: esses nós, a pele, o esqueleto e as pegadas continuam os mesmos.
func _dress_for_role() -> void:
	var worn: String = role if BODY_BY_ROLE.has(role) else ArmorTactics.WARRIOR
	var shell: MeshInstance3D = _shell_of(_body)
	var caster_path: NodePath = NodePath(str(shell.name) + SingleShadow.SHADOW_NAME_SUFFIX)
	var caster: MeshInstance3D = shell.get_parent().get_node_or_null(caster_path)

	shell.mesh = _mesh_for_role(worn)

	if caster != null:
		caster.mesh = SingleShadow.joined_mesh_of(shell.mesh)


## O nível que tem estas armaduras chama isto na montagem, antes de os guardas aparecerem.
static func prepare_role_shells() -> void:
	for variant: String in BODY_BY_ROLE:
		SingleShadow.joined_mesh_of(_mesh_for_role(variant))
		_eyes_of(_mesh_for_role(variant))


static func _mesh_for_role(variant: String) -> Mesh:
	if not _shell_by_role.has(variant):
		var source: Node3D = keep_scene(BODY_BY_ROLE[variant]).instantiate() as Node3D

		_shell_by_role[variant] = _shell_of(source).mesh
		source.free()

	return _shell_by_role[variant]


static func _eyes_of(shell: Mesh) -> Vector3:
	if not _eyes_by_shell.has(shell):
		for surface in shell.get_surface_count():
			if shell.surface_get_material(surface).resource_name == EYES_MATERIAL:
				var points: PackedVector3Array = shell.surface_get_arrays(surface)[
					Mesh.ARRAY_VERTEX
				]
				var in_face: Array = Array(points).filter(
					func(point: Vector3) -> bool: return point.y > FACE_FROM
				)
				var box: AABB = AABB(in_face[0], Vector3.ZERO)

				for point: Vector3 in in_face:
					box = box.expand(point)

				_eyes_by_shell[shell] = box.get_center()

	return _eyes_by_shell[shell]


## Cada arquivo de corpo tem uma só malha com pele e materiais; a sombra juntada não os tem.
static func _shell_of(body: Node3D) -> MeshInstance3D:
	for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if _is_shell(part):
			return part

	return null


## A conjuração da cura toca uma vez só: em laço, o corpo ficava ocupado para sempre.
func _play_mending_once() -> void:
	var library: AnimationLibrary = _animation_player.get_animation_library(&"")
	var mending: Animation = library.get_animation(MEND_CLIP).duplicate()

	mending.loop_mode = Animation.LOOP_NONE
	library.remove_animation(MEND_CLIP)
	library.add_animation(MEND_CLIP, mending)


func _process(_delta: float) -> void:
	var is_called: bool

	if is_statue or _creature == null or _creature.vitals.is_dead():
		return

	is_called = _creature.mood() != Creature.Mood.WANDER

	if is_called != _is_awake:
		_rouse(is_called)
	elif _is_awake and not _glow.is_running():
		_eyes.emission_energy_multiplier = lerpf(EYES_GLOW, EYES_FERVOR, _soul.fervor())


func _take_rest_pose(clip: Array) -> void:
	_animation_player.get_animation_library(&"").add_animation(
		&"Rest", (clip[0] as AnimationLibrary).get_animation(clip[1])
	)
	_animation_player.play(&"Rest")

	if clip.size() > 2:
		_animation_player.seek(_animation_player.current_animation_length - 0.02, true)


## Acorda (is_up) ou volta a ser estátua.
func _rouse(is_up: bool) -> void:
	_is_awake = is_up
	_animation_player.active = is_up

	_stir_soul(is_up)

	if is_up and _animation_player.current_animation == "Rest":
		_animation_player.play(&"Idle", WAKE_SECONDS)

	_offer_to_lock(is_up)

	if _glow != null:
		_glow.kill()

	_glow = create_tween()
	_glow.tween_property(
		_eyes, "emission_energy_multiplier", EYES_GLOW if is_up else 0.0, WAKE_SECONDS
	)


## A luz e a névoa de dentro nascem no primeiro despertar: dormindo, a armadura não custa nada.
func _stir_soul(is_up: bool) -> void:
	if _soul == null:
		if not is_up:
			return

		_soul = ArmorSoul.inside(_body, _eyes_of(_shell_of(_body).mesh))

		if _creature != null:
			_soul.is_striking = _creature._artist.is_striking
			strikes = ArmorStrikes.arm(_creature, self)
			_creature.vitals.died.connect(_soul.leave)

	if is_up:
		_soul.wake()
	else:
		_soul.sleep()


## Dormindo, não é alvo da trava.
func _offer_to_lock(is_offered: bool) -> void:
	if _creature == null:
		return

	if is_offered:
		_creature._body.add_to_group(TargetLock.GROUP)
	else:
		_creature._body.remove_from_group(TargetLock.GROUP)


func is_awake() -> bool:
	return _is_awake


## A casca, e não as armas presas nas mãos nem a malha só de sombra (SingleShadow), que tem o
## esqueleto mas nenhum material.
static func _is_shell(mesh: MeshInstance3D) -> bool:
	return mesh.skin != null and mesh.mesh.surface_get_material(0) != null


## O material é um só para todas as armaduras (o do arquivo): amassa o ferro e apaga o fundo do
## elmo, que com luz de frente saía cinza.
func _weather(mesh: MeshInstance3D) -> void:
	for surface in mesh.mesh.get_surface_count():
		var look: StandardMaterial3D = mesh.mesh.surface_get_material(surface)

		if look.resource_name in METALS:
			# O importador só liga isto da segunda superfície em diante.
			look.vertex_color_use_as_albedo = true
			look.normal_enabled = true
			# O relevo é o do arquivo; a casca que vier sem ele fica com os amassados comuns.
			if look.normal_texture == null:
				look.normal_texture = DENTS
		elif look.resource_name == CLOTH_MATERIAL and RIM_LIT.has(role):
			look.rim_enabled = true
			look.rim = RIM_LIT[role].x
			look.rim_tint = RIM_LIT[role].y
		elif look.resource_name == VOID_MATERIAL:
			look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			look.albedo_color = Color.BLACK


## O bicho que veste este corpo (Creature > CreatureBody > elevação > modelo), se houver.
func _find_creature() -> Creature:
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
