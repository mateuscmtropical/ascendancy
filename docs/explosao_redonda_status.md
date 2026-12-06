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

## Suíte (Linux headless, Godot 4.7.2)
- 1033/1035. As 2 falhas (`test_fireball_trail.gd`: "no hole between pieces" e "65% leaves no
  trail") vêm do `main`: `test_fireball_spell.gd` deixa bolas voando no teste seguinte. O PR #164
  conserta; não dupliquei aqui. Sozinho, `test_fireball_trail.gd` passa 15/15.

## Em andamento
- Prints comparando com 937d698 e com main.
