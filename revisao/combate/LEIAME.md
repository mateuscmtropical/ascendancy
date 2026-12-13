# Lutas do andar 1: folhas de contato

Um quadro por segundo de jogo (número no canto), piloto roteirizado de `tests/shots/creature_fight.tscn`
(ramo `combate/andar1`), bichos ainda em cápsula de protótipo. Gravado na nuvem (Godot Linux + lavapipe,
640x360). "Com cuidado" = espada + escudo + esquiva; "sem cuidado" = só espada.

| Folha | Luta | Resultado |
|---|---|---|
| `javali_venceu.png` | 2 javalis, com cuidado, gravado a 30 fps | venceu em 44 s, perdeu 90% (a 60 fps headless: 17–21%) |
| `lobo_venceu.png` | 4 lobos, com cuidado, gravado a 30 fps | venceu em 45 s, perdeu 53%; um lobo colado por vez, os outros na roda |
| `goblin_acampamento_venceu.png` | 4 goblins (2 arqueiros), com cuidado + bola de fogo | venceu em 7 s, perdeu 45% |
| `goblin_acampamento_perdeu.png` | 4 goblins, sem cuidado | caiu em 6,5 s |
| `lobo_perdeu.png` | 4 lobos, sem cuidado | caiu em 16 s, matou 0 |
| `javali_perdeu.png` | 2 javalis, com cuidado, gravado a 10 fps | caiu em 51 s |
| `slime_venceu.png` | 5 slimes, com cuidado, gravado a 10 fps | venceu em 14 s, perdeu 87% |
| `slime_perdeu.png` | dois bandos de 5 slimes, com cuidado | caiu em 8 s, matou 7 |
| `goblin_arqueiro_venceu.png` | arqueiro sozinho, com cuidado | venceu em 13 s, perdeu 15% |

Lutas a 10 fps (as outras também, salvo onde diz 30): o piloto com escudo sai pior que na tabela
(slime 87% contra 28–35% a 60 fps).

`javali_perdeu`: a 10 quadros por segundo o piloto só reage entre quadros (o input entra uma vez por quadro)
e fica de escudo erguido sem estamina contra javalis mais rápidos que o trote; a 60 fps a mesma luta vence
perdendo ~20%. Mostra o "cai quando não sabe sair do aperto", não o número da tabela.
