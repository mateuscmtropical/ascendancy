class_name BossFog
extends Node3D
## A névoa que fecha a sala do chefe durante a luta: uma cortina em cada vão dela (BossRoom.doors),
## com o brilho no pé e os fiapos de luz que sobem, como as portas de névoa dos Souls. O resto da
## sala são as paredes dela, sem nada desenhado (dono, 28/12: a luta era num círculo de névoa no
## meio da sala). Em campo aberto, sem paredes, o anel de antes. Só desenho: quem segura o herói é
## o BossFight.

const SHADER: Shader = preload("res://features/floor/boss_fog.gdshader")
const HEIGHT: float = 5.0
## Enterrada um pouco, para o chão torto não mostrar fresta.
const SINK: float = 0.8
const FADE_SECONDS: float = 1.0
const SIDES: int = 64
## Quanto o meio da cortina avança para dentro da sala, como pano ao vento (m), e em quantas tiras.
const BOW: float = 0.7
const STRIPS: int = 16
## Perto disto (m) a névoa some na frente da lente: a do anel cedo, para não tapar a luta.
const RING_NEAR: Vector2 = Vector2(1.0, 7.0)
const DOOR_NEAR: Vector2 = Vector2(0.4, 1.6)
const MOTE_COLOR: Color = Color(1.0, 0.84, 0.5)
const MOTES: int = 34
const MOTE_SECONDS: float = 2.6
const MOTE_METRES: float = 0.09
const WHOOSH_SOUND: AudioStream = preload("res://art/audio/gust.tres")
const WHOOSH_LOUDNESS: float = 120.0

static var _wisps: NoiseTexture2D

var _tint: Color = Color.WHITE
var _materials: Array[ShaderMaterial] = []
var _motes: Array[CPUParticles3D] = []
var _tween: Tween


func _init(room: BossRoom = null) -> void:
	top_level = true
	visible = false

	if room == null:
		return

	_tint = room.mist

	if room.is_open:
		_add_ring(room.middle, room.reach(Vector2.RIGHT))

	for door in room.doors:
		_add_curtain(door, room.center())


func close_in() -> void:
	visible = true
	_fade(0.0, 1.0)
	if is_inside_tree():
		Destruction.play_sound_at(WHOOSH_SOUND, global_position, WHOOSH_LOUDNESS, self).pitch_scale = (
			0.65
		)


func lift() -> void:
	if not visible:
		return

	_fade(1.0, 0.0)
	if is_inside_tree():
		Destruction.play_sound_at(WHOOSH_SOUND, global_position, WHOOSH_LOUDNESS, self).pitch_scale = (
			0.95
		)
	_tween.tween_callback(hide)


func _add_ring(middle: Vector3, radius: float) -> void:
	var wall: CylinderMesh = CylinderMesh.new()

	wall.top_radius = radius
	wall.bottom_radius = radius
	wall.height = HEIGHT
	wall.radial_segments = SIDES
	wall.rings = 1
	wall.cap_top = false
	wall.cap_bottom = false
	_hang(
		wall,
		middle + Vector3.UP * (HEIGHT * 0.5 - SINK),
		roundf(TAU * radius / HEIGHT),
		RING_NEAR,
		0.0
	)


## A cortina de um vão: um pano curvo para dentro, e a luz miúda que sobe dele.
func _add_curtain(door: BossRoom.Doorway, inside: Vector2) -> void:
	var span: float = door.from.distance_to(door.to)
	var tall: float = door.height + SINK
	var half_way: Vector2 = (door.from + door.to) * 0.5
	var motes: CPUParticles3D = ShotBloom.motes(MOTE_COLOR, MOTES, MOTE_SECONDS, MOTE_METRES)

	_hang(
		_cloth(door, inside, half_way, tall),
		Vector3(half_way.x, door.foot - SINK, half_way.y),
		span / HEIGHT,
		DOOR_NEAR,
		1.0
	)
	motes.position = Vector3(half_way.x, door.foot + 0.4, half_way.y)
	motes.rotation.y = -(door.to - door.from).angle()
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(span * 0.32, 0.5, 0.35)
	motes.direction = Vector3.UP
	motes.spread = 18.0
	motes.gravity = Vector3.ZERO
	motes.initial_velocity_min = 0.4
	motes.initial_velocity_max = 1.5
	motes.one_shot = false
	motes.explosiveness = 0.0
	motes.emitting = false
	_motes.append(motes)
	add_child(motes)


func _cloth(door: BossRoom.Doorway, inside: Vector2, half_way: Vector2, tall: float) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var way: Vector2 = door.inward(inside)

	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	for strip in STRIPS + 1:
		var share: float = float(strip) / STRIPS
		var foot: Vector2 = door.from.lerp(door.to, share) - half_way + way * BOW * sin(share * PI)

		for up: float in [1.0, 0.0]:
			tool.set_uv(Vector2(share, 1.0 - up))
			tool.add_vertex(Vector3(foot.x, up * tall, foot.y))

	return tool.commit()


func _hang(cloth: Mesh, where: Vector3, around: float, near: Vector2, is_door: float) -> void:
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = SHADER
	material.set_shader_parameter(&"wisps", _wisps_texture())
	material.set_shader_parameter(&"around", around)
	material.set_shader_parameter(&"near", near)
	material.set_shader_parameter(&"door", is_door)
	material.set_shader_parameter(&"tint", _tint)
	material.set_shader_parameter(&"strength", 0.0)
	_materials.append(material)
	sheet.mesh = cloth
	sheet.position = where
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.material_override = material
	add_child(sheet)


func _fade(from: float, to: float) -> void:
	if _tween != null:
		_tween.kill()

	for motes in _motes:
		motes.emitting = to > 0.0

	_tween = create_tween()
	_tween.tween_method(_set_strength, from, to, FADE_SECONDS)


func _set_strength(strength: float) -> void:
	for material in _materials:
		material.set_shader_parameter(&"strength", strength)


static func _wisps_texture() -> NoiseTexture2D:
	var noise: FastNoiseLite = FastNoiseLite.new()

	if _wisps != null:
		return _wisps

	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	_wisps = NoiseTexture2D.new()
	_wisps.width = 256
	_wisps.height = 256
	_wisps.seamless = true
	_wisps.noise = noise

	return _wisps
