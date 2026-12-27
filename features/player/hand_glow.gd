class_name HandGlow
extends Node3D
## O poder juntando na mão de quem conjura (HandCharge): uma bola acesa na cor do elemento que
## cresce e pulsa com a carga, labaredas subindo dela, faíscas puxadas em espiral para dentro e uma
## luz que acende a mão e o corpo. No disparo a bola estoura num clarão e as faíscas saem para fora;
## apagando, some na hora. Quando a última faísca do disparo morre a bola descansa (parada, sem
## bola nem luz) até a próxima carga: acordada, ela seguia a mão e mandava o lugar de três
## partículas e a força da luz à placa em todo quadro, sem nada na tela. As três partículas ficam
## sempre visíveis e paradas: partícula que passa a visível pergunta à thread de desenho se está
## parada, e o jogo espera a resposta no quadro em que a carga começa.

## Tamanho da bola (m) sem carga e cheia; a pulsação cresce com a carga.
const ORB_SIZE: Vector2 = Vector2(0.1, 0.34)
const HALO_SHARE: float = 2.4
const PULSE_HZ: float = 6.0
const PULSE_DEPTH: float = 0.12
## Luz na mão sem carga e cheia.
const LIGHT_ENERGY: Vector2 = Vector2(0.4, 3.2)
## O estouro do disparo: quanto a bola cresce e em quanto tempo some.
const DISCHARGE_GROWTH: float = 2.2
const DISCHARGE_SECONDS: float = 0.2
## Do disparo até a última faísca dele morrer (a vida das partículas do estouro e uma folga).
const REST_SECONDS: float = 0.9
## O brilho das faíscas do disparo com strength 0 e 1: fracas, ficam na cor do elemento em vez de
## virarem bolhas brancas.
const BURST_ENERGY: Vector2 = Vector2(0.7, 3.0)

## Quanto da luz e das faíscas do disparo aparece: menos nas magias iniciais (QuickCast), que saem
## uma atrás da outra e lavariam o chão de luz.
var strength: float = 1.0

var _charge: float = 0.0
var _seconds: float = 0.0
var _discharge_left: float = 0.0
var _rest_left: float = 0.0
var _shows_orb: bool = true

@onready var _orb: MeshInstance3D = $Orb
@onready var _halo: MeshInstance3D = $Halo
@onready var _flames: GPUParticles3D = $Flames
@onready var _motes: GPUParticles3D = $Motes
@onready var _burst: GPUParticles3D = $Burst
@onready var _light: OmniLight3D = $Light


func _ready() -> void:
	clear()


func _process(delta: float) -> void:
	var pulse: float = 1.0 + sin(_seconds * TAU * PULSE_HZ) * PULSE_DEPTH * _charge
	var size: float = lerpf(ORB_SIZE.x, ORB_SIZE.y, _charge) * pulse

	_seconds += delta

	if _rest_left > 0.0:
		_rest_left -= delta

		if _rest_left <= 0.0:
			clear()

			return

	if _discharge_left > 0.0:
		_discharge_left = maxf(_discharge_left - delta, 0.0)
		_show_discharge(size)

		return

	_orb.scale = Vector3.ONE * size
	_halo.scale = Vector3.ONE * size * HALO_SHARE
	_light.light_energy = lerpf(LIGHT_ENERGY.x, LIGHT_ENERGY.y, _charge) * pulse * strength


## Cor do elemento: gradiente de fogo da bola (escuro -> quente -> quase branco) e cor das faíscas
## e da luz. shows_orb = false deixa só luz e faíscas (a bola de fogo já é a bola dela).
func set_element(ramp: Texture2D, color: Color, shows_orb: bool) -> void:
	_shows_orb = shows_orb

	for orb in [_orb, _halo, _flames, _burst]:
		_material_of(orb).set_shader_parameter(&"fire_ramp", ramp)

	_material_of(_motes).set_shader_parameter(&"core_color", color.lerp(Color.WHITE, 0.6))
	(_motes.process_material as ParticleProcessMaterial).color = color
	_light.light_color = color


## Começa a juntar (carga 0): tudo aceso, as faíscas correndo para dentro.
func ignite() -> void:
	_discharge_left = 0.0
	_rest_left = 0.0
	_seconds = 0.0
	set_process(true)
	_light.visible = true
	_orb.visible = _shows_orb
	_halo.visible = _shows_orb
	_flames.emitting = _shows_orb
	_motes.emitting = true
	set_charge(0.0)


func set_charge(ratio: float) -> void:
	_charge = clampf(ratio, 0.0, 1.0)
	_flames.amount_ratio = lerpf(0.2, 1.0, _charge)
	_motes.amount_ratio = lerpf(0.25, 1.0, _charge)


## O disparo: a bola estoura num clarão e some, as faíscas saem para fora (as que já estavam no
## ar terminam o voo sozinhas).
func discharge() -> void:
	_discharge_left = DISCHARGE_SECONDS
	_rest_left = REST_SECONDS
	_flames.emitting = false
	_motes.emitting = false
	_burst.amount_ratio = strength
	_material_of(_burst).set_shader_parameter(
		&"fire_energy", lerpf(BURST_ENERGY.x, BURST_ENERGY.y, strength)
	)
	_burst.restart()


## Apaga na hora (carga desistida ou curta demais) e descansa: nada a desenhar nem a mover.
func clear() -> void:
	_discharge_left = 0.0
	_rest_left = 0.0
	_flames.emitting = false
	_motes.emitting = false
	_orb.visible = false
	_halo.visible = false
	_light.visible = false
	set_process(false)


## Acesa ou ainda soltando as faíscas do disparo: a mão a segue (em descanso fica onde está).
func is_awake() -> bool:
	return is_processing()


func is_lit() -> bool:
	return visible and (_discharge_left > 0.0 or _motes.emitting)


func _show_discharge(size: float) -> void:
	var progress: float = 1.0 - _discharge_left / DISCHARGE_SECONDS
	var fade: float = 1.0 - progress

	_orb.scale = Vector3.ONE * size * lerpf(1.0, DISCHARGE_GROWTH, progress)
	_halo.scale = _orb.scale * HALO_SHARE
	_orb.set_instance_shader_parameter(&"opacity", fade)
	_halo.set_instance_shader_parameter(&"opacity", fade * 0.5)
	_light.light_energy = LIGHT_ENERGY.y * 2.0 * fade * strength

	if _discharge_left <= 0.0:
		_orb.set_instance_shader_parameter(&"opacity", 1.0)
		_halo.set_instance_shader_parameter(&"opacity", 0.5)
		_orb.visible = false
		_halo.visible = false
		_light.visible = false


func _material_of(node: GeometryInstance3D) -> ShaderMaterial:
	if node is GPUParticles3D:
		return (node as GPUParticles3D).draw_pass_1.surface_get_material(0) as ShaderMaterial

	return (node as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
