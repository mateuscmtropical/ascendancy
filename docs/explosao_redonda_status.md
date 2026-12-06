# Explosão redonda da bola de fogo: status

Branch `magia/explosao-redonda` (base `origin/main` f96af6a).

## Feito
- Volta a bola de fogo redonda do estouro (flipbook `fireball_burst_material.tres`, nó `Burst/Fire`,
  tweens de escala, `age` e `frame_progress`), igual ao commit 937d698.
- Fica o que o dono pediu depois: bola de poder segura ~1,5 s, pulsa e some devagar, fumaça só no
  fim, som de bomba, raio da tempestade e rastro limpo.
- O quad do fogo se esconde no fim do flipbook (`BURST_SECONDS`): antes ficava visível e
  transparente na tela até a bola sair (~2,3 s a mais de desenho). Teste em
  `test_fireball_trail.gd`.

## Em andamento
- Suíte completa e prints comparando com 937d698 e com main.
