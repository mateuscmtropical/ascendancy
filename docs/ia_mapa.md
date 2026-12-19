# Mapa da IA do jogo (bichos, moradores, mobs)

Resumo de quem decide o quê. O simulador (`tests/sim`, ver `docs/ia_simulador.md`) lê estes atores.

| Tipo | Script | Estados / decisão | Navegação |
|---|---|---|---|
| Morador de ronda | `features/hub/walking_npc.gd` | `PatrolState`: WALKING (segue a rota em laço, ponto a ponto) e PAUSED (espera `pause_seconds` ±30%; parado ao lado de alguém parado, vira e conversa). `Activity.STAND` fica parado como obstáculo, com trejeitos. | `NavigationAgent3D` na navmesh da praça, com avoidance; chega quando `is_navigation_finished()` (mesmo se o alvo for inalcançável: para no ponto mais próximo). |
| Vaca, porco, cavalo e zebra | `features/mobs/creature_herd.gd` (espécies de `Creature`), `creature_pen.gd` | `Creature.Mood`: WANDER (pasta 4 a 11 s, vira no lugar até 0,35 rad do alvo, anda até 9 m de casa), FLEE (apanhou: o rebanho todo corre), GO_HOME. Nunca NOTICE nem HUNT. | Posição direta, para antes da água, cola no relevo; os da fazenda não saem da área do `CreaturePen`. Nascem, somem e voltam pelo `CreatureRings`. |
| Carroça | `features/hub/carriage.gd` | Sem decisão: posição = distância percorrida na rota em laço (relógio), cavalo e condutor acompanham. | Rota fixa; `NavigationObstacle3D` faz os moradores desviarem. |
| Boitatá | `features/mobs/boitata.gd` + `boitata_brain.gd` (cabeça pura) + `boitata_lair.gd` | `State`: REST, WANDER (ronda perto de casa), ALERT (viu o jogador a 38 m), ROAR, CHASE (7,2 m/s), COIL e STRIKE (bote), INHALE e BREATH (sopro de fogo), RECOVER, STAGGER (golpe de magia), RETURN (jogador sumiu, longe de casa ou corda de `leash`). Acorda a 240 m do jogador e dorme a 300 m (a toca instancia e solta o nó). | Guia em arcos (`BoitataGait`) sobre o relevo (`ground`); sem navmesh. Pensa a cada quadro (<45 m na tela), 30 Hz (<90 m) ou 12 Hz (fora da tela). |
| Mula sem cabeça | `features/mobs/mula_sem_cabeca.gd`, `mula_mount.gd` | Só visual e montaria (voo de chamada em arco); sem IA própria. | n/a |
| Vida no ar | `features/life/bird_flock.gd`, `butterfly_swarm.gd` | Só shader e sorteio de caminho em volta do foco; sem decisão que valha testar. | n/a |

Pontos de atenção que o simulador vigia: morador que anda sem sair do lugar ou chega longe do ponto, alvo fora da navmesh, bicho dentro de tronco ou fora do pasto, bicho sem chão, rebanho espalhado, luta do Boitatá longa demais ou que liga e desliga, custo por quadro de cada tipo.
