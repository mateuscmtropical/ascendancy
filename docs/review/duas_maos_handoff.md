# Passagem: espada a duas mãos

STATUS: ENTREGUE COM PENDÊNCIAS (rodada 2 de 2, a última). Etapas 1, 2 e 4 feitas; etapa 3 feita em
parte (ver "O que NÃO foi feito"). PR rascunho #178 atualizado; nada foi juntado em `combate/duas-maos`.

## Resumo para o dono

- "ao correr ele está correndo como se estivesse segurando o escudo": resolvido. Sem escudo o corpo
  toca os clipes `*_Free` (braço esquerdo solto, balançando no passo; parado a mão pende ao lado).
- "na corrida e anda ele tem que segurar com as duas mãos": resolvido. Com as duas mãos (botão
  direito, sem escudo) parado, andando, correndo, disparando, pulando, pousando, rolando e levando
  golpe o corpo toca clipes `*_2H`, a mão esquerda no cabo o tempo todo (folga medida de até 1,6 cm).
- "não ataca com as duas mãos": resolvido. Combo próprio de três cortes (`Great_Diagonal`,
  `Great_Horizontal`, `Great_Chop`), mais lento e mais pesado, as duas mãos no cabo do começo ao fim;
  o mergulho também (`Jump_Chop_2H`). Os +30% continuam em `grip_power`.
- "equipar e desequipar ... muito brutas": melhorado, não refeito por inteiro. Sacar e guardar agora
  começam e acabam onde o corpo está (braços soltos / descanso armado), duram 28 quadros em vez de
  21/26, entram com mistura de 0,18 s (era 0,08) e têm versão de mão livre (`Draw_Free`,
  `Sheathe_Free`); o maior giro da mão no sacar caiu de 118 para 41 graus por amostra. Trocar de
  pegada (uma mão <-> duas, pegar/largar escudo) entra em 0,28 s no mesmo ponto do passo, em vez de
  pular. NÃO há clipe próprio de 1 mão -> 2 mãos (ver pendências).
- Lâmina invertida nos golpes 2 e 3: resolvido na rodada 1.
- Não foi possível olhar o jogo rodando (sem placa de vídeo na nuvem): a conferência visual foi só
  nos quadros do Blender. **Vale o dono olhar no PC antes de juntar o PR.**

## Ambiente na nuvem (refazer a cada rodada, ~3 min)

- `download.blender.org` é bloqueado pela política de rede. Blender = módulo `bpy==5.2.3` do PyPI:
  `uv venv /opt/tools/bpyenv --python 3.13 && uv pip install --python /opt/tools/bpyenv/bin/python
  bpy==5.2.3 numpy pillow`; rodar os geradores com `python tools_src/build_melee_animations.py
  [-- --review <pasta> clipes]` (eles leem `sys.argv` depois do `--`). O render de conferência
  (workbench) precisa de `apt-get update && apt-get install -y libegl1 libegl-mesa0`.
- Godot: zip do GitHub funciona. `--headless --import` uma vez (~3 min) e de novo depois de cada
  bake do `melee.glb` (~20 s).
- Bake completo do melee.glb: ~10 s. Sem o pacote KayKit, esquivas e morte são reaproveitadas
  do melee.glb anterior (mensagem `REUSED`).

## Feito

### Etapa 0/1: lâmina invertida nos golpes 2 e 3 (commit "Sword stays upright in the hand...")

Causa medida (o bake agora imprime `WRIST <clipe>`: quanto a lâmina vai ao longo do antebraço e
o maior giro da mão entre duas amostras):
- `Slash_Horizontal`, `Chop` e `Jump_Chop` chegavam a -0,87 (lâmina dobrada de volta para o
  cotovelo, espada de cabeça para baixo) e a mão girava 90 a 115 graus em meio quadro.
- Duas origens: (a) poses da continuação chaveadas com a lâmina para trás no espaço do peito, sem
  contar a inclinação do tronco (`CUT2_THROUGH/HOLD`, `CUT3_THROUGH/HOLD`); (b) no rig, a lâmina
  cruzando a linha do antebraço pulava de um lado do limite do pulso para o outro.
- Correção no rig (`tools_src/sword_rig.py`, só nos clipes `cut`): o cotovelo gira em volta da
  linha ombro-pulso (`elbow_swing`, até 50 graus, 8 por amostra, contínuo), a lâmina não dobra
  para o cotovelo mais que 30 graus além do esquadro (`CUT_FOLD_DEGREES`) e gira em volta do
  antebraço no máximo 45 graus por amostra (`twist_limited`).
- Correção nas poses (`tools_src/sword_moves.py`): continuação dos golpes 2 e 3 com a lâmina
  seguindo o braço; chave de atraso da lâmina (`CUT2_LEAD`, `CUT3_LAG`) para a mão chegar ao pico
  depois do tronco (o teste Disney passava antes por causa do giro falso).
- Depois: pior dobra -0,22; maior giro 69 graus por amostra (corte de verdade).
- Teste novo `tests/unit/test_blade_grip.gd` (falha com o melee.glb antigo: conferido) e apoio
  `tests/unit/melee_poser.gd` (`MeleePoser`: posa clipe, mede mãos e lâmina; usar nos testes das
  próximas etapas).
- Verdes: test_blade_grip, test_sword_moves (15), test_disney_motion (3), test_melee_clips,
  test_unarmed_fighter, test_sword_reach, test_wilds_chopping. Suíte inteira ainda NÃO rodada.
- Quadros: `docs/review/duas_maos/etapa1_*_antes.jpg` e `*_depois.jpg` (de trás e de lado).

### Etapas 2 e 4 (rodada 2): cada pegada toca os clipes dela

- `tools_src/sword_holds.py` (rodada 1, assado junto por `build_melee_animations.py`): clipes
  `*_Free` e `*_2H`; no rig, `TWO_HANDS` põe a palma esquerda `HILT_SPACING` abaixo da direita em
  todo quadro e o bake imprime `GRIP <clipe>` (pior: 1,6 cm nos passos; 0,0 nos cortes).
- `features/player/weapon_poses.gd` (`WeaponPoses`, novo): tabelas explícitas por pegada
  (`Hold.SHIELD` / `FREE` / `TWO_HAND`, mais o bloqueio): postura, golpes, rolagem, tranco, sacar,
  guardar. Os nomes do conjunto com escudo e dos bandidos não mudaram.
- `features/player/weapon_hands.gd`: `hold()`, `clip_for()`, `land_on()` e `_refresh_hold()`, chamado
  em TODA troca (sacar, guardar, equipar/tirar escudo, alternar pegada). Saiu o IK provisório
  (`two_hand_grip.gd` apagado). Pulo e pouso passam pela pegada (`player_controller.gd`), rolagem
  (`player_dodge.gd`) e tranco (`player_combat.gd`) também.
- `features/combat/fighter_moves.gd` (`FighterMoves`, novo): o enum `Move` e as tabelas por golpe
  saíram de `unarmed_fighter.gd` (que estouraria 500 linhas); `UnarmedFighter.Move` e
  `UnarmedFighter.*_BY_MOVE` seguem valendo como apelidos. Três golpes novos `GREAT_*` com linha em
  todas as tabelas; `UnarmedFighter.is_two_handed` escolhe `TWO_HAND_SLASH_CHAIN`;
  `clip_by_move` troca o clipe dos cortes de uma mão pelo `_Free` e o do mergulho pelo `_2H`.
- Tempos dos cortes de duas mãos (quadros / 30): acerto 12, 10, 16; corte da volta 23, 21, 31; fim
  34, 30, 44. Energia 58, 64, 88 (vezes 1,3); estamina 10, 11, 15. Decisão minha: números um pouco
  acima dos de uma mão; ajustar no balanceamento.
- Falha da base consertada: `Impact.is_edged` tinha se perdido numa junção e a espada não derrubava
  mais árvore (`test_wilds_chopping`). `test_two_hand_grip` e `test_sword_and_shield` (array tipado)
  passam: sumiram com o IK provisório.

### Etapa 3 (rodada 2, em parte): transições

- `Draw` / `Sheathe` rechaveados (`tools_src/sword_moves.py`): quadros da pegada no cabo iguais
  (9 e 14), começo e fim na pose em que o corpo está, 28 quadros. Efeito colateral: golpe e escudo
  esperam ~0,23 s a mais depois de sacar (o clipe é mais longo).
- `Draw_Free` / `Sheathe_Free`; quem guarda com duas mãos usa o `Sheathe_Free`.
- `WeaponHands.SWITCH_BLEND_SECONDS` 0,18 e `HOLD_BLEND_SECONDS` 0,28 (mesmo ponto do passo).

### Testes novos (rodada 2)

- `tests/unit/test_weapon_poses.gd` (15): todo clipe pedido por uma pegada existe no melee.glb;
  tabela do escudo linha por linha; postura, golpes, rolagem em cada pegada; troca em toda mudança;
  troca no meio do passo mantém a fase; sacar sem escudo.
- `tests/unit/test_two_hand_clips.gd` (8): palma esquerda a menos de 3 cm do cabo em todo instante de
  todo clipe 2H (e o clipe de escudo NÃO passa nesse teste); duração dos cortes 2H = tabela do
  lutador; clipes de outra pegada com os mesmos quadros do de escudo; mão livre pende e balança.
- `tests/unit/test_fighter_moves.gd` (10): todo golpe tem linha em toda tabela; cortes de uma mão
  linha por linha (tempos, energia, estamina); combo por pegada; mergulho; força da pegada.

### Quadros de conferência (Blender, `docs/review/duas_maos/`)

`etapa2_Run_Armed_Free_lado.jpg`, `etapa3_Draw_Free_lado.jpg`, `etapa3_Sheathe_Free_tras.jpg`,
`etapa4_Great_Diagonal_lado.jpg`, `etapa4_Great_Horizontal_tras.jpg`, `etapa4_Great_Chop_lado.jpg`,
`etapa4_Run_Armed_2H_lado.jpg`, `etapa4_Idle_Armed_2H_lado.jpg` (mais os `etapa1_*` da rodada 1).
No render de conferência a espada aparece sempre na mão, também antes de sacar.

## O que NÃO foi feito

- Clipes próprios de 1 mão -> 2 mãos e 2 mãos -> 1 mão (plano, etapa 3): hoje é só a mistura de
  0,28 s entre as duas posturas. Se ainda parecer bruto, é aqui que falta trabalho.
- Sacar/guardar direto na pegada de duas mãos (usa o de mão livre e depois mistura).
- Conferência no jogo (prints do `sword_shots.tscn`, tiras de `--shot-times` pelas misturas): sem
  placa de vídeo. Rodei o `sword_shots.tscn` sem tela em 7 combinações (combo, andar, sacar,
  guardar, rolar; escudo, mão livre, duas mãos): nenhum erro de script.
- Duas mãos nas armas que não são espada. Medido (marcador `grip_off` de cada glb contra os 8,75 cm
  dos clipes): espada curta 9,0 cm e espada longa 8,5 cm batem (teste em `test_two_hand_clips`), por
  isso o IK saiu. Clava, machado e maça têm a segunda pegada ACIMA da mão principal (8,5 a 13 cm),
  a lança a 48 cm e a adaga a 4,5 cm: nelas a mão esquerda fica no lugar errado do cabo. O IK antigo
  também usava um ponto fixo de espada, então não piorou, mas falta um conjunto por tipo de arma.
- Olho meu nos quadros: `Great_Chop` acaba muito agachado, com a ponta entrando no chão; no passo de
  mão livre o braço da espada balança como no conjunto com escudo (lâmina passa perto do rosto na
  corrida). Não mexi por não ser reclamação e para não quebrar o que já estava aprovado.
- `tests/soak/road_soak.gd.uid` entrou num commit por engano (arquivo gerado pelo import; inofensivo).

## Suíte inteira (rodada 2)

Rodada na nuvem (sem placa de vídeo), em três partes em paralelo, no código final: 206 arquivos,
**1498 testes, 1491 passam, 7 falham**. (Na rodada em partes apareceram 9 falhas: as de
`test_quick_use_wheel` e `test_vitals_hud` foram consertadas com as partes já rodando e passam
rodadas de novo sozinhas, 14/14 e 4/4.) A base tinha 1463 testes e 13 falhas.

As 7 que sobram são todas da rotina dos lugares (bichos e bandidos), iguais às da base, não mexi:
- `test_bandit`: `test_bandit_camps_wake_with_three_bandits_each`
- `test_creature`: `test_sites_sit_in_their_rings_and_a_dead_group_comes_back_later`
- `test_creature_balance`: `test_a_bandit_camp_brings_down_a_plain_sword_on_its_buckler`,
  `test_waiting_for_the_opening_beats_a_bandit_camp_with_real_effort`,
  `test_two_bandit_camps_bring_down_shield_and_dodge`
- `test_creature_tiers`: `test_slime_groups_spawn_with_one_brute_leader_except_the_nearest_site`,
  `test_ragged_goblin_groups_spawn_between_wolves_and_goblin_two_without_archers`

As 6 da área do jogador que falhavam na base passam agora:
- `test_two_hand_grip` e `test_sword_and_shield`: sumiram com o IK provisório.
- `test_wilds_chopping`: `Impact.is_edged` voltou (perdido numa junção; a espada não derrubava árvore).
- `test_combat_state`: `PlayerCombat` guarda os caçadores por identificador do nó; caçador já solto
  da memória dava erro de script no dicionário tipado.
- `test_quick_use_wheel`: o teste lia o item na roda depois de usado (ele sai da roda); agora guarda
  qual era antes. `test_vitals_hud`: a estamina é de graça fora de luta; o teste agora liga a luta.

Regressão minha achada pela suíte e consertada na mesma rodada: `WeaponHands.rest_on` tinha sumido
na reforma (parar de andar dava erro de script); `test_player_controller` e
`test_stopping_settles_into_the_rest_of_the_hold` seguram.

`test_aim_drone` falhou uma vez com a máquina carregada (três suítes e um render juntos) e passa
sozinho e na rodada final: teste sensível a tempo, não é desta mudança.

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
