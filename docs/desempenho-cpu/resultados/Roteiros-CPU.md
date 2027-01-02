# Roteiros do jogo: CPU interna, sem GPU

**Progresso das medições:** 8/8 processos terminados; 108 observações de etapa. Base de referência: `a9a1d088`; candidato: manifesto `d60aaa32f9f80c2b118c66dcc2e394372fe646ee8e4b887be89b7dbc86891949`. Resultados da árvore congelada, sem editar o jogo nem os roteiros e sem mesclar o PR.

Godot 4.7.2 oficial, modo headless, áudio Dummy, passo de simulação fixo a 1/60 s; sem janela ou GPU. Uma cena por vez, afinidade Linux 0–3 na mesma máquina, diretório de usuário novo em cada execução, sem importar dados da outra rodada. Suíte de testes em núcleos 4–8 em parte da coleta; memória, caches e máquina compartilhados. A ordenação ABBA reduz, mas não remove, deriva da máquina. Amostra pequena; nenhum intervalo de confiança extrapolado.

Os roteiros exercitam o jogo e seus assets, não uma máquina RTX. Os tempos abaixo são de quadros **sem renderização**. Não são FPS do jogo renderizado, VRAM ou prova de paridade visual. RSS é memória do processo, não VRAM. Sinais visuais de igualdade e limitações de assets estão no relatório independente.

## Mundo e ações

`tests/shots/headless_bench.tscn`, cenário e seed 7 do repositório; contagem fixa de quadros em cada etapa. O p99 é calculado a partir das durações medidas do quadro, não do contador de FPS. A soma ponderada abaixo usa a duração total das 10 etapas dividida pelo número de quadros.

- 1 base: 6.114 ms/quadro (6240 quadros; média ponderada).
- 2 candidate: 6.579 ms/quadro (6240 quadros; média ponderada).
- 3 candidate: 6.177 ms/quadro (6240 quadros; média ponderada).
- 4 base: 6.530 ms/quadro (6240 quadros; média ponderada).

**Resultado observado no mundo:** 6.322 → 6.378 ms (+0.9%); os valores se sobrepõem. Comparações A→B e B→A, respectivamente: +7.6% e -5.4%.

Cada célula de tempo é a média dos dois valores de cada lado quando ambos existem (uma rodada por lado enquanto o relatório for parcial). Menos ms é melhor. Colunas Δ1/Δ2: variação do primeiro e segundo pares; “—” indica dado ainda indisponível.

| Local/ação | Média A → B (ms) | p99 A → B (ms) | Δ1 | Δ2 |
|---|---:|---:|---:|---:|
| vila | 3.45 → 3.78 | 9.84 → 8.97 | +30.6% | -7.7% |
| morro | 3.69 → 3.61 | 10.21 → 10.02 | -8.4% | +5.4% |
| mata_parado | 4.68 → 5.17 | 13.04 → 13.75 | +6.8% | +13.9% |
| mata_correndo | 5.85 → 6.08 | 13.66 → 17.65 | +5.1% | +2.6% |
| soco_e_chute | 4.16 → 5.01 | 12.04 → 15.61 | +32.4% | +10.1% |
| corte | 4.93 → 5.11 | 13.82 → 12.44 | +5.5% | +2.2% |
| bola_de_fogo | 8.19 → 7.66 | 29.92 → 20.29 | +4.7% | -17.0% |
| explosao_carga | 8.34 → 7.92 | 26.61 → 22.30 | +1.3% | -10.6% |
| explosao_estouro | 9.74 → 9.63 | 29.89 → 26.41 | +13.6% | -13.7% |
| explosao_depois | 5.30 → 5.78 | 16.01 → 19.64 | +14.2% | +4.3% |

## Cidade de Glasshaven e masmorra das Armaduras Vivas

`tests/shots/place_bench.tscn`: quatro percursos em Glasshaven e cinco na masmorra, incluindo a luta no trono. Nos oito trajetos mede caminhada e parada; no trono também mede uma luta parada, totalizando 17 subetapas. O próprio roteiro mede por duração de **relógio**, logo não há promessa de igual quantidade de ticks entre processos. Ele imprime taxa mediana inteira e taxa média dos 5% de quadros mais lentos: os tempos abaixo são os recíprocos **aproximados**, não p99/contagem de engasgos.


Cada célula de tempo é a média dos dois valores de cada lado quando ambos existem (uma rodada por lado enquanto o relatório for parcial). Menos ms é melhor. Colunas Δ1/Δ2: variação do primeiro e segundo pares; “—” indica dado ainda indisponível.

| Local/ação | Mediana aprox. A → B (ms) | 5% piores aprox. A → B (ms) | Δ1 | Δ2 |
|---|---:|---:|---:|---:|
| rua_andando | 2.52 → 2.42 | 8.18 → 7.68 | -5.5% | -2.7% |
| rua_parado | 2.58 → 2.41 | 6.72 → 6.95 | -6.0% | -7.5% |
| avenida_andando | 3.05 → 3.06 | 13.01 → 12.35 | +0.3% | +0.3% |
| avenida_parado | 3.25 → 3.17 | 12.98 → 10.41 | -7.1% | +2.3% |
| largo_andando | 2.77 → 2.67 | 12.72 → 11.40 | -10.9% | +4.1% |
| largo_parado | 2.69 → 2.50 | 8.35 → 10.16 | -13.3% | -0.8% |
| canal_andando | 2.62 → 2.53 | 12.31 → 8.69 | -2.0% | -4.8% |
| canal_parado | 2.65 → 2.43 | 10.81 → 7.29 | -13.5% | -2.0% |
| entrada_andando | 2.89 → 2.70 | 14.85 → 9.91 | -9.4% | -3.9% |
| entrada_parado | 3.22 → 2.98 | 258.47 → 5.94 | -0.9% | -13.5% |
| praca_das_armas_andando | 4.80 → 4.65 | 30.42 → 14.73 | -5.7% | -0.5% |
| praca_das_armas_parado | 3.53 → 3.85 | 11.32 → 9.90 | +13.2% | +5.0% |
| viaduto_andando | 3.25 → 3.16 | 254.85 → 10.21 | +2.2% | -7.5% |
| viaduto_parado | 3.27 → 3.26 | 39.71 → 7.27 | +3.3% | -3.8% |
| sala_do_trono_andando | 3.61 → 3.38 | 22.73 → 14.10 | -4.5% | -8.3% |
| sala_do_trono_parado | 3.88 → 3.47 | 16.02 → 11.73 | -4.3% | -16.3% |
| luta_do_trono | 3.46 → 3.31 | 15.18 → 10.33 | +0.0% | -8.4% |

## Condições e dados brutos

| Processo | Etapas | Tempo total, incluindo carga (s) | Pico RSS (MiB) | Script errors |
|---|---:|---:|---:|---:|
| places-1-base | 17 | 286.0 | 2662.5 | 0 |
| places-2-candidate | 17 | 277.0 | 2696.5 | 0 |
| places-3-candidate | 17 | 274.5 | 2695.4 | 0 |
| places-4-base | 17 | 439.0 | 2660.3 | 0 |
| world-1-base | 10 | 186.4 | 2719.5 | 0 |
| world-2-candidate | 10 | 173.7 | 2710.7 | 0 |
| world-3-candidate | 10 | 174.3 | 2721.3 | 0 |
| world-4-base | 10 | 188.8 | 2707.9 | 0 |

Em `all-stage-runs.tsv`: cada observação, dispersão entre processos, pior quadro isolado, pior segundo de jogo, fase de física, contagens de nós e de órfãos quando medidas pelo roteiro. O streaming assíncrono pode montar quantidades distintas de nós mesmo com as mesmas entradas, seed e duração simulada: não assumir equalização de carga. Os roteiros cobrem pontos nomeados do mundo e uma masmorra com vários ambientes (não todas as masmorras do jogo).

### Diagnóstico do motor

O processo pode encerrar com código zero e emitir avisos de desligamento. A tabela separa mensagens durante a simulação dos vazamentos de objetos/recursos/RIDs reportados pelo Godot no encerramento. Não conclua que os logs são isentos de erros do motor.

| Processo | Mensagens ERROR/WARNING antes do desligamento* | Mensagens de desligamento* | Mundos estabilizados/sondados |
|---|---:|---:|---:|
| places-1-base | 0 | 16 | 9/9 |
| places-2-candidate | 0 | 16 | 9/9 |
| places-3-candidate | 0 | 16 | 9/9 |
| places-4-base | 0 | 16 | 9/9 |
| world-1-base | 0 | 16 | não informado |
| world-2-candidate | 0 | 16 | não informado |
| world-3-candidate | 0 | 16 | não informado |
| world-4-base | 0 | 16 | não informado |

*Classificação conservadora por mensagem: “at exit”, “still in use”, “PagedAllocator” ou “were leaked”. Demais erros/avisos, se houver, ficam na primeira coluna mesmo que tenham ocorrido ao fechar. O roteiro de mundo só imprime timeout, não o sucesso de cada espera; a trajetória de cidade/masmorra imprime ambos.

### Estado da carga no roteiro do mundo

- world-1-base: vila: `BENCH not settled after 45 s (streamer=true horizon=true far_trees=false)`.
- world-2-candidate: nenhum timeout de carregamento registrado.
- world-3-candidate: nenhum timeout de carregamento registrado.
- world-4-base: nenhum timeout de carregamento registrado.

A primeira vila da base não estava em estado equivalente de vegetação distante. Comparar essa diferença como ganho/perda gráfica ou como teste de carga perfeitamente pareada seria incorreto. Na segunda base e nas duas candidatas não foi registrado timeout. A aprovação da otimização global não decorre dos microbenchmarks nem dessas só duas amostras por lado.

### Anomalias que limitam atribuição

- Na 4ª sessão (base) de cidade/masmorra, o viaduto andando registrou um quadro de **21.266 ms**, durante pressão de memória com GUT e sondas auxiliares ativos na máquina. O valor original foi mantido, mas não pode ser atribuído ao jogo nem usado para vender ganho de piores quadros. Os resultados de piores 5% desse trecho ficam contaminados.
- O comparativo adicional com captura de posição, feito a partir do mesmo ponto original no vértice de quatro chunks, pegou uma troca de cenário dentro da etapa rotulada mata parada: a candidata voltou à praça e começou a corrida fora da floresta. O roteiro oficial não guardou posição por quadro; isso NÃO prova que a mesma troca ocorreu nele, mas impede interpretar diferenças de nós e de custo como regressão do patch sem o controle de posição. Dados e controles adicionais em relatório separado.
- Nas 4 rodadas oficiais de cidade/masmorra, foram medidos 4 × 17 subtrechos em 9 locais. A confirmação da carga consta separadamente em cada log; jogo renderizado e as outras masmorras não foram medidos.
