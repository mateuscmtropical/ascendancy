class_name DragonSpell
extends AreaSpell
## Magia do dragão: um tiro só, sem carga. Um toque conjura à frente do olhar; segurando, a câmera
## sobe (AimDrone) e quem joga leva a área pelo mapa até soltar. Solta, um círculo gigante se abre
## no céu em cima do alvo, o dragão sai dele dando voltas e cai de cara na área, com um Impact só,
## e o estouro deixa cratera, queimado e fogo (GroundBlast). Um dragão por vez.
## Números do Claude, dono não escolheu (tempos em DragonClock, tamanhos em DragonEffect).

## Estrago no meio e raio da área: menos que a explosão cheia (3000 e 136 m), sem a carga dela.
const ENERGY: float = 2400.0
const BLAST_RADIUS: float = 30.0
## Perto demais o círculo fica em cima da cabeça, fora da tela.
const CAST_DISTANCE: float = 66.0
const NEAREST_CAST: float = 45.0
const FARTHEST_CAST: float = 120.0
## Segurando mais que isto a vista de cima abre e o mouse leva o alvo.
const AIM_HOLD_SECONDS: float = 0.2
## Em quanto tempo de segurar o brilho nas mãos enche (só a vista).
const GLOW_SECONDS: float = 0.6
const CIRCLE_SOUND: AudioStream = preload("res://art/audio/circle_sealed_12.wav")
# ponytail: rugido do Boitatá mais grave, até o dragão ter o dele.
const ROAR_SOUND: AudioStream = preload("res://art/audio/creatures/boitata_roar.tres")
const ROAR_PITCH: float = 0.7
const ROAR_DB: float = 10.0
const ROAR_UNIT_SIZE: float = 90.0

var _path: DragonPath = DragonPath.new()
var _effect: DragonEffect


func _ready() -> void:
	super()
	add_to_group(Destruction.RESTORABLE_GROUP)
	EffectPrewarm.keep(DragonEffect.new(_path), self)
	EffectPrewarm.keep(FallDust.build(DragonEffect.TOUCH_DUST), self)


func _physics_process(delta: float) -> void:
	if is_charging:
		charge_seconds += delta


func _exit_tree() -> void:
	# Trocou de andar no meio do voo: ninguém mais ouve o golpe, e o dragão não fica para trás.
	_call_off()


## "Restaurar mundo" com ele no ar: o golpe quebraria o mundo refeito.
func restore() -> void:
	_call_off()


func _call_off() -> void:
	if is_dragon_out() and not _effect.has_landed():
		_effect.queue_free()
		_effect = null


func farthest_cast() -> float:
	return FARTHEST_CAST


func can_move_target() -> bool:
	return super() and charge_seconds >= AIM_HOLD_SECONDS


func target_now() -> Vector3:
	return locked_target if locked_target.is_finite() else _ground_at_aim(NEAREST_CAST)


func charge_ratio() -> float:
	return clampf(charge_seconds / GLOW_SECONDS, 0.0, 1.0)


## Dá para conjurar agora? (SpellWheel.can_use)
func is_ready() -> bool:
	return not is_dragon_out()


func is_dragon_out() -> bool:
	return is_instance_valid(_effect) and not _effect.is_dragon_gone()


func begin_charge() -> void:
	if is_charging or is_dragon_out():
		return

	is_charging = true
	charge_seconds = 0.0
	locked_target = Vector3.INF
	aim_offset = _ahead() * CAST_DISTANCE
	charge_started.emit()


func release() -> void:
	var target: Vector3
	var to_caster: Vector3

	if not is_charging:
		return

	target = target_now()
	to_caster = global_position - target
	is_charging = false
	locked_target = target
	released.emit(ENERGY)
	_effect = DragonEffect.new(_path)
	_effect.landed.connect(_blast.bind(target, _effect))
	get_tree().root.add_child(_effect)
	_effect.global_position = target
	_effect.start(atan2(to_caster.x, to_caster.z))
	_play_calls(_effect)
	# O voo inteiro para o mundo adiantar as contas do estouro.
	Destruction.foresee(GroundBlast.impact_at(target, BLAST_RADIUS, ENERGY), self)
	ground_blast.prepare(target, BLAST_RADIUS)


## Desiste (botão direito): nada sai.
func cancel() -> void:
	if not is_charging:
		return

	is_charging = false
	fizzled.emit()


## O acorde do círculo e, com o portal, o rugido lá em cima.
func _play_calls(effect: DragonEffect) -> void:
	var roar: AudioStreamPlayer3D

	Destruction.play_sound_at(CIRCLE_SOUND, global_position, ENERGY, self)
	await get_tree().create_timer(DragonClock.PORTAL_FROM, false).timeout

	if not is_instance_valid(effect):
		return

	roar = Destruction.play_sound_at(ROAR_SOUND, effect.portal_point(), ENERGY, self)
	roar.pitch_scale = ROAR_PITCH
	roar.unit_size = ROAR_UNIT_SIZE
	Destruction.boost(roar, ROAR_DB)


func _blast(target: Vector3, effect: DragonEffect) -> void:
	var impact: Impact = GroundBlast.impact_at(target, BLAST_RADIUS, ENERGY)
	var boom: AudioStreamPlayer3D = Destruction.play_sound_at(
		ExplosionSpell.MAX_BOOM_SOUND, target, ENERGY, self
	)

	boom.bus = ExplosionHearing.boom_bus()
	boom.unit_size = ExplosionSpell.MAX_BOOM_UNIT_SIZE
	Destruction.boost(boom, ExplosionSpell.BOOM_BOOST_DB)
	Destruction.shake_cameras(target, ENERGY, self)
	Destruction.strike(impact, self)
	blasted.emit(impact)

	# O resto do estrago espera o próximo quadro: junto com o cenário quebrando, travava o do
	# estrondo (a física que vem logo depois ainda é dele).
	await get_tree().process_frame
	await get_tree().physics_frame

	if is_instance_valid(effect):
		effect.burn_grass(
			GroundBlast.grass_fire_span(BLAST_RADIUS, _distance_to_caster(target)),
			global_position,
			GroundBlast.GRASS_FIRE_CLEARANCE
		)

	ground_blast.mark(target, BLAST_RADIUS)
