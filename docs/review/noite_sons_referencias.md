# Noite, sons e engasgo: o que as referências mostraram

Pesquisa feita antes de construir (regra do dono: nada do zero). Notas curtas, só o que as fontes
mostraram de fato. Clipes de referência de som ficam fora do repositório, em
`C:/Users/mateu/Downloads/jogo/refs/som/`.

## 1. Vida acima do máximo

Não é caso de referência externa: reproduzido no teste. 200 × 1,1 dá 220,00000000000003 em ponto
flutuante; o `Vitals.scale_maximums` guardava esse máximo e a vida cheia igual a ele, e o HUD mostra a
vida com `ceili` e o máximo com `roundi`: 221/220. O mesmo valia nos níveis 3 e 4 (243/242,
267/266). Correção na função comum: o máximo novo é sempre inteiro (`roundf`) e a vida é presa a ele
(`clampf`). Regeneração, dano e `refill` já passavam por `minf`/`clampf`.

## 2. Mais bichos à noite

O que as fontes disseram:

- Minecraft: bicho hostil nasce no escuro (a regra atual pede luz zero), então à noite toda a
  superfície vira lugar de nascer; o teto de hostis por jogador é um número fixo (70 numa das
  fontes), ou seja, a densidade sobe porque o lugar de nascer aumenta, não porque o teto sobe.
  Fonte: página da comunidade do Minecraft sobre spawn de hostis e Sportskeeda.
- Terraria (wiki oficial, "NPC spawning"): taxa de spawn base 1/600 por tique, cai quando já há
  inimigos ativos, existe teto de spawns por ambiente; à noite aparecem inimigos que só existem
  à noite na superfície e a Lua de Sangue sobe a taxa de spawn na superfície.
- Valheim: relatos de jogadores dizem que ao anoitecer os spawns sobem e mais deles vêm
  "estrelados" (mais fortes); os mods de spawn (Spawn That) expõem `SpawnDuringDay` e
  `SpawnDuringNight` por spawner, ou seja, o jogo trata dia e noite como condições de cada
  spawner. Sem números oficiais.
- Elden Ring (chefes noturnos): não consegui uma fonte confirmando números; usei só a ideia geral
  (algumas coisas só existem à noite), sem copiar nada.

O que isso virou no `CreatureRings`:

1. Lugares extras que só acordam de noite (como um spawner com `SpawnDuringNight`), poucos
   (9 bandos a mais sobre 40) por causa dos fps.
2. Bando maior de noite (até metade do tamanho máximo a mais), proporcional ao quanto é noite.
3. Teto de vivos sobe de 24 para 36 com a noite (o teto cresce, como o de spawns do Terraria).
4. Tudo em função de `night_amount()`, que vem do mesmo céu do jogo (altura do sol com
   `smoothstep`), então o anoitecer e o amanhecer são graduais.
5. Sem nascer na frente do jogador: o extra da noite só nasce a 70 m ou mais dele e só recolhe
   (no amanhecer) a 70 m ou mais dele. Perto, vale o tamanho do dia.

## 3. Sons

Interface (inventário): referência do clima é o menu do Genshin (farfalhar de pano, tique seco no
cursor, estalo redondo ao escolher, tilintar de metal ao equipar) e o inventário do Skyrim (couro e
tecido, metal ao equipar). Os sons do projeto já seguiam tons sintetizados (`compose_sounds.py`); os
novos usam duas gravações CC0 que já estavam no repositório (swish de artisticdude e metal de
rubberduck) mais tons sintetizados.

Criaturas: pacote "80 CC0 creature SFX" de rubberduck no OpenGameArt (licença CC0 confirmada na
página em 2026-12-07, baixado por curl; o Freesound pede login para baixar, então não foi usado).
Trechos escolhidos pelo nome e pelo brilho do espectro, sem como ouvir daqui: o dono deve escutar
e dizer o que trocar. O grunhido do javali também leva o grunhido de porco (CC BY 3.0) que já estava
nos créditos.

## 4. Bola de fogo carregada: som por faixa e aviso de carga cheia

Clipes baixados com `uvx yt-dlp` (trechos de 45 s, só áudio):

| Arquivo | Origem | O que mostrou |
|---|---|---|
| `megaman_x_charge_shot.wav` | "Mega Man Classic Sound Effects - Comparison" (DSN.001) | Eventos curtos separados por silêncio, de 0,5 a 1,5 s, com picos mais altos nos tiros maiores: cada tamanho de tiro é um som de forma própria (o pequeno é um estalo, o carregado é mais longo e mais cheio), não o mesmo som mais alto. |
| `metroid_charge_beam.wav` | "Restored Beam Charging Effects (Metroid Prime Trilogy)" (Sem) | A carga é um zumbido contínuo que muda pouco de nível, e o disparo vem com um pico claro por cima: o aviso e o disparo são separados da base. |
| `zelda_spin_attack_charge.wav`, `genshin_charged_shot_full.wav`, `elden_ring_charged_incantation.wav` | buscas no YouTube | Gravações de partida com voz e música por cima: pouco aproveitáveis; só confirmaram que o "ting" de carga cheia é um som curto, tonal e brilhante, bem acima do ruído da carga. |

Decisões a partir disso: três faixas de formas diferentes (pequena: sopro leve e estalo com crepitar;
média: estouro redondo; cheia: o estrondo grande de sempre com um grave a mais), escolhidas pela
carga; e um sino tonal e brilhante, curto, tocado uma vez quando a carga chega a 1,0, com um clarão
da luz da bola.

## 5. Engasgo da primeira morte

Hipótese de partida: compilação de shader e de partícula no primeiro uso. O padrão do projeto para
isso já existe (`EffectPrewarm`: aquece enterrado, pequeno, na carga da fase, e mantém o material
vivo porque o shader de um material feito em código só vive enquanto existir um material igual).
Medido em `tests/shots/vanish_hitch.tscn` (mesma cena de jogo, GPU local, `--kills=boar,boar,goblin,wolf`,
a morte logo depois de 8 s de cena parada, máquina com outros trabalhos rodando):

| Morte | Antes (sem `CreatureVanish.warm`) | Depois (com `--warm`) |
|---|---|---|
| 1ª (javali) | pior quadro 4073 ms, 3 quadros acima de 25 ms | pior quadro 8,4 ms, 0 acima de 25 ms |
| 2ª (javali) | 3,5 ms | 7,6 ms |
| 3ª (goblin) | 5,0 ms | 6,4 ms |
| 4ª (lobo) | 2,6 ms | 6,6 ms |

A mediana do "depois" (6 ms contra 2 ms) é ruído da máquina carregada naquela rodada, não custo do
aquecimento: o aquecimento roda na carga, fora dos quadros medidos. O engasgo era mesmo a primeira
morte da sessão: da segunda em diante o antes já ficava em poucos ms.

## 6. Taverna à noite

Pedido do dono: "na taverna de noite, a partir de umas 19:30 [...] os aldeões e aventureiros lá
conversando, tendo música". Pesquisa antes de escrever (o que as fontes não confirmaram está dito).

| Referência | O que mostrou | O que fiz |
|---|---|---|
| Skyrim, Bannered Mare (UESP, "The Bannered Mare" e "Bardic Performances") | A estalajadeira, uma ajudante e um bardo (Mikael) são fixos; os fregueses vêm por rotina de horário (um guia de fãs põe a Ysolda na taverna das 21h à meia-noite); mods de população existem justamente porque no jogo base a taverna fica quase vazia (jogadores relatam 1 freguês). | Rotina por horário (chegada escalonada, saída escalonada), casa com gente de verdade (8 a 14), um bardo fixo no palco. |
| Kingdom Come: Deliverance (fóruns da Steam, wiki da comunidade) | A taverna é "de horário": mesas de dados vazias de manhã e com gente a partir das 18h-19h (relatos de jogadores, não dado oficial); o dono da taverna tem hora de abrir e de dormir (23h no exemplo da wiki). | Casa abre ao pôr do sol e todos já estão sentados às 19h30. |
| The Witcher 3 (Audiokinetic, "Game Audio" parte 1; CD Projekt RED, Wwise Tour 2016 "Crowds and Walla") | Ambiências feitas à mão, com camadas de multidão e "walla" (burburinho sem palavras legíveis) para dar presença; a música de taverna é banda folk ao vivo dentro do lugar. A página 403 no meu acesso: só li o resumo da busca, então a distância de queda exata não foi confirmada. | Burburinho sem palavras (de uma gravação CC0 de multidão falando), em uma camada só no salão, que cresce com a casa cheia; música só dentro. |
| Red Dead Redemption 2 (matérias sobre a trilha e o piano de saloon, Yahoo/Red Bull) | O piano de ragtime toca em quase todo saloon e o pianista tem as mãos animadas de verdade; o sistema de sons do Rockstar monta o ambiente por camadas variadas. Não achei fonte sobre o volume do burburinho de saloon por fora. | Menestrel de pé no palco (animação de fala), nenhum instrumento falso na mão; música vem do arquivo. |

Decisões que as referências e o plano real da taverna (`tools_src/tavern_layout.py`) fixaram:

- **Lugares.** O salão tem quatro mesas redondas no piso baixo (cadeiras a 0,9 m do centro), mesa alta
  de pé junto da porta, balcão em U na parede da esquerda com seis banquetas, terraço a 1,25 m com
  mais duas mesas, lareira com banco e o palco do menestrel no fundo. Os 14 lugares de
  `TavernSeats` ocupam só isso, em grupos de 2 a 3 (mesa, balcão, terraço), sem ninguém sentado
  em cima de outro (teste de 0,8 m entre assentos). As noites chamam de 8 a 14 deles.
- **Quando.** No relógio do jogo 0 é 6h, então 19h30 é 0,5625. Chegam entre o pôr do sol e as 19h30,
  a pé pela rua (a caminhada de 30 a 40 m leva uns 25 s reais com o dia de 24 min), e saem entre
  5h15 e 5h55, antes do sol, indo embora pelo mesmo caminho. A posição de cada um é só função da hora
  (`TavernSchedule.along`), então quem chega perto da taverna às 2h já a encontra cheia, sem estado
  guardado.
- **Custo.** Sem jogador a menos de 45 m (sentados) ou 110 m (andando na rua) o freguês não tem
  corpo nenhum; com ele, o `CharacterModel` dos moradores já corta e atrasa a animação por
  distância e os fregueses somam o mesmo `VisibleOnScreenEnabler3D` do `WalkingNpc`. Não usei o
  `WalkingNpc` em si: ele é um `CharacterBody3D` com colisão e obstáculo de navegação, e o salão
  não está na navmesh; o corpo e as animações (`Sitting_*`, `Idle_Talking`, `Walk`) são os mesmos.
- **Som, de fora e de dentro.** Música (`art/audio/music/tavern_night.ogg`, banda folk, da
  branch `combate/animacoes`) só dentro do salão e de noite, com 3 s de subida e descida; a trilha
  da vila abaixa 40 dB enquanto isso (`Soundscape.interior_duck_db`). O burburinho é uma camada 3D no
  meio do salão: de -30 dB com poucos a -8 dB com a casa cheia, 12 dB mais baixo e com passa-baixa em
  1,5 kHz (contra 20 kHz dentro) do lado de fora, como através de parede e porta. Cada grupo tem
  seu tocador 3D, que de 7 a 20 s solta uma risada (CC0) ou, quando houver, uma fala do arquétipo
  (`TavernCrowd.lines_by_archetype`).
- **Vozes.** `tools_src/voices/voice_catalog.json` não existe na branch `combate/economia` (só
  `features/audio/water_voices.gd`), então ficou o gancho (`voice_for`) com a risada e o burburinho
  genéricos CC0 no lugar; é só preencher `lines_by_archetype` com as falas por arquétipo
  (`villager`, `adventurer`, `bard`).

Áudio novo da taverna (fontes em `art/audio/src`, licenças em `CREDITS.md`):
"Crowd Shouting/Speaking Ambience" de StarNinjas (CC0) e "Group giggling" de Nocturnal_Vanguard
(CC0), convertidos por `tools_src/compose_tavern_crowd.py` em `tavern_murmur.ogg` (laço de 25 s com
emenda cruzada, banda 140 Hz a 4,2 kHz) e `tavern_laugh.ogg` (5 s).
