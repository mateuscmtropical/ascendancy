class_name MagicCircleStack
extends Node3D
## Pilha de círculos mágicos empilhados no ar sobre o alvo, cada um com a sua força da natureza
## (MagicCircles.EXPLOSION). Cada círculo tem relevo: a faixa de runas, a figura e o selo ficam em
## planos de alturas um pouco diferentes, uma parede de luz (art/vfx/light_wall.tres) sobe da borda
## e pontos de luz (art/vfx/rune_mote.tres) se soltam dos anéis e sobem. Raios
## (art/vfx/arc_bolt.tres) saltam de um círculo para o de cima. Tudo medido na escala do nó: um
## círculo de tamanho 1 tem raio 1. set_charge(0 a 1) desenha os círculos um depois do outro, de
## baixo para cima, no ritmo de ChargeCircles, e acende os raios entre os que já fecharam; cheia, a
## pilha continua girando e estalando pelo tempo que for. flare() é o disparo: tudo fica branco e
## apaga.

## Cada círculo: x altura, y tamanho, z sentido do giro. Os primeiros rentes ao chão em volta do
## alvo, os do meio alternando largos e estreitos, o do céu (SKY_CIRCLE), o maior, e a coroa que
## fecha por cima dele. Medida para a câmera de trás do ombro olhando reto para um alvo a ~60 m: o
## do céu cabe inteiro no terço de cima da tela e ocupa ~40% da largura dela.
const LAYOUT: PackedVector3Array = [
	Vector3(0.0, 0.8, 1.0),
	Vector3(0.12, 0.5, -1.0),
	Vector3(0.26, 0.3, 1.0),
	Vector3(0.4, 0.62, -1.0),
	Vector3(0.54, 0.36, 1.0),
	Vector3(0.68, 0.78, -1.0),
	Vector3(0.82, 0.46, 1.0),
	Vector3(1.0, 1.25, -1.0),
	Vector3(1.12, 0.86, 1.0),
	Vector3(1.24, 0.52, -1.0),
	Vector3(1.34, 0.7, 1.0),
	Vector3(1.44, 0.34, -1.0),
]
## O círculo do céu acende cada vez mais com a carga (beacon no shader): tem de ler de longe contra
## o céu já tingido de magenta (SpellGrade).
const SKY_CIRCLE: int = 7
const GROUND_LIFT: float = 0.004
## Altura de cada camada sobre o círculo (runas, figura, selo), em raios: o relevo.
const LAYER_LIFTS: PackedFloat32Array = [0.0, 0.018, 0.036]
## Parede de luz da borda: altura e raio, em raios do círculo.
const WALL_HEIGHT: float = 0.12
const WALL_RADIUS: float = 0.94
## Pontos de luz por círculo, soltos do anel das runas.
const MOTES_PER_CIRCLE: int = 70
const MOTE_RING: float = 0.86
const MOTE_COLOR: Color = Color(1.0, 0.1, 0.22)
const BOLTS_PER_GAP: int = 2
## Largura do quad do raio e quanto para dentro da borda do círculo menor ele nasce.
const BOLT_WIDTH: float = 0.5
const BOLT_RIM_SHARE: float = 0.82
const FLARE_SECONDS: float = 0.1
## O círculo clareia quando fecha, até SEAL_FLARE do clarão do disparo, e volta em SEAL_SECONDS; no
## que trava a mira (ChargeCircles.AIM_CIRCLES) e no último os de baixo clareiam junto.
const SEAL_FLARE: float = 0.7
const SEAL_SECONDS: float = 0.6
const FADE_SECONDS: float = 1.1
const WALL_MATERIAL: Material = preload("res://art/vfx/light_wall.tres")
const MOTE_MATERIAL: Material = preload("res://art/vfx/rune_mote.tres")
const BOLT_MATERIAL: Material = preload("res://art/vfx/arc_bolt.tres")

var _circles: Array[Node3D] = []
var _layers: Array[MeshInstance3D] = []
var _walls: Array[MeshInstance3D] = []
var _motes: Array[GPUParticles3D] = []
var _bolts: Array[MeshInstance3D] = []


func _ready() -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	var wall: CylinderMesh = CylinderMesh.new()
	var quad: QuadMesh = QuadMesh.new()
	var mote: QuadMesh = QuadMesh.new()
	var mote_process: ParticleProcessMaterial = _mote_process()

	wall.material = WALL_MATERIAL
	wall.top_radius = WALL_RADIUS
	wall.bottom_radius = WALL_RADIUS
	wall.height = 1.0
	wall.cap_top = false
	wall.cap_bottom = false
	wall.radial_segments = 96
	wall.rings = 1
	quad.material = BOLT_MATERIAL
	mote.material = MOTE_MATERIAL
	mote.size = Vector2.ONE * 0.012

	for index in LAYOUT.size():
		_add_circle(index, plane, wall)
		_add_motes(_circles[index], mote, mote_process)

	for gap in LAYOUT.size() - 1:
		_add_bolts(quad, gap)

	set_charge(0.0)


## 0 a 1: quanto da pilha já está desenhado e quanto os raios estalam.
func set_charge(ratio: float) -> void:
	var seconds: float = ratio * ChargeCircles.FULL_SECONDS

	for layer in _layers:
		var circle: int = layer.get_meta(&"circle")

		layer.set_instance_shader_parameter(&"progress", ChargeCircles.drawn_share(seconds, circle))
		layer.set_instance_shader_parameter(&"charge", ratio)
		layer.set_instance_shader_parameter(&"beacon", beacon_for(ratio, circle))
		layer.set_instance_shader_parameter(&"flare", seal_flare(seconds, circle))

	for index in _walls.size():
		var drawn: float = ChargeCircles.drawn_share(seconds, index)

		_circles[index].visible = drawn > 0.0
		_walls[index].set_instance_shader_parameter(&"charge", drawn)
		_motes[index].emitting = drawn > 0.3

	# O raio do vão estala com o desenho do círculo de cima.
	for index in _bolts.size():
		@warning_ignore("integer_division")
		var above: int = index / BOLTS_PER_GAP + 1

		_bolts[index].set_instance_shader_parameter(
			&"charge", ChargeCircles.drawn_share(seconds, above)
		)


## Quanto o círculo index acende a mais com a pilha em ratio: só o do céu, devagar no começo e
## forte no fim da carga.
static func beacon_for(ratio: float, index: int) -> float:
	var share: float = clampf(ratio, 0.0, 1.0)

	return share * share if index == SKY_CIRCLE else 0.0


## Quanto o círculo index ainda está claro de ter fechado, depois de seconds de carga.
static func seal_flare(seconds: float, index: int) -> float:
	var flashes_at: int = index

	for together: int in [ChargeCircles.AIM_CIRCLES - 1, ChargeCircles.COUNT - 1]:
		if index < together and seconds >= ChargeCircles.closes_at(together):
			flashes_at = together

	return _fading_flare(seconds - ChargeCircles.closes_at(flashes_at))


static func _fading_flare(since: float) -> float:
	return SEAL_FLARE * clampf(1.0 - since / SEAL_SECONDS, 0.0, 1.0) if since >= 0.0 else 0.0


## 1 aceso, 0 apagado (carga cancelada).
func set_fade(fade: float) -> void:
	for layer in _layers:
		layer.set_instance_shader_parameter(&"fade", fade)

	for wall in _walls:
		wall.set_instance_shader_parameter(&"fade", fade)

	for motes in _motes:
		motes.emitting = motes.emitting and fade > 0.99

	for bolt in _bolts:
		bolt.visible = fade > 0.5


## Disparo: os círculos clareiam num piscar e apagam devagar em volta do pilar de fogo, crescendo um
## pouco; a pilha some no fim.
func flare() -> void:
	var tween: Tween = create_tween().set_parallel(true)

	for bolt in _bolts:
		bolt.visible = false

	for motes in _motes:
		motes.emitting = false

	for layer in _layers:
		tween.tween_method(_set_flare.bind(layer), 0.0, 1.0, FLARE_SECONDS)

	for circle in _circles:
		(
			tween
			. tween_property(circle, "scale", circle.scale * 1.15, FADE_SECONDS)
			. set_trans(Tween.TRANS_CUBIC)
			. set_ease(Tween.EASE_OUT)
		)

	tween.tween_method(set_fade, 1.0, 0.0, FADE_SECONDS).set_delay(FLARE_SECONDS)
	tween.chain().tween_callback(hide)


func _add_circle(index: int, plane: PlaneMesh, wall_mesh: CylinderMesh) -> void:
	var circle: Node3D = Node3D.new()
	var placement: Vector3 = LAYOUT[index]
	var wall: MeshInstance3D = MeshInstance3D.new()

	circle.position.y = maxf(placement.x, GROUND_LIFT)
	circle.scale = Vector3.ONE * placement.y
	add_child(circle)
	_circles.append(circle)

	for layer_index in LAYER_LIFTS.size():
		_layers.append(_add_layer(circle, plane, index, layer_index))

	wall.mesh = wall_mesh
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.scale = Vector3(1.0, WALL_HEIGHT, 1.0)
	wall.position.y = WALL_HEIGHT * 0.5
	circle.add_child(wall)
	wall.set_instance_shader_parameter(
		&"wall_color", MagicCircles.COLORS[MagicCircles.EXPLOSION[index]]
	)
	_walls.append(wall)


func _add_layer(circle: Node3D, plane: PlaneMesh, index: int, layer_index: int) -> MeshInstance3D:
	var layer: MeshInstance3D = MeshInstance3D.new()

	layer.mesh = plane
	layer.material_override = MagicCircles.material_of(MagicCircles.EXPLOSION[index])
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.position.y = LAYER_LIFTS[layer_index]
	layer.set_meta(&"circle", index)
	circle.add_child(layer)
	layer.set_instance_shader_parameter(&"layer", float(layer_index))
	layer.set_instance_shader_parameter(&"phase", index * 0.37)
	layer.set_instance_shader_parameter(&"direction", LAYOUT[index].z)

	return layer


func _add_motes(circle: Node3D, mote: QuadMesh, process: ParticleProcessMaterial) -> void:
	var motes: GPUParticles3D = GPUParticles3D.new()

	motes.amount = MOTES_PER_CIRCLE
	motes.lifetime = 2.4
	motes.emitting = false
	motes.local_coords = true
	motes.process_material = process
	motes.draw_pass_1 = mote
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.visibility_aabb = AABB(Vector3(-1.2, -0.2, -1.2), Vector3(2.4, 1.0, 2.4))
	circle.add_child(motes)
	_motes.append(motes)


## Pontos de luz nascem no anel das runas e sobem devagar, acendendo e apagando.
func _mote_process() -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var fade: Gradient = Gradient.new()
	var ramp: GradientTexture1D = GradientTexture1D.new()

	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	fade.colors = PackedColorArray(
		[Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)]
	)
	ramp.gradient = fade
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = MOTE_RING + 0.06
	process.emission_ring_inner_radius = MOTE_RING - 0.06
	process.emission_ring_height = 0.0
	process.direction = Vector3.UP
	process.spread = 12.0
	process.initial_velocity_min = 0.03
	process.initial_velocity_max = 0.12
	process.gravity = Vector3(0.0, 0.025, 0.0)
	process.scale_min = 0.6
	process.scale_max = 1.6
	process.color = MOTE_COLOR
	process.color_ramp = ramp

	return process


## Raios de um círculo para o de cima, espalhados em volta, dentro da borda do menor.
func _add_bolts(quad: QuadMesh, gap: int) -> void:
	var below: Vector3 = LAYOUT[gap]
	var above: Vector3 = LAYOUT[gap + 1]
	var reach: float = minf(below.y, above.y) * BOLT_RIM_SHARE

	for slot in BOLTS_PER_GAP:
		var bolt: MeshInstance3D = MeshInstance3D.new()
		var angle: float = TAU * (slot + gap * 0.41) / BOLTS_PER_GAP

		bolt.mesh = quad
		# The shader sweeps a 1x1 quad around UP. Local X has scale BOLT_WIDTH, Z has scale 1.
		bolt.custom_aabb = AABB(Vector3(-0.5, -0.5, -BOLT_WIDTH * 0.5), Vector3(1, 1, BOLT_WIDTH))
		bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.position = Vector3(cos(angle) * reach, (below.x + above.x) * 0.5, sin(angle) * reach)
		bolt.scale = Vector3(BOLT_WIDTH, above.x - below.x, 1.0)
		add_child(bolt)
		bolt.set_instance_shader_parameter(&"seed", gap * 3.1 + slot * 1.7)
		_bolts.append(bolt)


func _set_flare(value: float, layer: MeshInstance3D) -> void:
	layer.set_instance_shader_parameter(&"flare", value)
