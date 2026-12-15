# Passagem de bastão: Telas

Ramo: `telas/morte-nivel-inventario`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P13 morte do boneco; P14 subida de nível; P15 inventário (três zonas com o herói no meio); aviso de saque (loot) ancorado
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~00:40 UTC, rodada 1 da nuvem)
- O WIP sem teste de c132487d/fadf28b8 (inventário: `ItemMarks`, `ItemStats`, `InventoryStyle`; `LevelUpBanner` separado do `LevelUpNotice`; `CoinStain.drop_at_fall`; aviso de saque no canto de baixo à direita) foi conferido: compila, lint zero, e todos os testes da frente passam (lista no registro). Só precisou de `gdformat` (e49544d3).
- P13, P14, P15 e o aviso de saque: código pronto; nada de código pendente. Todos esperam o dono ver e responder às perguntas abertas:
  1. P13: texto 'YOU FELL' ou 'YOU ARE SLAIN' / 'FALLEN' / 'THE LIGHT FADES'?
  2. P13: câmera lenta do golpe final (KILL_SLOW_SECONDS 0,5 s a 0,3x, alonga a morte em 0,35 s; 0 desliga) e RESPAWN_SECONDS 3,0 (Elden Ring ~3 s de frase).
  3. P14: visual do painel de nível; POINTS_PER_LEVEL 1 e POINT_GROWTH 1,25 (números do Claude, dono não escolheu).
  4. Aviso de saque: CORNER_MARGIN 48x64 px (número do Claude, dono não escolheu).
- Conserto novo desta rodada (64403249): faixa de texto longo do aviso de saque ("Bag full: Knight's Longsword") saía pela borda direita da tela; agora a pilha cresce para a esquerda. Visto num print por software (Xvfb) e conferido depois do conserto; teste novo falha sem a correção.
- Cena de prints nova (6bc9262d): `tests/shots/inventory_shots.tscn -- --view=loot` (pilha do aviso com uma recusa) e `--view=bag` (todas as armas, espada longa travada e escolhida).
- Atenção: `--view=bag` derruba o Godot com sinal 4 (SIGILL) no render por software do Xvfb da nuvem; em `--headless` roda sem erro de script e `--view=inventory` funciona no mesmo Xvfb. Provavelmente o lavapipe com os ícones 3D das armas a mais, mas NÃO confirmado: conferir no PC.

## Próximo passo
- Na nuvem não há mais código a fazer nesta frente sem resposta do dono. A próxima rodada: (a) se o dono respondeu às perguntas acima (procurar no relatório `docs/auditoria/2026-12-09_comparacao.md`, itens P13/P14/P15), aplicar; (b) se não, investigar o SIGILL do `--view=bag` (tirar `choose`/lock/armas uma a uma em `tests/shots/inventory_shots.gd`, `_open_full_bag`) e tirar prints por software (`xvfb-run -a -s "-screen 0 1920x1080x24" godot --audio-driver Dummy --resolution 1920x1080 --path . res://tests/shots/inventory_shots.tscn -- --view=... --shot-out=...`) das outras vistas para caçar defeitos como o do aviso; depois escrever uma linha no registro e terminar.
- No PC do dono: gravar `inventory_shots --view=bag` e `--view=loot` e revisão cega.

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 da nuvem — 15/12/2026 00:10–00:45 UTC
- Commits: e49544d3 (gdformat no WIP), 6bc9262d (vistas loot/bag em inventory_shots), 64403249 (aviso de saque não sai da tela, com teste), mais este do bastão/relatório.
- Testes (GUT headless, Godot 4.7.2 Linux): test_inventory 15/15, test_inventory_bag 8/8, test_equipment 18/18, test_level_up_notice 15/15, test_loot_toast 8/8 (era 7, +1 novo), test_player_death 14/14, test_player_combat 18/18, test_outfit_in_game 9/9, test_shop_screen 10/10. Sem erro de script. gdlint zero nos arquivos tocados.
- Pela metade: nada de código. `--view=bag` cai com SIGILL no Xvfb (ver Estado).
