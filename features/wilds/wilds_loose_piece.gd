class_name WildsLoosePiece
extends BreakablePiece
## Peça solta do mundo gerado que serve de novo (WildsFloraDebris). O estouro de uma explosão cheia
## solta ~900 peças e só Destruction.MAX_LOOSE_PIECES ficam: as outras ~640 nasciam, voavam, sumiam
## e eram apagadas (três nós, o corpo da física e a malha na placa) no pior segundo. Esta, quando
## acaba de sumir, fica presa, limpa e sem malha, como uma peça em branco
## (WildsFloraBreaker.blank_piece), e avisa quem guarda o estoque; vestida de novo, sai igual a uma
## recém-feita.

## A peça acabou de sumir e espera outra planta: parada, sem malha, e nada a acerta.
signal spent(piece: WildsLoosePiece)


## Só desfaz o que dress e break_free não refazem na próxima vida (a forma velha fica até lá, sem
## camada): é no pior segundo do estouro que centenas somem.
func leave() -> void:
	var view: MeshInstance3D = get_child(1)

	# Quem já ia sair da cena (restaurar o mundo no meio do sumiço) não volta ao estoque.
	if is_queued_for_deletion():
		return

	# O que estava preso nela (a árvore em chamas) acaba com esta vida, como acabava com a peça.
	for index in range(2, get_child_count()):
		get_child(index).queue_free()

	is_loose = false
	is_fading = false
	_knocks_left = KNOCKS_PER_PIECE
	freeze = true
	# A próxima vida (fruta que só cai, sem velocidade dada) não herda o voo desta.
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	body_entered.disconnect(_on_body_entered)
	# A quantidade de fuligem fica na malha: zerá-la pergunta o padrão à thread de desenho, que
	# segura o quadro. Sem os materiais de fuligem ela não aparece, e a próxima fuligem a troca.
	if _scorch > 0.0:
		_scorch = 0.0
		SootyMaterials.wash(view)

	view.mesh = null

	spent.emit(self)
