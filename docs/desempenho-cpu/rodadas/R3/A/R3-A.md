# Rodada 3: revisão dos 15 domínios de mundo

### R3: propagação de fogo no terreno

Godot 4.7.2, mesma máquina e parâmetros. Quatro processos na ordem R2–R3–R3–R2, cinco amostras por processo; mediana de cada processo, depois média das duas medianas por revisão. Valores de lotes de trabalho CPU, não FPS. Redução de tempo aparece com sinal positivo.

| Ensaio com Godot 4.7.2 | Antes | Depois | Ganho de CPU (%) |
|---|---:|---:|---:|
| Fogo: 55 tiques, propagação raríssima | 31,719 ms | 20,939 ms | +33,99% |
| Fogo: 55 tiques, propagação comum | 92,742 ms | 75,072 ms | +19,05% |
| Fogo: 55 tiques, propagação intensa | 143,643 ms | 134,750 ms | +6,19% |
| Fogo: 80.000 tentativas fora da grade | 35,153 ms | 33,184 ms | +5,60% |
| Fogo: 80.000 tentativas sem vigor | 38,307 ms | 35,362 ms | +7,69% |
| Fogo: 2.304 ignições válidas | 43,323 ms | 43,499 ms | -0,41% (sem ganho comprovado no controle) |

Os quatro processos deram os mesmos estados, ordem dos sorteios, segundos restantes e máscara de queima. O controle cruzado com uma cópia sem nenhuma mudança não confirmou regressão nas ignições válidas (no ensaio isolado houve diferença de 0,176 ms em 2.304 ignições). Os casos negativos ficam visíveis acima e não são anunciados como ganhos.  Nenhuma distância, anel, cadência de atualização, colisão ou regra de propagação mudou.

**Seis ensaios históricos, nos mesmos nomes e ordem.** As seis rotinas não mudaram nesta rodada.

| Ensaio com Godot 4.7.2 | Antes | Depois | Ganho de CPU (%) |
|---|---:|---:|---:|
| Carregar chunks na entrada da vila (CPU) | Sem alteração | Sem alteração | — |
| Carregar chunks em campo/na rota de corrida (CPU) | Sem alteração | Sem alteração | — |
| Skyline, 265 malhas: buffer empacotado | Sem alteração | Sem alteração | — |
| Upload de malha do skyline na thread principal, p95 | Sem alteração | Sem alteração | — |
| Fortaleza: construir e entrar na árvore | Sem alteração | Sem alteração | — (protótipo retirado) |
| Busca e criação do acostamento mais carregado, p95/p99 | Sem alteração | Sem alteração | — |

**Protótipos fora do PR, sem ganho atribuído:** não foram publicados a consulta de prontidão das árvores distantes, a sincronização/sonda de água das crateras e a seleção de luzes da fortaleza. Os três arquivos do jogo e seus testes originais estão iguais à R2. A montagem exploratória da fortaleza foi de 196,663 para 192,541 ms apenas no protótipo; no candidato entregue esta rotina não mudou.

O mapa de queima de 192 × 192 pixels, após 12 tiques, saiu idêntico nos dois estados (36.864/36.864 pixels). É uma projeção técnica de CPU, não uma captura do jogo, nem prova de FPS ou VRAM.

O inventário se encontra em [revisao.tsv](revisao.tsv); [pares.tsv](pares.tsv) contém os resultados brutos por processo e [controle.tsv](controle.tsv) as medições em um mesmo processo. Estes arquivos distinguem nas tabelas as rotinas entregues das investigações retiradas. A medição geral e o resultado da suíte do candidato efetivo são registrados separadamente no fechamento.

| Máscara térmica real, após 12 tiques | R2 | R3 |
|---|---|---|
| Fogo no terreno | ![R2](fogo-R2.png) | ![R3](fogo-R3.png) |

As entradas são um terreno de 48×48 células, RNG fixo e a mesma sequência de ignições. A sonda [sonda.gd.txt](sonda.gd.txt) chama o runtime instalado, não substitui o código do jogo. Rode na mesma máquina Linux com Godot 4.7.2, afinidade 4–8 e driver Dummy para áudio. Em cada checkout, referencie a sonda em um Node em uma cena dedicada e execute com `--headless --render-thread safe --audio-driver Dummy`. As medições brutas originais podem incluir experimentos que não entraram no candidato final; seus resultados não justificam nenhum ganho no PR. Não houve ensaio de RTX 3060/Forward+.
