class_name BoitataFire
extends Node3D
## Fogo do Boitatá fora da malha: duas luzes que tremem (cabeça e meio das costas), brasas subindo
## de três trechos da crista, o rastro chamuscado no chão (LavaMarks) e o sopro de fogo da boca,
## que deixa manchas em brasa onde cai. Tudo preso a ossos por posição (quem chama passa a pose);
## nada aqui lê o esqueleto. Longe ou fora da tela, some inteiro (partícula escondida não roda).

## O sopro chegou ao chão em `point`: quem conhece o mundo queima o que está em pé ali.
signal ground_burned(point: Vector3)

const HEAD_BONE: int = 0
const LIGHT_BONES: Array[int] = [1, 13]
const LIGHT_LIFT: float = 1.1
const EMBER_BONES: Array[int] = [4, 11, 18]
const FLICKER_SPEED: float = 9.0
const FLICKER_SHARE: float = 0.28
## Uma mancha de brasa no chão a cada tantos metros rastejados, da largura do corpo.
const TRAIL_MARK_SPACING: float = 1.3
const TRAIL_MARK_SIZE: float = 1.25
const TRAIL_MARK_FLAME_SHARE: float = 0.16
const STAIN: float = 0.0
## Sopro: o fogo anda este tanto à frente da boca por segundo, até BREATH_REACH.
const BREATH_REACH: float = 10.0
const BREATH_SPEED: float = 12.0
const BREATH_MARK_SECONDS: float = 0.14
const BREATH_MARK_SIZE: Vector2 = Vector2(1.0, 2.2)
const BREATH_MARK_FLAME_SHARE: float = 0.55
const BREATH_MARK_SPREAD: float = 0.7
const MIN_BURN_TO_MARK: float = 0.5

## (x, z) -> altura do chão; NAN onde não se sabe.
var ground: Callable

var _burn: float = 1.0
var _seconds_alive: float = 0.0
var _light_energies: PackedFloat32Array = PackedFloat32Array()
var _metres_since_mark: float = 0.0
var _last_chest: Vector3 = Vector3.ZERO
var _is_breathing: bool = false
var _breath_seconds: float = 0.0
var _seconds_to_breath_mark: float = 0.0
var _mouth: Transform3D = Transform3D.IDENTITY

@onready var _lights: Array[OmniLight3D] = [$HeadLight, $BackLight]
@onready var _embers: Array[GPUParticles3D] = [$NeckEmbers, $BackEmbers, $TailEmbers]
@onready var _breath: Node3D = $Breath
@onready var _breath_flames: GPUParticles3D = $Breath/Flames
@onready var _breath_sparks: GPUParticles3D = $Breath/Sparks
@onready var _breath_light: OmniLight3D = $Breath/Light
@onready var _marks: LavaMarks = $LavaMarks


func _ready() -> void:
	for light in _lights:
		_light_energies.append(light.light_energy)

	_breath_flames.emitting = false
	_breath_sparks.emitting = false
	_breath_light.visible = false


## Leva luzes, brasas e boca para a pose deste quadro. `mouth` olha para onde o sopro sai (-Z).
func follow(
	positions: PackedVector3Array, bases: Array[Basis], mouth: Transform3D, delta: float
) -> void:
	_seconds_alive += delta
	_mouth = mouth
	_breath.global_transform = mouth

	for index in _lights.size():
		var bone: int = LIGHT_BONES[index]
		var wave: float = sin(_seconds_alive * FLICKER_SPEED + index * 2.1)
		var slow_wave: float = sin(_seconds_alive * FLICKER_SPEED * 0.37 + index)

		_lights[index].global_position = positions[bone] + Vector3.UP * LIGHT_LIFT
		_lights[index].light_energy = (
			_light_energies[index] * (1.0 + wave * slow_wave * FLICKER_SHARE) * _burn
		)

	for index in _embers.size():
		var bone: int = EMBER_BONES[index]

		_embers[index].global_transform = Transform3D(bases[bone], positions[bone])

	if _is_breathing:
		_scorch_under_breath(delta)


## Quanto do fogo está aceso: 1 normal, mais no rugido, menos atordoado.
func set_burn(burn: float) -> void:
	_burn = burn


## O peito está em `chest` (no chão): a cada TRAIL_MARK_SPACING deixa uma mancha em brasa.
func leave_trail(chest: Vector3, heading: Vector3) -> void:
	_metres_since_mark += chest.distance_to(_last_chest)
	_last_chest = chest

	if _metres_since_mark < TRAIL_MARK_SPACING or _burn < MIN_BURN_TO_MARK:
		return

	_metres_since_mark = 0.0
	_marks.stamp(chest, TRAIL_MARK_SIZE, atan2(heading.x, heading.z), TRAIL_MARK_FLAME_SHARE, STAIN)


## Esquece o caminho andado até aqui (o bicho foi posto em outro lugar).
func reset_trail(chest: Vector3) -> void:
	_last_chest = chest
	_metres_since_mark = 0.0


func set_breathing(is_breathing: bool) -> void:
	_is_breathing = is_breathing
	_breath_seconds = 0.0
	_seconds_to_breath_mark = 0.0
	_breath_flames.emitting = is_breathing
	_breath_sparks.emitting = is_breathing
	_breath_light.visible = is_breathing


func is_breathing() -> bool:
	return _is_breathing


## Fogo escondido não é processado: luzes, brasas e sopro somem juntos.
func show_detail(is_shown: bool) -> void:
	visible = is_shown


## Ponto do chão onde o sopro bate agora: avança da boca até BREATH_REACH na direção dela.
func breath_landing() -> Vector3:
	var reach: float = minf(_breath_seconds * BREATH_SPEED, BREATH_REACH)
	var forward: Vector3 = -_mouth.basis.z
	var landing: Vector3 = _mouth.origin + Vector3(forward.x, 0.0, forward.z).normalized() * reach
	var height: float = ground.call(landing.x, landing.z) if ground.is_valid() else NAN

	landing.y = _mouth.origin.y if is_nan(height) else height

	return landing


func _scorch_under_breath(delta: float) -> void:
	var landing: Vector3
	var scatter: Vector3
	var size: float

	_breath_seconds += delta
	_seconds_to_breath_mark -= delta

	if _seconds_to_breath_mark > 0.0:
		return

	_seconds_to_breath_mark = BREATH_MARK_SECONDS
	scatter = Vector3(randf() - 0.5, 0.0, randf() - 0.5) * 2.0 * BREATH_MARK_SPREAD
	landing = breath_landing() + scatter
	size = randf_range(BREATH_MARK_SIZE.x, BREATH_MARK_SIZE.y)
	_marks.stamp(landing, size, randf() * TAU, BREATH_MARK_FLAME_SHARE, STAIN)
	ground_burned.emit(landing)
