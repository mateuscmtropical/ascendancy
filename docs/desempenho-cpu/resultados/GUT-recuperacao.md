# GUT isolado: interrupção do executor e recuperação

O primeiro integral completo permanece [3.484/3.487](GUT-integral.json), saída 1. Uma segunda execução isolada iniciou às **05:09:51 UTC** de 30/12/2026 (02:09:51 de Brasília) com 1.382 arquivos fonte/testes verificados, manifesto SHA-256 `5851e4a98fbb4a8e5efb3502e2e1da19731b085f0a7857734d2e88fc2b15fba1` e o ajuste exclusivo de teste da montaria `a1f1df6f`. Mesma CPU interna, mesmo Godot 4.7.2, nenhuma cena de benchmark em paralelo.

Último checkpoint **verificado**: **05:34:29 UTC**, **250/473 arquivos**, **1.794/1.794** testes e zero asserções vermelhas. Nesse recorte o arquivo do movimento do herói passou **13/13**, mas o de descida da montaria e o da rampa ainda não foram verificados nesta execução. Por volta das 05:40 UTC a sessão e o volume de trabalho deixaram de existir. Esse recorte não é uma execução completa, não substitui o primeiro resultado e não será somado a execuções posteriores.

A recuperação parte dos blobs da branch, sem rodar cargas externas e sem buscar trilha musical de terceiros. Um novo integral verificado do começo ao fim será reportado à parte. Nenhuma alteração de jogo ou merge por causa da interrupção.
