class_name HurledBlade
extends Node3D
## O cutelo que o rei goblin atira: roda deitado até um pouco além de onde o herói estava e volta à
## mão dele, abrindo uma curva para cada lado. Fere uma vez na ida e uma na volta; passa-se por ele
## rolando ou saindo do risco. Enquanto voa, a mão do rei fica vazia. Números do Claude.

const BEYOND: float = 3.0
const FARTHEST: float = 14.0
## Quanto o caminho abre para o lado, em parte da distância: pouco, senão a curva passa por fora de
## quem ficou parado onde ele mirou.
const BOW: float = 0.1
const TURNS_PER_SECOND: float = 3.2
const HEIGHT: float = 1.0
## A que distância do meio da lâmina ela pega, e até que altura dos pés.
const BITE: float = 1.35
const CLEARED_HEIGHT: float = 1.5
const WHOOSH: AudioStream = preload("res://art/audio/swing_kick.tres")
const WHOOSH_EVERY: float = 0.24

var author: Boss
## Ida, volta, dano.
var out_seconds: float = 0.75
var back_seconds: float = 0.75
var energy: float = 40.0

var _spinner: Node3D = Node3D.new()
var _piece: MeshInstance3D
var _sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _from: Vector3
var _far: Vector3
var _clock: float = 0.0
var _heard: float = -INF
var _has_cut: Array[bool] = [false, false]


## A peça do corpo do chefe que é a arma dele ("hand_R__cleaver"); null se já está no ar.
static func piece_of(boss: Boss) -> MeshInstance3D:
	var found: Array[Node] = boss.find_children("*__cleaver", "MeshInstance3D", true, false)

	return found[0] as MeshInstance3D if not found.is_empty() and found[0].visible else null


static func hurl(world: Node, boss: Boss, target: Vector3, hurls: Vector4) -> HurledBlade:
	var piece: MeshInstance3D = piece_of(boss)
	var blade: HurledBlade
	var way: Vector3

	if piece == null:
		return null

	blade = HurledBlade.new()
	blade.author = boss
	blade.out_seconds = hurls.y
	blade.back_seconds = hurls.z
	blade.energy = hurls.w
	blade._piece = piece
	blade.top_level = true
	blade._from = boss.global_position + Vector3.UP * HEIGHT
	way = (target - boss.global_position) * Vector3(1, 0, 1)
	blade._far = blade._from + way.normalized() * minf(way.length() + BEYOND, FARTHEST)
	blade.position = blade._from
	world.add_child(blade)

	return blade


func _ready() -> void:
	var copy: MeshInstance3D = MeshInstance3D.new()
	var middle: Vector3 = _piece.mesh.get_aabb().get_center()

	copy.mesh = _piece.mesh
	copy.scale = _piece.global_basis.get_scale()
	copy.position = -middle * copy.scale
	add_child(_spinner)
	_spinner.add_child(copy)
	_piece.visible = false
	_sound.stream = WHOOSH
	_sound.bus = Destruction.SOUND_BUS
	_sound.unit_size = 9.0
	_sound.pitch_scale = 0.6
	add_child(_sound)


func _exit_tree() -> void:
	if is_instance_valid(_piece):
		_piece.visible = true


func _physics_process(delta: float) -> void:
	var is_back: bool = _clock >= out_seconds

	_clock += delta

	if not is_instance_valid(author) or _clock >= out_seconds + back_seconds:
		queue_free()

		return

	global_position = _spot()
	_spinner.rotation = Vector3(0.12, _clock * TAU * TURNS_PER_SECOND, 0.0)

	if _clock - _heard >= WHOOSH_EVERY:
		_heard = _clock
		_sound.play()

	if not _has_cut[int(is_back)]:
		_try_cut(int(is_back))


## Freia ao chegar longe, acelera ao voltar; vai por um lado e volta pelo outro.
func _spot() -> Vector3:
	var hand: Vector3 = author.global_position + Vector3.UP * HEIGHT
	var is_back: bool = _clock >= out_seconds
	var home: Vector3 = hand if is_back else _from
	var share: float = _clock / out_seconds
	var side: Vector3 = (_far - _from).cross(Vector3.UP) * BOW

	if is_back:
		share = 1.0 - pow((_clock - out_seconds) / back_seconds, 1.7)
		side = -side
	else:
		share = 1.0 - pow(1.0 - share, 1.7)

	return home.lerp(_far, share) + side * sin(share * PI)


func _try_cut(leg: int) -> void:
	var hero: Node3D = author.prey
	var offset: Vector3

	if not is_instance_valid(hero) or PlayerCombat.is_fallen(hero):
		return

	offset = hero.global_position - global_position

	if Vector2(offset.x, offset.z).length() > BITE or offset.y + HEIGHT > CLEARED_HEIGHT:
		return

	_has_cut[leg] = true
	Destruction.strike(
		Impact.new(
			hero.global_position + Vector3.UP * BossStrike.STRIKE_HEIGHT,
			(offset * Vector3(1, 0, 1)).normalized(),
			BossStrike.HIT_RADIUS,
			energy
		),
		author
	)
