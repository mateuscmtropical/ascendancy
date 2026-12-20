extends Node3D
## Conferência dos chefes do andar lado a lado, no tamanho do jogo: cada um
## parado na pose de espera. `--kindled` mostra a segunda fase. Cada câmera vale EYE_SECONDS.

const KINDLED_ARGUMENT: String = "--kindled"
const GAP: float = 5.0
const EYE_SECONDS: float = 1.0

var _seconds: float = 0.0

@onready var _eyes: Array[Node] = find_children("*Eye*", "Camera3D", false, false)


func _ready() -> void:
	var ids: Array[StringName] = BossCatalog.BOSSES.keys()

	for index in ids.size():
		_stand(ids[index], (index - (ids.size() - 1) * 0.5) * GAP)


func _process(delta: float) -> void:
	_seconds += delta
	(_eyes[mini(int(_seconds / EYE_SECONDS), _eyes.size() - 1)] as Camera3D).make_current()


func _stand(id: StringName, at: float) -> void:
	var boss: Boss = Boss.new(id)

	add_child(boss)
	boss.set_physics_process(false)
	boss.global_position = Vector3(at, 0.0, 0.0)
	boss.rotation.y = 0.35

	if OS.get_cmdline_user_args().has(KINDLED_ARGUMENT):
		boss._boss_body().kindle()
