class_name StormBolts
extends Node3D
## Raios do temporal: um tronco em zigue-zague da nuvem ao chão e galhos que saem dele, acesos por
## um instante com uma ou duas piscadas (art/shaders/storm_bolt.gdshader). A malha de cada raio é
## feita na hora, e só VARIANTS ficam guardadas e se repetem giradas, para não criar malha no meio
## da luta.

const CLOUD_HEIGHT: float = 420.0
const REACH: Vector2 = Vector2(170.0, 850.0)
## O raio cai sobretudo à frente da câmera (abertura em radianos): atrás dela só se vê o clarão.
const FRONT_SPREAD: float = 0.7
const FRONT_CHANCE: float = 0.8
const VARIANTS: int = 5
const JOINTS: int = 110
const SWAY: float = 4.2
const BRANCHES: int = 8
const BRANCH_JOINTS: int = 26
const TRUNK_WIDTH: float = 5.5
const BRANCH_WIDTH: float = 2.4
const SECONDS: float = 0.6
const MATERIAL: ShaderMaterial = preload("res://art/materials/storm_bolt.tres")
const SEED: int = 31

var _meshes: Array[ArrayMesh] = []
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_random.seed = SEED

	for variant in VARIANTS:
		_meshes.append(_bolt_mesh())


## Onde cai um raio ao longe, em volta de viewer olhando para heading (radianos), na altura dele.
func far_spot(viewer: Vector3, heading: float) -> Vector3:
	var turn: float = _random.randf_range(-PI, PI)
	var distance: float = sqrt(_random.randf()) * (REACH.y - REACH.x) + REACH.x

	if _random.randf() < FRONT_CHANCE:
		turn = heading + _random.randf_range(-FRONT_SPREAD, FRONT_SPREAD)

	return viewer + Vector3(sin(turn), 0.0, cos(turn)) * distance


## Acende um raio da nuvem até foot.
func strike(foot: Vector3) -> void:
	var bolt: MeshInstance3D = bolt_of(_random.randi() % VARIANTS)

	add_child(bolt)
	bolt.global_position = foot
	bolt.rotation.y = _random.randf_range(-PI, PI)
	_flicker(bolt)


## Um raio parado, fora da cena.
func bolt_of(variant: int) -> MeshInstance3D:
	var bolt: MeshInstance3D = MeshInstance3D.new()

	bolt.mesh = _meshes[variant]
	bolt.material_override = MATERIAL
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return bolt


## Acende, pisca e apaga; o nó some no fim.
func _flicker(bolt: MeshInstance3D) -> void:
	var tween: Tween = bolt.create_tween()

	tween.tween_method(_light.bind(bolt), 1.0, 0.15, SECONDS * 0.25)
	tween.tween_method(_light.bind(bolt), 0.9, 0.0, SECONDS * 0.75)
	tween.tween_callback(bolt.queue_free)


func _light(strength: float, bolt: MeshInstance3D) -> void:
	bolt.set_instance_shader_parameter(&"strength", strength)


func _bolt_mesh() -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	var trunk: PackedVector3Array = _zigzag(
		Vector3.UP * CLOUD_HEIGHT, Vector3.DOWN * CLOUD_HEIGHT, JOINTS, SWAY
	)

	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_ribbon(surface, trunk, TRUNK_WIDTH)

	for branch in BRANCHES:
		var start: Vector3 = trunk[_random.randi_range(JOINTS / 6, JOINTS * 3 / 4)]
		var away: Vector3 = Vector3(
			_random.randf_range(-1.0, 1.0),
			_random.randf_range(-1.2, -0.5),
			_random.randf_range(-1.0, 1.0)
		)
		var length: float = _random.randf_range(0.15, 0.35) * CLOUD_HEIGHT

		_add_ribbon(
			surface,
			_zigzag(start, away.normalized() * length, BRANCH_JOINTS, SWAY * 0.7),
			BRANCH_WIDTH
		)

	return surface.commit()


## Pontos de start até start + span num passeio ao acaso preso nas duas pontas: treme de perto e
## serpenteia de longe. sway é o tamanho de cada passo para o lado.
func _zigzag(start: Vector3, span: Vector3, joints: int, sway: float) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	var drift: Vector3 = Vector3.ZERO

	for joint in joints:
		points.append(start + span * joint / (joints - 1) + drift)
		drift += Vector3(_random.randf_range(-sway, sway), 0.0, _random.randf_range(-sway, sway))

	drift = points[-1] - (start + span)

	for joint in joints:
		points[joint] -= drift * joint / (joints - 1)

	return points


## Faixa ao longo dos pontos: o shader a abre para a câmera pela tangente (NORMAL) e pelo lado
## (UV.x), afinando até a ponta (UV.y).
func _add_ribbon(surface: SurfaceTool, points: PackedVector3Array, width: float) -> void:
	var last: int = points.size() - 1

	for corner in last * 6:
		var joint: int = corner / 6 + [0, 1, 1, 0, 1, 0][corner % 6]
		var side: float = [0.0, 0.0, 1.0, 0.0, 1.0, 1.0][corner % 6]
		var tangent: Vector3 = points[mini(joint + 1, last)] - points[maxi(joint - 1, 0)]

		surface.set_normal(tangent.normalized())
		surface.set_uv(Vector2(side, float(joint) / last))
		surface.set_uv2(Vector2(width, 0.0))
		surface.add_vertex(points[joint])
