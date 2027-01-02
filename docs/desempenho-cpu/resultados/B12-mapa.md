# B12 · mapa de exploração (CPU)
A mesma célula já não abria a região de novo. Agora essa saída vem antes do cálculo dos limites; pixels já brancos não precisam de outra raiz quadrada ou smoothstep e uma escrita de branco não precisa reler o mesmo pixel. O teste circular, sinal, ordem e máscara L8 permanecem iguais.

Comparação em Godot 4.7.2 headless, CPU interna, cinco repetições por versão/rota, medianas:

|Rota|Antes|Depois|
|---|---:|---:|
|1.500 revelações atravessando a região|113,597 ms|103,241 ms|
|1.500 revisitas|77,142 ms|71,834 ms|
|100 mil pedidos na mesma célula|46,886 ms|30,259 ms|

As três máscaras PNG L8 foram idênticas byte a byte. GUT: world_map e map_travel: 14/14, 12.430 asserções, incluindo referência escalar e callbacks. Isto mede a rotina do mapa, não FPS da GPU. Sem troca de resolução nem de alcance.
