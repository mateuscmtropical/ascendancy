class_name DistantRest
extends Node
## Longe demais da câmera para alguém ver ou ouvir, os moradores, bichos e carroças da vila param:
## sem isso cada um andava, desviava e batia no mundo a cada passo da física com o jogador do outro
## lado dele. De volta perto, seguem de onde estavam. Espelha o que WildsFaunaKeeper faz na mata.

## Uma pessoa a esta distância (m) tem menos de 6 pontos de altura na tela cheia.
const REST_DISTANCE: float = 250.0
const CHECK_SECONDS: float = 0.5

## Nós cujos filhos (Node3D) descansam, cada um pela própria distância.
var groups: Array[Node] = []

var _seconds_until_check: float = 0.0


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()

	_seconds_until_check -= delta

	if _seconds_until_check > 0.0 or camera == null:
		return

	_seconds_until_check = CHECK_SECONDS
	settle_from(camera.global_position)


## Para quem está longe de eye e acorda quem está perto.
func settle_from(eye: Vector3) -> void:
	for group in groups:
		group.get_children().map(_settle.bind(eye))


func _settle(child: Node, eye: Vector3) -> void:
	var body: Node3D = child as Node3D

	if body == null:
		return

	body.process_mode = (
		Node.PROCESS_MODE_DISABLED
		if body.global_position.distance_to(eye) > REST_DISTANCE
		else Node.PROCESS_MODE_INHERIT
	)
