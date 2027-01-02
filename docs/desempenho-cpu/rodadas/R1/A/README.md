# R1 — terreno e frente de fogo

**Mudanças retidas:** a enumeração do fogo percorre diretamente cada lado do anel em vez de recalcular a raiz/posição a cada célula; a ordem da fila e sua sentinela não mudam. Para consultar um trecho de rio já pronto, a verificação do índice e sua leitura usam uma única seção crítica. Gerar uma região nova continua fora da trava; consulta e publicação seguem sincronizadas. Os demais 13 domínios da frente estão em [R1-A.tsv](../../estado/R1-A.tsv).

|Carga local (não é tempo por quadro)|R0|R1|Redução|Equivalência|
|---|---:|---:|---:|---|
|Listar 60 frentes (testes de máscara, borda e centro)|58.315 ms|23.451 ms|59.8%|18.370 ordens, SHA-256 igual|
|18 passagens por 512 pontos, quatro consultas reais de rio por ponto|55.303 ms|47.048 ms|14.9%|2.560 valores (alturas, sentido, água e detalhe), bytes iguais|

Mediana de todas as medições internas em duas sessões do Godot por versão, A-B-B-A, uma por vez. [Dados brutos](amostras.tsv). Os primeiros ensaios do rio com --script e sem os singletons do projeto **foram rejeitados**: só a cena real, sem SCRIPT ERROR, consta na tabela. As sondas de curta duração podem relatar referências do jogo ainda vivas no encerramento; os tempos da tabela não contam encerramento ou inicialização. Não se somam estes percentuais e não são ganho de FPS.

Quatro arquivos GUT de fogo e rios: **23/23** testes e 596 asserções, incluindo concorrência real e ordem escalar de referência. No painel de terreno/água + propagação de fogo, o SHA-256 de todos os campos amostrados antes de colorir foi idêntico (`4cc19357ca4469dda49b784e0e711c6d7878bdbc867ffef04ad1e2a7477cbdae`). Em cada comparação, **0/36.864 pixels RGB diferentes**. São mapas de dados 192×192, não imagens do renderer de jogo.

|Terreno e água R0|Terreno e água R1|Fila do fogo R0|Fila do fogo R1|
|---|---|---|---|
|![Terreno R0](terreno-r0.png)|![Terreno R1](terreno-r1.png)|![Fogo R0](frentes-r0.png)|![Fogo R1](frentes-r1.png)|
