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
## Quadros antes de o tempo contar: o primeiro depois de carregar traz os segundos da carga inteira,
## e o efeito se apagava antes de ser desenhado uma única vez.
const FRAMES: int = 3
## Tanto tempo sem a placa aprender nada novo: o que entrou na cena já se desenha sem travar.
const QUIET_SECONDS: float = 0.4
const COMPILATIONS: Array[Performance.Monitor] = [
	Performance.PIPELINE_COMPILATIONS_MESH,
	Performance.PIPELINE_COMPILATIONS_SURFACE,
	Performance.PIPELINE_COMPILATIONS_DRAW,
]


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
	effect.process_mode = Node.PROCESS_MODE_INHERIT
	effect.visible = true

	# Luz direcional não fica enterrada: ela acenderia o mundo inteiro (o clarão da explosão).
	for node in effect.find_children("*", "Node3D", true, false):
		(node as Node3D).visible = not node is DirectionalLight3D

	for particles in effect.find_children("*", "GPUParticles3D", true, false):
		(particles as GPUParticles3D).emitting = true

	await after_drawing(effect.get_tree())

	if is_instance_valid(effect):
		effect.hide()
		effect.process_mode = Node.PROCESS_MODE_DISABLED


## Para o que aquece com um material que já vive em outro lugar: desenhado uma vez, sai da cena.
static func pass_by(sample: Node) -> void:
	await after_drawing(sample.get_tree())

	if is_instance_valid(sample):
		sample.queue_free()


## Espera o que acabou de entrar na cena ser desenhado e compilar.
static func after_drawing(tree: SceneTree) -> void:
	for frame in FRAMES:
		await tree.process_frame

	await tree.create_timer(SECONDS).timeout


## Espera a placa parar de aprender (QUIET_SECONDS), e no máximo limit_seconds.
static func until_quiet(tree: SceneTree, limit_seconds: float) -> void:
	var began: int = Time.get_ticks_msec()
	var quiet_since: int = began
	var learnt: int = -1

	while _seconds_since(quiet_since) < QUIET_SECONDS and _seconds_since(began) < limit_seconds:
		var now: int = _learnt_so_far()

		if now != learnt:
			learnt = now
			quiet_since = Time.get_ticks_msec()

		await tree.process_frame


static func _learnt_so_far() -> int:
	return COMPILATIONS.reduce(
		func(sum: int, monitor: Performance.Monitor) -> int:
			return sum + int(Performance.get_monitor(monitor)),
		0
	)


static func _seconds_since(began_msec: int) -> float:
	return (Time.get_ticks_msec() - began_msec) / 1000.0


## Filho do efeito guardado: sai junto com ele, e a ligação com as opções também.
class Rekindler:
	extends Node

	func _ready() -> void:
		GameSettings.setting_changed.connect(_on_setting_changed)

	func _on_setting_changed(setting: GameSettings.Setting) -> void:
		if GameSettings.is_graphics(setting):
			EffectPrewarm._light_up(get_parent())
