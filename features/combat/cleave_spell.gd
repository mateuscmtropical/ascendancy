class_name CleaveSpell
extends Node3D
## Magia de corte em linha do jogador. Escolhida na roda (SpellWheel), segurar o clique carrega: o
## zunido afina e sobe. Soltar corta: o braço varre (SWEEP_SECONDS) e uma lâmina de ar sai do corpo
## e corre reta, deitada, na altura do peito, partindo o que cruzar (paredes, encostas fatiadas).
## Vai para o ponto mirado (aim_at, posto por quem controla o jogador; a magia não lê a câmera) ou,
## sem mira, para onde o corpo olha. O golpe chega em trechos, junto com a lâmina. Energia,
## alcance, volume e grave crescem com a carga. Enquanto carrega, o jogador risca o corte na tela
## (draw_stroke). Ao soltar, a forma do risco vira uma linha quebrada (CleaveStroke.outline) e cada
## trecho dela uma lâmina no plano que passa pela câmera e por ele (CleaveSight): o mundo se parte
## em cima do que foi desenhado, curva ou zigue-zague, e cada lâmina vai até o que o trecho cobre.

signal cut(impact: Impact)
## A lâmina saiu (uma vez por corte, antes dos trechos).
signal slashed(impact: Impact)
## A carga começou, foi solta com força para cortar, ou foi solta cedo demais e apagou: quem
## anima o corpo (SpellCaster) ouve os três.
signal charge_started
## Escolhido na roda: a cena do corte abre (tela fecha, câmera parada) e espera o clique do risco.
signal armed
signal released(energy: float)
signal fizzled

const MIN_ENERGY: float = 300.0
const MAX_ENERGY: float = 3000.0
const FULL_CHARGE_SECONDS: float = 1.5
## Soltar antes disso apaga a magia sem cortar.
const MIN_CHARGE_SECONDS: float = 0.2
## Altura do corte acima dos pés.
const CUT_HEIGHT: float = 1.4
## A lâmina é fina na vertical (só o que ela cruza na altura do peito recebe o golpe) e larga
## deitada: corta a faixa da meia-lua do CleaveEffect, de 4 a 8 m conforme a energia.
const CUT_RADIUS: float = 0.7
const BASE_LENGTH: float = 12.0
const LENGTH_PER_ROOT_ENERGY: float = 0.25
## A lâmina sai um pouco à frente do corpo, para não cortar o próprio jogador.
const START_AHEAD: float = 0.8
## Mira mais perto que isso (no chão junto aos pés) não dá rumo: vale o do corpo.
const MIN_AIM_DISTANCE: float = 1.5
## O corte riscado vai até o que o risco cobre, e isto além, da carga mais fraca à cheia no máximo
## a essa distância.
const PIERCE: float = 8.0
const DRAWN_REACH: Vector2 = Vector2(20.0, 90.0)
## Tamanho do trecho em que o golpe chega, quando a lâmina (CleaveEffect.SLASH_SPEED) passa.
const SEGMENT_LENGTH: float = 5.5
## Um corte riscado com esta energia (uns 0,75 s de carga) para o mundo quando sai.
const DECISIVE_ENERGY: float = 900.0
## Entre soltar e a lâmina sair: o tempo de o braço armado varrer até a frente do corpo.
const SWEEP_SECONDS: float = 0.12
## Curva atrás do alvo travado: um pouco mais rápida que a bola de fogo, porque a lâmina corre a
## 50 m/s e vive menos tempo no ar.
const HOMING_DEGREES_PER_SECOND: float = 90.0
const CHARGE_QUIET_DB: float = -16.0
const CHARGE_LOUD_DB: float = -2.0
const SLASH_SOUND: AudioStream = preload("res://art/audio/cleave_slash.tres")
const CHARGE_SOUND: AudioStream = preload("res://art/audio/cleave_charge.wav")
const EFFECT_SCENE: PackedScene = preload("res://features/destruction/cleave_effect.tscn")

## De onde sai o "para frente" do corte (o modelo do personagem).
@export var aim_from: Node3D

var is_charging: bool = false
## Escolhido e esperando o clique que começa o risco (a tela já está fechada).
var is_armed: bool = false
var charge_seconds: float = 0.0
var aim_target: Vector3 = Vector3.ZERO
var is_aimed: bool = false
## O corpo travado na mira: a lâmina solta curva de leve atrás dele (FireballPath.curved_toward).
var aim_body: Node3D
var stroke: CleaveStroke = CleaveStroke.new()
## Quem mira dá o jeito de ver o risco da câmera: pontas na tela -> CleaveSight
## (PlayerCamera.sight_of). Sem ele, ou sem risco, o toque corta deitado.
var view: Callable
## Os trechos do risco vistos da câmera, contados ao soltar; vazio no corte deitado.
var sights: Array[CleaveSight] = []

## Raio do olho de cada ponto do risco, na ordem dele (CleaveRibbon).
var _stroke_rays: Array[Vector3] = []
var _charge_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
## As lâminas prontas para o golpe (CleaveEffectStock).
var _effects: CleaveEffectStock = CleaveEffectStock.new()


func _ready() -> void:
	_charge_player.stream = CHARGE_SOUND
	_charge_player.bus = &"Effects"
	_charge_player.unit_size = 8.0
	add_child(_charge_player)
	add_child(_effects)
	EffectPrewarm.warm(EFFECT_SCENE, self)


func _physics_process(delta: float) -> void:
	if is_charging:
		charge_seconds += delta
		_charge_player.volume_db = lerpf(CHARGE_QUIET_DB, CHARGE_LOUD_DB, charge_ratio())


## Energia do corte depois de carregar seconds (cresce até a carga cheia).
static func energy_for(seconds: float) -> float:
	var ratio: float = clampf(seconds / FULL_CHARGE_SECONDS, 0.0, 1.0)

	return lerpf(MIN_ENERGY, MAX_ENERGY, ratio * ratio)


## Alcance do corte: mais energia, mais longe a lâmina vai.
static func length_for(energy: float) -> float:
	return BASE_LENGTH + sqrt(energy) * LENGTH_PER_ROOT_ENERGY


## Corte que o jogador riscou e carregou: ganha o quadro de impacto e a parada do tempo.
func is_decisive(energy: float) -> bool:
	return stroke.is_drawn() and energy >= DECISIVE_ENERGY


func charge_ratio() -> float:
	return clampf(charge_seconds / FULL_CHARGE_SECONDS, 0.0, 1.0)


## Escolhido na roda: entra na cena do corte sem riscar ainda.
func arm() -> void:
	is_armed = true
	stroke.clear()
	armed.emit()


## Saiu da cena do corte sem riscar (botão direito ou a roda abriu de novo).
func disarm() -> void:
	is_armed = false


func begin_charge() -> void:
	if is_charging:
		return

	# Armado, o risco começa onde a faísca foi levada (aim_stroke); direto, do meio da tela.
	if is_armed:
		stroke.restart()
	else:
		stroke.clear()

	is_armed = false
	is_charging = true
	charge_seconds = 0.0
	_charge_player.volume_db = CHARGE_QUIET_DB
	_charge_player.play()
	_effects.refill()
	charge_started.emit()


## Escolhido e com o botão solto: o mouse leva a faísca pela tela, sem riscar (pedido do dono: o
## risco só começa ao apertar e segurar, de onde a faísca está).
func aim_stroke(relative: Vector2) -> void:
	if is_armed:
		stroke.move_tip(relative, get_viewport().get_visible_rect().size.y)


## O mouse andou relative pixels com a carga na mão: o risco cresce.
func draw_stroke(relative: Vector2) -> void:
	if is_charging:
		stroke.extend(relative, get_viewport().get_visible_rect().size.y)


## Desiste da carga (botão direito): nada corta.
func cancel() -> void:
	if not is_charging:
		return

	is_charging = false
	_charge_player.stop()
	fizzled.emit()


## Solta a carga: curta demais apaga; senão o braço varre, a lâmina sai e o golpe acompanha.
func release() -> void:
	var energy: float = energy_for(charge_seconds)

	if not is_charging:
		return

	is_charging = false
	_charge_player.stop()

	if charge_seconds < MIN_CHARGE_SECONDS:
		fizzled.emit()

		return

	sights = _sights_of_stroke()
	released.emit(energy)
	await get_tree().create_timer(SWEEP_SECONDS, false, true).timeout

	if not is_inside_tree():
		return

	_slash(energy)


## Ponto para onde o corte vai (o meio da tela do jogador); vale até a próxima mira.
func aim_at(point: Vector3) -> void:
	aim_target = point
	is_aimed = true


## Começo da linha do corte sem risco e direção dela: deitada, para a mira.
func cut_line() -> Array[Vector3]:
	var flat: Vector3 = cut_direction()

	return [global_position + Vector3.UP * CUT_HEIGHT + flat * START_AHEAD, flat]


## Rumo deitado do corte: para o ponto mirado, se houver um longe o bastante; senão para onde o
## corpo olha.
func cut_direction() -> Vector3:
	var forward: Vector3 = aim_from.global_basis.z
	var to_aim: Vector3 = aim_target - global_position
	var flat_aim: Vector3 = Vector3(to_aim.x, 0.0, to_aim.z)

	if not is_aimed or flat_aim.length() < MIN_AIM_DISTANCE:
		return Vector3(forward.x, 0.0, forward.z).normalized()

	return flat_aim.normalized()


## Uma lâmina por trecho do risco (ou a deitada), todas ao mesmo tempo; o som e o aviso de que o
## corte saiu, uma vez só (com o trecho do meio).
func _slash(energy: float) -> void:
	var parts: Array[CleaveSight] = sights.duplicate()
	var wholes: Array[Impact] = []

	if parts.is_empty():
		parts.append(null)

	for part in parts:
		wholes.append(_whole_blade(part, energy))

	Destruction.play_sound_at(SLASH_SOUND, global_position, energy, self)
	slashed.emit(wholes[floori(wholes.size() / 2.0)])
	_fly_ribbon(wholes, energy)

	for index in wholes.size():
		_send_blade(wholes, index, parts[index])


## A lâmina inteira do trecho sight (null: a deitada).
func _whole_blade(sight: CleaveSight, energy: float) -> Impact:
	var line: Array[Vector3] = _line_of(sight)
	var length: float = length_for(energy) if sight == null else _reach_of(sight, line[0], energy)

	return _blade(sight, line, energy, Vector2(0.0, length))


## Solta a lâmina wholes[index]: o visual dela e o golpe chegando em trechos, junto com ela. Cada
## trecho sabe de todas as lâminas do corte (Impact.parts), para o morro partir na mais perto.
func _send_blade(wholes: Array[Impact], index: int, sight: CleaveSight) -> void:
	var whole: Impact = wholes[index]
	var target: Node3D = aim_body if is_instance_valid(aim_body) else null
	var segment_count: int = ceili(whole.length / SEGMENT_LENGTH)
	var step: float = whole.length / segment_count
	var step_seconds: float = step / CleaveEffect.SLASH_SPEED
	var at: Vector3 = whole.origin
	var direction: Vector3 = whole.direction
	var effect: CleaveEffect = _effects.take()

	effect.shows_blade = sight == null
	effect.homing_target = target
	effect.play(whole)

	for _segment in segment_count:
		var part: Impact
		var line: Array[Vector3]

		await get_tree().create_timer(step_seconds, false, true).timeout

		if not is_inside_tree():
			return

		if not is_instance_valid(target) or not target.is_inside_tree():
			target = null

		direction = FireballPath.curved_toward(
			at, direction, target, step_seconds, HOMING_DEGREES_PER_SECOND
		)
		line = [at, direction]
		part = _blade(sight, line, whole.energy, Vector2(0.0, step))
		part.whole = whole
		part.parts = wholes
		at += direction * step
		Destruction.strike(part, self)
		cut.emit(part)


## O corte riscado voa como uma lâmina só, com a forma do risco (CleaveRibbon), do começo dos
## trechos até o fim do mais longo.
func _fly_ribbon(wholes: Array[Impact], energy: float) -> void:
	var ribbon: CleaveRibbon = CleaveRibbon.new()
	var forward: Vector3 = Vector3.ZERO
	var length: float = 0.0
	var strength: float = ExplosionEffect.strength_of(energy)
	var start: float

	if sights.is_empty() or _stroke_rays.size() < 2:
		return

	for index in sights.size():
		forward += sights[index].direction()
		length = maxf(length, wholes[index].length)

	forward = forward.normalized()
	start = (global_position - sights[0].eye).dot(forward) + START_AHEAD
	get_tree().root.add_child(ribbon)
	ribbon.play(
		sights[0].eye,
		forward,
		_stroke_rays,
		Vector2(start, start + length),
		length / CleaveEffect.SLASH_SPEED,
		(
			lerpf(CleaveEffect.WEAK_LINE_THICKNESS, CleaveEffect.STRONG_LINE_THICKNESS, strength)
			* CleaveEffect.EDGE_THICKNESS_SHARE
		)
	)


## Os trechos da forma riscada, cada um com as pontas da esquerda para a direita, vistos da câmera;
## guarda também os raios de cada ponto do risco, na ordem dele (a fita da lâmina).
func _sights_of_stroke() -> Array[CleaveSight]:
	var outline: PackedVector2Array = stroke.outline()
	var found: Array[CleaveSight] = []

	_stroke_rays.clear()

	if not view.is_valid():
		return found

	for index in maxi(outline.size() - 1, 0):
		var ends: Array[Vector2] = [outline[index], outline[index + 1]]
		var is_reversed: bool = ends[0].x > ends[1].x
		var sight: CleaveSight

		if is_reversed:
			ends.reverse()

		sight = view.call(ends)
		found.append(sight)
		_stroke_rays.append(sight.right if is_reversed else sight.left)

		if index == outline.size() - 2:
			_stroke_rays.append(sight.left if is_reversed else sight.right)

	return found


## Começo e rumo da lâmina: no plano do trecho, ou deitada para a mira.
func _line_of(sight: CleaveSight) -> Array[Vector3]:
	if sight == null:
		return cut_line()

	return [sight.start_from(global_position, START_AHEAD), sight.direction()]


## Até onde a lâmina do trecho sight, saindo de start, vai: atravessa o que as pontas dele tocam
## (PIERCE além), da carga mais fraca à cheia no máximo DRAWN_REACH.
func _reach_of(sight: CleaveSight, start: Vector3, energy: float) -> float:
	var charge: float = sqrt(inverse_lerp(MIN_ENERGY, MAX_ENERGY, energy))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var depth: float = (start - sight.eye).dot(sight.direction())
	var seen: float = maxf(
		_seen_depth(space, sight, sight.left, depth), _seen_depth(space, sight, sight.right, depth)
	)
	var drawn: float = minf(seen - depth + PIERCE, lerpf(DRAWN_REACH.x, DRAWN_REACH.y, charge))

	return maxf(length_for(energy), drawn)


## Quão fundo, no rumo do trecho, fica o que o raio ray do olho toca. O raio parte de depth (o que
## fica entre a câmera e o jogador não conta).
static func _seen_depth(
	space: PhysicsDirectSpaceState3D, sight: CleaveSight, ray: Vector3, depth: float
) -> float:
	var skipped: float = depth / maxf(ray.dot(sight.direction()), 0.01)
	var hit: Vector3 = PlayerCamera.ray_aim_point(
		space, sight.eye + ray * skipped, ray, PlayerCamera.AIM_RANGE
	)

	return (hit - sight.eye).dot(sight.direction())


## O trecho da lâmina que começa a span.x metros da saída dela e tem span.y metros.
func _blade(sight: CleaveSight, line: Array[Vector3], energy: float, span: Vector2) -> Impact:
	var start: Vector3 = line[0] + line[1] * span.x
	var impact: Impact = Impact.new(start, line[1], CUT_RADIUS, energy, span.y)

	impact.half_width = CleaveEffect.width_of(energy) / 2.0

	if sight != null:
		impact.roll = sight.roll()
		impact.half_width = sight.half_width_at(sight.eye.distance_to(start) + span.y / 2.0)

	return impact
