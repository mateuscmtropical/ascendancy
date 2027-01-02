# Cobertura de tempos: alterações efetivamente retidas de B

A pedido de Mateus, não criamos uma bateria de medições de domínios cujo código não foi alterado. A inspeção dos diffs (R0 `6ca11d9d`, R1 `91d8a35e`, R2 nos hashes finais do manifesto) encontrou os seguintes caminhos **modificados**, separando o reparo de um defeito dos ganhos de CPU:

| Rodada | Arquivo e rotinas modificadas | Ensaio que as mede |
|---|---|---|
| R1 | `features/combat/vitals.gd::_needs_process/_regenerate` | B/R1-B.tsv: 40 mil atualizações do Vitals._process, ambas as rotinas são chamadas (_refresh_process → _needs_process), estado/consumo/sinais iguais (3 cenários). |
| R1 | `features/inventory/inventory.gd::items_in/_comes_first/_comes_first_by` | B/R1-B.tsv: 50 ciclos todas as abas e ordens; ambos os comparadores exercitados, mesmas tabelas. |
| R1 | `features/map/explored_map.gd::_brightest` | B/R1-B.tsv: 5 tipos de máscara 250.005 bytes, caudas e todos os pares de brilho; variante mais lenta rejeitada. |
| R1 | `features/mobs/creature_rings.gd::_make_room/_hatch_next` | B/R1-B.tsv: lotação livre e nenhuma espera. Esta contraprova adiciona lotação cheia sem poder retirar e seleção do próximo filhote em diferentes posições; não contabiliza criação de modelo (inalterada). |
| R1 | `features/progress/kept_bag.gd::of` | B/R1-B.tsv: 1.200 snapshots do inventário vazio, normal, com sorteios; payload integral igual. |
| R1 | `features/quests/quest_giver.gd::_ready/_on_body_entered/_on_body_exited` | B/R1-B.tsv: 5 mil entradas reais Viewport por situação de proximidade. Esta contraprova mede também o custo de transição entrando/saindo de área. |
| R1 | `features/inventory/item_icons.gd::shared_in` | R1/diagnostico-icones.md: correção real (tarefa ainda em execução). Nesta contraprova medimos construção/consulta/fechamento normal e reproduzimos separadamente a falha antiga com trabalhador ocupado. |
| R2 | `features/combat/blast_forecast.gd::settle` | B2.md e B2-controle-regressoes.md: 200 mil settle diretos e 150 mil watch completos, com ativo/próxima; ambos medidos. |
| R2 | `features/combat/fireball_path.gd::first_hit/_sphere_hit/_append_creature_hits` | B2-controle-regressoes.md: 4 mil varreduras, sem criaturas, 45 próximas e 45 espalhadas. Esta contraprova mede também física real (parede/superfície/objeto quebrável). |
| R2 | `features/mobs/creature_shape.gd::swept_hit` | B2-controle-regressoes.md: voos densos/esparsos e 12 mil casos de cápsula com hashes do ponto/normal. `_axis` e demais rotinas restauradas textualmente, não se atribui ganho a código que não mudou. |
| R2 | `features/magic/spell_ribbon.gd::_draw` | B2.md: 1.800 reconstruções com 4/22/48 pontos, 84 sequências de atributos e prova de projeção de imagem; sem alteração do shader. |
| R2 | `features/quests/quest_tracker.gd::refresh/_line` (reemplaça `_title_of/_goal_of`) | B2-controle-regressoes.md: 0/1/5/13 missões; construção de todos os rótulos, estados, reuso/liberação e ganho na lista ativa. |

As mudanças de arquivos de teste e documentação não são rotinas do jogo. As variantes descartadas e caminhos sem alterações não ganham uma nova medição artificial para preencher tabela. Os dados de tempo são CPU local headless, não FPS ou prova de visual/VRAM GPU.


# Ensaios complementares e correções de regressões

Godot 4.7.2, CPU interna, afinidade 4–8, Dummy, `--render-thread safe`. Quatro processos A–B–B–A; os três arquivos R1 usam R0 como controle, os dois arquivos de trajeto R2 usam R1 como controle. O restante do projeto é o mesmo. Quatro logs em medidas.json, com assinaturas iguais para cada carga (colisor/normais/pontos reais; mesmo nascimento; mesmas telas e texturas/câmeras 256², 4x MSAA, mesmo nó liberado). 0 SCRIPT ERROR nesses processos normais. Encerramento: dois ObjectDB e um recurso, em todas as revisões. Os tempos de preparo dos ícones incluem espera da fila, não só processamento. O experimento separado da falha intencional do cache travado **não** integra a suíte verde.

## Histórico que levou à decisão (antes da correção final)

| Ensaio com Godot 4.7.2 | Antes | Depois |
|---|---:|---:|
| R1 Ícones: criar 1.000 caches ainda destacados (sem tarefa) | 8,037 ms | 8,316 ms |
| R1 Ícones: liberar 1.000 caches ainda destacados (sem tarefa) | 2,017 ms | 2,231 ms |
| R1 Ícones: preparar 18 ícones reais (espera do pipeline) | 459,025 ms | 299,533 ms |
| R1 Ícones: 90 mil consultas de textura pronta | 62,901 ms | 74,440 ms |
| R1 Ícones: 90 mil buscas de cache compartilhado | 76,118 ms | 79,390 ms |
| R1 Ícones: liberar 6 caches já anexados | 5,178 ms | 4,612 ms |
| R1 Criaturas: 16 mil consultas com lotação cheia e sem grupo removível | 131,814 ms | 152,684 ms |
| R1 Criaturas: 40 mil escolhas do próximo nascimento | 60,828 ms | 31,640 ms |
| R1 Missões: 40 mil pares entrar/sair da área | 18,622 ms | 40,899 ms |
| R1 Missões: 400 ciclos entrar/sair + 64 eventos cada | 104,703 ms | 60,804 ms |
| R2 Bola de fogo: 9 mil voos contra paredes reais | 154,562 ms | 136,714 ms |
| R2 Bola de fogo: 9 mil voos contra corpos quebráveis | 246,989 ms | 215,900 ms |
| R2 Bola de fogo: 9 mil voos contra chão | 167,266 ms | 146,873 ms |
| R1 Ícones: fechar cache com trabalhador bloqueado por 10 ms (correção funcional) | Falha: cache/tarefa permanecem | 11,016 ms para concluir |

**Importante:** os tempos de criação de cache, consulta em cache, construção/renderização de modelo, cache já anexado e sua liberação são observações de caminhos que **não mudaram**. Não atribuímos aqueles deltas ao PR; o callback alterado é apenas o do dono fechando antes da anexação. Para o caso ocupado, a R0 falha; seus retornos 0,223 ms (A1) e o segundo retorno no JSON não concluem a tarefa. Foi preciso limpeza manual da sonda. Isso não é tempo válido para comparar com a conclusão.

## QuestGiver restaurado

Os dois pares confirmaram piora ao entrar/sair da área: 40.000 pares, **18,622 → 40,899 ms (+119,6%)**. O ganho de despacho de input (400 ciclos + 64 eventos por ciclo, 104,703 → 60,804 ms, −41,9%, também confirmado) é perdido deliberadamente ao atender a instrução de não aumentar o tempo de uma rotina alterada. **Restaurado somente `features/quests/quest_giver.gd` ao SHA da R0**, sem mexer no rastreador/UI, nem nos textos das missões. Nenhuma asserção alterada. Os ganhos históricos de despacho da R1 ficam registrados mas não atribuíveis ao candidato final. Os dois testes reais, incluindo percorrer todos os doadores e entregar as missões: **17/17, 276 asserts, 41,4 s, zero SCRIPT ERROR**; 35 órfãos reportados pelo GUT/diagnósticos Dummy não foram escondidos.

## Lotação completa: eliminar o custo duplicado em vez de forçar regressão

O primeiro ABBA foi inconclusivo na lotação cheia (pares −7,4% / +41,0%). A contraprova isolou o corpo de `_make_room` nas subclasses da classe real do agendador (mesma lista de sítios), em 16 blocos intercalados por condição: A=R0, B=R1 inicialmente aceita, C=limite reutilizado, A0=placebo com código A. A mediana de 4 blocos de 25 mil chamadas para cada rótulo:
| Condição | A antigo | B primeira variante | C final | A0 placebo |
|---|---:|---:|---:|---:|
| Cheio, sem relógio | 197,407 ms | 220,375 ms | 200,853 ms | 198,282 ms |
| Cheio, com relógio | 217,244 ms | 276,406 ms | 213,044 ms | 222,497 ms |
| Livre, sem relógio | 207,005 ms | 8,182 ms | 9,044 ms | 191,470 ms |
| Livre, com relógio | 237,899 ms | 27,506 ms | 26,509 ms | 232,377 ms |

B repetiu a piora na lotação cheia, inclusive com o relógio real (+27,2%); descartado. C calcula `max_alive()` uma vez antes do trecho síncrono de busca, usa o mesmo valor para as duas primeiras verificações e **mantém o recálculo já original dentro do laço que retira grupos** (pode emitir sinais). Na condição cheia C voltou ao patamar da base, sem piora demonstrada diante do placebo; não declarar ganho nessa condição. Com vaga, continua muito mais rápido. A escolha ativa do primeiro nascimento (40 mil, 60,828 → 31,640 ms) permanece com a implementação validada porque é alteração independente. Contagem de vivos, disposição dos sítios, decisões de capacidade e sequência do nascimento idênticas; os testes reais exercitam a retirada e o ciclo noturno.

## Cache destacado: checar a existência de trabalho sem pagar a chamada quando ocioso
16 blocos (A/B/C/A0, quatro por rótulo) de 5.000 liberações de caches reais destacados sem tarefa, mesma lógica de criação/owner e liberação, copiando somente o corpo de `shared_in` de cada revisão em scripts de ensaio. C evita chamar `_finish_load` se não há tarefa. A0 executa o corpo A literalmente. Todos os 80 mil caches foram liberados imediatamente.

| Variante | 5 mil liberações (mediana) |
|---|---:|
| A/R0, defeituoso se tarefa ativa | 14,266 ms |
| B, join incondicional | 15,242 ms |
| C, join só se tarefa ativa (final) | 14,097 ms |
| A0, mesmo código A | 14,370 ms |

A regressão de 6,8% de B no caso ocioso foi eliminada. C permanece com a espera síncrona obrigatória **quando há tarefa ativa**, preservando o reparo que evita erro no desligamento. Não atribuímos um ganho de velocidade à correção funcional; o placebo também varia (+0,7%). O caso antigo que deixava a tarefa pendente nunca é alternativa equivalente para o usuário; sua "velocidade de retorno" era uma falha.

## Projéteis: colisões físicas de produção
As consultas de esfera foram executadas contra corpos físicos, não só interfaces sem colisores. A média/mediana de quatro exposições mostra menos tempo nos três cenários, com todas as 7.847/7.847/9.000 respostas iguais (mesmos collider, ponto e normal). Um dos pares com quebráveis foi mais lento, por isso não declarar ganho robusto universal nessa carga. O caminho de magia não recebe novo ajuste nesta revisão. A prova anterior de cápsulas e do shader foi mantida.


## Verificação das versões efetivamente selecionadas

C de ícones e C de capacidade, juntas com QuestGiver restaurado: cinco arquivos GUT (test_item_icons, test_quick_use_wheel, test_startup_freeze_guards, test_creature_map, test_creature_night), **45/45 testes, 586 asserções, 16,502 s, nenhum SCRIPT ERROR**, 1 órfão reportado pelo GUT em test_creature_night fora de testes (DayNightCycle). A regressão original do cache travado passou, e a repetição independente do experimento com a guarda C e a espera controlada de 10 ms concluiu em **10,374 ms**, sem tarefa pendente, cache restante ou erro de script. A esperar essa carga sintética não se atribui aumento de FPS. Os 17 testes de missões descritos anteriormente também passaram na reversão isolada.

Os dados brutos completos, inclusive as tentativas de fechamento não equivalentes, placebo e valores selecionados estão em medidas-final.json. Os scripts bench.gd, locked.gd, capacity-control.gd.txt e icon-control.gd.txt reproduzem apenas as medições adicionais das rotinas alteradas, no Godot original, sem alteração de runtime da sonda.
