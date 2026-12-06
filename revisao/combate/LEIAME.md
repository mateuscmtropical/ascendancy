# Lutas do andar 1: folhas de contato

Um quadro por segundo de jogo (número no canto), piloto roteirizado de `tests/shots/creature_fight.tscn`
(ramo `combate/andar1`), bichos ainda em cápsula de protótipo. Gravado na nuvem (Godot Linux + lavapipe,
640x360). "Com cuidado" = espada + escudo + esquiva; "sem cuidado" = só espada.

| Folha | Luta | Resultado |
|---|---|---|
| `goblin_acampamento_venceu.png` | 4 goblins (2 arqueiros), com cuidado + bola de fogo | venceu em 7 s, perdeu 45% |
| `goblin_acampamento_perdeu.png` | 4 goblins, sem cuidado | caiu em 6,5 s |
| `lobo_perdeu.png` | 4 lobos, sem cuidado | caiu em 16 s, matou 0 |
| `javali_perdeu.png` | 2 javalis, com cuidado, gravado a 10 fps | caiu em 51 s |

`javali_perdeu`: a 10 quadros por segundo o piloto só reage entre quadros (o input entra uma vez por quadro)
e fica de escudo erguido sem estamina contra javalis mais rápidos que o trote; a 60 fps a mesma luta vence
perdendo ~20%. Mostra o "cai quando não sabe sair do aperto", não o número da tabela.
