class_name EffectPrewarm
extends RefCounted
## Aquece um efeito visual antes do primeiro uso: a cena dele vive por um instante com tudo
## visível e emitindo, debaixo do chão, minúscula, para o renderizador compilar os shaders e as
## partículas já na carga da fase. Sem isso o primeiro disparo de uma magia engasga.

## Fundo o bastante para nenhum chão do jogo deixar ver, perto o bastante para a câmera que
## olha para o corpo ainda ter o ponto no campo de visão (fora dele nada é desenhado nem compila).
const DEPTH: float = 6.0
const SCALE: float = 0.002
const SECONDS: float = 0.5


## Instancia scene como filha de host, enterrada sob ele, e a tira de cena logo depois. Devolve
## a instância, para quem quiser aquecer mais alguma coisa junto dela.
static func warm(scene: PackedScene, host: Node3D) -> Node3D:
	var effect: Node3D = scene.instantiate()

	host.add_child(effect)
	effect.position = Vector3.DOWN * DEPTH
	effect.scale = Vector3.ONE * SCALE
	effect.visible = true

	for node in effect.find_children("*", "Node3D", true, false):
		(node as Node3D).visible = true

	for particles in effect.find_children("*", "GPUParticles3D", true, false):
		(particles as GPUParticles3D).emitting = true

	host.get_tree().create_timer(SECONDS).timeout.connect(effect.queue_free)

	return effect
