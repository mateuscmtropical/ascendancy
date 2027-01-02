# R3 — a caçada vencida termina dentro e fora de casa

A prova original usa o slime e o lobo reais. Depois de 2 s de simulação, ela força o vencimento da paciência e exige GO_HOME. Com a mesma semente de movimento, porém, o relógio de procurar a presa inicia em uma fase distinta a cada construção. Num tique, o jogo encerra a caça e, se já estiver dentro dos 2 m de casa, imediatamente passa para WANDER. A exigência de GO_HOME então falha porque a criatura já chegou. O problema apareceu no focal integrado (109/110) e havia ocorrido também na verificação focal do agente B.

Em 29 fases de procura de 0 a 1,4 s, R2 e R3 produziram exatamente os mesmos 29 registros. Nas fases 1,05 / 1,15 / 1,20 / 1,25 / 1,40 s a distância no prazo era 1,955 / 1,769 / 1,882 / 1,908 / 1,995 m: eram os cinco falsos negativos. [Sonda e resultados anteriores](../B/B3-feud-diagnostico.json).

O novo setup fixa o início da procura, confirma a caçada ativa e define explicitamente a condição que quer testar no instante do prazo. A 3 m, mantém as três asserções originais, inclusive GO_HOME. Um segundo teste fica a 1 m e exige WANDER e que a referência de presa volte ao herói. Usa-se o prazo e o tique reais do jogo, sem alongar nenhum timeout nem desabilitar a IA. Mudou apenas o teste.

Os dois testes falham no controle negativo em que não se força o vencimento da paciência: o slime realmente continua caçando. Os controles não fazem parte dos scripts do jogo.

| Execução | R2 | R3 |
|---|---:|---:|
| Testes corrigidos | 9/9; 57 asserções | 9/9; 58 asserções |
| Controle sem expirar a caçada | 7/9; 53/58 asserções | 7/9; 50/55 asserções |
