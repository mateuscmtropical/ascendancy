# Bastão — Suíte pós-junção (ramo "conserta/suite-pos-junta")

Status: começando. Este ramo parte de `telas/nivel-acabamento` (acabamento visual da tela de nível, já com commit).

## Estado
A suíte GUT inteira na main b5b5b964 (logo após o PR #189, que juntou 7 frentes; merge 43976a0b) deu
**1789/1795 passando, 6 falhando** (rodada no PC do dono, headless, 1153 s). Nenhuma causa investigada ainda
(um diagnóstico começou e foi parado antes de reportar). Falhas, com o texto do log:

1. `test_camera_ceilings.gd` (o 1º teste do arquivo) — "Unexpected Errors: Parameter "t" is null. / Parameter
   "texture" is null." (servers/rendering/dummy texture_storage, linha 42 do teste). Erro de engine com textura nula
   no renderizador dummy (headless): ache qual código cria/libera textura nula.
2. `test_creature_balance.gd::test_shield_and_dodge_cut_through_a_slime_group_with_real_effort` — "slime guard 4/5
   caiu em 41.7 s vida perdida 199 (100%)". **Balanço: não ajuste números.** Ache qual mudança do merge alterou o
   resultado (provável relação com a falha 3: grupos de slime) e reporte com números.
3. `test_creature_tiers.gd::test_slime_groups_spawn_with_one_brute_leader_except_the_nearest_site` — "o bando de
   slimes nasceu" falhou; "[0] expected to equal [1]: grupo de slimes nasce com um forte de líder"; "[0] expected >
   [0]: o líder vem acompanhado de slimes". Nenhum slime nasce no grupo: provável conflito de merge mal resolvido
   (creature_body.gd, creature_roam, spawners).
4. `test_scorch_prewarm.gd::test_prepared_scorch_mark_textures_match_synchronous_bake_byte_for_byte` —
   "mark_albedo/mark_emission igual à referência original byte a byte" falhou.
5. `test_trailer4_shots.gd::test_the_day_passes_only_once` — "[0.7] expected >= [0.78]: tavern_night goes back in the day".
6. `test_two_hand_clips.gd` — "melee/Run_Armed_Free: o braço esquerdo balança como se levasse o escudo"
   (0.761 > 0.782 esperado). O melee.glb foi rebakeado no merge (a0f865fb); pode ser o bake (Blender, só no PC:
   pacote KayKit em tools/vendor não existe na nuvem) ou o teste.

Ferramentas: `git log --oneline 43976a0b^1..43976a0b^2 -- <arquivo>`, `git diff 43976a0b^1 43976a0b -- <arquivo>`
mostram o que o merge trouxe/resolveu para cada arquivo.

## Próximo passo
- Item 0: rode `tests/unit/test_level_point_rows.gd` (o acabamento mudou o texto da linha); se falhar, conserte.
- Itens 1–6 na ordem 3, 2, 1, 4, 5, 6: causa no código, conserto, teste do arquivo verde, lint, commit pequeno.
  Falha intermitente: rode 2 vezes e registre. Mudança de balanço: só pergunta ao dono com números.

## Registro das rodadas
- 15/12 (PC): bastão escrito pelo orquestrador.
