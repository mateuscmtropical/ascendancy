class_name ThresherModel
extends BanditModel
## Corpo do espantalho (Creature.Species.THRESHER): palha e estopa no esqueleto do herói, com uma
## foice de mão amarrada em cada pulso (tools_src/build_thresher.py). Espera de braços abertos na
## cruz, de olhos apagados e fora da trava de mira. Andando, mexe aos trancos, STEPS quadros por
## segundo, como boneco filmado quadro a quadro; olhado (ThresherTactics), congela no meio do passo.

const MOVES: AnimationLibrary = preload("res://art/animations/ual2.glb")
const REST_CLIP: StringName = &"Rest"
const STEPS: float = 9.0
const EYES_MATERIAL: String = "M_ThresherEyes"
const EYES_GLOW: float = 7.0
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

	_since_step += delta

	if _since_step < 1.0 / STEPS:
		return

	# Clipe acabado: avançar não muda a pose e custa caro (CharacterModel._process).
	if _moves() and _animation_player.is_playing():
		_animation_player.advance(_since_step)

	_since_step = 0.0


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
