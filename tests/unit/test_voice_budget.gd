extends GutTest
## O bando não grita todo no mesmo instante e a manada não muge junta (VoiceBudget).


func before_each() -> void:
	VoiceBudget.clear()


func test_a_second_voice_in_the_gap_stays_quiet() -> void:
	assert_true(VoiceBudget.claim(&"growl", 0.5))
	assert_false(VoiceBudget.claim(&"growl", 0.5), "the pack waits its turn")
	assert_true(VoiceBudget.claim(&"moo", 0.5), "other channels are free")


func test_after_the_gap_the_next_voice_sounds() -> void:
	assert_true(VoiceBudget.claim(&"growl", 0.1))
	# O canal conta o relógio; a espera em quadros acaba cedo se a máquina engasgou antes dela.
	OS.delay_msec(150)

	assert_true(VoiceBudget.claim(&"growl", 0.1))


func test_a_pack_strike_sounds_once_per_gap() -> void:
	var voices: Array = range(4).map(
		func(_index: int) -> bool:
			return VoiceBudget.claim(
				&"creature_%d" % CreatureVoice.Phase.WINDUP,
				CreatureVoice.GAP_BY_PHASE[CreatureVoice.Phase.WINDUP]
			)
	)

	assert_eq(voices.count(true), 1)
