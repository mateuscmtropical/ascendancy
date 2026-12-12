extends GutTest
## Os clipes de espada e escudo do jogador (art/animations/melee.glb) mexem o corpo: um clipe
## parado deixa o boneco em pose de T, como aconteceu com as esquivas (a da KayKit tinha o mesmo
## nome do clipe assado e foi exportada no lugar dele, sem canal para os nossos ossos).

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
const MOVING_CLIPS: Array[StringName] = [
	&"Dodge_Forward",
	&"Dodge_Backward",
	&"Dodge_Left",
	&"Dodge_Right",
	&"Slash_Diagonal",
	&"Slash_Horizontal",
	&"Chop",
	&"Slash_Windup",
	&"Hit",
	&"Shield_Hit",
	&"Death",
]
## Giro mínimo, em radianos, de algum osso entre o começo e o meio do clipe.
const MIN_TURN: float = 0.3


func test_every_combat_clip_moves_the_body() -> void:
	for clip in MOVING_CLIPS:
		var animation: Animation = MELEE_LIBRARY.get_animation(clip)

		assert_gt(_largest_bone_turn(animation), MIN_TURN, "%s mexe o corpo" % clip)


func _largest_bone_turn(animation: Animation) -> float:
	var largest: float = 0.0
	var middle_seconds: float = animation.length * 0.5

	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue

		var first: Quaternion = animation.rotation_track_interpolate(track, 0.0)
		var middle: Quaternion = animation.rotation_track_interpolate(track, middle_seconds)

		largest = maxf(largest, first.angle_to(middle))

	return largest
