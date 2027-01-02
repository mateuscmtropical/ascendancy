# GUT isolado final: 3.487 de 3.487 testes passaram

Godot `4.7.2.stable.official.ed1daf0bf`, GUT 9.7.1, apenas CPU interna. O processo devolveu **0** e o resumo impresso pelo GUT disse **All tests passed!**. Conferimos a soma das contagens dos **473 arquivos distintos** com a contagem terminal. Não combinamos execuções.

|Medida|Resultado confirmado|
|---|---:|
|Arquivos completos|473/473|
|Testes|3.487/3.487|
|Asserções|207.660|
|Falhas de asserção / `SCRIPT ERROR`|0 / 0|
|Tempo cronometrado pelo GUT / tempo de parede|3.310,155 s / 3.325,074 s (55 min 25 s)|
|Pico RSS do processo, RAM do sistema|4.098.148 KiB (3,91 GiB); **não é VRAM**|
|Avisos do GUT / usos descontinuados|55 / 58|
|Nós órfãos relatados pelo GUT|2.428|
|Diagnósticos de material nulo do renderer Dummy|198|

Início UTC: 30/12/2026 05:51:55; fim UTC: 06:47:20. O log de saída do motor também relata recursos não liberados; passar as asserções não significa que o log ficou limpo.

## O que foi executado

Revisão de runtime `7deb5a7f`; revisão do último ajuste **exclusivo de teste** `a1f1df6f`; checkout de verificação `88082862969f3c2acbdade9549beae806e8d6286`. O SHA-256 do manifesto dos 1.382 arquivos GDScript de `core`, `features`, `world` e `tests/unit` foi `5851e4a98fbb4a8e5efb3502e2e1da19731b085f0a7857734d2e88fc2b15fba1`. Todos corresponderam ao Git. Depois, somente documentos de resultados e checkpoints mudaram.

Com a importação concluída e um diretório de dados de usuário novo, sem outros benchmarks concorrentes, em Linux:

```sh
timeout 7200 taskset -c 4-8 godot --headless --render-thread safe --audio-driver Dummy --path . \
  -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
```

[Contagem por arquivo](GUT-isolado-por-arquivo.tsv) · [Checkpoint final com os 473 resultados](GUT-recuperado-latest.json) · [Python 9/9 e hashes dos geradores](Python-reproducao.md).

## As três execuções não são intercambiáveis

1. A [primeira integral](GUT-integral.json) terminou com **3.484/3.487**, quatro asserções vermelhas em três testes. O acionamento da montaria passou a ter o relógio do *setup* determinado, sem mudança de gameplay ou da janela de 300 ms. Para a inclinação do herói e a leitura da rampa, mantivemos testes e gameplay; os problemas de baixa cadência reproduzidos a 9 fps em main **e** candidato continuam documentados nos [controles](QA-ambiente.md).
2. A [segunda execução](GUT-recuperacao.md) foi interrompida pela perda do volume após 250/473 arquivos, 1.794/1.794 testes. Não conta como aprovação.
3. A execução desta página partiu de zero, completou todos os arquivos no relógio normal e incluiu `test_hero_motion.gd` **13/13**, `test_mula_mount.gd` **17/17**, `test_stride_ground_travel.gd` **5/5** e `test_armor_tactics.gd` **13/13**. Não alteramos a animação para eliminar um vermelho.

## Limites

54 efeitos/falas e os respectivos sidecars originais foram verificados por hash. O restante das mídias de áudio da cópia de teste foi substituído localmente por silêncio, com duração verificada quando o teste dependia dela. Nenhuma mídia de substituição entrou no Git. Isso cobre estado, tempo, callbacks e barramentos exercitados pelos testes; não atesta conteúdo musical, mixagem audível nem decodificação de todas as fontes originais. [Montagem do ambiente e ressalvas](GUT-recuperacao.md).

As [comparações visuais de CPU](comparacoes-tecnicas.md) são projeções técnicas, não quadros Forward+ completos. O GUT não mediu FPS, VRAM ou engasgos na RTX 3060 de notebook nem substitui teste de GPU. Os [números cumulativos de CPU](main-a-pr/Roteiros-CPU-main-original.md) e [medições de luta/geração das oito masmorras](oito-masmorras.md) ficam separados deste resultado funcional.
