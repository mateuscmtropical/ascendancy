### Sete etapas com as seis condições equivalentes nos quatro processos

Subconjunto diagnóstico: não substitui a média global predefinida, nem é usado para decidir R4/R5. Cada linha informa tempo real de CPU por quadro e os dois contrastes. Percentual positivo significa menos tempo. Os cenários foram escolhidos por igualdade de dados antes e depois da etapa (espécies, chunks, carregadores e posição), nunca pelo resultado.

| Etapa | R2 antes (ms/quadro) | R3 depois (ms/quadro) | Ganho bruto | Par 1 / Par 2 |
|---|---:|---:|---:|---:|
| Vila | 7,694 | 9,667 | -25,63% | -36,18% / -13,79% |
| Largo andando | 7,734 | 9,219 | -19,19% | -18,64% / -20,00% |
| Largo parado | 6,139 | 7,681 | -25,11% | -22,63% / -28,14% |
| Canal andando | 8,567 | 10,876 | -26,96% | -8,32% / -52,57% |
| Canal parado | 5,736 | 8,194 | -42,86% | -76,52% / -0,55% |
| Viaduto andando | 9,316 | 11,875 | -27,47% | +16,53% / -92,97% |
| Viaduto parado | 7,403 | 10,333 | -39,59% | +0,32% / -95,50% |

A vila, o largo e o canal foram mais lentos nos dois pares (5 de 7 etapas); o viaduto mudou de sinal. No segundo par a própria R2 foi bem mais rápida que na primeira sessão em vários lugares. Em cinco das sete etapas o número de nós da cena não coincidiu nos quatro processos, embora os seis campos exigidos coincidam. A inferência de causa depende do controle de chamadas dos cinco arquivos modificados, não do sinal da tabela.
