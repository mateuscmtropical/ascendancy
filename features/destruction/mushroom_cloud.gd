class_name MushroomCloud
extends Node3D
## Cogumelo da explosão lendária. Um pilar de fogo (art/shaders/fire_pillar.gdshader) rasga o céu
## num piscar e apaga; um domo de fogo incha no chão, sobe e se achata no chapéu, o tronco cresce
## atrás dele e a saia de poeira corre rente ao chão para fora. O volume vem de novelos de fumaça
## (puff_mesh, puff_colors) no chapéu e no tronco e de poeira (dust_mesh) na saia; por dentro, uma
## malha que ferve (art/shaders/mushroom_cloud.gdshader) segura o fogo e tapa os vãos. O fogo
## esfria em fumaça escura, a nuvem fica no ar um tempo e se desfaz. play(raio, ritmo) mede tudo
## pelo raio da bola de fogo; no fim se esconde (quem o contém o apaga).

## Topo do caminho do chapéu e tamanho final do miolo dele, em raios da bola de fogo.
const RISE_HEIGHT: float = 3.4
const CAP_WIDTH: float = 0.7
const CAP_HEIGHT: float = 0.38
const DOME_HEIGHT: float = 0.85
## Raio do miolo do tronco, em raios.
const STEM_WIDTH: float = 0.13
const STEM_TOP: float = 0.6
## Pilar de fogo: raio e altura em raios; acende, segura e apaga (segundos no ritmo 1).
const PILLAR_WIDTH: float = 0.2
const PILLAR_HEIGHT: float = 4.2
const PILLAR_RISE_SECONDS: float = 0.15
const PILLAR_HOLD_SECONDS: float = 0.9
const PILLAR_FADE_SECONDS: float = 1.0
## Novelos: quantos, tamanho em raios, por quanto tempo nascem (fração da subida).
const CAP_PUFFS: int = 150
const STEM_PUFFS: int = 90
const SKIRT_PUFFS: int = 80
const PUFF_SIZE: Vector2 = Vector2(0.5, 0.95)
const PUFF_LIFETIME: float = 9.0
const EMIT_SHARE: float = 0.75
## Tempos no ritmo 1.
const DOME_SECONDS: float = 0.22
const RISE_SECONDS: float = 6.0
const COOL_SECONDS: float = 4.5
const LINGER_SECONDS: float = 5.0
const DISSOLVE_SECONDS: float = 4.0
const CLOUD_SHADER: Shader = preload("res://art/shaders/mushroom_cloud.gdshader")
const PILLAR_SHADER: Shader = preload("res://art/shaders/fire_pillar.gdshader")

## Quad de fumaça (shader art/shaders/smoke.gdshader), quad de poeira, as cores da fumaça pela
## idade (quente no começo) e o ruído das línguas do pilar.
@export var puff_mesh: Mesh
@export var dust_mesh: Mesh
@export var puff_colors: Texture2D
@export var noise_texture: Texture2D

var _cap: MeshInstance3D
var _stem: MeshInstance3D
var _pillar: MeshInstance3D
var _cap_anchor: Node3D = Node3D.new()
var _cap_puffs: GPUParticles3D
var _stem_puffs: GPUParticles3D
var _skirt_puffs: GPUParticles3D
var _radius: float = 1.0
var _stem_share: float = 0.0


func _ready() -> void:
	var cloud: ShaderMaterial = ShaderMaterial.new()
	var pillar: ShaderMaterial = ShaderMaterial.new()

	cloud.shader = CLOUD_SHADER
	pillar.shader = PILLAR_SHADER
	pillar.set_shader_parameter(&"noise_texture", noise_texture)
	_cap = _add_part(_sphere(cloud), 1.0)
	_stem = _add_part(_tube(cloud, STEM_TOP, 24), 2.0)
	_pillar = _add_part(_tube(pillar, 1.0, 1), 3.0)
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cap_anchor)
	_cap_puffs = _add_puffs(_cap_anchor, puff_mesh, CAP_PUFFS, true)
	_stem_puffs = _add_puffs(self, puff_mesh, STEM_PUFFS, false)
	_skirt_puffs = _add_puffs(self, dust_mesh, SKIRT_PUFFS, false)
	hide()


func _process(_delta: float) -> void:
	var top: float = maxf(_cap.position.y - _cap.scale.y * 0.4, 0.01)
	var width: float = maxf(_radius * _stem_share, 0.01)

	_stem.position.y = top * 0.5
	_stem.scale = Vector3(width, top, width)
	_cap_anchor.position = _cap.position


## Solta o cogumelo para uma bola de fogo de radius metros; pace > 1 deixa tudo mais lento.
func play(radius: float, pace: float) -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var rise: float = RISE_SECONDS * pace
	var dome: float = DOME_SECONDS * pace

	_radius = radius
	show()
	_cap.scale = Vector3.ONE * radius * 0.2
	_shoot_pillar(tween, pace)
	_swell_dome(tween, dome)
	_rise_cap(tween, dome, rise)
	(
		tween
		. tween_property(self, "_stem_share", STEM_WIDTH, rise * 0.4)
		. set_delay(dome)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)
	_release_puffs(rise, pace)
	tween.tween_callback(_stop_puffs).set_delay(rise * EMIT_SHARE)
	_cool(tween, pace)
	_dissolve(tween, rise + LINGER_SECONDS * pace, DISSOLVE_SECONDS * pace)


## Quanto tempo o cogumelo dura no ritmo pace, do clarão até sumir.
static func lifetime_for(pace: float) -> float:
	return (RISE_SECONDS + LINGER_SECONDS + DISSOLVE_SECONDS) * pace


func _shoot_pillar(tween: Tween, pace: float) -> void:
	var height: float = _radius * PILLAR_HEIGHT
	var width: float = _radius * PILLAR_WIDTH
	var rise: float = PILLAR_RISE_SECONDS * pace

	_pillar.scale = Vector3(width, 0.01, width)
	_pillar.position.y = 0.0
	(
		tween
		. tween_property(_pillar, "scale", Vector3(width, height, width), rise)
		. set_trans(Tween.TRANS_EXPO)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_property(_pillar, "position:y", height * 0.5, rise)
	(
		tween
		. tween_method(_set_part.bind(_pillar, &"strength"), 1.0, 0.0, PILLAR_FADE_SECONDS * pace)
		. set_delay(rise + PILLAR_HOLD_SECONDS * pace)
	)


func _swell_dome(tween: Tween, dome: float) -> void:
	(
		tween
		. tween_property(_cap, "scale", Vector3(_radius, _radius * DOME_HEIGHT, _radius), dome)
		. set_trans(Tween.TRANS_EXPO)
		. set_ease(Tween.EASE_OUT)
	)


func _rise_cap(tween: Tween, dome: float, rise: float) -> void:
	var cap_size: Vector3 = Vector3(CAP_WIDTH, CAP_HEIGHT, CAP_WIDTH) * _radius

	(
		tween
		. tween_property(_cap, "position:y", _radius * RISE_HEIGHT, rise)
		. set_delay(dome)
		. set_trans(Tween.TRANS_QUART)
		. set_ease(Tween.EASE_OUT)
	)
	(
		tween
		. tween_property(_cap, "scale", cap_size, rise)
		. set_delay(dome)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)


## Cada leva de novelos ganha seu processo medido pelo raio: o chapéu rola em anel em volta do
## miolo, o tronco sobe atrás do chapéu, a saia corre rente ao chão para fora e para.
func _release_puffs(rise: float, pace: float) -> void:
	var climb: float = _radius * RISE_HEIGHT / rise
	var skirt: ParticleProcessMaterial = _puff_process(
		_radius * 0.5, Vector3(1.0, 0.08, 0.0), 180.0, Vector2(1.2, 2.0) * _radius, 0.3
	)

	skirt.flatness = 1.0
	_skirt_puffs.process_material = skirt
	_skirt_puffs.one_shot = true
	_cap_puffs.process_material = _puff_process(
		_radius * 0.85, Vector3.UP, 80.0, Vector2(0.05, 0.25) * _radius, 0.6
	)
	_stem_puffs.process_material = _puff_process(
		_radius * STEM_WIDTH * 1.5, Vector3.UP, 8.0, Vector2(0.9, 1.3) * climb, 0.1
	)

	for puffs in [_cap_puffs, _stem_puffs, _skirt_puffs]:
		puffs.lifetime = PUFF_LIFETIME * pace
		puffs.restart()


func _stop_puffs() -> void:
	_cap_puffs.emitting = false
	_stem_puffs.emitting = false


func _puff_process(
	ring: float, direction: Vector3, spread: float, speed: Vector2, damping: float
) -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = ring
	process.emission_ring_inner_radius = ring * 0.4
	process.emission_ring_height = _radius * 0.2
	process.direction = direction
	process.spread = spread
	process.initial_velocity_min = speed.x
	process.initial_velocity_max = speed.y
	process.damping_min = speed.y * damping * 0.6
	process.damping_max = speed.y * damping
	process.gravity = Vector3.ZERO
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.scale_min = _radius * PUFF_SIZE.x
	process.scale_max = _radius * PUFF_SIZE.y
	process.color_ramp = puff_colors

	return process


func _cool(tween: Tween, pace: float) -> void:
	var seconds: float = COOL_SECONDS * pace

	tween.tween_method(_set_part.bind(_cap, &"heat"), 1.0, 0.0, seconds)
	tween.tween_method(_set_part.bind(_stem, &"heat"), 0.7, 0.0, seconds * 0.7)


func _dissolve(tween: Tween, start: float, seconds: float) -> void:
	for part in [_cap, _stem]:
		tween.tween_method(_set_part.bind(part, &"dissolve"), 0.0, 1.0, seconds).set_delay(start)

	tween.chain().tween_callback(hide)


func _add_part(mesh: Mesh, seed: float) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()

	part.mesh = mesh
	add_child(part)
	part.set_instance_shader_parameter(&"seed", seed * 13.7)

	return part


func _add_puffs(holder: Node3D, mesh: Mesh, amount: int, follows: bool) -> GPUParticles3D:
	var puffs: GPUParticles3D = GPUParticles3D.new()

	puffs.amount = amount
	puffs.emitting = false
	puffs.local_coords = follows
	puffs.draw_pass_1 = mesh
	puffs.process_material = ParticleProcessMaterial.new()
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.visibility_aabb = AABB(Vector3(-200, -20, -200), Vector3(400, 220, 400))
	holder.add_child(puffs)

	return puffs


func _sphere(material: Material) -> SphereMesh:
	var sphere: SphereMesh = SphereMesh.new()

	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 96
	sphere.rings = 48
	sphere.material = material

	return sphere


## Tubo de altura 1 e raio de baixo 1 (a escala do nó dá o tamanho), sem tampas.
func _tube(material: Material, top_share: float, rings: int) -> CylinderMesh:
	var tube: CylinderMesh = CylinderMesh.new()

	tube.bottom_radius = 1.0
	tube.top_radius = top_share
	tube.height = 1.0
	tube.radial_segments = 64
	tube.rings = rings
	tube.cap_top = false
	tube.cap_bottom = false
	tube.material = material

	return tube


func _set_part(value: float, part: MeshInstance3D, parameter: StringName) -> void:
	part.set_instance_shader_parameter(parameter, value)
