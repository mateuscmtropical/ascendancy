# R1: controles pareados da retomada

- [Integral 19h30 BRT](../estado/R1-GUT-retomada.json): 3.491/3.492, 207.710/207.711 asserções, 0 erros de script; falha residual em `test_explosion_hearing`. Um substituto silencioso do arquivo de carga tinha 32.000 Hz. O cabeçalho **de formato apenas** da fonte registra PCM mono 16-bit a 44.100 Hz, 1.014.300 amostras (23 s). O índice de início do loop 970.200 dava 30,31875 s no primeiro silêncio, mas 22 s no formato da origem. Recriação com todos os samples **zero**, sem alterar os índices ou importar o conteúdo musical, seguida de reimportação: teste focal 20/20, 72 asserções. Prova o ciclo de vida e o formato, não o áudio original.
- [Integral 20h29 BRT](../estado/R1-GUT-fixture-corrigida.json): 474 arquivos, 3.491/3.492, 207.717/207.718 asserções, exit 1, zero erro de script. O loop passou; a única falha foi em `test_player_controller.gd`, cabeça recuando 3,6455 cm no fim da corrida, acima de 3 cm. O teste tinha passado na integral anterior. Não somamos os resultados nem afrouxamos a asserção. O runtime de jogador e o teste são os mesmos em R0 e R1.

## Controle da cabeça

Usamos R0 `6ca11d9d` e o runtime final de R1 `91d8a35e`; verificação de 1.382/1.383 scripts com Git (cada uma contra a sua versão). Cada amostra é um processo novo. Cópia isolada **do próprio teste original** com só uma linha adicionada, para imprimir o valor antes de devolvê-lo; nada mudou na simulação nem nas asserções. Godot 4.7.2, afinidade 4–8, Linux headless, mesmos recursos e entrada, mesmos 110 intervalos de amostragem e limite de **0,030 m**.

| Cadência | R0 – recuo (m) | R1 – recuo (m) | Resultado |
|---|---:|---:|---|
| Relógio real, A→B | 0,0144758224 | 0,0130071640 | ambos passaram |
| 9 fps simulados | 0,1474008560 | 0,1474008560 | ambos falharam |
| 15 fps simulados | 0,0623245239 | 0,0623245239 | ambos falharam |
| 30 fps simulados | 0,0004434586 | 0,0004434586 | ambos passaram |
| 60 fps simulados | 0,0162611008 | 0,0162611008 | ambos passaram |
| Relógio real, ordem inversa B→A | 0,0125503540 | 0,0128383636 | ambos passaram |

O controle reproduz a mesma classe de falha já na base, não prova retroativamente qual foi a cadência exata na integral. As duas integrais e todos os negativos permanecem registrados. Uma nova integral única foi iniciada com **`--max-fps 60`** em relógio real, não `--fixed-fps` e sem mudar a frequência física, o teste ou o jogo. O resultado dessa terceira execução é separado. Nenhum desses ensaios mede FPS de GPU.
