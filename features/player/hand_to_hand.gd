extends RefCounted
## Biblioteca privada do herói. Inimigos continuam lendo combat.glb sem alterações.
## Nos socos cada par é (tempo no clipe, tempo lido no original), em segundos.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
const FightingPose = preload("res://features/player/fighting_pose.gd")
const BEATS: Dictionary[Move, Array] = {
	Move.JAB: [Vector2(0.085, 0.08), Vector2(0.30, 0.237), Vector2(0.36, 0.36)],
	Move.CROSS: [Vector2(0.15, 0.12), Vector2(0.40, 0.316), Vector2(0.54, 0.56)],
	Move.HOOK: [Vector2(0.105, 0.09), Vector2(0.27, 0.228), Vector2(0.34, 0.385)],
	Move.UPPERCUT: [Vector2(0.135, 0.11), Vector2(0.31, 0.259), Vector2(0.43, 0.415)],
}
const FLYING: Dictionary[Move, Move] = {
	Move.FLYING_FRONT_KICK: Move.FRONT_KICK,
	Move.FLYING_ROUNDHOUSE_KICK: Move.ROUNDHOUSE_KICK,
	Move.FLYING_SIDE_KICK: Move.SIDE_KICK,
}

static var _cached: WeakRef


static func dress(player: AnimationPlayer, body: Skeleton3D) -> void:
	var library: AnimationLibrary = _cached.get_ref() if _cached else null
	if library == null:
		library = build(player.get_animation_library(&"combat"), body)
		_cached = weakref(library)
	player.remove_animation_library(&"combat")
	player.add_animation_library(&"combat", library)


static func build(source: AnimationLibrary, body: Skeleton3D) -> AnimationLibrary:
	var library := AnimationLibrary.new()
	var poses := FightingPose.new(body)
	for clip in source.get_animation_list():
		var animation := source.get_animation(clip)
		var path := StringName("combat/" + clip)
		var move: Variant = FighterMoves.ANIMATION_BY_MOVE.find_key(path)
		if move != null and BEATS.has(move):
			animation = poses.apply(_compose(source, move, animation), move, move)
		elif move != null and (FighterMoves.FLYING_BY_KICK.has(move) or FLYING.has(move)):
			animation = poses.apply(
				source.get_animation(&"Fight_Idle"), move, FLYING.get(move, move), animation.length
			)
		elif clip == &"Fight_Idle":
			animation = poses.apply(animation, -1, -1)
		library.add_animation(clip, animation)
	return library


static func _compose(source: AnimationLibrary, move: Move, clip: Animation) -> Animation:
	var result := clip.duplicate() as Animation
	var beats: Array = BEATS[move]
	var hit: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
	for track in clip.get_track_count():
		if clip.track_get_key_count(track) < 2:
			continue
		var path := clip.track_get_path(track)
		var bone := String(path.get_subname(0))
		var kind := clip.track_get_type(track)
		var knots: Array[Vector2] = [
			Vector2.ZERO,
			beats[0],
			Vector2(hit, hit),
			beats[1],
			beats[2],
			Vector2(clip.length, clip.length)
		]
		# A transferência começa exatamente na postura em que o golpe anterior liga.
		var link := _link(source, move, bone)
		var previous := link.find_track(path, kind) if link else -1
		for key in clip.track_get_key_count(track):
			var t := clip.track_get_key_time(track, key)
			var sample := _time(knots, t)
			var mix := 1.0 - smoothstep(0.04, hit - 0.025, t) if previous >= 0 else 0.0
			var start := MoveTimes.CHAIN_SECONDS_BY_MOVE[Move.JAB]
			if kind == Animation.TYPE_ROTATION_3D:
				var turn := clip.rotation_track_interpolate(track, sample)
				if mix > 0.0:
					turn = turn.slerp(link.rotation_track_interpolate(previous, start), mix)
				result.track_set_key_value(track, key, turn)
			elif kind == Animation.TYPE_POSITION_3D:
				var pos := clip.position_track_interpolate(track, sample)
				if mix > 0.0:
					pos = pos.lerp(link.position_track_interpolate(previous, start), mix)
				result.track_set_key_value(track, key, pos)
		# A importação pode suprimir chaves parecidas. Fixar a pose exata de contato.
		if kind == Animation.TYPE_ROTATION_3D:
			result.rotation_track_insert_key(
				track, hit, clip.rotation_track_interpolate(track, hit)
			)
		elif kind == Animation.TYPE_POSITION_3D:
			result.position_track_insert_key(
				track, hit, clip.position_track_interpolate(track, hit)
			)
	return result


## O direto roda sobre o passo que o jab já deu.
static func _link(source: AnimationLibrary, move: Move, bone: String) -> Animation:
	if (
		bone == "pelvis"
		or bone.begins_with("thigh")
		or bone.begins_with("calf")
		or bone.begins_with("foot")
	):
		if move == Move.CROSS:
			return source.get_animation(&"Punch_Jab")
	return null


static func _time(knots: Array[Vector2], t: float) -> float:
	for i in range(1, knots.size()):
		var end := knots[i]
		if t <= end.x:
			var start := knots[i - 1]
			return remap(t, start.x, end.x, start.y, end.y)
	return t
