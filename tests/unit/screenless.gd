class_name Screenless
extends RefCounted
## Sem tela (--headless) o motor desenha de mentira, e esse desenhista guarda o material já apagado
## de um nó criado e apagado no mesmo quadro: quando a thread de desenho passa na hora errada, ele
## reclama. Na placa de vídeo o erro não existe. Um teste que monta e desmonta uma masmorra inteira
## com a thread rodando falhava por isso uma vez em cada cinco.

const RENDERER: String = "servers/rendering/dummy/"


## No fim do teste, com o get_errors() dele: só os erros desse desenhista são perdoados.
static func forgive(errors: Array) -> void:
	for error: GutTrackedError in errors:
		if str(error.file).contains(RENDERER):
			error.handled = true
