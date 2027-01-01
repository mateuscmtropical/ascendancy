class_name ArmorWard
extends UpperBodyOverlay
## O que se vê da guarda do guerreiro vivo (ArmorGuard), da cintura para cima, com as pernas no
## passo. Entre uma cadeia e outra o escudo sobe até os olhos dele, aceso no fogo frio da alma; cada
## golpe que segura o empurra para trás e o clareia; gasta a guarda, o fogo estilhaça, o escudo voa
## de lado e o guerreiro cai num joelho, apoiado na espada. Acabada a cadeia, ele fica curvado, sem
## fôlego, o escudo caído: é a hora de bater, e de longe se vê. Só desenho e som: quem decide é a
## guarda. Os clipes são de tools_src/armor_shield_moves.py. Números do Claude, o dono não escolheu.

const NODE: StringName = &"ArmorWard"
const RAISED: StringName = &"Warrior_Shield"
const STRUCK: StringName = &"Warrior_Shield_Hit"
const SPENT: StringName = &"Warrior_Winded"
const NOTHING: StringName = &""
## Em quanto tempo (s) o tronco chega a cada um; para um golpe ou um tranco ele sai depressa.
const BLENDS: Dictionary[StringName, float] = {RAISED: 0.2, STRUCK: 0.04, SPENT: 0.34}
const LEAVES: float = 0.1
## A espada acaba de passar antes de ele se curvar.
const SPENT_AFTER: float = 0.4
## De joelho, cada golpe só sacode o tronco, por isto.
const JOLT_SECONDS: float = 0.18
const JOLT_LEAVES: float = 0.22
## Quanto o fogo cobre o escudo com a guarda inteira e a ponto de quebrar, e em quanto tempo acende.
const LIT: Vector2 = Vector2(0.5, 0.92)
const LIGHTS_SECONDS: float = 0.3
## O clarão de cada golpe segurado some nisto.
const FLASH_SECONDS: float = 0.35
const HELD_BLOOM: float = 0.38
const BROKEN_BLOOM: float = 1.25
const BROKEN_SPARKS: float = 1.9
## O som do golpe no escudo sobe de tom com a guarda a acabar.
const PITCH: Vector2 = Vector2(0.94, 1.3)
const BROKEN_VOLUME_DB: float = 3.0
## Quando o joelho bate no chão, quanto atrás dele (m), e com que força (Destruction.play_sound_at).
const KNEE_AT: float = 0.56
const KNEE_BACK: float = 0.45
const KNEE_ENERGY: float = 55.0
const KNEE_DUST: float = 0.5

var _creature: Creature
var _model: LivingArmorModel
var _guard: ArmorGuard
var _face: Node3D
var _shown: StringName = NOTHING
## Segundos que faltam do tranco de agora.
var _struck_left: float = 0.0
var _jolt_left: float = 0.0
var _glow: float = 0.0
var _flash: float = 0.0


## Dá a guarda à vista a quem tem escudo; model já está de arma na mão (ArmorStrikes).
static func give(creature: Creature, model: LivingArmorModel) -> void:
	var guard: ArmorGuard = ArmorGuard.held_by(creature)
	var skeleton: Skeleton3D = creature._body._head_skeleton

	if guard == null or not guard.has_shield or skeleton == null:
		return

	var ward: ArmorWard = ArmorWard.new()
	var feet: Node = skeleton.get_node_or_null(^"Footwork")

	ward.name = NODE
	ward._creature = creature
	ward._model = model
	ward._guard = guard
	ward._face = model.find_child(ArmorIron.SHIELD_FACE, true, false)
	skeleton.add_child(ward)
	# Depois do quadril e dos pés, antes da capa e do que mais pende do tronco (ArmorArms).
	skeleton.move_child(ward, feet.get_index() + 1 if feet != null else 0)
	guard.met.connect(ward._on_met)
	guard.broke.connect(ward._on_broke)


static func of(body: CreatureBody) -> ArmorWard:
	if body._head_skeleton == null:
		return null

	return body._head_skeleton.get_node_or_null(NodePath(NODE)) as ArmorWard


func _process(delta: float) -> void:
	frozen = HitFreeze.is_held(_creature)

	if not frozen:
		_struck_left = maxf(_struck_left - delta, 0.0)
		_wear_pose(delta)

	_shine(delta)


## O que o tronco mostra agora; vazio, o que o corpo todo faz.
func shown() -> StringName:
	return _shown


func _wear_pose(delta: float) -> void:
	var wanted: StringName = _pose_of_now()

	if _jolt_left > 0.0:
		_jolt_left -= delta

		if _jolt_left <= 0.0:
			stop(JOLT_LEAVES)

		return

	if wanted == _shown:
		return

	_shown = wanted

	if wanted == NOTHING:
		stop(LEAVES)
	else:
		play(_clip_of(wanted), 1.0, BLENDS[wanted])


func _pose_of_now() -> StringName:
	if _creature.vitals.is_dead():
		return NOTHING

	if _guard.is_raised():
		return STRUCK if _struck_left > 0.0 else RAISED

	return SPENT if _is_spent() else NOTHING


func _is_spent() -> bool:
	return (
		_guard.is_open()
		and _creature._seconds - _creature._artist.struck_at > SPENT_AFTER
		and not _creature.is_stunned()
		and not CreatureFlinch.is_reacting(_creature.pose_player())
	)


## O fogo do escudo: acende com ele erguido, mais quanto menos guarda resta, e num clarão a cada
## golpe.
func _shine(delta: float) -> void:
	_glow = move_toward(_glow, float(_guard.is_raised()), delta / LIGHTS_SECONDS)
	_flash = move_toward(_flash, 0.0, delta / FLASH_SECONDS)
	_model.strikes.shield().ward = maxf(_glow * lerpf(LIT.y, LIT.x, _guard.left()), _flash)


func _on_met(hold: ArmorGuard.Hold, point: Vector3) -> void:
	if hold == ArmorGuard.Hold.NONE:
		_jolt()
	elif hold == ArmorGuard.Hold.SHIELD:
		_hold_up(point)


## O escudo segurou: vai até o peito e volta, e o fogo dele abre onde o golpe bateu.
func _hold_up(point: Vector3) -> void:
	var clang: AudioStreamPlayer3D = BlowSounds.play(
		_creature.get_parent(), BlowSounds.GUARD, point, BlowSounds.GUARD_VOLUME_DB
	)

	_flash = 1.0
	ShotContact.bloom(
		_creature.get_parent(),
		point,
		-_creature.global_basis.z,
		ArmorStrikes.tint_of(_model.role),
		HELD_BLOOM,
		ShotBloom.Kind.HARD
	)

	if clang != null:
		clang.pitch_scale = lerpf(PITCH.y, PITCH.x, _guard.left())

	# Defendido na hora pelo herói, ele ainda está no golpe: só o fogo sente.
	if not _guard.is_raised():
		return

	_struck_left = _clip_of(STRUCK).length
	_shown = STRUCK
	play(_clip_of(STRUCK), 1.0, BLENDS[STRUCK])


## De guarda quebrada, o golpe não o tira do joelho.
func _jolt() -> void:
	var player: AnimationPlayer = _creature.pose_player()

	if player.current_animation != CreatureFlinch.BROKEN_CLIP or _creature.vitals.is_dead():
		return

	_jolt_left = JOLT_SECONDS
	_shown = NOTHING
	play(player.get_animation(CreatureBody.HIT_CLIP), 1.0, BLENDS[STRUCK])


func _on_broke() -> void:
	var world: Node = _creature.get_parent()
	var ahead: Vector3 = _creature.global_basis.z
	var at: Vector3 = (
		_face.global_position if _face != null else _creature.global_position + Vector3.UP * 1.3
	)

	_struck_left = 0.0
	_shown = NOTHING
	_flash = 1.0
	_glow = 0.0
	stop(BLENDS[STRUCK])
	CreatureFlinch.kneel(_creature._body)
	ShotContact.bloom(
		world, at, -ahead, ArmorStrikes.tint_of(_model.role), BROKEN_BLOOM, ShotBloom.Kind.HARD
	)
	HitSparks.burst(world, at, -ahead, true, BROKEN_SPARKS)
	BlowSounds.play(world, BlowSounds.GUARD_BROKEN, at, BROKEN_VOLUME_DB)
	get_tree().create_timer(KNEE_AT, false).timeout.connect(_kneel)


## O joelho no chão.
func _kneel() -> void:
	if _creature.vitals.is_dead() or not _creature.is_stunned():
		return

	var knee: Vector3 = _creature.global_position - _creature.global_basis.z * KNEE_BACK

	FallDust.burst(_creature.get_parent(), knee, KNEE_DUST)
	Destruction.play_sound_at(_model.fall_sound, knee, KNEE_ENERGY, self)


static func _clip_of(clip: StringName) -> Animation:
	return ArtBook.LIBRARIES[&"armor"].get_animation(clip)
