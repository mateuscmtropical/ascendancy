class_name DragonSpell
extends AreaSpell
## Magia do dragão: um tiro só, de conjuração longa. Segurando, a câmera sobe (AimDrone) e quem
## joga leva a área pelo mapa; em LOCK_SECONDS a mira trava e a vista volta ao ombro, para o céu,
## onde os círculos gigantes se fecham um depois do outro e o tempo fecha junto (Storm). Solta
## antes de CAST_SECONDS, apaga sem custo; completa, o dragão sai dos círculos, desce em voltas e
## cai de cara na área, com um Impact só, e o estouro deixa cratera, queimado e fogo (GroundBlast).
## Um dragão por vez. Dono, 19/12: "tem que demorar mais pra conseguir fazer o casting dela".
## Números do Claude, dono não escolheu (tempos do voo em DragonClock, tamanhos em DragonEffect).

const CAST_SECONDS: float = 8.0
const LOCK_SECONDS: float = 2.7
## Estrago no meio e raio da área: menos que a explosão cheia (3000 e 136 m), que carrega 22 s.
const ENERGY: float = 2400.0
const BLAST_RADIUS: float = 38.0
## Perto demais os círculos ficam em cima da cabeça, fora da tela.
const CAST_DISTANCE: float = 110.0
const NEAREST_CAST: float = 75.0
const FARTHEST_CAST: float = 170.0
## Quanto antes da batida o chão de cratera abre (a explosão abre 0,4 s antes). Número do Claude,
## dono não escolheu (não muda o que se vê).
const GROUND_AHEAD_SECONDS: float = 1.0
## A voz dele toca no barramento do estrondo (ExplosionHearing.boom_bus), fora do que abaixa e
## abafa o resto do mundo. Com este unit_size a distância só somaria volume, e o teto (max_db) é o
## volume pedido: toca igual de perto e a 170 m.
const VOICE_UNIT_SIZE: float = 400.0
const CAST_SOUND: AudioStream = preload("res://art/audio/dragon/cast_loop.wav")
const CAST_DB: float = -6.0
## Cada círculo do céu que fecha bate um sino mais cheio; o último é o acorde inteiro: está pronta.
const SEAL_SOUNDS: Array[AudioStream] = [
	preload("res://art/audio/circle_sealed_3.wav"),
	preload("res://art/audio/circle_sealed_7.wav"),
	preload("res://art/audio/circle_sealed_12.wav"),
]
const SEAL_DB: float = -6.0
## Dono, 19/12: "faltou som na hora que ele sai do círculo mágico": o portal rasga ao soltar, bate
## quando o focinho sai e o rugido vem por cima.
const PORTAL_SOUND: AudioStream = preload("res://art/audio/dragon/portal_burst.wav")
const PORTAL_DB: float = 3.0
const EXIT_ROAR: AudioStream = preload("res://art/audio/dragon/roar_exit.wav")
const EXIT_ROAR_DB: float = 2.0
## O do ataque é o mais alto (dono: "um rugido bem alto"); cala 0,27 s antes da batida, e o estouro
## cai no silêncio.
const ATTACK_ROAR: AudioStream = preload("res://art/audio/dragon/roar_attack.wav")
const ATTACK_ROAR_DB: float = 6.0
const BOOM_SOUND: AudioStream = preload("res://art/audio/dragon/boom.wav")
const BOOM_DB: float = 3.5
## A chuva e o resto dos efeitos abaixam isto no fim da conjuração e no voo: no vídeo v2 ela estava
## tão alta quanto o estouro, e ele sumia nela.
const CAST_DIP_DB: float = -8.0
const FLIGHT_DIP_DB: float = -10.0

var _path: DragonPath = DragonPath.new()
var _effect: DragonEffect
var _closed_circles: int = 0
var _cast_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


func _ready() -> void:
	super()
	add_to_group(Destruction.RESTORABLE_GROUP)
	EffectPrewarm.keep(DragonEffect.new(_path), self)
	EffectPrewarm.keep(FallDust.build(DragonEffect.TOUCH_DUST), self)
	_cast_player.stream = CAST_SOUND
	_cast_player.volume_db = CAST_DB
	_cast_player.max_db = CAST_DB
	_cast_player.unit_size = VOICE_UNIT_SIZE
	add_child(_cast_player)


func _physics_process(delta: float) -> void:
	if is_charging:
		charge_seconds += delta
		_gather()


func _exit_tree() -> void:
	# Trocou de andar no meio do voo: ninguém mais ouve o golpe, e o dragão não fica para trás.
	cancel()
	_call_off()


## "Restaurar mundo" com ele no ar: o golpe quebraria o mundo refeito.
func restore() -> void:
	_call_off()


func _call_off() -> void:
	if is_dragon_out() and not _effect.has_landed():
		_effect.queue_free()
		_effect = null
		# O som e a câmera que esperavam o estouro voltam já.
		fizzled.emit()


func farthest_cast() -> float:
	return FARTHEST_CAST


func target_now() -> Vector3:
	return locked_target if locked_target.is_finite() else _ground_at_aim(NEAREST_CAST)


func charge_ratio() -> float:
	return clampf(charge_seconds / CAST_SECONDS, 0.0, 1.0)


func is_ready_to_fire() -> bool:
	return charge_seconds >= CAST_SECONDS


func is_in_flight() -> bool:
	return is_dragon_out()


func flight_seconds() -> float:
	return DragonClock.IMPACT_AT


func world_dip_db() -> float:
	return FLIGHT_DIP_DB if is_dragon_out() else CAST_DIP_DB * charge_ratio()


## Dá para conjurar agora? (SpellWheel.can_use) Debaixo de um teto não: ele desce do céu.
func is_ready() -> bool:
	return not is_dragon_out() and not is_indoors()


func is_dragon_out() -> bool:
	return not is_charging and is_instance_valid(_effect) and not _effect.is_dragon_gone()


func begin_charge() -> void:
	if is_charging or is_dragon_out():
		return

	is_charging = true
	charge_seconds = 0.0
	_closed_circles = 0
	locked_target = Vector3.INF
	aim_offset = _ahead() * CAST_DISTANCE
	_effect = DragonEffect.new(_path)
	get_tree().root.add_child(_effect)
	_gather()
	_cast_player.bus = ExplosionHearing.boom_bus()
	_cast_player.play()
	charge_started.emit()


func release() -> void:
	if not is_charging:
		return

	if not is_ready_to_fire():
		cancel()

		return

	is_charging = false
	_cast_player.stop()
	released.emit(ENERGY)
	_effect.landed.connect(_blast.bind(locked_target, _effect))
	_effect.start()
	_call_out(_effect)
	# Quase o voo inteiro para o mundo adiantar as contas do estouro.
	Destruction.foresee(GroundBlast.impact_at(locked_target, BLAST_RADIUS, ENERGY), self)
	_open_ground_later(_effect, locked_target)


## O chão de cratera só abre com a conta dele pronta: aberto já ao soltar, ela ainda nem começou, e
## as plantas iam uma a uma para o lugar depois do estouro.
func _open_ground_later(effect: DragonEffect, target: Vector3) -> void:
	await get_tree().create_timer(DragonClock.IMPACT_AT - GROUND_AHEAD_SECONDS, false).timeout

	if is_instance_valid(effect) and not effect.is_queued_for_deletion():
		ground_blast.prepare(target, BLAST_RADIUS)


## Desiste (botão direito, ou solta antes da hora): os círculos se desfazem, nada sai.
func cancel() -> void:
	if not is_charging:
		return

	is_charging = false
	_cast_player.stop()
	_effect.fizzle()
	_effect = null
	fizzled.emit()


## Os círculos no céu do alvo, que anda até a mira travar, e o sino de cada um que fecha.
func _gather() -> void:
	var target: Vector3 = target_now()
	var to_caster: Vector3 = global_position - target
	var closed: int = floori(charge_ratio() * SEAL_SOUNDS.size() + 0.001)

	_effect.global_position = target
	_effect.gather(charge_ratio(), atan2(to_caster.x, to_caster.z))

	if charge_seconds >= LOCK_SECONDS and not locked_target.is_finite():
		locked_target = target
		aim_locked.emit()

	if closed > _closed_circles:
		_closed_circles = closed
		_voice(SEAL_SOUNDS[closed - 1], global_position, SEAL_DB)


## O portal abrindo, o rugido da saída e o do ataque, que acaba na batida.
func _call_out(effect: DragonEffect) -> void:
	_voice(PORTAL_SOUND, effect.portal_point(), PORTAL_DB)
	await get_tree().create_timer(DragonClock.EXIT_FROM, false).timeout

	if not is_instance_valid(effect):
		return

	_voice(EXIT_ROAR, effect.portal_point(), EXIT_ROAR_DB)
	await (
		get_tree().create_timer(DragonClock.ATTACK_ROAR_FROM - DragonClock.EXIT_FROM, false).timeout
	)

	if is_instance_valid(effect):
		_voice(ATTACK_ROAR, effect.snout_point(), ATTACK_ROAR_DB)


## Um som dele, no volume pedido, sem o tom e o volume que Destruction sorteia pela energia.
func _voice(sound: AudioStream, spot: Vector3, volume_db: float) -> void:
	var player: AudioStreamPlayer3D = Destruction.play_sound_at(sound, spot, ENERGY, self)

	player.bus = ExplosionHearing.boom_bus()
	player.pitch_scale = 1.0
	player.unit_size = VOICE_UNIT_SIZE
	player.volume_db = volume_db
	player.max_db = volume_db


func _blast(target: Vector3, effect: DragonEffect) -> void:
	var impact: Impact = GroundBlast.impact_at(target, BLAST_RADIUS, ENERGY)

	_voice(BOOM_SOUND, target, BOOM_DB)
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
