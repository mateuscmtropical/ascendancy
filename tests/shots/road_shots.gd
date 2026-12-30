extends "res://tests/shots/haven_shots.gd"
## Palco leve das coisas da estrada, num campo plano com o céu do jogo: --goods=<peça,peça> põe as
## peças de art/road (ou de art/<--from=>) em fila, de --gap= em --gap= metros a leste (4 sem ele).
## O resto é o de haven_shots.gd.

const GAP: float = 4.0


func _build_place() -> void:
	var goods: PackedStringArray = _argument("--goods=", "").split(",", false)
	var folder: String = _argument("--from=", "road")
	var gap: float = float(_argument("--gap=", str(GAP)))
	var field: MeshInstance3D = _field()

	field.position.y = 0.0
	add_child(field)

	for index in goods.size():
		if goods[index] == "_":
			continue

		var piece: Node3D = (load(MODEL_PATH % [folder, goods[index]]) as PackedScene).instantiate()

		piece.position.x = index * gap
		add_child(piece)
