# Controles adicionais: mata e combate desarmado

Este não é o roteiro oficial nem um benchmark de GPU. A mesma cena Hub, personagem, terreno, lógica e entradas são usados, sem reduzir funcionalidades ou gráficos. A sonda foi montada apenas em quatro cópias de QA: base da rodada 2, 21 scripts de A, 13 scripts de B, candidato completo. Todos os 903 scripts de runtime de cada cópia foram conferidos por SHA-256; `changed-runtime.tsv` lista de que lado veio cada arquivo. Referência = código `a9a1d088`; candidato = manifesto congelado `d60aaa32f9f80c2b118c66dcc2e394372fe646ee8e4b887be89b7dbc86891949`.

Uma cena por vez, cores 0–3, mesmos dispositivos headless/Dummy, 60 ticks/s, mesma seed 7 e jogador real. Ciclo: teleportar/esperar o streamer+horizon+árvores distantes, aquece 480 ticks e mais 60 após a espera, mede parada por 480 quadros, corrida por 900 e, depois de retornar ao mesmo ponto e estabilizar, soco/chute por 300. A 1ª versão (controle negativo, `initial-uncontrolled.tsv`) não preservava o local: a candidata voltou à praça durante os 480 ticks de mata parada e começou a correr em (-38,4;0;-13) com 18 alvos, enquanto a base estava junto a (-1280;26;-768) com 42. Antes de medir a posição seguinte não se amostrava o tick exato; a causa morte/X não foi atribuída. O protocolo 2 desloca o ponto diagnóstico em +12 m X/+12 m Z do vértice de quatro chunks e usa a mesma invulnerabilidade de teste da cena oficial da cidade/masmorra (impede dano e dreno de pools), sem remover oponentes. Registra a posição nos limites e deslocamentos maiores que 100m por tick. A sonda falha se o mundo não assentar em 180s. Ordem efetiva registrada do protocolo 2: A/B/B/A/completa/base/base/completa; os dois primeiros registros não controlados não entram na tabela.

O tempo de CPU do processo por quadro agrega todos os threads (user+kernel) obtido em /proc/self/stat, não é time de parede à tela. /proc/self/schedstat distingue tempo de execução e tempo pronto mas esperando do **thread principal**, não de todos os threads. A composição dos grupos e as chaves dos chunks antes/depois de cada etapa estão nos dados brutos. Carga dinâmica, frequência do host e agendamento externo impedem atribuição por uma só amostra.

| N | Variante | Etapa | Parede ms/quadro | CPU processo ms/quadro | Principal esperando ms/quadro | Nós início → fim | Alvos início → fim |
|--:|--|--|--:|--:|--:|--:|--:|
| 10 | full | mata_parado | 3.735 | 4.812 | 0.024 | 72239 → 72270 | 46 → 46 |
| 10 | full | mata_correndo | 4.680 | 11.856 | 0.061 | 72270 → 76181 | 46 → 48 |
| 10 | full | soco_e_chute | 3.850 | 4.800 | 0.103 | 76400 → 76400 | 48 → 48 |
| 3 | A | mata_parado | 3.785 | 4.812 | 0.002 | 72215 → 72208 | 43 → 43 |
| 3 | A | mata_correndo | 5.070 | 14.789 | 0.021 | 72208 → 73921 | 43 → 46 |
| 3 | A | soco_e_chute | 5.001 | 5.833 | 0.009 | 75927 → 75927 | 46 → 46 |
| 4 | B | mata_parado | 3.795 | 4.625 | 0.055 | 72186 → 72252 | 44 → 44 |
| 4 | B | mata_correndo | 5.022 | 14.244 | 0.110 | 72252 → 72671 | 44 → 43 |
| 4 | B | soco_e_chute | 3.897 | 4.700 | 0.019 | 74505 → 74505 | 46 → 46 |
| 5 | B | mata_parado | 3.711 | 4.729 | 0.021 | 72275 → 72305 | 45 → 45 |
| 5 | B | mata_correndo | 4.516 | 10.022 | 0.032 | 72305 → 74662 | 45 → 48 |
| 5 | B | soco_e_chute | 4.075 | 5.300 | 0.063 | 74672 → 74674 | 48 → 48 |
| 6 | A | mata_parado | 3.978 | 5.250 | 0.053 | 72169 → 72170 | 43 → 43 |
| 6 | A | mata_correndo | 5.075 | 13.167 | 0.050 | 72170 → 75917 | 43 → 46 |
| 6 | A | soco_e_chute | 3.952 | 5.100 | 0.084 | 76189 → 76189 | 46 → 46 |
| 7 | full | mata_parado | 4.073 | 4.833 | 0.011 | 72206 → 72265 | 43 → 43 |
| 7 | full | mata_correndo | 5.177 | 11.589 | 0.065 | 72265 → 75004 | 43 → 46 |
| 7 | full | soco_e_chute | 3.866 | 4.733 | 0.034 | 75007 → 75005 | 46 → 46 |
| 8 | base | mata_parado | 3.499 | 4.062 | 0.029 | 72174 → 72231 | 45 → 45 |
| 8 | base | mata_correndo | 4.982 | 13.656 | 0.029 | 72231 → 72664 | 45 → 44 |
| 8 | base | soco_e_chute | 3.932 | 5.233 | 0.071 | 74779 → 74780 | 48 → 48 |
| 9 | base | mata_parado | 3.382 | 4.062 | 0.028 | 72210 → 72242 | 45 → 45 |
| 9 | base | mata_correndo | 4.577 | 11.511 | 0.052 | 72242 → 74522 | 45 → 44 |
| 9 | base | soco_e_chute | 3.611 | 4.900 | 0.066 | 74593 → 74593 | 47 → 47 |

### Comparações entre variantes

Cada número é a média das repetições da variante que terminaram, sem escolher o melhor. Razões A/base e B/base observam cada conjunto isolado; completa/A e completa/B verificam o outro conjunto numa base já otimizada. Os pares compartilham o roteiro e composição macroscópica; verificar sempre os snapshots em `samples.tsv`.

| Etapa | Métrica | Base | Só A | Só B | Completa | Completa / base |
|--|--|--:|--:|--:|--:|--:|
| mata_parado | wall_frame_ms | 3.441 | 3.881 | 3.753 | 3.904 | +13.5% |
| mata_parado | wall_p99_ms | 8.845 | 10.549 | 9.201 | 9.365 | +5.9% |
| mata_parado | process_total_ms_frame | 4.062 | 5.031 | 4.677 | 4.823 | +18.7% |
| mata_parado | physics_phase_ms | 1.948 | 2.324 | 2.169 | 2.239 | +14.9% |
| mata_parado | main_ready_wait_ms_frame | 0.028 | 0.028 | 0.038 | 0.018 | -37.2% |
| mata_correndo | wall_frame_ms | 4.780 | 5.072 | 4.769 | 4.928 | +3.1% |
| mata_correndo | wall_p99_ms | 12.736 | 11.735 | 11.175 | 13.540 | +6.3% |
| mata_correndo | process_total_ms_frame | 12.583 | 13.978 | 12.133 | 11.722 | -6.8% |
| mata_correndo | physics_phase_ms | 2.612 | 2.706 | 2.601 | 2.680 | +2.6% |
| mata_correndo | main_ready_wait_ms_frame | 0.040 | 0.035 | 0.071 | 0.063 | +55.9% |
| soco_e_chute | wall_frame_ms | 3.772 | 4.476 | 3.986 | 3.858 | +2.3% |
| soco_e_chute | wall_p99_ms | 9.998 | 11.973 | 10.520 | 9.812 | -1.9% |
| soco_e_chute | process_total_ms_frame | 5.067 | 5.467 | 5.000 | 4.767 | -5.9% |
| soco_e_chute | physics_phase_ms | 2.353 | 2.564 | 2.388 | 2.217 | -5.8% |
| soco_e_chute | main_ready_wait_ms_frame | 0.069 | 0.047 | 0.041 | 0.068 | -0.7% |

Número de sessões completas: 8/8. Os 3 trechos totalizam 1.680 quadros por sessão.

### Pareamento de estado e limites

Antes de atribuir o efeito a um patch, a tabela testa se base e completa oferecem o mesmo trabalho nos dois limites do trecho. Igualdade estrutural exige chaves de chunks, contagem de tiles distantes, espécie e quantidade de criaturas, número de alvos e destroços idênticos. Não basta ser a mesma coordenada ou seed. Deslocamento acima de 100m por tick aparece no log da sonda protegida.

| Trecho | Combinações base/completa | Mesmas chaves de chunks iniciais | Assinaturas iguais no início | Assinaturas iguais nas duas pontas |
|---|---:|---:|---:|---:|
| mata_parado | 4 | 4 | 0 | 0 |
| mata_correndo | 4 | 4 | 0 | 0 |
| soco_e_chute | 4 | 0 | 0 | 0 |

Nota sobre o controle negativo: a candidata efetivamente retornou da mata à posição de reaparecimento no hub, no intervalo dos 480 ticks da fase parada. O teste não registrava o tick exato nem pontos de vida antes dessa mudança, logo não distingue morte de outro evento. A comparação da corrida desse par foi invalidada antes do cálculo de médias.
A proteção contra dano do protocolo 2 é exclusivamente diagnóstica. Um percurso com mesma posição inicial mas fauna, interações ou destino diferentes não comprova regressão de um lote de scripts. As comparações de áreas estáticas e as de microoperações com resultados idênticos têm metodologia separada.
