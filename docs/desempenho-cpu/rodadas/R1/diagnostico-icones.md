# R1 — encerramento do cache compartilhado antes da anexação

O GUT integral da R1 registrou Attempted to free a locked object (calling or emitting) no teardown de test_holding_the_key_opens_a_slice_per_consumable_the_player_has, em features/inventory/item_icons.gd:67. O código desse arquivo era idêntico em R0 e R1 (SHA-256 d6ad7501663967ebf7863e29f1c026dd1700b1bde2a97c8c6a59449a79cbfcd0).

Quando uma tela cria seu cache durante o _ready de um filho, o cache aguarda add_child.call_deferred. Se o dono fechar nesse intervalo e o trabalhador estiver executando _load, chamar free() rejeita o objeto travado antes de conseguir executar a rotina PREDELETE que espera o trabalhador.

**Candidato final:** chamar icons._finish_load() imediatamente antes do icons.free() já existente, só quando o dono está fechando e seu cache diferido ainda não entrou na árvore. A espera / join já era prevista para o desligamento do cache anexado. Não há nova tarefa, processamento por quadro, alteração de textura, AA, resolução, frequência, desenho de ícone, ordem de carregamento, arma, armadura ou recurso audiovisual. O cache continua liberado sincronicamente no caso sem tarefa e após concluir a tarefa em andamento.

## Histórico de alternativas rejeitadas

A primeira variante (checkpoint 5737280d) usou _finish_load(); queue_free(). Um teste adicional invocava artificialmente icons.picture_taken.emit() no cache destacado e fechava seu dono durante a emissão. Nesse cenário sintético, a R0 falhou em 3/3 processos e queue_free passou em 3/3; o teste independente com trabalhador concorrente também demonstrou essa falha e correção. Todavia, o caminho assíncrono novo gerou 13 avisos de SharedItemIcons temporariamente órfãos no GUT da roda, uma regressão em relação ao ciclo de vida original. Não foi aceito como versão definitiva.

Auditoria da totalidade de core/features/world: o sinal tem somente a declaração em item_icons.gd:9, um emit em item_icons.gd:170 e conexão da roda para _dial.queue_redraw em quick_use_wheel.gd:89. A única chamada de produção de _take_picture é feita por _process em item_icons.gd:93; um cache destacado não recebe esse callback. O cenário que força emissão manual de um cache nunca anexado não representa um fluxo de jogo. O critério histórico não é ocultado: a versão síncrona ainda não pretende suportar uma emissão arbitrária externa fora desse contrato. O teste artificial foi substituído por um teste que dispara a emissão real do carregamento/render de um ícone de madeira, fecha uma tela dentro do callback e verifica que a outra tela ainda dispõe da mesma textura; depois fecha o mundo normalmente. Os dois testes originais da base permanecem byte-identicamente presentes.

Novas provas no candidato final:
- Cache ainda destacado sem tarefa: fechar o dono e verificar imediatamente a destruição do cache, antes de qualquer processamento de mensagem diferida.
- Cache ainda destacado com ItemIcons._load real por OwnThreads: carregador sintético com semáforos assegura entrada do trabalhador antes da saída do dono. O gate libera 200 ms depois de tree_exiting. Conferir que a própria saída aguarda e remove a tarefa de OwnThreads, e destrói o cache imediatamente; nem a chamada diferida seguinte consegue recriá-lo. Asserção explícita de zero erros do motor neste teste.
- Fluxo real do sinal após anexação do cache: dois requesters, mesma instância cache; a carga do item aciona o sinal real, fecha um requester sincronicamente e o outro conserva sua exata textura. Saída da cena libera cache normalmente. Sem alteração dos asserts preexistentes de imagem ou fila.

| Repetição | Revisão | Passaram | Asserções | SCRIPT ERROR | Exit |
|---|---|---:|---:|---:|---:|
| 1 | base R0 + novos testes | 4/5 | 23/28 | 1 | 1 |
| 2 | base R0 + novos testes | 4/5 | 23/28 | 1 | 1 |
| 3 | base R0 + novos testes | 4/5 | 23/28 | 1 | 1 |
| 1 | join + free síncronos | 5/5 | 27 | 0 | 0 |
| 2 | join + free síncronos | 5/5 | 27 | 0 | 0 |
| 3 | join + free síncronos | 5/5 | 27 | 0 | 0 |

As três bases falham exatamente a nova regressão de trabalhador concorrente, as três candidatas passam todas, incluindo o fluxo de sinal real. Não se relaxaram os dois testes originais de modelo tardio e um ícone por quadro. GUT registra uma asserção adicional de erro inesperado na R0. Não há órfão de teste no candidato de cinco testes. Em todas as seis sessões há aviso idêntico de dois ObjectDB + um recurso no encerramento do motor; não atribuído à correção. Godot 4.7.2.ed1daf0bf, CPU interna, --headless --render-thread safe --audio-driver Dummy, afinidade 4–8, trava exclusiva, sem GPU externa ou mídia protegida. SHA-256 do diff final sobre R0: 7a5cb9d8b74187c18e5cdd89b2758aa0fec0ed68aa13ecfa4eb20d08851a9201. Patch sequencial sobre checkpoint 5737280d: 71475f09d298122a13fe65443a8dd429038ee72ec91f15a4b924b33c945a9362.

## Validação integrada da roda e da montagem de ícones

Três arquivos (test_item_icons.gd, test_quick_use_wheel.gd e test_startup_freeze_guards.gd), mesma carga, sem alterar assertions de MSAA 4x, criação de imagem ou da roda.

| Revisão | Testes | Asserts | SCRIPT ERROR | SharedItemIcons órfãos reportados | Exit |
|---|---:|---:|---:|---:|---:|
| R0 + novos testes definitivos | 27/28 | 233/238 | 1 | 0 | 1 |
| Primeira variante queue_free, dois novos testes (histórico) | 27/27 | 226 | 0 | 13 | 0 |
| R1 congelada + join/free final e três novos testes | 28/28 | 237 | 0 | 0 | 0 |

A correção final elimina o erro real sem criar os órfãos transitórios da primeira variante. Tempo GUT do candidato: 4,916 s. Controlado por execução exclusiva da CPU. O aviso invariável de dois ObjectDB e um recurso em uso no encerramento permanece. A avaliação não certifica FPS, visual da GPU ou suíte integral.
