# Passagem de bastão: Telas

Ramo: `telas/morte-nivel-inventario`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P13 morte do boneco; P14 subida de nível; P15 inventário (três zonas com o herói no meio); aviso de saque (loot) ancorado
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~04:20 UTC, rodada 3 da nuvem — ÚLTIMA; resumo para o dono)
**FEITO nesta frente (código e testes headless verdes; falta o dono ver no PC):**
- P13 morte do boneco: sequência inteira refeita (câmera lenta no golpe final, sino, câmera vira para o corpo, mundo perde a cor, 'YOU FELL' em serifa, preto curto, acorda na última cidade segura). Regras do Elden Ring: moedas ficam no chão num brilho dourado, voltar a 1,5 m devolve, cair de novo antes perde.
- P14 subida de nível: fagulhas e clarão no chão, faixa 'LEVEL UP', quadro com 1 ponto para pôr em vida, mana ou estamina (teclas 1/2/3).
- P15 inventário: três zonas (grade à esquerda, herói no meio com os 7 lugares, painel do item à direita comparando com o vestido), marca 'New' até escolher ou vestir (o cartão perde na hora, 4f60666e), ordenar, limite da bolsa, travar/descartar.
- Aviso de saque preso ao canto de baixo à direita; linha longa cresce para a esquerda, não sai da tela (64403249).
- Rodada 3: a observação (b) "na vista hud a estamina não aparece" NÃO era defeito da HUD: fora de luta a estamina é de graça (`Vitals.stamina_is_free`, pedido do dono), e o palco `tests/shots/inventory_shots.gd` (`_wound_the_hero`) gastava sem pôr o herói em luta. Conserto só no palco: um caçador de mentira (`PlayerCombat.feel_fight`) antes de gastar. A regra já tem teste (`test_vitals_hud.gd`, `test_the_stamina_ring_shows_only_while_spent`).

**Falta gravar/revisar no PC do dono:**
1. `inventory_shots --view=bag` umas 10 vezes no Forward+: no render por software (Xvfb, GLES3) cai com SIGILL em ~2/6, some com `thread_model=1` (0/6). Se cair no PC, o conserto é espalhar a criação dos ícones (`ItemIcons.icon_for`, um SubViewport por item) por quadros.
2. Gravar `--view=bag`, `--view=loot` (loot com `--shot-delay` até ~2 s; aos 4 s a pilha já sumiu) e `--view=hud`, e fazer a revisão cega.
3. Ver os vídeos de P13/P14/P15 já em `Downloads/jogo/` (lista no relatório).

**Perguntas ao dono (sem resposta até 15/12 04:20 UTC):**
1. P13: texto 'YOU FELL', ou 'YOU ARE SLAIN' / 'FALLEN' / 'THE LIGHT FADES'?
2. P13: câmera lenta do golpe final (KILL_SLOW_SECONDS 0,5 s a 0,3x, alonga a morte em 0,35 s; 0 desliga) fica? RESPAWN_SECONDS 3,0 (Elden Ring ~3 s de frase) alonga?
3. P14: o visual do painel de nível está bom? POINTS_PER_LEVEL 1 e POINT_GROWTH 1,25 (números do Claude, dono não escolheu).
4. Aviso de saque: CORNER_MARGIN 48x64 px (número do Claude, dono não escolheu).
5. Inventário: atrás do herói do meio aparece o mundo de verdade num retângulo duro, que esconde os cantos redondos da placa (`HeroDoll`, `_figure.transparent_bg = false`). Fundo transparente, cor chapada, ou manter?

## Próximo passo
- A frente acabou na nuvem: só espera o dono (perguntas acima) e a gravação no PC. Quem pegar depois: aplicar as respostas; se o `--view=bag` cair no Forward+, espalhar os ícones por quadros em `ItemIcons`.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 da nuvem — 15/12/2026 00:10–00:45 UTC
- Commits: e49544d3 (gdformat no WIP), 6bc9262d (vistas loot/bag em inventory_shots), 64403249 (aviso de saque não sai da tela, com teste), mais este do bastão/relatório.
- Testes (GUT headless, Godot 4.7.2 Linux): test_inventory 15/15, test_inventory_bag 8/8, test_equipment 18/18, test_level_up_notice 15/15, test_loot_toast 8/8 (era 7, +1 novo), test_player_death 14/14, test_player_combat 18/18, test_outfit_in_game 9/9, test_shop_screen 10/10. Sem erro de script. gdlint zero nos arquivos tocados.
- Pela metade: nada de código. `--view=bag` cai com SIGILL no Xvfb (ver Estado).

### Rodada 2 da nuvem — 15/12/2026 02:00–02:15 UTC
- Commits: 4f60666e (cartão escolhido perde o 'New' na hora, com teste), mais este do bastão/relatório.
- Testes (GUT headless, Godot 4.7.2 Linux): test_inventory 15/15, test_inventory_bag 8/8 (teste reforçado; sem o conserto 7/8, falha 'the chosen card drops the tag at once'), test_equipment 18/18, test_shop_screen 10/10, test_outfit_in_game 9/9, test_inventory_sounds 8/8, test_loot_toast 8/8, test_player_death 14/14, test_level_up_notice 15/15, test_player_combat 18/18. gdlint zero.
- Prints por software (Xvfb 1920x1080): inventory, hud, loot, bag. SIGILL do bag isolado (ver Estado). Pela metade: nada de código.

### Rodada 3 da nuvem — 15/12/2026 03:50–04:25 UTC (última)
- Dono sem resposta. Conferida a observação (b): o anel da estamina não aparecia porque o palco gastava fora de luta (estamina de graça). Commit 063a6dd5 (palco `inventory_shots --view=hud` põe o herói em luta antes de gastar), mais 46c4a906 e este do bastão/relatório.
- Print por software (Xvfb 1920x1080, GLES3) `--view=hud`: o anel aparece gasto (~85%), vida 140/200, mana gasta, XP 0/100. Sem erro.
- Testes (GUT headless, Godot 4.7.2 Linux): test_vitals_hud 5/5, test_vitals 6/6, test_player_combat 18/18, test_player_death 14/14, test_level_up_notice 15/15, test_inventory 15/15, test_inventory_bag 8/8, test_loot_toast 8/8, test_equipment 18/18. Zero erro de script. gdlint zero.
- Pela metade: nada. A frente espera o dono.
