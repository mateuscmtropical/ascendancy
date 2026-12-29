class_name StepGlide
extends RefCounted
## O corpo que venceu um degrau (StepClimber) já está em cima dele; o que se vê, o modelo e a
## câmera, vai atrás e chega num instante. Sem isto cada degrau era um tranco na tela. Só enfeite:
## não mexe na física.

## Por segundo: a 12, um degrau de joelho some em um quarto de segundo, e uma escada subida
## correndo vira uma rampa. Número do Claude, dono não escolheu.
const PACE: float = 12.0
## Onde se deixa de alisar (m): mais que isto não foi degrau.
const LONGEST: float = 0.6
const LEAST: float = 0.001

## Do corpo até onde o modelo ainda está.
var offset: Vector3 = Vector3.ZERO


func jump(moved: Vector3) -> void:
	offset = (offset - moved).limit_length(LONGEST)


func reset() -> void:
	offset = Vector3.ZERO


## O modelo e a câmera chegam ao degrau logo depois do corpo.
func show(delta: float, body: PlayerController, model: Node3D, camera: PlayerCamera) -> void:
	if offset == Vector3.ZERO and camera.glide == Vector3.ZERO:
		return

	offset *= exp(-PACE * delta)

	if offset.length() < LEAST:
		offset = Vector3.ZERO

	camera.glide = offset

	if not body.is_riding():
		model.position = body.global_basis.inverse() * offset


## Quem vinha no chão e passou da beira de um degrau desce pisando, em vez de cair.
func step_down(body: PlayerController) -> void:
	var way_down: Vector3 = (
		Vector3.ZERO if body.is_on_floor() else StepClimber.down(body, body.velocity)
	)

	if way_down == Vector3.ZERO:
		return

	body.global_position += way_down
	body.velocity.y = 0.0
	jump(way_down)
	body.apply_floor_snap()
