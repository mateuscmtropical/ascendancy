class_name LivingArmorModel
extends BanditModel
## Corpo da armadura viva (Creature.Species.LIVING_ARMOR): a casca oca de
## art/creatures/living_armor/, uma por classe (BODY_BY_ROLE), no esqueleto do herói e com os clipes
## da classe (tools_src/armor_moves.py). Nasce congelada como estátua, de olhos apagados (o Armos do
## Zelda, a Animated Armor do D&D), e fora dos alvos da trava de mira, que a entregaria de longe:
## acorda quando o Creature dela sai do passeio, e então a cabeça se ergue, os braços se armam, os
## olhos acendem em azul-frio e a névoa de dentro escapa (ArmorSoul). De volta ao lugar, congela de
## novo. Estátua de enfeite (is_statue) nunca acorda: o jogador não sabe qual vai se mexer.

const EYES_MATERIAL: String = "M_ArmorEyes"
const VOID_MATERIAL: String = "M_ArmorVoid"
const METALS: Array[String] = ["M_ArmorPlate", "M_ArmorRim"]
## Os amassados e riscos do ferro: a textura de reboco que as casas já carregam.
const DENTS: Texture2D = preload("res://art/town/textures/T_Plaster_Normal.png")
const MOVES_1: AnimationLibrary = preload("res://art/animations/ual1.glb")
const MOVES_2: AnimationLibrary = preload("res://art/animations/ual2.glb")
## Em que pose ela espera: [de onde, clipe, a partir de que instante dele (s)]; sem nenhuma, em pé,
## na pose de estátua da classe (Stand).
const REST_CLIPS: Dictionary[String, Array] = {
	"sit": [MOVES_1, &"Sitting_Idle"],
	# O clipe começa e acaba em pé.
	"kneel": [MOVES_1, &"Fixing_Kneeling", 1.6],
	"crouch": [MOVES_1, &"Crouch_Idle"],
	"attention": [MOVES_1, &"Idle"],
	"slump": [MOVES_2, &"Zombie_Idle"],
	# Caída de vez: o fim do clipe.
	"fallen": [MOVES_1, &"Death01"],
	LAID: [MOVES_2, &"LayToIdle"],
	"lean": [MOVES_2, &"Idle_Rail"],
}
## As de quem caiu de vez: "fallen", de costas, e do jeito da classe dela (armor_falls.py).
const FELLED: String = "felled"
const LYING: Array[String] = ["fallen", FELLED]
## Deitada, mas não morta: acordando, ela se levanta do chão, devagar, e nesse tempo não faz mais
## nada.
const LAID: String = "laid"
const GET_UP_PACE: float = 0.8
const MEND_CLIP: StringName = &"Mend"
const REST_CLIP: StringName = &"Rest"
const ROUSE_CLIP: StringName = &"Rouse"
## Acordada, até aqui (m) do lugar ela ainda está se levantando; dali, já anda.
const STILL_WAKING: float = 0.15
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
## O que a outra mão leva: a assassina, a segunda adaga.
const OFF_BY_ROLE: Dictionary[String, String] = {
	ArmorTactics.WARRIOR: WARRIOR_SHIELD,
	ArmorTactics.ASSASSIN: "adaga",
}
## A adaga do arquivo tem um palmo: na mão de quem tem 2 m ela sumia.
const DAGGER_SIZE: float = 1.3
## O cajado fica em pé no punho, a cabeça do lado do polegar: ao longo do antebraço, como o arquivo
## pede para as outras armas, ele saía pelo cotovelo com a cabeça para trás.
const STAFF_GRIP: Basis = Basis(
	Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0)
)
## Clipe do CreatureBody -> clipe da classe em armor_moves.glb (Warrior_Idle, Mage_Idle...).
const OWN_CLIPS: Dictionary[StringName, String] = {
	&"Idle": "Idle",
	&"Walk": "Walk",
	&"Run": "Run",
	&"Side_L": "Side_L",
	&"Side_R": "Side_R",
	&"Back": "Back",
	&"Hit": "Hit",
	# Cada classe cai do seu jeito (tools_src/armor_falls.py), além do tombo de costas de todos.
	&"Death_B": "Fall",
	ROUSE_CLIP: "Rouse",
}
## Os que só uma classe tem.
const MORE_CLIPS: Dictionary[String, Dictionary] = {
	ArmorTactics.WARRIOR: {&"Block": "Block", CreatureFlinch.BROKEN_CLIP: "Guard_Break"},
	ArmorTactics.ASSASSIN: {&"Prowl": "Prowl"},
	ArmorTactics.MAGE: {MEND_CLIP: "Mend"},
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

## O que se ouve quando o corpo bate no chão (CreatureBodyTables.sound_the_fall).
var fall_sound: AudioStream = preload("res://art/audio/creatures/armor_fall.tres")
## Enfeite da masmorra: fica parada para sempre.
var is_statue: bool = false
## Uma das REST_CLIPS; dada antes de entrar na árvore.
var rest_pose: String = ""
## A classe (ArmorTactics); a do bicho dela, se houver. Vazia, luta como o guerreiro.
var role: String = ""
## O grau dela, que manda no acabamento (ArmorFinish); o do bicho dela, se houver. Null, o do
## arquivo.
var rank: ArmorRank

## O que se vê dos golpes dela; vazio antes do primeiro despertar.
var strikes: ArmorStrikes

var _is_awake: bool = false
## Quanto do brilho os olhos dela têm (ArmorFinish.EYES).
var _eye_share: float = 1.0
## No escuro do véu.
var _is_dim: bool = false
var _eyes: StandardMaterial3D
var _creature: Creature
var _glow: Tween
var _soul: ArmorSoul
## Onde ela acordou.
var _post: Vector3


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

	if rank != null:
		ArmorFinish.wear(_shell_of(_body), rank.grade)
		_eye_share = ArmorFinish.EYES[rank.grade]

	_eyes = _own_eyes()
	_eyes.emission = EYES_COLOR
	_eyes.emission_energy_multiplier = 0.0
	_animation_player.get_animation_library(&"").add_animation(REST_CLIP, _rest_clip())
	_take_rest_pose(0.0)
	_animation_player.advance(0.0)
	_animation_player.active = false
	_offer_to_lock(false)
	set_process(not is_statue)

	if _creature != null:
		_creature._body._gait = ArmorGait.of_role(role, _creature._body)


## A arma, a mão esquerda e os clipes da classe.
func _arm_for_role() -> void:
	if _creature != null and _creature.tactics != null:
		role = _creature.tactics.role
		rest_pose = _creature.tactics.rest_pose
		rank = _creature.tactics.rank
		if rank != null:
			fall_sound = KeepSounds.bank("armor_fall")

	main_weapon = MAIN_BY_ROLE.get(role, main_weapon)
	off_weapon = OFF_BY_ROLE.get(_worn_role(), "")
	weapon_size = DAGGER_SIZE if role == ArmorTactics.ASSASSIN else 1.0
	main_grip = STAFF_GRIP if role == ArmorTactics.MAGE else main_grip
	# O passo de broquel erguido do bandido não é de nenhuma delas (ArmorGait).
	clip_sources.erase(&"Guard_Walk")
	clip_sources.erase(&"Guard_Run")

	for clips: Dictionary in [OWN_CLIPS, MORE_CLIPS.get(_worn_role(), {})]:
		for clip: StringName in clips:
			clip_sources[clip] = &"armor/" + _own_clip(clips[clip])


## A classe de que ela se veste: sem nenhuma, a do guerreiro.
func _worn_role() -> String:
	return role if BODY_BY_ROLE.has(role) else ArmorTactics.WARRIOR


## O nome de um clipe desta classe em armor_moves.glb.
func _own_clip(clip: String) -> StringName:
	return StringName("%s_%s" % [_worn_role().capitalize(), clip])


## CreatureBody guarda os nós de desenho e cabeça e prepara a sombra antes de entrar na árvore.
## Troca só o recurso da casca: esses nós, a pele, o esqueleto e as pegadas continuam os mesmos.
func _dress_for_role() -> void:
	var shell: MeshInstance3D = _shell_of(_body)
	var caster_path: NodePath = NodePath(str(shell.name) + SingleShadow.SHADOW_NAME_SUFFIX)
	var caster: MeshInstance3D = shell.get_parent().get_node_or_null(caster_path)

	shell.mesh = _mesh_for_role(_worn_role())

	if caster != null:
		caster.mesh = SingleShadow.joined_mesh_of(shell.mesh)


## O nível que tem estas armaduras chama isto na montagem, antes de os guardas aparecerem.
static func prepare_role_shells() -> void:
	BODY_BY_ROLE.keys().map(prepare_role_shell)


static func prepare_role_shell(variant: String) -> void:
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


func _process(_delta: float) -> void:
	var is_called: bool

	if is_statue or _creature == null or _creature.vitals.is_dead():
		return

	is_called = _creature.mood() != Creature.Mood.WANDER

	if is_called != _is_awake:
		_shed_veil()
		_rouse(is_called)
	elif _is_awake and not _is_dim and not _glow.is_running():
		_eyes.emission_energy_multiplier = (
			lerpf(EYES_GLOW, EYES_FERVOR, _soul.fervor()) * _eye_share
		)

	# Acordada por um golpe, ela não espera acabar de se levantar para ir: as pernas são do passo.
	if (
		_animation_player.current_animation == ROUSE_CLIP
		and _creature.global_position.distance_to(_post) > STILL_WAKING
	):
		_creature._body._is_busy = false


func _rest_clip() -> Animation:
	var own: String = "Fall" if rest_pose == FELLED else "Stand"
	var clip: Array = REST_CLIPS.get(rest_pose, [LIBRARIES[&"armor"], _own_clip(own)])

	return (clip[0] as AnimationLibrary).get_animation(clip[1])


## A pose de espera, em blend segundos. O passo do CreatureBody não toca por cima dela.
func _take_rest_pose(blend: float) -> void:
	_animation_player.play(REST_CLIP, blend)

	# Caída: o fim do clipe.
	if rest_pose in LYING:
		_animation_player.seek(_animation_player.current_animation_length - 0.02, true)
	elif REST_CLIPS.get(rest_pose, []).size() > 2:
		_animation_player.seek(REST_CLIPS[rest_pose][2], true)

	if _creature != null:
		_creature._body._is_busy = true


## Acorda (is_up) ou volta a ser estátua.
func _rouse(is_up: bool) -> void:
	_is_awake = is_up
	_animation_player.active = true
	_stir_soul(is_up)
	_offer_to_lock(is_up)

	if is_up:
		_rise()
		if is_inside_tree():
			var sound := KeepSounds.pick(_creature, "armor_rise", fall_sound)
			Destruction.play_sound_at(sound, global_position, 45.0, self).pitch_scale = (
				0.78 if sound == fall_sound else 1.0
			)
	else:
		_take_rest_pose(WAKE_SECONDS)

	if _glow != null:
		_glow.kill()

	_glow = create_tween()
	_glow.tween_property(
		_eyes, "emission_energy_multiplier", EYES_GLOW * _eye_share * float(is_up), WAKE_SECONDS
	)

	if not is_up:
		_glow.tween_callback(func() -> void: _animation_player.active = false)


## Ao voltar a ser estátua ninguém fica sumida no posto.
func _shed_veil() -> void:
	var veil: ShadowVeil = (
		_creature._body.get_node_or_null(NodePath(ShadowVeil.NODE_NAME)) as ShadowVeil
	)

	if veil != null:
		veil.tear()


## Da pose de espera à guarda. Quem foi acordada por um golpe já está no tranco dele.
func _rise() -> void:
	_post = global_position if _creature == null else _creature.global_position

	if rest_pose == LAID:
		_get_up()

		return

	if CreatureFlinch.is_reacting(_animation_player):
		return

	_animation_player.speed_scale = 1.0
	_animation_player.play(ROUSE_CLIP, 0.0 if rest_pose.is_empty() else WAKE_SECONDS)


## Do chão, mesmo que um golpe a tenha acordado: até acabar de se levantar ela não anda nem ataca.
func _get_up() -> void:
	_animation_player.speed_scale = GET_UP_PACE
	_animation_player.play(REST_CLIP)
	_animation_player.seek(0.0, true)

	if _creature != null:
		_creature._stun = maxf(
			_creature._stun, _animation_player.current_animation_length / GET_UP_PACE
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
			ArmorWard.give(_creature, self)
			_creature.vitals.died.connect(_soul.leave)

	if is_up:
		_soul.wake()
	else:
		_soul.sleep()


## Sumida no véu (ShadowVeil), os olhos e a luz de dentro apagam; de volta, acendem num clarão.
func dim(is_dark: bool) -> void:
	if _soul == null:
		return

	if _glow != null:
		_glow.kill()

	_eyes.emission_energy_multiplier = 0.0 if is_dark else EYES_FERVOR * _eye_share
	_is_dim = is_dark

	if is_dark:
		_soul.leave()
	else:
		_soul.wake()


## Dormindo, não é alvo da trava nem mostra o cristal vermelho sobre a cabeça (indistinguível de
## uma estátua de enfeite até acordar).
func _offer_to_lock(is_offered: bool) -> void:
	if _creature == null:
		return

	if is_offered:
		_creature._body.add_to_group(TargetLock.GROUP)
	else:
		_creature._body.remove_from_group(TargetLock.GROUP)

	if _creature._body._crystal != null:
		_creature._body._crystal.visible = is_offered and not _creature.vitals.is_dead()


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
