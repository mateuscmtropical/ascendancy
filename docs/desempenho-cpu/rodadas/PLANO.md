# Série de CPU após a primeira revisão integral

Base da série: `6ca11d9d0370f2a82a7df020c2b75403c7cbf17e` do PR #316. Esta é uma nova série; dados anteriores não são resultados das novas rodadas. Não fazer merge.

## Decisão prévia, antes de medir

Reabrir cada um dos 27 domínios de [fila.tsv](../fila.tsv) em R1, R2 e R3. A equipe divide propriedade por domínio, não repete a mesma mudança em paralelo. Para cada domínio listar caminho/função analisada, mudança ensaiada ou motivo concreto de manter, teste de equivalência, ganho e custos. Não mudar comportamento, assets, opções, cadência, qualidade ou as áreas reservadas (espada negra, cavaleiro/adagas, roda, armaduras, armas e capas). Não contar como ganho eliminar conteúdo ou deslocar uma espera para o carregamento.

**Medida primária:** CPU total do processo Godot, tempo de usuário + kernel por quadro durante as amostras das rotas fixas de `tests/shots/place_bench`, sem contabilizar o arranque/importação. Três grupos com pesos de **1/3**: mundo (vila, mata, acampamento, forte), cidade (Glasshaven: rua, avenida, largo, canal), masmorra (entrada, praça, estrada, viaduto, sala e luta do trono). Dentro de cada grupo dividir a soma dos tempos pela soma dos quadros. Por execução, S é a média aritmética das três médias. Registrar tempo de parede por quadro, p95/p99, engasgos, tempo de preparação e equivalência do trabalho separadamente. CPU de todas as threads conta; microbenchmarks e headless não são FPS de GPU.

Mesmo motor Godot 4.7.2, afinidade, frequência de simulação, seed, opções, rotas, entradas, diretório de usuário limpo e condições de cache. Sem outro processo de teste/benchmark em paralelo. Instrumento idêntico em ambos. Comparações em blocos A-B-B-A (uma versão por processo). Calcular o ganho como 100 × (1 − média(S_nova)/média(S_anterior)). Se houver desacordo sobre o limiar nos dois pares do bloco, repetir o bloco antes da decisão. Verificar que as rotas realmente executaram e que não há vantagem por conter menos atores, menos quadros ou menos conteúdo; uma comparação inválida/inconclusiva não autoriza atribuir ganho superior a 10%.

Se **R3 vs R2 >10%**, completar R4 e R5 e então parar; caso contrário, parar após R3. A aplicação não deve perder features nem qualidade. Em cada rodada: comparação pareada, testes das áreas, GUT integral, testes Python e estruturas, provas técnicas de imagem sobre CPU para dados de desenho afetados, registro com resultados negativos inclusive. Publicar progresso e resultado no mesmo PR, sem fechar nem juntar; só declarar a série concluída depois da última validação. A comparação em GPU/RTX 3060, VRAM e FPS gráficos não faz parte desta série.

## Estado

[Quadro de ganhos por rodada, efeito local e cumulativo](GANHOS.md).

- R1: iniciada. A: mundo/arquitetura e seus serviços. B: core/sistemas de jogo. O checkout e o ambiente de regressão estão sendo recuperados.
- R2/R3: aguardam revisão, evidência e testes da rodada anterior.
- R4/R5: ainda não autorizadas pelo critério quantitativo.
