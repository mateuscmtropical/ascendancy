extends Node3D
## Conferência dos chefes do andar lado a lado, no tamanho do jogo: cada um
## parado na pose de espera. `--kindled` mostra a segunda fase. A cada EYE_SECONDS a câmera passa ao
## próximo: primeiro todos de longe, depois um a um de perto (a câmera vai até ele, seja qual for o
## número de chefes).

const KINDLED_ARGUMENT: String = "--kindled"
const GAP: float = 5.0
const EYE_SECONDS: float = 1.0

var _seconds: float = 0.0
var _bosses: Array[Boss] = []

@onready var _eyes: Array[Node] = find_children("*Eye*", "Camera3D", false, false)


func _ready() -> void:
	var ids: Array[StringName] = BossCatalog.BOSSES.keys()

	for index in ids.size():
		_stand(ids[index], (index - (ids.size() - 1) * 0.5) * GAP)


func _process(delta: float) -> void:
	var turn: int = int(_seconds / EYE_SECONDS)

	_seconds += delta
	(_eyes[mini(turn, 1)] as Camera3D).make_current()

	if turn >= 1:
		_look_at(_bosses[mini(turn - 1, _bosses.size() - 1)])


func _look_at(boss: Boss) -> void:
	var body: CreatureBody = boss._boss_body()
	var tall: float = body._top * body.scale.y
	var middle: Vector3 = boss.global_position + Vector3.UP * tall * 0.5

	(_eyes[1] as Camera3D).look_at_from_position(middle + Vector3(0.0, 0.2, 1.8) * tall, middle)


func _stand(id: StringName, at: float) -> void:
	var boss: Boss = Boss.new(id)

	add_child(boss)
	_bosses.append(boss)
	boss.set_physics_process(false)
	boss.global_position = Vector3(at, 0.0, 0.0)
	boss.rotation.y = 0.35

	if OS.get_cmdline_user_args().has(KINDLED_ARGUMENT):
		boss._boss_body().kindle()
