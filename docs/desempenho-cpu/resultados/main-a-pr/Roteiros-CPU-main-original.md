# Roteiros do jogo: CPU interna, sem GPU

**Progresso das medições:** 8/8 processos terminados; 108 observações de etapa. Base de referência: `88ebe2fe28b1f1f4fc85153c85dffa993a10cea8` (main de origem do PR, 903 scripts de runtime conferidos por SHA de conteúdo Git; ativos de QA idênticos); candidato: manifesto `d60aaa32f9f80c2b118c66dcc2e394372fe646ee8e4b887be89b7dbc86891949`. Resultados da árvore congelada, sem editar o jogo nem os roteiros e sem mesclar o PR.

Godot 4.7.2 oficial, modo headless, áudio Dummy, passo de simulação fixo a 1/60 s; sem janela ou GPU. Uma cena por vez, afinidade Linux 0–3 na mesma máquina, diretório de usuário novo em cada execução, sem importar dados da outra rodada. Suíte de testes em núcleos 4–8 em parte da coleta; memória, caches e máquina compartilhados. A ordenação ABBA reduz, mas não remove, deriva da máquina. Amostra pequena; nenhum intervalo de confiança extrapolado.

Os roteiros exercitam o jogo e seus assets, não uma máquina RTX. Os tempos abaixo são de quadros **sem renderização**. Não são FPS do jogo renderizado, VRAM ou prova de paridade visual. RSS é memória do processo, não VRAM. Sinais visuais de igualdade e limitações de assets estão no relatório independente.

## Mundo e ações

`tests/shots/headless_bench.tscn`, cenário e seed 7 do repositório; contagem fixa de quadros em cada etapa. O p99 é calculado a partir das durações medidas do quadro, não do contador de FPS. A soma ponderada abaixo usa a duração total das 10 etapas dividida pelo número de quadros.

- 1 base: 5.874 ms/quadro (6240 quadros; média ponderada).
- 2 candidate: 5.725 ms/quadro (6240 quadros; média ponderada).
- 3 candidate: 5.213 ms/quadro (6240 quadros; média ponderada).
- 4 base: 6.090 ms/quadro (6240 quadros; média ponderada).

**Resultado observado no mundo:** 5.982 → 5.469 ms (-8.6%); mais rápido em todas as combinações observadas. Comparações A→B e B→A, respectivamente: -2.5% e -14.4%.

Cada célula de tempo é a média dos dois valores de cada lado quando ambos existem (uma rodada por lado enquanto o relatório for parcial). Menos ms é melhor. Colunas Δ1/Δ2: variação do primeiro e segundo pares; “—” indica dado ainda indisponível.

| Local/ação | Média A → B (ms) | p99 A → B (ms) | Δ1 | Δ2 |
|---|---:|---:|---:|---:|
| vila | 3.54 → 2.87 | 7.97 → 7.54 | -16.2% | -21.9% |
| morro | 3.44 → 3.17 | 10.04 → 7.70 | -11.0% | -4.2% |
| mata_parado | 4.94 → 4.03 | 14.50 → 12.38 | -16.7% | -19.8% |
| mata_correndo | 5.72 → 5.58 | 14.25 → 13.99 | -4.3% | -0.3% |
| soco_e_chute | 4.69 → 4.21 | 11.15 → 9.42 | +0.2% | -20.8% |
| corte | 5.76 → 5.11 | 14.72 → 12.80 | -29.5% | +12.2% |
| bola_de_fogo | 6.15 → 6.04 | 16.42 → 14.93 | +14.5% | -17.5% |
| explosao_carga | 7.87 → 6.60 | 21.22 → 19.61 | +4.6% | -32.2% |
| explosao_estouro | 8.39 → 8.34 | 25.42 → 25.14 | +2.3% | -3.7% |
| explosao_depois | 5.30 → 5.12 | 13.98 → 15.32 | -4.1% | -2.6% |

## Cidade de Glasshaven e masmorra das Armaduras Vivas

`tests/shots/place_bench.tscn`: quatro percursos em Glasshaven e cinco na masmorra, incluindo a luta no trono. Nos oito trajetos mede caminhada e parada; no trono também mede uma luta parada, totalizando 17 subetapas. O próprio roteiro mede por duração de **relógio**, logo não há promessa de igual quantidade de ticks entre processos. Ele imprime taxa mediana inteira e taxa média dos 5% de quadros mais lentos: os tempos abaixo são os recíprocos **aproximados**, não p99/contagem de engasgos.


Cada célula de tempo é a média dos dois valores de cada lado quando ambos existem (uma rodada por lado enquanto o relatório for parcial). Menos ms é melhor. Colunas Δ1/Δ2: variação do primeiro e segundo pares; “—” indica dado ainda indisponível.

| Local/ação | Mediana aprox. A → B (ms) | 5% piores aprox. A → B (ms) | Δ1 | Δ2 |
|---|---:|---:|---:|---:|
| rua_andando | 2.38 → 2.35 | 6.69 → 6.33 | +2.2% | -4.6% |
| rua_parado | 2.38 → 2.35 | 5.15 → 5.60 | +2.4% | -4.4% |
| avenida_andando | 2.99 → 2.99 | 9.66 → 9.02 | -1.2% | +1.5% |
| avenida_parado | 3.03 → 2.96 | 6.47 → 5.67 | -2.1% | -2.3% |
| largo_andando | 2.61 → 2.41 | 5.73 → 4.88 | +0.2% | -14.2% |
| largo_parado | 2.39 → 2.34 | 5.86 → 6.42 | +4.9% | -9.1% |
| canal_andando | 2.45 → 2.36 | 6.59 → 6.04 | +0.0% | -7.0% |
| canal_parado | 2.43 → 2.28 | 6.13 → 4.75 | -8.7% | -3.3% |
| entrada_andando | 2.87 → 2.77 | 10.24 → 9.66 | -6.6% | -0.3% |
| entrada_parado | 3.06 → 2.94 | 7.51 → 5.89 | -11.0% | +3.6% |
| praca_das_armas_andando | 4.46 → 4.41 | 14.64 → 14.30 | +1.8% | -4.3% |
| praca_das_armas_parado | 3.65 → 3.28 | 10.30 → 5.77 | -17.4% | -1.0% |
| viaduto_andando | 3.16 → 3.05 | 10.73 → 9.35 | -4.6% | -2.4% |
| viaduto_parado | 3.21 → 3.19 | 8.75 → 6.81 | +0.0% | -1.3% |
| sala_do_trono_andando | 3.41 → 3.33 | 13.79 → 14.15 | -7.4% | +3.3% |
| sala_do_trono_parado | 3.54 → 3.47 | 9.53 → 11.20 | -6.5% | +2.8% |
| luta_do_trono | 3.41 → 3.26 | 9.35 → 8.62 | -2.4% | -6.6% |

## Condições e dados brutos

| Processo | Etapas | Tempo total, incluindo carga (s) | Pico RSS (MiB) | Script errors |
|---|---:|---:|---:|---:|
| places-1-base | 17 | 300.8 | 2714.2 | 0 |
| places-2-candidate | 17 | 280.2 | 2709.2 | 0 |
| places-3-candidate | 17 | 275.2 | 2695.0 | 0 |
| places-4-base | 17 | 303.2 | 2703.6 | 0 |
| world-1-base | 10 | 198.1 | 2684.2 | 0 |
| world-2-candidate | 10 | 176.1 | 2755.9 | 0 |
| world-3-candidate | 10 | 171.1 | 2719.1 | 0 |
| world-4-base | 10 | 202.7 | 2657.9 | 0 |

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

- world-1-base: vila: `BENCH not settled after 45 s (streamer=false horizon=true far_trees=false)`; morro: `BENCH not settled after 45 s (streamer=false horizon=true far_trees=true)`; mata_parado: `BENCH not settled after 45 s (streamer=false horizon=true far_trees=true)`.
- world-2-candidate: vila: `BENCH not settled after 45 s (streamer=true horizon=true far_trees=false)`.
- world-3-candidate: nenhum timeout de carregamento registrado.
- world-4-base: vila: `BENCH not settled after 45 s (streamer=false horizon=true far_trees=false)`; morro: `BENCH not settled after 45 s (streamer=false horizon=true far_trees=true)`; mata_parado: `BENCH not settled after 45 s (streamer=false horizon=true far_trees=true)`.

Qualquer trecho com timeout não caracteriza estado equivalente de streaming. Os resultados devem ser lidos junto à dispersão e às contagens de nós. A aprovação da otimização global não decorre dos microbenchmarks.
