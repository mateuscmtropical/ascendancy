extends RefCounted
## A espada de Aldric. O quadril já conduz os passos no clipe. O peito fica para trás
## na carga, passa pelo golpe e continua virando enquanto ele já arma a resposta.
## As duas mãos acompanham o peito juntas e a cabeça continua mirando o adversário.

## Segundos do clipe, giro e inclinação para a frente em graus. Zero no contato e
## nas duas pontas de cada emenda. A volta do segundo corte começa do lado oposto.
const ARCS: Dictionary[StringName, Array] = {
	&"cross_cuts":
	[
		Vector3(0.50, 0, 0),
		Vector3(0.73, -14, -3),
		Vector3(0.90, 0, 0),
		Vector3(1.01, 7, 0),
		Vector3(1.24, 3, 0),
		Vector3(1.50, 14, -2),
		Vector3(1.65, 0, 0),
		Vector3(1.76, -8, 0),
		Vector3(1.93, 0, 0),
	],
	&"broken_vow":
	[
		Vector3(0.48, 0, 0),
		Vector3(0.76, -11, -2),
		Vector3(0.90, 0, 0),
		Vector3(1.00, 6, 0),
		Vector3(1.39, 15, -3),
		Vector3(1.55, 0, 0),
		Vector3(1.68, -9, 0),
		Vector3(2.03, -4, 0),
		Vector3(2.25, 5, -5),
		Vector3(2.49, 4, -8),
		Vector3(2.60, 0, 0),
		Vector3(2.72, -4, 0),
		Vector3(2.88, 0, 0),
	],
	&"low_reap":
	[
		Vector3(0.48, 0, 0),
		Vector3(0.70, 16, 0),
		Vector3(0.85, 0, 0),
		Vector3(0.98, -10, 0),
		Vector3(1.13, 0, 0),
	],
	&"rising_cleave":
	[
		Vector3(0.48, 0, 0),
		Vector3(0.71, -12, 4),
		Vector3(0.85, 0, 0),
		Vector3(0.97, 8, -6),
		Vector3(1.13, 0, 0),
	],
	&"held_overhead":
	[
		Vector3(0.63, 0, 0),
		Vector3(1.02, 6, -5),
		Vector3(1.21, 3, -9),
		Vector3(1.35, 0, 0),
		Vector3(1.46, -5, 0),
		Vector3(1.63, 0, 0),
	],
	&"lunging_thrust":
	[
		Vector3(0.65, 0, 0),
		Vector3(0.80, -10, -4),
		Vector3(0.95, 0, 0),
		Vector3(1.06, 3, 0),
		Vector3(1.23, 0, 0),
	],
	&"wide_spin":
	[
		Vector3(0.48, 0, 0),
		Vector3(0.70, -17, 0),
		Vector3(0.90, 0, 0),
		Vector3(1.06, 13, 0),
		Vector3(1.19, 0, 0),
	],
	&"falling_judgement":
	[
		Vector3(0.47, 0, 0),
		Vector3(0.70, -9, 0),
		Vector3(1.00, 7, -8),
		Vector3(1.15, 0, 0),
		Vector3(1.27, -6, 0),
		Vector3(1.43, 0, 0),
	],
	# A mão já alcançou o punho nas costas. Ele abre o peito e baixa a espada em guarda.
	&"Draw_Sword":
	[
		Vector3(1.42, 0, 0),
		Vector3(1.72, 13, -5),
		Vector3(2.06, -4, 0),
		Vector3(2.20, 0, 0),
	],
	# Respiração durante a saudação, espada no chão com a explosão, esforço para soltá-la.
	&"Vow":
	[
		Vector3(0, 0, 0),
		Vector3(0.33, -5, 3),
		Vector3(0.94, 4, -4),
		Vector3(1.37, 7, -8),
		Vector3(1.50, 0, 0),
		Vector3(1.65, -6, 0),
		Vector3(2.02, -3, 0),
		Vector3(2.29, 5, -3),
		Vector3(2.60, 0, 0),
	],
}
const BONES: Array[String] = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01"]
const FPS: float = 60.0


## Trabalha na cópia ao montar a biblioteca. O recurso importado também serve de
## origem às emendas e nunca recebe alterações.
static func shape(clip: StringName, source: Animation, strength: float) -> Animation:
	if not ARCS.has(clip) or strength == 0.0:
		return source

	var tracks: Array[int] = []
	for bone in BONES:
		var path := NodePath("Armature/Skeleton3D:" + bone)
		tracks.append(source.find_track(path, Animation.TYPE_ROTATION_3D))

	var result := source.duplicate() as Animation
	var arc: Array = ARCS[clip]
	for i in range(1, arc.size()):
		var a: Vector3 = arc[i - 1]
		var b: Vector3 = arc[i]
		# Prende também os limites em que o importador simplificou as chaves.
		var first := floori(a.x * FPS) if i == 1 else ceili(a.x * FPS)
		var end := ceili(b.x * FPS) + (1 if i == arc.size() - 1 else 0)
		for frame in range(first, end):
			var seconds := minf(frame / FPS, source.length)
			var angles := a.lerp(b, smoothstep(a.x, b.x, seconds)) * strength
			# Z do esqueleto antes da rotação da raiz aponta para cima.
			var turn := Quaternion(Vector3.BACK, deg_to_rad(angles.y))
			turn *= Quaternion(Vector3.RIGHT, deg_to_rad(angles.z))
			_turn(source, result, tracks, seconds, turn)
	return result


static func _turn(
	source: Animation, result: Animation, tracks: Array[int], seconds: float, turn: Quaternion
) -> void:
	var parent := Quaternion.IDENTITY
	for i in tracks.size():
		var track := tracks[i]
		var pose := source.rotation_track_interpolate(track, seconds)
		if i == 1 or i == tracks.size() - 1:
			var offset := turn if i == 1 else turn.inverse()
			var local := parent.inverse() * offset * parent
			result.rotation_track_insert_key(track, seconds, (local * pose).normalized())
		parent *= pose
