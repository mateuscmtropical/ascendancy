class_name ExplosionSpell
extends AreaSpell
## Magia de explosão do jogador. Escolhida na roda (SpellWheel), segurar o clique carrega: o zumbido
## sobe e os círculos de runas (ChargeCircles) se desenham um sobre o outro no alvo, à frente do
## corpo, que no quinto trava no lugar. Soltar dispara: o zumbido corta, um instante de silêncio
## (ExplosionHearing), o estrondo grave e um Impact grande no alvo. Energia, raio, volume e grave
## crescem com a carga. O chão de cratera (grupo `blast_ground`) afunda e queima, e o fogo (grupo
## `fire_grid`) pega onde houver um.

signal all_circles_closed

const MIN_ENERGY: float = 300.0
const MAX_ENERGY: float = 3000.0
const FULL_CHARGE_SECONDS: float = ChargeCircles.FULL_SECONDS
## Soltar antes de o primeiro círculo fechar apaga a magia sem disparar.
const MIN_CHARGE_SECONDS: float = ChargeCircles.FIRST_SECONDS
## O alvo começa no chão à frente do olhar, a FULL_CAST_DISTANCE, e quem joga o leva pelo mapa
## (move_aim, com a vista do AimDrone), para qualquer lado. O mais perto cresce com a carga, de
## CAST_DISTANCE a FULL_CAST_DISTANCE: o buraco da cratera nunca abre embaixo de quem conjura.
const CAST_DISTANCE: float = 30.0
const FULL_CAST_DISTANCE: float = 110.0
## Mais longe que isto o estrago da carga cheia passaria dos pedaços carregados do mundo.
const MAX_CAST_DISTANCE: float = 200.0
## Num salão (room) o alvo começa e chega perto assim, a pilha de círculos vai do chão à abóbada e o
## estouro, com a energia toda da carga, só alcança as paredes: a céu aberto a cheia tem 136 m.
const ROOM_CAST_DISTANCE: float = 14.0
const ROOM_NEAREST: float = 9.0
const ROOM_HEADROOM: float = 1.6
## O instante entre soltar e o estrondo: 0,2 s da magia partindo e 0,5 s de silêncio
## (ExplosionHearing.HUSH_START_SECONDS), para o estouro cair no nada. O raio de lava cai do céu no
## alvo (ExplosionEffect.play_strike; o som é escrito com essa queda em compose_sounds.py).
const HUSH_SECONDS: float = 0.7
## As medidas do estrago são do GroundBlast, o mesmo para toda magia de área.
const IMPACT_SHARE: float = GroundBlast.IMPACT_SHARE
const BLAST_HEIGHT: float = GroundBlast.BLAST_HEIGHT
const CRATER_SHARE: float = GroundBlast.CRATER_SHARE
const CRATER_DEPTH_SHARE: float = GroundBlast.CRATER_DEPTH_SHARE
const SCORCH_SHARE: float = GroundBlast.SCORCH_SHARE
const GROUND_SLICES: int = GroundBlast.GROUND_SLICES
const FIRE_SHARE: float = GroundBlast.FIRE_SHARE
const CASTER_SAFE_RADIUS: float = GroundBlast.CASTER_SAFE_RADIUS
const GRASS_FIRE_CLEARANCE: float = GroundBlast.GRASS_FIRE_CLEARANCE
## O zumbido da carga sobe com o próprio som (tons, pulsos e brilho escritos para os
## FULL_CHARGE_SECONDS, e um trecho em laço para a carga cheia segurada).
## O próprio som já sobe ~16 dB e chega cheio e denso; o volume segura o fim dele.
## Baixo de propósito (dono, 20/12: "não é aquele som majestoso"): no máximo, a carga tocava tão
## alta quanto o estouro, e ele não crescia sobre nada.
const CHARGE_QUIET_DB: float = -13.0
const CHARGE_LOUD_DB: float = -17.0
const BOOM_SOUND: AudioStream = preload("res://art/audio/explosion_boom.tres")
## Da carga quase cheia para cima toca o estrondo gigante (estalo, explosões e trovão gravados e uma
## parede de fogo, caindo aos poucos por 10 s), mais alto que qualquer outro som do jogo. O arquivo
## já vem no teto: cada dB daqui é um dB que o limitador do Master corta. Os estrondos tocam no
## barramento próprio (ExplosionHearing.boom_bus), fora do silêncio e do abafado que eles mesmos
## causam. Ouve-se de longe como uma detonação de verdade: a 30-60 m quase não perde volume
## (unit_size grande) e o teto do player (max_db, 3 dB por padrão) sobe junto.
const MAX_BOOM_SOUND: AudioStream = preload("res://art/audio/explosion_boom_max.wav")
const MAX_BOOM_ENERGY: float = DECISIVE_ENERGY
const MAX_BOOM_VOLUME_DB: float = 3.5
## O dono achou o estouro baixo: todos sobem isso acima dos outros estrondos.
const BOOM_BOOST_DB: float = 6.0
const MAX_BOOM_UNIT_SIZE: float = 400.0
## As outras ouvem-se mais longe que um estrondo comum: a 110 m perdem 3 dB a menos, sem subir nada
## de perto, onde já batem no teto.
const BOOM_REACH: float = 1.45
const STRIKE_SOUND: AudioStream = preload("res://art/audio/explosion_strike.tres")
## O raio da carga cheia só chia e assobia até o silêncio antes do estrondo (sem estalo nem trovão).
const FULL_STRIKE_SOUND: AudioStream = preload("res://art/audio/explosion_strike_full.wav")
const CHARGE_SOUND: AudioStream = preload("res://art/audio/explosion_charge.wav")
## Cada círculo que fecha bate o som dele (tools_src/compose_sounds.py): uma nota acima do anterior
## e mais cheio; o último é o acorde inteiro, a carga completa. O zumbido baixa para ele passar.
const SEAL_SOUNDS: Array[AudioStream] = [
	preload("res://art/audio/circle_sealed_1.wav"),
	preload("res://art/audio/circle_sealed_2.wav"),
	preload("res://art/audio/circle_sealed_3.wav"),
	preload("res://art/audio/circle_sealed_4.wav"),
	preload("res://art/audio/circle_sealed_5.wav"),
	preload("res://art/audio/circle_sealed_6.wav"),
	preload("res://art/audio/circle_sealed_7.wav"),
	preload("res://art/audio/circle_sealed_8.wav"),
	preload("res://art/audio/circle_sealed_9.wav"),
	preload("res://art/audio/circle_sealed_10.wav"),
	preload("res://art/audio/circle_sealed_11.wav"),
	preload("res://art/audio/circle_sealed_12.wav"),
]
const SEAL_QUIET_DB: float = -12.0
const SEAL_LOUD_DB: float = -11.0
const SEAL_DUCK_DB: Vector2 = Vector2(-5.0, -12.0)
const SEAL_DUCK_SECONDS: float = 0.9
## No último o zumbido prende o fôlego um instante antes, some sob o acorde e volta inteiro:
## segurada, a carga cheia ouve-se por cima da chuva dela.
const BREATH_SECONDS: float = 0.25
const BREATH_DB: float = -12.0
const COMPLETE_DUCK_DB: float = -14.0
const COMPLETE_DUCK_SECONDS: float = 3.0
## A mira travou: o sino do primeiro círculo, grave, no lugar do alvo.
const LOCK_PITCH: float = 0.5
const LOCK_DB: float = 4.0
const LOCK_UNIT_SIZE: float = 60.0
const EFFECT_SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")

var _charge_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _closed_circles: int = 0
var _effect: ExplosionEffect
## Solta, esperando o estrondo.
var _is_in_flight: bool = false
var _forecast: BlastForecast


func _ready() -> void:
	super()
	_charge_player.stream = CHARGE_SOUND
	_charge_player.bus = &"Effects"
	_charge_player.unit_size = 8.0
	add_child(_charge_player)
	_prewarm()


func _physics_process(delta: float) -> void:
	if is_charging:
		charge_seconds += delta
		_charge_player.volume_db = (
			lerpf(CHARGE_QUIET_DB, CHARGE_LOUD_DB, charge_ratio()) + duck_at(charge_seconds)
		)
		_charge_player.max_db = _charge_player.volume_db
		_effect.global_position = _target_after(charge_seconds)
		_seal_circles()
		_foresee(delta)


## Energia da magia depois de carregar seconds: um degrau por círculo fechado.
static func energy_for(seconds: float) -> float:
	var strength: float = ChargeCircles.strength_of(ChargeCircles.closed_after(seconds))

	return lerpf(MIN_ENERGY, MAX_ENERGY, strength * strength)


## O estrondo da energia: o gigante na carga quase cheia, senão o comum (alto conforme a energia).
static func boom_sound_for(energy: float) -> AudioStream:
	return MAX_BOOM_SOUND if energy >= MAX_BOOM_ENERGY else BOOM_SOUND


## O raio de lava da energia: o mudo no fim na carga quase cheia, senão o com trovão.
static func strike_sound_for(energy: float) -> AudioStream:
	return FULL_STRIKE_SOUND if energy >= MAX_BOOM_ENERGY else STRIKE_SOUND


## De onde a onde (metros do alvo) o capim pega fogo, com quem conjura a caster_distance metros do
## alvo; (0, 0) quando não sobra lugar antes dele.
static func grass_fire_span_for(energy: float, caster_distance: float) -> Vector2:
	return GroundBlast.grass_fire_span(ExplosionEffect.blast_radius_of(energy), caster_distance)


## Raio do estrago, medido pela bola de fogo dessa energia.
static func radius_for(energy: float) -> float:
	return ExplosionEffect.blast_radius_of(energy) * IMPACT_SHARE


func charge_ratio() -> float:
	return clampf(charge_seconds / FULL_CHARGE_SECONDS, 0.0, 1.0)


func begin_charge() -> void:
	if is_charging:
		return

	is_charging = true
	charge_seconds = 0.0
	_closed_circles = 0
	locked_target = Vector3.INF
	aim_offset = _between_walls(
		_ahead() * (ROOM_CAST_DISTANCE if is_indoors() else FULL_CAST_DISTANCE)
	)
	_forecast = BlastForecast.new()
	_effect = EFFECT_SCENE.instantiate()
	get_tree().root.add_child(_effect)
	_effect.global_position = aim_point()

	if is_indoors():
		_effect.charge_radius = _room_circles(_effect.global_position.y)

	_effect.play_charge(FULL_CHARGE_SECONDS)
	_charge_player.volume_db = CHARGE_QUIET_DB
	_charge_player.play()
	charge_started.emit()


## Solta a carga: curta demais apaga; senão o raio de lava cai no alvo e dispara a explosão.
func release() -> void:
	var target: Vector3 = _target_after(charge_seconds)
	var energy: float = energy_for(charge_seconds)
	var effect: ExplosionEffect = _effect

	if not is_charging:
		return

	if not is_ready_to_fire():
		cancel()

		return

	is_charging = false
	_effect = null
	_charge_player.stop()
	target = _settled(target, energy)
	locked_target = target
	_is_in_flight = true
	released.emit(energy)
	effect.global_position = target
	effect.play_strike(energy, HUSH_SECONDS, energy >= MAX_BOOM_ENERGY)
	Destruction.play_sound_at(strike_sound_for(energy), target, energy, self)

	# O chão que abre e queima é o do mundo, e o salão está debaixo dele.
	if not is_indoors():
		ground_blast.prepare(target, ExplosionEffect.blast_radius_of(energy))

	await get_tree().create_timer(HUSH_SECONDS, false).timeout
	_is_in_flight = false
	_blast(target, energy, effect)


## Desiste da carga (botão direito, ou soltar antes do primeiro círculo): os círculos apagam, nada
## dispara.
func cancel() -> void:
	if not is_charging:
		return

	is_charging = false
	_charge_player.stop()
	_effect.cancel()
	_effect = null
	fizzled.emit()


func is_ready_to_fire() -> bool:
	return charge_seconds >= MIN_CHARGE_SECONDS


func is_in_flight() -> bool:
	return _is_in_flight


func flight_seconds() -> float:
	return HUSH_SECONDS


func farthest_cast() -> float:
	return MAX_CAST_DISTANCE


## Quanto o zumbido baixa (dB) com seconds de carga, para os sinos dos círculos passarem.
static func duck_at(seconds: float) -> float:
	var closed: int = ChargeCircles.closed_after(seconds)
	var until_full: float = ChargeCircles.FULL_SECONDS - seconds
	var since: float = seconds - ChargeCircles.closes_at(closed - 1)
	var depth: float = lerpf(SEAL_DUCK_DB.x, SEAL_DUCK_DB.y, ChargeCircles.strength_of(closed))

	if closed == 0:
		return 0.0

	if closed == ChargeCircles.COUNT:
		return lerpf(COMPLETE_DUCK_DB, 0.0, clampf(since / COMPLETE_DUCK_SECONDS, 0.0, 1.0))

	if until_full < BREATH_SECONDS:
		return BREATH_DB

	return depth * clampf(1.0 - since / SEAL_DUCK_SECONDS, 0.0, 1.0)


## O som do círculo que acabou de fechar, cada vez mais agudo, cheio e alto.
func _seal_circles() -> void:
	var closed: int = ChargeCircles.closed_after(charge_seconds)
	var bell: AudioStreamPlayer3D

	if closed == _closed_circles:
		return

	_closed_circles = closed
	bell = Destruction.play_sound_at(SEAL_SOUNDS[closed - 1], global_position, MIN_ENERGY, self)
	bell.pitch_scale = 1.0
	bell.volume_db = lerpf(SEAL_QUIET_DB, SEAL_LOUD_DB, ChargeCircles.strength_of(closed))
	bell.max_db = bell.volume_db

	if closed >= ChargeCircles.AIM_CIRCLES and not locked_target.is_finite():
		_lock_aim()

	if closed == ChargeCircles.COUNT:
		all_circles_closed.emit()


## Daqui em diante a câmera olha em volta à vontade e o alvo não sai do lugar.
func _lock_aim() -> void:
	var thud: AudioStreamPlayer3D

	locked_target = _effect.global_position
	thud = Destruction.play_sound_at(SEAL_SOUNDS[0], locked_target, MIN_ENERGY, self)
	thud.pitch_scale = LOCK_PITCH
	thud.volume_db = LOCK_DB
	thud.max_db = SEAL_LOUD_DB
	thud.unit_size = LOCK_UNIT_SIZE
	aim_locked.emit()


## Distância mais perto do alvo com essa força (0 a 1).
static func nearest_for(ratio: float) -> float:
	return lerpf(CAST_DISTANCE, FULL_CAST_DISTANCE, clampf(ratio, 0.0, 1.0))


## Ponto no chão onde a magia cai com essa força (0 a 1): a mira, sem chegar perto demais.
func aim_point(strength: float = ChargeCircles.reach_after(charge_seconds)) -> Vector3:
	return _ground_at_aim(ROOM_NEAREST if is_indoors() else nearest_for(strength))


## Onde a explosão cai agora: no lugar travado ou, antes, na mira.
func target_now() -> Vector3:
	return _target_after(charge_seconds)


## Onde a explosão cai soltando com seconds de carga: onde travou ou, antes, onde a mira está.
func _target_after(seconds: float) -> Vector3:
	if locked_target.is_finite():
		return locked_target

	return aim_point(ChargeCircles.reach_after(seconds))


## O raio do estouro dessa energia onde ela está: num salão, no máximo até as paredes mais perto.
func blast_radius_here(energy: float) -> float:
	var open_air: float = ExplosionEffect.blast_radius_of(energy)
	var half_room: float = minf(room.size.x, room.size.z) * 0.5

	if not is_indoors():
		return open_air

	return minf(open_air, maxf(half_room, ExplosionEffect.WEAK_RADIUS))


## Escala da pilha de círculos num salão: a coroa encosta na abóbada e o do céu, o maior, nas
## paredes.
func _room_circles(ground: float) -> float:
	var layout: PackedVector3Array = MagicCircleStack.LAYOUT
	var by_roof: float = (room.end.y - ROOM_HEADROOM - ground) / layout[-1].x
	var by_walls: float = (
		minf(room.size.x, room.size.z) * 0.5 / layout[MagicCircleStack.SKY_CIRCLE].y
	)

	return minf(by_roof, by_walls)


func _impact_at(target: Vector3, energy: float) -> Impact:
	return GroundBlast.impact_at(target, blast_radius_here(energy), energy)


func _foresee(delta: float) -> void:
	var target: Vector3 = _effect.global_position
	var next_close: float = ChargeCircles.closes_at(ChargeCircles.closed_after(charge_seconds))
	var now: Impact = _impact_at(target, energy_for(charge_seconds))
	var next: Impact = _impact_at(_target_after(next_close), energy_for(next_close))

	for impact in _forecast.watch(now, next, global_position.distance_to(target), delta):
		Destruction.foresee(impact, self)


## Onde o estouro cai: no lugar já previsto, se a mira só tremeu desde então.
func _settled(target: Vector3, energy: float) -> Vector3:
	var distance: float = global_position.distance_to(target)
	var impact: Impact = _forecast.settle(_impact_at(target, energy), distance)

	return impact.origin + Vector3.DOWN * BLAST_HEIGHT


func _blast(target: Vector3, energy: float, effect: ExplosionEffect) -> void:
	var impact: Impact = _impact_at(target, energy)

	effect.global_position = target
	effect.play_blast(energy, is_indoors())
	_play_boom(target, energy)
	Destruction.shake_cameras(target, energy, self)
	Destruction.strike(impact, self)
	blasted.emit(impact)

	if is_indoors():
		return

	# O resto do estrago espera o próximo quadro: junto com o cenário quebrando, travava o do
	# estrondo (a física que vem logo depois ainda é dele).
	await get_tree().process_frame
	await get_tree().physics_frame
	effect.burn_grass(
		grass_fire_span_for(energy, _distance_to_caster(target)),
		global_position,
		GRASS_FIRE_CLEARANCE
	)
	ground_blast.mark(target, ExplosionEffect.blast_radius_of(energy))


## Efeito e fuligem desenhados uma vez na carga da fase, para a primeira explosão não engasgar.
func _prewarm() -> void:
	SootyMaterials.warm_under(EffectPrewarm.warm(EFFECT_SCENE, self))


func _play_boom(target: Vector3, energy: float) -> void:
	var sound: AudioStream = boom_sound_for(energy)
	var player: AudioStreamPlayer3D = Destruction.play_sound_at(sound, target, energy, self)

	player.bus = ExplosionHearing.boom_bus()
	Destruction.boost(player, BOOM_BOOST_DB)
	player.unit_size *= BOOM_REACH

	if sound == MAX_BOOM_SOUND:
		player.volume_db = MAX_BOOM_VOLUME_DB
		player.max_db = MAX_BOOM_VOLUME_DB
		player.unit_size = MAX_BOOM_UNIT_SIZE
