# Atribuição do custo: população controlada

Cada processo repetiu duas vezes a medição de 480 quadros. Tabela separada por método; o perfil adiciona contadores e não se compara diretamente com medições sem instrumentação. A/B por lote: 21 scripts das áreas do mundo contra 13 nas áreas de lógica. O total do processo é usuário + kernel por quadro, somando threads; a coluna de CPU principal exclui espera. A coluna decisões vem do contador já existente do engine de IA: se estiver vazia, o ensaio não o coletou. Esse contador só registra quando a criatura realmente pensa, não cada callback de física.

| Método | Variante | N processos | Parede | p99 | CPU total | CPU principal | Espera principal | Decisões/exposição | Calibração neutra (µs) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| natural-fixed | base | 2 | 4.767 | 7.689 | 5.526 | 4.587 | 0.028 | — | — |
| natural-fixed | full | 2 | 5.365 | 11.956 | 6.250 | 5.145 | 0.064 | — | — |
| ablation | A | 2 | 4.884 | 10.530 | 5.766 | 4.658 | 0.038 | 14947.500 | — |
| ablation | B | 2 | 5.278 | 10.604 | 6.255 | 5.032 | 0.068 | 15090.750 | — |
| profiled | prof-base | 1 | 5.404 | 11.123 | 6.458 | 5.166 | 0.018 | 15244.000 | 1714.250 |
| profiled | prof-full | 1 | 5.510 | 11.771 | 6.365 | 5.322 | 0.038 | 15107.000 | 1694.500 |
| stable-age | age-base | 2 | 5.200 | 11.380 | 6.240 | 4.922 | 0.056 | 15103.750 | 1719.250 |
| stable-age | age-full | 2 | 4.857 | 8.934 | 5.703 | 4.650 | 0.034 | 15072.500 | 1717.000 |
| stable-age/init-RNG | seed-full | 2 | 4.840 | 9.899 | 5.693 | 4.627 | 0.040 | 15345.000 | 1750.250 |
| stable-age/init-RNG | seed-base | 2 | 4.807 | 8.953 | 5.542 | 4.620 | 0.019 | 15345.000 | 1685.625 |

## Perfil das duas árvores

Tempos inclusivos em ms por quadro; **não somar** funções que chamam outras. Chaves ausentes não contam como chamadas. Sem marcadores de funções nos trabalhos do WorkerThreadPool; o tempo total do processo também os inclui.

| Função | Base → completa (ms) | Chamadas médias de cada lado / 480 quadros |
|---|---:|---:|
| creature._physics_process | 1.8485 → 1.8670 | 21600 → 21600 |
| creature._hunt | 0.5515 → 0.5615 | 10947 → 10738 |
| creature_body.follow | 0.3570 → 0.3645 | 16204 → 16067 |
| creature._move_along | 0.2815 → 0.2905 | 12762 → 12650 |
| player_controller._physics_process | 0.2090 → 0.2425 | 480 → 480 |
| creature._keep_apart | 0.2270 → 0.2160 | 15244 → 15107 |
| creature_shape.push_apart | 0.1665 → 0.1545 | 15244 → 15107 |
| creature._stick_to_ground | 0.1525 → 0.1540 | 15244 → 15107 |
| creature_roam.wander | 0.1140 → 0.1230 | 3958 → 4033 |
| old_barrow._physics_process | 0.0710 → 0.0725 | 480 → 480 |
| tower_roc._physics_process | 0.0530 → 0.0590 | 480 → 480 |
| day_night_cycle._process | 0.0465 → 0.0485 | 479 → 479 |
| walking_npc._physics_process | 0.0290 → 0.0410 | 6720 → 6720 |
| footstep_player._physics_process | 0.0260 → 0.0365 | 7200 → 7200 |
| water_wading._physics_process | 0.0315 → 0.0360 | 480 → 480 |
| creature_feud.tick | 0.0340 → 0.0345 | 15244 → 15107 |
| player_combat._physics_process | 0.0305 → 0.0300 | 480 → 480 |
| wilds_streamer._process | 0.0165 → 0.0170 | 479 → 479 |
| creature_feud.seeks | 0.0055 → 0.0055 | 2978 → 3053 |
| player_controller._asked_velocity | 0.0050 → 0.0015 | 480 → 480 |
| tree_crowns.nearest | 0.0050 → 0.0000 | 16 → 16 |
| wilds_streamer.complete_rings | 0.0040 → 0.0040 | 1437 → 1437 |
| creature_feud._nearest | 0.0000 → 0.0000 | 1 → 1 |
| explored_map.reveal_around | 0.0000 → 0.0000 | 16 → 16 |

No controle de idade, o primeiro processo escolhe um único tick futuro após o carregamento, registrado em arquivo. Os demais não ajustam esse alvo à sua velocidade e falham se já o tiverem ultrapassado. Os IDs usados apenas para fase dos 45 atores e desempate de contato são estáveis nas duas cópias diagnósticas, usando a ordem 10–54; os moradores adicionais continuam usando o ID do engine. Nenhuma mudança correspondente é aplicada ao jogo.
