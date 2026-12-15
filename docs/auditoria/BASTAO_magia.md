# Passagem de bastão: Magia

Ramo: `magia/bola-de-fogo-esfera`. Este arquivo é a memória entre rotinas na nuvem (até 3 rodadas). Cada rodada LÊ este arquivo
primeiro, continua do ponto marcado e, ANTES de terminar, reescreve as seções "Estado" e "Próximo passo" e dá push.

## Itens desta frente
- P16 bola de fogo esfera de 9 m; F15 toque rápido; A24 leitura das magias (explosão e cortes)
Texto completo de cada item (evidência, alvo, o que falta): `docs/auditoria/2026-12-09_comparacao.md`.

## Estado (15/12/2026 ~00:30 UTC, fim da rodada 1)
Último commit: d311e69a. Ramo com push.
- Achado e consertado (61fcdb9c): as rachaduras de brasa do shader da esfera (`art/shaders/fireball_sphere.gdshader`, `crack`)
  não tinham limite de idade e acendiam também onde o fogo acabara de apagar; como os caroços mais quentes são também a
  última fumaça que sobra, um caroço vermelho ficava aceso na fumaça até o fim da bola. Agora só na borda do fogo e
  apagando em `ember_out_age` (0,5 a 0,68 da vida; número do Claude, dono não escolheu). Também: o primeiro quadro do estouro
  era aceso antes de ler a carga (toque fraco piscava com a luz da carga cheia por 1 quadro).
- NOVIDADE DE FERRAMENTA: dá para tirar print e gravar na nuvem. `apt-get install -y mesa-vulkan-drivers` + `xvfb-run` +
  `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json` + Godot com `--write-movie <pasta>/f.png --fixed-fps 20`
  (sai 1920x1080, ~4 s por quadro; 136 quadros em ~10 min). Script usado: ver Registro da rodada 1.
- Medido na vista do jogador (v13 + conserto; carga cheia; quadros em `revisao/magia/2026-12-15_bola_vista_jogador_12m_cima_5m_baixo.jpg`):
  estouro a 12 m: fogo cobre 25% da tela no quadro do clarão, 10–13% até 0,6 s, some em ~1,2 s.
  Estouro a 5 m: fogo 50–66% da tela de 0 a 0,6 s, 29% a 0,8 s, some em ~1,0 s. Boneco visível em todos os quadros.
  A fumaça escura depois cresce e não some até 3 s (a 5 m ocupa ~38% da tela aos 3 s e ainda crescendo) — conferir se é o
  "fumaça pesada mais larga" da v13 ou excesso.
- Visto de lado (`revisao/magia/2026-12-15_bola_*_antes_cima_depois_baixo.jpg`): ainda há uma lingueta de fogo solta no meio da
  fumaça perto de 1,3–1,4 s (é fogo, apaga em `fire_out_age` 0,55 ≈ 1,43 s na carga cheia); antes ficava brasa até o fim.
- `features/combat/fireball.gd` passa de 500 linhas (gdlint max-file-lines, já antes desta rodada; agora 560). Não dividi: outros
  ramos de magia (bola-carga, bola-rastro, bola-som) mexem nele e daria conflito. Pendência.
- Perguntas abertas do dono (sem mudança): raio de dano 8,0 m contra 9 m visual; dano do toque 117,6 contra javali de 120;
  custo de mana do toque (F15 conserto 2) e bichos fugirem da explosão (A24) são balanceamento/luta.

## Próximo passo
1. Revisão cega da v13 + conserto desta rodada: dá para fazer na nuvem agora (ver ferramenta acima). Gravar
   `tests/shots/fireball_burst_shots.tscn -- --view=side|player [--distance=5] [--charge=0.45]` e olhar as folhas de quadros.
2. Decidir se a fumaça escura que cresce até 3 s+ (vista do jogador a 5 m) é demais; o crescimento vem das partículas
   `Burst/Smoke` (`fireball.tscn`, SMOKE_SIZE_SHARE e escala no material), não da esfera.
3. Lingueta de fogo solta a ~1,35 s: se a revisão marcar, apagar o fogo de cima para baixo junto com a erosão
   (shader, termo `fire`), sem mexer em tempos de jogo.
4. Itens P16/F15/A24 no resto esperam o dono (perguntas acima).

## Registro das rodadas
(cada rodada acrescenta 1 bloco: data/hora UTC, commits, testes rodados com resultado, o que ficou pela metade)

### Rodada 1 — 15/12/2026, 00:16–00:35 UTC
- Commits: 61fcdb9c (rachaduras de brasa com idade + luz do primeiro quadro, testes novos), d311e69a (gdformat/linhas longas).
- Testes (GUT headless, Godot 4.7.2 Linux): test_fireball_burst_look 6/6 (3 novos falham sem o conserto: conferido com
  stash), test_fireball_spell 17/17, test_fireball_ground 5/5, test_fireball_tiers 6/6 (1 falha só na 1ª rodada logo após
  o import, não repetiu em 3 rodadas).
- Lint: gdtoolkit 4.5; zero aviso nos arquivos tocados, exceto max-file-lines do fireball.gd (antigo).
- Gravação: script render.sh (xvfb-run + lavapipe, `--write-movie f.png --fixed-fps 20`, cena fireball_burst_shots); cobertura
  medida com numpy (fogo = R>170 e R-B>70; amostra a cada 4 px).
