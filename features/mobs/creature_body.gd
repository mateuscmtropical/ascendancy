class_name CreatureBody
extends Node3D
## O corpo do bicho de luta (Creature): o modelo da espécie (art/creatures/<espécie>/<espécie>.glb,
## virado para +Z, pés na origem, clipes Idle, Walk, Run, Attack, Hit, Death e, no goblin, Shoot),
## a cena de MODEL_PATH_BY_SPECIES (o bandido, com Block) ou, enquanto não há modelo, uma cápsula
## na cor da espécie (deitada nos de quatro patas) com um focinho mostrando a frente. Em cima, a
## barra de vida (aparece por BAR_SECONDS depois de apanhar, ou enquanto o bicho é o alvo travado,
## com o triângulo dourado); no golpe, o branco; no aviso do
## ataque, o clipe Attack (a cápsula recua e treme); na morte, some num efeito (CreatureVanish).
## Entra no grupo dos alvos da trava de mira (TargetLock) e sai dele ao morrer.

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
}
## Corpo montado em cena própria em vez do glb da espécie.
const MODEL_PATH_BY_SPECIES: Dictionary[Creature.Species, String] = {
	Creature.Species.BANDIT: "res://features/mobs/bandit_model.tscn",
	Creature.Species.COW: "res://art/town/farm/animals/cow.gltf",
	Creature.Species.HORSE: "res://art/town/farm/animals/horse.gltf",
	Creature.Species.PIG: "res://art/town/farm/animals/pig.gltf",
	Creature.Species.ZEBRA: "res://art/town/farm/animals/zebra.gltf",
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
}
const ARCHER_COLOR: Color = Color(0.4, 0.5, 0.15)
const IDLE_CLIP: StringName = &"Idle"
const WALK_CLIP: StringName = &"Walk"
const RUN_CLIP: StringName = &"Run"
## O andar da vaca, do cavalo e da zebra, que não têm Walk.
const SLOW_WALK_CLIP: StringName = &"WalkSlow"
const GAIT_CLIPS: Array[StringName] = [IDLE_CLIP, WALK_CLIP, RUN_CLIP, SLOW_WALK_CLIP]
const ATTACK_CLIP: StringName = &"Attack"
## O golpe pesado de quem tem clipe próprio (o bandido), e quando ele acerta no clipe (s).
const HEAVY_CLIP: StringName = &"Attack_Heavy"
const HEAVY_CLIP_HIT_SECONDS: float = 1.0
const HIT_CLIP: StringName = &"Hit"
## O recuo do golpe leva isto, rápido no começo e freando (nos Souls e no Monster Hunter o inimigo
## desliza de 0,2 a 0,4 s dentro do tranco; antes o bicho mudava de lugar num quadro só).
const PUSH_SECONDS: float = 0.25
## As mortes de cada bicho (pedido do dono: duas ou três, com movimento de verdade).
const DEATH_CLIPS: Array[StringName] = [&"Death", &"Death_B", &"Death_C"]
## Caído, o corpo fica quieto no chão isto antes de sumir: sumia assim que tocava o chão (revisão
## de 13/12, contra o Assassin's Creed, onde o javali fica deitado). Número do Claude.
const CORPSE_SECONDS: float = 2.0
const SHOOT_CLIP: StringName = &"Shoot"
const BLOCK_CLIP: StringName = &"Block"
## O passo de quem espera a vez em guarda (o bandido rodeando, de broquel erguido), por passo comum.
const GUARD_CLIP_BY_GAIT: Dictionary[StringName, StringName] = {
	WALK_CLIP: &"Guard_Walk",
	RUN_CLIP: &"Guard_Run",
}
## Passo: acima de RUN_SHARE x o passeio, corrida; abaixo de STILL_SPEED, parado.
const RUN_SHARE: float = 1.6
const STILL_SPEED: float = 0.1
const BLEND_SECONDS: float = 0.15
const FLASH_SECONDS: float = 0.12
## O branco do golpe: véu fino e borda acesa (creature_flash.gdshader), não um recorte branco
## chapado.
const FLASH_SHADER: Shader = preload("res://features/mobs/creature_flash.gdshader")
const BAR_SECONDS: float = 6.0
const BAR_WIDTH: float = 1.0
const BAR_HEIGHT: float = 0.12
const BAR_ABOVE: float = 0.25
## O nome do bicho sobre a barra do alvo travado (revisão de 13/12: barra pequena e sem nome), em
## inglês como o resto do jogo. Tamanho na tela: número do Claude, dono não escolheu.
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
}
const NAME_PIXEL_SIZE: float = 0.0009
## O cristal do carma (KarmaCrystal) flutua este tanto acima da barra; bandidos já nascem matadores.
const CRYSTAL_ABOVE_BAR: float = 0.3
const BANDIT_KILLS: int = 6
## Cor da vida na barra: verde até GREEN_SHARE, amarelando ao descer (amarela inteira em
## YELLOW_SHARE) e vermelha de RED_SHARE para baixo (o pedido do dono para inimigos e aliados).
const HEALTH_FULL_COLOR: Color = Color(0.42, 0.8, 0.22)
const HEALTH_HALF_COLOR: Color = Color(0.96, 0.8, 0.18)
const HEALTH_LOW_COLOR: Color = Color(0.88, 0.16, 0.13)
const GREEN_SHARE: float = 0.6
const YELLOW_SHARE: float = 0.3
const RED_SHARE: float = 0.2
## O susto ao ver o jogador (Creature.NOTICE_SECONDS): o "!" amarelo acima do cristal e o corpo
## empinando para trás e voltando.
const NOTICE_MARK_ABOVE_BAR: float = 0.75
const NOTICE_COLOR: Color = Color(1.0, 0.85, 0.15)
## Tamanho do "!" visto como se estivesse a 1 m (fixed_size): uns 7% da altura da tela (75 px em
## 1080). A 0,0008 media 50 px na gravação de 14/12. Número do Claude, dono não escolheu.
const NOTICE_MARK_SCREEN_SIZE: float = 0.0012
const NOTICE_REAR: float = -0.3
const SHAKE_DEPTH: float = 0.15
const SHAKE_RATE: float = 40.0
## Metros fora da tela em que a barra ainda é desenhada.
const BAR_CULL_MARGIN: float = 4.0
const BAR_SHADER: Shader = preload("res://features/mobs/creature_bar.gdshader")
const MARK_SHADER: Shader = preload("res://features/mobs/blow_mark.gdshader")

static var _bar_material: ShaderMaterial
static var _flash_material: ShaderMaterial
## Seguram os modelos já abertos: sem isto o último bicho da espécie a sumir os levava, e o próximo
## bando lia tudo do disco de novo (100 ms; bandido, mais de 1 s).
static var _scenes_in_use: Dictionary[String, PackedScene] = {}

## Another model for this one body (the cart horse wears its harness); empty, the species' own.
var model_path: String = ""

var _color: Color
var _flash_seconds: float = 0.0
var _bar_seconds: float = 0.0
var _windup_seconds: float = 0.0
var _seconds: float = 0.0
var _capsule: MeshInstance3D = MeshInstance3D.new()
var _material: StandardMaterial3D = StandardMaterial3D.new()
var _bar: MeshInstance3D = MeshInstance3D.new()
var _name_tag: Label3D = Label3D.new()
var _crystal: KarmaCrystal
## O osso da cabeça do modelo (-1 sem esqueleto ou sem cabeça): barra e cristal ficam sobre ele.
var _head_skeleton: Skeleton3D
var _head_bone: int = -1
var _model: Node3D
var _animation_player: AnimationPlayer
var _meshes: Array[GeometryInstance3D] = []
## Clipe de uma vez (Attack, Hit, Shoot) tocando: o passo não troca por cima dele.
var _is_busy: bool = false
var _push_tween: Tween
var _is_flash_shown: bool = false
## A marca do golpe (BlowMark): o material é só deste corpo, o lugar e o plano dela ficam guardados
## no espaço dele (o corpo desliza e tomba com a marca), e o Tween a apaga.
var _mark_material: ShaderMaterial
var _mark_center: Vector3
var _mark_normal: Vector3
var _mark_tween: Tween
var _is_mark_shown: bool = false
var _is_marked: bool = false
## A vida que a barra mostra (-1 = nenhuma ainda).
var _shown_fill: float = -1.0
var _draw_requests: int = 0
var _top: float = 0.0
var _notice_mark: Label3D
var _notice_seconds: float = 0.0
var _species: Creature.Species
## Tamanho do modelo contra o original, sem o do bando (Creature.size, a escala deste nó);
## a passada dos clipes cresce com os dois (CreatureStride).
var _model_scale: float = 1.0
## Nome do arquivo do modelo vestido (CreatureStride.CLIP_SPEED_BY_MODEL).
var _model_name: String = ""
## O modelo em pé, como foi posto: o tranco (CreatureFlinch) entorta a partir daqui.
var _model_rest: Transform3D
var _flinch_tween: Tween
## Carrega o modelo: o bote com salto (CreatureLeap) o levanta do chão.
var _lift: Node3D = Node3D.new()
var _leap_tween: Tween


func build(species: Creature.Species, is_archer: bool) -> void:
	var path: String = model_path if model_path != "" else model_path_for(species)
	var top: float = 0.0

	if ResourceLoader.exists(path):
		_scenes_in_use[path] = load(path)
		top = _build_model(_scenes_in_use[path], species)

	_species = species
	_model_name = path.get_file().get_basename() if _model != null else ""

	if _model == null:
		top = _build_capsule(species, is_archer)
	else:
		_capsule.visible = false
		add_child(_capsule)

	_top_off(top, BANDIT_KILLS if species == Creature.Species.BANDIT else 0)
	_name_tag.text = SHOWN_NAME_BY_SPECIES[species]


func has_model() -> bool:
	return _model != null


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


## Alvo travado: a barra fica à mostra (o ponto branco do alvo é do TargetLock, LockDot).
func mark(is_marked: bool) -> void:
	if is_marked == _is_marked:
		return

	_is_marked = is_marked
	_name_tag.visible = is_marked
	_bar.visible = _bar_seconds > 0.0 or is_marked
	_draw_requests += 1


## Altura do corpo (no espaço dele): onde vai a barra, o peito do ponto da trava.
func height() -> float:
	return _top


## Quanto o bote (CreatureLeap) tirou o modelo do lugar, no espaço do corpo: o ponto da trava sobe
## junto com o lobo no salto.
func lift_offset() -> Vector3:
	return _lift.position


func is_marked() -> bool:
	return _is_marked


func is_bar_shown() -> bool:
	return _bar.visible


## Apanhou: o branco e o clipe Hit; segurado no broquel (is_blocked), o clipe Block e sem branco.
## Com mark (o golpe de corpo do jogador, fora do modo BlowMark.Mode.COMO_HOJE) o branco encurta
## ou some e a marca vermelha do golpe fica no corpo.
func show_hit(is_blocked: bool = false, mark: BlowMark = null) -> void:
	_flash_seconds = 0.0 if is_blocked else FLASH_SECONDS
	_bar_seconds = BAR_SECONDS

	if mark != null and not is_blocked:
		_flash_seconds = BlowMark.flash_seconds()
		_show_mark(mark)

	if _windup_seconds <= 0.0:
		_play_once(BLOCK_CLIP if is_blocked else HIT_CLIP)


## Atordoado: o aviso para (a cápsula sossega) e o corpo toca o tranco do golpe.
func stagger() -> void:
	_windup_seconds = 0.0
	_leap_tween = CreatureLeap.drop(_lift, _leap_tween)
	_play_once(HIT_CLIP)


## Aviso do golpe por seconds: o clipe Attack (a antecipação dele é o aviso) ou a cápsula tremendo.
## speed < 1 é o golpe pesado: o clipe dele ou, sem um, o Attack esticado para o aviso longo.
func wind_up(seconds: float, speed: float = 1.0) -> void:
	_windup_seconds = seconds
	_leap_tween = CreatureLeap.play(_lift, _leap_tween, seconds, _species)

	if speed < 1.0 and _animation_player != null and _animation_player.has_animation(HEAVY_CLIP):
		_play_once(HEAVY_CLIP, HEAVY_CLIP_HIT_SECONDS / seconds)

		return

	_play_once(ATTACK_CLIP, speed)


## Viu o jogador: o "!" por seconds e o corpo empina e volta.
func notice(seconds: float) -> void:
	var rear: Tween = create_tween().set_trans(Tween.TRANS_QUAD)

	if _notice_mark == null:
		_notice_mark = Label3D.new()
		_notice_mark.text = "!"
		_notice_mark.font_size = 96
		_notice_mark.outline_size = 24
		_notice_mark.modulate = NOTICE_COLOR
		_notice_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		# Do mesmo tamanho na tela a qualquer distância e por cima do capim, como o "!" do Zelda:
		# a 14-20 m o de tamanho de mundo virava um ponto (revisão de 13/12, F18).
		_notice_mark.fixed_size = true
		_notice_mark.pixel_size = NOTICE_MARK_SCREEN_SIZE
		_notice_mark.no_depth_test = true
		_notice_mark.position.y = _top + BAR_ABOVE + NOTICE_MARK_ABOVE_BAR
		add_child(_notice_mark)

	_notice_seconds = seconds
	_notice_mark.visible = true
	rear.tween_property(self, "rotation:x", NOTICE_REAR, seconds * 0.25).set_ease(Tween.EASE_OUT)
	rear.tween_property(self, "rotation:x", 0.0, seconds * 0.5).set_ease(Tween.EASE_IN_OUT)


func is_notice_shown() -> bool:
	return _notice_mark != null and _notice_mark.visible


func shoot() -> void:
	_play_once(SHOOT_CLIP)


## Cada quadro: o passo pela velocidade no chão (em guarda, is_wary, o passo de broquel erguido de
## quem tem um), o branco do golpe, a barra e o tremor da cápsula.
## Cor, contorno branco, barra e tremor só vão à placa quando mudam: cada um é um pedido ao
## servidor de desenho, e com o bando inteiro vivo eram centenas por quadro sem nada mudar.
func follow(
	delta: float, health_share: float, ground_speed: float, walk_speed: float, is_wary: bool = false
) -> void:
	var is_flashing: bool = _flash_seconds > 0.0
	var is_shaking: bool = _windup_seconds > 0.0

	_seconds += delta
	_flash_seconds = maxf(_flash_seconds - delta, 0.0)
	_bar_seconds = maxf(_bar_seconds - delta, 0.0)
	_windup_seconds = maxf(_windup_seconds - delta, 0.0)
	_notice_seconds = maxf(_notice_seconds - delta, 0.0)

	if _notice_mark != null and _notice_mark.visible and _notice_seconds <= 0.0:
		_notice_mark.visible = false

	_bar.visible = _bar_seconds > 0.0 or _is_marked
	_show_fill(health_share)
	_show_flash(is_flashing)
	_pace(ground_speed, walk_speed, is_wary)
	_hold_over_head()

	if is_shaking or _capsule.position.z != 0.0:
		_capsule.position.z = (
			-SHAKE_DEPTH * absf(sin(_seconds * SHAKE_RATE)) * signf(_windup_seconds)
		)


## Barra e cristal acompanham a cabeça de lado, na mesma altura: ficavam sobre a origem do corpo e
## pareciam soltos quando o bandido se inclinava (revisão de 13/12).
func _hold_over_head() -> void:
	var head: Vector3

	if _head_bone < 0:
		return

	head = to_local(
		_head_skeleton.to_global(_head_skeleton.get_bone_global_pose(_head_bone).origin)
	)
	_bar.position = Vector3(head.x, _bar.position.y, head.z)

	if _crystal != null:
		_crystal.position = Vector3(head.x, _crystal.position.y, head.z)


func _find_head() -> void:
	var skeletons: Array[Node] = _model.find_children("*", "Skeleton3D", true, false)

	if skeletons.is_empty():
		return

	_head_skeleton = skeletons[0] as Skeleton3D

	for bone in _head_skeleton.get_bone_count():
		if _head_skeleton.get_bone_name(bone).to_lower().contains("head"):
			_head_bone = bone
			return


## Quantos pedidos de cor, contorno e barra o corpo já mandou ao servidor de desenho (testes).
func draw_requests() -> int:
	return _draw_requests


## O bicho acaba de recuar push (m, no mundo) de uma vez: o corpo fica onde estava e desliza até
## lá em PUSH_SECONDS, tombando para longe do golpe (CreatureFlinch). Devolve push, para quem
## empurra somar à posição do bicho.
func slid(push: Vector3) -> Vector3:
	var local_push: Vector3 = (get_parent() as Node3D).global_basis.inverse() * push

	if _push_tween != null:
		_push_tween.kill()

	position -= local_push
	_push_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_push_tween.tween_property(self, "position", Vector3.ZERO, PUSH_SECONDS)
	_flinch(local_push)

	return push


## Morreu: sai dos alvos da trava, cai numa das mortes dele (pick escolhe qual) e, com o corpo já
## quieto no chão, some no efeito (vanish) e chama done. Sem clipe de morte, some na hora.
## burned: killed by fire, the body chars instead of the golden fade (CreatureVanish.is_burned).
func die(pick: int, done: Callable, burned: bool = false) -> void:
	var clips: Array[StringName] = death_clips()

	if clips.is_empty():
		vanish(done, burned)
		return

	var clip: StringName = clips[pick % clips.size()]

	_leave_fight()

	if burned:
		# The fading mark of an earlier blow would take the silhouette off with it.
		_drop_mark()
		CreatureVanish.show_in_fire(self, _meshes)

	_animation_player.speed_scale = 1.0
	_animation_player.play(clip, BLEND_SECONDS)
	_raise_dust_at(FallDust.thud_seconds(_animation_player.get_animation(clip)))
	_animation_player.animation_finished.connect(
		func(_clip: StringName) -> void: _lie_then_vanish(done, burned), CONNECT_ONE_SHOT
	)


## A poeira (FallDust) no chão embaixo do corpo quando ele bate, seconds depois do começo da queda.
func _raise_dust_at(seconds: float) -> void:
	if is_inside_tree():
		get_tree().create_timer(seconds).timeout.connect(_raise_dust)


func _raise_dust() -> void:
	if not is_inside_tree():
		return

	var world: Node = get_tree().current_scene

	FallDust.burst(
		world if world != null else get_tree().root,
		global_position,
		_top * global_basis.get_scale().y
	)


func _lie_then_vanish(done: Callable, burned: bool = false) -> void:
	if is_inside_tree():
		await get_tree().create_timer(CORPSE_SECONDS).timeout

	vanish(done, burned)


## As mortes que o modelo deste bicho tem.
func death_clips() -> Array[StringName]:
	if _animation_player == null:
		return []

	return DEATH_CLIPS.filter(_animation_player.has_animation)


## Some no efeito (sai dos alvos da trava e esconde a barra, se ainda não saiu) e chama done.
func vanish(done: Callable, burned: bool = false) -> CreatureVanish:
	var effect: CreatureVanish = CreatureVanish.new()
	var meshes: Array[GeometryInstance3D] = _meshes.duplicate()

	if _push_tween != null:
		_push_tween.kill()

	if _model == null:
		meshes.append(_capsule)

	_drop_mark()
	_leave_fight()
	effect.is_burned = burned
	add_child(effect)
	effect.play(self, meshes, _animation_player, _top, done)

	return effect


func _flinch(away: Vector3) -> void:
	if _model == null:
		return

	if _flinch_tween != null:
		_flinch_tween.kill()

	_flinch_tween = CreatureFlinch.play(_model, _model_rest, away, _species)


func _leave_fight() -> void:
	remove_from_group(TargetLock.GROUP)
	mark(false)
	_show_flash(false)
	_bar_seconds = 0.0
	_bar.visible = false
	_is_busy = true

	if _crystal != null:
		_crystal.visible = false


func _pace(ground_speed: float, walk_speed: float, is_wary: bool) -> void:
	var clip: StringName = IDLE_CLIP

	if _animation_player == null or _is_busy:
		return

	if ground_speed > walk_speed * RUN_SHARE:
		clip = RUN_CLIP
	elif ground_speed > STILL_SPEED:
		clip = WALK_CLIP

	clip = _gait_it_has(clip)

	if is_wary and _animation_player.has_animation(GUARD_CLIP_BY_GAIT.get(clip, &"")):
		clip = GUARD_CLIP_BY_GAIT[clip]

	_animation_player.speed_scale = CreatureStride.playback_speed(
		_model_name, clip, ground_speed, _model_scale * scale.x
	)

	if _animation_player.current_animation != clip and _animation_player.has_animation(clip):
		_animation_player.play(clip, BLEND_SECONDS)


## Sem Run (vaca, porco) corre no passo do andar; sem Walk, anda no WalkSlow.
func _gait_it_has(clip: StringName) -> StringName:
	if clip == IDLE_CLIP or _animation_player.has_animation(clip):
		return clip

	return WALK_CLIP if _animation_player.has_animation(WALK_CLIP) else SLOW_WALK_CLIP


## Parado e passos repetem: os modelos da fazenda não trazem os clipes em laço.
func _loop_gaits() -> void:
	for clip in GAIT_CLIPS.filter(_animation_player.has_animation):
		_animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR


func _play_once(clip: StringName, speed: float = 1.0) -> void:
	if _animation_player == null or not _animation_player.has_animation(clip):
		return

	_is_busy = true
	_animation_player.speed_scale = 1.0
	_animation_player.play(clip, BLEND_SECONDS, speed)


func _on_clip_finished(_clip: StringName) -> void:
	_is_busy = false


func _show_fill(health_share: float) -> void:
	if not _bar.visible or is_equal_approx(health_share, _shown_fill):
		return

	_shown_fill = health_share
	_draw_requests += 1
	_bar.set_instance_shader_parameter(&"fill", health_share)
	_bar.set_instance_shader_parameter(&"fill_color", health_color(health_share))


func _show_flash(is_flashing: bool) -> void:
	if is_flashing == _is_flash_shown:
		return

	_is_flash_shown = is_flashing
	_draw_requests += 1
	_material.albedo_color = Color.WHITE if is_flashing else _color
	_lay_over()


## O que fica por cima das malhas: o branco, senão a marca do golpe, senão nada.
func _lay_over() -> void:
	var overlay: Material = _mark_material if _is_mark_shown else null

	if _is_flash_shown:
		overlay = _flash_material

	for mesh in _meshes:
		mesh.material_overlay = overlay


## A marca do golpe acende depois do branco (se houver) e apaga em BlowMark.SECONDS. Corre num
## Tween, não em follow: o golpe que mata para o follow, e é nele que a marca mais se vê.
func _show_mark(mark: BlowMark) -> void:
	if _mark_material == null:
		_mark_material = ShaderMaterial.new()
		_mark_material.shader = MARK_SHADER
		_mark_material.set_shader_parameter(&"half_width", BlowMark.STREAK_HALF_WIDTH)

	_drop_mark()
	_mark_center = to_local(mark.center)
	_mark_normal = global_basis.inverse() * mark.normal
	_mark_material.set_shader_parameter(&"reach", mark.reach)
	_is_mark_shown = true
	_draw_mark(1.0)
	_lay_over()
	_mark_tween = create_tween()
	_mark_tween.tween_interval(BlowMark.flash_seconds())
	_mark_tween.tween_method(_draw_mark, 1.0, 0.0, BlowMark.SECONDS)
	_mark_tween.tween_callback(_drop_mark)


func _draw_mark(strength: float) -> void:
	_mark_material.set_shader_parameter(&"center", to_global(_mark_center))
	_mark_material.set_shader_parameter(&"normal", (global_basis * _mark_normal).normalized())
	_mark_material.set_shader_parameter(&"strength", strength)


func _drop_mark() -> void:
	if _mark_tween != null:
		_mark_tween.kill()

	if not _is_mark_shown:
		return

	_is_mark_shown = false
	_lay_over()


## Põe o modelo da espécie e devolve a altura dele (para a barra); a espécie com altura em
## CreatureStats.HEIGHT_BY_SPECIES tem o modelo escalado até ela.
func _build_model(scene: PackedScene, species: Creature.Species) -> float:
	var top: float = 0.0

	_wear(scene.instantiate())

	if _animation_player != null:
		_animation_player.animation_finished.connect(_on_clip_finished)
		_loop_gaits()

	for mesh in _meshes:
		top = maxf(top, (mesh.transform * mesh.get_aabb()).end.y)

	if CreatureStats.HEIGHT_BY_SPECIES.has(species) and top > 0.0:
		_model_scale = CreatureStats.HEIGHT_BY_SPECIES[species] / top
		_model.scale *= _model_scale
		top = CreatureStats.HEIGHT_BY_SPECIES[species]

	_model_rest = _model.transform
	CreatureCoat.dye(_meshes, species)
	SingleShadow.cast_from(_model)

	return top


## O modelo passa a ser o corpo: filho do nó do salto, com os clipes e as malhas dele à mão.
func _wear(model: Node3D) -> void:
	_model = model
	add_child(_lift)
	_lift.add_child(_model)
	_model_rest = _model.transform
	_animation_player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_meshes.assign(_model.find_children("*", "GeometryInstance3D", true, false))
	_find_head()

	if _flash_material == null:
		_flash_material = ShaderMaterial.new()
		_flash_material.shader = FLASH_SHADER


## O que fica em cima do corpo de altura top (barra e cristal, já com kills mortes) e a entrada nos
## alvos da trava de mira.
func _top_off(top: float, kills: int) -> void:
	_top = top
	_build_bar(top)
	_crystal = KarmaCrystal.attach(self, top + BAR_ABOVE + BAR_HEIGHT + CRYSTAL_ABOVE_BAR, kills)
	add_to_group(TargetLock.GROUP)


func _build_capsule(species: Creature.Species, is_archer: bool) -> float:
	var size: Vector2 = CreatureStats.BODY_BY_SPECIES[species]
	var is_lying: bool = species in CreatureShape.LYING_SPECIES
	var capsule: CapsuleMesh = CapsuleMesh.new()
	var nose: MeshInstance3D = MeshInstance3D.new()
	var nose_mesh: BoxMesh = BoxMesh.new()
	var top: float = size.x * 2.0 if is_lying else size.y

	_color = ARCHER_COLOR if is_archer else COLOR_BY_SPECIES[species]
	_material.albedo_color = _color
	capsule.radius = size.x
	capsule.height = maxf(size.y, size.x * 2.0)
	capsule.material = _material
	_capsule.mesh = capsule
	_capsule.rotation.x = PI * 0.5 if is_lying else 0.0
	_capsule.position.y = size.x if is_lying else size.y * 0.5
	nose_mesh.size = Vector3.ONE * size.x * 0.5
	nose_mesh.material = _material
	nose.mesh = nose_mesh
	nose.position = Vector3(0.0, top * 0.7, size.y * 0.5 if is_lying else size.x)
	add_child(nose)
	add_child(_capsule)

	return top


func _build_bar(top: float) -> void:
	var quad: QuadMesh = QuadMesh.new()

	if _bar_material == null:
		_bar_material = ShaderMaterial.new()
		_bar_material.shader = BAR_SHADER

	quad.size = Vector2(BAR_WIDTH, BAR_HEIGHT)
	quad.material = _bar_material
	_bar.mesh = quad
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.position.y = top + BAR_ABOVE
	# O shader segura a barra na borda de cima da tela: sem a folga, ela some antes disso.
	_bar.extra_cull_margin = BAR_CULL_MARGIN
	_bar.visible = false
	add_child(_bar)
	_name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_tag.fixed_size = true
	_name_tag.pixel_size = NAME_PIXEL_SIZE
	_name_tag.font_size = 28
	_name_tag.outline_size = 8
	_name_tag.no_depth_test = true
	_name_tag.position.y = BAR_HEIGHT
	_name_tag.offset = Vector2(0.0, 18.0)
	_name_tag.visible = false
	_bar.add_child(_name_tag)
