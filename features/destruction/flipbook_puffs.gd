class_name FlipbookPuffs
extends RefCounted
## Monta os emissores de novelos de flipbook (art/shaders/flipbook_smoke.gdshader) das explosões:
## poucas partículas grandes soltas de uma vez, cada uma um quad de lado 1 que o processo põe no
## tamanho. Quem usa (MushroomCloud) só diz onde nascem e para onde vão. Daqui sai também o tubo do
## pilar de fogo dela.


## Emissor parado, filho de holder, que solta amount novelos de uma vez no restart(). lift sobe o
## quad para o chão do flipbook (que fica abaixo do meio do quadro) cair na origem da partícula.
static func add_emitter(
	holder: Node3D, material: Material, lift: float, amount: int
) -> GPUParticles3D:
	var puffs: GPUParticles3D = GPUParticles3D.new()
	var quad: QuadMesh = QuadMesh.new()

	quad.material = material
	quad.center_offset = Vector3.UP * lift
	puffs.amount = amount
	puffs.emitting = false
	puffs.one_shot = true
	puffs.explosiveness = 1.0
	puffs.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	puffs.draw_pass_1 = quad
	puffs.process_material = ParticleProcessMaterial.new()
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(puffs)

	return puffs


## Processo comum aos novelos: nascem pequenos e crescem até um lado entre side.x e side.y vezes
## unit metros, com o quad girado no máximo tilt graus (o giro sorteado também decide quem sai
## espelhado no shader).
static func grow_process(unit: float, side: Vector2, tilt: float) -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()

	process.gravity = Vector3.ZERO
	process.spread = 0.0
	process.angle_min = -tilt
	process.angle_max = tilt
	process.scale_min = unit * side.x
	process.scale_max = unit * side.y
	process.scale_curve = ramp(0.55, 1.0)

	return process


## Curva reta de from (no nascimento) a to (no fim da vida da partícula).
static func ramp(from: float, to: float) -> CurveTexture:
	var curve: Curve = Curve.new()
	var texture: CurveTexture = CurveTexture.new()

	curve.add_point(Vector2(0.0, from))
	curve.add_point(Vector2(1.0, to))
	texture.curve = curve

	return texture


## Caixa de visibilidade de um emissor cujos novelos chegam a reach metros para os lados.
static func reach_box(reach: float, height: float) -> AABB:
	return AABB(Vector3(-reach, -height * 0.2, -reach), Vector3(reach * 2.0, height, reach * 2.0))


## Tubo de altura 1 e raio 1 (a escala do nó dá o tamanho), sem tampas.
static func tube(material: Material) -> CylinderMesh:
	var pipe: CylinderMesh = CylinderMesh.new()

	pipe.bottom_radius = 1.0
	pipe.top_radius = 1.0
	pipe.height = 1.0
	pipe.radial_segments = 64
	pipe.rings = 1
	pipe.cap_top = false
	pipe.cap_bottom = false
	pipe.material = material

	return pipe
