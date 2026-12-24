extends "res://tests/shots/haven_shots.gd"
## Palco leve das coisas da estrada, num campo plano com o céu do jogo: --goods=<peça,peça> põe as
## peças de art/road em fila (de 4 em 4 m a leste). O resto é o de haven_shots.gd.

const GAP: float = 4.0


func _build_place() -> void:
	var goods: PackedStringArray = _argument("--goods=", "").split(",", false)
	var field: MeshInstance3D = _field()

	field.position.y = 0.0
	add_child(field)

	for index in goods.size():
		if goods[index] == "_":
			continue

		var piece: Node3D = (load(MODEL_PATH % ["road", goods[index]]) as PackedScene).instantiate()

		piece.position.x = index * GAP
		add_child(piece)
