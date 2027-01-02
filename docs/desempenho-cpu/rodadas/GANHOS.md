# Ganhos por rodada de CPU

O número que decide R4/R5 é **tempo de CPU do processo por quadro**, com pesos iguais para mundo, cidade e masmorra, no [protocolo fixado](PLANO.md). O resultado de cada rodada compara a versão imediatamente anterior; a coluna cumulativa só vai receber um valor se a mesma carga também tiver uma comparação válida com R0. Uma redução do tempo em um lote específico não é ganho percentual no jogo inteiro.

| Rodada | Base | Candidato de execução | Tempo global antes → depois | Redução global da rodada | Cumulativo vs R0 | Situação |
|---|---|---|---|---|---|---|
| R0 | — | `6ca11d9d` | Referência, não um novo ganho | — | 0% por definição | [Auditoria anterior](../resultados/main-a-pr/Roteiros-CPU-main-original.md) |
| R1 | R0 | `91d8a35e` com correção final do cache (mesmos scripts de `39039375`) | 10,069 → 10,668 ms/quadro **brutos, não comparáveis** | Inconclusivo | Inconclusivo | [92 etapas completas](R1/painel/retomada-resumo.json); GUT completo verde (3.492/3.492), ganho global não isolado |
| R2 | `91d8a35e` | `9372723c` (corrigido após as reversões) | 10,3893 → 9,9312 ms/quadro brutos | +4,41% bruto, **inconclusivo** | Inconclusivo | [92 etapas/4 processos, R2](R2/painel/FECHAMENTO.md); GUT 3.496/3.496; Python 9/9 + 10/10 |
| R3 | `9372723c` | runtime `3413e50d`, testes `31a5d984` | 10,8235 → 12,3011 ms/quadro brutos | −13,65% bruto, **não comparável** | Inconclusivo | 92 etapas e 49.704 quadros; apenas 7/23 etapas equivalentes em todos os campos. Aguardando integral final e controle de atribuição. |

**[R1: tabela detalhada dos 27 domínios, 5 operações de magia/terreno e 23 etapas do jogo](R1/TEMPOS.md).**

## R1: ganhos isolados já medidos

| Carga e unidade | R0 | R1 | Redução | Evidência |
|---|---:|---:|---:|---|
| Enumerar um lote de frentes de fogo, ms | 58,315 | 23,451 | 59,8% | Mesma ordem de 18.370 células, [dados](R1/A/README.md) |
| Consultar rios, ms/lote | 55,303 | 47,048 | 14,9% | 2.560 valores idênticos, [dados](R1/A/README.md) |
| Ordenar abas de inventário, ms/50 ciclos | 190,43 | 116,89 | 38,6% | 16 tabelas com os mesmos itens e desempates, [demais sistemas e protótipos rejeitados](R1/B/R1-B.md) |
| Primeira explosão no limite de chunks, ms até drenar a fila | 82,31 | 67,65 | 17,8% | Mesmo terreno e mesmo fogo, [replays](R1/magias/README.md) |
| Segunda explosão sobreposta, ms até drenar a fila | 85,26 | 69,78 | 18,2% | CPU acumulada 105 → 75 ms; alturas, colisões e máscaras idênticas |
| Explosão larga (136 m), ms até drenar a fila | 419,14 | 375,23 | 10,5% | CPU acumulada 705 → 595 ms; duas sessões por revisão |
| Bola sobre o terreno já danificado, ms até drenar a fila | 4,36 | 4,16 | 4,6% | CPU acumulada 5 → 5 ms, sem ganho resolvível na CPU quantizada |

O replay no Hub inteiro executou as magias e os impactos, mas teve censos diferentes de criaturas entre versões: **não é prova de ganho global**. Não foram medidos FPS ou VRAM da RTX 3060 nesta série. Nem a média acima de 10% em um subsistema nem qualquer resultado antigo isolado satisfaz a regra para continuar até R5.

### Painel global R1 (CPU por quadro)

A–B–B–A, 23 etapas em cada processo: **11,0772 / 11,3821 / 9,9533 / 9,0614 ms**. O candidato gastou 5,94% mais tempo no agregado bruto; **não é uma regressão causal nem um ganho confirmado**. Contrastes individuais +2,75% e +9,84% de tempo; houve 47 e 33 diferenças de condições no comparador fixado, entre assinaturas de posição, população e carregamento. A1 teve um timeout de estabilização de 240 s. Só 6 das 23 etapas casaram em todos os campos nos dois pares, por isso calcular a média apenas dessas seis não representaria o jogo. Os controles isolados de magia/destruição acima permanecem válidos para suas cargas exatas. Python: **9/9**; verificador estrutural: **10/10**.


### Validação integrada do candidato R1

Godot 4.7.2 oficial em CPU interna, física a 60 Hz e limite real de apresentação de 120 por segundo: **474/474 arquivos, 3.492/3.492 testes, 207.715 asserções, 0 SCRIPT ERROR e saída 0** em 3.476,511 s de GUT. Python 9/9 + estrutura 10/10. Restam **53 avisos GUT, 58 usos obsoletos, 2.357 órfãos** e diagnósticos de encerramento do renderer Dummy/recursos; não se afirma “zero avisos”. [Resultado registrado](estado/R1-GUT-120-reais.json), [controle da cabeça](R1/controles-recuo.md) e [amostragem de contato dos pés](R1/controles-combo.md). Não houve edição do herói, animação ou relaxamento de teste para essa execução. A validação não escutou música, não mediu GPU e não representa imagem do renderizador real.

**Reprodutibilidade do painel natural:** [a própria base contra a base e a candidata contra a candidata](R1/painel/auto-comparacao.json) só casaram em 10/23 e 9/23 etapas, respectivamente. Não foi descartada nenhuma etapa para fabricar uma média. [Controle A/A de preparo com a mesma base](R1/painel/preparo-amostras.json): o tempo da simulação só deixava de avançar enquanto três carregadores trabalhavam *antes* da coleta; os quadros medidos rodaram o jogo normal. Em dois processos, a mata começou na mesma posição, com os mesmos 43 atores por espécie e os mesmos 169 chunks; o acampamento também repetiu seu censo. Ainda assim, a reação física aos ataques deslocou o jogador diferentemente; a mata terminou com 190 e 179 chunks, respectivamente. O resultado não mede um ganho. [Sonda usada](R1/painel/preparo-sonda.gd.txt). Não desativamos física, inimigos, colisões nem streaming para obrigar a medida a passar.

**Fechamento R1:** oito alterações de CPU retidas na varredura de 27 domínios, mais a correção de encerramento do cache de ícones, com testes. [Lista dos 474 arquivos verdes](R1/integral-120-por-arquivo.tsv). Demonstramos ganhos nos lotes e replays discriminados; não há percentual global atribuível a R1, nem justificativa para somar os ganhos. R1 final serve de base para R2. O limiar entre R2 e R3 exige evidência positiva; um novo resultado inconclusivo não libera R4/R5.


## R2: resultados da rodada

Fogo e terreno: a criação das listas de 60 frentes caiu de 45,260 para 15,564 ms (+65,61%), com as mesmas 18.370 posições. Projéteis em 45 criaturas dispersas, 3.000 varreduras: 264,06 → 214,61 ms (+18,73%). Trilhas: 24,33 → 14,36 ms no ensaio de 22 (+40,98%). Os valores são **locais**, não ganho no jogo inteiro. Resultados completos, inclusive piores valores, em [A](R2/A), [B](R2/B) e [painel por rota](R2/painel/FECHAMENTO.md). Foram restauradas as travessias da zona de missão, preservados os eixos de combate corpo a corpo, e removida a sobrecarga comprovada na lotação cheia e no encerramento do cache ocioso. Provas e tabela correspondente no corpo do PR. Série permanece sem merge.
