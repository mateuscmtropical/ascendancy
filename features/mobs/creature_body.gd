class_name CreatureBody
extends Node3D
## O corpo do bicho de luta (Creature): o modelo da espécie (art/creatures/<espécie>/<espécie>.glb,
## virado para +Z, pés na origem, clipes Idle, Walk, Run, Attack, Hit, Death e, no goblin, Shoot),
## a cena de MODEL_PATH_BY_SPECIES (o bandido, com Block) ou, enquanto não há modelo, uma cápsula
## na cor da espécie (deitada nos de quatro patas) com um focinho mostrando a frente. Em cima, a
## barra de vida (BAR_SECONDS depois de apanhar, ou enquanto é o alvo travado); no golpe, o branco;
## no aviso, Attack (a cápsula treme); na morte, CreatureVanish. Entra e sai dos alvos da trava.

const MODEL_PATH: String = CreatureBodyTables.MODEL_PATH
const COLOR_BY_SPECIES: Dictionary[Creature.Species, Color] = CreatureBodyTables.COLOR_BY_SPECIES
const IDLE_CLIP: StringName = &"Idle"
const WALK_CLIP: StringName = &"Walk"
const RUN_CLIP: StringName = &"Run"
## O andar da vaca, do cavalo e da zebra, que não têm Walk.
const SLOW_WALK_CLIP: StringName = &"WalkSlow"
const GAIT_CLIPS: Array[StringName] = [IDLE_CLIP, WALK_CLIP, RUN_CLIP, SLOW_WALK_CLIP]
const ATTACK_CLIP: StringName = &"Attack"
## O golpe pesado de quem tem clipe próprio (o bandido) e quando ele acerta no clipe.
const HEAVY_CLIP: StringName = &"Attack_Heavy"
const HEAVY_CLIP_HIT_SECONDS: float = 1.0
const HIT_CLIP: StringName = &"Hit"
## As mortes de cada bicho (pedido do dono: duas ou três, com movimento de verdade).
const DEATH_CLIPS: Array[StringName] = [&"Death", &"Death_B", &"Death_C"]
## Caído, o corpo fica quieto no chão isto antes de sumir.
const CORPSE_SECONDS: float = 2.0
const SHOOT_CLIP: StringName = &"Shoot"
const BLOCK_CLIP: StringName = &"Block"
## Passo: acima de RUN_SHARE x o passeio, corrida; abaixo de STILL_SPEED, parado.
const RUN_SHARE: float = 1.6
const STILL_SPEED: float = 0.1
const BLEND_SECONDS: float = 0.15
const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
const FLASH_SHADER: Shader = preload("res://features/mobs/creature_flash.gdshader")
const BAR_SECONDS: float = 6.0
## Folga de 2 m: o cristal já aparece no lugar.
const CRYSTAL_FOLLOW_DISTANCE: float = KarmaCrystal.SHOWN_UP_TO + 2.0
const NOTICE_REAR: float = -0.3
const SHAKE_DEPTH: float = 0.15
const SHAKE_RATE: float = 40.0
static var _flash_material: ShaderMaterial
## Seguram os modelos abertos: sem isto o próximo bando lia do disco de novo (bandido, mais de 1 s).
static var _scenes_in_use: Dictionary[String, PackedScene] = {}

## Aplicado na montagem. Preserva olhos e garras de perto e usa os níveis da malha ao longe.
@export_range(0.01, 1.0, 0.01) var wolf_lod_bias: float = 0.22

## Another model for this one body (the cart horse wears its harness); empty, the species' own.
var model_path: String = ""
var _color: Color
var _flash_tween: Tween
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
var _blow_mark: BlowMark = BlowMark.new()
var _is_mark_shown: bool:
	get:
		return _blow_mark.is_shown()
var _is_marked: bool = false
## A vida que a barra mostra (-1 = nenhuma ainda).
var _shown_fill: float = -1.0
## Quantos pedidos de cor, contorno e barra o corpo já mandou ao servidor de desenho (testes).
var _draw_requests: int = 0
## Quantas vezes a pose do osso da cabeça foi lida na CPU para barra e cristal (testes).
var _head_pose_reads: int = 0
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
var _feet: CreatureFeet
## O passo de agora corre para trás (-1) ou para a frente (1).
var _stride_way: float = 1.0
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

	_top_off(top, not CreatureHerd.has(species))
	_name_tag.text = CreatureBodyTables.SHOWN_NAME_BY_SPECIES[species]


func has_model() -> bool:
	return _model != null


## Caminho do modelo da espécie (cena própria ou glb).
static func model_path_for(species: Creature.Species) -> String:
	return CreatureBodyTables.model_path_for(species)


## Cor da barra para esta parte da vida (0 a 1).
static func health_color(share: float) -> Color:
	return CreatureBodyTables.health_color(share)


## Alvo travado: a barra fica à mostra (o ponto branco do alvo é do TargetLock, LockDot).
func mark(is_marked: bool) -> void:
	if is_marked == _is_marked:
		return

	_is_marked = is_marked
	_name_tag.visible = is_marked
	_bar.visible = _bar_seconds > 0.0 or is_marked
	_draw_requests += 1

	if _bar.visible:
		_hold_over_head()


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


## Apanhou: o branco, já neste quadro, e o clipe Hit; segurado no broquel (is_blocked), o Block, sem
## branco. Com mark (golpe de corpo do jogador), a marca vermelha aparece quando o branco sai.
func show_hit(is_blocked: bool = false, mark: BlowMark = null) -> void:
	var flash_seconds: float = TUNING.flash_seconds if mark == null else BlowMark.flash_seconds()

	_bar_seconds = BAR_SECONDS

	if not _bar.visible:
		_bar.visible = true
		_hold_over_head()

	if mark != null and not is_blocked:
		_blow_mark.show_on(self, mark, _lay_over)

	flash_seconds = 0.0 if is_blocked else flash_seconds
	_flash_tween = CreatureFlinch.whiten(self, _flash_tween, flash_seconds, _show_flash)

	if _windup_seconds <= 0.0 and CreatureFlinch.react(_animation_player, is_blocked):
		_is_busy = true


## Atordoado: o aviso para (a cápsula sossega) e o corpo toca o tranco do golpe.
func stagger() -> void:
	_windup_seconds = 0.0
	_leap_tween = CreatureLeap.drop(_lift, _leap_tween)
	_is_busy = CreatureFlinch.react(_animation_player) or _is_busy


## Aviso do golpe por seconds: o clipe Attack (a antecipação dele é o aviso) ou a cápsula tremendo.
## speed estica ou encurta o Attack; is_heavy, o golpe pesado: o clipe dele, para quem tem um.
func wind_up(seconds: float, speed: float = 1.0, is_heavy: bool = speed < 1.0) -> void:
	_windup_seconds = seconds
	_leap_tween = CreatureLeap.play(_lift, _leap_tween, seconds, _species)

	if is_heavy and _animation_player != null and _animation_player.has_animation(HEAVY_CLIP):
		_play_once(HEAVY_CLIP, HEAVY_CLIP_HIT_SECONDS / seconds)

		return

	_play_once(ATTACK_CLIP, speed * CreatureStats.ATTACK_PACE_BY_SPECIES.get(_species, 1.0))


## Viu o jogador: o "!" por seconds e o corpo empina e volta.
func notice(seconds: float) -> void:
	var rear: Tween = create_tween().set_trans(Tween.TRANS_QUAD)

	if _notice_mark == null:
		_notice_mark = CreatureBodyTables.make_notice_mark(_top)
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
	var is_shaking: bool = _windup_seconds > 0.0

	_seconds += delta
	_bar_seconds = maxf(_bar_seconds - delta, 0.0)
	_windup_seconds = maxf(_windup_seconds - delta, 0.0)
	_notice_seconds = maxf(_notice_seconds - delta, 0.0)

	if _notice_mark != null and _notice_mark.visible and _notice_seconds <= 0.0:
		_notice_mark.visible = false

	_bar.visible = _bar_seconds > 0.0 or _is_marked
	_show_fill(health_share)
	_stride_way = _feet.walk(delta, ground_speed) if _feet != null else 1.0
	_pace(ground_speed, walk_speed, is_wary)
	_hold_over_head()

	if is_shaking or _capsule.position.z != 0.0:
		_capsule.position.z = (
			-SHAKE_DEPTH * absf(sin(_seconds * SHAKE_RATE)) * signf(_windup_seconds)
		)


func _hold_over_head() -> void:
	_head_pose_reads += CreatureBodyTables.hold_over_head(
		self, _head_skeleton, _head_bone, _bar, _crystal
	)


func _find_head() -> void:
	var found: Dictionary = CreatureBodyTables.find_head(_model)
	_head_skeleton = found["skeleton"]
	_head_bone = found["bone"]


## O bicho recuou push (m, no mundo): o corpo desliza até lá freando, tombando para longe do golpe
## (CreatureFlinch). Devolve push, para quem empurra somar à posição do bicho.
func slid(push: Vector3) -> Vector3:
	var local_push: Vector3 = (get_parent() as Node3D).global_basis.inverse() * push

	_push_tween = CreatureFlinch.throw(self, _push_tween, local_push, CreatureFeet.can_step(_feet))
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
		_blow_mark.clear(_lay_over)
		CreatureVanish.show_in_fire(self, _meshes)

	_animation_player.speed_scale = 1.0
	_animation_player.play(clip, BLEND_SECONDS)
	_raise_dust_at(FallDust.thud_seconds(_animation_player.get_animation(clip)))
	_animation_player.animation_finished.connect(
		func(_clip: StringName) -> void: _lie_then_vanish(done, burned), CONNECT_ONE_SHOT
	)


func _raise_dust_at(seconds: float) -> void:
	if is_inside_tree():
		get_tree().create_timer(seconds).timeout.connect(_raise_dust)


func _raise_dust() -> void:
	CreatureBodyTables.raise_dust(self, _top)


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
	var meshes: Array[GeometryInstance3D] = _meshes.duplicate()

	if _push_tween != null:
		_push_tween.kill()

	if _model == null:
		meshes.append(_capsule)

	_blow_mark.clear(_lay_over)
	_leave_fight()

	return CreatureBodyTables.start_vanish(self, meshes, _animation_player, _top, done, burned)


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
	var clip: StringName

	if _animation_player == null:
		return

	if _is_busy and not CreatureFlinch.gives_way(_animation_player, ground_speed):
		return

	_is_busy = false

	if _species == Creature.Species.WOLF:
		clip = CreatureStride.wolf_gait(ground_speed, _model_scale * scale.x)
	else:
		clip = CreatureBodyTables.gait_clip(_animation_player, ground_speed, walk_speed, is_wary)
	_animation_player.speed_scale = (
		_stride_way
		* CreatureStride.playback_speed(_model_name, clip, ground_speed, _model_scale * scale.x)
	)

	if _animation_player.current_animation != clip and _animation_player.has_animation(clip):
		_animation_player.play(clip, BLEND_SECONDS)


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
	var overlay: Material = _flash_material if _is_flash_shown else _blow_mark.overlay_material()

	for mesh in _meshes:
		mesh.material_overlay = overlay


## Põe o modelo da espécie e devolve a altura dele (para a barra).
func _build_model(scene: PackedScene, species: Creature.Species) -> float:
	var prepared: Dictionary

	_wear(scene.instantiate())

	if _animation_player != null:
		_animation_player.animation_finished.connect(_on_clip_finished)
		CreatureBodyTables.loop_gaits(_animation_player, species)

	if species == Creature.Species.WOLF:
		for mesh in _meshes:
			mesh.lod_bias = wolf_lod_bias

	prepared = CreatureBodyTables.prepare_model(_model, _meshes, species)
	_model_scale = prepared["scale"]
	_model_rest = _model.transform

	return prepared["top"]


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
		_flash_material.set_shader_parameter(&"veil", TUNING.flash_veil)
		_flash_material.set_shader_parameter(&"glow", TUNING.flash_glow)


## O que fica em cima do corpo de altura top (barra e cristal, vermelho no hostil) e a entrada nos
## alvos da trava de mira.
func _top_off(top: float, is_hostile: bool) -> void:
	var crystal_y: float = (
		top
		+ CreatureBodyTables.BAR_ABOVE
		+ CreatureBodyTables.BAR_HEIGHT
		+ CreatureBodyTables.CRYSTAL_ABOVE_BAR
	)

	_top = top
	_build_bar(top)
	_crystal = KarmaCrystal.attach(self, crystal_y)
	_crystal.is_hostile = is_hostile
	add_to_group(TargetLock.GROUP)


func _build_capsule(species: Creature.Species, is_archer: bool) -> float:
	var built: Dictionary = CreatureBodyTables.build_capsule(
		self, _capsule, _material, species, is_archer
	)

	_color = built["color"]

	return built["top"]


func _build_bar(top: float) -> void:
	CreatureBodyTables.build_bar(self, _bar, _name_tag, top)
