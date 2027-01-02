class_name BossBody
extends CreatureBody
## O corpo do chefe (Boss). Com cena própria no BossCatalog (o cavaleiro), veste a cena; sem ela, o
## corpo da espécie ampliado. A vida fica na barra grande embaixo da tela (BossBar), então a
## barrinha e o nome em cima da cabeça não aparecem. O golpe que ele leva não corta o golpe dele.

## A mão livre de quem tem o corpo do herói.
const MAN_HAND: String = "hand_l"

## As peças que são arma, onde o brilho do golpe aparece; sem nenhuma, a esta parte da altura.
const WEAPONS: Array[String] = ["cleaver", "pickaxe", "trident"]
## A ponta fica aquém do canto da caixa da arma.
const TIP_SHARE: float = 0.88
const CROWN_SHARE: float = 0.8
const KING_RECOIL: float = 0.065
## Drawn frames between the clock of a blow and the pose on screen (measured), and at most this (s).
const FRAMES_BEHIND: float = 2.0
const MOST_BEHIND: float = 0.05
## Out of a blow he takes this long (s) to slip into his step (PoseFade). The blend of the
## AnimationPlayer goes round by the pose at rest: it flicked the blade ahead of him and back.
const WALK_OFF_SECONDS: float = 0.3
const MARCH_CLIP: StringName = &"March"

## Cena do corpo próprio, dada antes de build; vazia, o da espécie.
var scene_path: String = ""
## O que veste por cima do corpo da espécie (BossTrappings); vazia, nada.
var trappings_path: String = ""
## O goblin larga o escudo com a cimitarra.
var sheds_shield: bool = false
## O script dos golpes em poses (PoseClips): RIG, CLIPS e BULK, o tamanho de alguns ossos.
var poses: String = ""
## Gente de corpo de bandido (BossOutfit): arma, pele, roupa e os clipes do herói por golpe.
var outfit: Dictionary = {}
## A luz no corpo dele (BossSheen).
var sheen: Dictionary = {}
## A cor do risco dos golpes dele (BlowRibbons).
var ribbon: Color = Color.TRANSPARENT
## A que altura (m) ele está num voo (fly): é lá que se mira nele e se acerta nele, e debaixo dele
## não há ninguém.
var aloft: float = 0.0
## He comes to the fight walking (BossEntrance), with a step of his own.
var is_marching: bool = false

var _trappings: Array[MeshInstance3D] = []
## O golpe que segue quando o clipe de ligação acaba, e em que segundo dele.
var _next_clip: StringName = &""
## He has just let go of a blow, and what eases him out of it.
var _walks_off: bool = false
var _fade: PoseFade
var _next_seconds: float = 0.0
var _performed: StringName = &""
## The clip that was playing when the clock of the blow was last seen, how far ahead of it (s) and
## on which physics frame.
var _timed_clip: StringName = &""
var _lead: float = 0.0
var _timed_frame: int = 0
var _ribbons: BlowRibbons
## Golpeou neste quadro: os pés são dele, não do clipe.
var _has_trodden: bool = false
var _was_treading: bool = false
var _recoil: BossRecoil


## O que o BossCatalog diz do corpo dele; antes de build.
func wear(info: Dictionary) -> void:
	scene_path = info.get("scene", "")
	trappings_path = info.get("trappings", "")
	sheds_shield = info.get("sheds_shield", false)
	outfit = info.get("outfit", {})
	poses = info.get("poses", "")
	sheen = info.get("sheen", {})
	ribbon = info.get("ribbon", Color.TRANSPARENT)


func build(species: Creature.Species, is_archer: bool) -> void:
	_bar.layers = 0
	_name_tag.layers = 0

	if scene_path.is_empty():
		super(species, is_archer)
		_put_on_trappings()
		_learn_moves()
		BossSheen.light(_meshes, sheen)

		return

	_species = species
	_model_name = scene_path.get_file().get_basename()
	_top_off(_build_model(load(scene_path) as PackedScene, species), true)
	BossSheen.edge(_meshes, sheen)
	_capsule.visible = false
	add_child(_capsule)


func follow(
	delta: float, health_share: float, ground_speed: float, walk_speed: float, is_wary: bool = false
) -> void:
	if _feet == null:
		_feet = CreatureFeet.new(get_parent() as Creature)

	super(delta, health_share, ground_speed, walk_speed, is_wary)

	if not _has_trodden:
		_feet.release()
		_was_treading = false

	_has_trodden = false


## Apanhou: o branco e a marca do golpe, sem o clipe do tranco (ele não larga o golpe que está
## dando).
func show_hit(is_blocked: bool = false, mark: BlowMark = null) -> void:
	_windup_seconds = maxf(_windup_seconds, TUNING.flash_seconds)
	super(is_blocked, mark)


## Chefe não é empurrado: o corpo inteiro pende e o tronco dobra para longe (BossRecoil).
func slid(push: Vector3, _is_held: bool = false) -> Vector3:
	var away: Vector3 = (get_parent() as Node3D).global_basis.inverse() * push

	if _recoil == null and _model != null:
		_recoil = BossRecoil.put_on(_model, get_parent() as Creature)

	if _recoil != null:
		_recoil.take(push)

	if _species == Creature.Species.GOBLIN and not sheds_shield and _model != null:
		_recoil_with_shield(away)
	else:
		_flinch(away)

	return Vector3.ZERO


## O escudo do rei já raspa no chão. Inclinar o corpo depois da solução do braço
## enterra a borda. Recua no plano do piso, sem amassar o rosto nem interromper o golpe.
func _recoil_with_shield(away: Vector3) -> void:
	var rest: Vector3 = _model_rest.origin
	var offset: Vector3 = Vector3(away.x, 0.0, away.z).normalized() * KING_RECOIL

	if _flinch_tween != null:
		_flinch_tween.kill()

	_flinch_tween = _model.create_tween()
	_flinch_tween.tween_property(_model, "position", rest + offset, CreatureFlinch.OUT_SECONDS)
	(
		_flinch_tween
		. tween_property(_model, "position", rest, CreatureFlinch.BACK_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)


## Toca o clipe do golpe, a partir de from segundos dele (o golpe emendado pula o começo); quem não
## o tem estica o ataque da espécie até windup segundos. Emendado em before, começa pelo clipe de
## ligação (tools_src/knight_chains.py), que sai da pose em que before parou.
func perform(clip: StringName, windup: float, from: float = 0.0, before: StringName = &"") -> void:
	var link: StringName = StringName("%s_from_%s" % [clip, before])

	_next_clip = &""
	_performed = clip
	_timed_clip = &""

	if BossOutfit.strike(self, _animation_player, clip, 0, windup):
		return

	if _animation_player != null and _animation_player.has_animation(link):
		_play_once(link)
		_animation_player.seek(_behind())
		_next_clip = clip
		_next_seconds = from + _animation_player.get_animation(link).length

		return

	if _animation_player != null and _animation_player.has_animation(clip):
		_play_once(clip)
		_animation_player.seek(from + _behind())

		return

	_play_once(ATTACK_CLIP, CreatureStats.WINDUP_BY_SPECIES[_species] / windup)


## The clip shows its first pose two frames after the clock of the blow started: without this the
## damage came with the blade still on its way.
func _behind() -> float:
	return minf(get_process_delta_time() * FRAMES_BEHIND, MOST_BEHIND)


## O clipe de ligação acabou na pose armada do golpe: o golpe segue dali.
func _on_clip_finished(clip: StringName) -> void:
	super(clip)

	if _next_clip == &"":
		return

	_is_busy = true
	_animation_player.play(_next_clip, 0.0)
	_animation_player.seek(_next_seconds, true)
	_next_clip = &""


## O próximo acerto de um golpe sem clipe próprio, daqui a windup segundos: o ataque da espécie de
## novo (sem isso o segundo acerto chegava sem gesto nenhum, revisão de 20/12).
func warn_again(clip: StringName, windup: float, strike: int) -> void:
	if BossOutfit.strike(self, _animation_player, clip, strike, windup):
		return

	if _animation_player != null and not _animation_player.has_animation(clip):
		_play_once(ATTACK_CLIP, CreatureStats.WINDUP_BY_SPECIES[_species] / maxf(windup, 0.1))


## Fica numa pose até o próximo golpe (o cavaleiro ajoelhado à espera); quem não a tem fica parado.
func rest(clip: StringName) -> void:
	_next_clip = &""
	_play_once(clip)


## Onde fica a mão livre, no mundo (a esquerda de quem tem corpo de gente).
func hand_spot() -> Vector3:
	var skeleton: Skeleton3D = _model.find_children("*", "Skeleton3D", true, false)[0]
	var rig: Dictionary = {} if poses.is_empty() else load(poses).RIG
	var bone: int

	if not rig.has("left"):
		bone = skeleton.find_bone(MAN_HAND)

		if bone < 0:
			return global_position + Vector3.UP

		return skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)

	bone = skeleton.find_bone(rig["left"][1])

	return (
		skeleton.global_transform
		* skeleton.get_bone_global_pose(bone)
		* skeleton.get_bone_global_rest(bone).affine_inverse()
		* (rig["left"][2] as Vector3)
	)


## O brilho antes do acerto strike (StrikeGlint), na arma dele ou, sem arma, no alto do corpo; o que
## não fere não brilha.
func glint(strike: Vector4) -> void:
	var kind: StrikeGlint.Kind = (
		StrikeGlint.Kind.FIERCE if strike.w >= 360.0 else StrikeGlint.Kind.GUARDABLE
	)

	if strike.y > 0.0:
		StrikeGlint.flash(get_parent().get_parent(), _weapon_spot(), kind)


func _weapon_spot() -> Vector3:
	for piece in _trappings:
		if piece.name.get_slice("__", 1) in WEAPONS and piece.is_visible_in_tree():
			return piece.global_transform * piece.get_aabb().get_center()

	return to_global(Vector3(0.0, height() * CROWN_SHARE, 0.3))


## The stop of a hit (HitFreeze) holds the pose for one drawn frame more than the blow: after it
## the clip goes back to where the clock says, or each cut of a blow that lands is seen later than
## the one before.
func keep_time(clock: float) -> void:
	var clip: StringName = &""
	var frame: int = Engine.get_physics_frames()

	if _animation_player != null:
		clip = _animation_player.current_animation

	if clip != &"":
		if clip == _timed_clip and frame > _timed_frame + 1:
			_animation_player.seek(clock + _lead)

		_lead = _animation_player.current_animation_position - clock

	_timed_clip = clip
	_timed_frame = frame


## O clipe corre nesta parte do ritmo escrito (BossTempo).
func keep_pace(pace: float) -> void:
	if _animation_player != null:
		_animation_player.speed_scale = pace


## Larga o clipe de uma vez que estiver tocando: volta ao passo, aos poucos quando pedido.
func settle(is_eased: bool = false) -> void:
	_walks_off = is_eased and (_walks_off or _is_busy)
	_next_clip = &""
	_is_busy = false


func _pace(ground_speed: float, walk_speed: float, is_wary: bool) -> void:
	if _walks_off and not _is_busy and _can_ease():
		var gait: StringName = CreatureBodyTables.gait_clip(
			_animation_player, ground_speed, walk_speed, is_wary
		)

		_fade.start(WALK_OFF_SECONDS)
		_animation_player.play(gait, 0.0)

	_walks_off = false

	if is_marching and not _is_busy and _animation_player.has_animation(MARCH_CLIP):
		_march(ground_speed)

		return

	super(ground_speed, walk_speed, is_wary)


func _march(ground_speed: float) -> void:
	_animation_player.speed_scale = CreatureStride.playback_speed(
		_model_name, MARCH_CLIP, ground_speed, _model_scale * scale.x
	)

	if _animation_player.current_animation != MARCH_CLIP:
		_animation_player.play(MARCH_CLIP, BLEND_SECONDS)


## The first of the layers over his clips, for who has the bones of a man.
func _can_ease() -> bool:
	if _fade == null and _head_skeleton != null:
		if _head_skeleton.find_bone(Footwork.HIPS[0]) >= 0:
			_fade = PoseFade.new()
			_head_skeleton.add_child(_fade)

	if _fade == null:
		return false

	_head_skeleton.move_child(_fade, 0)

	return true


## Altura do salto agora, em metros do mundo; a vida e o cristal em cima dele sobem junto.
func hop(height: float) -> void:
	var risen: float = height / scale.y - _lift.position.y

	aloft = 0.0
	_lift.position.y += risen
	_bar.position.y += risen

	if _model is KnightModel:
		(_model as KnightModel).risen = height

	if _crystal != null:
		_crystal.position.y += risen


## O salto de quem fica no ar tempo de sobra para o herói chegar embaixo (BossSteps, "flight").
func fly(height: float) -> void:
	hop(height)
	aloft = height


## O golpe risca o ar: com as armas do modelo que sabe, ou com o que o golpe usa (BlowRibbons).
func cut(is_cutting: bool) -> void:
	if _model != null and _model.has_method(&"cut"):
		_model.call(&"cut", is_cutting)

		return

	if _ribbons == null:
		_ribbons = BlowRibbons.new(self, ribbon)

	_ribbons.cut(is_cutting, _performed)


## Um quadro do golpe, depois de ele andar: o avanço é feito de passos (CreatureFeet).
func tread(delta: float, until_strike: float) -> void:
	# O golpe que traz os pés no clipe (KnightModel.keeps_feet) não ganha passo por cima deles.
	if _model is KnightModel and (_model as KnightModel).keeps_feet(_performed):
		return

	if _feet == null:
		_feet = CreatureFeet.new(get_parent() as Creature)

	if not _was_treading:
		_feet.plant()

	_feet.follow(delta, until_strike)
	_has_trodden = true
	_was_treading = true


## A ponta da arma que ele leva no lugar da cimitarra do goblin, com o corpo em repouso; sem
## outra, usual.
func weapon_tip(usual: Vector3) -> Vector3:
	var grip: Vector3 = PoseClips.GOBLIN["grip"]
	var way: Vector3 = (PoseClips.GOBLIN["blade"] as Vector3).normalized()

	for piece in _trappings:
		if piece.name.get_slice("__", 1) in WEAPONS:
			var skeleton: Skeleton3D = piece.get_parent().get_parent() as Skeleton3D
			var bone: int = skeleton.find_bone(BossTrappings.bone_of(piece))
			var place: Transform3D = skeleton.get_bone_global_rest(bone) * piece.transform
			var box: AABB = place * piece.get_aabb()
			var far: float = 0.0

			for corner in 8:
				far = maxf(far, (box.get_endpoint(corner) - grip).dot(way))

			return grip + way * far * TIP_SHARE

	return usual


## A arma da fase nas mãos (só o modelo que troca de arma).
func arm(weapon: StringName) -> void:
	if _model != null and _model.has_method(&"arm"):
		_model.call(&"arm", weapon)


## Última fase: o modelo acende.
func kindle() -> void:
	if _model != null and _model.has_method(&"kindle"):
		_model.call(&"kindle")

	BossTrappings.kindle(_trappings)


## As peças entram nas malhas do corpo: piscam no golpe e somem com ele.
func _put_on_trappings() -> void:
	if trappings_path.is_empty():
		return

	if _species == Creature.Species.GOBLIN:
		BossTrappings.disarm(_model, sheds_shield)
		_meshes.append_array(GoblinHands.give_fists(_model, sheds_shield))

	_trappings = BossTrappings.dress(_model, load(trappings_path) as PackedScene)
	_meshes.append_array(_trappings)

	if not outfit.is_empty():
		_meshes.append_array(BossOutfit.fit(_model, outfit, _trappings))


func _wear(model: Node3D) -> void:
	super(model)

	if poses.is_empty() or _animation_player == null:
		return

	# A alfa e o rei usam o modelo da espécie. Compartilhe os clipes originais,
	# mas não grave os golpes do chefe na biblioteca dos bichos comuns.
	var own: AnimationLibrary = _animation_player.get_animation_library(&"").duplicate()
	_animation_player.remove_animation_library(&"")
	_animation_player.add_animation_library(&"", own)


## Os golpes em poses entram no player do modelo, no lugar do ataque esticado da espécie.
func _learn_moves() -> void:
	var skeleton: Skeleton3D
	var moves: GDScript

	if poses.is_empty() or _animation_player == null:
		return

	skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]
	moves = load(poses)
	PoseClips.add_to(
		_animation_player, skeleton, moves.RIG, moves.clips(), moves.BULK.get("chest", 1.0)
	)

	for bone: String in moves.BULK:
		skeleton.set_bone_pose_scale(skeleton.find_bone(bone), Vector3.ONE * moves.BULK[bone])
