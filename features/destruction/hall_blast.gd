class_name HallBlast
extends Node3D
## O fogo da Explosão dentro de um salão, visto a poucos metros. O cogumelo (MushroomCloud) é
## feito de cartões para 200 m de distância: ali dentro a bola virava uma folha chapada, com as
## janelas aparecendo através dela, e o fogo do pé, algodão amarelo. Aqui o fogo é malha redonda, o
## mesmo da bola de fogo do herói (art/shaders/fireball_sphere.gdshader): uma bola grande abre no
## alvo, branca de tão quente, as menores estouram em volta e acima dela uma puxando a outra
## (BALLS), um anel corre pelo piso, as brasas sobem e a luz morre junto com o fogo. A fumaça é rala
## e some logo, para não tapar quem ainda luta; no piso fica a mancha (ScorchMark). play() uma vez;
## depois de SECONDS não resta nada aceso. Só visual.

## As bolas na ordem em que estouram: o meio, em volta do alvo, e o raio aberta (w), em metros.
## Nada chega a quem conjura, que fica a ExplosionSpell.ROOM_NEAREST do alvo.
const BALLS: Array[Vector4] = [
	Vector4(0.0, 2.7, 0.0, 4.8),
	Vector4(4.9, 1.5, 1.4, 2.5),
	Vector4(-3.3, 1.9, 3.9, 2.1),
	Vector4(0.7, 7.6, -0.4, 3.3),
	Vector4(-4.8, 1.6, -2.1, 2.7),
	Vector4(2.4, 2.6, -4.6, 2.3),
	Vector4(-1.2, 10.9, 0.6, 2.1),
]
## Quanto cada uma demora a estourar depois da anterior.
const CHAIN_SECONDS: float = 0.07
## Quanto uma bola vive: um tanto, mais outro por metro de raio (a pequena queima depressa).
const LIFE_SECONDS: float = 1.2
const LIFE_SECONDS_PER_METRE: float = 0.27
## Abre de START_SHARE do raio até ele em OPEN_SECONDS, branca por WHITE_SECONDS; quando o fogo
## começa a falhar (BREAK_AGE) incha até SWELL e sobe RISE_SHARE raios.
const START_SHARE: float = 0.06
const OPEN_SECONDS: float = 0.4
const WHITE_SECONDS: float = 0.16
const WHITE_HEAT: float = 0.8
const BREAK_AGE: float = 0.3
const SWELL: float = 1.2
const RISE_SHARE: float = 0.5
## A luz nasce com a bola grande e some com o fogo dela.
const LIGHT_ENERGY: float = 26.0
const LIGHT_SECONDS: float = 1.7
## Anel do piso: até as paredes.
const RING_REACH: float = 11.5
const RING_SECONDS: float = 0.6
const SCORCH_RADIUS: float = 5.5
const SECONDS: float = 3.4

@export var ball_mesh: Mesh

var _balls: Array[MeshInstance3D] = []

@onready var _ring: MeshInstance3D = $Ring
@onready var _embers: GPUParticles3D = $Embers
@onready var _light: OmniLight3D = $Light


func _ready() -> void:
	for spot: Vector4 in BALLS:
		_balls.append(_add_ball())


## Quanto dura uma bola desse raio, do estouro ao último fiapo de fumaça.
static func life_of(radius: float) -> float:
	return LIFE_SECONDS + radius * LIFE_SECONDS_PER_METRE


func play() -> void:
	var tween: Tween = create_tween().set_parallel(true)

	_embers.restart()
	_light.show()
	_ring.show()
	_ring.scale = Vector3.ONE
	tween.tween_property(_light, ^"light_energy", 0.0, LIGHT_SECONDS).from(LIGHT_ENERGY)
	(
		tween
		. tween_property(_ring, ^"scale", Vector3.ONE * RING_REACH, RING_SECONDS)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_method(_fade_ring, 1.0, 0.0, RING_SECONDS)
	tween.tween_callback(_ring.hide).set_delay(RING_SECONDS)
	tween.tween_callback(_light.hide).set_delay(LIGHT_SECONDS)

	for index in BALLS.size():
		_burst(tween, index)

	ScorchMark.place(get_tree().root, global_position, Vector3.UP, SCORCH_RADIUS)


func _burst(tween: Tween, index: int) -> void:
	var life: float = life_of(BALLS[index].w)
	var delay: float = CHAIN_SECONDS * index

	tween.tween_callback(_balls[index].show).set_delay(delay)
	tween.tween_method(_shape.bind(index), 0.0, life, life).set_delay(delay)
	tween.tween_callback(_balls[index].hide).set_delay(delay + life)


## A bola index aos seconds de vida dela. A idade do fogo anda com o quadrado do tempo: o fogo fica
## com a maior parte da vida e a fumaça só com o fim.
func _shape(seconds: float, index: int) -> void:
	var place: Vector4 = BALLS[index]
	var ball: MeshInstance3D = _balls[index]
	var age: float = pow(seconds / life_of(place.w), 2.0)
	var opened: float = 1.0 - pow(1.0 - minf(seconds / OPEN_SECONDS, 1.0), 3.0)
	var breaking: float = smoothstep(BREAK_AGE, 1.0, age)
	var white: float = 1.0 - smoothstep(0.0, WHITE_SECONDS, seconds)

	ball.position = Vector3(place.x, place.y * opened + place.w * RISE_SHARE * breaking, place.z)
	ball.scale = (
		Vector3.ONE * place.w * lerpf(START_SHARE, 1.0, opened) * lerpf(1.0, SWELL, breaking)
	)
	ball.set_instance_shader_parameter(&"age", age)
	ball.set_instance_shader_parameter(&"heat_boost", white * WHITE_HEAT)


func _fade_ring(fade: float) -> void:
	_ring.set_instance_shader_parameter(&"fade", fade)


func _add_ball() -> MeshInstance3D:
	var ball: MeshInstance3D = MeshInstance3D.new()

	ball.mesh = ball_mesh
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Fora do que a mancha do piso pinta: a caixa dela é alta e cortava o fogo numa linha reta.
	ball.layers = CharacterModel.BODY_LAYER
	ball.extra_cull_margin = 2.0
	ball.hide()
	add_child(ball)

	return ball
