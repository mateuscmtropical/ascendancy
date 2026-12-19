# Bastão — Gráficos (frente "graficos/fable")

Status: 3 alvos da rodada 1 no ramo, com teste; **falta print + fps no PC do dono** para todos.
Pedido do dono (15/12): "melhorar o gráfico do jogo", sem perder fps e sem perda visual.

## Estado
Três alvos escolhidos pelo Claude (o dono liberou decidir sozinho), todos sem passe novo de tela. Todos os números
abaixo: **número do Claude, dono não escolheu**.

| # | Alvo | Referência que guiou | Onde | Custo esperado | Prova |
|---|---|---|---|---|---|
| 0 | Conserto: print com `--time-of-day` saía sem névoa (a densidade era lida depois do argumento) | plano do Neon (WIP `graficos/neon` 14c658f0, aproveitado) | `features/sky/day_night_cycle.gd` | zero | 2 testes em `test_day_night_cycle.gd` |
| 1 | Ar pela hora: sol âmbar descendo (tabela medida da skill `lighting-atmosphere`, 4 nós), bruma rosa-malva no nascer/pôr, 1,6x mais grossa (visibilidade 4350 m → ~2700 m, morros em camadas) e `fog_sun_scatter` até 0,5 (clarão quente em volta do sol) | entardecer de Zelda BotW/TotK e Genshin Impact | `features/sky/atmosphere_grade.gd` (`AtmosphereGrade`), aplicado em `DayNightCycle._tint_environment` e `_light_with_sun_or_moon` | zero (mesmos campos do `Environment`) | `test_atmosphere_grade.gd` (8) |
| 2 | Noite com menos cor: saturação cai a 80% da do dia na noite fechada (1,10 → 0,88 no mundo, 1,08 → 0,86 na vila); o claro não muda | noite de Elden Ring; skill `lighting-atmosphere` (0,7–0,85) | `AtmosphereGrade.drain_night_color` | zero | mesmo arquivo de teste |
| 3 | Luz de recorte fria nos personagens: luz de ponto longe e sem queda (19/12: era direcional, que acendia a neblina), sem sombra, `#BFE6FF`, oposta ao sol/lua no horizonte, 25° de altura, 35% da força dele, máscara só na camada do corpo (`CharacterModel.BODY_LAYER`), fora do céu, apagada quando o sol apaga | luz de borda de Genshin Impact e Hi-Fi Rush; silhueta à noite de Elden Ring; style-bible | `features/sky/character_rim_light.gd` (`CharacterRimLight`), criada em `OpenWorld.open` (vale para vila e mundo) | uma luz direcional sem sombra; fora dos personagens é um teste de máscara por pixel. **Medir** | `test_character_rim_light.gd` (6) |

De dia claro (sol com seno de altura ≥ 0,4 e crepúsculo 0, o caso da hora em que o jogo abre, 0,18) os alvos 1 e 2 não
mudam nada: os testes travam isso. Quem muda a imagem do dia é só o alvo 3.

Os alvos 1 e 2 foram no mesmo commit (são a mesma classe).

Riscos conhecidos, a olhar nos prints:
- Alvo 3: o `fog_sun_scatter` do Godot soma todas as luzes direcionais, sem olhar a máscara. A luz de recorte pode pôr
  um clarão azul-claro fraco na bruma do lado oposto ao sol (no poente a força dela é pequena, segue a do sol). Se
  aparecer e incomodar: baixar `ENERGY_SHARE` ou trocar por luz de borda no shader do personagem.
- Alvo 3 ilumina o lado sem sol inteiro (é luz de recorte/preenchimento, não borda pela vista). Se achatar o herói,
  baixar `ENERGY_SHARE` (0,35) antes de desistir.
- Alvo 1: bruma do poente pode ficar rosa demais contra o céu do `sky.gdshader`; ajustar `TWILIGHT_FOG` e
  `TWILIGHT_FOG_SHARE`.

## Próximo passo
1. **No PC do dono (falta print + fps):**
   - (Na nuvem só saiu o poente do mundo, `depois_mundo_horizon_0.46_software.jpg`; o resto é no PC.)
   - Prints: `GODOT=<godot> bash tools_src/graphics_shots.sh depois` (vila em 4 câmeras e mundo em 3 vistas, nas horas
     manhã 0,18 / dourada 0,45 / poente 0,49 / noite 0,75; sai em `docs/review/graficos/depois_*.png`). Para o antes
     nas mesmas horas: o mesmo comando com rótulo `antes` num checkout de `125d2b87` + o conserto da névoa
     (`d06ce567`), senão o antes sai sem névoa.
   - Herói de perto: jogar na vila de manhã e no poente e comparar com `antes_heroi_couro.jpg` (o palco
     `fight_shots.tscn` não tem `OpenWorld`, então lá a luz de recorte não aparece).
   - fps: `bash tools_src/fps_standard.sh` antes (em `125d2b87`) e depois, em sequência, GPU sozinha. Esperado: igual
     dentro do ruído. Se a luz de recorte custar, é ela (alvo 3, commit próprio, fácil de reverter).
2. Próximos alvos candidatos (nenhum começado):
   - Chão e relva em faixas de cel com sombra colorida (BotW/Genshin): `wilds_ground.gdshader` usa a luz padrão; uma
     `light()` com rampa de 2–3 faixas tem de entrar junto na relva (`grass_blades.gdshader`, `far_grass.gdshader`)
     senão o chão e a relva deixam de casar. Só com print, por isso ficou de fora desta rodada.
   - Névoa de altura nos vales: `fog_height_density` do Godot depende só da altura do ponto, não da distância (o chão
     baixo fica enevoado até nos pés). Descartada como está; alternativa é bruma por altura no shader do relevo distante
     (`WildsHorizon`).
   - Luz de borda de verdade (pela vista) nos personagens exige trocar `StandardMaterial3D` por shader (o `rim` do
     material padrão depende da rugosidade e com rugosidade 1 clareia tudo): só vale se o alvo 3 não bastar.
   - Itens de arte do plano do Neon (casca, palmeira, canteiros, tendas dos acampamentos) precisam de Blender e dos
     pacotes de `tools/vendor`: PC do dono.

## Armadilhas
- fps só vale medido no PC do dono (bench padrão em tela cheia); na nuvem, só contagem de desenhos/tempo de script.
- Sem perda visual e sem custo de fps: qualquer efeito novo precisa de número de custo no bastão.
- Números escolhidos levam "número do Claude, dono não escolheu".

- Print na nuvem existe, por software: `GODOT=<godot linux> bash tools_src/shot_software.sh <cena> <png> [args]`
  (precisa de `apt-get update && apt-get install -y mesa-vulkan-drivers xvfb`; ~5 min por print do mundo aberto, 6 GB
  de memória). Serve para cor, névoa e luz; nunca para fps. A vila (`hub_shots.tscn`) não cabe na memória: só PC.
  Não rodar testes pesados junto com o print.
- `day_night_cycle.gd` está em 495 linhas (teto do gdlint: 500): conta nova de céu/ar vai em `AtmosphereGrade`.
- A luz do dia aberto (0,18) não foi tocada pelos alvos 1 e 2; a imagem do dia dos prints `antes_*` só muda pelo alvo 3.

## Registro das rodadas
- 15/12 (PC): Fable turno 1 tirou os prints do antes; parado pelo dono antes de escolher alvos. Bastão escrito pelo
  orquestrador.
- 15–16/12 (nuvem, rodada 1, ~23:51–00:20 UTC): Fable. Commits `d06ce567` (conserto da névoa, do WIP do Neon),
  `1030e188` (AtmosphereGrade: alvos 1 e 2), `0a7da368` (CharacterRimLight: alvo 3), mais o script de prints e este
  bastão. Testes GUT headless: `test_atmosphere_grade` 8/8, `test_character_rim_light` 6/6, `test_day_night_cycle` 6/6,
  `test_sky_and_flowers` 3/3, `test_storm` 15/15. gdformat/gdlint limpos nos arquivos tocados.
  Também `test_wilds_scene` 1/1 e `test_boitata_lair` 8/8 (abrem o `OpenWorld` com a luz nova). Suíte inteira não
  rodada. Um print por software do poente no mundo (`docs/review/graficos/depois_mundo_horizon_0.46_software.jpg`,
  960x540, lavapipe): bruma rosa-malva nos morros e clarão quente do lado do sol, sem estourar; depois dele o
  espalhamento do poente desceu de 0,6 para 0,5 (`537a1c79`). O print da vila por software morreu por falta de memória.
  Nenhum fps medido. Push em `graficos/fable`.
