# Combate do andar 1: estado (2026-12-06)

Ficha e porquês em `docs/combate_andar1.md`. Aqui: os números de hoje, o placar das lutas roteirizadas,
o que foi consertado e o que falta.

## Como medir

- Uma luta: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tests/shots/creature_fight.tscn -- --creature=wolf --tactic=guard --pack=2`
  imprime `LUTA wolf guard 2/2 venceu em 19.8 s vida perdida 48 (24%)`. Sem `--fixed-fps` roda em tempo real
  (dá para gravar com `--write-movie`).
- Todas: `bash tools_src/creature_balance.sh [godot]` (bicho × bando × tática, ~4 min na CPU).
- Metas travadas: `tests/unit/test_creature_balance.gd` (a mesma cena, 6× mais rápida, ~20 s).

Táticas do piloto (`CreatureFight.Tactic`):
- **sword**: só espada; vai até o bicho mais perto, vira para ele e corta. Nem escudo nem esquiva.
- **guard**: espada + escudo erguido para quem avisa o golpe (vira para ele) + rola se a estamina não paga o
  escudo; guarda 40 de estamina (abaixo disso só corta na abertura do bicho), recua de bicho mais lento que
  o trote para recuperar.
- **magic**: guard + bola de fogo cheia (2 s de carga, 25 de mana) no meio do bando quando está a 6–24 m.

A luta acaba no primeiro tombo do jogador, com o bando morto ou em 90 s.

## Números (o que mudou hoje em negrito)

| Bicho | Vida | Golpe | Intervalo | Aviso | Parado depois | Velocidade passeio/caça |
|---|---|---|---|---|---|---|
| Javali | 120 | investida 25 | 2,2 s | 0,5 s | **0,9 s** | 1,0 / 6,5; **foge mancando a 3,9** |
| Slime | 60 | pulo **12** | 1,6 s | 0,45 s | **0,5 s** | 1,5 / 3,0 |
| Lobo | **130** | mordida **24** | **2,4 s** | 0,4 s | **0,8 s** | 1,4 / 7,5 |
| Goblin | **170** | porrete 30 / flecha **15** | 1,8 s / 2,6 s | 0,55 s | **0,6 s** | 1,3 / 5,0 |

Jogador sem mudança: 200 de vida, 100 de mana, 100 de estamina; espada 50/55/75 (8/9/12 de estamina),
escudo de frente corta 80% e cobra metade do segurado em estamina, esquiva 20.

## Placar (`creature_balance.sh`, passo fixo de 60 Hz)

| Bicho (bando) | sword | guard | magic |
|---|---|---|---|
| Javali (1) | venceu, 9,5 s, perdeu 10% | venceu, 11,9 s, 3% | venceu, 2,4 s, 0% |
| Javali (2) | venceu, 12,3 s, 33% | venceu, 18,7 s, 15% | venceu, 2,4 s, 0% |
| Slime (1) | venceu, 1,9 s, 5% | venceu, 2,4 s, 1% | venceu, 2,4 s, 0% |
| Slime (5) | venceu, 5,1 s, 26% | caiu (42 s) | venceu, 2,3 s, 0% |
| Lobo (1) | venceu, 7,5 s, 24% | venceu, 7,8 s, 7% | venceu, 1,3 s, 0% |
| Lobo (2) | caiu (matou 1) | venceu, 19,8 s, 24% | venceu, 3,0 s, 2% |
| Lobo (3) | caiu | caiu (23 s) | venceu, 2,0 s, 0% |
| Lobo (4) | caiu | caiu (21 s) | venceu, 3,0 s, 2% |
| Goblin (1, arqueiro) | venceu, 13,5 s, 66% | venceu, 13,2 s, 15% | venceu, 2,4 s, 8% |
| Goblin (4, acampamento) | caiu | caiu (matou 2) | venceu, 6,9 s, 45% |

Leitura contra as metas do dono:
- **Javali fácil**: só espada mata um perdendo 10% (meta: < 30%). ✔
- **Slime fácil sozinho, justo em bando**: sozinho 5%; o bando de 5 custa 26% a quem só corta. Quem fica de
  escudo erguido no bando cai: cada pulo bloqueado cobra estamina e ela nunca volta (o "cansativo em grupo"
  da ficha). ✔
- **Lobo pede escudo ou esquiva**: dois lobos derrubam quem só corta (ou o deixam com < 25% de vida);
  com escudo vence perdendo 24%. ✔ Bando de 3–4 (o tamanho no mundo) derruba até o piloto com escudo: pede
  magia ou um jogador melhor que o piloto (ver "falta").
- **Goblin pede magia ou estratégia**: o acampamento derruba espada e espada + escudo; bola de fogo vence
  (45%). Puxar um de cada vez também funciona: um goblin sozinho com escudo custa 15%. ✔

Metas travadas em testes (`test_creature_balance.gd`): javali só espada vence com < 30%; slime sozinho
< 15%; bando de slimes vence mas custa > 15%; dois lobos derrubam só espada ou deixam > 75% perdido; com
escudo vence dois lobos com < 50%; acampamento vence espada + escudo; bola de fogo vence o acampamento;
goblin puxado sozinho cai na espada + escudo.

## Defeitos consertados hoje (cada um com teste que falha sem a correção)

1. **A magia do jogador feria o próprio jogador** (bola de fogo, corte e explosão chegavam com o nó da magia
   como autor) e **morte por magia não dava XP**: `BlowAuthor.of` sobe da bola para quem a jogou e da magia
   para o dono.
2. **O escudo não segurava a mordida de perto**: ele olhava a origem do golpe, que no bote colado cai atrás
   do peito. Agora usa o rumo do golpe.
3. **O golpe no bicho era medido numa bola no pé dele**: o corte na altura do peito passava por cima do
   goblin em pé. Agora é a cápsula do corpo (`CreatureShape.point_toward`).
4. **Javali impossível de matar**: com 20% fugia para casa mais rápido que o jogador e lá sarava inteiro.
   Agora foge mancando (mais devagar que o trote) e volta a investir sem sarar.
5. **Sem abertura depois do golpe**: o lobo mordia e já voltava a rodear. Agora todo bicho fica parado um
   instante depois do golpe (`RECOVER_BY_SPECIES`), a hora de revidar de quem bloqueou ou rolou.
6. **Arqueiro sozinho eterno**: recuava sempre mais rápido que um corte assenta e não atirava de perto.
   Encurralado (< 2,5 m) agora briga de perto.
7. **O corte em trechos acertava o bicho duas vezes** na emenda de dois trechos. Agora o mesmo golpe dá só
   o dano do trecho mais forte.
8. **O bando se empilhava dentro do jogador**: os 5 slimes num ponto só, batendo no mesmo quadro, e um corte
   acertava todos. Agora cada bicho sai de dentro dos outros e do jogador (`CreatureShape.push_apart`).
9. **Bicho atravessava parede, cerca e pedra** (anda pelo chão por altura): agora o passo olha um raio do
   meio do corpo até a frente dele contra o mundo e as peças quebráveis presas; na parede só corre ao longo
   dela, no canto para, e passeando escolhe outro destino (`CreatureShape.slide_past_walls`; chão de subir,
   normal acima de 0,6, não barra). Teste `test_creature_world.gd`.
10. **O golpe do bicho não quebrava nada**: ia por `call_group` direto. Agora passa por
   `Destruction.strike` (golpe e flecha), e a investida do javali arromba caixa de madeira no caminho, com o
   som de batida. Nenhum golpe de bicho (≤ 30) passa da relva do mundo gerado (40), então o mato fica.

Suíte (`main`): `test_fireball_trail` falhava só na suíte inteira (bolas voando que `test_fireball_spell`
deixava na raiz) e `test_render_waits` procurava `Burst/Fire`; consertado no PR separado
`testes/conserto-suite` (#164), com o vazamento real da bola na mão quando a magia sai da cena no meio da carga.
Este ramo ainda mostra essas 3 falhas até aquele PR entrar.

## Falta

- **Bando de lobos de 3–4 com escudo**: o piloto perde. Ou o bando do mundo fica em 2–3, ou o lobo ataca
  menos quando há mais lobos (só um rodeando perto, os outros mais longe), ou aceita-se que pede magia. Decisão
  do dono.
- **O piloto com escudo é tímido**: contra o bando de slimes ele cai por ficar de escudo erguido. Um jogador
  de verdade corta; não mexi no slime por isso.
- **Bicho caçando atrás de uma parede fica parado nela** (não contorna: não há caminho, só o deslize). Na
  cidade os anéis ficam fora dos muros, então só pesa em pedra grande e cerca; caminho de verdade
  (navmesh do mundo gerado) fica para quando houver mais bichos.
- **Rede**: dano e morte dos bichos ainda são só locais (net/ vazio).
- Modelos finais (Tripo) seguem nos ramos `bichos/*`; a cápsula de acerto já é a do corpo de protótipo
  (`BODY_BY_SPECIES`), conferir quando o modelo entrar.
- Medir fps com 24 bichos vivos (só no PC alvo).

## Rodadas

- 2026-12-06 (madrugada, primeira passada): placar e metas de dificuldade; meta do goblin puxado sozinho;
  suíte inteira 1079 passam, 3 falham (as mesmas do `main`, consertadas no PR #164).
- 2026-12-06 (segunda passada): oito defeitos de luta consertados com teste cada; números de lobo, goblin,
  flecha e slime ajustados; piloto com reserva de estamina e escudo para quem avisa; suíte inteira
  1081/1084, só as 3 falhas do `main` (PR #164).
- 2026-12-06 (terceira passada): bicho para na parede e desliza ao longo dela; golpe e flecha de bicho por
  `Destruction.strike`. Testes novos em `test_creature_world.gd` (os dois falham sem a correção); placar
  travado (`test_creature_balance.gd`) segue passando. Suíte inteira 1084/1087, só as 3 falhas do `main` (PR #164).
- 2026-12-06 (manhã, no PC do dono): vídeos de luta gravados com os modelos dos quatro bichos (ramo
  `combate/andar1-bichos`, que junta este com os quatro `bichos/*`): javali só espada vence perdendo 10%,
  cinco slimes 27%, dois lobos com escudo 31–38%, acampamento de goblins com magia 45%, dois lobos só espada
  derrubam o jogador. Suíte inteira do ramo junto: 1097/1100, só as 3 falhas do `main` (PR #164). A legenda
  da luta dizia "tempo esgotado" desde o começo; agora diz "lutando" até acabar (`FightSummary.is_over`,
  `test_fight_summary.gd`). Vistos nos vídeos de perto: o modelo do slime é um boneco verde de pé (só vira
  gosma na morte) e o do lobo parece um leão azul-acinzentado com juba; decisão do dono.
- 2026-12-06 (manhã, fps no PC alvo): medição padrão duas vezes em ordem trocada, `main` × `combate/andar1-bichos`.
  Quem mede em segundo sempre perde (placa quente): pior segundo da vila 122 (bichos, 1º) × 69 (main, 2º) e
  115 (main, 1º) × 82 (bichos, 2º); estouro da explosão 61 × 54 e 63 × 44. Os bichos não derrubam o fps; o
  `main` já fica abaixo da meta nas etapas da mata e da explosão (fora deste ramo).
