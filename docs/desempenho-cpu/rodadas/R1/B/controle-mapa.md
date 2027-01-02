## Teste funcional: abrir um save e combinar o mapa já explorado

Godot 4.7.2 abriu pelo método real `ExploredMap.open_book()` um PNG com três trechos (300 pontos) e mesclou com outra rota de 270 pontos já revelados. A máscara que o jogo envia à textura é uma imagem L8 de 500 × 500: 43.710 células não zero e **0 de 250.000 pixels diferentes**, incluindo as rotas sobrepostas e os limites. Os arquivos PNG também são idênticos byte a byte.

- SHA-256 dos pixels L8: `586cc8d40034302c37d0ca0ac5909f26a924d3aa6e73d2ba085090a1afa92ff5`.
- SHA-256 de cada PNG final (`mapa-r0.png` e `mapa-r1.png`): `8b612b18bb3faa817ef72df51b3b1055c2e713026740afc344b832aac901c444`.
- Uma execução funcional por versão, 6,253 → 2,163 ms. O valor inclui leitura e decodificação PNG e **não** é uma estimativa estável do ganho. O ensaio cronometrado repetido da comparação de células está em `R1-B.tsv`.
- Esta é a máscara real bidimensional, não uma captura 3D do personagem ou do mundo. As duas saídas registraram um recurso ainda em uso na saída, sem `SCRIPT ERROR`.
