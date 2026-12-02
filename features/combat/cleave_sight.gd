class_name CleaveSight
extends RefCounted
## O risco do corte visto da câmera: o olho e os rumos das duas pontas dele. O plano que passa pelos
## três corta o mundo exatamente em cima do que foi desenhado na tela, perto ou longe. Só conta.

## A lâmina nunca fica mais larga que isto para cada lado, por mais longe que esteja o alvo.
const MAX_HALF_WIDTH: float = 16.0

var eye: Vector3
## Rumos das pontas, a da esquerda da tela primeiro.
var left: Vector3
var right: Vector3


func _init(seen_from: Vector3, left_end: Vector3, right_end: Vector3) -> void:
	eye = seen_from
	left = left_end.normalized()
	right = right_end.normalized()


## Rumo da lâmina: o meio do risco.
func direction() -> Vector3:
	return (left + right).normalized()


## Inclinação (Impact.roll) que deita a lâmina no plano do risco.
func roll() -> float:
	var forward: Vector3 = direction()
	var level: Vector3 = forward.cross(Vector3.UP).normalized()

	return -level.signed_angle_to((right - left).slide(forward), forward)


## Meia largura da lâmina para, a distance metros do olho, ela ter o tamanho do risco na tela.
func half_width_at(distance: float) -> float:
	return minf(tan(left.angle_to(right) / 2.0) * distance, MAX_HALF_WIDTH)


## De onde a lâmina sai: no plano do risco, ahead metros à frente de body.
func start_from(body: Vector3, ahead: float) -> Vector3:
	var forward: Vector3 = direction()

	return eye + forward * maxf((body - eye).dot(forward) + ahead, 0.0)
