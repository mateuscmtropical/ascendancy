# Passagem de bastão: Telas

Ramo: `telas/morte-nivel-inventario`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P13 morte do boneco; P14 subida de nível; P15 inventário (três zonas com o herói no meio); aviso de saque (loot) ancorado
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~02:15 UTC, rodada 2 da nuvem)
- O dono ainda não respondeu às perguntas (relatório P13/P14/P15 sem resposta). Seguem abertas:
  1. P13: texto 'YOU FELL' ou 'YOU ARE SLAIN' / 'FALLEN' / 'THE LIGHT FADES'?
  2. P13: câmera lenta do golpe final (KILL_SLOW_SECONDS 0,5 s a 0,3x, alonga a morte em 0,35 s; 0 desliga) e RESPAWN_SECONDS 3,0 (Elden Ring ~3 s de frase).
  3. P14: visual do painel de nível; POINTS_PER_LEVEL 1 e POINT_GROWTH 1,25 (números do Claude, dono não escolheu).
  4. Aviso de saque: CORNER_MARGIN 48x64 px (número do Claude, dono não escolheu).
- Conserto novo (4f60666e): o cartão escolhido continuava com a marca dourada 'New' (a marca saía só dos dados, o cartão só perdia na próxima montagem da grade). Visto no print `--view=bag` (Knight's Longsword escolhida e ainda 'New'). `ItemCard.clear_new()` + `InventoryScreen.shows_new(item)`; teste `test_a_new_piece_is_marked_until_it_is_chosen` agora confere o cartão e falha sem o conserto.
- SIGILL do `--view=bag` (Xvfb, Compatibility/GLES3 por software, porque o Vulkan não tem VK_KHR_surface aqui): é intermitente e NÃO depende de travar nem de escolher. Medido, 6 rodadas cada: original 2/6 caem; sem travar 1/6; sem escolher 2/6; só as 6 armas a mais 1/6; com `driver/threads/thread_model=1` (override.cfg temporário, apagado) 0/6. `--view=inventory`, `hud` e `loot` 0/4 cada. O erro é `FATAL: Index p_index = 0 is out of bounds (size() = 0)` em `cowdata.h:197`, numa thread do motor (backtrace sem símbolos). Conclusão provável: corrida da thread de desenho (`thread_model=2`) quando vários SubViewports de ícone (`ItemIcons.icon_for`, um por item, UPDATE_ONCE, mundo próprio) nascem no mesmo quadro. Não sei se acontece no Forward+/Vulkan do PC: não mudei código do jogo por isso.
- Observações dos prints (decisão visual, não mexi): (a) atrás do herói do meio aparece o mundo de verdade num retângulo duro (no palco, o bloco azul e a grama), e o retângulo opaco esconde os cantos redondos da placa (`HeroDoll`, `_figure.transparent_bg = false`); (b) na vista `hud` com estamina gasta só aparecem vida e mana (a estamina pode já ter voltado aos 3,5 s do print; não conferido).

## Próximo passo
- Na nuvem não há mais código desta frente sem resposta do dono. Rodada 3: (a) se o dono respondeu (relatório P13/P14/P15), aplicar; (b) se não, conferir a observação (b) acima com `--shot-delay=1` na vista `hud` e, se a estamina não aparecer gasta, achar a causa no `VitalsHud`; escrever a linha no registro e terminar.
- No PC do dono: rodar `inventory_shots --view=bag` umas 10 vezes no Forward+ (se cair, o conserto é espalhar a criação dos ícones por quadros em `ItemIcons`); gravar `--view=bag` e `--view=loot` (loot com `--shot-delay` até ~2 s, aos 4 s a pilha já sumiu) e revisão cega; decidir (a) do fundo do herói.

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
