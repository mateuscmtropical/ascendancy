# GUT isolado: interrupção do executor e recuperação

O primeiro integral completo permanece [3.484/3.487](GUT-integral.json), saída 1. Uma segunda execução isolada iniciou às **05:09:51 UTC** de 30/12/2026 (02:09:51 de Brasília) com 1.382 arquivos fonte/testes verificados, manifesto SHA-256 `5851e4a98fbb4a8e5efb3502e2e1da19731b085f0a7857734d2e88fc2b15fba1` e o ajuste exclusivo de teste da montaria `a1f1df6f`. Mesma CPU interna, mesmo Godot 4.7.2, nenhuma cena de benchmark em paralelo.

Último checkpoint **verificado**: **05:34:29 UTC**, **250/473 arquivos**, **1.794/1.794** testes e zero asserções vermelhas. Nesse recorte o arquivo do movimento do herói passou **13/13**, mas o de descida da montaria e o da rampa ainda não foram verificados nesta execução. Por volta das 05:40 UTC a sessão e o volume de trabalho deixaram de existir. Esse recorte não é uma execução completa, não substitui o primeiro resultado e não será somado a execuções posteriores.

A recuperação parte dos blobs da branch, sem rodar cargas externas e sem buscar trilha musical de terceiros. Um novo integral verificado do começo ao fim será reportado à parte. Nenhuma alteração de jogo ou merge por causa da interrupção.

## Verificação da reconstrução

Em um novo volume no mesmo computador interno, recuperamos `88082862` (diferenças desde o runtime congelado: fixture de teste da montaria e documentação). Os 1.382 arquivos nos caminhos `core/`, `features/`, `world/` e `tests/unit/` foram comparados aos blobs Git e produziram **exatamente o mesmo manifesto de 64 caracteres** da segunda execução. Foi reinstalado o Godot oficial `4.7.2.stable.official.ed1daf0bf`. Montamos o checkout sem baixar áudios/filmes e sem obter fontes musicais. À parte, recuperamos os 54 efeitos/falas originais já descritos e seus 54 arquivos `.import`, todos confrontados com o Git. Os demais 633 WAV e 89 Ogg **contados antes de restabelecer os 54 originais** foram preparados na cópia local como silêncio. Nas cinco faixas WAV verificadas o número de amostras foi calculado do tamanho do contêiner; o Ogg do coreto tem 2.671.304 amostras a 32.000 Hz, completamente mudas. O restante não prova qualidade de áudio. Nenhum desses arquivos foi adicionado ao PR.

O GUT de recuperação recomeça no primeiro script, com `user://` vazio e a mesma afinidade, motor, cronômetro e parâmetros. O acompanhamento será [publicado por arquivo](GUT-recuperado-latest.json) a partir do início efetivo; não combinamos resultados de execuções diferentes.

## Resultado da nova execução

A nova execução independente terminou em 30/12/2026 às 06:47:20 UTC, com **3.487/3.487** nos **473 arquivos**, 207.660 asserções e exit 0. [Resumo, limites e diagnósticos](GUT-isolado-final.md). Não se somaram resultados de execuções diferentes.
