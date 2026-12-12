# Combate do andar 1: estado (2026-12-06)

Ficha e porquês em `docs/combate_andar1.md`. Aqui: os números de hoje, o placar das lutas roteirizadas,
o que foi consertado e o que falta.

## Como medir

- Uma luta: `godot --headless --audio-driver Dummy --fixed-fps 60 --path . res://tests/shots/creature_fight.tscn -- --creature=wolf --tactic=guard --pack=2 [--groups=2]`
  imprime `LUTA wolf guard 2/2 venceu em 19.8 s vida perdida 48 (24%)`. Sem `--fixed-fps` roda em tempo real
  (dá para gravar com `--write-movie`).
- Todas: `bash tools_src/creature_balance.sh [godot]` (bicho × bando × tática, um e dois bandos, ~3 min na
  CPU; `MATCHUPS="wolf:4 wolf:4:2"` escolhe as lutas).
- Metas travadas: `tests/unit/test_creature_balance.gd` (a mesma cena, 6× mais rápida, ~45 s).
- Sem placa (nuvem): Godot Linux com `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json` dentro de `xvfb-run`,
  `--fixed-fps 10 --write-movie <pasta>/f.png` e `override.cfg` com janela 640x360 (`canvas_items`); ~1 s
  por quadro.

Táticas do piloto (`CreatureFight.Tactic`):
- **sword**: só espada; vai até o bicho mais perto, vira para ele e corta. Nem escudo nem esquiva.
- **guard**: espada + escudo erguido para quem avisa um golpe de 20 ou mais (vira para ele) + rola se a estamina não paga o
  escudo; guarda 40 de estamina (abaixo disso só corta na abertura do bicho), recua de bicho mais lento que
  o trote para recuperar.
- **magic**: guard + bola de fogo cheia (2 s de carga, 25 de mana) no meio do bando quando está a 6–24 m.

A luta acaba no primeiro tombo do jogador, com o bando morto ou em 90 s.

## Números (o que mudou na última passada em negrito)

| Bicho | Vida | Golpe | Intervalo | Aviso | Parado depois | Velocidade passeio/caça |
|---|---|---|---|---|---|---|
| Javali | 120 | investida **35** | 2,2 s | 0,5 s | 0,9 s | 1,0 / 6,5; foge mancando a 3,9 |
| Slime | 60 | pulo 12 | 1,6 s | 0,45 s | 0,5 s | 1,5 / 3,0 |
| Lobo | 130 | mordida 24 (**um lobo por vez fecha, morde e assenta**) | 2,4 s | 0,4 s | 0,8 s | 1,4 / 7,5 |
| Goblin | 170 | porrete 30 / flecha 15 | 1,8 s / 2,6 s | 0,55 s | 0,6 s | 1,3 / 5,0 |

Jogador sem mudança: 200 de vida, 100 de mana, 100 de estamina; espada 50/55/75 (8/9/12 de estamina),
escudo de frente corta 80% e cobra metade do segurado em estamina, esquiva 20.

## Placar contra a meta do dono (jogador nível 1, `creature_balance.sh`, passo fixo de 60 Hz)

Meta: quem joga direito vence **um bando** (o maior do mundo) perdendo ~30–70% da vida; cai **sem cuidado**
ou **puxando dois bandos**. "Com cuidado" = espada + escudo no aviso + esquiva (no acampamento goblin, + bola
de fogo, que a ficha pede); "sem cuidado" = só espada, sem escudo nem esquiva. Dois bandos =
`--groups=2` (cada um vem de um lado). Duas rodadas por linha (o passeio e a roda dos lobos são sorteados).

| Bicho | Tática | Resultado | Tempo | Vida perdida |
|---|---|---|---|---|
| Javali (2) | com cuidado | venceu | 15–17 s | 17–21% |
| Javali (2) | sem cuidado | venceu | 12–15 s | 32–33% |
| Javali (2+2) | com cuidado | caiu / venceu | 26 s / 44 s | 87% / 73% |
| Slime (5) | com cuidado | venceu | 4–6 s | 28–35% |
| Slime (5) | sem cuidado | venceu | 5 s | 32–33% |
| Slime (5+5) | com cuidado | caiu (matou 7–8) | 10–11 s | 98–99% |
| Slime (5+5) | sem cuidado | venceu | 9–15 s | 75–82% |
| Lobo (4) | com cuidado | venceu | 40–46 s | 41–81% |
| Lobo (4) | sem cuidado | caiu (matou 0) | 16 s | 94% |
| Lobo (4+4) | com cuidado | caiu (matou 0) | 23 s | 89–100% |
| Goblin arqueiro (1) | com cuidado | venceu | 13 s | 15% |
| Goblin arqueiro (1) | sem cuidado | venceu | 13,5 s | 66% |
| Goblin acampamento (4) | com cuidado + bola de fogo | venceu | 6,9 s | 45% |
| Goblin acampamento (4) | com cuidado, sem magia | caiu (matou 2) | 68 s | 100% |
| Goblin acampamento (4) | sem cuidado | caiu (matou 0) | 6,5 s | 88% |
| Goblin (4+4) | com cuidado + bola de fogo | caiu (matou 6) | 11 s | 95% |

Leitura:
- **Lobo e goblin** batem a meta inteira. O bando de 4 lobos, que antes derrubava até o piloto com escudo,
  agora é vencível com esforço: o defeito era que a vez do bote acabava no fim do aviso e o lobo seguinte já
  fechava, então 3–4 mordiam quase juntos (ver defeito 11).
- **Slime**: um bando custa ~30% com ou sem cuidado (a ficha quer "fácil sozinho, cansativo em grupo");
  dois bandos derrubam quem fica de escudo e deixam quem só corta com < 25% de vida.
- **Javali** segue o mais fácil (a ficha do dono diz "fácil"): investida subiu de 25 para 35, então dois
  javalis custam um terço a quem só corta e dois bandos derrubam ou quase. Um bando com escudo fica em ~20%,
  abaixo dos 30% da meta nova: subir mais tiraria o "fácil" da ficha. **Decisão do dono.**
- **Bola de fogo cheia** apaga javali, slime e lobo de um bando sem dano (0–2%): cada uma mata tudo num raio
  de 8 m e 100 de mana pagam 4. É da rotina das magias; se o dono quiser magia menos dominante no andar 1,
  o lugar é o custo de mana ou a energia da bola, não os bichos.
- O piloto com escudo agora não gasta o escudo em golpe mais fraco que 20 (pulo de slime): troca e corta,
  como um jogador faz. Antes ele caía contra o bando de slimes por ficar de escudo erguido.

Metas travadas em testes (`test_creature_balance.gd`, 14 lutas, ~45 s): javali só espada < 30% sozinho e
> 27% contra dois; slime sozinho < 15%; bando de slimes custa > 15% com e sem escudo; dois bandos de slimes
derrubam o escudo; dois lobos derrubam só espada; com escudo vence dois lobos (< 50%) e o bando de 4
(> 30%); dois bandos de lobos derrubam o escudo; acampamento vence espada + escudo; bola de fogo vence o
acampamento; dois acampamentos derrubam até a bola de fogo; goblin puxado sozinho cai na espada + escudo.

## Folhas de contato

Ramo `revisao/noite`, pasta `revisao/combate/` (`LEIAME.md` lá diz qual é qual): uma luta ganha e uma perdida
por bicho e o arqueiro sozinho, 1 quadro por segundo. Gravadas na nuvem a 10 e 30 fps: com menos quadros o
piloto de escudo reage um quadro atrasado (o input entra uma vez por quadro) e sai pior que na tabela
(slime 87%, javali 90% numa vitória longa). Nas folhas se vê o lobo vindo um de cada vez e o piloto de
escudo empacando contra javalis quando a estamina acaba (ele segura o escudo contra bicho mais rápido que o
trote em vez de rolar): é o piloto, não o bicho, mas um jogador novo pode cair nisso também.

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

11. **Os lobos não mordiam um de cada vez** (a ficha pede "um de cada vez dá o bote"): a vez acabava no
   fim do aviso, então o seguinte já fechava enquanto o primeiro mordia e um bando de 4 mordia a cada 0,4 s.
   Agora a vez vai de sair da roda até o fim da assentada (`Creature.has_lunge_turn`); mordidas do bando
   ficam ≥ 1,2 s uma da outra. Teste `test_creature_pack.gd` (falha sem a correção: mordidas a 0,42 s).

Desempenho (`features/mobs`, tarefa do fps): nada varre a cena por quadro. O corpo do bicho mandava a cada
quadro a cor, o contorno branco em cada malha do modelo e a vida da barra ao servidor de desenho, mesmo sem
mudar nada (com 24 bichos e modelos de várias malhas, centenas de pedidos por quadro); agora só quando muda
(`CreatureBody.draw_requests`, `test_creature_body_draws.gd`: parado 0 pedidos em 10 s, apanhando 3). A
flecha usava malha e material novos por tiro; agora uma malha para todas. O raio da parede já era um só
reaproveitado.

Suíte (`main`): `test_fireball_trail` falhava só na suíte inteira (bolas voando que `test_fireball_spell`
deixava na raiz) e `test_render_waits` procurava `Burst/Fire`; consertado no PR separado
`testes/conserto-suite` (#164), com o vazamento real da bola na mão quando a magia sai da cena no meio da carga.
Este ramo ainda mostra essas 3 falhas até aquele PR entrar.

## Falta

- **Javali com escudo em ~20%** (abaixo dos 30% da meta nova) e **bola de fogo apagando bandos sem dano**:
  ver "Leitura" acima; decisões do dono.
- **Slime sem cuidado não cai** com um bando (~30%); só dois bandos quase derrubam. Coerente com "fácil"
  da ficha; subir o pulo de 12 para 14 levaria dois bandos a derrubar quem só corta.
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
- 2026-12-06 (tarde, nuvem com Godot Linux): metas do dono por bicho (um bando com cuidado 30–70%, cai sem
  cuidado ou com dois bandos). Lobos agora mordem um de cada vez de verdade (defeito 11): o bando de 4 com
  escudo passou de "cai" para "vence perdendo 41–81%". Investida do javali 25 → 35. Cena de luta com
  `--groups=N`; piloto com escudo não bloqueia golpe fraco. Corpo do bicho sem pedidos de desenho por
  quadro, flecha com malha compartilhada. Testes novos: `test_creature_pack.gd`,
  `test_creature_body_draws.gd`, 6 metas novas em `test_creature_balance.gd` (14/14 passam; os de javali e
  lobo falham com os números antigos).
