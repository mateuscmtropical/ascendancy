# R2 — fechamento de validação no computador interno

Base R1 `91d8a35e`; runtime final R2 `9372723c`; cabeças posteriores ao runtime são documentação. Sem GPU, Kaggle, Colab ou merge.

### R2: painel completo R1 → R2

Quatro processos (R1–R2–R2–R1), 23 etapas e 12.426 quadros por processo. CPU do processo dividida pelos quadros; o total pondera igualmente os três grupos. Não é FPS de GPU. Censo por espécie idêntico no início e fim em 19/23 etapas nos quatro processos; todos os estados comparados idênticos em 6/23.

| Ensaio com Godot 4.7.2 | Antes (R1) | Depois (R2) | Redução bruta de CPU (%) |
|---|---:|---:|---:|
|CPU por quadro (média dos três grupos)|10,3893 ms|9,9312 ms|+4,41%|
|Mundo|11,3889 ms|9,0382 ms|+20,64%|
|Cidade|10,0433 ms|8,5210 ms|+15,16%|
|Masmorra|9,7358 ms|12,2344 ms|-25,66%|
|Vila|6,9722 ms|4,4028 ms|+36,85%|
|Mata|17,3333 ms|13,8333 ms|+20,19%|
|Acampamento|9,3889 ms|8,6806 ms|+7,54%|
|Forte|11,8611 ms|9,2361 ms|+22,13%|
|Rua andando|11,2655 ms|9,2531 ms|+17,86%|
|Rua parado|5,7778 ms|4,9444 ms|+14,42%|
|Avenida andando|15,3600 ms|11,0300 ms|+28,19%|
|Avenida parado|7,7083 ms|7,5278 ms|+2,34%|
|Largo andando|6,6406 ms|6,4844 ms|+2,35%|
|Largo parado|5,2500 ms|5,5972 ms|-6,61%|
|Canal andando|9,1237 ms|9,2165 ms|-1,02%|
|Canal parado|4,9444 ms|6,3333 ms|-28,09%|
|Entrada andando|10,0711 ms|12,5692 ms|-24,81%|
|Entrada parado|4,2222 ms|8,8889 ms|-110,53%|
|Praça das Armas andando|12,0554 ms|15,0632 ms|-24,95%|
|Praça das Armas parado|10,4861 ms|12,8889 ms|-22,91%|
|Estrada andando|12,3333 ms|15,0556 ms|-22,07%|
|Estrada parado|12,3194 ms|13,9028 ms|-12,85%|
|Viaduto andando|7,7632 ms|10,6711 ms|-37,46%|
|Viaduto parado|5,9028 ms|9,2639 ms|-56,94%|
|Sala do trono andando|13,7273 ms|16,6818 ms|-21,52%|
|Sala do trono parado|11,6944 ms|12,9306 ms|-10,57%|
|Luta do trono|6,3000 ms|7,2333 ms|-14,81%|

Pares em ordem: 13,25% e -2,52% de redução bruta. **Não comparável como ganho global:** o jogo não executou a mesma quantidade/estado de atores e streaming; movimentos de sinal nas linhas acima não são regressões ou ganhos atribuíveis. As contraprovas dos caminhos realmente alterados estão acima. Sem ganho cumulativo global comprovado.

**Integridade.** GUT 3496/3496, 207776 asserções, 475 arquivos, 0 SCRIPT ERROR e status 0; 54 avisos GUT, 58 obsoletos e 2358 órfãos. 3561,593 s de GUT; execução CLI 03:37:42–04:37:21 UTC de 31/12. Python geradores 9/9, estruturas 10/10. A integral antiga R1 também reproduzia o aviso de órfãos de `test_citadel`. Testes não afrouxados. Música ausente: silêncio só no ambiente de testes, sem distribuir no PR nem baixar a obra. O som original não foi validado.

**Sem mudança gráfica demonstrável nos dados afetados:** CPU terreno e queimado/fogo, 36.864 pixels cada, zero diferenças comparando A/B; geometria/normais/UV e trilhas, 314.880 pixels idênticos; não são imagens do renderizador Forward+. Não medimos Windows/RTX/VRAM/FPS.

Todos os números brutos estão nos quatro JSON comprimidos adjacentes e em `painel-resumo.json`. Usa-se o instrumento congelado em `../instrumentos/painel.py`. As alterações, reprovações e exceções de R2 estão detalhadas nos relatórios A e B, cobertura-mudanças e no corpo do PR. Arquivos dos 475 testes em `integral-120-por-arquivo.tsv`.
