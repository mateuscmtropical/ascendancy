# R1: cabeça de runtime congelada

- Base da série: `6ca11d9d`. A cabeça integrada de R1 é `d8416750da16a489a92087990013e91208c76f58`. Nenhuma mudança na main.
- 1383 scripts GD em core, features, world e tests/unit conferidos com os objetos do GitHub: 1383/1383 idênticos. SHA-256 da lista ordenada `caminho + NUL + SHA-256 binário`: `a9372c5d64a1a5a41c9c66c6f94d14d73d0a45d7d750a911ce2573bdd31bd58e`.
- Oito scripts de produção: plano do fogo, índice de rios, atributos, inventário, máscara de mapa, agrupamento de criaturas, leitura de bolsa e missões. Dois arquivos de testes com cobertura adicional.
- Configurações gráficas, tela de carregamento, efeitos de carga e HUD permanecem idênticos à base. Protótipos descartados não fazem parte dos números da versão integrada. Também não há mudança em áudio, velocidade da animação, iluminação, detalhe, distância de desenho, armas, armaduras ou capa.
- A: 4 arquivos de regressão, **23/23**, 596 asserções, nenhuma falha de script. Diagnóstico de recursos em uso no encerramento do Godot headless; não é log limpo.
- O painel global da série, as comparações visuais de CPU e a suíte integral de **R1** são verificações separadas; ainda estão em andamento. Os 3.487 verdes anteriores pertencem à base, não à cabeça acima.
