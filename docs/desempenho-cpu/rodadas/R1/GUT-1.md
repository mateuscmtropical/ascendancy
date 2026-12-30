# Integral da primeira cabeça R1: GUT verde, um erro de script

Runtime congelado `d8416750`, 1.383 scripts de jogo e testes conferidos com os blobs do PR. Sem alterações de engine, assets ou qualidade. A integral abaixo foi executada do início ao fim, sem outro teste/benchmark em paralelo. Uma preparação inicial com um auxiliar ausente foi interrompida, restaurada a partir do Git e **não** foi somada. O controle focal do auxiliar original passou (880 asserções).

|Godot 4.7.2 CPU / GUT 9.7.1|Resultado|
|---|---|
|Arquivos / testes / asserções|474 / 3.489 de 3.489 / 207.694|
|Saída do motor / gate da série|0 / **4: SCRIPT ERROR**|
|Tempo de parede / tempo GUT|2.947,47 s / 2.934,94 s|
|RAM máxima do processo, não VRAM|4.084.744 KiB|
|Avisos GUT / descontinuações / nós órfãos|56 / 58 / 2.427|

Durante a desmontagem da roda de consumíveis (`test_quick_use_wheel`), `features/inventory/item_icons.gd:67` tentou liberar um objeto ainda travado por uma chamada/emissão. Os asserts não detectaram a falha do motor. A série não considera este resultado uma integral limpa. Há também diagnósticos do renderer Dummy e de recursos retidos ao sair, que não são testes de GPU.

[Checkpoint por arquivo](../estado/R1-GUT-final.json). A correção será submetida a controle com reprodução na base e a outra integral completa antes de fechar a rodada.
