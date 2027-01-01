class_name ExplosionEffect
extends Node3D
## Visual da magia de explosão, posto no ponto do chão onde ela cai. play_charge desenha a pilha
## de círculos mágicos (MagicCircleStack) crescendo, com raios entre eles e faíscas convergindo;
## play_blast solta o clarão, as faíscas riscadas e o cogumelo (MushroomCloud: bola de fogo,
## chapéu, coluna, poeira, pedras em brasa, onda de choque e luz), tudo medido pela
## energia (escala logarítmica de WEAK_ENERGY a STRONG_ENERGY). O cogumelo é muito maior que o
## estrago: blast_radius_of segue sendo a medida de jogo (cratera, fogo, fuligem). Dentro de um
## salão não há nuvem: o fogo é o do HallBlast, feito para ser visto de perto. Só visual:
## cratera, fogo, som e quebra são de quem chama. O nó se apaga sozinho em qualquer caminho:
## carga sem explosão, explosão sem carga, explosão no meio da carga.

const WEAK_ENERGY: float = 300.0
const STRONG_ENERGY: float = 3000.0
## Raio de jogo da explosão (cratera, fogo e fuligem são frações dele), em metros.
const WEAK_RADIUS: float = 12.0
const STRONG_RADIUS: float = 136.0
## O raio que mede as faíscas e o clarão dentro de um salão, seja qual for a energia.
const HALL_RADIUS: float = 5.0
## Raio da explosão para o qual o tamanho das faíscas da cena foi feito.
const EMBERS_RADIUS: float = 3.0
## As faíscas da explosão forte duram este tanto a mais.
const WEAK_PACE: float = 0.8
const STRONG_PACE: float = 1.3
## Força do vento da explosão fraca (a cheia é 1).
const WEAK_WIND: float = 0.55
## Carga que ninguém explodiu some este tanto depois de completa.
const CHARGE_FADE_SECONDS: float = 0.3
## Os círculos começam deste tanto do tamanho final e crescem com a carga.
const CHARGE_START_SCALE: float = 0.35
const CHARGE_GLOW_ENERGY: float = 4.0
## Clarão na tela: a explosão fraca ofusca só o lugar dela; a cheia cobre o céu por um instante.
const WEAK_FLASH_SECONDS: float = 0.2
## Na carga cheia acaba junto com o quadro de impacto (ImpactFrame), que faz o papel dele.
const STRONG_FLASH_SECONDS: float = 0.4
const WEAK_FLASH_STRENGTH: float = 0.45
const STRONG_FLASH_STRENGTH: float = 1.0
## Lado do disco do clarão, em raios da bola de fogo do cogumelo.
const FLASH_SPREAD: float = 8.0
## Vida das faíscas, no ritmo 1.
const BLAST_SECONDS: float = 1.3
## Raio de lava do play_strike: desce desta altura (metros), com meia largura de fraco a cheio;
## depois do estouro fica aceso STRIKE_HOLD_SECONDS e apaga em STRIKE_FADE_SECONDS.
const STRIKE_HEIGHT: float = 900.0
const WEAK_STRIKE_WIDTH: float = 3.0
const STRIKE_WIDTH: float = 16.0
const STRIKE_LIGHT_ENERGY: float = 12.0
const STRIKE_LIGHT_RANGE: float = 160.0
const STRIKE_HOLD_SECONDS: float = 0.25
## O raio chega ao chão nesta fração do tempo de queda (com ExplosionSpell.HUSH_SECONDS, 0,24 s: o
## trovão do som dele bate aí) e fica plantado até o estouro.
const STRIKE_LAND_SHARE: float = 0.34
const STRIKE_FADE_SECONDS: float = 0.6
## Raio branco-quente (carga cheia): da fração WHITE_HOT_FROM da queda em diante o raio clareia até
## o branco e afina até WHITE_HOT_WIDTH_SHARE da largura, um risco fino contra a cena magenta.
const WHITE_HOT_FROM: float = 0.5
const WHITE_HOT_WIDTH_SHARE: float = 0.3
## Anel branco aceso no chão do alvo quando o raio branco toca: abre de STRIKE_RING_FROM a
## STRIKE_RING_TO metros de raio até o estouro e apaga em STRIKE_RING_FADE_SECONDS depois dele.
const STRIKE_RING_FROM: float = 22.0
const STRIKE_RING_TO: float = 38.0
const STRIKE_RING_FADE_SECONDS: float = 0.1

## Escala da pilha de círculos com a carga cheia, em metros (MagicCircleStack.LAYOUT é medido
## nela): o círculo do chão fica com 64 m de raio em volta do alvo e o do céu, a 40 m de altura,
## com 100 m, tomando metade da largura da câmera de trás do ombro com o alvo a 200 m.
@export var charge_radius: float = 80.0

var _charge_tween: Tween
var _has_blasted: bool = false
var _strength: float = 0.0
var _grass_fire: GrassFireRing = GrassFireRing.new()

@onready var _charge: Node3D = $Charge
@onready var _circles: MagicCircleStack = $Charge/Circles
@onready var _charge_sparks: GPUParticles3D = $Charge/Sparks
@onready var _charge_glow: OmniLight3D = $Charge/Glow
@onready var _blast: Node3D = $Blast
@onready var _flash: MeshInstance3D = $Blast/Flash
@onready var _mushroom: MushroomCloud = $Mushroom
@onready var _hall: HallBlast = $Hall
@onready var _embers: GPUParticles3D = $Blast/Embers
@onready var _strike: MeshInstance3D = $Strike
@onready var _strike_light: OmniLight3D = $StrikeLight
@onready var _strike_ring: Decal = $StrikeRing


func _notification(what: int) -> void:
	# O capim em chamas só entra na árvore quando queima: efeito que nunca explodiu (carga cancelada)
	# leva ele junto, senão ele ficaria órfão na memória.
	if what == NOTIFICATION_PREDELETE and not _grass_fire.is_inside_tree():
		_grass_fire.free()


## 0 a 1: onde a energia cai entre a explosão fraca e a cheia.
static func strength_of(energy: float) -> float:
	var span: float = log(STRONG_ENERGY / WEAK_ENERGY)

	return clampf(log(maxf(energy, 0.001) / WEAK_ENERGY) / span, 0.0, 1.0)


## Raio da bola de fogo dessa energia, em metros (medida para cratera e alcance do fogo).
static func blast_radius_of(energy: float) -> float:
	return lerpf(WEAK_RADIUS, STRONG_RADIUS, strength_of(energy))


## Segundos do estouro dessa energia até o vento dele chegar a distance metros.
static func wind_arrival_for(energy: float, distance: float) -> float:
	var strength: float = strength_of(energy)

	return BlastWind.arrival_for(distance, _wind_reach(strength), _wind_seconds(strength))


## Pilha de círculos crescendo e se desenhando por seconds, com faíscas convergindo para o centro.
## Cheios, ficam acesos esperando o disparo (ou cancel) pelo tempo que for.
func play_charge(seconds: float) -> void:
	if _has_blasted:
		return

	_charge.visible = true
	_charge.scale = Vector3.ONE * charge_radius * CHARGE_START_SCALE
	_charge_sparks.emitting = true
	_set_charge_fade(1.0)

	_charge_tween = create_tween()
	_charge_tween.set_parallel(true)
	(
		_charge_tween
		. tween_property(_charge, "scale", Vector3.ONE * charge_radius, seconds)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_OUT)
	)
	_charge_tween.tween_method(_circles.set_charge, 0.0, 1.0, seconds)
	_charge_tween.tween_property(_charge_glow, "light_energy", CHARGE_GLOW_ENERGY, seconds)


## Raio de lava caindo do céu no alvo em seconds (o instante entre soltar a magia e o estouro):
## a ponta desce reta com uma luz laranja junto, chega antes do fim e fica plantada no alvo;
## play_blast apaga o raio depois. white_hot (carga cheia): o raio fica branco-quente e fino no fim
## da queda e acende um anel branco no chão do alvo quando toca.
func play_strike(energy: float, seconds: float, white_hot: bool = false) -> void:
	var width: float = lerpf(WEAK_STRIKE_WIDTH, STRIKE_WIDTH, strength_of(energy))
	var tween: Tween
	var fall: float = seconds * STRIKE_LAND_SHARE

	if _has_blasted:
		return

	tween = create_tween().set_parallel(true)

	_strike.visible = true
	_strike.scale = Vector3(width, 0.01, width)
	_strike.position.y = STRIKE_HEIGHT
	_strike.set_instance_shader_parameter(&"strength", 1.0)
	_strike.set_instance_shader_parameter(&"white_hot", 0.0)
	_strike_light.omni_range = STRIKE_LIGHT_RANGE
	_strike_light.light_energy = STRIKE_LIGHT_ENERGY
	_strike_light.position.y = STRIKE_HEIGHT
	_strike_light.visible = true
	tween.tween_property(_strike, "scale:y", STRIKE_HEIGHT, fall)
	tween.tween_property(_strike, "position:y", STRIKE_HEIGHT * 0.5, fall)
	tween.tween_property(_strike_light, "position:y", 2.0, fall)

	if white_hot:
		_whiten_strike(tween, width, fall, seconds - fall)


## Clarão, faíscas e o cogumelo; o nó some quando o cogumelo acaba de se desfazer. is_indoors: num
## salão, de qualquer energia, o estouro é o que cabe debaixo da abóbada (HallBlast).
func play_blast(energy: float, is_indoors: bool = false) -> void:
	var strength: float = 0.0 if is_indoors else strength_of(energy)
	var radius: float = HALL_RADIUS if is_indoors else blast_radius_of(energy)
	var pace: float = lerpf(WEAK_PACE, STRONG_PACE, strength)
	var ball_radius: float = (
		HALL_RADIUS if is_indoors else MushroomCloud.fireball_radius_for(strength)
	)
	var lifetime: float = (
		HallBlast.SECONDS
		if is_indoors
		else maxf(BLAST_SECONDS * pace, MushroomCloud.lifetime_for(strength))
	)

	if _has_blasted:
		return

	_has_blasted = true
	_strength = strength
	_end_charge()
	# Blast fica visível desde a carga, só com as faíscas paradas: partícula que fica visível espera
	# a thread de desenho (GPUParticles3D, 4.7); o clarão se acende sozinho.
	_blast.scale = Vector3.ONE * radius

	_size_burst(_embers, radius)
	_embers.speed_scale = 1.0 / pace
	_embers.restart()

	_flash_white(strength, ball_radius)
	_fade_strike()
	_fade_strike_ring()

	if is_indoors:
		_hall.play()
	else:
		_mushroom.play(strength)

	add_child(
		BlastWind.new(
			global_position,
			_wind_reach(strength),
			_wind_seconds(strength),
			lerpf(WEAK_WIND, 1.0, strength)
		)
	)
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)


## O fim da queda em branco-quente e fino, e o anel branco aceso no chão do pouso ao estouro
## (planted segundos plantado).
func _whiten_strike(tween: Tween, width: float, fall: float, planted: float) -> void:
	var whiten_from: float = fall * WHITE_HOT_FROM
	var thin: float = width * WHITE_HOT_WIDTH_SHARE

	(
		tween
		. tween_method(
			_set_instance_parameter.bind(_strike, &"white_hot"), 0.0, 1.0, fall - whiten_from
		)
		. set_delay(whiten_from)
	)
	tween.tween_property(_strike, "scale:x", thin, fall - whiten_from).set_delay(whiten_from)
	tween.tween_property(_strike, "scale:z", thin, fall - whiten_from).set_delay(whiten_from)
	tween.tween_callback(_light_strike_ring).set_delay(fall)
	(
		tween
		. tween_property(_strike_ring, "size:x", STRIKE_RING_TO * 2.0, planted)
		. set_delay(fall)
		. set_ease(Tween.EASE_OUT)
	)
	(
		tween
		. tween_property(_strike_ring, "size:z", STRIKE_RING_TO * 2.0, planted)
		. set_delay(fall)
		. set_ease(Tween.EASE_OUT)
	)


func _light_strike_ring() -> void:
	_strike_ring.size = Vector3(STRIKE_RING_FROM * 2.0, _strike_ring.size.y, STRIKE_RING_FROM * 2.0)
	_strike_ring.modulate = Color.WHITE
	_strike_ring.visible = true


## O pilar de fogo do estouro em color, tapando o céu atrás (somado ao azul, o laranja fica rosa).
func tint_pillar(color: Color) -> void:
	_mushroom.pillar_material.set_shader_parameter(&"edge_color", color)
	_mushroom.pillar_material.set_shader_parameter(&"cover", 0.9)


## Capim pegando fogo entre span.x e span.y metros do alvo (só visual; ExplosionSpell dá o
## alcance, que para antes de quem conjura), sem labareda a menos de clearance m de keep_clear_of.
func burn_grass(span: Vector2, keep_clear_of: Vector3, clearance: float) -> void:
	if not _grass_fire.is_inside_tree():
		add_child(_grass_fire)

	_grass_fire.burn(global_position, span, _strength, keep_clear_of, clearance)


## Um círculo aparece do centro para fora a partir de start_share da carga, girando cada vez mais
## rápido até o fim dela.
## O disparo: os círculos clareiam e apagam em volta do pilar (a pilha se esconde sozinha no fim).
func _end_charge() -> void:
	if _charge_tween != null:
		_charge_tween.kill()

	_charge_sparks.emitting = false
	_charge_glow.light_energy = 0.0
	_charge_glow.visible = false

	if _charge.visible:
		_circles.flare()


## A escala do nó leva junto o ponto de emissão e a velocidade, mas não o tamanho da partícula
## nem o freio: cada explosão leva a sua cópia do processo, com o tamanho (feito para
## EMBERS_RADIUS) e o freio (em raios por segundo) crescendo junto com o raio.
func _size_burst(burst: GPUParticles3D, radius: float) -> void:
	var process: ParticleProcessMaterial = burst.process_material.duplicate()
	var growth: float = radius / EMBERS_RADIUS

	# O máximo primeiro: mínimo que passa do máximo leva o máximo junto, e ele crescia duas vezes.
	process.scale_max *= growth
	process.scale_min *= growth
	process.damping_max *= radius
	process.damping_min *= radius
	burst.process_material = process


## O raio que caiu fica aceso um instante no meio do clarão, engrossa e apaga.
func _fade_strike() -> void:
	var tween: Tween

	if not _strike.visible:
		return

	tween = create_tween().set_parallel(true)

	_strike.scale.y = STRIKE_HEIGHT
	_strike.position.y = STRIKE_HEIGHT * 0.5
	_strike_light.position.y = 2.0
	(
		tween
		. tween_method(
			_set_instance_parameter.bind(_strike, &"strength"), 1.0, 0.0, STRIKE_FADE_SECONDS
		)
		. set_delay(STRIKE_HOLD_SECONDS)
	)
	tween.tween_property(_strike, "scale:x", _strike.scale.x * 2.0, STRIKE_FADE_SECONDS).set_delay(
		STRIKE_HOLD_SECONDS
	)
	tween.tween_property(_strike, "scale:z", _strike.scale.z * 2.0, STRIKE_FADE_SECONDS).set_delay(
		STRIKE_HOLD_SECONDS
	)
	tween.tween_property(_strike_light, "light_energy", 0.0, STRIKE_FADE_SECONDS).set_delay(
		STRIKE_HOLD_SECONDS
	)
	tween.chain().tween_callback(_strike.hide)
	tween.tween_callback(_strike_light.hide)


func _fade_strike_ring() -> void:
	var tween: Tween

	if not _strike_ring.visible:
		return

	tween = create_tween()
	tween.tween_property(_strike_ring, "modulate:a", 0.0, STRIKE_RING_FADE_SECONDS)
	tween.tween_callback(_strike_ring.hide)


func _flash_white(strength: float, ball_radius: float) -> void:
	var tween: Tween = create_tween()
	var seconds: float = lerpf(WEAK_FLASH_SECONDS, STRONG_FLASH_SECONDS, strength)
	var peak: float = lerpf(WEAK_FLASH_STRENGTH, STRONG_FLASH_STRENGTH, strength)
	var side: float = ball_radius * FLASH_SPREAD

	# O disco é filho de Blast (escala do raio de jogo): a escala global é que vale.
	_flash.show()
	_flash.global_basis = Basis.from_scale(Vector3.ONE * side / _flash.mesh.get_aabb().size.x)
	(
		tween
		. tween_method(_set_instance_parameter.bind(_flash, &"strength"), peak, 0.0, seconds)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_callback(_flash.hide)


func _set_charge_fade(fade: float) -> void:
	_circles.set_fade(fade)
	_charge_glow.light_energy = minf(_charge_glow.light_energy, CHARGE_GLOW_ENERGY * fade)


func _set_instance_parameter(
	value: float, instance: GeometryInstance3D, parameter: StringName
) -> void:
	instance.set_instance_shader_parameter(parameter, value)


## Magia cancelada: os círculos apagam e o nó some.
func cancel() -> void:
	var tween: Tween = create_tween()

	if _charge_tween != null:
		_charge_tween.kill()

	_charge_sparks.emitting = false
	tween.tween_method(_set_charge_fade, 1.0, 0.0, CHARGE_FADE_SECONDS)
	tween.tween_callback(queue_free)


static func _wind_reach(strength: float) -> float:
	return MushroomCloud.fireball_radius_for(strength) * MushroomCloud.SHOCK_REACH


static func _wind_seconds(strength: float) -> float:
	return MushroomCloud.SHOCK_SECONDS * MushroomCloud.pace_for(strength)
