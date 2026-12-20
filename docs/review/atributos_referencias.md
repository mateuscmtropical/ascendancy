# Atributos: quanto cada ponto dá e onde para

Pedido do dono (20/12): ganho fixo por ponto, não porcentagem em cima do total, com base em como os jogos fazem,
"inclusive do máximo". Antes, +25% composto levava a vida de 200 a 161.876 no nível 40.

## O que os jogos fazem

| Jogo | Valores lidos | Fonte |
|---|---|---|
| Elden Ring, vida | nível 10 = 414, 40 = 1450, 60 = 1900, 99 = 2100; ganho cai no 40 e no 60 | [Vigor](https://eldenring.wiki.fextralife.com/Vigor) |
| Elden Ring, mana | 10 = 78, 40 = 235, 60 = 350, 99 = 450 | [Mind](https://eldenring.wiki.fextralife.com/Mind) |
| Elden Ring, estamina | 10 = 96, 40 = 142, 60 = 158, 99 = 170 | [Endurance](https://eldenring.wiki.fextralife.com/Endurance) |
| Elden Ring, força | tetos 20/55/80 ou 60/80, conforme o guia; ganho por ponto não achado | [dotesports](https://vip-develop.dotesports.com/general/news/all-soft-caps-for-stats-and-attributes-in-elden-ring), [VideoGamer](https://www.videogamer.com/guides/elden-ring-soft-caps) |
| Elden Ring, máximo | todo atributo para no 99 | [Ginx](https://www.ginx.tv/en/soft-caps-stats-elden-ring) |
| Dark Souls 3, vida | 10 = 403, 27 = 1000, 39 = 1200, 99 = 1400 | [HP](https://darksouls3.wiki.fextralife.com/HP) |

Os dois somam pontos fixos, dão menos depois de certo nível e param no 99.

## O que ficou no nosso (`HeroAttributes.GAIN_BY_STAT`)

Números do Claude, dono não escolheu. Todo atributo começa no 10 e para no 100
(o máximo foi o dono que pediu, 20/12).

| Atributo | por ponto até 40 | 41 a 60 | 61 a 100 | no 10 | no 40 | no 60 | no 100 |
|---|---|---|---|---|---|---|---|
| Vida | +16 | +10 | +3 | 200 | 680 | 880 | 1000 |
| Mana | +7 | +7 | +3 | 100 | 310 | 450 | 570 |
| Estamina | +2 | +1 | +1 | 100 | 160 | 180 | 220 |
| Força e Inteligência (do dano inicial dos golpes e das magias) | +5% | +3% | +1% | 1x | 2,5x | 3,1x | 3,5x |

- Vida e mana seguem as proporções do Elden Ring a partir do nível 10: vida 3,5x no 40, 4,6x no 60 e 5,1x no 99
  (nosso 3,4x, 4,4x e 5x); mana 3x, 4,5x e 5,8x (nosso 3,1x, 4,5x e 5,7x).
- A estamina sobe um pouco mais que a de lá (2,2x contra 1,8x) para nenhum ponto dar zero.
- A força até o 40 ficou como era; o porcento é do dano inicial, então cada ponto já somava sempre o mesmo.
- Inteligência libera magias e sobe o dano delas, com a mesma curva da força (20/12; o dono deixou a decisão
  com o Claude). No Elden Ring a inteligência também faz as duas coisas.
