# Passagem de bastão: Armas pesadas em duas mãos

Ramo: `anim/armas-duas-maos`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- A22 clava, machado, maça e adaga em duas mãos (corpo igual ao da espada, cabo curto, segunda mão)
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~02:45 UTC, fim da rodada 2)
- FEITO (70cca9af, rodada 1): cabo longo em clava, machado e maça, `grip_off` `HILT_SPACING` (8,75 cm) abaixo da mão
  direita; adaga só numa mão (ffc7a8c8).
- FEITO (f82f3290, rodada 2): `tools_src/heavy_holds.py` com os 14 clipes `*_Heavy_2H` que `WeaponStyles` já nomeava
  (guarda, descanso, andar, correr, sprint, pulo, pouso; golpes Diagonal, Sweep, Overhead, Smash, Charged, Run e o
  mergulho). A arma fica deitada no ombro direito (punho na frente do ombro, cabo uns 30° acima da horizontal para
  trás, cabeça atrás do ombro) e todo golpe sai de lá; no acerto o tronco vai 6° a mais para a frente e o quadril desce
  4 cm ("o peso puxa"). Tudo número do Claude, dono não escolheu. Cada golpe tem OS MESMOS quadros do `Great_*` que ele
  substitui (tempos do lutador intactos). Ligado em `build_melee_animations.py` (`HOLDS` próprio do gerador).
  Bake: GRIP 0,0 cm em todos os clipes pesados; lâmina no tronco no máximo 1,0 cm (Run/Sprint_Heavy). As linhas
  `ARMS ... FAILED` do bake também aparecem nos clipes de espada antigos (giro do punho esquerdo > 120°): não é dos
  pesados.
- `melee.glb` reassado aqui (bpy 5.2.3). Causa da diferença de md5 achada: o .glb do repositório era de 13/12 19:33 e o
  código mudou depois sem reassar (ombro da segunda mão em `sword_rig.py`, 67ca85d7, 13/12 21:11; saque/guarda em
  `sword_moves.py`, 5624e435, 14/12). Medido com quatérnios sem sinal: só Draw/Sheathe/Sword_Out e família (até 48°) e
  o braço esquerdo dos clipes de duas mãos (até 36°) mudam; os outros 70 clipes ficam abaixo de 0,1°. O .glb novo leva
  essas mudanças junto (eram o que o código pedia).
- Teste novo `tests/unit/test_heavy_clips.gd` (falha sem o bake): clipes presentes, palma esquerda no cabo (< 3 cm),
  mesma duração do golpe de espada, cabo a menos de 20 cm da junta do ombro e cabeça da arma nunca para a frente
  enquanto carregada.
- `test_sword_and_shield` "leaves a trail" falhava 2/2 depois do reassado: o teste segurava o botão e o corte virava o
  carregado aos 0,2 s (igual com o .glb antigo e o novo; passava por sorte do tempo entre quadros). Agora o teste solta
  o botão (f98defd3).
- `fight_shots.gd --weapon=clava|machado|maca` segura as três na pegada do jogo (f8e3525e).
- PRINT NA NUVEM FUNCIONA (descoberto nesta rodada): `xvfb-run -a -s "-screen 0 3840x800x24" ~/gd/Godot... --rendering-driver
  opengl3 --resolution 3840x800 --path . --audio-driver Dummy res://tests/shots/fight_shots.tscn -- --shot-out=<png>
  --camera=FightSide --weapon=machado --animation=melee/Heavy_Smash_2H --seconds=0 --until=1.1 --strip=8`. Conferido
  por mim (só eu, não cego): de lado a clava/machado ficam deitados no ombro com a cabeça atrás; de frente o cabo sobe
  rente à orelha direita; o Smash sobe por cima da cabeça e desce na frente, o Diagonal termina embaixo à esquerda.
  A tira começa no meio da imagem e os últimos corpos saem cortados à direita (o palco centraliza a fila errado com
  essa largura; não mexi).
- Falta: vídeo no jogo e revisão cega no PC (OpenGL por software não vale como prova final).

## Decisões do dono
- 15/12: o dono disse "pode decidir e só me avise depois". Decidido pelo Claude: (1) a adaga NÃO entra em duas mãos (a
  tecla não faz nada; `ItemCatalog.allows_two_hands`, campo `one_hand_only` no catálogo; `WeaponHands._set_grip` e
  `_place_weapons` filtram), como o relatório recomendava; (2) o cabo fica como está (8,5 cm/7 cm embaixo, 8,75 cm entre
  as mãos), a conferir no print do PC. Sem nenhuma arma do jogo usando o `LeftArmGrip` agora: os testes dele ligam o
  modificador à força na adaga (`_player_with_forced_grip` em test_two_hand_weapons) e ele fica pronto para arma futura.

## Próximo passo
1. Rodada 3: conferir no jogo de verdade (cena com o jogador, `WeaponHands` com clava e duas mãos) que `WeaponPoses`
   escolhe os clipes pesados em toda troca (parado, andando, correndo, pulo, golpes do moveset CUT e SMASH) e que a
   mistura guarda -> golpe -> guarda não salta: o combo SMASH começa no `Heavy_Smash_2H` e segue no `Heavy_Sweep_2H`,
   que parte da pose final do Diagonal (mesmo descasamento que os `Great_*` já tinham; medir o salto na troca).
2. Prints por software (comando acima) de Idle/Walk/Run_Heavy_2H e dos golpes em FightFront e FightBehind; olhar se o
   cabo atravessa a cabeça ou o ombro (o bake não mede o cabo contra a cabeça na guarda). Se o print do PC pedir, ajustar
   em `heavy_holds.py` (`HEAVY_ARMS`, `RUN_HEAVY`, `LAND_HEAVY`, `RAISE_TO_SHOULDER`) e reassar: ~3 min pelo bpy, script
   em `~/gd/run/bake.py` (refazer como no Estado da rodada 1). Para iterar rápido: um script que apaga de
   `heavy_holds/sword_holds/sword_moves.CLIPS` e `CARRIED_CLIPS` o que não casa com uma regex antes de `runpy` (o .glb
   sai só com esses; reassar tudo antes do commit). NÃO chamar arquivo de `inspect.py` (sombreia o módulo do Python e o
   bpy aborta com "InitGoogleLogging twice").
3. Para o PC: gravação f_weapons_2h com clava, machado e maça em duas mãos + revisão cega.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026 00:22–00:50 UTC (rotina na nuvem)
- 70cca9af A22: cabo longo em clava, machado e maça, grip_off 8,75 cm abaixo da mão direita (mesmo alcance); geradores
  com `-- nome...`; testes novos `test_the_clip_alone_closes_the_left_palm_on_the_heavy_grips` e as três armas no
  `test_the_swords_have_their_second_grip_where_the_clips_put_the_left_hand` (ambos falham com os .glb antigos).
- Testes: test_two_hand_weapons 11/12 (falha antiga da adaga, pergunta 1); 9 outros arquivos de arma 71/71.
- Pela metade: nada. heavy_holds.py não começado.
- Mesmo dia, depois: dono mandou decidir; adaga só numa mão (commit seguinte), teste `test_the_dagger_stays_in_one_hand`
  (falha sem a correção). Testes: 11 arquivos de arma, todos verdes.

### Rodada 2 — 15/12/2026 02:12–02:45 UTC (rotina na nuvem)
- f82f3290 A22: clipes pesados no ombro (`heavy_holds.py`, 14 clipes, melee.glb reassado, `test_heavy_clips`).
- f8e3525e A22: `fight_shots` segura clava, machado e maça na pegada do jogo.
- f98defd3 teste do rastro toca o ataque em vez de segurar (frágil pelo tempo, não regressão).
- Testes (headless, .glb novo): test_heavy_clips 4/4 (parametrizados), test_heavy_two_hand 7, test_two_hand_clips 9,
  test_two_hand_weapons 13, test_starter_weapons 3, test_two_hand_grip 4, test_weapon_poses 15, test_equipment 17,
  test_weapon_movesets 9, test_weapon_swap 2, test_shield_grips 5, test_sword_moves 15, test_shield_holds 5,
  test_fighter_moves 10, test_blade_edge 1, test_blade_grip 2, test_disney_motion 3, test_melee_clips 1,
  test_sword_and_shield 13: todos verdes.
- Suíte inteira (-gdir tests/unit, teto de 25 min, parou em test_wilds_hull_forge sem chegar ao fim): 2 falhas, nenhuma
  de animação: test_creature_balance `shield_and_dodge... slime group` ("slime guard 4/5 caiu em 42.8 s", IGUAL com o
  melee.glb antigo, conferido; é balanceamento, pergunta de outra frente) e um teste de horário da taverna
  ("tavern_night goes back in the day", 0,7 < 0,78). Rodar a suíte em pedaços na próxima rodada.
