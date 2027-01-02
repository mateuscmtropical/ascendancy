class_name BogGlob
extends Node3D
## Uma bola de lodo que o Mire cospe, ou o naco que o slime grande arranca da barriga e joga
## (fling). Voa em arco e se espalha. Só os bichos comuns avisam onde vai cair. Números do Claude.

const RADIUS: float = 1.9
const ENERGY: float = 28.0
const HEIGHT: float = 4.2
const SPLASH: AudioStream = preload("res://art/audio/creatures/creature_slime_strike.tres")

## O naco do slime grande: menor, mais baixo, da cor dele.
const LUMP_RADIUS: float = 1.35
const LUMP_HEIGHT: float = 2.2
const LUMP_SIZE: float = 0.34
const LUMP_COLOR: Color = Color(0.16, 0.6, 0.14, 0.92)

static var _lumps: Dictionary[Color, SphereMesh] = {}

var author: Creature
var radius: float = RADIUS
var energy: float = ENERGY
var height: float = HEIGHT

var _glob: MeshInstance3D = MeshInstance3D.new()
var _from: Vector3
var _to: Vector3
var _seconds: float = 1.0
var _clock: float = 0.0


static func spit(
	world: Node, mesh: Mesh, from: Vector3, to: Vector3, seconds: float, boss: Creature
) -> void:
	BogGlob.new()._fly(world, mesh, from, to, seconds, boss)


## O naco que o slime grande joga, ou a bolha da Brinebell; blow: segundos no ar e força.
static func fling(
	thrower: Creature, from: Vector3, to: Vector3, blow: Vector2, color: Color = LUMP_COLOR
) -> void:
	var glob: BogGlob = BogGlob.new()

	glob.radius = LUMP_RADIUS
	glob.energy = blow.y
	glob.height = LUMP_HEIGHT
	glob._fly(thrower.get_parent(), lump(color), from, to, blow.x, thrower)


## O naco desta cor, um para todos.
static func lump(color: Color) -> SphereMesh:
	if not _lumps.has(color):
		_lumps[color] = _lump_of(color)

	return _lumps[color]


static func _lump_of(color: Color) -> SphereMesh:
	var made: SphereMesh = SphereMesh.new()
	var slime: StandardMaterial3D = StandardMaterial3D.new()

	slime.albedo_color = color
	slime.roughness = 0.1
	slime.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	slime.rim_enabled = true
	slime.rim_tint = 0.6
	made.radius = LUMP_SIZE
	made.height = LUMP_SIZE * 1.7
	made.radial_segments = 14
	made.rings = 8
	made.material = slime

	return made


func _physics_process(delta: float) -> void:
	var share: float

	_clock += delta
	share = minf(_clock / _seconds, 1.0)
	global_position = _from.lerp(_to, share) + Vector3.UP * sin(share * PI) * height
	_glob.scale = Vector3.ONE * (1.0 + 0.16 * sin(_clock * 19.0))
	_glob.rotation = Vector3(_clock * 4.0, _clock * 2.0, 0.0)

	if share >= 1.0:
		_burst()


func _burst() -> void:
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	var hero: PlayerCombat = ShotContact.hero_in(get_tree())
	var blow: Impact = Impact.new(global_position + Vector3.UP * 0.9, Vector3.UP, radius, energy)
	var thrower: Node3D = author if is_instance_valid(author) else self

	set_physics_process(false)
	_glob.visible = false
	FallDust.burst(get_parent(), global_position, 0.9)
	GlobSplash.burst(get_parent(), global_position, _slime(), radius)
	SlimeSplat.scatter(get_parent(), global_position, _slime(), radius)

	if hero != null:
		ShotContact.strike(hero, blow, thrower, _side_of(hero), _slime(), ShotBloom.Kind.WET)
	else:
		Destruction.strike(blow, thrower)

	if is_instance_valid(author):
		author._feud.burst(global_position, radius, energy)

	sound.stream = SPLASH
	sound.bus = Destruction.SOUND_BUS
	sound.volume_db = 2.0
	sound.pitch_scale = 0.7
	sound.finished.connect(queue_free)
	add_child(sound)
	sound.play()


## A cor do que se espalha: a da bola.
func _slime() -> Color:
	var look: StandardMaterial3D = null

	if _glob.mesh != null and _glob.mesh.get_surface_count() > 0:
		look = _glob.mesh.surface_get_material(0) as StandardMaterial3D

	return Color(look.albedo_color, 1.0) if look != null else Color(LUMP_COLOR, 1.0)


## Onde o lodo pega no corpo: o lado dele virado para o estouro.
func _side_of(hero: PlayerCombat) -> Vector3:
	var chest: Vector3 = hero.player.global_position + Vector3.UP * PlayerCombat.CHEST_HEIGHT

	return chest.move_toward(global_position + Vector3.UP, PlayerCombat.BODY_RADIUS)


func _fly(
	world: Node, mesh: Mesh, from: Vector3, to: Vector3, seconds: float, thrower: Creature
) -> void:
	author = thrower
	_glob.mesh = mesh
	add_child(_glob)
	_from = from
	_to = to
	_seconds = seconds
	top_level = true
	position = from
	world.add_child(self)

	if not thrower is Boss:
		WarnRing.lay(world, to, radius, seconds)
