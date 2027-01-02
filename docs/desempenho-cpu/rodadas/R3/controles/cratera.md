# R3 — correção exclusivamente de fixture da cratera

**Causa observada no integral R3 3413e50d:** o teste test_restoring_midway_through_a_join_gives_the_plants_back chamava diretamente WildsScars._place_scar após prepare_blast, contornando a barreira de sincronização da fila. Na integral, durante essa colocação concorrente, o Godot rejeitou update_gizmos na Surface: backtrace BlastGround.prepare:125 → OwnThreads._work:99. A lógica real WildsScars._open_scar registra a tarefa de preparo e eventual adoção adiantada com FrameJobs.hold_for antes de enfileirar a colocação; FrameJobs.run não processa nada se houver trabalho ativo, e antes de rodar o callback espera/libera os IDs. Por isso não se deve contornar a barreira no teste. Nenhuma linha de runtime é alterada.

**Correção:** aguardar com limite de 15 s enquanto a fila informa que a thread está ocupada, sem ceder um quadro que poderia drenar todas as tarefas; depois chamar **FrameJobs.run(0)**, que processa só a primeira tarefa pela própria fila real. Mantém os dois asserts originais (cratera realmente deslocou plantas; restauração zera deslocamento). Acrescenta precondições: novo chão começa destacado; fila contém preparo/colocação e trabalho posterior; primeiro callback é _place_scar; novo chão efetivamente entra e antigo sai; cursor avança 1 e a fila ainda não está vazia, com o preparo liberado; ainda há plantas herdadas deslocadas antes do restore. Assim não se passa por um caso artificial já todo restaurado ou consumidor de toda a fila.

## Contraprovas, R2 e R3

Cópias independentes dos checkouts reais R2 e R3. Godot 4.7.2 oficial, --headless --render-thread safe --audio-driver Dummy --max-fps 120. CPU0, nice +15 e prlimit --as=4294967296 (4 GiB de espaço de endereçamento), diretórios de usuário separados. Casos executados durante a integral em afinidade distinta, encerrados antes do painel global. Estes são testes funcionais, não medições de FPS.

- **Old control:** repete a chamada direta do teste antigo sem espera nova. Acrescenta sensores operacionais de que o cursor da fila deve avançar exatamente um e a lista de tarefas retidas deve estar liberada depois de colocar. Em ambas revisões, a chamada direta deixa cursor 0 (esperava 1) e retenções ainda registradas. O erro transitório update_gizmos não ocorreu nessas duas repetições, mas os sensores determinísticos demonstram que a antiga fixture burlava a execução/espera da fila em ambas.
- **Negative control:** executa a fila corrigida e **restore real**, mas remove propositalmente a posse de plantas herdadas do novo chão (joined._inherited_by_chunk.clear()) antes da restauração. O assert final original detecta que as plantas continuam deslocadas. Só no final da sonda negativa se devolvem manualmente, para não deixar resíduos. Este defeito existe apenas no controle, não no código entregue.
- **Positivos:** uma primeira e uma segunda execução corrigida de cada revisão, todas as precondições e os dois asserts originais ativas.

| Revisão | Variante | Testes | Asserts | SCRIPT ERROR / update_gizmos | Exit | Tempo GUT |
|---|---|---:|---:|---:|---:|---:|
| R2 | corrected #1 | 1/1 | 16 | 0 / 0 | 0 | 6.545s |
| R2 | corrected #2 | 1/1 | 16 | 0 / 0 | 0 | 6.226s |
| R2 | old-control #1 | 0/1 | 4/6 | 0 / 0 | 1 | 5.624s |
| R2 | negative-control #1 | 0/1 | 15/16 | 0 / 0 | 1 | 6.131s |
| R3 | corrected #1 | 1/1 | 16 | 0 / 0 | 0 | 6.807s |
| R3 | corrected #2 | 1/1 | 16 | 0 / 0 | 0 | 5.96s |
| R3 | old-control #1 | 0/1 | 4/6 | 0 / 0 | 1 | 5.727s |
| R3 | negative-control #1 | 0/1 | 15/16 | 0 / 0 | 1 | 6.179s |

Nos oito processos de teste também foram preservados os diagnósticos já presentes no fechamento do motor, incluindo ObjectDB/recursos; os valores nos controles e positivos estão em resultados.json. Não confundir essas mensagens de saída com update_gizmos ou falhas de script. O controle antigo e o negativo **devem falhar**; eles não fazem parte do teste publicado nem da suíte de aprovação.

## Arquivos de entrega

- correcao.patch: altera só tests/unit/test_fireball_over_old_ground.gd.
- corrected.gd.txt: conteúdo final testado (a versão para publicar).
- original.gd.txt, old-control.gd.txt, negative-control.gd.txt, run.sh: reprodução/controles; não substituir o teste final por um controle negativo.
- resultados.json e source-hashes.json contêm resultados, SHA-256 das fontes/patch/logs. Os oito scripts de runtime relacionados foram conferidos byte a byte em cada cópia contra o checkout original. Nenhuma linha de runtime, feature, visual, áudio ou recurso foi alterada.
