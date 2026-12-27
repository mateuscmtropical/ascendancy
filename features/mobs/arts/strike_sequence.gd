class_name StrikeSequence
extends Resource
## Monta um clipe contínuo a partir dos golpes do herói. O relógio é o dos acertos,
## mesmo emendando (seek) ou segurando o golpe. Sem trocar de animação no impacto.
## A primeira pose do próximo corte vem depois de a arma passar pelo alvo.

## Quatro quadros da armação ao contato, três até a extensão, nos clipes a 30 Hz.
const LEAD: float = 4.0 / 30.0
const THROUGH: float = 3.0 / 30.0

## Duração da parte rápida antes do contato. A arma já está armada quando ela começa.
@export_range(0.06, 0.24, 0.005) var release_seconds: float = 0.13
## Tempo para a lâmina cruzar o alvo antes de voltar ou armar o próximo golpe.
@export_range(0.05, 0.2, 0.005) var through_seconds: float = 0.1
## Quanto da abertura usar para absorver o impacto e voltar à guarda.
@export_range(0.45, 1.0, 0.01) var recover_share: float = 0.8


## [biblioteca/clipe, contato no original, início opcional]. Os limites de cada
## trecho também são chaves para preservar o contato em quadros fracionários.
func build(move: Dictionary, clips: Array, libraries: Dictionary) -> Animation:
	var made := Animation.new()
	var strikes: Array = move["strikes"]
	var previous: float = 0.0

	for index in clips.size():
		var entry: Array = clips[index]
		var path: String = entry[0]
		var source: Animation = libraries[path.get_slice("/", 0)].get_animation(
			path.get_slice("/", 1)
		)
		var hit: float = strikes[index].x
		var contact: float = entry[1]
		var start: float = entry[2] if entry.size() > 2 else 0.0
		var armed: float = contact - minf(LEAD, (contact - start) * 0.6)
		var release: float = hit - minf(release_seconds, (hit - previous) * 0.48)
		var through: float = hit + through_seconds
		var end: float = minf(contact + THROUGH, source.length)
		var last: bool = index == clips.size() - 1

		if not last:
			through = minf(through, lerpf(hit, strikes[index + 1].x, 0.3))

		# Liga diretamente ao meio da armação seguinte. Voltar ao primeiro
		# quadro (a guarda) entre cortes interromperia a troca de peso.
		if index > 0:
			start = lerpf(start, armed, 0.55)
			previous = lerpf(previous, release, 0.6)

		_copy(made, source, start, armed, previous, release)
		_copy(made, source, armed, contact, release, hit)
		_copy(made, source, contact, end, hit, through)
		previous = through

		if last:
			made.length = hit + move["recover"] * recover_share
			_copy(made, source, end, source.length, through, made.length)

	return made


## Copia as chaves originais no intervalo e interpola apenas as pontas.
static func _copy(
	made: Animation, source: Animation, first: float, last: float, at: float, until: float
) -> void:
	if last <= first:
		return

	for track in source.get_track_count():
		var kind: Animation.TrackType = source.track_get_type(track)
		var path: NodePath = source.track_get_path(track)
		var to: int = made.find_track(path, kind)

		if to < 0:
			to = made.add_track(kind)
			made.track_set_path(to, path)

		_sample(made, to, at, source, track, first)
		for key in source.track_get_key_count(track):
			var second: float = source.track_get_key_time(track, key)

			if second >= last:
				break
			if second > first:
				made.track_insert_key(
					to,
					remap(second, first, last, at, until),
					source.track_get_key_value(track, key)
				)

		_sample(made, to, until, source, track, last)


static func _sample(
	made: Animation, to: int, at: float, source: Animation, track: int, second: float
) -> void:
	match source.track_get_type(track):
		Animation.TYPE_ROTATION_3D:
			made.rotation_track_insert_key(to, at, source.rotation_track_interpolate(track, second))
		Animation.TYPE_POSITION_3D:
			made.position_track_insert_key(to, at, source.position_track_interpolate(track, second))
		Animation.TYPE_SCALE_3D:
			made.scale_track_insert_key(to, at, source.scale_track_interpolate(track, second))
