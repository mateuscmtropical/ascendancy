class_name EffectPrewarm
extends RefCounted
## Aquece um efeito visual antes do primeiro uso: a cena dele vive por um instante com tudo
## visível e emitindo, debaixo do chão, minúscula, para o renderizador compilar os shaders e as
## partículas já na carga da fase. Sem isso o primeiro disparo de uma magia engasga.
## Depois a cena fica guardada, escondida e parada: o shader de um material feito em código só vive
## enquanto algum material daquele jeito existe, e apagar a cena fazia cada disparo compilar tudo de
## novo (a explosão travava 75 ms ao começar a carregar). Trocar uma opção gráfica também joga tudo
## fora: a cena acende de novo por um instante.

## Fundo o bastante para nenhum chão do jogo deixar ver, perto o bastante para a câmera que
## olha para o corpo ainda ter o ponto no campo de visão (fora dele nada é desenhado nem compila).
const DEPTH: float = 6.0
const SCALE: float = 0.002
const SECONDS: float = 0.5


## Instancia scene como filha de host, enterrada sob ele, e a esconde logo depois. Devolve
## a instância, para quem quiser aquecer mais alguma coisa junto dela.
static func warm(scene: PackedScene, host: Node3D) -> Node3D:
	return keep(scene.instantiate(), host)


## O mesmo com um efeito já montado, que passa a ser filho de host.
static func keep(effect: Node3D, host: Node3D) -> Node3D:
	host.add_child(effect)
	effect.position = Vector3.DOWN * DEPTH
	effect.scale = Vector3.ONE * SCALE
	_light_up(effect)
	effect.add_child(Rekindler.new())

	return effect


static func _light_up(effect: Node3D) -> void:
	var warmed: SceneTreeTimer = effect.get_tree().create_timer(SECONDS)

	effect.process_mode = Node.PROCESS_MODE_INHERIT
	effect.visible = true

	# Luz direcional não fica enterrada: ela acenderia o mundo inteiro (o clarão da explosão).
	for node in effect.find_children("*", "Node3D", true, false):
		(node as Node3D).visible = not node is DirectionalLight3D

	for particles in effect.find_children("*", "GPUParticles3D", true, false):
		(particles as GPUParticles3D).emitting = true

	warmed.timeout.connect(effect.hide)
	warmed.timeout.connect(effect.set_process_mode.bind(Node.PROCESS_MODE_DISABLED))


## Filho do efeito guardado: sai junto com ele, e a ligação com as opções também.
class Rekindler:
	extends Node

	func _ready() -> void:
		GameSettings.setting_changed.connect(_on_setting_changed)

	func _on_setting_changed(setting: GameSettings.Setting) -> void:
		if GameSettings.is_graphics(setting):
			EffectPrewarm._light_up(get_parent())
