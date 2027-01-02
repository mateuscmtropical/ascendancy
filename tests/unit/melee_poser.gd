class_name MeleePoser
extends Node3D
## Corpo de teste que posa um clipe da espada num instante e mede mãos e lâmina. Os testes dos
## clipes (pegada, duas mãos, transições) usam o mesmo, em vez de cada um montar o seu.

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
const GREAT_LIBRARY: AnimationLibrary = preload("res://art/animations/greatsword.glb")
const GREAT_FLOW_LIBRARY: AnimationLibrary = preload("res://art/animations/great_flow.glb")
const GREAT_STEPS_LIBRARY: AnimationLibrary = preload("res://art/animations/great_steps.glb")
const LINKS_LIBRARY: AnimationLibrary = preload("res://art/animations/sword_links.glb")
const DASH_LIBRARY: AnimationLibrary = preload("res://art/animations/hero_dash.glb")
const FINISH_LIBRARY: AnimationLibrary = preload("res://art/animations/sword_finish.glb")
const FLOW_LIBRARY: AnimationLibrary = preload("res://art/animations/sword_flow.glb")
const LEAP_LIBRARY: AnimationLibrary = preload("res://art/animations/leap_chop.glb")
const MOVES_LIBRARY: AnimationLibrary = preload("res://art/animations/hero_moves.glb")
const TWIN_LIBRARY: AnimationLibrary = preload("res://art/animations/twin.glb")
const TWIN_FLOW_LIBRARY: AnimationLibrary = preload("res://art/animations/twin_flow.glb")
const TWIN_SOLO_LIBRARY: AnimationLibrary = preload("res://art/animations/twin_solo.glb")
const UAL1_LIBRARY: AnimationLibrary = preload("res://art/animations/ual1.glb")
const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const SAMPLE_SECONDS: float = 1.0 / 60.0
const FOREARM_BONE: StringName = &"lowerarm_r"
## Body of the hero for the blade: from bone to bone, and how thick (m).
const PARTS: Array[Array] = [
	[&"Head", &"Head", 0.1],
	[&"spine_01", &"neck_01", 0.14],
	[&"thigh_l", &"calf_l", 0.075],
	[&"thigh_r", &"calf_r", 0.075],
	[&"calf_l", &"foot_l", 0.055],
	[&"calf_r", &"foot_r", 0.055],
	[&"lowerarm_l", &"hand_l", 0.045],
]
const BLADE_POINTS: int = 14

## The fist whose blade is measured.
var hand: StringName = WeaponHands.MAIN_BONE

var _skeleton: Skeleton3D
var _player: AnimationPlayer = AnimationPlayer.new()


func _init() -> void:
	var body: Node3D = CHARACTER_SCENE.instantiate()

	body.name = &"Body"
	add_child(body)
	add_child(_player)
	_player.root_node = NodePath("../Body")
	_player.add_animation_library(&"melee", MELEE_LIBRARY)
	_player.add_animation_library(&"great", GREAT_LIBRARY)
	_player.add_animation_library(&"great_flow", GREAT_FLOW_LIBRARY)
	_player.add_animation_library(&"great_steps", GREAT_STEPS_LIBRARY)
	_player.add_animation_library(&"links", LINKS_LIBRARY)
	_player.add_animation_library(&"dash", DASH_LIBRARY)
	_player.add_animation_library(&"finish", FINISH_LIBRARY)
	_player.add_animation_library(&"flow", FLOW_LIBRARY)
	_player.add_animation_library(&"leap_chop", LEAP_LIBRARY)
	_player.add_animation_library(&"moves", MOVES_LIBRARY)
	_player.add_animation_library(&"twin", TWIN_LIBRARY)
	_player.add_animation_library(&"twin_flow", TWIN_FLOW_LIBRARY)
	_player.add_animation_library(&"twin_solo", TWIN_SOLO_LIBRARY)
	_player.add_animation_library(&"ual1", UAL1_LIBRARY)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]


## What the black knight does with the great sword, his storm too, as "knight/low_reap".
func learn_from_the_knight() -> void:
	var blows: AnimationLibrary = AnimationLibrary.new()

	for source: AnimationLibrary in [KnightModel.GREAT_SWORD, KnightModel.STORM, KnightModel.WALTZ]:
		for clip in source.get_animation_list():
			blows.add_animation(clip, source.get_animation(clip))

	_player.add_animation_library(&"knight", blows)


## The clip out of its own library ("links/Low_Sweep"), for who reads its tracks.
static func animation_of(clip: StringName) -> Animation:
	var libraries: Dictionary[String, AnimationLibrary] = {
		"leap_chop": LEAP_LIBRARY,
		"links": LINKS_LIBRARY,
		"twin_flow": TWIN_FLOW_LIBRARY,
		"twin_solo": TWIN_SOLO_LIBRARY,
	}

	return libraries.get(clip.get_slice("/", 0), MELEE_LIBRARY).get_animation(
		clip.get_slice("/", 1)
	)


func has_clip(clip: StringName) -> bool:
	return _player.has_animation(clip)


func length_of(clip: StringName) -> float:
	return _player.get_animation(clip).length


## Os instantes do clipe, de SAMPLE_SECONDS em SAMPLE_SECONDS, do começo ao fim.
func moments_of(clip: StringName) -> Array[float]:
	var moments: Array[float] = []
	var samples: int = int(length_of(clip) / SAMPLE_SECONDS)

	for sample in samples + 1:
		moments.append(sample * SAMPLE_SECONDS)

	return moments


func pose(clip: StringName, seconds: float) -> void:
	_player.play(clip)
	_player.seek(seconds, true)


func bone_origin(bone: StringName) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin


func bone_basis(bone: StringName) -> Basis:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).basis.orthonormalized()


## Para onde a lâmina aponta: sai do osso da mão pela pegada (WeaponHands.MAIN_GRIP_BASIS).
func blade_direction() -> Vector3:
	return (bone_basis(hand) * WeaponHands.MAIN_GRIP_BASIS * Vector3.UP).normalized()


## Para onde o fio da arma aponta: o lado dos nós dos dedos, onde fica a cabeça do machado (+X
## do modelo da arma).
func edge_direction() -> Vector3:
	return (bone_basis(hand) * WeaponHands.MAIN_GRIP_BASIS * Vector3.RIGHT).normalized()


## Um ponto da lâmina, a `distance` metros da pegada.
func blade_point(distance: float) -> Vector3:
	var is_main: bool = hand == WeaponHands.MAIN_BONE
	var offset: Vector3 = WeaponHands.MAIN_GRIP_OFFSET if is_main else WeaponHands.OFF_GRIP_OFFSET

	return bone_origin(hand) + bone_basis(hand) * offset + blade_direction() * distance


## Quanto a lâmina vai ao longo do antebraço: 1 seguindo o braço para fora, -1 dobrada de volta
## para o cotovelo (espada de cabeça para baixo na mão), 0 em esquadro.
func blade_along_forearm() -> float:
	var forearm: Vector3 = bone_origin(WeaponHands.MAIN_BONE) - bone_origin(FOREARM_BONE)

	return blade_direction().dot(forearm.normalized())


## How far (m) a blade that long is from the outside of that part (of PARTS); below 0, inside.
func blade_from(part: Array, length: float) -> float:
	var one: Vector3 = bone_origin(part[0])
	var two: Vector3 = bone_origin(part[1])
	var nearest: float = INF

	if part[0] == part[1]:
		two = one + bone_basis(part[0]) * Vector3(0.0, 0.17, 0.02)
		one += bone_basis(part[0]) * Vector3(0.0, 0.03, 0.03)

	for index in BLADE_POINTS:
		var at: Vector3 = blade_point(length * lerpf(0.12, 1.0, index / (BLADE_POINTS - 1.0)))
		var on: Vector3 = Geometry3D.get_closest_point_to_segment(at, one, two)

		nearest = minf(nearest, at.distance_to(on))

	return nearest - part[2]
