class_name ThresherModel
extends BanditModel
## Corpo do espantalho (Creature.Species.THRESHER): palha e estopa no esqueleto do herói, com uma
## foice de mão amarrada em cada pulso (tools_src/build_thresher.py). Espera de braços abertos na
## cruz, de olhos apagados e fora da trava de mira. Andando, mexe aos trancos, STEPS quadros por
## segundo, como boneco filmado quadro a quadro; olhado (ThresherTactics), congela no meio do passo.

const MOVES: AnimationLibrary = preload("res://art/animations/ual2.glb")
const REST_CLIP: StringName = &"Rest"
const STEPS: float = 9.0
## No golpe os quadros vêm mais juntos: a nove por segundo a foice pulava o acerto.
const STRIKE_STEPS: float = 30.0
const EYES_MATERIAL: String = "M_ThresherEyes"
const EYES_GLOW: float = 7.0
## O fio de cada foice (meio e ponta), à esquerda, com o corpo em repouso: a malha é uma só, e o
## risco do golpe (BlowRibbons) procura as marcas das armas do herói.
const SICKLE: Array[Vector3] = [Vector3(1.11, 1.27, 0.01), Vector3(0.926, 1.068, 0.087)]
const STRAW_CLIPS: Dictionary[StringName, StringName] = {
	&"Idle": &"ual2/Zombie_Idle",
	&"Walk": &"ual2/Zombie_Walk_Fwd",
	&"Run": &"melee/Run_Armed_Free",
	&"Attack": &"ual2/Zombie_Scratch",
	&"Attack_Heavy": &"melee/Heavy_Smash_Free",
	&"Hit": &"melee/Hit_Free",
	&"Death": &"ual1/Death01",
	&"Death_B": &"melee/Death",
}

static var _lit_eyes: StandardMaterial3D

var _creature: Creature
var _last_clip: StringName
var _since_step: float = 0.0
var _is_awake: bool = false
var _eyes: Array[Array] = []


func _init() -> void:
	main_weapon = ""
	off_weapon = ""
	clip_sources = STRAW_CLIPS.duplicate()


func _ready() -> void:
	_creature = CreatureShape.creature_above(self)
	super()
	_animation_player.get_animation_library(&"").add_animation(
		REST_CLIP, LIBRARIES[&"ual1"].get_animation(&"A_TPose")
	)
	_animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_mark_sickles()
	_find_eyes()
	_lie_in_wait()


func _process(delta: float) -> void:
	if _creature == null:
		return

	if not _creature.vitals.is_dead() and _is_roused() != _is_awake:
		if _is_awake:
			_lie_in_wait()
		else:
			_wake()

	# O último tranco da caminhada não pertence à primeira foice. Sem
	# descartar o saldo aqui, ela podia começar até 110 ms à frente.
	var frozen := not _moves() or not _animation_player.is_playing()
	var quantum := 1.0 / STEPS
	if not frozen and _is_striking():
		quantum = _strike_step(_creature._artist)
	var elapsed := _take_time(_animation_player.current_animation, frozen, delta, quantum)
	if elapsed > 0.0:
		_animation_player.advance(elapsed)


## No próprio quadro do contato o artista já aponta para a próxima foice.
## Manter a amostragem até a saída evita congelar um quadro antes do alvo.
static func _strike_step(artist: CreatureArtist) -> float:
	if artist.seconds_to_strike() <= 0.14:
		return 0.0
	if artist._done > 0 and artist._clock - artist._strikes()[artist._done - 1].x < 0.06:
		return 0.0
	return 1.0 / STRIKE_STEPS


func _take_time(clip: StringName, frozen: bool, delta: float, quantum: float) -> float:
	if clip != _last_clip or frozen:
		_last_clip = clip
		_since_step = 0.0
		if frozen:
			return 0.0
	_since_step += delta
	if _since_step < quantum:
		return 0.0
	var elapsed := _since_step if quantum == 0.0 else floorf(_since_step / quantum) * quantum
	_since_step -= elapsed
	return elapsed


func is_awake() -> bool:
	return _is_awake


func _is_roused() -> bool:
	return _creature.mood() != Creature.Mood.WANDER


## Morto, cai; lutando, mexe; senão, só sem ninguém olhando.
func _moves() -> bool:
	var tactics: ThresherTactics = _creature.tactics as ThresherTactics

	if _creature.vitals.is_dead() or not _is_awake:
		return _creature.vitals.is_dead()

	return tactics == null or tactics.is_fighting() or not tactics.is_watched


func _is_striking() -> bool:
	return _is_awake and _creature._artist != null and _creature._artist.is_busy()


func _mark_sickles() -> void:
	var skeleton: Skeleton3D = _body.find_children("*", "Skeleton3D", true, false)[0]

	for side: String in ["l", "r"]:
		var hand: BoneAttachment3D = BoneAttachment3D.new()
		var rest: Transform3D

		hand.bone_name = "hand_%s" % side
		skeleton.add_child(hand)
		rest = skeleton.get_bone_global_rest(skeleton.find_bone(hand.bone_name))

		for index in SICKLE.size():
			var mark: Node3D = Node3D.new()

			mark.name = [WeaponHands.BLADE_BASE_MARKER, WeaponHands.BLADE_TIP_MARKER][index]
			mark.position = rest.affine_inverse() * (SICKLE[index] * _side_of(side))
			hand.add_child(mark)


static func _side_of(side: String) -> Vector3:
	return Vector3.ONE if side == "l" else Vector3(-1.0, 1.0, 1.0)


func _wake() -> void:
	_is_awake = true
	_animation_player.play(&"Idle", 0.3)
	_show_eyes(true)
	_creature._body.add_to_group(TargetLock.GROUP)


func _lie_in_wait() -> void:
	_is_awake = false
	_animation_player.play(REST_CLIP)
	_animation_player.advance(0.0)
	_show_eyes(false)

	if _creature != null:
		_creature._body.remove_from_group(TargetLock.GROUP)


func _find_eyes() -> void:
	for mesh: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null or mesh.mesh == null:
			continue

		for surface in mesh.mesh.get_surface_count():
			_prepare(mesh, surface)


func _prepare(mesh: MeshInstance3D, surface: int) -> void:
	var look: StandardMaterial3D = mesh.mesh.surface_get_material(surface) as StandardMaterial3D

	if look == null:
		return

	look.vertex_color_use_as_albedo = true

	if look.resource_name != EYES_MATERIAL:
		return

	look.emission_enabled = false
	_eyes.append([mesh, surface])

	if _lit_eyes == null:
		_lit_eyes = look.duplicate()
		_lit_eyes.emission_enabled = true
		_lit_eyes.emission = look.albedo_color
		_lit_eyes.emission_energy_multiplier = EYES_GLOW


func _show_eyes(is_lit: bool) -> void:
	for eye in _eyes:
		(eye[0] as MeshInstance3D).set_surface_override_material(
			eye[1], _lit_eyes if is_lit else null
		)
