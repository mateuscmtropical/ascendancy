class_name WaveRing
extends MeshInstance3D
## Uma onda redonda que corre pelo chão a partir de um baque na água: pega quem está no caminho
## dela com os pés no chão, uma vez só. Passa-se por ela rolando para dentro ou pulando. Vai
## enfraquecendo até sumir. Números do Claude.

const SHADER: Shader = preload("res://art/shaders/bog_wave.gdshader")
const FLAMES: Shader = preload("res://features/floor/knight_wave.gdshader")
const SPEED: float = 9.0
const START_RADIUS: float = 1.6
const REACH: float = 11.0
const HEIGHT: float = 1.0
## Meia largura em que ela pega, e até que altura dos pés.
const BITE: float = 0.55
const CLEARED_HEIGHT: float = 0.55
const ENERGY: float = 17.0
const SIDES: int = 72
## O corte da onda: [quanto do raio, altura].
const PROFILE: Array[Vector2] = [
	Vector2(0.86, 0.0),
	Vector2(0.95, 0.55),
	Vector2(1.0, 1.0),
	Vector2(1.02, 0.5),
	Vector2(1.03, 0.0)
]
## And of a wave of fire: a wall.
const WALL: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(1.02, 1.0)]
const FIRE_LOUD: float = 280.0
const FIRE_PITCH: Vector2 = Vector2(0.88, 0.74)

static var _crest: ArrayMesh
static var _wall: ArrayMesh
static var _flames: ShaderMaterial

var author: Creature
var prey: Node3D

var _radius: float = START_RADIUS
var _has_hit: bool = false
var _pace: float = SPEED


static func spread(world: Node, spot: Vector3, boss: Creature, hero: Node3D) -> WaveRing:
	var wave: WaveRing = WaveRing.new()

	if _crest == null:
		_crest = _make_crest(PROFILE)

	wave.mesh = _crest
	wave.author = boss
	wave.prey = hero
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.top_level = true
	wave.position = spot
	world.add_child(wave)
	wave._grow(0.0)

	return wave


## Só a vista: a água que corre para o meio, de fora para dentro, sem ferir (o puxão do guardião).
static func draw_in(world: Node, spot: Vector3) -> void:
	var wave: WaveRing = spread(world, spot, null, null)

	wave._pace = -SPEED
	wave._radius = REACH
	wave._grow(0.0)


## A cor dela fora da água: a poeira que um baque levanta. Preto, a da água.
func tint(color: Color) -> void:
	set_instance_shader_parameter(&"dust", color)


## No water nor dust: a wall of the fire of the great sword of the forsworn knight.
func burn(is_raging: bool) -> void:
	_set_alight(self)
	set_instance_shader_parameter(KnightPower.HUE, float(is_raging))

	if is_inside_tree():
		Destruction.play_sound_at(KnightPyre.SOUND, global_position, FIRE_LOUD, self).pitch_scale = (
			FIRE_PITCH.y if is_raging else FIRE_PITCH.x
		)


## A wall of fire that only stands there, for who draws it before its time (KnightStorm.warm).
static func sample() -> MeshInstance3D:
	var ring: MeshInstance3D = MeshInstance3D.new()

	_set_alight(ring)

	return ring


static func _set_alight(ring: MeshInstance3D) -> void:
	if _flames == null:
		_flames = KnightPower.painted(FLAMES)
		_wall = _make_crest(WALL)

	ring.mesh = _wall
	ring.material_override = _flames


func _physics_process(delta: float) -> void:
	_grow(delta)

	if _radius >= REACH or _radius < START_RADIUS:
		queue_free()
	elif not _has_hit and is_instance_valid(prey):
		_try_hit()


func _grow(delta: float) -> void:
	var left: float

	_radius += _pace * delta
	left = 1.0 - inverse_lerp(START_RADIUS, REACH, _radius)

	if _pace < 0.0:
		left = 0.45 * sin(PI * left)

	scale = Vector3(_radius, HEIGHT * (0.35 + 0.65 * left), _radius)
	set_instance_shader_parameter(&"fade", smoothstep(0.0, 0.25, left))


func _try_hit() -> void:
	var offset: Vector3 = prey.global_position - global_position
	var flat: Vector3 = offset * Vector3(1, 0, 1)

	if absf(flat.length() - _radius) > BITE or offset.y > CLEARED_HEIGHT:
		return

	if PlayerCombat.is_fallen(prey):
		return

	_has_hit = true
	Destruction.strike(
		Impact.new(
			prey.global_position + Vector3.UP * BossStrike.STRIKE_HEIGHT,
			flat.normalized(),
			BossStrike.HIT_RADIUS,
			ENERGY
		),
		author if is_instance_valid(author) else self
	)


static func _make_crest(profile: Array[Vector2]) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = SHADER
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(look)

	for side in SIDES + 1:
		var angle: float = TAU * side / SIDES

		for point in profile:
			tool.set_uv(Vector2(side / float(SIDES), point.y))
			tool.add_vertex(Vector3(cos(angle) * point.x, point.y, sin(angle) * point.x))

	for side in SIDES:
		for row in profile.size() - 1:
			var corner: int = side * profile.size() + row

			for step: int in [0, profile.size(), 1, 1, profile.size(), profile.size() + 1]:
				tool.add_index(corner + step)

	tool.generate_normals()

	return tool.commit()
