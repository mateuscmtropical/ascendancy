# Passagem de bastão: Animação de armas

Ramo: `combate/saque-guarda`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P11 saque e guarda; P1 escudo como no Elden Ring; P2 espada guardada não atravessa a perna; P5 duas mãos; P7–P10 pulso, braço do escudo, segurar ataque, atacar com guarda; A01, A02 combos; A16 duas mãos correndo; rastro do corte fino
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~00:40 UTC, fim da rodada 1 na nuvem)
Último commit desta rodada: ver o registro abaixo. Item em andamento: P11 (saque e guarda).
- FEITO nesta rodada (medido, sem vídeo): o `art/animations/melee.glb` estava velho (os commits de 14/12 mudaram
  `tools_src/sword_moves.py`, `sword_rig.STOWED` e `WeaponMounts.BACK_GRIP_OFFSET` sem reassar): no jogo o broquel
  escorregava 8,6 cm (saque) / 10,2 cm (guarda) até a mão e a antecipação/assentamento de 5624e435 não tocava.
  Reassado (bpy 5.2.3 do PyPI; KayKit reaproveitado do glb anterior, `REUSED`). Teste novo `test_weapon_hand_over.gd`.
- FEITO: guarda (`Sheathe`) sem antebraço na bainha: chave `LIFT_OFF` (mão sobe do cabo no quadro 16) e `HANDS_DOWN`
  posta onde o `ual1/Idle` deixa as mãos (números do Claude, dono não escolheu). Teste novo
  `test_scabbard_clearance.gd` (falha com o bake anterior: 5,4 cm). Cena de medida nova
  `tests/shots/measure_scabbard.tscn` (roda headless com `--fixed-fps 60`; imprime SCABBARD por fase e IN por quadro).
- Consertado o teste `test_armed_attack_button_slashes_and_leaves_a_trail` (segurava o botão e virava corte segurado).
- Ainda ruim, medido: (a) sacar ainda freando da corrida rápida (8 m/s): a mão esquerda sai do balanço da corrida 36 cm à
  frente e varre para trás pela bainha, 5,1 cm num quadro (fase `draw` da cena de medida, quadro 458); (b) P2: andando
  (Ctrl) desarmado o antebraço esquerdo atravessa a bainha 3,9 cm a cada passada, trotando 1,4 cm — é a pergunta aberta
  ao dono (afastar o balanço do braço ou mudar a bainha), NÃO decidir sozinho.
- Achados da revisão cega de 13/12 ainda sem prova: pernas/cabeça (knee_dip de 5624e435 só agora toca com o glb novo),
  escudo e espada sobrepostos no peito, "braço contorcido atrás da cabeça", "mão na cintura", legendas trocadas na
  gravação (a gravação é do orquestrador, não achei o script no repo). Falta gravar e revisão cega no PC.
- Perguntas ao dono (não mexer): duração do saque 1,0 s / guarda 0,93 s contra ~0,4–0,5 s no Elden Ring; P2 acima.

## Próximo passo
1. (a) acima: no `features/player/weapon_hands.gd` (`_start_switch`) ou no `CharacterModel` (entrada do
   `UpperBodyOverlay`), ver por que a entrada do clipe Draw sobre a corrida leva a mão esquerda direto para trás; medir
   com `measure_scabbard.tscn` (fase `draw`, linha IN). Teste que falhe sem o conserto.
2. Seguir a lista de itens: P1, P2 (só medir/perguntar), P5, P7–P10, A01, A02, A16, rastro fino.
Ferramentas na nuvem: Godot do GitHub; Blender NÃO baixa (download.blender.org bloqueado), use
`python3 -m venv X && X/bin/pip install bpy==5.2.3` e rode `X/bin/python tools_src/build_melee_animations.py` (~1,5 min;
depois `--import` no Godot). Tudo junto num script em segundo plano.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026, 00:12–00:45 UTC (nuvem)
- Commits: 748a8bf6 (reassar melee.glb + test_weapon_hand_over), 0c09c6de (teste do rastro clica), f9bf83b7 (guarda sem
  antebraço na bainha + test_scabbard_clearance + measure_scabbard), 7ff5a822 (medida com andar e punho/cabo), e o deste
  bastão.
- Testes (headless, GUT): test_weapon_hand_over 2/2, test_scabbard_clearance 1/1, test_weapon_poses 15/15,
  test_sword_and_shield 13/13, test_shield_grips 5/5, test_draw_attack 4/4, test_sword_moves 15/15, test_weapon_swap 2/2,
  test_guard_blow 2/2, test_fighter_moves 10/10. Suíte inteira não rodada.
- Pela metade: nada aberto no código; (a) do Estado é o próximo.

