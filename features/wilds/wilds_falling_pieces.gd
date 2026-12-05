class_name WildsFallingPieces
extends RefCounted
## Os grupos de plantas de um pedaço do mundo gerado (WildsChunkContent) que têm alguma árvore
## caindo agora. Cada um guarda o próprio buffer, com a queda no meio (WildsFallingGroup); o
## conteúdo avisa aqui tudo o que muda numa planta.

var _falling_by_piece: Dictionary[MultiMeshInstance3D, WildsFallingGroup] = {}


func is_empty() -> bool:
	return _falling_by_piece.is_empty()


func has(piece: MultiMeshInstance3D) -> bool:
	return _falling_by_piece.has(piece)


func fall_of(piece: MultiMeshInstance3D, index: int) -> Vector4:
	return _falling_by_piece[piece].fall_of(index)


## A planta index de piece, desenhada como transforms, cai como path diz.
func drop(
	piece: MultiMeshInstance3D,
	kind: WildsFlora.Kind,
	index: int,
	path: Vector4,
	transforms: PackedFloat32Array
) -> void:
	if not has(piece):
		_falling_by_piece[piece] = WildsFallingGroup.new(
			piece, kind, WildsFallingGroup.interleaved(transforms)
		)

	_falling_by_piece[piece].drop(index, path)


func place(piece: MultiMeshInstance3D, index: int, placed: Transform3D) -> void:
	if has(piece):
		_falling_by_piece[piece].place(index, placed)


func land(piece: MultiMeshInstance3D, index: int) -> void:
	if has(piece):
		_falling_by_piece[piece].drop(index, Vector4.ZERO)


## piece acabou de ficar como swept diz, desenhada como transforms.
func follow(
	piece: MultiMeshInstance3D, swept: WildsSweptGroup, transforms: PackedFloat32Array, lays: bool
) -> void:
	var is_falling: bool = lays and not swept.falls.is_empty()

	if has(piece):
		_falling_by_piece[piece].change(swept.gone, {}, transforms)

	if has(piece) and lays:
		_falling_by_piece[piece].change(swept.laid, swept.falls, transforms)
	elif is_falling:
		_falling_by_piece[piece] = WildsFallingGroup.new(
			piece, WildsFlora.kind_of(swept.key), swept.falling_from(transforms)
		)


func upload(piece: MultiMeshInstance3D) -> void:
	_falling_by_piece[piece].upload()


## A malha que piece volta a ter quando ninguém mais cair.
func stand_as(piece: MultiMeshInstance3D, mesh: Mesh) -> void:
	_falling_by_piece[piece].standing_mesh = mesh


## Todas já deitaram: cada grupo volta a ser como antes da queda, e send (grupo) o põe na fila do
## envio do quadro, já sem a queda.
func finish(send: Callable) -> void:
	var pieces: Array[MultiMeshInstance3D] = _falling_by_piece.keys()

	for piece in pieces:
		_falling_by_piece[piece].finish()

	_falling_by_piece.clear()

	for piece in pieces:
		send.call(piece)
