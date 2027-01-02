# Atribuição R3 das sete etapas — contagem de execução, não medição de FPS

Objetivo: distinguir o sinal bruto de maior tempo das sete etapas já selecionadas por igualdade dos seis campos de estado do painel global, da execução efetiva das cinco rotinas/arquivos alterados da R3. Este controle não substitui o A/B oficial nem a regra de parada da série.

**Método:** duas cópias de QA independentes, R2 runtime 9372723c e R3 runtime 3413e50d, instrumentadas apenas em fire_cells.gd, fireball.gd, fireball_levels.gd, fireball_trail.gd e fireball_charge_burn.gd; os demais 898 scripts de runtime de features/core/world em cada QA foram conferidos byte a byte contra seu original. Contadores estáticos protegidos por Mutex (FireCells pode rodar em worker). Em painel.gd a captura é imediatamente antes/depois dos quadros do laço _record, e a diferença do último fim até o início da etapa seguinte é registrada como preparo. Só --routes=vila,largo,canal,viaduto, sete etapas. Godot 4.7.2 oficial, headless, render-thread safe, audio Dummy, fixed-fps 60, afinidade CPU0–2, nice +15, um processo de atribuição por vez. Executado em paralelo à validação funcional em núcleos 4–8; **não usar tempos desses processos como benchmark**, nenhuma GPU externa.
 
Os contadores medem o corpo efetivamente mudado: avanço de células, cálculo de vizinho, decisão de espalhar, cálculo de amostra do acendimento antes/depois do guard; avaliação do azul/cor dentro de Fireball.set_charge (não todo _process); entradas comparadas nos dois contadores de nível; passagens/entradas do grupo relevante em cada construtor. Não atribuímos toda a execução genérica de frame, outras ações de magia ou desenho a esses cinco arquivos.

## Contagens por etapa

| Etapa | Quadros R2/R3 | Chamadas/cálculos no preparo R2 | No preparo R3 | Nos quadros R2 | Nos quadros R3 |
|---|---:|---|---|---|---|
| vila | 360/360 | ball_blue_evals_in_charge: 3, ball_glow_evals_in_charge: 2, ball_set_charge: 1, levels_unlock_calls: 2, levels_unlock_entries: 10 | ball_blue_evals_in_charge: 1, ball_glow_evals_in_charge: 1, ball_set_charge: 1, levels_unlock_calls: 2, levels_unlock_entries: 10 | 0 (todas) | 0 (todas) |
| largo_andando | 64/64 | 0 (todas) | 0 (todas) | 0 (todas) | 0 (todas) |
| largo_parado | 360/360 | 0 (todas) | 0 (todas) | 0 (todas) | 0 (todas) |
| canal_andando | 485/485 | 0 (todas) | 0 (todas) | 0 (todas) | 0 (todas) |
| canal_parado | 360/360 | 0 (todas) | 0 (todas) | 0 (todas) | 0 (todas) |
| viaduto_andando | 760/760 | 0 (todas) | 0 (todas) | 0 (todas) | 0 (todas) |
| viaduto_parado | 360/360 | 0 (todas) | 0 (todas) | 0 (todas) | 0 (todas) |

Cada valor é delta de execução, não tempo. As capturas cumulativas pré/pós e os estados observados pela sonda acompanham o JSON; nomes/quadros seguem o roteiro original das sete etapas. A primeira coluna de preparo inclui o arranque do processo; nas seguintes inclui espera de carregamento/chegada e ações entre os _record. O roteiro reduzido não reproduz a ordem de visitas e histórico de simulação de todas outras 16 etapas do painel global; portanto a evidência é das sete rotas controladas, não de todos os históricos possíveis do jogo.

## Controle positivo

A ação verdadeira FireballSpell.begin_charge/190 passos/release do herói, e em seguida avanço da grade real FireGrid com 5 tiques, em cenário focal de chão físico, sem GPU. A grade é acesa explicitamente para testar as operações de propagação; o controle não pretende reproduzir uma área de mundo com WildsScars. As consultas de construção encontram o grupo real (dois membros da árvore do fixture). O número de chamadas fora dos tiques controlados pode variar pela ordem de agendamento do prewarm/lançamento; a instrumentação registra as chamadas realmente feitas.

| Contador no positivo | R2 | R3 |
|---|---:|---:|
| ball_set_charge | 199 | 198 |
| ball_set_charge_positive | 190 | 190 |
| ball_blue_evals_in_charge | 597 | 198 |
| ball_glow_evals_in_charge | 398 | 198 |
| levels_unlock_calls | 1435 | 1435 |
| levels_unlock_entries | 7175 | 7175 |
| levels_reached_calls | 222 | 218 |
| levels_reached_entries | 1110 | 1090 |
| trail_ctor | 1 | 1 |
| trail_impact_passes | 2 | 1 |
| trail_impact_members | 4 | 2 |
| charge_burn_ctor | 1 | 1 |
| charge_burn_impact_passes | 2 | 1 |
| charge_burn_impact_members | 4 | 2 |
| fire_burn_calls | 575 | 575 |
| fire_burn_spread | 83 | 83 |
| fire_burn_no_spread | 492 | 492 |
| fire_burn_neighbor_math | 575 | 83 |
| fire_light_calls | 196 | 196 |
| fire_light_guard_reject | 75 | 75 |
| fire_light_sample_math | 196 | 121 |

**Resultado de atribuição:** todos os contadores de código realmente alterado deram zero durante os quadros medidos das sete etapas nas duas revisões. Os tempos brutos do A/B global continuam registrados (incluindo as cinco etapas mais lentas), mas não demonstram regressão causal desses corpos: não há trabalho executado neles durante o trecho observado. O controle positivo mostra que os mesmos contadores registram trabalho quando a magia é de fato usada, inclusive a remoção real dos cálculos do caso rejeitado e da avaliação redundante de cor. Se houve chamada no preparo, ela está separada, não atribuída à janela medida. Não reivindicar ganho de FPS; o painel global permanece como medição independente.

## Contexto de equivalência dos cenários

| Etapa | Campos iguais R2/R3 (dos 12: 6 antes + 6 depois) | Campos iguais R2 reduzida/oficial A1 | Nós R2 reduzida antes/depois | Nós R3 reduzida antes/depois |
|---|---:|---:|---:|---:|
| vila | 10/12 | 12/12 | 65946/65946 | 65958/65965 |
| largo_andando | 12/12 | 10/12 | 53003/53007 | 53003/53007 |
| largo_parado | 12/12 | 10/12 | 53007/53007 | 53007/53007 |
| canal_andando | 11/12 | 9/12 | 52896/52958 | 52896/52959 |
| canal_parado | 11/12 | 9/12 | 52958/52959 | 52959/52959 |
| viaduto_andando | 11/12 | 9/12 | 67204/68962 | 67204/68874 |
| viaduto_parado | 11/12 | 9/12 | 68962/69189 | 68874/69189 |

A instrumentação observa exatamente as chamadas dos quadros visitados. Onde esses campos não coincidem, não se deve tratar a sonda como repetição exata de toda a carga do painel original; ela discrimina execução, não estabelece equivalência de trajetórias nem estende zero chamadas a outros cenários.

Fontes: counters.gd, instrument.py, positive.gd, positive.tscn, arquivos instrumentados R2/R3 e seus hashes em hashes.json; dados contagem-rotinas.json. Nenhum arquivo desses pertence ao runtime entregue.

Os dois painéis de contagem saíram com exit 0 e zero SCRIPT ERROR; ambos registraram os mesmos 15 diagnósticos de liberação de recursos/RIDs e um aviso ObjectDB no fechamento do motor Dummy. Os logs brutos estão preservados localmente. A validação funcional integral independente não foi substituída por essas execuções.
