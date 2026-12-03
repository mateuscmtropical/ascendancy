class_name ExplosionSpell
extends Node3D
## Magia de explosão do jogador. Escolhida na roda (SpellWheel), segurar o clique carrega: o zumbido
## sobe e os círculos de runas (ChargeCircles) se desenham um sobre o outro no alvo, à frente do
## corpo, que no quinto trava no lugar. Soltar dispara: o zumbido corta, um instante de silêncio
## (ExplosionHearing), o estrondo grave e um Impact grande no alvo. Energia, raio, volume e grave
## crescem com a carga. O chão de cratera (grupo `blast_ground`) afunda e queima, e o fogo (grupo
## `fire_grid`) pega onde houver um.

signal blasted(impact: Impact)
## A carga começou, foi solta com força para disparar, ou foi solta cedo demais e apagou: quem
## anima o corpo (SpellCaster) ouve os três.
signal charge_started
signal aim_locked
signal all_circles_closed
signal released(energy: float)
signal fizzled

const MIN_ENERGY: float = 300.0
const MAX_ENERGY: float = 3000.0
const FULL_CHARGE_SECONDS: float = ChargeCircles.FULL_SECONDS
## Soltar antes de o primeiro círculo fechar apaga a magia sem disparar.
const MIN_CHARGE_SECONDS: float = ChargeCircles.FIRST_SECONDS
## O alvo fica no chão à frente do corpo e o mouse o leva: para os lados com o corpo e a câmera,
## para perto e para longe sozinho (push_target; a câmera fica em PlayerCamera.frame_cast). Começa
## onde quem joga olhava: o mais perto em AIM_PITCH_NEAR, o mais longe em AIM_PITCH_FAR. O mais
## perto cresce com a carga, de CAST_DISTANCE a FULL_CAST_DISTANCE: o buraco da cratera nunca abre
## embaixo de quem conjura.
const CAST_DISTANCE: float = 30.0
const FULL_CAST_DISTANCE: float = 110.0
## Mais longe que isto o estrago da carga cheia passaria dos pedaços carregados do mundo.
const MAX_CAST_DISTANCE: float = 200.0
const AIM_PITCH_NEAR: float = -0.45
const AIM_PITCH_FAR: float = 0.2
## Quanto do caminho do mais perto ao mais longe um pixel do mouse anda.
const AIM_SHARE_PER_PIXEL: float = 1.0 / 450.0
const AIM_PROBE_HEIGHT: float = 120.0
## O instante entre soltar e o estrondo: o raio de lava cai do céu no alvo
## (ExplosionEffect.play_strike; o som é escrito com essa queda em compose_sounds.py).
const HUSH_SECONDS: float = 0.4
## O estrago passa da bola de fogo: tudo que o fogo engole quebra, e a onda ainda derruba um
## pouco além dela.
const IMPACT_SHARE: float = 1.3
## Altura do centro da explosão acima do chão.
const BLAST_HEIGHT: float = 0.6
## Cratera, queimado e fogo medidos pelo tamanho da bola de fogo (ExplosionEffect.blast_radius_of).
const CRATER_SHARE: float = BlastZones.VAPOR_SHARE
const CRATER_DEPTH_SHARE: float = 0.18
const SCORCH_SHARE: float = 1.1
## Em quantos quadros o quadrado de chão da vila é cavado, e em quantos é queimado.
const GROUND_SLICES: int = 6
const FIRE_SHARE: float = BlastZones.BURN_SHARE
## Até onde os pedaços do cenário saem chamuscados, e quanto: preto junto da explosão.
const SOOT_SHARE: float = 1.15
const SOOT_STRENGTH: float = 1.1
## Em volta de quem conjura nem o chão queima nem o fogo pega, mesmo na carga cheia.
const CASTER_SAFE_RADIUS: float = 4.0
## Capim pegando fogo (só visual, ExplosionEffect.burn_grass): corre de GRASS_FIRE_FROM até
## GRASS_FIRE_REACH vezes o raio do fogo de jogo, mas para GRASS_FIRE_CLEARANCE m antes de quem
## conjura: na carga cheia a linha de labaredas chega perto dele na tela sem nunca encostar.
const GRASS_FIRE_FROM: float = 0.6
const GRASS_FIRE_REACH: float = 1.35
const GRASS_FIRE_CLEARANCE: float = 26.0
## O zumbido da carga sobe com o próprio som (tons, pulsos e brilho escritos para os
## FULL_CHARGE_SECONDS, e um trecho em laço para a carga cheia segurada) e o volume com a carga.
## O próprio som já sobe ~12 dB e chega cheio e denso; o volume soma mais um pouco.
const CHARGE_QUIET_DB: float = -1.0
const CHARGE_LOUD_DB: float = 1.0
const BOOM_SOUND: AudioStream = preload("res://art/audio/explosion_boom.tres")
## Da carga quase cheia para cima toca o estrondo gigante (explosões e trovão gravados por cima do
## sub-grave sintetizado, ronco grave por ~8 s), mais alto que qualquer outro som do jogo; o
## limitador do Master segura o pico. Os estrondos tocam no barramento próprio
## (ExplosionHearing.boom_bus), fora do silêncio e do abafado que eles mesmos causam. Ouve-se de
## longe como uma detonação de verdade: a 30-60 m quase não perde volume (unit_size grande) e o
## teto do player (max_db, 3 dB por padrão) sobe junto.
const MAX_BOOM_SOUND: AudioStream = preload("res://art/audio/explosion_boom_max.wav")
const MAX_BOOM_ENERGY: float = 2400.0
const MAX_BOOM_VOLUME_DB: float = 6.0
const MAX_BOOM_UNIT_SIZE: float = 400.0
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
const SEAL_QUIET_DB: float = -8.0
const SEAL_LOUD_DB: float = 4.0
const SEAL_DUCK_DB: Vector2 = Vector2(-5.0, -12.0)
const SEAL_DUCK_SECONDS: float = 0.9
## No último o zumbido prende o fôlego um instante antes, some e volta mais baixo: está pronto.
const BREATH_SECONDS: float = 0.25
const BREATH_DB: float = -12.0
const COMPLETE_DUCK_DB: float = -24.0
const COMPLETE_DUCK_SECONDS: float = 3.0
const HELD_DB: float = -10.0
## A mira travou: o sino do primeiro círculo, grave, no lugar do alvo.
const LOCK_PITCH: float = 0.5
const LOCK_DB: float = 4.0
const LOCK_UNIT_SIZE: float = 60.0
const FIRE_SOUND: AudioStream = preload("res://art/audio/fire_loop.wav")
const FIRE_SOUND_UNIT_SIZE: float = 6.0
const EFFECT_SCENE: PackedScene = preload("res://features/destruction/explosion_effect.tscn")

## De onde sai o "para frente" do alvo (o modelo do personagem) e a câmera de onde a mira parte (sem
## câmera, o alvo começa no mais perto).
@export var aim_from: Node3D
@export var aim_camera: PlayerCamera

var is_charging: bool = false
var charge_seconds: float = 0.0
## Onde a explosão vai cair depois que a mira travou (ChargeCircles.AIM_CIRCLES); Vector3.INF antes.
var locked_target: Vector3 = Vector3.INF
## Onde o alvo está (0 a 1) entre o mais perto e o mais longe.
var aim_share: float = 0.0

var _charge_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _closed_circles: int = 0
var _effect: ExplosionEffect
var _forecast: BlastForecast


func _ready() -> void:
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
	var fire: float = ExplosionEffect.blast_radius_of(energy) * FIRE_SHARE
	var outer: float = minf(fire * GRASS_FIRE_REACH, caster_distance - GRASS_FIRE_CLEARANCE)

	if outer <= 0.0:
		return Vector2.ZERO

	return Vector2(minf(fire * GRASS_FIRE_FROM, outer), outer)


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
	aim_share = share_for_pitch(aim_camera.look_pitch()) if aim_camera != null else 0.0
	_forecast = BlastForecast.new()
	_effect = EFFECT_SCENE.instantiate()
	get_tree().root.add_child(_effect)
	_effect.global_position = aim_point()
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

	if charge_seconds < MIN_CHARGE_SECONDS:
		cancel()

		return

	is_charging = false
	_effect = null
	_charge_player.stop()
	target = _settled(target, energy)
	released.emit(energy)
	effect.global_position = target
	effect.play_strike(energy, HUSH_SECONDS, energy >= MAX_BOOM_ENERGY)
	Destruction.play_sound_at(strike_sound_for(energy), target, energy, self)
	_prepare_ground(target, energy)
	await get_tree().create_timer(HUSH_SECONDS, false).timeout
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


## O mouse andou pixels para cima: o alvo vai para longe (para baixo, volta). Travado, fica.
func push_target(pixels: float) -> void:
	if can_move_target():
		aim_share = clampf(aim_share + pixels * AIM_SHARE_PER_PIXEL, 0.0, 1.0)


func can_move_target() -> bool:
	return is_charging and not locked_target.is_finite()


## Quanto o zumbido baixa (dB) com seconds de carga, para os sinos dos círculos passarem.
static func duck_at(seconds: float) -> float:
	var closed: int = ChargeCircles.closed_after(seconds)
	var until_full: float = ChargeCircles.FULL_SECONDS - seconds
	var since: float = seconds - ChargeCircles.closes_at(closed - 1)
	var depth: float = lerpf(SEAL_DUCK_DB.x, SEAL_DUCK_DB.y, ChargeCircles.strength_of(closed))

	if closed == 0:
		return 0.0

	if closed == ChargeCircles.COUNT:
		return lerpf(COMPLETE_DUCK_DB, HELD_DB, clampf(since / COMPLETE_DUCK_SECONDS, 0.0, 1.0))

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
	bell.max_db = SEAL_LOUD_DB
	bell.volume_db = lerpf(SEAL_QUIET_DB, SEAL_LOUD_DB, ChargeCircles.strength_of(closed))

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
	thud.unit_size = LOCK_UNIT_SIZE
	aim_locked.emit()


## Distância mais perto do alvo com essa força (0 a 1).
static func nearest_for(ratio: float) -> float:
	return lerpf(CAST_DISTANCE, FULL_CAST_DISTANCE, clampf(ratio, 0.0, 1.0))


## Onde a mira começa (0 a 1) com o olhar inclinado pitch (radianos, positivo para cima).
static func share_for_pitch(pitch: float) -> float:
	return clampf(inverse_lerp(AIM_PITCH_NEAR, AIM_PITCH_FAR, pitch), 0.0, 1.0)


## Distância do alvo com a mira em share (0 a 1), a partir de nearest; perto o mesmo gesto anda
## menos metros, como se o dedo apontasse o chão.
static func distance_for(share: float, nearest: float = CAST_DISTANCE) -> float:
	return lerpf(nearest, MAX_CAST_DISTANCE, share * share)


func cast_distance(strength: float = ChargeCircles.reach_after(charge_seconds)) -> float:
	return distance_for(aim_share, nearest_for(strength))


## Ponto no chão à frente do corpo, onde a magia cai com essa força (0 a 1).
func aim_point(strength: float = ChargeCircles.reach_after(charge_seconds)) -> Vector3:
	var forward: Vector3 = aim_from.global_basis.z
	var flat: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	var spot: Vector3 = global_position + flat * cast_distance(strength)
	var ground: Vector3 = Destruction.ground_under(spot, AIM_PROBE_HEIGHT, self)

	return ground if ground.is_finite() else spot


## Onde a explosão cai soltando com seconds de carga: onde travou ou, antes, onde a mira está.
func _target_after(seconds: float) -> Vector3:
	if locked_target.is_finite():
		return locked_target

	return aim_point(ChargeCircles.reach_after(seconds))


static func _impact_at(target: Vector3, energy: float) -> Impact:
	return Impact.new(target + Vector3.UP * BLAST_HEIGHT, Vector3.DOWN, radius_for(energy), energy)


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
	var fireball: float = ExplosionEffect.blast_radius_of(energy)
	var impact: Impact = _impact_at(target, energy)
	var caster_distance: float = (
		Vector2(global_position.x - target.x, global_position.z - target.z).length()
	)

	effect.global_position = target
	effect.play_blast(energy)
	_play_boom(target, energy)
	Destruction.shake_cameras(target, energy, self)
	Destruction.strike(impact, self)
	blasted.emit(impact)

	# O resto do estrago espera: junto com o cenário quebrando, travava o quadro do estrondo.
	await get_tree().physics_frame
	effect.burn_grass(
		grass_fire_span_for(energy, caster_distance), global_position, GRASS_FIRE_CLEARANCE
	)
	_scorch_pieces(target, fireball * SOOT_SHARE)
	_scar_grounds(target, fireball)


## Cratera e queimado de cada chão, e o fogo por cima deles depois. O chão do mundo gerado
## (WildsScars) já tem uma fila que espalha o trabalho.
func _scar_grounds(target: Vector3, fireball: float) -> void:
	var crater: Vector2 = Vector2(fireball * CRATER_SHARE, fireball * CRATER_DEPTH_SHARE)
	var tree: SceneTree = get_tree()

	for ground in tree.get_nodes_in_group(&"blast_ground"):
		ground.keep_clear_of = self
		ground.keep_clear_radius = CASTER_SAFE_RADIUS

		if ground is BlastGround:
			await _blast_in_slices(ground, target, crater, fireball * SCORCH_SHARE)
		else:
			ground.dig_crater(target, crater.x, crater.y)
			ground.scorch(target, fireball * SCORCH_SHARE, 1.0)

		Destruction.release_unsupported(target, crater.x * BlastGround.RIM_REACH, self)

	for fire in tree.get_nodes_in_group(&"fire_grid"):
		await tree.process_frame
		_ignite_grid(fire, target, fireball)


## Uma faixa do quadrado por quadro: a explosão cheia mexe nele todo, e num quadro só isso travava o
## estrondo. O clarão cobre a demora.
func _blast_in_slices(
	ground: BlastGround, target: Vector3, crater: Vector2, scorch_radius: float
) -> void:
	var tree: SceneTree = get_tree()

	for slice in GROUND_SLICES:
		await tree.process_frame
		ground.dig_crater(target, crater.x, crater.y, Vector2i(slice, GROUND_SLICES))

	for slice in GROUND_SLICES:
		await tree.process_frame
		ground.scorch(target, scorch_radius, 1.0, Vector2i(slice, GROUND_SLICES))


func _ignite_grid(fire: Node, target: Vector3, fireball: float) -> void:
	fire.keep_clear_of = self
	fire.keep_clear_radius = CASTER_SAFE_RADIUS
	fire.ignite(target, fireball * FIRE_SHARE)

	# Grade que não pegou fogo nunca avisa que apagou: o som dela ficaria tocando para sempre.
	if fire.burning_cell_count() > 0:
		_play_fire_sound(target, fire)


## Avisa o chão que precisa se preparar (o do mundo gerado abre o chão de cratera aos poucos)
## enquanto o raio de lava cai.
func _prepare_ground(target: Vector3, energy: float) -> void:
	for ground in get_tree().get_nodes_in_group(&"blast_ground"):
		if ground.has_method(&"prepare_blast"):
			ground.prepare_blast(target, ExplosionEffect.blast_radius_of(energy))


## Efeito e fuligem desenhados uma vez na carga da fase, para a primeira explosão não engasgar.
func _prewarm() -> void:
	var effect: Node3D = EffectPrewarm.warm(EFFECT_SCENE, self)
	var sooty: MeshInstance3D = MeshInstance3D.new()

	sooty.mesh = BoxMesh.new()
	sooty.material_overlay = BreakablePiece.soot_material()
	sooty.set_instance_shader_parameter(&"scorch", 1.0)
	effect.add_child(sooty)


## Fuligem nos pedaços do cenário (presos ou já voando) em volta da explosão, mais preta perto.
func _scorch_pieces(target: Vector3, radius: float) -> void:
	var reach: Impact = Impact.new(target + Vector3.UP * BLAST_HEIGHT, Vector3.DOWN, radius, 0.0)

	for piece in Destruction.find_pieces_in_reach(reach, get_world_3d()):
		var distance: float = piece.closest_point_to(reach.origin).distance_to(reach.origin)

		piece.scorch((1.0 - distance / radius) * SOOT_STRENGTH)


## Estalo do fogo no lugar da explosão, até a grade (FireGrid ou quem faz as vezes dela, como o
## WildsScars) avisar que apagou.
func _play_fire_sound(target: Vector3, fire: Node) -> void:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	player.stream = FIRE_SOUND
	player.bus = &"Effects"
	player.unit_size = FIRE_SOUND_UNIT_SIZE
	get_tree().root.add_child(player)
	player.global_position = target
	player.play()
	fire.fire_died.connect(player.queue_free, CONNECT_ONE_SHOT)


func _play_boom(target: Vector3, energy: float) -> void:
	var sound: AudioStream = boom_sound_for(energy)
	var player: AudioStreamPlayer3D = Destruction.play_sound_at(sound, target, energy, self)

	player.bus = ExplosionHearing.boom_bus()

	if sound == MAX_BOOM_SOUND:
		player.volume_db = MAX_BOOM_VOLUME_DB
		player.max_db = MAX_BOOM_VOLUME_DB
		player.unit_size = MAX_BOOM_UNIT_SIZE
