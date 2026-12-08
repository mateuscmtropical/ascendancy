# Passagem: espada a duas mãos

STATUS: NOT STARTED (nenhuma rodada rodou ainda; ler docs/review/duas_maos_brief.md)

## Testes que já falham na base (combate/duas-maos @3657677)

Suíte inteira rodada no PC do dono: 1463 testes, 1450 passam, 13 falham. Estes são DESTA rotina
consertar (área do jogador), com a causa de verdade, sem afrouxar o teste à toa:

- test_two_hand_grip.gd `test_the_left_hand_reaches_the_hilt`: mãos a 0,87 m (limite 0,25). O
  IK provisório não alcança; some ou se corrige com os clipes 2H.
- test_sword_and_shield.gd `test_unequipping_a_drawn_sword_sheathes_the_hand`: erro
  `Condition "!_p->typed.validate(value, "set")"` (array tipado recebendo valor errado).
- test_wilds_chopping.gd `test_a_sword_slash_marks_the_impact_as_edged_and_a_punch_does_not`.
- test_combat_state.gd `test_killing_the_hunter_ends_the_fight_at_once`: "Trying to assign invalid
  previously freed instance" (provável trava de mira nova: TargetLock._lose_target).
- test_quick_use_wheel.gd `test_pointing_picks_the_slice_on_that_side`: "Out of bounds get index
  '1' (on base: 'Array[StringName]')" (refatoração para RadialDial).
- test_vitals_hud.gd `test_the_stamina_ring_shows_only_while_spent`: anel de estamina não aparece
  quando gasta.

As falhas de bichos/bandidos (test_bandit, test_creature, test_creature_tiers,
test_creature_balance) são da rotina dos lugares; não mexer.
