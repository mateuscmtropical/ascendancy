class_name BrinebellModel
extends Node3D
## O corpo da Brinebell, a medusa do templo afundado (tools_src/build_brinebell.py): o sino que
## pulsa, a lanterna de quatro lóbulos, quatro braços de babado e oito tentáculos de ferrão. Uma
## pele só com ossos, sem AnimationPlayer: cada elo das correntes persegue uma direção no mundo e
## atrasa mais quanto mais longe do sino, e o golpe só diz para onde elas querem ir. A luz sobe no
## aviso. Montado no _init para o corpo do bicho já achar a malha (o clarão de quem apanha).

const MODEL: PackedScene = preload("res://art/creatures/brinebell/brinebell.glb")
const GLOW: String = "M_BrineGlow"
## A altura da boca do sino em guarda, no bote e caída.
const HOVER: float = 1.25
const LOW: float = 0.95
const FALLEN: float = 0.12
## A barra e o cristal ficam em cima disto.
const TOP: float = 1.95
const STINGS: int = 8
const STING_LINKS: int = 4
const ARMS: int = 4
const ARM_LINKS: int = 2
## Pulsos por segundo: parada, nadando e no aviso.
const BEATS: Vector3 = Vector3(0.55, 1.1, 2.4)
## O que o pulso faz ao sino: a boca fecha, o alto estica.
const SQUEEZE: float = 0.2
const STRETCH: float = 0.12
const SHINE: Vector2 = Vector2(1.0, 6.0)
const SHINES_BEFORE: float = 0.5
const LIGHT_COLOR: Color = Color(0.35, 0.95, 0.85)
const LIGHT_RANGE: float = 5.0
const LIGHT_SEEN: float = 32.0
## O clarão do choque e quanto ele dura.
const FLASH: float = 9.0
const FLASH_SECONDS: float = 0.3
const SHOCK_REACH: float = 3.1
## Rapidez do primeiro elo e o que cada elo seguinte perde.
const SWIFT: float = 9.0
const LAG: float = 0.55
## Mais longe que isto da câmera, as correntes ficam como estão.
const DETAIL: float = 38.0
const LEAN: float = 0.35

var _creature: Creature
var _body: Node3D = Node3D.new()
var _bones: Skeleton3D
var _light: OmniLight3D = OmniLight3D.new()
var _shine: StandardMaterial3D
var _phase: float = 0.0
var _seconds: float = 0.0
var _high: float = HOVER
var _lean: float = 0.0
var _last_spot: Vector3
var _last_move: StringName = &""
var _last_done: int = 0
var _flash: float = 0.0
var _dead: float = 0.0
## Por corrente: os ossos, a direção do raiz para fora e para onde cada elo aponta no mundo.
var _chains: Array[Dictionary] = []


func _init() -> void:
	var source: Node3D = MODEL.instantiate()

	add_child(_body)
	_body.position.y = HOVER
	_body.add_child(source)
	TowerRoc.paint(source)
	_bones = source.find_children("*", "Skeleton3D", true, false)[0]

	for index in STINGS:
		_chains.append(_chain("sting%d_" % index, STING_LINKS))

	for index in ARMS:
		_chains.append(_chain("arm%d_" % index, ARM_LINKS))

	_light.light_color = LIGHT_COLOR
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_SEEN
	_light.position = Vector3(0.0, 0.1, 0.5)
	_body.add_child(_light)
	_wear_shine()


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	_seconds = randf() * 10.0
	_phase = randf()
	_last_spot = global_position
	pose(0.0)


func _process(delta: float) -> void:
	pose(delta)


## O corpo deste instante, delta segundos depois do último.
func pose(delta: float) -> void:
	var speed: float = global_position.distance_to(_last_spot) / maxf(delta, 0.001)
	var alarm: float = _alarm()
	var beats: float = lerpf(BEATS.x, BEATS.y, clampf(speed / 4.0, 0.0, 1.0))

	_last_spot = global_position
	_seconds += delta
	_flash = move_toward(_flash, 0.0, delta / FLASH_SECONDS)

	if _creature != null and _creature.vitals.is_dead():
		_dead = move_toward(_dead, 1.0, delta * 2.2)

	_phase = fmod(_phase + delta * lerpf(beats, BEATS.z, alarm) * (1.0 - _dead), 1.0)
	_watch_the_shock()
	_float(delta, speed)
	_squeeze(alarm)
	_shine.emission_energy_multiplier = (
		(lerpf(SHINE.x, SHINE.y, alarm) + FLASH * _flash) * (1.0 - 0.85 * _dead)
	)
	_light.light_energy = (lerpf(0.8, 2.8, alarm) + FLASH * _flash) * (1.0 - _dead)

	if _is_near():
		_hang(delta, alarm)


## Quanto do aviso já acendeu (0 a 1): sobe até o acerto e apaga nele.
func _alarm() -> float:
	var artist: CreatureArtist = _artist()

	if artist == null or not artist.is_striking():
		return 0.0

	return clampf(1.0 - artist.seconds_to_strike() / SHINES_BEFORE, 0.0, 1.0)


## Há quanto tempo o último acerto do golpe de agora caiu; INF antes do primeiro.
func _since() -> float:
	var artist: CreatureArtist = _artist()

	if artist == null or not artist.is_busy() or artist._done == 0:
		return INF

	return artist._clock - artist._strikes()[artist._done - 1].x


## O anel no chão quando o choque começa a juntar, e os raios quando ele sai.
func _watch_the_shock() -> void:
	var move: StringName = _move_name()
	var done: int = _artist()._done if move != &"" else 0

	if move == &"shock" and _creature.is_inside_tree():
		var reach: float = SHOCK_REACH * _creature.size

		if _last_move != &"shock":
			WarnRing.lay(
				_creature.get_parent(),
				_creature.global_position,
				reach,
				_artist().seconds_to_strike()
			)
		elif done > _last_done:
			_flash = 1.0
			SparkFan.burst(
				_creature.get_parent(), _creature.global_position, _high * _creature.size, reach
			)

	_last_move = move
	_last_done = done


## A altura e a inclinação: boia ao pulso, deita-se no jato, cai de lado quando apanha.
func _float(delta: float, speed: float) -> void:
	var high: float = HOVER + 0.09 * sin(_seconds * 1.6) + 0.1 * _pulse()
	var lean: float = LEAN * clampf(speed / 4.0, 0.0, 1.0)
	var swift: float = 5.0

	match _move_name():
		&"ram":
			swift = 13.0
			lean = 1.25 if _artist().seconds_to_strike() < 0.32 else -0.4
			high = LOW if lean > 0.0 else HOVER + 0.15
		&"plunge":
			swift = 12.0
			high = LOW * 0.75 if _since() < 0.5 else HOVER
			lean = 0.0
		&"spit":
			lean = -0.45 * _alarm()
		&"lash":
			lean = 0.3 if _since() < 0.2 else -0.3
		&"shock":
			high = LOW if _artist().is_striking() else HOVER + 0.1
		&"ebb":
			lean = -0.7

	if _creature != null and _creature._stun > 0.0:
		high = LOW
		lean = sin(_seconds * 14.0) * 0.35

	if _dead > 0.0:
		high = lerpf(high, FALLEN, _dead * _dead)
		lean = 0.25 * _dead

	_high = lerpf(_high, high, minf(delta * swift, 1.0))
	_lean = lerpf(_lean, lean, minf(delta * swift, 1.0))
	_body.position.y = _high
	_body.rotation = Vector3(_lean, 0.0, sin(_seconds * 1.1) * 0.07 * (1.0 - _dead))


## O pulso de agora (0 aberta, 1 fechada): fecha depressa, abre devagar.
func _pulse() -> float:
	return smoothstep(0.0, 0.28, _phase) * (1.0 - smoothstep(0.34, 1.0, _phase))


func _squeeze(alarm: float) -> void:
	var shut: float = _pulse()
	var high: float = 1.0
	var lip: float

	match _move_name():
		&"shock":
			# Aperta tudo o que pode e estoura aberta.
			shut = lerpf(shut, 1.8, alarm) if _artist().is_striking() else -1.0
		&"spit":
			shut = lerpf(shut, 1.3, alarm)
		&"plunge":
			shut = 1.0 if _artist().is_striking() else -1.2

	shut = lerpf(shut, -0.9, _dead)
	high = (1.0 + STRETCH * shut) * lerpf(1.0, 0.5, _dead)
	lip = 1.0 - SQUEEZE * shut
	_bones.set_bone_pose_scale(
		_bones.find_bone("bell"), Vector3(1.0 - 0.06 * shut, high, 1.0 - 0.06 * shut)
	)
	_bones.set_bone_pose_scale(_bones.find_bone("lip"), Vector3(lip, high, lip))

	for index in STINGS:
		var root: int = _chains[index]["bones"][0]

		_bones.set_bone_pose_position(
			root, _bones.get_bone_rest(root).origin * Vector3(lip, 1.0, lip)
		)


## Leva cada elo para onde ele quer apontar, com atraso.
func _hang(delta: float, alarm: float) -> void:
	var facing: Basis = _body.global_basis.orthonormalized()
	var back: Basis = facing.inverse()

	for index in _chains.size():
		var chain: Dictionary = _chains[index]
		var bones: PackedInt32Array = chain["bones"]
		var ways: PackedVector3Array = chain["ways"]
		var above: Basis = chain["base"]

		for link in bones.size():
			var wish: Vector3 = _wish(index, chain["out"], link, alarm)
			var pull: float = 1.0 - exp(-delta * SWIFT * _haste() / (1.0 + LAG * link))
			var way: Vector3 = ways[link].lerp(facing * wish.normalized(), pull)
			var now: Basis

			way = way.normalized() if way.length() > 0.01 else facing * Vector3.DOWN
			ways[link] = way
			now = Basis(_turn_from_down(back * way)) * (chain["rest"][link] as Basis)
			_bones.set_bone_pose_rotation(
				bones[link], (above.inverse() * now).get_rotation_quaternion()
			)
			above = now

		chain["ways"] = ways


## Para onde este elo quer apontar, no corpo dela (+Z é a frente).
func _wish(index: int, out: Vector3, link: int, alarm: float) -> Vector3:
	var is_arm: bool = index >= STINGS
	var tip: float = float(link + 1) / STING_LINKS
	var sway: Vector3 = Vector3(
		sin(_seconds * 1.7 + index * 1.3 - link * 0.9),
		0.0,
		cos(_seconds * 1.4 + index * 2.1 - link * 0.8)
	)
	var hanging: Vector3 = (
		Vector3.DOWN + out * (0.16 - 0.3 * _pulse() * tip) + sway * (0.1 + 0.16 * tip)
	)

	if _dead > 0.0:
		return hanging.lerp(out + Vector3.UP * 0.06 + sway * 0.25, _dead)

	if _creature != null and _creature._stun > 0.0:
		return hanging + sway * 0.8

	return _wish_in_blow(hanging, out, tip, is_arm, alarm)


## A direção do golpe; quem não entra nele segue pendendo (hanging).
func _wish_in_blow(
	hanging: Vector3, out: Vector3, tip: float, is_arm: bool, alarm: float
) -> Vector3:
	var since: float = _since()
	var wish: Vector3 = hanging

	match _move_name():
		&"lash" when is_arm or out.z > -0.5:
			# Sobem e viram para trás, como um braço que arma, e descem todos à frente.
			wish = hanging.lerp(out * 0.9 + Vector3.UP * (1.1 - tip) + Vector3.FORWARD * tip, alarm)

			if since < 0.24:
				wish = Vector3.BACK * 1.2 + out * 0.35 + Vector3.DOWN * 0.12
		&"whorl" when not is_arm:
			wish = out * 1.3 + Vector3.DOWN * 0.18
		&"shock":
			wish = hanging.lerp(Vector3.DOWN * 0.8 - out * 1.1 * tip, alarm)

			if since < 0.4:
				wish = out + Vector3.UP * 0.25 * tip
		&"plunge":
			if since < 0.5:
				wish = out + Vector3.DOWN * 0.2
			elif _artist().seconds_to_strike() < 0.4:
				wish = Vector3.UP * 0.8 + out
		&"ram":
			wish = Vector3.DOWN
		&"spit" when is_arm:
			wish = Vector3.BACK * 1.1 + Vector3.DOWN * (1.0 - alarm)

	return wish


## No golpe as correntes correm; em guarda, boiam.
func _haste() -> float:
	return 2.6 if _move_name() != &"" else 0.8


func _is_near() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null

	return camera == null or camera.global_position.distance_to(global_position) < DETAIL


func _artist() -> CreatureArtist:
	return _creature._artist if _creature != null else null


func _move_name() -> StringName:
	return _artist().current() if _artist() != null else &""


func _chain(tag: String, links: int) -> Dictionary:
	var bones: PackedInt32Array = []
	var ways: PackedVector3Array = []
	var rest: Array[Basis] = []
	var root: Vector3

	for link in links:
		bones.append(_bones.find_bone(tag + str(link)))
		ways.append(Vector3.DOWN)
		rest.append(_bones.get_bone_global_rest(bones[link]).basis.orthonormalized())

	root = _bones.get_bone_global_rest(bones[0]).origin

	return {
		"bones": bones,
		"ways": ways,
		"rest": rest,
		"base": _bones.get_bone_global_rest(_bones.find_bone("core")).basis.orthonormalized(),
		"out": Vector3(root.x, 0.0, root.z).normalized(),
	}


static func _turn_from_down(way: Vector3) -> Quaternion:
	if way.y > 0.999:
		return Quaternion(Vector3.RIGHT, PI)

	return Quaternion(Vector3.DOWN, way)


## Cada uma acende por si: o brilho dela é só dela.
func _wear_shine() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var look: StandardMaterial3D = mesh.mesh.surface_get_material(surface)

			if look.resource_name == GLOW:
				_shine = look.duplicate()
				mesh.set_surface_override_material(surface, _shine)
