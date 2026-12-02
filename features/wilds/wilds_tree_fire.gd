class_name WildsTreeFire
extends Node3D
## Árvore que queimou de pé segue em chamas por um tempo, como o capim aceso da referência:
## labaredas e faíscas na copa e fumaça subindo (o visual do FireGrid, FireLook), que apagam
## sozinhas depois de seconds; a fumaça termina de subir e o nó some.

## Lado da "célula" do FireLook usado na copa (as labaredas nascem espalhadas nele).
const LOOK_CELL: float = 3.0
## Altura (fração da árvore) do fogo, e a árvore de referência: maior que isso, fogo maior.
const FLAME_HEIGHT_SHARE: float = 0.55
const REFERENCE_HEIGHT: float = 5.0
const SMOKE_SECONDS: float = 3.5
## Partículas e vida (s) de labareda, fumaça e faísca.
const FLAME_AMOUNT: int = 30
const SMOKE_AMOUNT: int = 12
const SPARK_AMOUNT: int = 12
const VISIBLE_BOX: AABB = AABB(Vector3(-6, -4, -6), Vector3(12, 20, 12))


## Acende o fogo da árvore de altura height com o pé em foot (mundo), filho de parent.
static func light(parent: Node3D, foot: Vector3, height: float, seconds: float) -> WildsTreeFire:
	var fire: WildsTreeFire = WildsTreeFire.new()
	var look: FireLook = FireLook.for_cell_size(LOOK_CELL)

	fire.add_to_group(Destruction.RESTORABLE_GROUP)
	fire.add_child(_particles(look.flame_process, look.flame_mesh, FLAME_AMOUNT, 0.9))
	fire.add_child(_particles(look.smoke_process, look.smoke_mesh, SMOKE_AMOUNT, 3.2))
	fire.add_child(_particles(look.spark_process, look.spark_mesh, SPARK_AMOUNT, 1.8))
	parent.add_child(fire)
	fire.global_position = foot + Vector3.UP * height * FLAME_HEIGHT_SHARE
	fire.scale = Vector3.ONE * maxf(height / REFERENCE_HEIGHT, 0.5)
	fire.get_tree().create_timer(seconds).timeout.connect(fire.die_down)

	return fire


## Para de soltar chama; a fumaça que já subiu termina e o nó sai.
func die_down() -> void:
	for particles: GPUParticles3D in get_children():
		particles.emitting = false

	get_tree().create_timer(SMOKE_SECONDS).timeout.connect(queue_free)


func restore() -> void:
	queue_free()


static func _particles(
	process: ParticleProcessMaterial, mesh: QuadMesh, amount: int, lifetime: float
) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()

	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.amount = amount
	particles.lifetime = lifetime
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = VISIBLE_BOX

	return particles
