class_name ArtModel
extends Node3D
## O que os corpos sem animação gravada têm em comum (Gloamwing, Brinebell, Delvemaw, Hoarskull,
## Murkcap): leem o relógio do golpe (CreatureArtist), acendem antes do acerto e param de se mexer
## longe da câmera. Cada corpo diz como se move em pose.

## Mais longe que isto da câmera, o corpo fica como está.
const DETAIL: float = 40.0
const LIGHT_SEEN: float = 32.0
## Quanto antes do acerto o corpo já vai com o tiro.
const WHIP: float = 0.06

var _creature: Creature
var _light: OmniLight3D
## O material que acende, só deste bicho.
var _shine: StandardMaterial3D


func _process(delta: float) -> void:
	if not HitFreeze.is_held(_creature):
		pose(delta)


## O corpo deste instante, delta segundos depois do último.
func pose(_delta: float) -> void:
	pass


## Até onde vai a barra e o cristal: a malha de quem paira ou se dobra não diz.
func top() -> float:
	return 1.0


func _artist() -> CreatureArtist:
	return _creature._artist if _creature != null else null


func _move_name() -> StringName:
	return _artist().current() if _artist() != null else &""


## Quanto do aviso já acendeu (0 a 1): sobe até o acerto, a partir de before segundos, e apaga nele.
func _alarm(before: float = 0.5) -> float:
	var artist: CreatureArtist = _artist()

	if artist == null or not artist.is_striking():
		return 0.0

	return clampf(1.0 - artist.seconds_to_strike() / before, 0.0, 1.0)


## Há quanto tempo o último acerto do golpe de agora caiu; INF antes do primeiro.
func _since() -> float:
	var artist: CreatureArtist = _artist()

	if artist == null or not artist.is_busy() or artist._done == 0:
		return INF

	return artist._clock - artist._strikes()[artist._done - 1].x


## O corpo está no tiro: do estalo, um triz antes do acerto, até seconds depois dele.
func _fires(seconds: float) -> bool:
	return _since() < seconds or (_move_name() != &"" and _artist().seconds_to_strike() < WHIP)


func _is_near() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null

	return camera == null or camera.global_position.distance_to(global_position) < DETAIL


## A luz fraca que ela leva, presa em parent.
func _carry_light(parent: Node3D, spot: Vector3, color: Color, reach: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.omni_range = reach
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_SEEN
	_light.position = spot
	parent.add_child(_light)


## Um material com este nome só para este bicho: cada um acende por si.
func _own_look(called: String) -> StandardMaterial3D:
	var own: StandardMaterial3D

	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var look: StandardMaterial3D = mesh.mesh.surface_get_material(surface)

			if look.resource_name == called:
				own = look.duplicate() if own == null else own
				mesh.set_surface_override_material(surface, own)

	return own
