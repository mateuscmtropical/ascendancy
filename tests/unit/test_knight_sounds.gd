extends GutTest
## As variações de cada som do Cavaleiro soam diferentes entre si. Dono, 21/12: "As variações de
## cada som parecem o mesmo som, sem variação nenhuma." Compara o que se ouve: quão alto cada faixa
## (grave, média, aguda) está a cada trecho de 20 ms. 1 = o mesmo som.

const WAV_PATH: String = "res://art/audio/knight/knight_%s_%d.wav"
const SLICE_SECONDS: float = 0.02
## O primeiro segundo é o que se compara; daí em diante é cauda.
const SLICES: int = 50
## Cortes entre as faixas (Hz) e o que já não se ouve (dB abaixo do trecho mais alto).
const LOW_CUT: float = 500.0
const HIGH_CUT: float = 3000.0
const SILENCE_DB: float = -60.0
## A maior semelhança média aceita num conjunto (as de antes davam 0,89 no corte e 0,96 no saque, as
## de hoje 0,80 e 0,61). Número do Claude, dono não escolheu.
const MOST_ALIKE: float = 0.84


func test_the_daggers_never_sound_the_same() -> void:
	for sound: StringName in [&"cut_daggers", &"draw_daggers"]:
		var alike: float = _likeness_of(sound)

		assert_lt(alike, MOST_ALIKE, sound)


## Semelhança média entre as variações do conjunto, par a par.
func _likeness_of(sound: StringName) -> float:
	var randomizer: AudioStreamRandomizer = load(KnightVoice.SET_PATH % sound)
	var count: int = randomizer.streams_count
	var heard: Array = range(1, count + 1).map(
		func(variant: int) -> PackedFloat32Array: return _heard(WAV_PATH % [sound, variant])
	)
	var pairs: Array = range(count * count).filter(
		func(pair: int) -> bool: return floori(float(pair) / count) < pair % count
	)
	var total: float = pairs.reduce(
		func(sum: float, pair: int) -> float:
			return sum + _correlation(heard[floori(float(pair) / count)], heard[pair % count]),
		0.0
	)

	return total / pairs.size()


## O som como se ouve: dB de cada faixa em cada trecho.
func _heard(path: String) -> PackedFloat32Array:
	var wav: AudioStreamWAV = AudioStreamWAV.load_from_file(path)
	var bytes: PackedByteArray = wav.data
	var slice: int = int(SLICE_SECONDS * wav.mix_rate)
	var low_step: float = 1.0 - exp(-TAU * LOW_CUT / wav.mix_rate)
	var high_step: float = 1.0 - exp(-TAU * HIGH_CUT / wav.mix_rate)
	var under_low: float = 0.0
	var under_high: float = 0.0
	var energy: PackedFloat32Array = PackedFloat32Array()
	var loudest: float = 1e-9

	assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS, path)
	energy.resize(SLICES * 3)

	for index in mini(floori(bytes.size() / 2.0), slice * SLICES):
		var sample: float = bytes.decode_s16(index * 2) / 32768.0
		var band: int = floori(float(index) / slice) * 3

		under_low += (sample - under_low) * low_step
		under_high += (sample - under_high) * high_step
		energy[band] += under_low * under_low
		energy[band + 1] += (under_high - under_low) * (under_high - under_low)
		energy[band + 2] += (sample - under_high) * (sample - under_high)

	for value in energy:
		loudest = maxf(loudest, value)

	for index in energy.size():
		energy[index] = maxf(10.0 * log(energy[index] / loudest + 1e-9) / log(10.0), SILENCE_DB)

	return energy


func _correlation(one: PackedFloat32Array, other: PackedFloat32Array) -> float:
	var mean_one: float = _mean(one)
	var mean_other: float = _mean(other)
	var together: float = 0.0
	var spread_one: float = 0.0
	var spread_other: float = 0.0

	for index in one.size():
		var off_one: float = one[index] - mean_one
		var off_other: float = other[index] - mean_other

		together += off_one * off_other
		spread_one += off_one * off_one
		spread_other += off_other * off_other

	return together / sqrt(spread_one * spread_other)


func _mean(values: PackedFloat32Array) -> float:
	return (
		Array(values).reduce(func(sum: float, value: float) -> float: return sum + value, 0.0)
		/ values.size()
	)
