# Bandidos do andar 1 (proposta)

Pedido do dono: "colocar bandidos também com armas iniciais". O que segue é proposta minha (números,
lugar e comportamento); o dono decide.

## Referência
Inimigos humanos do Genshin Impact, a referência de estilo do jogo:
- **Caçadores de Tesouro**: andam em grupos de três ou mais em acampamentos, cada um com uma arma
  diferente. O de martelo bate devagar e forte e o de remo investe girando. Depois do ataque
  ficam um instante abertos.
- **Nobushi**: espadachins. Avançam com um corte e alternam cortes para cima e para baixo. Ao
  provocar, girando a espada, ficam abertos.

Daí veio a regra do nosso bandido: ataque avisado, abertura depois dele e uma defesa que pede
jeito.

## Ficha
| Campo | Decisão |
|---|---|
| Quem | Bandido com as armas iniciais do jogador: espada curta na direita e broquel na esquerda. O corpo é um morador de roupa escura, com os clipes de espada do jogador. |
| Onde | Acampamentos de 3 numa faixa própria, de 240 a 340 m da borda da vila: depois dos lobos, antes dos goblins. |
| Ataque | Corte de espada, 34 de energia, alcance de 2 m. Aviso de 0,45 s (o clipe do corte), 2 s entre cortes. |
| Defesa | Broquel: golpe que chega de frente (até 60° do rumo dele) fora do ataque e da abertura passa só 25%. Ele toca o clipe de bloqueio e não leva empurrão. |
| Abertura | Depois de cortar, fica 0,8 s parado. Nesse tempo, e de lado ou pelas costas, o golpe entra inteiro. |
| Vez | Um por vez: como os lobos, os outros rodeiam a 6 m de broquel erguido enquanto um fecha, corta e assenta. Sem isso, os três cortavam juntos e derrubavam até quem esperava a abertura (98% da vida). |
| Vida e XP | 150 de vida e 35 de XP. |
| Vê de | 16 m. O bando todo vem junto. |
| Saque | Espada curta (inventário, quando juntar com `ui/inventario`). |

## Placar
Lutas roteirizadas no ramo base (cortes do KayKit), passo fixo de 60 Hz:

| Luta | Tática | Resultado | Vida perdida |
|---|---|---|---|
| 1 bandido | só espada | venceu | 50% |
| 1 bandido | com cuidado | venceu | 13% |
| Acampamento (3) | só espada | caiu | 89% |
| Acampamento (3) | com cuidado | venceu | 45% |
| Acampamento (3) | bola de fogo | venceu | 0% |
| Dois acampamentos | com cuidado | caiu | 96% |
| Dois acampamentos | bola de fogo | venceu | 17% |

## Aceite
Metas no `test_creature_balance.gd`, no mesmo formato dos outros bichos:
- Quem só corta de frente perde muito para o acampamento.
- Quem espera a abertura (tática "com cuidado") vence o acampamento.

## Repertório (24/12)

O bandido luta com 10 golpes e o chefe com 8, ligados em cadeias de até 3 e 4 (`features/mobs/arts/blade_arts.gd`;
as regras de todos os bichos em `combate_andar1.md`, "Golpes que variam e se ligam").

## Acampamentos e forte (23/12)
Pedido do dono: mais bandidos conforme as barracas, saque no lugar e um líder mais forte com a chave da casa dele.
- **Bandos** (`CampBands`): 2 por barraca, na frente dela, no lugar dos trios sorteados. Acampamento de 5 barracas: 10 mais o líder e 2 guardas.
- **Líder** (`BANDIT_CHIEF`): 420 de vida (bandido: 150), golpe de 48 (34), aviso de 0,55 s, sem broquel; 4 golpes seguidos quebram a postura.
- **Casa** (`CampHouse`): trancada; a chave cai com o líder daquele acampamento e só abre a casa dele. Baú com moedas, poções e uma peça de 3 estrelas (forte: 4).
- **Saque** (`CampLoot`): cada pilha e cada carroça carregada se revista uma vez.

Os números são do Claude, o dono não escolheu.
