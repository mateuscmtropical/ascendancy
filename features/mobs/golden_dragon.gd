class_name GoldenDragon
extends Node3D
## O dragão dourado de carne e escama (o da magia é de energia), guardado para ser um mob lendário.
## Por enquanto só aparece: paira enrolado no ar em cima da toca do Boitatá, respirando, sem luta
## nem colisão (dono, 19/12: "deixar ele junto do boi tata, pra sempre lembrar de ver no jogo").
## Números do Claude, dono não escolheu.

const BODY_METRES: float = 119.0
## A volta que ele faz no ar: raio, quanto dela o corpo cobre e as ondas para cima e para baixo. O
## rabo fica no alto e a cabeça embaixo, acima dos telhados.
const COIL_RADIUS: float = 25.0
const COIL_TURNS: float = 0.85
const COIL_POINTS: int = 16
const TAIL_HEIGHT: float = 30.0
const HEAD_HEIGHT: float = 15.0
const WAVES: float = 2.0
const WAVE_METRES: float = 2.5
## Sobe e desce devagar, e a boca abre e fecha com o fôlego.
const BOB_METRES: float = 1.2
const BREATH_SECONDS: float = 6.0
const MOUTH_CLOSED: float = 0.12
const MOUTH_OPEN: float = 0.5

var _body: DragonBody = DragonBody.new()
var _seconds: float = 0.0


func _ready() -> void:
	var path: DragonPath = DragonPath.new(coil())

	_body.name = "Body"
	_body.is_solid = true
	_body.body_metres = BODY_METRES
	_body.build(path)
	_body.paint(&"head_distance", path.length)
	add_child(_body)


func _process(delta: float) -> void:
	var breath: float

	_seconds += delta
	breath = sin(_seconds * TAU / BREATH_SECONDS)
	_body.position.y = breath * BOB_METRES
	_body.paint(&"mouth_open", lerpf(MOUTH_CLOSED, MOUTH_OPEN, breath * 0.5 + 0.5))


## Os pontos da volta, do rabo à cabeça, em metros a partir do chão embaixo dele.
static func coil() -> PackedVector3Array:
	var points: PackedVector3Array = []

	for index in COIL_POINTS:
		var along: float = float(index) / (COIL_POINTS - 1)
		var flat: Vector2 = Vector2.from_angle(along * COIL_TURNS * TAU) * COIL_RADIUS
		var height: float = lerpf(TAIL_HEIGHT, HEAD_HEIGHT, along)

		points.append(Vector3(flat.x, height + sin(along * WAVES * TAU) * WAVE_METRES, flat.y))

	return points
